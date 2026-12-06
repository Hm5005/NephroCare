using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public sealed record PrescriptionLineInput(int InventoryItemId, decimal Quantity, string? DoseText, string? Notes);
public sealed record PrescriptionInput(int PatientId, int? DoctorStaffId, string? Notes, PrescriptionLineInput[]? Items);
public sealed record PrescriptionCancelInput(string? Reason);
public sealed record PrescriptionDispenseLine(long PrescriptionItemId, decimal Quantity);
public sealed record PrescriptionDispenseInput(string? ReceivedByName, string? ReceiverRelationship, string? Notes, PrescriptionDispenseLine[]? Items);

/// <summary>
/// Electronic single prescriptions. The doctor writes one for a patient; it waits at the pharmacy (PENDING) until the
/// pharmacist dispenses it from the pharmacy stock, as written or with less (PARTIAL, e.g. short stock), or it is
/// cancelled. Dispensing goes through the same posting as the direct dispense, so stock rules stay in one place.
/// </summary>
public static class PrescriptionEndpoints
{
    public static IEndpointRouteBuilder MapPrescriptionEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/pharmacy/prescriptions").RequireAuthorization().WithTags("Prescriptions");
        group.MapGet("", GetListAsync);
        group.MapGet("/{id:long}", GetOneAsync);
        group.MapPost("", CreateAsync);
        group.MapPost("/{id:long}/cancel", CancelAsync);
        group.MapPost("/{id:long}/dispense", DispenseAsync);
        return app;
    }

    private static bool IsPharmacy(HttpContext ctx) =>
        ctx.User.HasPermission("PHARMACY.DISPENSE") || ctx.User.HasPermission("PHARMACY.MANAGE") || ctx.User.HasPermission("PHARMACY.VIEW");

    private static bool CanPrescribe(HttpContext ctx) => ctx.User.HasPermission("PHARMACY.PRESCRIBE");

    /// <summary>A doctor limited to their own patients sees and writes only their own prescriptions.</summary>
    private static bool OwnOnly(HttpContext ctx) => !IsPharmacy(ctx) && PatientEndpoints.LimitToAssignedPatients(ctx);

    private const string ListSql = @"
SELECT TOP 300 rx.PrescriptionID, rx.PrescriptionNo, rx.PrescriptionDate, rx.PrescriptionStatus, rx.Notes,
       rx.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName, rx.DoctorStaffID, doc.FullNameAr AS DoctorName,
       rx.DispensedAt, du.DisplayName AS DispensedBy, iv.IssueVoucherNo, rx.IssueVoucherID, rx.CancelReason,
       (SELECT COUNT(*) FROM pharmacy.PrescriptionItems i WHERE i.PrescriptionID = rx.PrescriptionID) AS ItemsCount
FROM pharmacy.Prescriptions rx
INNER JOIN core.Patients p ON p.PatientID = rx.PatientID
INNER JOIN core.Staff doc ON doc.StaffID = rx.DoctorStaffID
LEFT JOIN sec.Users du ON du.UserID = rx.DispensedByUserID
LEFT JOIN inventory.IssueVouchers iv ON iv.IssueVoucherID = rx.IssueVoucherID
WHERE (@Status IS NULL OR rx.PrescriptionStatus = @Status)
  AND (@PatientID IS NULL OR rx.PatientID = @PatientID)
  AND (@DoctorID IS NULL OR rx.DoctorStaffID = @DoctorID)
  AND (@Search IS NULL OR p.FullNameAr LIKE N'%' + @Search + N'%' OR p.MedicalRecordNo LIKE N'%' + @Search + N'%' OR rx.PrescriptionNo LIKE N'%' + @Search + N'%')
