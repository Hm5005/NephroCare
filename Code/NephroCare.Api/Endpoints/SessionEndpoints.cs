using System.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class SessionEndpoints
{
    public static IEndpointRouteBuilder MapSessionEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/sessions").RequireAuthorization().WithTags("Dialysis Sessions");

        group.MapGet("/lookups", GetLookupsAsync);
        group.MapGet("/today", GetTodaySessionsAsync);
        group.MapGet("/", SearchAsync);
        group.MapGet("/{id:long}", GetAsync);
        group.MapGet("/{id:long}/operations", GetOperationsAsync);
        group.MapPost("/", CreateAsync);
        group.MapPut("/{id:long}", UpdateAsync);
        group.MapDelete("/{id:long}", CancelAsync);
        group.MapPost("/{id:long}/approve", ApproveAsync);
        group.MapPost("/{id:long}/reopen", ReopenAsync);

        return app;
    }

    private static async Task<IResult> GetLookupsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new SessionLookups(
            await LoadLookupAsync(conn, "SELECT PatientID, MedicalRecordNo, FullNameAr FROM core.Patients WHERE PatientStatusID = 1 ORDER BY FullNameAr"),
            await LoadLookupAsync(conn, "SELECT TreatmentGroupID, GroupCode, GroupNameAr FROM dialysis.TreatmentGroups WHERE IsActive = 1 ORDER BY GroupNameAr"),
            await LoadLookupAsync(conn, "SELECT StaffID, ISNULL(StaffNo, N''), FullNameAr FROM core.Staff WHERE IsActive = 1 AND IsDoctor = 1 ORDER BY FullNameAr"),
            await LoadLookupAsync(conn, "SELECT StaffID, ISNULL(StaffNo, N''), FullNameAr FROM core.Staff WHERE IsActive = 1 AND IsNurse = 1 ORDER BY FullNameAr"),
            await LoadLookupAsync(conn, "SELECT InfectionTypeID, InfectionCode, InfectionNameAr FROM ref.InfectionTypes WHERE IsActive = 1 ORDER BY InfectionTypeID"),
            await LoadLookupAsync(conn, "SELECT ShiftTypeID, ShiftCode, ShiftNameAr FROM ref.ShiftTypes WHERE IsActive = 1 ORDER BY SortOrder"),
            await LoadLookupAsync(conn, "SELECT RouteID, RouteCode, RouteNameAr FROM ref.MedicationRoutes WHERE IsActive = 1 ORDER BY RouteID"),
            await LoadLookupAsync(conn, "SELECT TOP 200 InventoryItemID, ISNULL(ItemCode, N''), ItemNameAr FROM inventory.InventoryItems WHERE IsActive = 1 ORDER BY ItemNameAr"),
            await LoadLookupAsync(conn, "SELECT MachineID, MachineCode, ISNULL(MachineName, MachineCode) FROM dialysis.DialysisMachines WHERE IsActive = 1 AND DeviceStatusID = 1 ORDER BY MachineCode"));
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> GetTodaySessionsAsync(HttpContext ctx, Db db, DateOnly? date)
    {
        if (!ctx.User.HasPermission("SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();

        var targetDate = date ?? DateOnly.FromDateTime(DateTime.Today);
        var dayName = ArabicDayName(targetDate.DayOfWeek);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName,
       doc.FullNameAr AS DoctorName, tg.TreatmentGroupID, tg.GroupNameAr,
       sh.ShiftNameAr, tg.StartTime, tg.EndTime, it.InfectionNameAr,
       ds.DialysisSessionID, ds.SessionNo, st.StatusNameAr AS SessionStatus,
       ast.StatusNameAr AS AttendanceStatus, ds.CheckedInAt, ds.MachineID, ds.BedID
FROM core.Patients p
INNER JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID = tg.SupervisingDoctorID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = tg.ShiftTypeID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
LEFT JOIN dialysis.DialysisSessions ds ON ds.PatientID = p.PatientID AND ds.SessionDate = @SessionDate AND ds.SessionStatusID <> 4
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
LEFT JOIN ref.PatientAttendanceStatuses ast ON ast.AttendanceStatusID = ds.AttendanceStatusID
WHERE p.PatientStatusID = 1
  AND tg.IsActive = 1
  AND tg.ScheduledDays LIKE @DayLike
  AND (@LimitToAssigned = 0 OR tg.SupervisingDoctorID = @StaffID)
ORDER BY sh.SortOrder, tg.StartTime, p.FullNameAr;";
        cmd.Parameters.AddWithValue("@SessionDate", targetDate.ToDateTime(TimeOnly.MinValue));
        cmd.Parameters.AddWithValue("@DayLike", $"%{dayName}%");
        cmd.Parameters.AddWithValue("@LimitToAssigned", LimitToAssignedPatients(ctx) ? 1 : 0);
        cmd.Parameters.AddWithValue("@StaffID", GetStaffId(ctx));
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> SearchAsync(HttpContext ctx, Db db, string? search, DateOnly? date)
    {
        if (!ctx.User.HasPermission("SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 150 ds.DialysisSessionID, ds.SessionNo, ds.PatientID, ds.TreatmentGroupID, ds.MachineID, p.FullNameAr, p.MedicalRecordNo,
       ds.SessionDate, ds.PlannedStartTime, it.InfectionNameAr, doc.FullNameAr AS DoctorName,
       st.StatusNameAr, ds.ScheduledDays
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
INNER JOIN ref.InfectionTypes it ON it.InfectionTypeID = ds.InfectionTypeID
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
LEFT JOIN core.Staff doc ON doc.StaffID = ds.ResponsibleDoctorID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = COALESCE(ds.TreatmentGroupID, p.CurrentTreatmentGroupID)
WHERE ds.SessionStatusID <> 4
  AND (@Date IS NULL OR ds.SessionDate = @Date)
  AND (@LimitToAssigned = 0 OR tg.SupervisingDoctorID = @StaffID)
  AND (@Search IS NULL OR p.FullNameAr LIKE @Like OR p.MedicalRecordNo LIKE @Like OR ds.SessionNo LIKE @Like)
ORDER BY ds.SessionDate DESC, ds.DialysisSessionID DESC;";
        var term = string.IsNullOrWhiteSpace(search) ? null : search.Trim();
        cmd.Parameters.AddWithValue("@Search", (object?)term ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Like", $"%{term}%");
        cmd.Parameters.AddWithValue("@Date", date.HasValue ? date.Value.ToDateTime(TimeOnly.MinValue) : DBNull.Value);
        cmd.Parameters.AddWithValue("@LimitToAssigned", LimitToAssignedPatients(ctx) ? 1 : 0);
        cmd.Parameters.AddWithValue("@StaffID", GetStaffId(ctx));

        var result = new List<SessionListItem>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new SessionListItem(
                reader.GetInt64(0),
                reader.GetString(1),
                reader.GetInt32(2),
                ReadInt(reader, 3),
                ReadInt(reader, 4),
                reader.GetString(5),
                reader.GetString(6),
                DateOnly.FromDateTime(reader.GetDateTime(7)),
                reader.IsDBNull(8) ? null : reader.GetDateTime(8).ToString("HH:mm"),
                reader.GetString(9),
                reader.IsDBNull(10) ? null : reader.GetString(10),
                reader.GetString(11),
                reader.IsDBNull(12) ? null : reader.GetString(12)));
        }

        return Results.Ok(new { success = true, data = result });
    }

    private static async Task<IResult> GetAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var item = await FindAsync(conn, id);
        return item is null
            ? Results.NotFound(new { success = false, message = "ملف الجلسة غير موجود" })
            : Results.Ok(new { success = true, data = item });
    }

    private static async Task<IResult> GetOperationsAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var summary = await OneAsync(conn, @"
SELECT ds.DialysisSessionID, ds.SessionNo, ds.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName,
       ds.SessionDate, st.StatusCode, st.StatusNameAr, ds.AttendanceStatusID, ast.StatusNameAr AS AttendanceStatusNameAr,
       ds.ActualStartTime, ds.ActualEndTime, ds.TotalSessionCost,
       m.MachineCode, m.MachineName,
       CASE WHEN st.StatusCode = N'OPEN' THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS IsOpen,
       CASE WHEN st.StatusCode IN (N'COMPLETED', N'CANCELLED', N'APPROVED', N'ABSENT') THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS IsLocked
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
LEFT JOIN ref.PatientAttendanceStatuses ast ON ast.AttendanceStatusID=ds.AttendanceStatusID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=ds.MachineID
WHERE ds.DialysisSessionID=@ID;", ("@ID", id));
        if (summary.Count == 0) return Results.NotFound(new { success = false, message = "الجلسة غير موجودة" });

        var data = new
        {
            summary,
            readings = await RowsAsync(conn, @"
SELECT ReadingHourNo, ReadingTime, BodyWeight_Kg AS BodyWeightKg, SystolicBP, DiastolicBP, Pulse, SPO2,
       Temperature_C AS TemperatureC, BFR_ML_Min AS BfrMlMin, VP, UFRate_ML_Hour AS UfRateMlHour, Comments
FROM dialysis.SessionReadings
WHERE DialysisSessionID=@ID
ORDER BY ISNULL(ReadingHourNo,99), ReadingTime;", ("@ID", id)),
            complications = await RowsAsync(conn, @"
SELECT c.SessionComplicationID, c.OccurredAt, ct.ComplicationNameAr, sv.SeverityNameAr,
       c.DescriptionText, c.ActionTaken, c.DoctorNotified, u.DisplayName AS RecordedBy
FROM dialysis.SessionComplications c
LEFT JOIN ref.SessionComplicationTypes ct ON ct.SessionComplicationTypeID=c.ComplicationTypeID
OUTER APPLY (SELECT CASE c.SeverityID WHEN 1 THEN N'خفيفة' WHEN 2 THEN N'متوسطة' WHEN 3 THEN N'شديدة' ELSE N'غير محددة' END AS SeverityNameAr) sv
LEFT JOIN sec.Users u ON u.UserID=c.RecordedByUserID
WHERE c.DialysisSessionID=@ID
ORDER BY c.OccurredAt DESC;", ("@ID", id)),
            labOrders = await RowsAsync(conn, @"
SELECT lo.LabOrderID, lo.LabOrderNo, lo.OrderedAt, lo.OrderStatus, lo.PriorityCode,
       COUNT(lot.LabOrderTestID) AS TestCount,
       SUM(CASE WHEN lot.TestStatus IN (N'RESULTED', N'APPROVED') THEN 1 ELSE 0 END) AS ResultedCount,
       SUM(CASE WHEN ISNULL(lr.IsCritical,0)=1 THEN 1 ELSE 0 END) AS CriticalCount
FROM lab.LabOrders lo
LEFT JOIN lab.LabOrderTests lot ON lot.LabOrderID=lo.LabOrderID
LEFT JOIN lab.LabResults lr ON lr.LabOrderTestID=lot.LabOrderTestID
WHERE lo.DialysisSessionID=@ID
GROUP BY lo.LabOrderID, lo.LabOrderNo, lo.OrderedAt, lo.OrderStatus, lo.PriorityCode
ORDER BY lo.OrderedAt DESC;", ("@ID", id)),
            issues = await RowsAsync(conn, @"
SELECT v.IssueVoucherID, v.IssueVoucherNo, v.IssueTypeCode, v.IssueStatus, v.IssueDate, v.ApprovedAt,
       COUNT(i.IssueVoucherItemID) AS ItemCount,
       SUM(i.Quantity * ISNULL(i.UnitCost,0)) AS TotalCost
FROM inventory.IssueVouchers v
LEFT JOIN inventory.IssueVoucherItems i ON i.IssueVoucherID=v.IssueVoucherID
WHERE v.DialysisSessionID=@ID
GROUP BY v.IssueVoucherID, v.IssueVoucherNo, v.IssueTypeCode, v.IssueStatus, v.IssueDate, v.ApprovedAt
ORDER BY v.IssueDate DESC;", ("@ID", id)),
            doctorActions = await RowsAsync(conn, @"
SELECT d.DoctorClinicalDecisionID, d.CreatedAt, d.DecisionType, d.DecisionText,
       d.RequiresFollowUp, d.FollowUpDate, s.FullNameAr AS DoctorName,
       ro.RadiologyOrderNo, ro.OrderStatus AS RadiologyStatus
FROM clinical.DoctorClinicalDecisions d
LEFT JOIN core.Staff s ON s.StaffID=d.DoctorStaffID
LEFT JOIN radiology.RadiologyOrders ro ON ro.DialysisSessionID=d.DialysisSessionID
    AND ro.ClinicalNotes=d.DecisionText
WHERE d.DialysisSessionID=@ID
ORDER BY d.CreatedAt DESC;", ("@ID", id)),
            events = await RowsAsync(conn, @"
SELECT TOP 80 CreatedAt, ActionName, EntityName, EntityID, OperationType, Notes, ScreenName, IsSensitive
FROM audit.AuditLogs
WHERE DialysisSessionID=@ID
   OR EntityID=CONVERT(nvarchar(50), @ID)
   OR Notes LIKE N'%Session=' + CONVERT(nvarchar(50), @ID) + N'%'
ORDER BY CreatedAt DESC;", ("@ID", id))
        };

        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> CreateAsync(HttpContext ctx, Db db, SaveSessionRequest request)
    {
        if (!ctx.User.HasPermission("SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var validation = Validate(request);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var userId = GetUserId(ctx);
            if (request.MachineId.HasValue) await EnsureMachineAvailableAsync(conn, (SqlTransaction)tx, request.MachineId.Value);
            var prescriptionId = await InsertPrescriptionAsync(conn, (SqlTransaction)tx, request, userId);
            var sessionId = await InsertSessionAsync(conn, (SqlTransaction)tx, request, prescriptionId, userId);
            if (request.MachineId.HasValue) await OccupyMachineAsync(conn, (SqlTransaction)tx, request.MachineId.Value, sessionId, request, userId);
            await EnsurePrimaryDoctorAssignmentAsync(conn, (SqlTransaction)tx, request.PatientId, request.ResponsibleDoctorId!.Value, userId);
            await ReplaceMedicationsAsync(conn, (SqlTransaction)tx, sessionId, request.Medications, userId);
            await CreateSessionInventoryIssueAsync(conn, (SqlTransaction)tx, sessionId, request, userId);
            await ReplaceReadingsAsync(conn, (SqlTransaction)tx, sessionId, request.Readings, userId);
            await tx.CommitAsync();
            return Results.Created($"/api/sessions/{sessionId}", new { success = true, message = "تم إنشاء ملف الجلسة", data = new { dialysisSessionId = sessionId } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> UpdateAsync(HttpContext ctx, Db db, long id, SaveSessionRequest request)
    {
        if (!ctx.User.HasPermission("SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var validation = Validate(request);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var userId = GetUserId(ctx);
            var prescriptionId = await GetPrescriptionIdAsync(conn, (SqlTransaction)tx, id);
            if (prescriptionId is null)
            {
                await tx.RollbackAsync();
                return Results.NotFound(new { success = false, message = "ملف الجلسة غير موجود" });
            }

            var status = await GetSessionStatusAsync(conn, (SqlTransaction)tx, id);
            if (status.StatusId == 1)
            {
                var affectedSchedule = await UpdateSessionScheduleOnlyAsync(conn, (SqlTransaction)tx, id, request);
                if (affectedSchedule == 0)
                {
                    await tx.RollbackAsync();
                    return Results.NotFound(new { success = false, message = "ملف الجلسة غير موجود" });
                }

                var generated = await SyncFuturePatientSessionsAsync(conn, (SqlTransaction)tx, request, GetUserId(ctx));
                await AuditWriter.WriteAsync(conn, ctx, "SESSION_SCHEDULE_UPDATE", "dialysis.DialysisSessions", id.ToString(), null, $"Generated={generated.Created};Cancelled={generated.Cancelled}", (SqlTransaction)tx);
                await tx.CommitAsync();
                return Results.Ok(new { success = true, message = $"تم تحديث أيام الجلسات ومزامنة الجدول القادم. تم إنشاء {generated.Created} جلسة وإلغاء {generated.Cancelled} جلسة غير نشطة غير مطابقة." });
            }

            if (status.StatusId != 6)
            {
                await tx.RollbackAsync();
                return Results.BadRequest(new
                {
                    success = false,
                    message = $"لا يمكن تعديل بيانات الجلسة الطبية أو القراءات أو الأدوية إلا إذا كانت الجلسة مفتوحة. الحالة الحالية: {status.StatusName ?? "غير محددة"}"
                });
            }

            await UpdatePrescriptionAsync(conn, (SqlTransaction)tx, prescriptionId.Value, request);
            if (request.MachineId.HasValue) await EnsureMachineForUpdateAsync(conn, (SqlTransaction)tx, id, request.MachineId.Value);
            var affected = await UpdateSessionAsync(conn, (SqlTransaction)tx, id, request);
            if (affected == 0)
            {
                await tx.RollbackAsync();
                return Results.NotFound(new { success = false, message = "ملف الجلسة غير موجود" });
            }

            await ReplaceMedicationsAsync(conn, (SqlTransaction)tx, id, request.Medications, userId);
            await CreateSessionInventoryIssueAsync(conn, (SqlTransaction)tx, id, request, userId);
            await ReplaceReadingsAsync(conn, (SqlTransaction)tx, id, request.Readings, userId);
            if (request.MachineId.HasValue) await OccupyMachineAsync(conn, (SqlTransaction)tx, request.MachineId.Value, id, request, userId);
            await EnsurePrimaryDoctorAssignmentAsync(conn, (SqlTransaction)tx, request.PatientId, request.ResponsibleDoctorId!.Value, userId);
            await SyncFuturePatientSessionsAsync(conn, (SqlTransaction)tx, request, userId);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تحديث ملف الجلسة" });
        }
        catch (SqlException ex)
        {
            try { await tx.RollbackAsync(); } catch { }
            return Results.BadRequest(new
            {
                success = false,
                message = ex.Number == 50000
                    ? "لا يمكن حفظ التعديل لأن الجلسة ليست مفتوحة أو لأنها مكتملة/غياب/ملغاة. افتح الجلسة أولًا ثم أدخل البيانات الطبية."
                    : "تعذر حفظ تعديل الجلسة بسبب خطأ في قاعدة البيانات."
            });
        }
        catch
        {
            try { await tx.RollbackAsync(); } catch { }
            return Results.Json(new { success = false, message = "تعذر حفظ تعديل الجلسة. راجع حالة الجلسة ثم حاول مرة أخرى." }, statusCode: StatusCodes.Status500InternalServerError);
        }
    }

    private static async Task<IResult> CancelAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'CANCELLED'),
    ClosedAt = SYSDATETIME(),
    ClosedByUserID = @UserID
WHERE DialysisSessionID = @ID
  AND SessionStatusID IN (SELECT SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode IN (N'PLANNED', N'OPEN'));";
        cmd.Parameters.AddWithValue("@ID", id);
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        var affected = await cmd.ExecuteNonQueryAsync();
        if (affected == 0)
        {
            await using var exists = conn.CreateCommand();
            exists.CommandText = "SELECT COUNT(*) FROM dialysis.DialysisSessions WHERE DialysisSessionID = @ID;";
            exists.Parameters.AddWithValue("@ID", id);
            return Convert.ToInt32(await exists.ExecuteScalarAsync()) == 0
                ? Results.NotFound(new { success = false, message = "ملف الجلسة غير موجود" })
                : Results.BadRequest(new { success = false, message = "لا يمكن إلغاء جلسة معتمدة أو منتهية أو مسجلة غياب. للتعديل استخدم الرجوع عن الاعتماد أولًا." });
        }
        await ReleaseMachineForSessionAsync(conn, null, id, GetUserId(ctx), "SESSION_CANCEL");
        await AuditWriter.WriteAsync(conn, ctx, "SESSION_CANCEL", "dialysis.DialysisSessions", id.ToString(), null, "إلغاء الجلسة");
        return Results.Ok(new { success = true, message = "تم إلغاء الجلسة" });
    }

    private static async Task<IResult> ApproveAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("SESSION.APPROVE")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await CanApproveSessionAsync(conn, ctx, id)) return PermissionExtensions.ForbiddenArabic();

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'APPROVED'),
    ApprovedAt = SYSDATETIME(),
    ApprovedByDoctorID = @StaffID,
    ActualEndTime = COALESCE(ActualEndTime, SYSDATETIME()),
    AttendanceStatusID = (SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=N'COMPLETED'),
    ClosedAt = SYSDATETIME(),
    ClosedByUserID = @UserID
WHERE DialysisSessionID = @ID
  AND SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'OPEN');";
        cmd.Parameters.AddWithValue("@ID", id);
        cmd.Parameters.AddWithValue("@StaffID", GetStaffId(ctx) == 0 ? DBNull.Value : GetStaffId(ctx));
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        var affected = await cmd.ExecuteNonQueryAsync();
        if (affected == 0) return Results.BadRequest(new { success = false, message = "الجلسة معتمدة مسبقا أو غير موجودة" });
        await ReleaseMachineForSessionAsync(conn, null, id, GetUserId(ctx), "SESSION_APPROVE");
        await AuditWriter.WriteAsync(conn, ctx, "SESSION_APPROVE", "dialysis.DialysisSessions", id.ToString(), null, "اعتماد وإغلاق الجلسة");
        return affected == 0
            ? Results.BadRequest(new { success = false, message = "الجلسة معتمدة مسبقا أو غير موجودة" })
            : Results.Ok(new { success = true, message = "تم اعتماد الجلسة وإغلاقها" });
    }

    private static async Task<IResult> ReopenAsync(HttpContext ctx, Db db, long id, ReopenSessionRequest request)
    {
        if (!ctx.User.HasPermission("SESSION.APPROVE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(request.Reason))
            return Results.BadRequest(new { success = false, message = "سبب الرجوع عن الاعتماد مطلوب" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await CanApproveSessionAsync(conn, ctx, id)) return PermissionExtensions.ForbiddenArabic();

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'OPEN'),
    ApprovalRevokedAt = SYSDATETIME(),
    ApprovalRevokedByUserID = @UserID,
    ApprovalRevocationReason = @Reason,
    ClosedAt = NULL,
    ClosedByUserID = NULL
WHERE DialysisSessionID = @ID
  AND SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'APPROVED');";
        cmd.Parameters.AddWithValue("@ID", id);
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        cmd.Parameters.AddWithValue("@Reason", request.Reason.Trim());
        var affected = await cmd.ExecuteNonQueryAsync();
        if (affected == 0) return Results.BadRequest(new { success = false, message = "لا توجد جلسة معتمدة للرجوع عنها" });
        await AuditWriter.WriteAsync(conn, ctx, "SESSION_APPROVAL_REVOKE", "dialysis.DialysisSessions", id.ToString(), "معتمدة", request.Reason.Trim());
        return affected == 0
            ? Results.BadRequest(new { success = false, message = "لا توجد جلسة معتمدة للرجوع عنها" })
            : Results.Ok(new { success = true, message = "تم الرجوع عن الاعتماد وأصبحت الجلسة قابلة للتعديل" });
    }

    private static IResult? Validate(SaveSessionRequest request)
    {
        if (request.PatientId <= 0) return Results.BadRequest(new { success = false, message = "اختيار المريض مطلوب" });
        if (request.ResponsibleDoctorId is null or <= 0) return Results.BadRequest(new { success = false, message = "الطبيب المسؤول مطلوب" });
        if (request.InfectionTypeId == 0) return Results.BadRequest(new { success = false, message = "نوع العدوى مطلوب في ملف الجلسة" });
        if (string.IsNullOrWhiteSpace(request.ScheduledDays)) return Results.BadRequest(new { success = false, message = "حدد أيام الجلسات" });
        return null;
    }

    private static async Task<long> InsertSessionAsync(SqlConnection conn, SqlTransaction tx, SaveSessionRequest request, int prescriptionId, int userId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
DECLARE @NewSessions TABLE (DialysisSessionID BIGINT);
INSERT INTO dialysis.DialysisSessions
(
    SessionNo, PatientID, TreatmentGroupID, MachineID, DialysisPrescriptionID, SessionDate, ShiftTypeID, ResponsibleDoctorID,
    ResponsibleNurseID, SessionStatusID, PlannedStartTime, SessionNotes, CreatedByUserID,
    InfectionTypeID, WeeklySessionCount, ScheduledDays, TreatmentPlanText
)
OUTPUT INSERTED.DialysisSessionID INTO @NewSessions
VALUES
(
    @SessionNo, @PatientID, @TreatmentGroupID, @MachineID, @PrescriptionID, @SessionDate, @ShiftTypeID, @ResponsibleDoctorID,
    @ResponsibleNurseID, 6, @PlannedStartTime, @SessionNotes, @UserID,
    @InfectionTypeID, @WeeklySessionCount, @ScheduledDays, @TreatmentPlanText
);
SELECT TOP 1 DialysisSessionID FROM @NewSessions;";
        AddSessionParameters(cmd, request);
        cmd.Parameters.AddWithValue("@SessionNo", await Numbering.NextAsync(conn, "SESSION", tx));
        cmd.Parameters.AddWithValue("@PrescriptionID", prescriptionId);
        cmd.Parameters.AddWithValue("@UserID", userId);
        return Convert.ToInt64(await cmd.ExecuteScalarAsync());
    }

    private static async Task<int> UpdateSessionAsync(SqlConnection conn, SqlTransaction tx, long id, SaveSessionRequest request)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
UPDATE dialysis.DialysisSessions SET
    PatientID = @PatientID,
    TreatmentGroupID = @TreatmentGroupID,
    MachineID = @MachineID,
    SessionDate = @SessionDate,
    ShiftTypeID = @ShiftTypeID,
    ResponsibleDoctorID = @ResponsibleDoctorID,
    ResponsibleNurseID = @ResponsibleNurseID,
    PlannedStartTime = @PlannedStartTime,
    SessionNotes = @SessionNotes,
    InfectionTypeID = @InfectionTypeID,
    WeeklySessionCount = @WeeklySessionCount,
    ScheduledDays = @ScheduledDays,
    TreatmentPlanText = @TreatmentPlanText
WHERE DialysisSessionID = @ID
  AND ISNULL(SessionStatusID, 0) <> 8;";
        AddSessionParameters(cmd, request);
        cmd.Parameters.AddWithValue("@ID", id);
        return await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<int> UpdateSessionScheduleOnlyAsync(SqlConnection conn, SqlTransaction tx, long id, SaveSessionRequest request)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
UPDATE dialysis.DialysisSessions SET
    PatientID = @PatientID,
    TreatmentGroupID = @TreatmentGroupID,
    MachineID = @MachineID,
    SessionDate = @SessionDate,
    ShiftTypeID = @ShiftTypeID,
    ResponsibleDoctorID = @ResponsibleDoctorID,
    ResponsibleNurseID = @ResponsibleNurseID,
    PlannedStartTime = @PlannedStartTime,
    SessionNotes = @SessionNotes,
    InfectionTypeID = @InfectionTypeID,
    WeeklySessionCount = @WeeklySessionCount,
    ScheduledDays = @ScheduledDays,
    TreatmentPlanText = @TreatmentPlanText
WHERE DialysisSessionID = @ID
  AND SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'PLANNED');";
        AddSessionParameters(cmd, request);
        cmd.Parameters.AddWithValue("@ID", id);
        return await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<(int Created, int Cancelled)> SyncFuturePatientSessionsAsync(SqlConnection conn, SqlTransaction tx, SaveSessionRequest request, int userId)
    {
        var selectedDays = ParseScheduledDays(request.ScheduledDays);
        if (selectedDays.Count == 0) return (0, 0);

        var from = DateOnly.FromDateTime(DateTime.Today);
        var to = from.AddDays(60);
        var cancelled = 0;

        var future = new List<(long Id, DateOnly Date)>();
        await using (var list = conn.CreateCommand())
        {
            list.Transaction = tx;
            list.CommandText = @"
SELECT DialysisSessionID, SessionDate
FROM dialysis.DialysisSessions
WHERE PatientID=@PatientID
  AND SessionDate>=@FromDate
  AND SessionDate<=@ToDate
  AND SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'PLANNED');";
            list.Parameters.AddWithValue("@PatientID", request.PatientId);
            list.Parameters.AddWithValue("@FromDate", from.ToDateTime(TimeOnly.MinValue));
            list.Parameters.AddWithValue("@ToDate", to.ToDateTime(TimeOnly.MinValue));
            await using var reader = await list.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                future.Add((Convert.ToInt64(reader.GetValue(0)), DateOnly.FromDateTime(Convert.ToDateTime(reader.GetValue(1)))));
            }
        }

        foreach (var session in future)
        {
            if (selectedDays.Contains(ArabicDayNative(session.Date.DayOfWeek))) continue;
            await using var cancel = conn.CreateCommand();
            cancel.Transaction = tx;
            cancel.CommandText = @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'CANCELLED'),
    AttendanceStatusID=(SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=N'CANCELLED_BY_CENTER'),
    AbsenceReason=N'إلغاء تلقائي بسبب تعديل أيام الجلسات',
    ClosedAt=SYSDATETIME(),
    ClosedByUserID=@UserID
WHERE DialysisSessionID=@ID
  AND SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'PLANNED');";
            cancel.Parameters.AddWithValue("@ID", session.Id);
            cancel.Parameters.AddWithValue("@UserID", userId);
            cancelled += await cancel.ExecuteNonQueryAsync();
        }

        var created = 0;
        for (var day = from; day <= to; day = day.AddDays(1))
        {
            if (!selectedDays.Contains(ArabicDayNative(day.DayOfWeek))) continue;

            await using var exists = conn.CreateCommand();
            exists.Transaction = tx;
            exists.CommandText = @"
SELECT COUNT(*)
FROM dialysis.DialysisSessions
WHERE PatientID=@PatientID
  AND SessionDate=@SessionDate
  AND SessionStatusID NOT IN (SELECT SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'CANCELLED');";
            exists.Parameters.AddWithValue("@PatientID", request.PatientId);
            exists.Parameters.AddWithValue("@SessionDate", day.ToDateTime(TimeOnly.MinValue));
            if (Convert.ToInt32(await exists.ExecuteScalarAsync()) > 0) continue;

            await using var insert = conn.CreateCommand();
            insert.Transaction = tx;
            insert.CommandText = @"
INSERT INTO dialysis.DialysisSessions
(SessionNo, PatientID, TreatmentGroupID, MachineID, SessionDate, ShiftTypeID, ResponsibleDoctorID, ResponsibleNurseID,
 SessionStatusID, PlannedStartTime, SessionNotes, CreatedByUserID, InfectionTypeID, WeeklySessionCount, ScheduledDays, TreatmentPlanText, AttendanceStatusID)
VALUES
(@SessionNo, @PatientID, @TreatmentGroupID, NULL, @SessionDate, @ShiftTypeID, @ResponsibleDoctorID, @ResponsibleNurseID,
  (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'PLANNED'), @PlannedStartTime, @SessionNotes, @UserID, @InfectionTypeID, @WeeklySessionCount, @ScheduledDays, @TreatmentPlanText,
  (SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=N'SCHEDULED'));";
            insert.Parameters.AddWithValue("@SessionNo", await Numbering.NextAsync(conn, "SESSION", tx));
            insert.Parameters.AddWithValue("@PatientID", request.PatientId);
            insert.Parameters.AddWithValue("@TreatmentGroupID", DbValue(request.TreatmentGroupId));
            insert.Parameters.AddWithValue("@SessionDate", day.ToDateTime(TimeOnly.MinValue));
            insert.Parameters.AddWithValue("@ShiftTypeID", DbValue(request.ShiftTypeId));
            insert.Parameters.AddWithValue("@ResponsibleDoctorID", DbValue(request.ResponsibleDoctorId));
            insert.Parameters.AddWithValue("@ResponsibleNurseID", DbValue(request.ResponsibleNurseId));
            insert.Parameters.AddWithValue("@PlannedStartTime", DbValue(CombineDateAndTime(day, request.PlannedStartTime)));
            insert.Parameters.AddWithValue("@SessionNotes", DbValue(request.SessionNotes));
            insert.Parameters.AddWithValue("@UserID", userId);
            insert.Parameters.AddWithValue("@InfectionTypeID", request.InfectionTypeId);
            insert.Parameters.AddWithValue("@WeeklySessionCount", DbValue(request.WeeklySessionCount));
            insert.Parameters.AddWithValue("@ScheduledDays", request.ScheduledDays ?? "");
            insert.Parameters.AddWithValue("@TreatmentPlanText", DbValue(request.TreatmentPlanText));
            created += await insert.ExecuteNonQueryAsync();
        }

        return (created, cancelled);
    }

    private static async Task EnsurePrimaryDoctorAssignmentAsync(SqlConnection conn, SqlTransaction tx, int patientId, int doctorStaffId, int userId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
UPDATE core.PatientDoctorAssignments
SET EndDate = CONVERT(date, DATEADD(day, -1, GETDATE()))
WHERE PatientID = @PatientID
  AND IsPrimary = 1
  AND EndDate IS NULL
  AND DoctorStaffID <> @DoctorStaffID;

IF NOT EXISTS (
    SELECT 1
    FROM core.PatientDoctorAssignments
    WHERE PatientID = @PatientID
      AND DoctorStaffID = @DoctorStaffID
      AND IsPrimary = 1
      AND EndDate IS NULL
)
BEGIN
    INSERT INTO core.PatientDoctorAssignments
    (PatientID, DoctorStaffID, AssignmentType, StartDate, IsPrimary, Notes, CreatedByUserID)
    VALUES
    (@PatientID, @DoctorStaffID, N'PRIMARY', CONVERT(date, GETDATE()), 1, N'ربط تلقائي من ملف جلسة الغسيل', @UserID);
END;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        cmd.Parameters.AddWithValue("@DoctorStaffID", doctorStaffId);
        cmd.Parameters.AddWithValue("@UserID", userId);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<int> InsertPrescriptionAsync(SqlConnection conn, SqlTransaction tx, SaveSessionRequest request, int userId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
INSERT INTO dialysis.DialysisPrescriptions
(
    PatientID, PrescriptionDate, EffectiveFrom, PrescribingDoctorID,
    DialysisTimeMinutes, DialyzerType, NeedleSize, BFR_ML_Min, OBW_Kg, UFGoal_L,
    UFRate_ML_Hour, DryWeight_Kg, TotalHeparinDose, ExtracorporealDose, InfusionDose,
    TotalHeparinVolumeML, ErythropoietinName, ErythropoietinWeeklyDose,
    ErythropoietinTotalDose_IU_Kg, Notes, CreatedByUserID
)
OUTPUT INSERTED.DialysisPrescriptionID
VALUES
(
    @PatientID, @SessionDate, @SessionDate, @ResponsibleDoctorID,
    @DialysisTimeMinutes, @DialyzerType, @NeedleSize, @BFR, @OBW, @UFGoal,
    @UFRate, @DryWeight, @TotalHeparinDose, @ExtracorporealDose, @InfusionDose,
    @TotalHeparinVolume, @ErythropoietinName, @ErythropoietinWeeklyDose,
    @ErythropoietinTotalDose, @PrescriptionNotes, @UserID
);";
        AddSessionParameters(cmd, request);
        AddPrescriptionParameters(cmd, request.Prescription);
        cmd.Parameters.AddWithValue("@UserID", userId);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task UpdatePrescriptionAsync(SqlConnection conn, SqlTransaction tx, int id, SaveSessionRequest request)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
UPDATE dialysis.DialysisPrescriptions SET
    PatientID = @PatientID,
    PrescriptionDate = @SessionDate,
    EffectiveFrom = @SessionDate,
    PrescribingDoctorID = @ResponsibleDoctorID,
    DialysisTimeMinutes = @DialysisTimeMinutes,
    DialyzerType = @DialyzerType,
    NeedleSize = @NeedleSize,
    BFR_ML_Min = @BFR,
    OBW_Kg = @OBW,
    UFGoal_L = @UFGoal,
    UFRate_ML_Hour = @UFRate,
    DryWeight_Kg = @DryWeight,
    TotalHeparinDose = @TotalHeparinDose,
    ExtracorporealDose = @ExtracorporealDose,
    InfusionDose = @InfusionDose,
    TotalHeparinVolumeML = @TotalHeparinVolume,
    ErythropoietinName = @ErythropoietinName,
    ErythropoietinWeeklyDose = @ErythropoietinWeeklyDose,
    ErythropoietinTotalDose_IU_Kg = @ErythropoietinTotalDose,
    Notes = @PrescriptionNotes,
    UpdatedAt = SYSDATETIME()
WHERE DialysisPrescriptionID = @ID;";
        AddSessionParameters(cmd, request);
        AddPrescriptionParameters(cmd, request.Prescription);
        cmd.Parameters.AddWithValue("@ID", id);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task ReplaceMedicationsAsync(SqlConnection conn, SqlTransaction tx, long sessionId, IReadOnlyCollection<SessionMedicationForm> medications, int userId)
    {
        await using var delete = conn.CreateCommand();
        delete.Transaction = tx;
        delete.CommandText = "DELETE FROM dialysis.SessionMedications WHERE DialysisSessionID = @ID;";
        delete.Parameters.AddWithValue("@ID", sessionId);
        await delete.ExecuteNonQueryAsync();

        foreach (var item in medications.Where(x => !string.IsNullOrWhiteSpace(x.MedicationName)))
        {
            await using var cmd = conn.CreateCommand();
            cmd.Transaction = tx;
            cmd.CommandText = @"
INSERT INTO dialysis.SessionMedications
(DialysisSessionID, MedicationName, DoseText, RouteID, GivenAt, GivenByUserID, Notes, InventoryItemID, Quantity)
VALUES
(@ID, @MedicationName, @DoseText, @RouteID, @GivenAt, @UserID, @Notes, @InventoryItemID, @Quantity);";
            cmd.Parameters.AddWithValue("@ID", sessionId);
            cmd.Parameters.AddWithValue("@MedicationName", item.MedicationName.Trim());
            cmd.Parameters.AddWithValue("@DoseText", DbValue(item.DoseText));
            cmd.Parameters.AddWithValue("@RouteID", DbValue(item.RouteId));
            cmd.Parameters.AddWithValue("@GivenAt", ParseSessionDateTime(item.GivenAt));
            cmd.Parameters.AddWithValue("@UserID", userId);
            cmd.Parameters.AddWithValue("@Notes", DbValue(item.Notes));
            cmd.Parameters.AddWithValue("@InventoryItemID", DbValue(item.InventoryItemId));
            cmd.Parameters.AddWithValue("@Quantity", DbValue(item.Quantity));
            await cmd.ExecuteNonQueryAsync();
        }
    }

    private static async Task CreateSessionInventoryIssueAsync(SqlConnection conn, SqlTransaction tx, long sessionId, SaveSessionRequest request, int userId)
    {
        var issueItems = request.Medications.Where(x => x.InventoryItemId is > 0 && x.Quantity is > 0).ToList();
        if (issueItems.Count == 0) return;

        await using var exists = conn.CreateCommand();
        exists.Transaction = tx;
        exists.CommandText = "SELECT COUNT(1) FROM inventory.IssueVouchers WHERE DialysisSessionID = @SessionID;";
        exists.Parameters.AddWithValue("@SessionID", sessionId);
        if (Convert.ToInt32(await exists.ExecuteScalarAsync()) > 0) return;

        var locationId = await GetDefaultInventoryLocationAsync(conn, tx);
        if (locationId == 0) throw new InvalidOperationException("لا يوجد مخزن فعال لصرف أدوية ومستهلكات الجلسة.");
        var issueNo = await Numbering.NextAsync(conn, "ISSUE_VOUCHER", tx);

        await using var head = conn.CreateCommand();
        head.Transaction = tx;
        head.CommandText = @"
INSERT INTO inventory.IssueVouchers
(IssueVoucherNo, PatientID, DialysisSessionID, DoctorStaffID, TreatmentGroupID, InventoryLocationID, IssueDate, IssuedByUserID, Notes)
OUTPUT INSERTED.IssueVoucherID
VALUES (@IssueNo, @PatientID, @SessionID, @DoctorID, @GroupID, @LocationID, SYSDATETIME(), @UserID, N'صرف تلقائي من شاشة جلسة الغسيل');";
        head.Parameters.AddWithValue("@IssueNo", issueNo);
        head.Parameters.AddWithValue("@PatientID", request.PatientId);
        head.Parameters.AddWithValue("@SessionID", sessionId);
        head.Parameters.AddWithValue("@DoctorID", DbValue(request.ResponsibleDoctorId));
        head.Parameters.AddWithValue("@GroupID", DbValue(request.TreatmentGroupId));
        head.Parameters.AddWithValue("@LocationID", locationId);
        head.Parameters.AddWithValue("@UserID", userId);
        var issueId = Convert.ToInt64(await head.ExecuteScalarAsync());

        decimal inventoryCost = 0;
        foreach (var item in issueItems)
        {
            var itemId = item.InventoryItemId!.Value;
            var qty = item.Quantity!.Value;
            var batchId = await PickFefoBatchAsync(conn, tx, itemId, locationId);
            var available = await GetAvailableStockAsync(conn, tx, itemId, locationId, batchId);
            if (available < qty) throw new InvalidOperationException($"الرصيد غير كاف للصنف رقم {itemId}. المتاح {available} والمطلوب {qty}.");
            var unitCost = await GetBatchCostAsync(conn, tx, batchId) ?? 0;
            inventoryCost += qty * unitCost;

            await using var line = conn.CreateCommand();
            line.Transaction = tx;
            line.CommandText = @"
INSERT INTO inventory.IssueVoucherItems
(IssueVoucherID, InventoryItemID, InventoryBatchID, DoseText, Quantity, UnitCost, Notes)
OUTPUT INSERTED.IssueVoucherItemID
VALUES (@IssueID, @ItemID, @BatchID, @DoseText, @Qty, @UnitCost, @Notes);";
            line.Parameters.AddWithValue("@IssueID", issueId);
            line.Parameters.AddWithValue("@ItemID", itemId);
            line.Parameters.AddWithValue("@BatchID", DbValue(batchId));
            line.Parameters.AddWithValue("@DoseText", DbValue(item.DoseText));
            line.Parameters.AddWithValue("@Qty", qty);
            line.Parameters.AddWithValue("@UnitCost", unitCost);
            line.Parameters.AddWithValue("@Notes", DbValue(item.Notes));
            var lineId = Convert.ToInt64(await line.ExecuteScalarAsync());

            await using var movement = conn.CreateCommand();
            movement.Transaction = tx;
            movement.CommandText = @"
INSERT INTO inventory.StockMovements
(InventoryItemID, InventoryBatchID, InventoryLocationID, MovementDate, MovementType, QuantityIn, QuantityOut, UnitCost, ReferenceType, ReferenceID, Notes, CreatedByUserID, IssueVoucherID, IssueVoucherItemID)
VALUES (@ItemID, @BatchID, @LocationID, SYSDATETIME(), N'ISSUE', 0, @Qty, @UnitCost, N'DIALYSIS_SESSION', @SessionID, N'صرف تلقائي من الجلسة', @UserID, @IssueID, @LineID);";
            movement.Parameters.AddWithValue("@ItemID", itemId);
            movement.Parameters.AddWithValue("@BatchID", DbValue(batchId));
            movement.Parameters.AddWithValue("@LocationID", locationId);
            movement.Parameters.AddWithValue("@Qty", qty);
            movement.Parameters.AddWithValue("@UnitCost", unitCost);
            movement.Parameters.AddWithValue("@SessionID", sessionId);
            movement.Parameters.AddWithValue("@UserID", userId);
            movement.Parameters.AddWithValue("@IssueID", issueId);
            movement.Parameters.AddWithValue("@LineID", lineId);
            await movement.ExecuteNonQueryAsync();
        }

        await UpdateSessionCostsAsync(conn, tx, sessionId, inventoryCost);
    }

    private static async Task<int> GetDefaultInventoryLocationAsync(SqlConnection conn, SqlTransaction tx)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT TOP 1 InventoryLocationID FROM inventory.InventoryLocations WHERE IsActive = 1 ORDER BY InventoryLocationID;";
        var value = await cmd.ExecuteScalarAsync();
        return value is null or DBNull ? 0 : Convert.ToInt32(value);
    }

    private static async Task<long?> PickFefoBatchAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT TOP 1 sm.InventoryBatchID
FROM inventory.StockMovements sm
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = sm.InventoryBatchID
WHERE sm.InventoryItemID = @ItemID AND sm.InventoryLocationID = @LocationID AND sm.InventoryBatchID IS NOT NULL
GROUP BY sm.InventoryBatchID, b.ExpiryDate
HAVING SUM(sm.QuantityIn - sm.QuantityOut) > 0
ORDER BY CASE WHEN b.ExpiryDate IS NULL THEN 1 ELSE 0 END, b.ExpiryDate, sm.InventoryBatchID;";
        cmd.Parameters.AddWithValue("@ItemID", itemId);
        cmd.Parameters.AddWithValue("@LocationID", locationId);
        var value = await cmd.ExecuteScalarAsync();
        return value is null or DBNull ? null : Convert.ToInt64(value);
    }

    private static async Task<decimal> GetAvailableStockAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, long? batchId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT ISNULL(SUM(QuantityIn - QuantityOut), 0)
FROM inventory.StockMovements
WHERE InventoryItemID = @ItemID AND InventoryLocationID = @LocationID AND (@BatchID IS NULL OR InventoryBatchID = @BatchID);";
        cmd.Parameters.AddWithValue("@ItemID", itemId);
        cmd.Parameters.AddWithValue("@LocationID", locationId);
        cmd.Parameters.AddWithValue("@BatchID", DbValue(batchId));
        return Convert.ToDecimal(await cmd.ExecuteScalarAsync());
    }

    private static async Task<decimal?> GetBatchCostAsync(SqlConnection conn, SqlTransaction tx, long? batchId)
    {
        if (batchId is null) return null;
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT UnitCost FROM inventory.InventoryBatches WHERE InventoryBatchID = @BatchID;";
        cmd.Parameters.AddWithValue("@BatchID", batchId.Value);
        var value = await cmd.ExecuteScalarAsync();
        return value is null or DBNull ? null : Convert.ToDecimal(value);
    }

    private static async Task UpdateSessionCostsAsync(SqlConnection conn, SqlTransaction tx, long sessionId, decimal inventoryCost)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
DECLARE @LabCost DECIMAL(18,4) = 0;
DECLARE @MachineCost DECIMAL(18,4) = 0;

SELECT @LabCost = ISNULL(SUM(ISNULL(lt.UnitCost,0)),0)
FROM lab.LabOrders o
INNER JOIN lab.LabOrderTests ot ON ot.LabOrderID = o.LabOrderID AND ot.TestStatus <> N'CANCELLED'
INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID
WHERE o.DialysisSessionID = @SessionID AND o.OrderStatus <> N'CANCELLED';

SELECT @MachineCost = ISNULL(COALESCE(ds.MachineCost, m.CostPerSession),0)
FROM dialysis.DialysisSessions ds
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID = ds.MachineID
WHERE ds.DialysisSessionID = @SessionID;

UPDATE dialysis.DialysisSessions
SET InventoryCost = @InventoryCost,
    LabCost = @LabCost,
    MachineCost = @MachineCost,
    TotalSessionCost = @InventoryCost + @LabCost + @MachineCost
WHERE DialysisSessionID = @SessionID;";
        cmd.Parameters.AddWithValue("@SessionID", sessionId);
        cmd.Parameters.AddWithValue("@InventoryCost", inventoryCost);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task ReplaceReadingsAsync(SqlConnection conn, SqlTransaction tx, long sessionId, IReadOnlyCollection<SessionReadingForm> readings, int userId)
    {
        await using var delete = conn.CreateCommand();
        delete.Transaction = tx;
        delete.CommandText = "DELETE FROM dialysis.SessionReadings WHERE DialysisSessionID = @ID;";
        delete.Parameters.AddWithValue("@ID", sessionId);
        await delete.ExecuteNonQueryAsync();

        foreach (var item in readings.Where(x => x.ReadingHourNo.HasValue || x.BodyWeightKg.HasValue || !string.IsNullOrWhiteSpace(x.Comments)))
        {
            await using var cmd = conn.CreateCommand();
            cmd.Transaction = tx;
            cmd.CommandText = @"
INSERT INTO dialysis.SessionReadings
(DialysisSessionID, ReadingTime, ReadingHourNo, BodyWeight_Kg, SystolicBP, DiastolicBP, BFR_ML_Min, VP, UFRate_ML_Hour, Temperature_C, Pulse, SPO2, Comments, EnteredByUserID)
VALUES
(@ID, @ReadingTime, @ReadingHourNo, @BodyWeight, @SystolicBP, @DiastolicBP, @BFR, @VP, @UFRate, @Temperature, @Pulse, @SPO2, @Comments, @UserID);";
            cmd.Parameters.AddWithValue("@ID", sessionId);
            cmd.Parameters.AddWithValue("@ReadingTime", ParseSessionDateTime(item.ReadingTime) is DBNull ? DateTime.Now : ParseSessionDateTime(item.ReadingTime));
            cmd.Parameters.AddWithValue("@ReadingHourNo", DbValue(item.ReadingHourNo));
            cmd.Parameters.AddWithValue("@BodyWeight", DbValue(item.BodyWeightKg));
            cmd.Parameters.AddWithValue("@SystolicBP", DbValue(item.SystolicBp));
            cmd.Parameters.AddWithValue("@DiastolicBP", DbValue(item.DiastolicBp));
            cmd.Parameters.AddWithValue("@BFR", DbValue(item.BfrMlMin));
            cmd.Parameters.AddWithValue("@VP", DbValue(item.Vp));
            cmd.Parameters.AddWithValue("@UFRate", DbValue(item.UfRateMlHour));
            cmd.Parameters.AddWithValue("@Temperature", DbValue(item.TemperatureC));
            cmd.Parameters.AddWithValue("@Pulse", DbValue(item.Pulse));
            cmd.Parameters.AddWithValue("@SPO2", DbValue(item.Spo2));
            cmd.Parameters.AddWithValue("@Comments", DbValue(item.Comments));
            cmd.Parameters.AddWithValue("@UserID", userId);
            await cmd.ExecuteNonQueryAsync();
        }
    }

    private static async Task<int?> GetPrescriptionIdAsync(SqlConnection conn, SqlTransaction tx, long sessionId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT DialysisPrescriptionID FROM dialysis.DialysisSessions WHERE DialysisSessionID = @ID;";
        cmd.Parameters.AddWithValue("@ID", sessionId);
        var value = await cmd.ExecuteScalarAsync();
        return value is null or DBNull ? null : Convert.ToInt32(value);
    }

    private static async Task<(int? StatusId, string? StatusName)> GetSessionStatusAsync(SqlConnection conn, SqlTransaction tx, long sessionId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT ds.SessionStatusID, st.StatusNameAr
FROM dialysis.DialysisSessions ds
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
WHERE ds.DialysisSessionID = @ID;";
        cmd.Parameters.AddWithValue("@ID", sessionId);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return (null, null);
        return (reader.IsDBNull(0) ? null : Convert.ToInt32(reader.GetValue(0)), reader.IsDBNull(1) ? null : reader.GetString(1));
    }

    private static async Task<SessionDetails?> FindAsync(SqlConnection conn, long id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT ds.DialysisSessionID, ds.SessionNo, ds.PatientID, ds.TreatmentGroupID, ds.MachineID, p.FullNameAr, ds.SessionDate, ds.PlannedStartTime,
       ds.ShiftTypeID, ds.ResponsibleDoctorID, ds.ResponsibleNurseID, ds.InfectionTypeID,
       ds.WeeklySessionCount, ds.ScheduledDays, ds.TreatmentPlanText, ds.SessionNotes,
       pr.DialysisTimeMinutes, pr.DialyzerType, pr.NeedleSize, pr.BFR_ML_Min, pr.OBW_Kg, pr.UFGoal_L,
       pr.UFRate_ML_Hour, pr.DryWeight_Kg, pr.TotalHeparinDose, pr.ExtracorporealDose, pr.InfusionDose,
       pr.TotalHeparinVolumeML, pr.ErythropoietinName, pr.ErythropoietinWeeklyDose, pr.ErythropoietinTotalDose_IU_Kg, pr.Notes
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
LEFT JOIN dialysis.DialysisPrescriptions pr ON pr.DialysisPrescriptionID = ds.DialysisPrescriptionID
WHERE ds.DialysisSessionID = @ID;";
        cmd.Parameters.AddWithValue("@ID", id);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        var dialysisSessionId = reader.GetInt64(0);
        var sessionNo = reader.GetString(1);
        var patientId = reader.GetInt32(2);
        var treatmentGroupId = ReadInt(reader, 3);
        var machineId = ReadInt(reader, 4);
        var patientName = reader.GetString(5);
        var sessionDate = DateOnly.FromDateTime(reader.GetDateTime(6));
        var plannedStartTime = reader.IsDBNull(7) ? null : reader.GetDateTime(7).ToString("HH:mm");
        var shiftTypeId = ReadInt(reader, 8);
        var responsibleDoctorId = ReadInt(reader, 9);
        var responsibleNurseId = ReadInt(reader, 10);
        var infectionTypeId = reader.GetByte(11);
        byte? weeklySessionCount = reader.IsDBNull(12) ? null : reader.GetByte(12);
        var scheduledDays = ReadString(reader, 13);
        var treatmentPlanText = ReadString(reader, 14);
        var sessionNotes = ReadString(reader, 15);
        var prescription = new PrescriptionForm(
            ReadInt(reader, 16), ReadString(reader, 17), ReadString(reader, 18), ReadInt(reader, 19),
            ReadDecimal(reader, 20), ReadDecimal(reader, 21), ReadInt(reader, 22), ReadDecimal(reader, 23),
            ReadDecimal(reader, 24), ReadDecimal(reader, 25), ReadDecimal(reader, 26), ReadDecimal(reader, 27),
            ReadString(reader, 28), ReadDecimal(reader, 29), ReadDecimal(reader, 30), ReadString(reader, 31));
        await reader.DisposeAsync();

        var details = new SessionDetails(
            dialysisSessionId, sessionNo, patientId, treatmentGroupId, machineId, patientName, sessionDate, plannedStartTime,
            shiftTypeId, responsibleDoctorId, responsibleNurseId, infectionTypeId,
            weeklySessionCount, scheduledDays, treatmentPlanText, sessionNotes, prescription,
            await LoadMedicationsAsync(conn, id),
            await LoadReadingsAsync(conn, id));
        return details;
    }

    private static async Task<IReadOnlyCollection<SessionMedicationForm>> LoadMedicationsAsync(SqlConnection conn, long id)
    {
        var result = new List<SessionMedicationForm>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT MedicationName, DoseText, RouteID, GivenAt, Notes, InventoryItemID, Quantity FROM dialysis.SessionMedications WHERE DialysisSessionID = @ID ORDER BY SessionMedicationID;";
        cmd.Parameters.AddWithValue("@ID", id);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new SessionMedicationForm(reader.GetString(0), ReadString(reader, 1), reader.IsDBNull(2) ? null : reader.GetByte(2), reader.IsDBNull(3) ? null : reader.GetDateTime(3).ToString("HH:mm"), ReadString(reader, 4), ReadInt(reader, 5), ReadDecimal(reader, 6)));
        return result;
    }

    private static async Task<IReadOnlyCollection<SessionReadingForm>> LoadReadingsAsync(SqlConnection conn, long id)
    {
        var result = new List<SessionReadingForm>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT ReadingHourNo, ReadingTime, BodyWeight_Kg, SystolicBP, DiastolicBP, BFR_ML_Min, VP, UFRate_ML_Hour, Temperature_C, Pulse, SPO2, Comments FROM dialysis.SessionReadings WHERE DialysisSessionID = @ID ORDER BY ISNULL(ReadingHourNo, 99), ReadingTime;";
        cmd.Parameters.AddWithValue("@ID", id);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new SessionReadingForm(ReadInt(reader, 0), reader.GetDateTime(1).ToString("HH:mm"), ReadDecimal(reader, 2), ReadInt(reader, 3), ReadInt(reader, 4), ReadInt(reader, 5), ReadInt(reader, 6), ReadInt(reader, 7), ReadDecimal(reader, 8), ReadInt(reader, 9), ReadInt(reader, 10), ReadString(reader, 11)));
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

    private static async Task<Dictionary<string, object?>> OneAsync(SqlConnection conn, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        foreach (var p in parameters) cmd.Parameters.AddWithValue(p.Name, p.Value ?? DBNull.Value);
        var rows = await ReadRowsAsync(cmd);
        return rows.FirstOrDefault() ?? new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> RowsAsync(SqlConnection conn, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        foreach (var p in parameters) cmd.Parameters.AddWithValue(p.Name, p.Value ?? DBNull.Value);
        return await ReadRowsAsync(cmd);
    }

    private static async Task EnsureMachineAvailableAsync(SqlConnection conn, SqlTransaction tx, int machineId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT COUNT(1)
FROM dialysis.DialysisMachines m
INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID = m.DeviceStatusID
WHERE m.MachineID = @MachineID
  AND m.IsActive = 1
  AND st.IsAvailableForDialysis = 1;";
        cmd.Parameters.AddWithValue("@MachineID", machineId);
        if (Convert.ToInt32(await cmd.ExecuteScalarAsync()) == 0)
            throw new InvalidOperationException("لا يمكن استخدام هذا الجهاز لأنه غير شاغر أو تحت الصيانة أو خارج الخدمة.");
    }

    private static async Task EnsureMachineForUpdateAsync(SqlConnection conn, SqlTransaction tx, long sessionId, int machineId)
    {
        await using var current = conn.CreateCommand();
        current.Transaction = tx;
        current.CommandText = "SELECT MachineID FROM dialysis.DialysisSessions WHERE DialysisSessionID = @ID;";
        current.Parameters.AddWithValue("@ID", sessionId);
        var oldMachine = await current.ExecuteScalarAsync();
        if (oldMachine is not null && oldMachine != DBNull.Value && Convert.ToInt32(oldMachine) == machineId) return;
        await EnsureMachineAvailableAsync(conn, tx, machineId);
        await ReleaseMachineForSessionAsync(conn, tx, sessionId, null, "SESSION_MACHINE_CHANGE");
    }

    private static async Task OccupyMachineAsync(SqlConnection conn, SqlTransaction tx, int machineId, long sessionId, SaveSessionRequest request, int userId)
    {
        await using var status = conn.CreateCommand();
        status.Transaction = tx;
        status.CommandText = "UPDATE dialysis.DialysisMachines SET DeviceStatusID = 2, UpdatedAt = SYSDATETIME(), UpdatedByUserID = @UserID WHERE MachineID = @MachineID;";
        status.Parameters.AddWithValue("@MachineID", machineId);
        status.Parameters.AddWithValue("@UserID", userId);
        await status.ExecuteNonQueryAsync();

        await using var log = conn.CreateCommand();
        log.Transaction = tx;
        log.CommandText = @"
IF NOT EXISTS (SELECT 1 FROM dialysis.MachineUsageLogs WHERE DialysisSessionID = @SessionID AND MachineID = @MachineID AND ReleasedAt IS NULL)
BEGIN
    INSERT INTO dialysis.MachineUsageLogs (MachineID, DialysisSessionID, PatientID, DoctorStaffID, UsedAt, OpenedByUserID, Notes)
    VALUES (@MachineID, @SessionID, @PatientID, @DoctorID, SYSDATETIME(), @UserID, N'فتح جلسة غسيل وربط الجهاز');
END;";
        log.Parameters.AddWithValue("@MachineID", machineId);
        log.Parameters.AddWithValue("@SessionID", sessionId);
        log.Parameters.AddWithValue("@PatientID", request.PatientId);
        log.Parameters.AddWithValue("@DoctorID", DbValue(request.ResponsibleDoctorId));
        log.Parameters.AddWithValue("@UserID", userId);
        await log.ExecuteNonQueryAsync();
    }

    private static async Task ReleaseMachineForSessionAsync(SqlConnection conn, SqlTransaction? tx, long sessionId, int? userId, string note)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
DECLARE @MachineID INT;
SELECT @MachineID = MachineID FROM dialysis.DialysisSessions WHERE DialysisSessionID = @SessionID;

IF @MachineID IS NOT NULL
BEGIN
    UPDATE dialysis.MachineUsageLogs
    SET ReleasedAt = ISNULL(ReleasedAt, SYSDATETIME()),
        ReleasedByUserID = COALESCE(@UserID, ReleasedByUserID),
        StatusAfterSessionID = 1,
        Notes = COALESCE(Notes + N' - ', N'') + @Note
    WHERE DialysisSessionID = @SessionID
      AND MachineID = @MachineID
      AND ReleasedAt IS NULL;

    UPDATE dialysis.DialysisMachines
    SET DeviceStatusID = 1,
        UpdatedAt = SYSDATETIME(),
        UpdatedByUserID = COALESCE(@UserID, UpdatedByUserID)
    WHERE MachineID = @MachineID;
END;";
        cmd.Parameters.AddWithValue("@SessionID", sessionId);
        cmd.Parameters.AddWithValue("@UserID", userId.HasValue && userId.Value > 0 ? userId.Value : DBNull.Value);
        cmd.Parameters.AddWithValue("@Note", note);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<bool> CanApproveSessionAsync(SqlConnection conn, HttpContext ctx, long sessionId)
    {
        if (ctx.User.IsInRole("ADMIN") || ctx.User.IsInRole("MANAGEMENT") || ctx.User.HasPermission("PATIENT.VIEW.ALL")) return true;
        var staffId = GetStaffId(ctx);
        if (staffId == 0) return false;

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT COUNT(1)
FROM dialysis.DialysisSessions ds
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = ds.TreatmentGroupID
WHERE ds.DialysisSessionID = @ID
  AND (ds.ResponsibleDoctorID = @StaffID OR tg.SupervisingDoctorID = @StaffID);";
        cmd.Parameters.AddWithValue("@ID", sessionId);
        cmd.Parameters.AddWithValue("@StaffID", staffId);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync()) > 0;
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> ReadRowsAsync(SqlCommand cmd)
    {
        var result = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
            for (var i = 0; i < reader.FieldCount; i++)
                row[ToCamel(reader.GetName(i))] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            result.Add(row);
        }
        return result;
    }

    private static string ToCamel(string value) => string.IsNullOrEmpty(value) ? value : char.ToLowerInvariant(value[0]) + value[1..];

    private static string ArabicDayName(DayOfWeek day) => day switch
    {
        DayOfWeek.Saturday => "السبت",
        DayOfWeek.Sunday => "الأحد",
        DayOfWeek.Monday => "الاثنين",
        DayOfWeek.Tuesday => "الثلاثاء",
        DayOfWeek.Wednesday => "الأربعاء",
        DayOfWeek.Thursday => "الخميس",
        _ => "الجمعة"
    };

    private static bool LimitToAssignedPatients(HttpContext ctx)
    {
        return ctx.User.IsInRole("DOCTOR")
            && !ctx.User.HasPermission("PATIENT.VIEW.ALL")
            && !ctx.User.IsInRole("ADMIN")
            && !ctx.User.IsInRole("MANAGEMENT");
    }

    private static void AddSessionParameters(SqlCommand cmd, SaveSessionRequest request)
    {
        cmd.Parameters.AddWithValue("@PatientID", request.PatientId);
        cmd.Parameters.AddWithValue("@TreatmentGroupID", DbValue(request.TreatmentGroupId));
        cmd.Parameters.AddWithValue("@MachineID", DbValue(request.MachineId));
        cmd.Parameters.AddWithValue("@SessionDate", request.SessionDate.ToDateTime(TimeOnly.MinValue));
        cmd.Parameters.AddWithValue("@ShiftTypeID", DbValue(request.ShiftTypeId));
        cmd.Parameters.AddWithValue("@ResponsibleDoctorID", DbValue(request.ResponsibleDoctorId));
        cmd.Parameters.AddWithValue("@ResponsibleNurseID", DbValue(request.ResponsibleNurseId));
        cmd.Parameters.AddWithValue("@PlannedStartTime", ParseSessionDateTime($"{request.SessionDate:yyyy-MM-dd}T{request.PlannedStartTime ?? "00:00"}"));
        cmd.Parameters.AddWithValue("@SessionNotes", DbValue(request.SessionNotes));
        cmd.Parameters.AddWithValue("@InfectionTypeID", request.InfectionTypeId == 0 ? 1 : request.InfectionTypeId);
        cmd.Parameters.AddWithValue("@WeeklySessionCount", DbValue(request.WeeklySessionCount));
        cmd.Parameters.AddWithValue("@ScheduledDays", DbValue(request.ScheduledDays));
        cmd.Parameters.AddWithValue("@TreatmentPlanText", DbValue(request.TreatmentPlanText));
    }

    private static void AddPrescriptionParameters(SqlCommand cmd, PrescriptionForm? prescription)
    {
        prescription ??= new PrescriptionForm(null, null, null, null, null, null, null, null, null, null, null, null, null, null, null, null);
        cmd.Parameters.AddWithValue("@DialysisTimeMinutes", DbValue(prescription.DialysisTimeMinutes));
        cmd.Parameters.AddWithValue("@DialyzerType", DbValue(prescription.DialyzerType));
        cmd.Parameters.AddWithValue("@NeedleSize", DbValue(prescription.NeedleSize));
        cmd.Parameters.AddWithValue("@BFR", DbValue(prescription.BfrMlMin));
        cmd.Parameters.AddWithValue("@OBW", DbValue(prescription.ObwKg));
        cmd.Parameters.AddWithValue("@UFGoal", DbValue(prescription.UfGoalL));
        cmd.Parameters.AddWithValue("@UFRate", DbValue(prescription.UfRateMlHour));
        cmd.Parameters.AddWithValue("@DryWeight", DbValue(prescription.DryWeightKg));
        cmd.Parameters.AddWithValue("@TotalHeparinDose", DbValue(prescription.TotalHeparinDose));
        cmd.Parameters.AddWithValue("@ExtracorporealDose", DbValue(prescription.ExtracorporealDose));
        cmd.Parameters.AddWithValue("@InfusionDose", DbValue(prescription.InfusionDose));
        cmd.Parameters.AddWithValue("@TotalHeparinVolume", DbValue(prescription.TotalHeparinVolumeMl));
        cmd.Parameters.AddWithValue("@ErythropoietinName", DbValue(prescription.ErythropoietinName));
        cmd.Parameters.AddWithValue("@ErythropoietinWeeklyDose", DbValue(prescription.ErythropoietinWeeklyDose));
        cmd.Parameters.AddWithValue("@ErythropoietinTotalDose", DbValue(prescription.ErythropoietinTotalDoseIuKg));
        cmd.Parameters.AddWithValue("@PrescriptionNotes", DbValue(prescription.Notes));
    }

    private static object ParseSessionDateTime(string? value)
        => DateTime.TryParse(value, out var parsed) ? parsed : DBNull.Value;

    private static DateTime? CombineDateAndTime(DateOnly date, string? time)
        => DateTime.TryParse($"{date:yyyy-MM-dd}T{(string.IsNullOrWhiteSpace(time) ? "00:00" : time)}", out var parsed) ? parsed : null;

    private static HashSet<string> ParseScheduledDays(string? value)
        => string.IsNullOrWhiteSpace(value)
            ? new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            : value.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).ToHashSet(StringComparer.OrdinalIgnoreCase);

    private static string ArabicDayNative(DayOfWeek day) => day switch
    {
        DayOfWeek.Saturday => "السبت",
        DayOfWeek.Sunday => "الأحد",
        DayOfWeek.Monday => "الاثنين",
        DayOfWeek.Tuesday => "الثلاثاء",
        DayOfWeek.Wednesday => "الأربعاء",
        DayOfWeek.Thursday => "الخميس",
        DayOfWeek.Friday => "الجمعة",
        _ => ""
    };

    private static object DbValue<T>(T? value) => value is null ? DBNull.Value : value;
    private static string? ReadString(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : reader.GetString(ordinal);
    private static int? ReadInt(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : Convert.ToInt32(reader.GetValue(ordinal));
    private static decimal? ReadDecimal(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : Convert.ToDecimal(reader.GetValue(ordinal));
    private static int GetUserId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");
    private static int GetStaffId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("staff_id")?.Value ?? "0");
}
