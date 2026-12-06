using System.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class LabEndpoints
{
    public static IEndpointRouteBuilder MapLabEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/lab").RequireAuthorization().WithTags("Laboratory");

        group.MapGet("/lookups", GetLookupsAsync);
        group.MapGet("/orders", GetOrdersAsync);
        group.MapGet("/orders/{id:long}", GetOrderAsync);
        group.MapGet("/orders/{id:long}/official-report", GetOfficialReportAsync);
        group.MapGet("/orders/{id:long}/urine-es", GetUrineEsAsync);
        group.MapGet("/orders/{id:long}/composite/{testCode}", GetCompositeAsync);
        group.MapPost("/orders", CreateOrderAsync);
        group.MapPut("/orders/{id:long}/results", SaveResultsAsync);
        group.MapPut("/orders/{id:long}/urine-es", SaveUrineEsAsync);
        group.MapPut("/orders/{id:long}/composite/{testCode}", SaveCompositeAsync);
        group.MapPut("/orders/{id:long}/approve", ApproveOrderResultsAsync);
        group.MapPost("/orders/{id:long}/tests", AddTestToOrderAsync);
        group.MapDelete("/orders/{id:long}/tests/{labOrderTestId:long}", CancelOrderTestAsync);
        group.MapDelete("/orders/{id:long}", CancelOrderAsync);

        return app;
    }

    private static async Task<IResult> GetLookupsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("LAB.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new LabLookups(
            await LoadTestsAsync(conn),
            await LoadLookupAsync(conn, "SELECT SampleTypeID, SampleTypeCode, SampleTypeNameAr FROM ref.SampleTypes WHERE IsActive = 1 ORDER BY SampleTypeID"),
            await LoadLookupAsync(conn, @"
SELECT TOP 200 CAST(ds.DialysisSessionID AS int), ds.SessionNo, p.FullNameAr + N' - ' + CONVERT(NVARCHAR(10), ds.SessionDate, 120)
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
WHERE ds.SessionStatusID = 6
ORDER BY ds.SessionDate DESC, ds.DialysisSessionID DESC"));
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> GetOrdersAsync(HttpContext ctx, Db db, string? search, string? status, bool? criticalOnly, DateOnly? from, DateOnly? to)
    {
        if (!ctx.User.HasPermission("LAB.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200 o.LabOrderID, o.LabOrderNo,
       COALESCE(o.PatientNameSnapshot, p.FullNameAr) AS PatientName,
       COALESCE(o.PatientMedicalRecordNoSnapshot, p.MedicalRecordNo) AS MedicalRecordNo,
       ds.SessionNo, o.OrderedAt, o.OrderStatus, o.PriorityCode,
       COUNT(ot.LabOrderTestID) AS TestCount,
       SUM(CASE WHEN r.LabResultID IS NULL THEN 0 ELSE 1 END) AS ResultedCount
FROM lab.LabOrders o
INNER JOIN core.Patients p ON p.PatientID = o.PatientID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
LEFT JOIN lab.LabOrderTests ot ON ot.LabOrderID = o.LabOrderID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
WHERE (@Status IS NULL OR o.OrderStatus = @Status)
  AND (@Search IS NULL OR p.FullNameAr LIKE @Like OR p.MedicalRecordNo LIKE @Like OR o.LabOrderNo LIKE @Like)
  AND (@CriticalOnly IS NULL OR EXISTS (SELECT 1 FROM lab.LabResults cr WHERE cr.LabOrderID = o.LabOrderID AND cr.IsCritical = 1))
  AND (@From IS NULL OR o.OrderedAt >= @From)
  AND (@To IS NULL OR o.OrderedAt < DATEADD(day, 1, @To))
GROUP BY o.LabOrderID, o.LabOrderNo, o.PatientNameSnapshot, p.FullNameAr, o.PatientMedicalRecordNoSnapshot,
         p.MedicalRecordNo, ds.SessionNo, o.OrderedAt, o.OrderStatus, o.PriorityCode
ORDER BY o.OrderedAt DESC;";
        var term = string.IsNullOrWhiteSpace(search) ? null : search.Trim();
        cmd.Parameters.AddWithValue("@Search", (object?)term ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Like", $"%{term}%");
        cmd.Parameters.AddWithValue("@Status", string.IsNullOrWhiteSpace(status) ? DBNull.Value : status.Trim());
        cmd.Parameters.AddWithValue("@CriticalOnly", criticalOnly == true ? 1 : DBNull.Value);
        cmd.Parameters.AddWithValue("@From", from.HasValue ? from.Value.ToDateTime(TimeOnly.MinValue) : DBNull.Value);
        cmd.Parameters.AddWithValue("@To", to.HasValue ? to.Value.ToDateTime(TimeOnly.MinValue) : DBNull.Value);

        var result = new List<LabOrderListItem>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new LabOrderListItem(
                reader.GetInt64(0),
                reader.GetString(1),
                reader.GetString(2),
                ReadString(reader, 3),
                ReadString(reader, 4),
                reader.GetDateTime(5),
                reader.GetString(6),
                reader.GetString(7),
                reader.GetInt32(8),
                reader.IsDBNull(9) ? 0 : reader.GetInt32(9)));
        }

        return Results.Ok(new { success = true, data = result });
    }

    private static async Task<IResult> GetOrderAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("LAB.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var order = await FindOrderAsync(conn, id);
        return order is null
            ? Results.NotFound(new { success = false, message = "طلب التحليل غير موجود" })
            : Results.Ok(new { success = true, data = order });
    }

    private static async Task<IResult> GetOfficialReportAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("LAB.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var header = await LoadOfficialReportHeaderAsync(conn, id);
        if (header is null)
            return Results.NotFound(new { success = false, message = "طلب التحاليل غير موجود" });

        var tests = await LoadOfficialReportTestsAsync(conn, id);
        return Results.Ok(new { success = true, data = new LabOfficialReport(header, tests) });
    }

    private static async Task<IResult> GetUrineEsAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("LAB.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var header = await LoadUrineEsHeaderAsync(conn, id);
        if (header is null)
            return Results.NotFound(new { success = false, message = "تحليل Urine E/S غير موجود ضمن هذا الطلب" });

        var components = await LoadUrineEsComponentsAsync(conn, header.LabOrderTestId, header.LabResultId);
        var previous = await LoadPreviousUrineEsResultsAsync(conn, header.PatientId, header.LabOrderId);
        return Results.Ok(new { success = true, data = new UrineEsResultResponse(header, components, previous) });
    }

    private static async Task<IResult> GetCompositeAsync(HttpContext ctx, Db db, long id, string testCode)
    {
        if (!ctx.User.HasPermission("LAB.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var normalizedCode = NormalizeTestCode(testCode);
        var header = await LoadCompositeHeaderAsync(conn, id, normalizedCode);
        if (header is null)
            return Results.NotFound(new { success = false, message = $"التحليل المركب {normalizedCode} غير موجود ضمن هذا الطلب" });

        var components = await LoadUrineEsComponentsAsync(conn, header.LabOrderTestId, header.LabResultId);
        var previous = await LoadPreviousCompositeResultsAsync(conn, header.PatientId, header.LabOrderId, normalizedCode);
        return Results.Ok(new { success = true, data = new UrineEsResultResponse(header, components, previous) });
    }

    private static async Task<IResult> CreateOrderAsync(HttpContext ctx, Db db, SaveLabOrderRequest request)
    {
        if (!ctx.User.HasPermission("LAB.MANAGE") && !ctx.User.HasPermission("SESSION.ORDERS"))
            return PermissionExtensions.ForbiddenArabic();
        if (request.DialysisSessionId <= 0)
            return Results.BadRequest(new { success = false, message = "اختيار الجلسة مطلوب" });
        if (request.LabTestIds.Count == 0)
            return Results.BadRequest(new { success = false, message = "اختر تحليلًا واحدًا على الأقل" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var session = await GetSessionPatientAsync(conn, (SqlTransaction)tx, request.DialysisSessionId);
            if (session is null)
            {
                await tx.RollbackAsync();
                return Results.BadRequest(new { success = false, message = "الجلسة غير موجودة" });
            }
            if (session.Value.SessionStatusId != 6)
            {
                await tx.RollbackAsync();
                return Results.BadRequest(new { success = false, message = "لا يمكن إنشاء طلب تحاليل إلا على جلسة مفتوحة. افتح جلسة المريض أولًا من شاشة مرضى اليوم." });
            }

            var orderId = await InsertOrderAsync(conn, (SqlTransaction)tx, request, session.Value, GetUserId(ctx));
            await InsertOrderTestsAsync(conn, (SqlTransaction)tx, orderId, request.LabTestIds);
            await AuditWriter.WriteAsync(conn, ctx, "LAB_ORDER_CREATE", "lab.LabOrders", orderId.ToString(), null, $"Session={request.DialysisSessionId};Tests={request.LabTestIds.Count}", (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Created($"/api/lab/orders/{orderId}", new { success = true, message = "تم إنشاء طلب التحاليل", data = new { labOrderId = orderId } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> SaveResultsAsync(HttpContext ctx, Db db, long id, SaveLabResultsRequest request)
    {
        if (!ctx.User.HasPermission("LAB.RESULTS")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var blocked = await GuardApprovedEditAsync(ctx, conn, (SqlTransaction)tx, id, null, request.EditReason);
            if (blocked is not null) { await tx.RollbackAsync(); return blocked; }
            foreach (var item in request.Results)
                await UpsertResultAsync(conn, (SqlTransaction)tx, id, item, GetUserId(ctx));

            await using var finish = conn.CreateCommand();
            finish.Transaction = (SqlTransaction)tx;
            finish.CommandText = @"
UPDATE lab.LabOrders
SET OrderStatus = N'RESULTED',
    ResultedAt = SYSDATETIME()
WHERE LabOrderID = @LabOrderID;";
            finish.Parameters.AddWithValue("@LabOrderID", id);
            await finish.ExecuteNonQueryAsync();
            await SyncInfectionResultsFromLabOrderAsync(conn, (SqlTransaction)tx, ctx, id, approveOnly: false);
            await AuditWriter.WriteAsync(conn, ctx, "LAB_RESULTS_SAVE", "lab.LabOrders", id.ToString(), null, $"Results={request.Results.Count}", (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = ctx.Items.ContainsKey("LabApprovedEdit") ? "تم حفظ التعديل وسُجل في سجل التدقيق، والنتيجة الآن بانتظار إعادة الاعتماد" : "تم حفظ نتائج التحاليل" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> SaveUrineEsAsync(HttpContext ctx, Db db, long id, SaveUrineEsRequest request)
    {
        if (!ctx.User.HasPermission("LAB.RESULTS")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var orderTest = await GetCompositeOrderTestAsync(conn, (SqlTransaction)tx, id, "URINE_ES");
            if (orderTest is null)
            {
                await tx.RollbackAsync();
                return Results.NotFound(new { success = false, message = "تحليل Urine E/S غير موجود في هذا الطلب" });
            }
            var blocked = await GuardApprovedEditAsync(ctx, conn, (SqlTransaction)tx, id, orderTest.Value.LabOrderTestId, request.EditReason)
                          ?? GuardSelfApproval(ctx, request.ResultStatus);
            if (blocked is not null) { await tx.RollbackAsync(); return blocked; }

            var defs = await LoadComponentDefinitionsAsync(conn, (SqlTransaction)tx, orderTest.Value.LabTestId);
            var values = request.Components.ToDictionary(x => x.LabTestComponentId);
            var missing = defs
                .Where(d => d.IsRequired)
                .Where(d => !values.TryGetValue(d.LabTestComponentId, out var v) || (v.NumericValue is null && string.IsNullOrWhiteSpace(v.TextValue)))
                .Select(d => d.ComponentNameAr)
                .ToArray();
            if (missing.Length > 0)
            {
                await tx.RollbackAsync();
                return Results.BadRequest(new { success = false, message = "حقول مطلوبة ناقصة: " + string.Join(", ", missing) });
            }

            var evaluated = defs.Select(d =>
            {
                values.TryGetValue(d.LabTestComponentId, out var value);
                var flags = EvaluateComponent(d, value?.NumericValue, value?.TextValue);
                return (Definition: d, Value: value, flags.IsCritical, flags.IsAbnormal);
            }).ToArray();

            var userId = GetUserId(ctx);
            var staffId = GetStaffId(ctx);
            var labResultId = await EnsureCompositeResultAsync(
                conn,
                (SqlTransaction)tx,
                orderTest.Value,
                request,
                evaluated.Any(x => x.IsCritical),
                evaluated.Any(x => x.IsAbnormal),
                userId,
                staffId);

            foreach (var item in evaluated)
                await UpsertComponentAsync(conn, (SqlTransaction)tx, labResultId, orderTest.Value.LabOrderTestId, item.Definition.LabTestComponentId,
                    item.Value?.NumericValue, item.Value?.TextValue, item.IsCritical, item.IsAbnormal, item.Value?.Notes, userId);

            await using var finish = conn.CreateCommand();
            finish.Transaction = (SqlTransaction)tx;
            finish.CommandText = @"
UPDATE lab.LabOrderTests SET TestStatus = @ResultStatus WHERE LabOrderTestID = @LabOrderTestID;
UPDATE lab.LabOrders
SET OrderStatus = CASE WHEN @ResultStatus IN (N'APPROVED', N'FINAL', N'REVIEWED') THEN N'RESULTED' ELSE N'PROCESSING' END,
    ResultedAt = CASE WHEN @ResultStatus IN (N'APPROVED', N'FINAL', N'REVIEWED') THEN SYSDATETIME() ELSE ResultedAt END
WHERE LabOrderID = @LabOrderID;";
            finish.Parameters.AddWithValue("@ResultStatus", string.IsNullOrWhiteSpace(request.ResultStatus) ? "FINAL" : request.ResultStatus.Trim());
            finish.Parameters.AddWithValue("@LabOrderTestID", orderTest.Value.LabOrderTestId);
            finish.Parameters.AddWithValue("@LabOrderID", id);
            await finish.ExecuteNonQueryAsync();

            await tx.CommitAsync();
            return Results.Ok(new
            {
                success = true,
                message = evaluated.Any(x => x.IsCritical)
                    ? "تم حفظ نتيجة Urine E/S مع وجود مؤشرات حرجة"
                    : evaluated.Any(x => x.IsAbnormal)
                        ? "تم حفظ نتيجة Urine E/S مع وجود مؤشرات غير طبيعية"
                        : "تم حفظ نتيجة Urine E/S"
            });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> SaveCompositeAsync(HttpContext ctx, Db db, long id, string testCode, SaveUrineEsRequest request)
    {
        if (!ctx.User.HasPermission("LAB.RESULTS")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var normalizedCode = NormalizeTestCode(testCode);
            var orderTest = await GetCompositeOrderTestAsync(conn, (SqlTransaction)tx, id, normalizedCode);
            if (orderTest is null)
            {
                await tx.RollbackAsync();
                return Results.NotFound(new { success = false, message = $"التحليل المركب {normalizedCode} غير موجود في هذا الطلب" });
            }
            var blocked = await GuardApprovedEditAsync(ctx, conn, (SqlTransaction)tx, id, orderTest.Value.LabOrderTestId, request.EditReason)
                          ?? GuardSelfApproval(ctx, request.ResultStatus);
            if (blocked is not null) { await tx.RollbackAsync(); return blocked; }

            var defs = await LoadComponentDefinitionsAsync(conn, (SqlTransaction)tx, orderTest.Value.LabTestId);
            var values = request.Components.ToDictionary(x => x.LabTestComponentId);
            var missing = defs
                .Where(d => d.IsRequired)
                .Where(d => !values.TryGetValue(d.LabTestComponentId, out var v) || (v.NumericValue is null && string.IsNullOrWhiteSpace(v.TextValue)))
                .Select(d => d.ComponentNameAr)
                .ToArray();
            if (missing.Length > 0)
            {
                await tx.RollbackAsync();
                return Results.BadRequest(new { success = false, message = "حقول مطلوبة ناقصة: " + string.Join(", ", missing) });
            }

            var evaluated = defs.Select(d =>
            {
                values.TryGetValue(d.LabTestComponentId, out var value);
                var flags = EvaluateComponent(d, value?.NumericValue, value?.TextValue);
                return (Definition: d, Value: value, flags.IsCritical, flags.IsAbnormal);
            }).ToArray();

            var userId = GetUserId(ctx);
            var staffId = GetStaffId(ctx);
            var labResultId = await EnsureCompositeResultAsync(
                conn,
                (SqlTransaction)tx,
                orderTest.Value,
                request,
                evaluated.Any(x => x.IsCritical),
                evaluated.Any(x => x.IsAbnormal),
                userId,
                staffId);

            foreach (var item in evaluated)
                await UpsertComponentAsync(conn, (SqlTransaction)tx, labResultId, orderTest.Value.LabOrderTestId, item.Definition.LabTestComponentId,
                    item.Value?.NumericValue, item.Value?.TextValue, item.IsCritical, item.IsAbnormal, item.Value?.Notes, userId);

            await using var finish = conn.CreateCommand();
            finish.Transaction = (SqlTransaction)tx;
            finish.CommandText = @"
UPDATE lab.LabOrderTests SET TestStatus = @ResultStatus WHERE LabOrderTestID = @LabOrderTestID;
UPDATE lab.LabOrders
SET OrderStatus = CASE WHEN @ResultStatus IN (N'APPROVED', N'FINAL', N'REVIEWED') THEN N'RESULTED' ELSE N'PROCESSING' END,
    ResultedAt = CASE WHEN @ResultStatus IN (N'APPROVED', N'FINAL', N'REVIEWED') THEN SYSDATETIME() ELSE ResultedAt END
WHERE LabOrderID = @LabOrderID;";
            finish.Parameters.AddWithValue("@ResultStatus", string.IsNullOrWhiteSpace(request.ResultStatus) ? "FINAL" : request.ResultStatus.Trim());
            finish.Parameters.AddWithValue("@LabOrderTestID", orderTest.Value.LabOrderTestId);
            finish.Parameters.AddWithValue("@LabOrderID", id);
            await finish.ExecuteNonQueryAsync();

            await tx.CommitAsync();
            return Results.Ok(new
            {
                success = true,
                message = evaluated.Any(x => x.IsCritical)
                    ? $"تم حفظ نتيجة {normalizedCode} مع وجود مؤشرات حرجة، وتم تجهيز تنبيه الطبيب"
                    : evaluated.Any(x => x.IsAbnormal)
                        ? $"تم حفظ نتيجة {normalizedCode} مع وجود مؤشرات غير طبيعية"
                        : $"تم حفظ نتيجة {normalizedCode}"
            });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    /// <summary>
    /// Approved results are locked. Correcting one needs LAB.RESULT.EDIT_APPROVED and a written reason;
    /// the values before the change, the reason and the user go to the audit log.
    /// Returns a response to send back when the save must not go ahead, otherwise null.
    /// </summary>
    private static async Task<IResult?> GuardApprovedEditAsync(HttpContext ctx, SqlConnection conn, SqlTransaction tx, long orderId, long? orderTestId, string? reason)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT r.LabResultID, r.LabOrderTestID, r.NumericValue, r.TextValue, r.IsCritical
FROM lab.LabResults r WITH (UPDLOCK, HOLDLOCK)
WHERE r.LabOrderID = @OrderID AND r.ResultStatus = N'APPROVED' AND (@TestID IS NULL OR r.LabOrderTestID = @TestID);";
        cmd.Parameters.AddWithValue("@OrderID", orderId);
        cmd.Parameters.AddWithValue("@TestID", (object?)orderTestId ?? DBNull.Value);
        var before = new List<string>();
        await using (var reader = await cmd.ExecuteReaderAsync())
            while (await reader.ReadAsync())
                before.Add($"result {reader.GetInt64(0)} test {reader.GetInt64(1)}: {(reader.IsDBNull(2) ? "" : reader.GetDecimal(2).ToString("0.####"))} {(reader.IsDBNull(3) ? "" : reader.GetString(3))}{(!reader.IsDBNull(4) && reader.GetBoolean(4) ? " [critical]" : "")}");
        if (before.Count == 0) return null;
        if (!ctx.User.HasPermission("LAB.RESULT.EDIT_APPROVED"))
            return Results.BadRequest(new { success = false, message = "النتيجة معتمدة ولا يمكن تعديلها. تعديل النتيجة المعتمدة يحتاج صلاحية «تعديل نتيجة تحليل معتمدة»." });
        if (string.IsNullOrWhiteSpace(reason) || reason.Trim().Length < 5)
            return Results.BadRequest(new { success = false, code = "EDIT_REASON_REQUIRED", message = "هذه النتيجة معتمدة. اكتب سبب التعديل (5 أحرف على الأقل) ليُسجل في سجل التدقيق." });
        await AuditWriter.WriteAsync(conn, ctx, "LAB_APPROVED_RESULT_EDIT", "lab.LabOrders", orderId.ToString(),
            string.Join(" | ", before), "السبب: " + reason.Trim(), tx);
        ctx.Items["LabApprovedEdit"] = true;
        return null;
    }

    /// <summary>Saving a result as APPROVED is an approval: it needs the approve permission.</summary>
    private static IResult? GuardSelfApproval(HttpContext ctx, string? status) =>
        string.Equals(status?.Trim(), "APPROVED", StringComparison.OrdinalIgnoreCase) && !ctx.User.HasPermission("LAB.RESULT.APPROVE")
            ? Results.BadRequest(new { success = false, message = "حفظ النتيجة كمعتمدة يحتاج صلاحية اعتماد نتائج التحاليل. احفظها نهائية واطلب اعتمادها." })
            : null;

    private static async Task<IResult> ApproveOrderResultsAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("LAB.RESULT.APPROVE")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.Transaction = (SqlTransaction)tx;
            cmd.CommandText = @"
UPDATE r
SET r.ResultStatus = N'APPROVED',
    r.VerifiedByStaffID = @StaffID,
    r.VerifiedAt = SYSDATETIME()
FROM lab.LabResults r
WHERE r.LabOrderID = @LabOrderID;

UPDATE lab.LabOrderTests
SET TestStatus = N'APPROVED'
WHERE LabOrderID = @LabOrderID;

UPDATE lab.LabOrders
SET OrderStatus = N'RESULTED',
    ResultedAt = ISNULL(ResultedAt, SYSDATETIME())
WHERE LabOrderID = @LabOrderID;";
            cmd.Parameters.AddWithValue("@LabOrderID", id);
            cmd.Parameters.AddWithValue("@StaffID", GetStaffId(ctx));
            var affected = await cmd.ExecuteNonQueryAsync();
            await SyncInfectionResultsFromLabOrderAsync(conn, (SqlTransaction)tx, ctx, id, approveOnly: true);
            await AuditWriter.WriteAsync(conn, ctx, "LAB_RESULTS_APPROVE", "lab.LabOrders", id.ToString(), null, "APPROVED", (SqlTransaction)tx);
            await tx.CommitAsync();
            return affected == 0
                ? Results.NotFound(new { success = false, message = "لا توجد نتائج لاعتمادها" })
                : Results.Ok(new { success = true, message = "تم اعتماد نتائج المختبر وإضافة اسم المعتمد للتقرير الرسمي" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> AddTestToOrderAsync(HttpContext ctx, Db db, long id, LabOrderAdjustRequest request)
    {
        if (!ctx.User.HasPermission("LAB.ORDER.ADJUST")) return PermissionExtensions.ForbiddenArabic();
        if (request.LabTestId <= 0) return Results.BadRequest(new { success = false, message = "اختيار التحليل مطلوب" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await IsOrderSessionOpenAsync(conn, id))
            return Results.BadRequest(new { success = false, message = "لا يمكن إضافة تحليل إلى طلب مرتبط بجلسة غير مفتوحة أو منتهية." });
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
IF NOT EXISTS (
    SELECT 1 FROM lab.LabOrderTests
    WHERE LabOrderID = @LabOrderID AND LabTestID = @LabTestID AND TestStatus <> N'CANCELLED'
)
BEGIN
    INSERT INTO lab.LabOrderTests
    (LabOrderID, LabTestID, SampleTypeID, TestStatus, SortOrder, AddedByLabUserID, AddedByLabAt, LabActionNotes, IsAddedByLab)
    SELECT @LabOrderID, @LabTestID, @SampleTypeID, N'ORDERED',
           ISNULL(MAX(SortOrder), 0) + 1, @UserID, SYSDATETIME(), @Notes, 1
    FROM lab.LabOrderTests
    WHERE LabOrderID = @LabOrderID;
END;

UPDATE lab.LabOrders
SET PriorityCode = COALESCE(@PriorityCode, PriorityCode),
    ClinicalNotes = COALESCE(@ClinicalNotes, ClinicalNotes)
WHERE LabOrderID = @LabOrderID;";
        cmd.Parameters.AddWithValue("@LabOrderID", id);
        cmd.Parameters.AddWithValue("@LabTestID", request.LabTestId);
        cmd.Parameters.AddWithValue("@SampleTypeID", request.SampleTypeId is null ? DBNull.Value : request.SampleTypeId);
        cmd.Parameters.AddWithValue("@PriorityCode", string.IsNullOrWhiteSpace(request.PriorityCode) ? DBNull.Value : request.PriorityCode.Trim());
        cmd.Parameters.AddWithValue("@ClinicalNotes", string.IsNullOrWhiteSpace(request.ClinicalNotes) ? DBNull.Value : request.ClinicalNotes.Trim());
        cmd.Parameters.AddWithValue("@Notes", string.IsNullOrWhiteSpace(request.Notes) ? DBNull.Value : request.Notes.Trim());
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        await cmd.ExecuteNonQueryAsync();
        await AuditWriter.WriteAsync(conn, ctx, "LAB_ORDER_TEST_ADD", "lab.LabOrders", id.ToString(), null, $"LabTestID={request.LabTestId}");
        return Results.Ok(new { success = true, message = "تمت إضافة التحليل إلى الطلب بواسطة المختبر" });
    }

    private static async Task<IResult> CancelOrderTestAsync(HttpContext ctx, Db db, long id, long labOrderTestId, [FromBody] LabOrderAdjustRequest request)
    {
        if (!ctx.User.HasPermission("LAB.ORDER.ADJUST")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await IsOrderSessionOpenAsync(conn, id))
            return Results.BadRequest(new { success = false, message = "لا يمكن إلغاء تحليل من طلب مرتبط بجلسة غير مفتوحة أو منتهية." });
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE lab.LabOrderTests
SET TestStatus = N'CANCELLED',
    CancelledByLabUserID = @UserID,
    CancelledByLabAt = SYSDATETIME(),
    LabActionNotes = @Notes
WHERE LabOrderID = @LabOrderID
  AND LabOrderTestID = @LabOrderTestID
  AND TestStatus <> N'RESULTED';";
        cmd.Parameters.AddWithValue("@LabOrderID", id);
        cmd.Parameters.AddWithValue("@LabOrderTestID", labOrderTestId);
        cmd.Parameters.AddWithValue("@Notes", string.IsNullOrWhiteSpace(request.Notes) ? DBNull.Value : request.Notes.Trim());
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        var affected = await cmd.ExecuteNonQueryAsync();
        await AuditWriter.WriteAsync(conn, ctx, "LAB_ORDER_TEST_CANCEL", "lab.LabOrderTests", labOrderTestId.ToString(), null, request.Notes);
        return affected == 0
            ? Results.BadRequest(new { success = false, message = "لا يمكن إلغاء تحليل مدخل نتيجته أو غير موجود" })
            : Results.Ok(new { success = true, message = "تم إلغاء التحليل من الطلب بواسطة المختبر" });
    }

    private static async Task<IResult> CancelOrderAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("LAB.MANAGE")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await IsOrderSessionOpenAsync(conn, id))
            return Results.BadRequest(new { success = false, message = "لا يمكن إلغاء طلب تحاليل مرتبط بجلسة غير مفتوحة أو منتهية." });
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "UPDATE lab.LabOrders SET OrderStatus = N'CANCELLED', CancelledAt = SYSDATETIME() WHERE LabOrderID = @LabOrderID;";
        cmd.Parameters.AddWithValue("@LabOrderID", id);
        var affected = await cmd.ExecuteNonQueryAsync();
        return affected == 0
            ? Results.NotFound(new { success = false, message = "طلب التحليل غير موجود" })
            : Results.Ok(new { success = true, message = "تم إلغاء طلب التحاليل" });
    }

    private static async Task<LabOrderDetails?> FindOrderAsync(SqlConnection conn, long id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT o.LabOrderID, o.LabOrderNo, o.PatientID, COALESCE(o.PatientNameSnapshot, p.FullNameAr),
       COALESCE(o.PatientMedicalRecordNoSnapshot, p.MedicalRecordNo), o.DialysisSessionID, ds.SessionNo,
       o.OrderedAt, o.OrderStatus, o.PriorityCode, o.ClinicalNotes
FROM lab.LabOrders o
INNER JOIN core.Patients p ON p.PatientID = o.PatientID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
WHERE o.LabOrderID = @LabOrderID;";
        cmd.Parameters.AddWithValue("@LabOrderID", id);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        var orderId = reader.GetInt64(0);
        var orderNo = reader.GetString(1);
        var patientId = reader.GetInt32(2);
        var patientName = reader.GetString(3);
        var medicalRecordNo = ReadString(reader, 4);
        long? dialysisSessionId = reader.IsDBNull(5) ? null : reader.GetInt64(5);
        var sessionNo = ReadString(reader, 6);
        var orderedAt = reader.GetDateTime(7);
        var orderStatus = reader.GetString(8);
        var priorityCode = reader.GetString(9);
        var clinicalNotes = ReadString(reader, 10);
        await reader.DisposeAsync();

        var order = new LabOrderDetails(
            orderId,
            orderNo,
            patientId,
            patientName,
            medicalRecordNo,
            dialysisSessionId,
            sessionNo,
            orderedAt,
            orderStatus,
            priorityCode,
            clinicalNotes,
            await LoadOrderTestsAsync(conn, id));
        return order;
    }

    private static async Task<IReadOnlyCollection<LabOrderTestDetails>> LoadOrderTestsAsync(SqlConnection conn, long id)
    {
        var result = new List<LabOrderTestDetails>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT ot.LabOrderTestID, lt.LabTestID, lt.TestCode, lt.TestNameAr, lt.IsNumeric,
       lt.NormalLow, lt.NormalHigh, lt.CriticalLow, lt.CriticalHigh,
       r.LabResultID, r.NumericValue, r.TextValue, ISNULL(r.IsCritical, 0), ISNULL(r.IsAbnormal, 0),
       ISNULL(r.ResultStatus, N'DRAFT'), r.InterpretationText, r.RecommendationText, u.UnitCode
FROM lab.LabOrderTests ot
INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = lt.UnitID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
WHERE ot.LabOrderID = @LabOrderID
ORDER BY ot.SortOrder, lt.SortOrder;";
        cmd.Parameters.AddWithValue("@LabOrderID", id);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new LabOrderTestDetails(
                reader.GetInt64(0),
                reader.GetInt32(1),
                reader.GetString(2),
                reader.GetString(3),
                reader.GetBoolean(4),
                ReadDecimal(reader, 5),
                ReadDecimal(reader, 6),
                ReadDecimal(reader, 7),
                ReadDecimal(reader, 8),
                reader.IsDBNull(9) ? null : reader.GetInt64(9),
                ReadDecimal(reader, 10),
                ReadString(reader, 11),
                reader.GetBoolean(12),
                reader.GetBoolean(13),
                reader.GetString(14),
                ReadString(reader, 15),
                ReadString(reader, 16),
                ReadString(reader, 17)));
        }

        return result;
    }

    private static async Task<LabOfficialReportHeader?> LoadOfficialReportHeaderAsync(SqlConnection conn, long id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT o.LabOrderID, o.LabOrderNo,
       COALESCE(o.PatientNameSnapshot, p.FullNameAr) AS PatientName,
       COALESCE(o.PatientMedicalRecordNoSnapshot, p.MedicalRecordNo) AS MedicalRecordNo,
       CASE WHEN p.DateOfBirth IS NULL THEN NULL ELSE DATEDIFF(year, p.DateOfBirth, GETDATE()) END AS Age,
       g.GenderNameAr,
       doc.FullNameAr AS DoctorName,
       ds.SessionNo,
       o.OrderedAt,
       CAST(ds.SessionDate AS DATETIME2(0)) AS SessionDate,
       sh.ShiftNameAr,
       it.InfectionNameAr,
       o.ClinicalNotes
FROM lab.LabOrders o
INNER JOIN core.Patients p ON p.PatientID = o.PatientID
LEFT JOIN ref.Genders g ON g.GenderID = p.GenderID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = ds.ShiftTypeID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = ds.InfectionTypeID
LEFT JOIN core.Staff doc ON doc.StaffID = ds.ResponsibleDoctorID
WHERE o.LabOrderID = @LabOrderID;";
        cmd.Parameters.AddWithValue("@LabOrderID", id);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        return new LabOfficialReportHeader(
            reader.GetInt64(0),
            reader.GetString(1),
            reader.GetString(2),
            ReadString(reader, 3),
            reader.IsDBNull(4) ? null : reader.GetInt32(4),
            ReadString(reader, 5),
            ReadString(reader, 6),
            ReadString(reader, 7),
            reader.GetDateTime(8),
            reader.IsDBNull(9) ? null : reader.GetDateTime(9),
            ReadString(reader, 10),
            ReadString(reader, 11),
            ReadString(reader, 12));
    }

    private static async Task<IReadOnlyCollection<LabOfficialReportTest>> LoadOfficialReportTestsAsync(SqlConnection conn, long id)
    {
        var tests = new List<LabOfficialReportTest>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT ot.LabOrderTestID, lt.TestCode, lt.TestNameAr, lt.IsComposite,
       ISNULL(r.ResultStatus, N'DRAFT') AS ResultStatus,
       CAST(r.ResultDate AS DATETIME2(0)) AS ResultDate,
       r.NumericValue, r.TextValue, ISNULL(r.IsCritical, 0), ISNULL(r.IsAbnormal, 0),
       r.InterpretationText, r.RecommendationText,
       COALESCE(enteredStaff.FullNameAr, enteredUser.DisplayName, enteredUser.LoginName) AS EnteredByName,
       r.EnteredAt,
       verifiedStaff.FullNameAr AS VerifiedByName,
       r.VerifiedAt
FROM lab.LabOrderTests ot
INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
LEFT JOIN sec.Users enteredUser ON enteredUser.UserID = r.EnteredByUserID
LEFT JOIN core.Staff enteredStaff ON enteredStaff.StaffID = enteredUser.StaffID
LEFT JOIN core.Staff verifiedStaff ON verifiedStaff.StaffID = r.VerifiedByStaffID
WHERE ot.LabOrderID = @LabOrderID
ORDER BY ot.SortOrder, lt.SortOrder;";
        cmd.Parameters.AddWithValue("@LabOrderID", id);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var labOrderTestId = reader.GetInt64(0);
            tests.Add(new LabOfficialReportTest(
                labOrderTestId,
                reader.GetString(1),
                reader.GetString(2),
                reader.GetBoolean(3),
                reader.GetString(4),
                reader.IsDBNull(5) ? null : reader.GetDateTime(5),
                ReadDecimal(reader, 6),
                ReadString(reader, 7),
                reader.GetBoolean(8),
                reader.GetBoolean(9),
                ReadString(reader, 10),
                ReadString(reader, 11),
                ReadString(reader, 12),
                reader.IsDBNull(13) ? null : reader.GetDateTime(13),
                ReadString(reader, 14),
                reader.IsDBNull(15) ? null : reader.GetDateTime(15),
                Array.Empty<LabOfficialReportComponent>()));
        }
        await reader.DisposeAsync();

        var withComponents = new List<LabOfficialReportTest>();
        foreach (var test in tests)
        {
            var components = test.IsComposite
                ? await LoadOfficialReportComponentsAsync(conn, test.LabOrderTestId)
                : Array.Empty<LabOfficialReportComponent>();
            withComponents.Add(test with { Components = components });
        }

        return withComponents;
    }

    private static async Task<IReadOnlyCollection<LabOfficialReportComponent>> LoadOfficialReportComponentsAsync(SqlConnection conn, long labOrderTestId)
    {
        var result = new List<LabOfficialReportComponent>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT c.ComponentCode, c.ComponentNameAr,
       rc.TextValue, rc.NumericValue,
       c.NormalLow, c.NormalHigh, c.CriticalLow, c.CriticalHigh,
       ISNULL(rc.IsCritical, 0), ISNULL(rc.IsAbnormal, 0), rc.Notes
FROM ref.LabTestComponents c
INNER JOIN lab.LabOrderTests ot ON ot.LabTestID = c.ParentLabTestID
LEFT JOIN lab.LabResultComponents rc ON rc.LabOrderTestID = ot.LabOrderTestID AND rc.LabTestComponentID = c.LabTestComponentID
WHERE ot.LabOrderTestID = @LabOrderTestID
  AND c.IsActive = 1
ORDER BY c.SortOrder;";
        cmd.Parameters.AddWithValue("@LabOrderTestID", labOrderTestId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var normalLow = ReadDecimal(reader, 4);
            var normalHigh = ReadDecimal(reader, 5);
            var criticalLow = ReadDecimal(reader, 6);
            var criticalHigh = ReadDecimal(reader, 7);
            result.Add(new LabOfficialReportComponent(
                reader.GetString(0),
                reader.GetString(1),
                ReadString(reader, 2),
                ReadDecimal(reader, 3),
                FormatRange(normalLow, normalHigh),
                FormatRange(criticalLow, criticalHigh),
                reader.GetBoolean(8),
                reader.GetBoolean(9),
                ReadString(reader, 10)));
        }

        return result;
    }

    private static async Task InsertOrderTestsAsync(SqlConnection conn, SqlTransaction tx, long orderId, IReadOnlyCollection<int> testIds)
    {
        var sort = 1;
        foreach (var testId in testIds.Distinct())
        {
            await using var cmd = conn.CreateCommand();
            cmd.Transaction = tx;
            cmd.CommandText = "INSERT INTO lab.LabOrderTests (LabOrderID, LabTestID, TestStatus, SortOrder) VALUES (@LabOrderID, @LabTestID, N'ORDERED', @SortOrder);";
            cmd.Parameters.AddWithValue("@LabOrderID", orderId);
            cmd.Parameters.AddWithValue("@LabTestID", testId);
            cmd.Parameters.AddWithValue("@SortOrder", sort++);
            await cmd.ExecuteNonQueryAsync();
        }
    }

    private static async Task<long> InsertOrderAsync(SqlConnection conn, SqlTransaction tx, SaveLabOrderRequest request, SessionPatient session, int userId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
DECLARE @NewOrders TABLE (LabOrderID BIGINT);

INSERT INTO lab.LabOrders
(
    LabOrderNo, PatientID, OrderedByStaffID, DialysisSessionID, OrderSource, PriorityCode,
    PatientMedicalRecordNoSnapshot, PatientNameSnapshot, RequestedByUserID, OrderStatus, ClinicalNotes
)
OUTPUT INSERTED.LabOrderID INTO @NewOrders
VALUES
(
    @OrderNo, @PatientID, @OrderedByStaffID, @DialysisSessionID, N'DIALYSIS_SESSION', @PriorityCode,
    @MedicalRecordNo, @PatientName, @UserID, N'ORDERED', @ClinicalNotes
);

SELECT TOP 1 LabOrderID FROM @NewOrders;";
        cmd.Parameters.AddWithValue("@PatientID", session.PatientId);
        cmd.Parameters.AddWithValue("@OrderNo", await Numbering.NextAsync(conn, "LAB_ORDER", tx));
        cmd.Parameters.AddWithValue("@OrderedByStaffID", session.DoctorId is null ? DBNull.Value : session.DoctorId);
        cmd.Parameters.AddWithValue("@DialysisSessionID", request.DialysisSessionId);
        cmd.Parameters.AddWithValue("@PriorityCode", string.IsNullOrWhiteSpace(request.PriorityCode) ? "ROUTINE" : request.PriorityCode.Trim());
        cmd.Parameters.AddWithValue("@MedicalRecordNo", session.MedicalRecordNo);
        cmd.Parameters.AddWithValue("@PatientName", session.PatientName);
        cmd.Parameters.AddWithValue("@UserID", userId);
        cmd.Parameters.AddWithValue("@ClinicalNotes", string.IsNullOrWhiteSpace(request.ClinicalNotes) ? DBNull.Value : request.ClinicalNotes.Trim());
        return Convert.ToInt64(await cmd.ExecuteScalarAsync());
    }

    private static async Task UpsertResultAsync(SqlConnection conn, SqlTransaction tx, long orderId, LabResultInput input, int userId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
DECLARE @ExistingResultID BIGINT;
DECLARE @PatientID INT;
DECLARE @SessionID BIGINT;
DECLARE @LabTestID INT;
DECLARE @IsCritical BIT = 0;
DECLARE @IsAbnormal BIT = 0;
DECLARE @IsInfectionTest BIT = 0;
DECLARE @IsPositiveText BIT = 0;

SELECT @ExistingResultID = r.LabResultID,
       @PatientID = o.PatientID,
       @SessionID = o.DialysisSessionID,
       @LabTestID = ot.LabTestID
FROM lab.LabOrderTests ot
INNER JOIN lab.LabOrders o ON o.LabOrderID = ot.LabOrderID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
WHERE ot.LabOrderID = @LabOrderID AND ot.LabOrderTestID = @LabOrderTestID;

SELECT
    @IsInfectionTest = CASE
        WHEN UPPER(ISNULL(TestCode, N'')) IN (N'HIV', N'HCV', N'HBV', N'HBSAG', N'HCV_AB', N'HIV_AG_AB') THEN 1
        WHEN UPPER(ISNULL(TestCode, N'')) LIKE N'%HIV%' OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HCV%' OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HBV%' THEN 1
        WHEN UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HIV%' OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HCV%' OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HBV%' THEN 1
        ELSE 0 END,
    @IsCritical = CASE
        WHEN (UPPER(ISNULL(TestCode, N'')) IN (N'HIV', N'HCV', N'HBV', N'HBSAG', N'HCV_AB', N'HIV_AG_AB')
              OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HIV%' OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HCV%' OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HBV%'
              OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HIV%' OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HCV%' OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HBV%')
             AND @TextValue IS NOT NULL
             AND (UPPER(@TextValue) LIKE N'%POSITIVE%' OR UPPER(@TextValue) LIKE N'%REACTIVE%' OR UPPER(@TextValue) LIKE N'%DETECTED%' OR @TextValue LIKE N'%موجب%' OR @TextValue LIKE N'%إيجابي%' OR @TextValue LIKE N'%ايجابي%' OR @TextValue = N'+')
             AND UPPER(@TextValue) NOT LIKE N'%NEGATIVE%'
             AND UPPER(@TextValue) NOT LIKE N'%NON%REACTIVE%'
             AND UPPER(@TextValue) NOT LIKE N'%NOT%DETECTED%' THEN 1
        WHEN @NumericValue IS NULL THEN 0
        WHEN CriticalLow IS NOT NULL AND @NumericValue < CriticalLow THEN 1
        WHEN CriticalHigh IS NOT NULL AND @NumericValue > CriticalHigh THEN 1
        ELSE 0 END,
    @IsAbnormal = CASE
        WHEN (UPPER(ISNULL(TestCode, N'')) IN (N'HIV', N'HCV', N'HBV', N'HBSAG', N'HCV_AB', N'HIV_AG_AB')
              OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HIV%' OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HCV%' OR UPPER(ISNULL(TestCode, N'')) LIKE N'%HBV%'
              OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HIV%' OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HCV%' OR UPPER(ISNULL(TestNameAr, N'')) LIKE N'%HBV%')
             AND @TextValue IS NOT NULL
             AND (UPPER(@TextValue) LIKE N'%POSITIVE%' OR UPPER(@TextValue) LIKE N'%REACTIVE%' OR UPPER(@TextValue) LIKE N'%DETECTED%' OR @TextValue LIKE N'%موجب%' OR @TextValue LIKE N'%إيجابي%' OR @TextValue LIKE N'%ايجابي%' OR @TextValue = N'+')
             AND UPPER(@TextValue) NOT LIKE N'%NEGATIVE%'
             AND UPPER(@TextValue) NOT LIKE N'%NON%REACTIVE%'
             AND UPPER(@TextValue) NOT LIKE N'%NOT%DETECTED%' THEN 1
        WHEN @NumericValue IS NULL THEN 0
        WHEN NormalLow IS NOT NULL AND @NumericValue < NormalLow THEN 1
        WHEN NormalHigh IS NOT NULL AND @NumericValue > NormalHigh THEN 1
        ELSE 0 END
FROM ref.LabTests
WHERE LabTestID = @LabTestID;

IF @ExistingResultID IS NULL
BEGIN
    INSERT INTO lab.LabResults
    (LabOrderID, PatientID, LabTestID, ResultDate, NumericValue, TextValue, IsCritical, IsAbnormal,
     InterpretationText, RecommendationText, EnteredByUserID, DialysisSessionID, LabOrderTestID, ResultStatus)
    VALUES
    (@LabOrderID, @PatientID, @LabTestID, CONVERT(date, SYSDATETIME()), @NumericValue, @TextValue, @IsCritical, @IsAbnormal,
     @InterpretationText, @RecommendationText, @UserID, @SessionID, @LabOrderTestID, N'FINAL');
END
ELSE
BEGIN
    UPDATE lab.LabResults SET
        NumericValue = @NumericValue,
        TextValue = @TextValue,
        IsCritical = @IsCritical,
        IsAbnormal = @IsAbnormal,
        InterpretationText = @InterpretationText,
        RecommendationText = @RecommendationText,
        EnteredByUserID = @UserID,
        EnteredAt = SYSDATETIME(),
        ResultStatus = N'FINAL'
    WHERE LabResultID = @ExistingResultID;
END

UPDATE lab.LabOrderTests SET TestStatus = N'RESULTED' WHERE LabOrderTestID = @LabOrderTestID;";
        cmd.Parameters.AddWithValue("@LabOrderID", orderId);
        cmd.Parameters.AddWithValue("@LabOrderTestID", input.LabOrderTestId);
        cmd.Parameters.AddWithValue("@NumericValue", input.NumericValue is null ? DBNull.Value : input.NumericValue);
        cmd.Parameters.AddWithValue("@TextValue", string.IsNullOrWhiteSpace(input.TextValue) ? DBNull.Value : input.TextValue.Trim());
        cmd.Parameters.AddWithValue("@InterpretationText", string.IsNullOrWhiteSpace(input.InterpretationText) ? DBNull.Value : input.InterpretationText.Trim());
        cmd.Parameters.AddWithValue("@RecommendationText", string.IsNullOrWhiteSpace(input.RecommendationText) ? DBNull.Value : input.RecommendationText.Trim());
        cmd.Parameters.AddWithValue("@UserID", userId);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task SyncInfectionResultsFromLabOrderAsync(SqlConnection conn, SqlTransaction tx, HttpContext ctx, long labOrderId, bool approveOnly)
    {
        var positives = new List<PositiveInfectionResult>();
        await using (var cmd = conn.CreateCommand())
        {
            cmd.Transaction = tx;
            cmd.CommandText = @"
SELECT r.LabResultID, r.PatientID, r.LabOrderID, r.TextValue, lt.TestCode, lt.TestNameAr,
       CASE
           WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN N'HIV_POSITIVE'
           WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN N'HBV_POSITIVE'
           WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN N'HCV_POSITIVE'
       END AS InfectionCode,
       CASE
           WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN 1
           WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN 2
           WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN 3
           ELSE 99
       END AS PriorityNo
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
WHERE r.LabOrderID = @LabOrderID
  AND (@ApproveOnly = 0 OR r.ResultStatus = N'APPROVED')
  AND (
      UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%'
      OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%'
      OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%'
      OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%'
      OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%'
      OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%'
      OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%'
  )
  AND r.TextValue IS NOT NULL
  AND (
      UPPER(r.TextValue) LIKE N'%POSITIVE%'
      OR UPPER(r.TextValue) LIKE N'%REACTIVE%'
      OR UPPER(r.TextValue) LIKE N'%DETECTED%'
      OR r.TextValue LIKE N'%موجب%'
      OR r.TextValue LIKE N'%إيجابي%'
      OR r.TextValue LIKE N'%ايجابي%'
      OR r.TextValue = N'+'
  )
  AND UPPER(r.TextValue) NOT LIKE N'%NEGATIVE%'
  AND UPPER(r.TextValue) NOT LIKE N'%NON%REACTIVE%'
  AND UPPER(r.TextValue) NOT LIKE N'%NOT%DETECTED%';";
            cmd.Parameters.AddWithValue("@LabOrderID", labOrderId);
            cmd.Parameters.AddWithValue("@ApproveOnly", approveOnly ? 1 : 0);
            await using var reader = await cmd.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                positives.Add(new PositiveInfectionResult(
                    reader.GetInt64(0),
                    reader.GetInt32(1),
                    reader.GetInt64(2),
                    reader.IsDBNull(3) ? "" : reader.GetString(3),
                    reader.IsDBNull(4) ? "" : reader.GetString(4),
                    reader.IsDBNull(5) ? "" : reader.GetString(5),
                    reader.IsDBNull(6) ? "" : reader.GetString(6),
                    reader.GetInt32(7)));
            }
        }

        if (positives.Count == 0) return;

        var highest = positives.OrderBy(x => x.PriorityNo).First();
        var highestTypeId = await GetInfectionTypeIdAsync(conn, tx, highest.InfectionCode);

        await using (var updatePatient = conn.CreateCommand())
        {
            updatePatient.Transaction = tx;
            updatePatient.CommandText = "UPDATE core.Patients SET CurrentInfectionTypeID=@InfectionTypeID WHERE PatientID=@PatientID;";
            updatePatient.Parameters.AddWithValue("@InfectionTypeID", highestTypeId);
            updatePatient.Parameters.AddWithValue("@PatientID", highest.PatientId);
            await updatePatient.ExecuteNonQueryAsync();
        }

        foreach (var item in positives)
        {
            var infectionTypeId = await GetInfectionTypeIdAsync(conn, tx, item.InfectionCode);
            await using (var markResult = conn.CreateCommand())
            {
                markResult.Transaction = tx;
                markResult.CommandText = "UPDATE lab.LabResults SET IsCritical=1, IsAbnormal=1 WHERE LabResultID=@LabResultID;";
                markResult.Parameters.AddWithValue("@LabResultID", item.LabResultId);
                await markResult.ExecuteNonQueryAsync();
            }

            await using (var screening = conn.CreateCommand())
            {
                screening.Transaction = tx;
                screening.CommandText = @"
IF NOT EXISTS (SELECT 1 FROM infection.InfectionScreenings WHERE LabResultID=@LabResultID)
BEGIN
    INSERT INTO infection.InfectionScreenings
    (PatientID, ScreeningDate, HIVResult, HCVResult, HBVResult, Notes, EnteredByUserID, SourceType, LabOrderID, LabResultID)
    VALUES
    (@PatientID, CONVERT(date, SYSDATETIME()),
     CASE WHEN @InfectionCode=N'HIV_POSITIVE' THEN @ResultText ELSE NULL END,
     CASE WHEN @InfectionCode=N'HCV_POSITIVE' THEN @ResultText ELSE NULL END,
     CASE WHEN @InfectionCode=N'HBV_POSITIVE' THEN @ResultText ELSE NULL END,
     @Notes, @UserID, N'LAB_RESULT', @LabOrderID, @LabResultID);
END;";
                screening.Parameters.AddWithValue("@PatientID", item.PatientId);
                screening.Parameters.AddWithValue("@InfectionCode", item.InfectionCode);
                screening.Parameters.AddWithValue("@ResultText", item.ResultText);
                screening.Parameters.AddWithValue("@Notes", $"Auto infection update from lab test {item.TestCode} / {item.TestNameAr}");
                screening.Parameters.AddWithValue("@UserID", GetUserId(ctx));
                screening.Parameters.AddWithValue("@LabOrderID", item.LabOrderId);
                screening.Parameters.AddWithValue("@LabResultID", item.LabResultId);
                await screening.ExecuteNonQueryAsync();
            }

            await using (var history = conn.CreateCommand())
            {
                history.Transaction = tx;
                history.CommandText = @"
IF NOT EXISTS (SELECT 1 FROM infection.PatientInfectionHistory WHERE PatientID=@PatientID AND LabResultID=@LabResultID AND InfectionTypeID=@InfectionTypeID)
BEGIN
    INSERT INTO infection.PatientInfectionHistory
    (PatientID, InfectionTypeID, TestDate, ResultText, EffectiveFrom, Notes, RecordedByUserID, SourceType, SourceTable, SourceRecordID, LabOrderID, LabResultID, ChangeReason, ApprovedByStaffID, CreatedByUserID)
    VALUES
    (@PatientID, @InfectionTypeID, CONVERT(date, SYSDATETIME()), @ResultText, CONVERT(date, SYSDATETIME()),
     @Notes, @UserID, N'LAB_RESULT', N'lab.LabResults', @LabResultID, @LabOrderID, @LabResultID,
     N'تحديث تلقائي من نتيجة مختبر إيجابية', @StaffID, @UserID);
END;";
                history.Parameters.AddWithValue("@PatientID", item.PatientId);
                history.Parameters.AddWithValue("@InfectionTypeID", infectionTypeId);
                history.Parameters.AddWithValue("@ResultText", $"{item.TestCode}={item.ResultText}");
                history.Parameters.AddWithValue("@Notes", $"LabOrderID={item.LabOrderId}; LabResultID={item.LabResultId}");
                history.Parameters.AddWithValue("@UserID", GetUserId(ctx));
                history.Parameters.AddWithValue("@StaffID", GetStaffId(ctx));
                history.Parameters.AddWithValue("@LabOrderID", item.LabOrderId);
                history.Parameters.AddWithValue("@LabResultID", item.LabResultId);
                await history.ExecuteNonQueryAsync();
            }

            await AuditWriter.WriteAsync(conn, ctx, "AUTO_INFECTION_FROM_LAB", "lab.LabResults", item.LabResultId.ToString(), null, $"{item.TestCode}={item.ResultText}", tx);
        }
    }

    private static async Task<byte> GetInfectionTypeIdAsync(SqlConnection conn, SqlTransaction tx, string infectionCode)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT TOP 1 InfectionTypeID FROM ref.InfectionTypes WHERE InfectionCode=@Code;";
        cmd.Parameters.AddWithValue("@Code", infectionCode);
        return Convert.ToByte(await cmd.ExecuteScalarAsync() ?? 1);
    }

    private static async Task<SessionPatient?> GetSessionPatientAsync(SqlConnection conn, SqlTransaction tx, long sessionId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT ds.PatientID, p.MedicalRecordNo, p.FullNameAr, ds.ResponsibleDoctorID, ds.SessionStatusID
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
WHERE ds.DialysisSessionID = @SessionID;";
        cmd.Parameters.AddWithValue("@SessionID", sessionId);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;
        return new SessionPatient(reader.GetInt32(0), reader.GetString(1), reader.GetString(2), reader.IsDBNull(3) ? null : reader.GetInt32(3), Convert.ToInt32(reader.GetValue(4)));
    }

    private static async Task<bool> IsOrderSessionOpenAsync(SqlConnection conn, long orderId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT CASE
    WHEN o.DialysisSessionID IS NULL THEN 1
    WHEN ds.SessionStatusID = 6 THEN 1
    ELSE 0
END
FROM lab.LabOrders o
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
WHERE o.LabOrderID = @LabOrderID;";
        cmd.Parameters.AddWithValue("@LabOrderID", orderId);
        var value = await cmd.ExecuteScalarAsync();
        return value is not null and not DBNull && Convert.ToInt32(value) == 1;
    }

    private static async Task<UrineEsHeader?> LoadCompositeHeaderAsync(SqlConnection conn, long orderId, string testCode)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 o.LabOrderID, ot.LabOrderTestID, r.LabResultID, p.PatientID,
       COALESCE(o.PatientNameSnapshot, p.FullNameAr) AS PatientName,
       COALESCE(o.PatientMedicalRecordNoSnapshot, p.MedicalRecordNo) AS FileNo,
       CASE WHEN p.DateOfBirth IS NULL THEN NULL ELSE DATEDIFF(year, p.DateOfBirth, GETDATE()) END AS Age,
       g.GenderNameAr,
       doc.FullNameAr AS DoctorName,
       o.OrderedAt,
       CAST(r.ResultDate AS DATETIME2(0)) AS ResultDate,
       CAST(ds.SessionDate AS DATETIME2(0)) AS SessionDate,
       sh.ShiftNameAr,
       it.InfectionNameAr,
       p.QRCodeValue,
       o.OrderStatus,
       ISNULL(r.ResultStatus, N'DRAFT') AS ResultStatus
FROM lab.LabOrders o
INNER JOIN lab.LabOrderTests ot ON ot.LabOrderID = o.LabOrderID
INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID AND lt.TestCode = @TestCode AND lt.IsComposite = 1
INNER JOIN core.Patients p ON p.PatientID = o.PatientID
LEFT JOIN ref.Genders g ON g.GenderID = p.GenderID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = ds.ShiftTypeID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = ds.InfectionTypeID
LEFT JOIN core.Staff doc ON doc.StaffID = ds.ResponsibleDoctorID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
WHERE o.LabOrderID = @LabOrderID;";
        cmd.Parameters.AddWithValue("@LabOrderID", orderId);
        cmd.Parameters.AddWithValue("@TestCode", testCode);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        return new UrineEsHeader(
            reader.GetInt64(0),
            reader.GetInt64(1),
            reader.IsDBNull(2) ? null : reader.GetInt64(2),
            reader.GetInt32(3),
            reader.GetString(4),
            ReadString(reader, 5),
            reader.IsDBNull(6) ? null : reader.GetInt32(6),
            ReadString(reader, 7),
            ReadString(reader, 8),
            reader.GetDateTime(9),
            reader.IsDBNull(10) ? null : reader.GetDateTime(10),
            reader.IsDBNull(11) ? null : reader.GetDateTime(11),
            ReadString(reader, 12),
            ReadString(reader, 13),
            ReadString(reader, 14),
            reader.GetString(15),
            reader.GetString(16));
    }

    private static async Task<UrineEsHeader?> LoadUrineEsHeaderAsync(SqlConnection conn, long orderId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 o.LabOrderID, ot.LabOrderTestID, r.LabResultID, p.PatientID,
       COALESCE(o.PatientNameSnapshot, p.FullNameAr) AS PatientName,
       COALESCE(o.PatientMedicalRecordNoSnapshot, p.MedicalRecordNo) AS FileNo,
       CASE WHEN p.DateOfBirth IS NULL THEN NULL ELSE DATEDIFF(year, p.DateOfBirth, GETDATE()) END AS Age,
       g.GenderNameAr,
       doc.FullNameAr AS DoctorName,
       o.OrderedAt,
       CAST(r.ResultDate AS DATETIME2(0)) AS ResultDate,
       CAST(ds.SessionDate AS DATETIME2(0)) AS SessionDate,
       sh.ShiftNameAr,
       it.InfectionNameAr,
       p.QRCodeValue,
       o.OrderStatus,
       ISNULL(r.ResultStatus, N'DRAFT') AS ResultStatus
FROM lab.LabOrders o
INNER JOIN lab.LabOrderTests ot ON ot.LabOrderID = o.LabOrderID
INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID AND lt.TestCode = N'URINE_ES'
INNER JOIN core.Patients p ON p.PatientID = o.PatientID
LEFT JOIN ref.Genders g ON g.GenderID = p.GenderID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = ds.ShiftTypeID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = ds.InfectionTypeID
LEFT JOIN core.Staff doc ON doc.StaffID = ds.ResponsibleDoctorID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
WHERE o.LabOrderID = @LabOrderID;";
        cmd.Parameters.AddWithValue("@LabOrderID", orderId);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        return new UrineEsHeader(
            reader.GetInt64(0),
            reader.GetInt64(1),
            reader.IsDBNull(2) ? null : reader.GetInt64(2),
            reader.GetInt32(3),
            reader.GetString(4),
            ReadString(reader, 5),
            reader.IsDBNull(6) ? null : reader.GetInt32(6),
            ReadString(reader, 7),
            ReadString(reader, 8),
            reader.GetDateTime(9),
            reader.IsDBNull(10) ? null : reader.GetDateTime(10),
            reader.IsDBNull(11) ? null : reader.GetDateTime(11),
            ReadString(reader, 12),
            ReadString(reader, 13),
            ReadString(reader, 14),
            reader.GetString(15),
            reader.GetString(16));
    }

    private static async Task<IReadOnlyCollection<LabComponentDefinition>> LoadUrineEsComponentsAsync(SqlConnection conn, long labOrderTestId, long? labResultId)
    {
        var result = new List<LabComponentDefinition>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT c.LabTestComponentID, c.ComponentCode, c.ComponentNameAr, c.DataType, c.OptionsText,
       c.NormalLow, c.NormalHigh, c.CriticalLow, c.CriticalHigh, c.SortOrder, c.IsRequired,
       rc.NumericValue, rc.TextValue, ISNULL(rc.IsCritical, 0), ISNULL(rc.IsAbnormal, 0), rc.Notes
FROM ref.LabTestComponents c
INNER JOIN lab.LabOrderTests ot ON ot.LabTestID = c.ParentLabTestID
LEFT JOIN lab.LabResultComponents rc ON rc.LabOrderTestID = ot.LabOrderTestID AND rc.LabTestComponentID = c.LabTestComponentID
WHERE ot.LabOrderTestID = @LabOrderTestID
  AND c.IsActive = 1
ORDER BY c.SortOrder;";
        cmd.Parameters.AddWithValue("@LabOrderTestID", labOrderTestId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new LabComponentDefinition(
                reader.GetInt32(0),
                reader.GetString(1),
                reader.GetString(2),
                reader.GetString(3),
                ReadString(reader, 4),
                ReadDecimal(reader, 5),
                ReadDecimal(reader, 6),
                ReadDecimal(reader, 7),
                ReadDecimal(reader, 8),
                reader.GetInt32(9),
                reader.GetBoolean(10),
                ReadDecimal(reader, 11),
                ReadString(reader, 12),
                reader.GetBoolean(13),
                reader.GetBoolean(14),
                ReadString(reader, 15)));
        }
        return result;
    }

    private static async Task<IReadOnlyCollection<UrineEsPreviousResult>> LoadPreviousUrineEsResultsAsync(SqlConnection conn, int patientId, long currentOrderId)
    {
        var result = new List<UrineEsPreviousResult>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 6 r.ResultDate,
       ISNULL(r.InterpretationText, r.TextValue) AS Summary,
       r.IsCritical,
       r.IsAbnormal
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
WHERE r.PatientID = @PatientID
  AND r.LabOrderID <> @CurrentOrderID
  AND lt.TestCode = N'URINE_ES'
ORDER BY r.ResultDate DESC, r.LabResultID DESC;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        cmd.Parameters.AddWithValue("@CurrentOrderID", currentOrderId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new UrineEsPreviousResult(reader.GetDateTime(0), ReadString(reader, 1), reader.GetBoolean(2), reader.GetBoolean(3)));
        return result;
    }

    private static async Task<IReadOnlyCollection<UrineEsPreviousResult>> LoadPreviousCompositeResultsAsync(SqlConnection conn, int patientId, long currentOrderId, string testCode)
    {
        var result = new List<UrineEsPreviousResult>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 6 r.ResultDate,
       ISNULL(r.InterpretationText, r.TextValue) AS Summary,
       r.IsCritical,
       r.IsAbnormal
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
WHERE r.PatientID = @PatientID
  AND r.LabOrderID <> @CurrentOrderID
  AND lt.TestCode = @TestCode
ORDER BY r.ResultDate DESC, r.LabResultID DESC;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        cmd.Parameters.AddWithValue("@CurrentOrderID", currentOrderId);
        cmd.Parameters.AddWithValue("@TestCode", testCode);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new UrineEsPreviousResult(reader.GetDateTime(0), ReadString(reader, 1), reader.GetBoolean(2), reader.GetBoolean(3)));
        return result;
    }

    private static async Task<CompositeOrderTest?> GetCompositeOrderTestAsync(SqlConnection conn, SqlTransaction tx, long orderId, string testCode)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT TOP 1 ot.LabOrderTestID, ot.LabTestID, o.PatientID, o.DialysisSessionID, r.LabResultID
FROM lab.LabOrderTests ot
INNER JOIN lab.LabOrders o ON o.LabOrderID = ot.LabOrderID
INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
WHERE ot.LabOrderID = @LabOrderID AND lt.TestCode = @TestCode;";
        cmd.Parameters.AddWithValue("@LabOrderID", orderId);
        cmd.Parameters.AddWithValue("@TestCode", testCode);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;
        return new CompositeOrderTest(reader.GetInt64(0), reader.GetInt32(1), reader.GetInt32(2), reader.IsDBNull(3) ? null : reader.GetInt64(3), reader.IsDBNull(4) ? null : reader.GetInt64(4), orderId);
    }

    private static async Task<IReadOnlyCollection<ComponentDefinitionRow>> LoadComponentDefinitionsAsync(SqlConnection conn, SqlTransaction tx, int labTestId)
    {
        var result = new List<ComponentDefinitionRow>();
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT LabTestComponentID, ComponentCode, ComponentNameAr, DataType,
       NormalLow, NormalHigh, CriticalLow, CriticalHigh, IsRequired
FROM ref.LabTestComponents
WHERE ParentLabTestID = @LabTestID AND IsActive = 1;";
        cmd.Parameters.AddWithValue("@LabTestID", labTestId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new ComponentDefinitionRow(
                reader.GetInt32(0),
                reader.GetString(1),
                reader.GetString(2),
                reader.GetString(3),
                ReadDecimal(reader, 4),
                ReadDecimal(reader, 5),
                ReadDecimal(reader, 6),
                ReadDecimal(reader, 7),
                reader.GetBoolean(8)));
        }
        return result;
    }

    private static async Task<long> EnsureCompositeResultAsync(SqlConnection conn, SqlTransaction tx, CompositeOrderTest orderTest, SaveUrineEsRequest request, bool isCritical, bool isAbnormal, int userId, int staffId)
    {
        if (orderTest.LabResultId.HasValue)
        {
            await using var update = conn.CreateCommand();
            update.Transaction = tx;
            update.CommandText = @"
UPDATE lab.LabResults
SET TextValue = @TextValue,
    IsCritical = @IsCritical,
    IsAbnormal = @IsAbnormal,
    InterpretationText = @InterpretationText,
    RecommendationText = @RecommendationText,
    EnteredByUserID = @UserID,
    EnteredAt = SYSDATETIME(),
    ResultStatus = @ResultStatus
    , VerifiedByStaffID = CASE WHEN @ResultStatus = N'APPROVED' THEN @StaffID ELSE VerifiedByStaffID END
    , VerifiedAt = CASE WHEN @ResultStatus = N'APPROVED' THEN SYSDATETIME() ELSE VerifiedAt END
WHERE LabResultID = @LabResultID;";
            AddResultParameters(update, request, isCritical, isAbnormal, userId);
            update.Parameters.AddWithValue("@StaffID", staffId <= 0 ? DBNull.Value : staffId);
            update.Parameters.AddWithValue("@LabResultID", orderTest.LabResultId.Value);
            await update.ExecuteNonQueryAsync();
            return orderTest.LabResultId.Value;
        }

        await using var insert = conn.CreateCommand();
        insert.Transaction = tx;
        insert.CommandText = @"
DECLARE @NewResults TABLE (LabResultID BIGINT);

INSERT INTO lab.LabResults
(LabOrderID, PatientID, LabTestID, ResultDate, TextValue, IsCritical, IsAbnormal,
 InterpretationText, RecommendationText, EnteredByUserID, DialysisSessionID, LabOrderTestID, ResultStatus, VerifiedByStaffID, VerifiedAt)
OUTPUT INSERTED.LabResultID INTO @NewResults
VALUES
(@LabOrderID, @PatientID, @LabTestID, CONVERT(date, SYSDATETIME()), @TextValue, @IsCritical, @IsAbnormal,
 @InterpretationText, @RecommendationText, @UserID, @DialysisSessionID, @LabOrderTestID, @ResultStatus,
 CASE WHEN @ResultStatus = N'APPROVED' THEN @StaffID ELSE NULL END,
 CASE WHEN @ResultStatus = N'APPROVED' THEN SYSDATETIME() ELSE NULL END);

SELECT TOP 1 LabResultID FROM @NewResults;";
        AddResultParameters(insert, request, isCritical, isAbnormal, userId);
        insert.Parameters.AddWithValue("@StaffID", staffId <= 0 ? DBNull.Value : staffId);
        insert.Parameters.AddWithValue("@LabOrderID", orderTest.LabOrderId);
        insert.Parameters.AddWithValue("@PatientID", orderTest.PatientId);
        insert.Parameters.AddWithValue("@LabTestID", orderTest.LabTestId);
        insert.Parameters.AddWithValue("@DialysisSessionID", orderTest.DialysisSessionId is null ? DBNull.Value : orderTest.DialysisSessionId);
        insert.Parameters.AddWithValue("@LabOrderTestID", orderTest.LabOrderTestId);
        return Convert.ToInt64(await insert.ExecuteScalarAsync());
    }

    private static async Task UpsertComponentAsync(SqlConnection conn, SqlTransaction tx, long labResultId, long labOrderTestId, int componentId, decimal? numericValue, string? textValue, bool isCritical, bool isAbnormal, string? notes, int userId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
DECLARE @ExistingID BIGINT;
SELECT @ExistingID = LabResultComponentID
FROM lab.LabResultComponents
WHERE LabResultID = @LabResultID AND LabTestComponentID = @ComponentID;

IF @ExistingID IS NULL
BEGIN
    INSERT INTO lab.LabResultComponents
    (LabResultID, LabOrderTestID, LabTestComponentID, NumericValue, TextValue, IsCritical, IsAbnormal, Notes, EnteredByUserID)
    VALUES
    (@LabResultID, @LabOrderTestID, @ComponentID, @NumericValue, @TextValue, @IsCritical, @IsAbnormal, @Notes, @UserID);
END
ELSE
BEGIN
    UPDATE lab.LabResultComponents
    SET NumericValue = @NumericValue,
        TextValue = @TextValue,
        IsCritical = @IsCritical,
        IsAbnormal = @IsAbnormal,
        Notes = @Notes,
        EnteredAt = SYSDATETIME(),
        EnteredByUserID = @UserID
    WHERE LabResultComponentID = @ExistingID;
END";
        cmd.Parameters.AddWithValue("@LabResultID", labResultId);
        cmd.Parameters.AddWithValue("@LabOrderTestID", labOrderTestId);
        cmd.Parameters.AddWithValue("@ComponentID", componentId);
        cmd.Parameters.AddWithValue("@NumericValue", numericValue is null ? DBNull.Value : numericValue);
        cmd.Parameters.AddWithValue("@TextValue", string.IsNullOrWhiteSpace(textValue) ? DBNull.Value : textValue.Trim());
        cmd.Parameters.AddWithValue("@IsCritical", isCritical);
        cmd.Parameters.AddWithValue("@IsAbnormal", isAbnormal);
        cmd.Parameters.AddWithValue("@Notes", string.IsNullOrWhiteSpace(notes) ? DBNull.Value : notes.Trim());
        cmd.Parameters.AddWithValue("@UserID", userId);
        await cmd.ExecuteNonQueryAsync();
    }

    private static (bool IsCritical, bool IsAbnormal) EvaluateComponent(ComponentDefinitionRow def, decimal? numericValue, string? textValue)
    {
        var critical = false;
        var abnormal = false;
        if (numericValue.HasValue)
        {
            critical = (def.CriticalLow.HasValue && numericValue.Value < def.CriticalLow.Value) || (def.CriticalHigh.HasValue && numericValue.Value > def.CriticalHigh.Value);
            abnormal = critical || (def.NormalLow.HasValue && numericValue.Value < def.NormalLow.Value) || (def.NormalHigh.HasValue && numericValue.Value > def.NormalHigh.Value);
        }

        var text = (textValue ?? string.Empty).Trim().ToUpperInvariant();
        if (text.Length > 0)
        {
            var normalWords = new[] { "NEGATIVE", "NIL", "NO GROWTH", "CLEAR", "PALE YELLOW", "YELLOW", "NORMAL" };
            abnormal = abnormal || !normalWords.Any(x => text == x || text.Contains(x));
            critical = critical || text.Contains("+++") || text.Contains("++++") || text.Contains("MANY") || text.Contains("SIGNIFICANT") || text.Contains("POSITIVE");
            if (def.ComponentCode is "NITRITE" or "LEUKOCYTE_ESTERASE" or "CULTURE_RESULT" or "BACTERIA")
                critical = critical || abnormal;
        }

        return (critical, abnormal);
    }

    private static void AddResultParameters(SqlCommand cmd, SaveUrineEsRequest request, bool isCritical, bool isAbnormal, int userId)
    {
        cmd.Parameters.AddWithValue("@TextValue", string.IsNullOrWhiteSpace(request.InterpretationText) ? DBNull.Value : request.InterpretationText.Trim());
        cmd.Parameters.AddWithValue("@IsCritical", isCritical);
        cmd.Parameters.AddWithValue("@IsAbnormal", isAbnormal);
        cmd.Parameters.AddWithValue("@InterpretationText", string.IsNullOrWhiteSpace(request.InterpretationText) ? DBNull.Value : request.InterpretationText.Trim());
        cmd.Parameters.AddWithValue("@RecommendationText", string.IsNullOrWhiteSpace(request.RecommendationText) ? DBNull.Value : request.RecommendationText.Trim());
        cmd.Parameters.AddWithValue("@UserID", userId);
        cmd.Parameters.AddWithValue("@ResultStatus", string.IsNullOrWhiteSpace(request.ResultStatus) ? "FINAL" : request.ResultStatus.Trim());
    }

    private static async Task<IReadOnlyCollection<LabTestItem>> LoadTestsAsync(SqlConnection conn)
    {
        var result = new List<LabTestItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT lt.LabTestID, lt.TestCode, lt.TestNameAr, c.CategoryNameAr, lt.IsNumeric,
       lt.IsComposite, lt.NormalLow, lt.NormalHigh, lt.CriticalLow, lt.CriticalHigh
FROM ref.LabTests lt
INNER JOIN ref.LabTestCategories c ON c.LabTestCategoryID = lt.LabTestCategoryID
WHERE lt.IsActive = 1
ORDER BY c.SortOrder, lt.SortOrder;";
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new LabTestItem(reader.GetInt32(0), reader.GetString(1), reader.GetString(2), reader.GetString(3),
                reader.GetBoolean(4), reader.GetBoolean(5), ReadDecimal(reader, 6), ReadDecimal(reader, 7), ReadDecimal(reader, 8), ReadDecimal(reader, 9)));
        }

        return result;
    }

    private static async Task<IReadOnlyCollection<LookupItem>> LoadLookupAsync(SqlConnection conn, string sql)
    {
        var result = new List<LookupItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new LookupItem(Convert.ToInt32(reader.GetValue(0)), reader.GetString(1), reader.GetString(2)));
        return result;
    }

    private static string? FormatRange(decimal? low, decimal? high)
    {
        if (low is null && high is null) return null;
        if (low is null) return $"<= {high:0.####}";
        if (high is null) return $">= {low:0.####}";
        return $"{low:0.####} - {high:0.####}";
    }

    private static string NormalizeTestCode(string testCode) => (testCode ?? string.Empty).Trim().Replace("-", "_").ToUpperInvariant();
    private static string? ReadString(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : reader.GetString(ordinal);
    private static decimal? ReadDecimal(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : reader.GetDecimal(ordinal);
    private static int GetUserId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");
    private static int GetStaffId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("staff_id")?.Value ?? "0");

    private readonly record struct SessionPatient(int PatientId, string MedicalRecordNo, string PatientName, int? DoctorId, int SessionStatusId);
    private readonly record struct PositiveInfectionResult(long LabResultId, int PatientId, long LabOrderId, string ResultText, string TestCode, string TestNameAr, string InfectionCode, int PriorityNo);
    private readonly record struct CompositeOrderTest(long LabOrderTestId, int LabTestId, int PatientId, long? DialysisSessionId, long? LabResultId, long LabOrderId);
    private sealed record ComponentDefinitionRow(
        int LabTestComponentId,
        string ComponentCode,
        string ComponentNameAr,
        string DataType,
        decimal? NormalLow,
        decimal? NormalHigh,
        decimal? CriticalLow,
        decimal? CriticalHigh,
        bool IsRequired);
}
