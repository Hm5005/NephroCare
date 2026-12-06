using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public sealed record PharmacyRequestLine(int InventoryItemId, decimal Quantity, string? Notes);
public sealed record PharmacyRequestInput(string? Notes, PharmacyRequestLine[]? Items);
public sealed record PharmacyDispenseLine(int InventoryItemId, decimal Quantity, string? DoseText, string? Notes);
public sealed record PharmacyDispenseInput(int PatientId, int? DoctorStaffId, string? PrescriptionRef, string? ReceivedByName, string? ReceiverRelationship, string? Notes, PharmacyDispenseLine[]? Items);

/// <summary>
/// The pharmacy as its own section: it sees only its own stock and is loaded from the main store.
/// A load request is a DRAFT transfer voucher main store -> pharmacy; the store keeper approves it in the
/// stores section, which moves the batches with their expiry. The pharmacy never receives from suppliers.
/// </summary>
public static class PharmacyEndpoints
{
    public static IEndpointRouteBuilder MapPharmacyEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/pharmacy").RequireAuthorization().WithTags("Pharmacy");
        group.MapGet("/stock", GetStockAsync);
        group.MapGet("/requests", GetRequestsAsync);
        group.MapPost("/requests", CreateRequestAsync);
        group.MapGet("/dispenses", GetDispensesAsync);
        group.MapGet("/dispenses/{id:long}", GetDispenseAsync);
        group.MapPost("/dispenses", CreateDispenseAsync);
        return app;
    }

    private static async Task<IResult> GetStockAsync(HttpContext ctx, Db db, string? search)
    {
        // The prescribing doctor sees what the pharmacy has (quantities only, no cost) while writing the monthly prescription.
        if (!ctx.User.HasPermission("PHARMACY.VIEW") && !ctx.User.HasPermission("PHARMACY.MANAGE") && !ctx.User.HasPermission("PHARMACY.MONTHLY_PRESCRIPTION") && !ctx.User.HasPermission("PHARMACY.PRESCRIBE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var pharmacy = await StockLedger.PharmacyLocationAsync(conn, null);
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
;WITH Bal AS
(
    SELECT sm.InventoryItemID, sm.InventoryBatchID, SUM(sm.QuantityIn - sm.QuantityOut) AS Qty
    FROM inventory.StockMovements sm
    WHERE sm.InventoryLocationID = @Loc
    GROUP BY sm.InventoryItemID, sm.InventoryBatchID
    HAVING SUM(sm.QuantityIn - sm.QuantityOut) <> 0
),
Reserved AS
(
    SELECT bi.InventoryItemID, SUM(bi.Quantity) AS Qty
    FROM pharmacy.MonthlyMedicationBagItems bi
    INNER JOIN pharmacy.MonthlyMedicationBags b ON b.MedicationBagID = bi.MedicationBagID
    INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID = b.MedicationBagStatusID
    WHERE bi.InventoryLocationID = @Loc AND bi.IsPrepared = 1 AND bi.StockMovementID IS NULL AND s.StatusCode IN (N'PREPARED', N'READY')
    GROUP BY bi.InventoryItemID
)
SELECT i.InventoryItemID, i.ItemCode, i.ItemNameAr, u.UnitNameAr,
       SUM(CASE WHEN bt.ExpiryDate IS NULL OR bt.ExpiryDate >= CONVERT(date, GETDATE()) THEN ISNULL(b.Qty, 0) ELSE 0 END) AS UsableQty,
       SUM(CASE WHEN bt.ExpiryDate < CONVERT(date, GETDATE()) THEN ISNULL(b.Qty, 0) ELSE 0 END) AS ExpiredQty,
       MAX(ISNULL(r.Qty, 0)) AS ReservedQty,
       MIN(CASE WHEN ISNULL(b.Qty, 0) > 0 AND bt.ExpiryDate >= CONVERT(date, GETDATE()) THEN bt.ExpiryDate END) AS NearestExpiry,
       i.ReorderPointQty
FROM inventory.InventoryItems i
LEFT JOIN Bal b ON b.InventoryItemID = i.InventoryItemID
LEFT JOIN inventory.InventoryBatches bt ON bt.InventoryBatchID = b.InventoryBatchID
LEFT JOIN Reserved r ON r.InventoryItemID = i.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
WHERE i.IsActive = 1
  AND (@Search IS NULL OR i.ItemNameAr LIKE N'%' + @Search + N'%' OR i.ItemCode LIKE N'%' + @Search + N'%')
GROUP BY i.InventoryItemID, i.ItemCode, i.ItemNameAr, u.UnitNameAr, i.ReorderPointQty
ORDER BY i.ItemNameAr;";
        cmd.Parameters.AddWithValue("@Loc", pharmacy);
        cmd.Parameters.AddWithValue("@Search", string.IsNullOrWhiteSpace(search) ? DBNull.Value : search.Trim());
        var rows = await ReadAsync(cmd);
        foreach (var r in rows)
            r["freeQty"] = Convert.ToDecimal(r["usableQty"] ?? 0m) - Convert.ToDecimal(r["reservedQty"] ?? 0m);
        return Results.Ok(new { success = true, data = new { pharmacyLocationId = pharmacy, items = rows } });
    }

    private static async Task<IResult> GetRequestsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("PHARMACY.VIEW") && !ctx.User.HasPermission("PHARMACY.REQUEST")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var pharmacy = await StockLedger.PharmacyLocationAsync(conn, null);
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200 v.TransferVoucherID, v.TransferVoucherNo, v.TransferDate, v.TransferStatus, v.Notes, v.ApprovedAt,
       fl.LocationNameAr AS FromLocation, COUNT(i.TransferVoucherItemID) AS ItemsCount,
       SUM(i.Quantity) AS TotalQty
FROM inventory.TransferVouchers v
LEFT JOIN inventory.InventoryLocations fl ON fl.InventoryLocationID = v.FromLocationID
LEFT JOIN inventory.TransferVoucherItems i ON i.TransferVoucherID = v.TransferVoucherID
WHERE v.ToLocationID = @Loc
GROUP BY v.TransferVoucherID, v.TransferVoucherNo, v.TransferDate, v.TransferStatus, v.Notes, v.ApprovedAt, fl.LocationNameAr
ORDER BY v.TransferDate DESC;";
        cmd.Parameters.AddWithValue("@Loc", pharmacy);
        return Results.Ok(new { success = true, data = await ReadAsync(cmd) });
    }

    private static async Task<IResult> CreateRequestAsync(HttpContext ctx, Db db, PharmacyRequestInput input)
    {
        if (!ctx.User.HasPermission("PHARMACY.REQUEST") && !ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var lines = (input.Items ?? []).Where(l => l.InventoryItemId > 0 || l.Quantity != 0).ToArray();
        var errors = new List<string>();
        if (lines.Length == 0) errors.Add("أضف صنفا واحدا على الأقل.");
        for (var i = 0; i < lines.Length; i++)
        {
            if (lines[i].InventoryItemId <= 0) errors.Add($"السطر {i + 1}: اختر الصنف.");
            if (lines[i].Quantity <= 0) errors.Add($"السطر {i + 1}: الكمية يجب أن تكون أكبر من صفر.");
        }
        if (lines.GroupBy(l => l.InventoryItemId).Any(g => g.Key > 0 && g.Count() > 1)) errors.Add("الصنف مكرر في الطلب. اجمع الكمية في سطر واحد.");
        if (errors.Count > 0) return Results.BadRequest(new { success = false, message = string.Join(Environment.NewLine, errors) });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var pharmacy = await StockLedger.PharmacyLocationAsync(conn, tx);
            var store = await StockLedger.MainStoreAsync(conn, tx);
            foreach (var line in lines)
            {
                await using var chk = conn.CreateCommand();
                chk.Transaction = tx;
                chk.CommandText = "SELECT COUNT(*) FROM inventory.InventoryItems WHERE InventoryItemID=@ID AND IsActive=1;";
                chk.Parameters.AddWithValue("@ID", line.InventoryItemId);
                if (Convert.ToInt32(await chk.ExecuteScalarAsync()) == 0)
                    throw new BusinessRuleException($"الصنف رقم {line.InventoryItemId} غير موجود أو موقوف.");
            }
            var no = await Numbering.NextAsync(conn, "TRANSFER", tx);
            await using var head = conn.CreateCommand();
            head.Transaction = tx;
            head.CommandText = @"
INSERT INTO inventory.TransferVouchers (TransferVoucherNo, FromLocationID, ToLocationID, TransferDate, TransferStatus, Notes, CreatedByUserID)
OUTPUT INSERTED.TransferVoucherID
VALUES (@No, @From, @To, SYSDATETIME(), N'DRAFT', @Notes, @UserID);";
            head.Parameters.AddWithValue("@No", no);
            head.Parameters.AddWithValue("@From", store);
            head.Parameters.AddWithValue("@To", pharmacy);
            head.Parameters.AddWithValue("@Notes", "طلب تحميل الصيدلية" + (string.IsNullOrWhiteSpace(input.Notes) ? "" : " - " + input.Notes.Trim()));
            head.Parameters.AddWithValue("@UserID", UserId(ctx));
            var id = Convert.ToInt64(await head.ExecuteScalarAsync());
            foreach (var line in lines)
            {
                await using var ins = conn.CreateCommand();
                ins.Transaction = tx;
                ins.CommandText = @"
INSERT INTO inventory.TransferVoucherItems (TransferVoucherID, InventoryItemID, Quantity, UnitID, Notes)
SELECT @ID, InventoryItemID, @Qty, UnitID, @Notes FROM inventory.InventoryItems WHERE InventoryItemID = @ItemID;";
                ins.Parameters.AddWithValue("@ID", id);
                ins.Parameters.AddWithValue("@ItemID", line.InventoryItemId);
                ins.Parameters.AddWithValue("@Qty", line.Quantity);
                ins.Parameters.AddWithValue("@Notes", (object?)line.Notes ?? DBNull.Value);
                await ins.ExecuteNonQueryAsync();
            }
            await AuditWriter.WriteAsync(conn, ctx, "PHARMACY_LOAD_REQUEST", "inventory.TransferVouchers", id.ToString(), null, no, tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = $"تم إرسال طلب التحميل رقم {no} إلى المخزن الرئيسي، ويصبح الرصيد في الصيدلية بعد اعتماد أمين المخزن.", data = new { voucherId = id, voucherNo = no } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    // ---------------------------------------------------------------- direct dispense
    // A single prescription dispensed at the pharmacy window, outside the monthly bag. It is an issue voucher
    // of type PHARMACY_DIRECT from the pharmacy, created and approved at once: FEFO, no expired batches, and
    // never touching stock reserved for prepared bags. Returns go through the normal return-from-issue path.

    private const string DirectType = "PHARMACY_DIRECT";

    private static bool CanSeeDispenses(HttpContext ctx) =>
        ctx.User.HasPermission("PHARMACY.VIEW") || ctx.User.HasPermission("PHARMACY.DISPENSE") || ctx.User.HasPermission("PHARMACY.MANAGE");

    private static bool CanSeeCost(HttpContext ctx) =>
        ctx.User.HasPermission("PHARMACY.BAG.COST") || ctx.User.HasPermission("PHARMACY.MANAGE");

    private static async Task<IResult> GetDispensesAsync(HttpContext ctx, Db db, DateOnly? from, DateOnly? to, string? search)
    {
        if (!CanSeeDispenses(ctx)) return PermissionExtensions.ForbiddenArabic();
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddDays(-30))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 300 v.IssueVoucherID, v.IssueVoucherNo, v.IssueDate, v.IssueStatus, v.PrescriptionRef,
       v.ReceivedByName, v.ReceiverRelationship, v.Notes, v.TotalCost,
       p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName, doc.FullNameAr AS DoctorName,
       u.DisplayName AS DispensedBy,
       (SELECT COUNT(*) FROM inventory.IssueVoucherItems i WHERE i.IssueVoucherID = v.IssueVoucherID) AS ItemsCount,
       ISNULL((SELECT SUM(ri.Quantity) FROM inventory.ReturnVoucherItems ri
               INNER JOIN inventory.ReturnVouchers rv ON rv.ReturnVoucherID = ri.ReturnVoucherID
               WHERE rv.SourceIssueVoucherID = v.IssueVoucherID AND rv.ReturnStatus = N'APPROVED'), 0) AS ReturnedQty
FROM inventory.IssueVouchers v
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID = v.DoctorStaffID
LEFT JOIN sec.Users u ON u.UserID = v.IssuedByUserID
WHERE v.IssueTypeCode = @Type
  AND v.IssueDate BETWEEN @From AND @To
  AND (@Search IS NULL OR p.FullNameAr LIKE N'%' + @Search + N'%' OR p.MedicalRecordNo LIKE N'%' + @Search + N'%'
       OR v.IssueVoucherNo LIKE N'%' + @Search + N'%' OR v.PrescriptionRef LIKE N'%' + @Search + N'%')
ORDER BY v.IssueDate DESC;";
        cmd.Parameters.AddWithValue("@Type", DirectType);
        cmd.Parameters.AddWithValue("@From", fromDate);
        cmd.Parameters.AddWithValue("@To", toDate);
        cmd.Parameters.AddWithValue("@Search", string.IsNullOrWhiteSpace(search) ? DBNull.Value : search.Trim());
        var rows = await ReadAsync(cmd);
        if (!CanSeeCost(ctx)) foreach (var r in rows) r.Remove("totalCost");
        return Results.Ok(new { success = true, data = rows });
    }

    private static async Task<IResult> GetDispenseAsync(HttpContext ctx, Db db, long id)
    {
        if (!CanSeeDispenses(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var head = conn.CreateCommand();
        head.CommandText = @"
SELECT v.IssueVoucherID, v.IssueVoucherNo, v.IssueDate, v.IssueStatus, v.PrescriptionRef, v.ReceivedByName, v.ReceiverRelationship,
       v.Notes, v.TotalCost, p.MedicalRecordNo, p.FullNameAr AS PatientName, doc.FullNameAr AS DoctorName, u.DisplayName AS DispensedBy
FROM inventory.IssueVouchers v
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID = v.DoctorStaffID
LEFT JOIN sec.Users u ON u.UserID = v.IssuedByUserID
WHERE v.IssueVoucherID = @ID AND v.IssueTypeCode = @Type;";
        head.Parameters.AddWithValue("@ID", id);
        head.Parameters.AddWithValue("@Type", DirectType);
        var header = (await ReadAsync(head)).FirstOrDefault();
        if (header is null) return Results.NotFound(new { success = false, message = "سند الصرف غير موجود" });
        await using var lines = conn.CreateCommand();
        lines.CommandText = @"
SELECT ii.IssueVoucherItemID, itm.ItemCode, itm.ItemNameAr, un.UnitNameAr, ii.Quantity, ii.DoseText, ii.Notes, ii.UnitCost,
       ii.BatchNoSnapshot AS BatchNo, ii.ExpiryDateSnapshot AS ExpiryDate
FROM inventory.IssueVoucherItems ii
INNER JOIN inventory.InventoryItems itm ON itm.InventoryItemID = ii.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure un ON un.UnitID = itm.UnitID
WHERE ii.IssueVoucherID = @ID
ORDER BY ii.IssueVoucherItemID;";
        lines.Parameters.AddWithValue("@ID", id);
        var items = await ReadAsync(lines);
        if (!CanSeeCost(ctx))
        {
            header.Remove("totalCost");
            foreach (var r in items) r.Remove("unitCost");
        }
        return Results.Ok(new { success = true, data = new { header, items } });
    }

    private static async Task<IResult> CreateDispenseAsync(HttpContext ctx, Db db, PharmacyDispenseInput input)
    {
        if (!ctx.User.HasPermission("PHARMACY.DISPENSE") && !ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var lines = (input.Items ?? []).Where(l => l.InventoryItemId > 0 || l.Quantity != 0).ToArray();
        var errors = new List<string>();
        if (input.PatientId <= 0) errors.Add("اختر المريض.");
        if (input.DoctorStaffId is null or <= 0) errors.Add("اختر الطبيب الواصف.");
        if (string.IsNullOrWhiteSpace(input.ReceivedByName) || input.ReceivedByName.Trim().Length < 2) errors.Add("اكتب اسم المستلم.");
        if (lines.Length == 0) errors.Add("أضف صنفا واحدا على الأقل.");
        for (var i = 0; i < lines.Length; i++)
        {
            if (lines[i].InventoryItemId <= 0) errors.Add($"السطر {i + 1}: اختر الصنف.");
            if (lines[i].Quantity <= 0) errors.Add($"السطر {i + 1}: الكمية يجب أن تكون أكبر من صفر.");
        }
        if (lines.GroupBy(l => l.InventoryItemId).Any(g => g.Key > 0 && g.Count() > 1)) errors.Add("الصنف مكرر في الوصفة. اجمع الكمية في سطر واحد.");
        if (errors.Count > 0) return Results.BadRequest(new { success = false, message = string.Join(Environment.NewLine, errors) });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var (id, no) = await DispenseCoreAsync(conn, tx, ctx, input, lines, "PHARMACY_DIRECT_DISPENSE");
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = $"تم الصرف بالسند {no} وخصم الأصناف من رصيد الصيدلية.", data = new { issueVoucherId = id, issueNo = no } });
        }
        catch
        {
            try { await tx.RollbackAsync(); } catch { }
            throw;
        }
    }

    /// <summary>
    /// Posts one pharmacy dispense inside the caller's transaction: an approved PHARMACY_DIRECT issue voucher from the
    /// pharmacy (FEFO, no expired batches, never the stock reserved for prepared bags) with receiver and prescription
    /// reference. Used by the direct dispense and by dispensing an electronic prescription.
    /// </summary>
    internal static async Task<(long Id, string No)> DispenseCoreAsync(SqlConnection conn, SqlTransaction tx, HttpContext ctx, PharmacyDispenseInput input, PharmacyDispenseLine[] lines, string auditAction)
    {
        await using var pat = conn.CreateCommand();
        pat.Transaction = tx;
        pat.CommandText = "SELECT CurrentTreatmentGroupID FROM core.Patients WHERE PatientID=@ID;";
        pat.Parameters.AddWithValue("@ID", input.PatientId);
        await using var patReader = await pat.ExecuteReaderAsync();
        if (!await patReader.ReadAsync()) throw new BusinessRuleException("المريض غير موجود.");
        int? groupId = patReader.IsDBNull(0) ? null : Convert.ToInt32(patReader.GetValue(0));
        await patReader.CloseAsync();

        await using var doc = conn.CreateCommand();
        doc.Transaction = tx;
        doc.CommandText = "SELECT COUNT(*) FROM core.Staff WHERE StaffID=@ID;";
        doc.Parameters.AddWithValue("@ID", input.DoctorStaffId!.Value);
        if (Convert.ToInt32(await doc.ExecuteScalarAsync()) == 0) throw new BusinessRuleException("الطبيب الواصف غير موجود.");

        var units = new Dictionary<int, int?>();
        foreach (var line in lines)
        {
            await using var chk = conn.CreateCommand();
            chk.Transaction = tx;
            chk.CommandText = "SELECT UnitID FROM inventory.InventoryItems WHERE InventoryItemID=@ID AND IsActive=1;";
            chk.Parameters.AddWithValue("@ID", line.InventoryItemId);
            var unit = await chk.ExecuteScalarAsync();
            if (unit is null) throw new BusinessRuleException($"الصنف رقم {line.InventoryItemId} غير موجود أو موقوف.");
            units[line.InventoryItemId] = unit is DBNull ? null : Convert.ToInt32(unit);
        }

        var pharmacy = await StockLedger.PharmacyLocationAsync(conn, tx);
        var issueInput = new IssueVoucherInput(
            DirectType, input.PatientId, null, input.DoctorStaffId, groupId, pharmacy,
            "صرف مباشر من الصيدلية" + (string.IsNullOrWhiteSpace(input.Notes) ? "" : " - " + input.Notes.Trim()),
            lines.Select(l => new IssueVoucherItemInput(l.InventoryItemId, null, Clean(l.DoseText), l.Quantity, units[l.InventoryItemId], null, Clean(l.Notes))).ToArray());
        var no = await Numbering.NextAsync(conn, "ISSUE_VOUCHER", tx);
        var id = await OperationsEndpoints.CreateIssueVoucherDraftCoreAsync(conn, tx, ctx, issueInput, no, DirectType, null);
        await OperationsEndpoints.ApproveIssueVoucherCoreAsync(conn, tx, ctx, id, null);

        await using var upd = conn.CreateCommand();
        upd.Transaction = tx;
        upd.CommandText = "UPDATE inventory.IssueVouchers SET ReceivedByName=@Name, ReceiverRelationship=@Rel, PrescriptionRef=@Ref WHERE IssueVoucherID=@ID;";
        upd.Parameters.AddWithValue("@Name", input.ReceivedByName!.Trim());
        upd.Parameters.AddWithValue("@Rel", (object?)Clean(input.ReceiverRelationship) ?? DBNull.Value);
        upd.Parameters.AddWithValue("@Ref", (object?)Clean(input.PrescriptionRef) ?? DBNull.Value);
        upd.Parameters.AddWithValue("@ID", id);
        await upd.ExecuteNonQueryAsync();

        await AuditWriter.WriteAsync(conn, ctx, auditAction, "inventory.IssueVouchers", id.ToString(), null, $"{no} patient={input.PatientId} receiver={input.ReceivedByName!.Trim()}", tx);
        return (id, no);
    }

    private static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    private static int UserId(HttpContext ctx) =>
        int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");

    private static async Task<List<Dictionary<string, object?>>> ReadAsync(SqlCommand cmd)
    {
        var result = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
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
        return result;
    }
}