ORDER BY CASE WHEN rx.PrescriptionStatus = N'PENDING' THEN 0 ELSE 1 END, rx.PrescriptionDate DESC;";

    private static async Task<IResult> GetListAsync(HttpContext ctx, Db db, string? status, int? patientId, string? search)
    {
        if (!IsPharmacy(ctx) && !CanPrescribe(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = ListSql;
        cmd.Parameters.AddWithValue("@Status", string.IsNullOrWhiteSpace(status) ? DBNull.Value : status.Trim().ToUpperInvariant());
        cmd.Parameters.AddWithValue("@PatientID", (object?)patientId ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@DoctorID", OwnOnly(ctx) ? StaffId(ctx) : DBNull.Value);
        cmd.Parameters.AddWithValue("@Search", string.IsNullOrWhiteSpace(search) ? DBNull.Value : search.Trim());
        return Results.Ok(new { success = true, data = await ReadAsync(cmd) });
    }

    private static async Task<IResult> GetOneAsync(HttpContext ctx, Db db, long id)
    {
        if (!IsPharmacy(ctx) && !CanPrescribe(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var head = conn.CreateCommand();
        head.CommandText = ListSql.Replace("WHERE (@Status", "WHERE rx.PrescriptionID = @ID AND (@Status");
        head.Parameters.AddWithValue("@ID", id);
        head.Parameters.AddWithValue("@Status", DBNull.Value);
        head.Parameters.AddWithValue("@PatientID", DBNull.Value);
        head.Parameters.AddWithValue("@DoctorID", OwnOnly(ctx) ? StaffId(ctx) : DBNull.Value);
        head.Parameters.AddWithValue("@Search", DBNull.Value);
        var header = (await ReadAsync(head)).FirstOrDefault();
        if (header is null) return Results.NotFound(new { success = false, message = "الوصفة غير موجودة" });
        var pharmacy = await StockLedger.PharmacyLocationAsync(conn, null);
        await using var lines = conn.CreateCommand();
        // Free stock = usable pharmacy balance minus what prepared bags hold, so the pharmacist sees what can go out now.
        lines.CommandText = @"
SELECT pi.PrescriptionItemID, pi.InventoryItemID, itm.ItemCode, itm.ItemNameAr, u.UnitNameAr, pi.Quantity, pi.DoseText, pi.Notes, pi.DispensedQty,
       ISNULL((SELECT SUM(sm.QuantityIn - sm.QuantityOut) FROM inventory.StockMovements sm
               LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = sm.InventoryBatchID
               WHERE sm.InventoryItemID = pi.InventoryItemID AND sm.InventoryLocationID = @Loc
                 AND (b.ExpiryDate IS NULL OR b.ExpiryDate >= CONVERT(date, GETDATE()))), 0)
     - ISNULL((SELECT SUM(bi.Quantity) FROM pharmacy.MonthlyMedicationBagItems bi
               INNER JOIN pharmacy.MonthlyMedicationBags mb ON mb.MedicationBagID = bi.MedicationBagID
               INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID = mb.MedicationBagStatusID
               WHERE bi.InventoryItemID = pi.InventoryItemID AND bi.InventoryLocationID = @Loc AND bi.IsPrepared = 1
                 AND bi.StockMovementID IS NULL AND s.StatusCode IN (N'PREPARED', N'READY')), 0) AS FreeQty
FROM pharmacy.PrescriptionItems pi
INNER JOIN inventory.InventoryItems itm ON itm.InventoryItemID = pi.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = itm.UnitID
WHERE pi.PrescriptionID = @ID
ORDER BY pi.PrescriptionItemID;";
        lines.Parameters.AddWithValue("@ID", id);
        lines.Parameters.AddWithValue("@Loc", pharmacy);
        return Results.Ok(new { success = true, data = new { header, items = await ReadAsync(lines) } });
    }

    private static async Task<IResult> CreateAsync(HttpContext ctx, Db db, PrescriptionInput input)
    {
        if (!CanPrescribe(ctx)) return PermissionExtensions.ForbiddenArabic();
        // A doctor prescribes in their own name; an admin writing on paper's behalf picks the doctor.
        var doctorId = ctx.User.IsInRole("DOCTOR") && StaffId(ctx) > 0 ? StaffId(ctx) : input.DoctorStaffId ?? 0;
        var lines = (input.Items ?? []).Where(l => l.InventoryItemId > 0 || l.Quantity != 0).ToArray();
        var errors = new List<string>();
        if (input.PatientId <= 0) errors.Add("اختر المريض.");
        if (doctorId <= 0) errors.Add("اختر الطبيب الواصف.");
        if (lines.Length == 0) errors.Add("أضف دواء واحدا على الأقل.");
        for (var i = 0; i < lines.Length; i++)
        {
            if (lines[i].InventoryItemId <= 0) errors.Add($"السطر {i + 1}: اختر الدواء.");
            if (lines[i].Quantity <= 0) errors.Add($"السطر {i + 1}: الكمية يجب أن تكون أكبر من صفر.");
        }
        if (lines.GroupBy(l => l.InventoryItemId).Any(g => g.Key > 0 && g.Count() > 1)) errors.Add("الدواء مكرر في الوصفة. اجمع الكمية في سطر واحد.");
        if (errors.Count > 0) return Results.BadRequest(new { success = false, message = string.Join(Environment.NewLine, errors) });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await PatientEndpoints.CanAccessPatientAsync(conn, ctx, input.PatientId))
            return Results.BadRequest(new { success = false, message = "هذا المريض ليس من مرضاك، لا يمكنك كتابة وصفة له." });
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            if (await ScalarAsync(conn, tx, "SELECT COUNT(*) FROM core.Patients WHERE PatientID=@ID", ("@ID", input.PatientId)) == 0)
                throw new BusinessRuleException("المريض غير موجود.");
            if (await ScalarAsync(conn, tx, "SELECT COUNT(*) FROM core.Staff WHERE StaffID=@ID", ("@ID", doctorId)) == 0)
                throw new BusinessRuleException("الطبيب الواصف غير موجود.");
            foreach (var line in lines)
                if (await ScalarAsync(conn, tx, "SELECT COUNT(*) FROM inventory.InventoryItems WHERE InventoryItemID=@ID AND IsActive=1", ("@ID", line.InventoryItemId)) == 0)
                    throw new BusinessRuleException($"الدواء رقم {line.InventoryItemId} غير موجود أو موقوف.");

            var no = await Numbering.NextAsync(conn, "PHARMACY_RX", tx);
            await using var head = conn.CreateCommand();
            head.Transaction = tx;
            head.CommandText = @"
INSERT INTO pharmacy.Prescriptions (PrescriptionNo, PatientID, DoctorStaffID, PrescriptionStatus, Notes, CreatedByUserID)
OUTPUT INSERTED.PrescriptionID
VALUES (@No, @PatientID, @DoctorID, N'PENDING', @Notes, @UserID);";
            head.Parameters.AddWithValue("@No", no);
            head.Parameters.AddWithValue("@PatientID", input.PatientId);
            head.Parameters.AddWithValue("@DoctorID", doctorId);
            head.Parameters.AddWithValue("@Notes", (object?)Clean(input.Notes) ?? DBNull.Value);
            head.Parameters.AddWithValue("@UserID", UserId(ctx));
            var id = Convert.ToInt64(await head.ExecuteScalarAsync());
            foreach (var line in lines)
            {
                await using var ins = conn.CreateCommand();
                ins.Transaction = tx;
                ins.CommandText = "INSERT INTO pharmacy.PrescriptionItems (PrescriptionID, InventoryItemID, Quantity, DoseText, Notes) VALUES (@ID, @Item, @Qty, @Dose, @Notes);";
                ins.Parameters.AddWithValue("@ID", id);
                ins.Parameters.AddWithValue("@Item", line.InventoryItemId);
                ins.Parameters.AddWithValue("@Qty", line.Quantity);
                ins.Parameters.AddWithValue("@Dose", (object?)Clean(line.DoseText) ?? DBNull.Value);
                ins.Parameters.AddWithValue("@Notes", (object?)Clean(line.Notes) ?? DBNull.Value);
                await ins.ExecuteNonQueryAsync();
            }
            await AuditWriter.WriteAsync(conn, ctx, "PRESCRIPTION_CREATE", "pharmacy.Prescriptions", id.ToString(), null, $"{no} patient={input.PatientId} lines={lines.Length}", tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = $"تم إرسال الوصفة {no} إلى الصيدلية.", data = new { prescriptionId = id, prescriptionNo = no } });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<IResult> CancelAsync(HttpContext ctx, Db db, long id, PrescriptionCancelInput input)
    {
        if (!CanPrescribe(ctx) && !ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Trim().Length < 3) return Results.BadRequest(new { success = false, message = "اكتب سبب الإلغاء." });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var (status, doctorId) = await LockAsync(conn, tx, id);
            if (status is null) return Results.NotFound(new { success = false, message = "الوصفة غير موجودة" });
            if (OwnOnly(ctx) && doctorId != StaffId(ctx)) return PermissionExtensions.ForbiddenArabic();
            if (status != "PENDING") return Results.BadRequest(new { success = false, message = "تُلغى الوصفة قبل صرفها فقط." });
            await using var upd = conn.CreateCommand();
            upd.Transaction = tx;
            upd.CommandText = "UPDATE pharmacy.Prescriptions SET PrescriptionStatus=N'CANCELLED', CancelledAt=SYSDATETIME(), CancelledByUserID=@UserID, CancelReason=@Reason WHERE PrescriptionID=@ID;";
            upd.Parameters.AddWithValue("@UserID", UserId(ctx));
            upd.Parameters.AddWithValue("@Reason", input.Reason.Trim());
            upd.Parameters.AddWithValue("@ID", id);
            await upd.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "PRESCRIPTION_CANCEL", "pharmacy.Prescriptions", id.ToString(), status, input.Reason.Trim(), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إلغاء الوصفة." });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<IResult> DispenseAsync(HttpContext ctx, Db db, long id, PrescriptionDispenseInput input)
    {
        if (!ctx.User.HasPermission("PHARMACY.DISPENSE") && !ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.ReceivedByName) || input.ReceivedByName.Trim().Length < 2)
            return Results.BadRequest(new { success = false, message = "اكتب اسم المستلم." });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            // Row lock: a second pharmacist dispensing the same prescription waits, then sees it is no longer pending.
            var (status, doctorId) = await LockAsync(conn, tx, id);
            if (status is null) return Results.NotFound(new { success = false, message = "الوصفة غير موجودة" });
            if (status == "CANCELLED") return Results.BadRequest(new { success = false, message = "الوصفة ملغاة من الطبيب." });
            if (status != "PENDING") return Results.BadRequest(new { success = false, message = "الوصفة صُرفت مسبقا." });

            var info = await ReadAsync(Command(conn, tx, "SELECT PatientID, PrescriptionNo FROM pharmacy.Prescriptions WHERE PrescriptionID=@ID", ("@ID", id)));
            var patientId = Convert.ToInt32(info[0]["patientID"]);
            var rxNo = Convert.ToString(info[0]["prescriptionNo"])!;
            var rxLines = await ReadAsync(Command(conn, tx, "SELECT PrescriptionItemID, InventoryItemID, Quantity, DoseText, Notes FROM pharmacy.PrescriptionItems WHERE PrescriptionID=@ID", ("@ID", id)));

            // Quantities to give: as written unless the pharmacist sent less for a line (0 = not given now).
            var asked = (input.Items ?? []).GroupBy(l => l.PrescriptionItemId).ToDictionary(g => g.Key, g => g.Last().Quantity);
            var errors = new List<string>();
            foreach (var key in asked.Keys)
                if (!rxLines.Any(r => Convert.ToInt64(r["prescriptionItemID"]) == key)) errors.Add($"السطر {key} لا يتبع هذه الوصفة.");
            var give = new List<(long LineId, int ItemId, decimal Qty, decimal Written, string? Dose, string? Notes)>();
            foreach (var r in rxLines)
            {
                var lineId = Convert.ToInt64(r["prescriptionItemID"]);
                var written = Convert.ToDecimal(r["quantity"]);
                var qty = asked.TryGetValue(lineId, out var q) ? q : written;
                if (qty < 0) errors.Add("الكمية لا تكون سالبة.");
                if (qty > written) errors.Add($"لا يُصرف أكثر مما كتبه الطبيب ({written:0.###}).");
                give.Add((lineId, Convert.ToInt32(r["inventoryItemID"]), qty, written, Convert.ToString(r["doseText"]), Convert.ToString(r["notes"])));
            }
            if (give.All(g => g.Qty <= 0)) errors.Add("لا توجد كمية للصرف.");
            if (errors.Count > 0) return Results.BadRequest(new { success = false, message = string.Join(Environment.NewLine, errors.Distinct()) });

            var lines = give.Where(g => g.Qty > 0).Select(g => new PharmacyDispenseLine(g.ItemId, g.Qty, g.Dose, g.Notes)).ToArray();
            var dispenseInput = new PharmacyDispenseInput(patientId, doctorId, rxNo, input.ReceivedByName, input.ReceiverRelationship,
                "وصفة إلكترونية " + rxNo + (string.IsNullOrWhiteSpace(input.Notes) ? "" : " - " + input.Notes.Trim()), lines);
            var (issueId, issueNo) = await PharmacyEndpoints.DispenseCoreAsync(conn, tx, ctx, dispenseInput, lines, "PRESCRIPTION_DISPENSE");

            foreach (var g in give)
                await Command(conn, tx, "UPDATE pharmacy.PrescriptionItems SET DispensedQty=@Q WHERE PrescriptionItemID=@ID", ("@Q", g.Qty), ("@ID", g.LineId)).ExecuteNonQueryAsync();
            var partial = give.Any(g => g.Qty < g.Written);
            await Command(conn, tx, @"
UPDATE pharmacy.Prescriptions SET PrescriptionStatus=@S, IssueVoucherID=@Issue, DispensedAt=SYSDATETIME(), DispensedByUserID=@UserID
WHERE PrescriptionID=@ID;", ("@S", partial ? "PARTIAL" : "DISPENSED"), ("@Issue", issueId), ("@UserID", UserId(ctx)), ("@ID", id)).ExecuteNonQueryAsync();
            await tx.CommitAsync();
            return Results.Ok(new
            {
                success = true,
                message = partial ? $"تم صرف الوصفة {rxNo} جزئيا بالسند {issueNo}، وأُغلقت الوصفة." : $"تم صرف الوصفة {rxNo} بالسند {issueNo}.",
                data = new { issueVoucherId = issueId, issueNo, partial }
            });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<(string? Status, int DoctorId)> LockAsync(SqlConnection conn, SqlTransaction tx, long id)
    {
        await using var cmd = Command(conn, tx, "SELECT PrescriptionStatus, DoctorStaffID FROM pharmacy.Prescriptions WITH (UPDLOCK, HOLDLOCK) WHERE PrescriptionID=@ID", ("@ID", id));
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return (null, 0);
        return (reader.GetString(0), reader.GetInt32(1));
    }

    private static SqlCommand Command(SqlConnection conn, SqlTransaction tx, string sql, params (string Name, object? Value)[] args)
    {
        var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var (name, value) in args) cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
        return cmd;
    }

    private static async Task<int> ScalarAsync(SqlConnection conn, SqlTransaction tx, string sql, params (string Name, object? Value)[] args)
    {
        await using var cmd = Command(conn, tx, sql, args);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();
    private static int StaffId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("staff_id")?.Value ?? "0");
    private static int UserId(HttpContext ctx) =>
        int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");

    private static async Task<List<Dictionary<string, object?>>> ReadAsync(SqlCommand cmd)
    {
        var result = new List<Dictionary<string, object?>>();
        await using (cmd)
        await using (var reader = await cmd.ExecuteReaderAsync())
        {
            while (await reader.ReadAsync())
            {
                var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
                for (var i = 0; i < reader.FieldCount; i++)
                {
                    var name = reader.GetName(i);
                    row[char.ToLowerInvariant(name[0]) + name[1..]] = reader.IsDBNull(i) ? null : reader.GetValue(i);
                }
                result.Add(row);
            }
        }
        return result;
    }
}
