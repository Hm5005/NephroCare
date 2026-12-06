using System.Data;
using System.Net;
using System.Text;
using System.Text.Json;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class EnterpriseEndpoints
{
    public static IEndpointRouteBuilder MapEnterpriseEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/enterprise").RequireAuthorization().WithTags("Enterprise Operations");

        group.MapGet("/overview", GetOverviewAsync);
        group.MapGet("/patients/advanced", GetAdvancedPatientsAsync);
        group.MapPost("/patients/{patientId:int}/status", ChangePatientStatusAsync);
        group.MapPost("/patients/status-history/{historyId:long}/approve", ApprovePatientStatusAsync);
        group.MapGet("/patients/{patientId:int}/transfers", GetPatientTransfersAsync);
        group.MapPost("/patients/{patientId:int}/transfers", CreatePatientTransferAsync);
        group.MapPost("/patients/{patientId:int}/documents/upload", UploadPatientDocumentAsync).DisableAntiforgery();

        group.MapGet("/sessions/today", GetTodayOperationsAsync);
        group.MapPost("/sessions/attendance", MarkTodayAttendanceAsync);
        group.MapPost("/sessions/{sessionId:long}/attendance", UpdateAttendanceAsync);
        group.MapPost("/sessions/from-schedule", OpenSessionFromScheduleAsync);
        group.MapPost("/sessions/{sessionId:long}/readings", SaveNursingReadingAsync);
        group.MapPost("/sessions/{sessionId:long}/complications", AddSessionComplicationAsync);
        group.MapPost("/sessions/{sessionId:long}/direct-issue", CreateSessionDirectIssueAsync);
        group.MapPost("/sessions/{sessionId:long}/complete", CompleteSessionAsync);
        group.MapGet("/nursing/open-sessions", GetNursingOpenSessionsAsync);
        group.MapPost("/sessions/shift-close", CloseShiftAsync);
        group.MapGet("/sessions/overdue-open", GetOverdueOpenSessionsAsync);
        group.MapPost("/sessions/overdue-open/cancel-empty", CancelEmptyOverdueSessionsAsync);
        group.MapGet("/sessions/reports", GetSessionReportsAsync);

        group.MapGet("/scheduling/groups", GetTreatmentGroupsAsync);
        group.MapPost("/scheduling/groups", SaveTreatmentGroupAsync);
        group.MapPost("/scheduling/generate-sessions", GenerateScheduledSessionsAsync);
        group.MapPost("/scheduling/exceptions", SaveScheduleExceptionAsync);
        group.MapPost("/scheduling/temp-plans", SaveTemporaryPlanAsync);

        group.MapGet("/inventory/item-card/{itemId:int}", GetItemCardAsync);
        group.MapGet("/inventory/advanced", GetInventoryAdvancedAsync);
        group.MapPost("/inventory/returns", CreateReturnVoucherAsync);
        group.MapGet("/inventory/returns/{id:long}", GetReturnVoucherDetailsAsync);
        group.MapPut("/inventory/returns/{id:long}", UpdateReturnVoucherAsync);
        group.MapDelete("/inventory/returns/{id:long}", DeleteReturnVoucherAsync);
        group.MapPost("/inventory/returns/{id:long}/approve", ApproveReturnVoucherAsync);

        group.MapPost("/inventory/transfers", CreateTransferVoucherAsync);
        group.MapGet("/inventory/transfers/{id:long}", GetTransferVoucherDetailsAsync);
        group.MapPut("/inventory/transfers/{id:long}", UpdateTransferVoucherAsync);
        group.MapDelete("/inventory/transfers/{id:long}", DeleteTransferVoucherAsync);
        group.MapPost("/inventory/transfers/{id:long}/approve", ApproveTransferVoucherAsync);

        group.MapPost("/inventory/adjustments", CreateAdjustmentVoucherAsync);
        group.MapGet("/inventory/adjustments/{id:long}", GetAdjustmentVoucherDetailsAsync);
        group.MapPut("/inventory/adjustments/{id:long}", UpdateAdjustmentVoucherAsync);
        group.MapDelete("/inventory/adjustments/{id:long}", DeleteAdjustmentVoucherAsync);
        group.MapPost("/inventory/adjustments/{id:long}/approve", ApproveAdjustmentVoucherAsync);

        group.MapPost("/inventory/disposals", CreateDisposalVoucherAsync);
        group.MapGet("/inventory/disposals/{id:long}", GetDisposalVoucherDetailsAsync);
        group.MapPut("/inventory/disposals/{id:long}", UpdateDisposalVoucherAsync);
        group.MapDelete("/inventory/disposals/{id:long}", DeleteDisposalVoucherAsync);
        group.MapPost("/inventory/disposals/{id:long}/approve", ApproveDisposalVoucherAsync);

        group.MapGet("/pharmacy/monthly-prescriptions", GetMonthlyPrescriptionsAsync);
        group.MapPost("/pharmacy/monthly-prescriptions", SaveMonthlyPrescriptionAsync);
        group.MapPost("/pharmacy/monthly-prescriptions/{id:long}/approve-to-bag", ApprovePrescriptionToBagAsync);

        group.MapGet("/lab/queue", GetLabQueueAsync);
        group.MapPost("/lab/orders/{orderId:long}/sample", UpdateLabSampleAsync);
        group.MapPost("/lab/critical/{notificationId:long}/ack", AcknowledgeCriticalLabAsync);

        group.MapGet("/infection/registry", GetInfectionRegistryAsync);
        group.MapPost("/infection/change-requests", RequestInfectionChangeAsync);
        group.MapPost("/infection/change-requests/{requestId:long}/approve", ApproveInfectionChangeAsync);

        group.MapPost("/costing/sessions/{sessionId:long}/recalculate", RecalculateSessionCostAsync);
        group.MapGet("/costing/dashboard", GetCostingDashboardAsync);

        group.MapGet("/reports/catalog", GetReportCatalogAsync);
        group.MapGet("/reports/available", GetAvailableReportsAsync);
        group.MapPost("/reports/run", RunReportAsync);
        group.MapGet("/reports/official/{reportCode}", GetOfficialReportAsync);
        group.MapGet("/reports/export/{reportCode}", ExportReportAsync);
        group.MapGet("/audit/search", SearchAuditAsync);
        group.MapGet("/system/health", GetSystemHealthAsync);
        group.MapPost("/system/backup/run", RunBackupAsync);

        return app;
    }

    private static async Task<IResult> GetOverviewAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "REPORT.EXECUTIVE", "DASHBOARD.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var data = new
        {
            kpis = await OneAsync(conn, @"
SELECT
  (SELECT COUNT(*) FROM core.Patients WHERE PatientStatusID IN (1,5,6)) AS ActivePatients,
  (SELECT COUNT(*) FROM dialysis.DialysisSessions WHERE SessionDate = CONVERT(date, GETDATE())) AS TodaySessions,
  (SELECT COUNT(*)
   FROM dialysis.DialysisSessions ds
   INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
   WHERE st.StatusCode=N'WAITING_DOCTOR_APPROVAL') AS WaitingApprovalSessions,
  (SELECT COUNT(*) FROM lab.LabResults WHERE IsCritical = 1 AND VerifiedAt IS NULL) AS UnreviewedCriticalLabs,
  (SELECT COUNT(*) FROM inventory.vw_CurrentStock WHERE IsLowStock = 1 OR IsExpired = 1 OR IsExpiringSoon = 1) AS CriticalStockItems,
  (SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE DeviceStatusID IN (3,4)) AS StoppedMachines,
  (SELECT ISNULL(SUM(TotalCost),0) FROM costing.SessionCostBreakdown WHERE SessionDate >= DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1)) AS MonthCost;"),
            cityDistribution = await RowsAsync(conn, @"
SELECT TOP 20 COALESCE(c.CityNameAr, p.CityName, N'غير محدد') AS CityName, COUNT(*) AS PatientCount
FROM core.Patients p
LEFT JOIN ref.Cities c ON c.CityID = p.CityID
WHERE p.PatientStatusID <> 2
GROUP BY COALESCE(c.CityNameAr, p.CityName, N'غير محدد')
ORDER BY PatientCount DESC;"),
            alerts = await RowsAsync(conn, @"
SELECT TOP 30 AlertID, ModuleCode, AlertSeverityID, AlertTitle, AlertMessage, CreatedAt
FROM alert.Alerts
WHERE IsAcknowledged = 0
ORDER BY AlertSeverityID DESC, CreatedAt DESC;"),
            integrationEvents = await RowsAsync(conn, @"
SELECT TOP 30 SystemIntegrationEventID, EventSource, EventType, EventTitle, SeverityCode, PatientID, DialysisSessionID, CreatedAt
FROM alert.SystemIntegrationEvents
ORDER BY CreatedAt DESC;")
        };

        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> GetAdvancedPatientsAsync(HttpContext ctx, Db db, string? search, string? city, string? doctor, string? group, string? infection, string? status, int? absentDays, int? page, int? pageSize)
    {
        if (!Can(ctx, "PATIENT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var take = Math.Clamp(pageSize ?? 50, 10, 200);
        var skip = Math.Max((page ?? 1) - 1, 0) * take;
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
;WITH PatientLast AS
(
    SELECT p.PatientID, MAX(ds.SessionDate) AS LastSessionDate, MAX(lr.ResultDate) AS LastLabDate
    FROM core.Patients p
    LEFT JOIN dialysis.DialysisSessions ds ON ds.PatientID = p.PatientID
    LEFT JOIN lab.LabResults lr ON lr.PatientID = p.PatientID
    GROUP BY p.PatientID
),
Filtered AS
(
    SELECT p.PatientID, p.MedicalRecordNo, p.RegistrationNo, p.FullNameAr, p.NationalNo,
           COALESCE(c.CityNameAr, p.CityName) AS CityName, n.NationalityNameAr, ps.StatusNameAr,
           it.InfectionNameAr, tg.GroupNameAr, doc.FullNameAr AS DoctorName, p.MobileNo,
           pl.LastSessionDate, pl.LastLabDate,
           ROW_NUMBER() OVER (ORDER BY p.PatientID DESC) AS RowNo
    FROM core.Patients p
    LEFT JOIN ref.Cities c ON c.CityID = p.CityID
    LEFT JOIN ref.Nationalities n ON n.NationalityID = p.NationalityID
    LEFT JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
    LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
    LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
    LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
    LEFT JOIN PatientLast pl ON pl.PatientID = p.PatientID
    WHERE p.PatientStatusID <> 2
      AND (@Search IS NULL OR p.FullNameAr LIKE @Like OR p.MedicalRecordNo LIKE @Like OR p.RegistrationNo LIKE @Like OR p.NationalNo LIKE @Like OR p.MobileNo LIKE @Like)
      AND (@City IS NULL OR COALESCE(c.CityNameAr, p.CityName) LIKE @CityLike)
      AND (@Doctor IS NULL OR doc.FullNameAr LIKE @DoctorLike)
      AND (@Group IS NULL OR tg.GroupNameAr LIKE @GroupLike)
      AND (@Infection IS NULL OR it.InfectionNameAr LIKE @InfectionLike)
      AND (@Status IS NULL OR ps.StatusNameAr LIKE @StatusLike)
      AND (@AbsentDays IS NULL OR pl.LastSessionDate IS NULL OR DATEDIFF(day, pl.LastSessionDate, CONVERT(date, GETDATE())) >= @AbsentDays)
)
SELECT * FROM Filtered WHERE RowNo BETWEEN @Skip + 1 AND @Skip + @Take ORDER BY RowNo;";
        Add(cmd, "@Search", Clean(search));
        Add(cmd, "@Like", Like(search));
        Add(cmd, "@City", Clean(city));
        Add(cmd, "@CityLike", Like(city));
        Add(cmd, "@Doctor", Clean(doctor));
        Add(cmd, "@DoctorLike", Like(doctor));
        Add(cmd, "@Group", Clean(group));
        Add(cmd, "@GroupLike", Like(group));
        Add(cmd, "@Infection", Clean(infection));
        Add(cmd, "@InfectionLike", Like(infection));
        Add(cmd, "@Status", Clean(status));
        Add(cmd, "@StatusLike", Like(status));
        Add(cmd, "@AbsentDays", absentDays);
        Add(cmd, "@Skip", skip);
        Add(cmd, "@Take", take);
        return Results.Ok(new { success = true, data = await ReadAsync(cmd) });
    }

    private static async Task<IResult> ChangePatientStatusAsync(HttpContext ctx, Db db, int patientId, PatientStatusInput input)
    {
        if (!Can(ctx, "PATIENT.STATUS.CHANGE", "PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (input.NewStatusId <= 0) return Bad("حالة المريض الجديدة مطلوبة");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var oldStatus = await ScalarAsync<int?>(conn, (SqlTransaction)tx, "SELECT PatientStatusID FROM core.Patients WHERE PatientID=@ID", ("@ID", patientId));
            if (oldStatus is null) return Results.NotFound(new { success = false, message = "المريض غير موجود" });
            var newStatusCode = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT StatusCode FROM ref.PatientStatuses WHERE PatientStatusID=@ID", ("@ID", input.NewStatusId));
            if (string.IsNullOrWhiteSpace(newStatusCode)) return Bad("حالة المريض الجديدة غير معرفة في الجداول المرجعية");

            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE core.Patients
SET PatientStatusID=@NewStatusID,
    IsDeceased=CASE WHEN @NewStatusCode=N'DECEASED' THEN 1 ELSE IsDeceased END,
    DeceasedAt=CASE WHEN @NewStatusCode=N'DECEASED' THEN COALESCE(@EffectiveAt, SYSDATETIME()) ELSE DeceasedAt END,
    UpdatedAt=SYSDATETIME(),
    UpdatedByUserID=@UserID
WHERE PatientID=@PatientID;", ("@NewStatusID", input.NewStatusId), ("@NewStatusCode", newStatusCode), ("@EffectiveAt", input.EffectiveDate), ("@UserID", UserId(ctx)), ("@PatientID", patientId));

            var historyId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO core.PatientStatusHistory
(PatientID, OldStatusID, NewStatusID, StatusChangedAt, EffectiveDate, ReasonText, ResponsibleDoctorID, DecisionNotes, CreatedByUserID, RequiresApproval)
OUTPUT INSERTED.PatientStatusHistoryID
VALUES (@PatientID, @OldStatusID, @NewStatusID, SYSDATETIME(), @EffectiveDate, @Reason, @DoctorID, @Notes, @UserID, @RequiresApproval);",
                ("@PatientID", patientId), ("@OldStatusID", oldStatus), ("@NewStatusID", input.NewStatusId), ("@EffectiveDate", input.EffectiveDate), ("@Reason", input.ReasonText), ("@DoctorID", input.ResponsibleDoctorId), ("@Notes", input.Notes), ("@UserID", UserId(ctx)), ("@RequiresApproval", input.RequiresApproval));

            if (newStatusCode is "TEMP_STOPPED" or "DECEASED" or "IMPROVED" or "TRANSPLANTED" or "TRANSFERRED" or "HOSPITAL_REFERRAL")
            {
                await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'CANCELLED'),
    AttendanceStatusID=(SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=N'CANCELLED_BY_CENTER'),
    AbsenceReason=COALESCE(@Reason, N'إيقاف تلقائي بسبب تغيير حالة المريض')
WHERE PatientID=@PatientID
  AND SessionDate >= CONVERT(date, GETDATE())
  AND SessionStatusID IN (SELECT SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode IN (N'PLANNED', N'OPEN', N'WAITING_DOCTOR_APPROVAL'));",
                    ("@PatientID", patientId), ("@Reason", input.ReasonText));
            }

            await AuditWriter.WriteAsync(conn, ctx, "PATIENT_STATUS_CHANGE", "core.Patients", patientId.ToString(), oldStatus.ToString(), input.NewStatusId.ToString(), (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تغيير حالة المريض وتسجيلها في السجل الزمني", data = new { historyId } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> ApprovePatientStatusAsync(HttpContext ctx, Db db, long historyId, ApprovalInput input)
    {
        if (!Can(ctx, "PATIENT.STATUS.APPROVE", "PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var affected = await ExecAsync(conn, null, @"
UPDATE core.PatientStatusHistory
SET ApprovedByUserID=@UserID, ApprovedAt=SYSDATETIME(), ApprovalNotes=@Notes
WHERE PatientStatusHistoryID=@ID;", ("@UserID", UserId(ctx)), ("@Notes", input.Notes), ("@ID", historyId));
        return affected == 0 ? Results.NotFound(new { success = false, message = "السجل غير موجود" }) : Results.Ok(new { success = true, message = "تم اعتماد تغيير حالة المريض" });
    }

    private static async Task<IResult> GetPatientTransfersAsync(HttpContext ctx, Db db, int patientId)
    {
        if (!Can(ctx, "PATIENT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await RowsAsync(conn, @"
SELECT t.PatientTransferHistoryID, t.TransferDate, fd.FullNameAr AS FromDoctor, td.FullNameAr AS ToDoctor,
       fg.GroupNameAr AS FromGroup, tg.GroupNameAr AS ToGroup, t.TransferReason, t.ApprovedAt
FROM core.PatientTransferHistory t
LEFT JOIN core.Staff fd ON fd.StaffID=t.FromDoctorStaffID
LEFT JOIN core.Staff td ON td.StaffID=t.ToDoctorStaffID
LEFT JOIN dialysis.TreatmentGroups fg ON fg.TreatmentGroupID=t.FromTreatmentGroupID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=t.ToTreatmentGroupID
WHERE t.PatientID=@PatientID
ORDER BY t.TransferDate DESC;", ("@PatientID", patientId));
        return Results.Ok(new { success = true, data = rows });
    }

    private static async Task<IResult> CreatePatientTransferAsync(HttpContext ctx, Db db, int patientId, TransferInput input)
    {
        if (!Can(ctx, "PATIENT.TRANSFER", "PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var current = await OneAsync(conn, (SqlTransaction)tx, "SELECT SupervisingDoctorID, CurrentTreatmentGroupID FROM core.Patients WHERE PatientID=@PatientID", ("@PatientID", patientId));
            var id = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO core.PatientTransferHistory
(PatientID, FromDoctorStaffID, ToDoctorStaffID, FromTreatmentGroupID, ToTreatmentGroupID, TransferDate, TransferReason, ApprovedByUserID, ApprovedAt, CreatedByUserID)
OUTPUT INSERTED.PatientTransferHistoryID
VALUES (@PatientID, @FromDoctorID, @ToDoctorID, @FromGroupID, @ToGroupID, SYSDATETIME(), @Reason, @UserID, SYSDATETIME(), @UserID);",
                ("@PatientID", patientId), ("@FromDoctorID", current.GetValueOrDefault("supervisingDoctorID")), ("@ToDoctorID", input.ToDoctorStaffId),
                ("@FromGroupID", current.GetValueOrDefault("currentTreatmentGroupID")), ("@ToGroupID", input.ToTreatmentGroupId), ("@Reason", input.ReasonText), ("@UserID", UserId(ctx)));
            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE core.Patients SET SupervisingDoctorID=@DoctorID, CurrentTreatmentGroupID=@GroupID, UpdatedAt=SYSDATETIME(), UpdatedByUserID=@UserID
WHERE PatientID=@PatientID;", ("@DoctorID", input.ToDoctorStaffId), ("@GroupID", input.ToTreatmentGroupId), ("@UserID", UserId(ctx)), ("@PatientID", patientId));
            await AuditWriter.WriteAsync(conn, ctx, "PATIENT_TRANSFER", "core.Patients", patientId.ToString(), null, JsonSerializer.Serialize(input), (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم نقل المريض للطبيب أو المجموعة العلاجية مع حفظ التاريخ", data = new { transferId = id } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> UploadPatientDocumentAsync(HttpContext ctx, Db db, int patientId)
    {
        if (!Can(ctx, "ARCHIVE.UPLOAD", "EMR.MANAGE", "PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (!ctx.Request.HasFormContentType) return Bad("يجب إرسال الملف بصيغة multipart/form-data");
        var form = await ctx.Request.ReadFormAsync();
        var file = form.Files.GetFile("file");
        if (file is null || file.Length == 0) return Bad("اختيار الملف مطلوب");
        if (file.Length > ArchivePaths.MaxUploadBytes) return Bad("حجم الملف أكبر من الحد المسموح (25 ميجابايت)");
        var extension = ArchivePaths.AllowedExtension(file.FileName);
        if (extension is null) return Bad("صيغة الملف غير مدعومة. يرجى اختيار ملف PDF أو صورة أو مستند طبي.");
        var documentType = ArchivePaths.SafePart(Convert.ToString(form["documentType"]), "مستندات المريض");

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var patient = await OneAsync(conn, "SELECT MedicalRecordNo, FullNameAr FROM core.Patients WHERE PatientID=@PatientID", ("@PatientID", patientId));
        if (patient.Count == 0) return Results.NotFound(new { success = false, message = "المريض غير موجود" });
        var root = await ScalarAsync<string?>(conn, null, "SELECT TOP 1 ArchivePath FROM dbo.Tools ORDER BY ToolID");
        if (string.IsNullOrWhiteSpace(root)) return Bad("مسار الأرشفة غير محدد في Tools.ArchivePath");
        var fileNo = Convert.ToString(patient["medicalRecordNo"]) ?? patientId.ToString();
        var documentCode = await Numbering.NextAsync(conn, "DOCUMENT");
        var folder = ArchivePaths.Under(root, "Patients", ArchivePaths.SafePart(fileNo, patientId.ToString()), DateTime.Today.Year.ToString(), documentType);
        Directory.CreateDirectory(folder);
        var safeFileName = $"{documentCode}{extension}";
        var physicalPath = Path.Combine(folder, safeFileName);
        await using (var stream = File.Create(physicalPath))
        {
            await file.CopyToAsync(stream);
        }

        var docId = await ScalarAsync<int>(conn, null, @"
INSERT INTO core.PatientDocuments
(PatientID, DocumentTitle, DocumentType, FilePath, FileSizeBytes, UploadedByUserID, DocumentDate, SearchKeywords,
 DocumentCode, OriginalFileName, FileExtension, PhysicalFilePath)
OUTPUT INSERTED.PatientDocumentID
VALUES (@PatientID, @Title, @Type, @FilePath, @Size, @UserID, CONVERT(date, GETDATE()), @Keywords,
        @Code, @Original, @Extension, @PhysicalPath);",
            ("@PatientID", patientId), ("@Title", Convert.ToString(form["title"]) ?? file.FileName), ("@Type", documentType), ("@FilePath", physicalPath), ("@Size", file.Length), ("@UserID", UserId(ctx)),
            ("@Keywords", $"{fileNo} {patient["fullNameAr"]} {documentType}"), ("@Code", documentCode), ("@Original", file.FileName), ("@Extension", extension), ("@PhysicalPath", physicalPath));
        await AuditWriter.WriteAsync(conn, ctx, "UPLOAD_PATIENT_DOCUMENT", "core.PatientDocuments", docId.ToString(), null, physicalPath);
        return Results.Ok(new { success = true, message = "تم أرشفة المستند وربطه بملف المريض", data = new { patientDocumentId = docId, documentCode, physicalPath } });
    }

    private static async Task<IResult> GetTodayOperationsAsync(HttpContext ctx, Db db, DateOnly? date, int? shiftTypeId)
    {
        if (!Can(ctx, "SESSION.TODAY", "SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var target = date ?? DateOnly.FromDateTime(DateTime.Today);
        var dayName = ArabicDayForSchedule(target.DayOfWeek);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await RowsAsync(conn, @"
SELECT p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName,
       tg.TreatmentGroupID, tg.GroupCode, tg.GroupNameAr, tg.ScheduledDays,
       doc.StaffID AS DoctorStaffID, doc.FullNameAr AS DoctorName,
       sh.ShiftNameAr, tg.StartTime, tg.EndTime,
       da.PatientDailyAttendanceID, da.AttendanceStatusCode AS DailyAttendanceStatusCode,
       CASE
         WHEN da.AttendanceStatusCode = N'PRESENT' THEN N'حاضر'
         WHEN da.AttendanceStatusCode = N'COMPLETED' THEN N'أكمل الجلسة'
         WHEN da.AttendanceStatusCode = N'ABSENT_EXCUSED' THEN N'غائب بعذر'
         WHEN da.AttendanceStatusCode = N'ABSENT_UNEXCUSED' THEN N'غائب بدون عذر'
         WHEN da.AttendanceStatusCode = N'ABSENT' THEN N'غائب'
         WHEN da.AttendanceStatusCode = N'CANCELLED' THEN N'ملغاة'
         WHEN ss.StatusCode = N'CANCELLED' THEN N'ملغاة'
         WHEN ss.StatusCode = N'ABSENT' THEN N'غائب'
         WHEN os.DialysisSessionID IS NOT NULL THEN N'حاضر'
         ELSE N'بانتظار التحديد'
       END AS AttendanceStatus,
       CASE
         WHEN da.AttendanceStatusCode IS NOT NULL THEN da.AttendanceStatusCode
         WHEN ss.StatusCode = N'CANCELLED' THEN N'CANCELLED'
         WHEN ss.StatusCode = N'ABSENT' THEN N'ABSENT'
         WHEN os.DialysisSessionID IS NOT NULL THEN N'PRESENT'
         ELSE N'PENDING'
       END AS AttendanceStatusCode,
       COALESCE(da.DialysisSessionID, os.DialysisSessionID) AS DialysisSessionID,
       os.SessionNo, os.SessionDate, os.PlannedStartTime, os.ActualStartTime, os.ActualEndTime,
       ss.StatusNameAr AS SessionStatus, ss.StatusCode AS SessionStatusCode,
       m.MachineCode, r.RoomNameAr, b.BedCode, b.BedNameAr,
       it.InfectionNameAr, da.AbsenceReason, da.AttendanceNote
FROM core.Patients p
INNER JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID=tg.SupervisingDoctorID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID=tg.ShiftTypeID
LEFT JOIN dialysis.PatientDailyAttendance da ON da.PatientID=p.PatientID AND da.AttendanceDate=@Date
OUTER APPLY
(
    SELECT TOP 1 ds.*
    FROM dialysis.DialysisSessions ds
    WHERE ds.PatientID=p.PatientID
      AND ds.SessionDate=@Date
      AND EXISTS (
          SELECT 1
          FROM ref.DialysisSessionStatuses st
          WHERE st.SessionStatusID=ds.SessionStatusID
            AND st.StatusCode IN (N'COMPLETED', N'CANCELLED', N'OPEN', N'WAITING_DOCTOR_APPROVAL', N'APPROVED', N'ABSENT')
      )
    ORDER BY ds.DialysisSessionID DESC
) os
LEFT JOIN ref.DialysisSessionStatuses ss ON ss.SessionStatusID=os.SessionStatusID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=os.MachineID
LEFT JOIN core.Beds b ON b.BedID=os.BedID
LEFT JOIN core.Rooms r ON r.RoomID=b.RoomID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID=p.CurrentInfectionTypeID
WHERE p.PatientStatusID NOT IN (3,4,9,10,11)
  AND tg.IsActive=1
  AND (tg.GroupStartDate IS NULL OR tg.GroupStartDate<=@Date)
  AND tg.ScheduledDays LIKE @DayLike
  AND (@ShiftTypeID IS NULL OR tg.ShiftTypeID=@ShiftTypeID)
ORDER BY sh.SortOrder, tg.StartTime, tg.GroupNameAr, p.FullNameAr;",
            ("@Date", target.ToDateTime(TimeOnly.MinValue)), ("@DayLike", "%" + dayName + "%"), ("@ShiftTypeID", shiftTypeId));
        var scheduled = rows.Count;
        var pending = rows.Count(r => string.Equals(Convert.ToString(r.GetValueOrDefault("attendanceStatusCode")), "PENDING", StringComparison.OrdinalIgnoreCase));
        var present = rows.Count(r => string.Equals(Convert.ToString(r.GetValueOrDefault("attendanceStatusCode")), "PRESENT", StringComparison.OrdinalIgnoreCase));
        var absent = rows.Count(r =>
        {
            var code = Convert.ToString(r.GetValueOrDefault("attendanceStatusCode")) ?? "";
            return code.Equals("ABSENT", StringComparison.OrdinalIgnoreCase) ||
                   code.Equals("ABSENT_EXCUSED", StringComparison.OrdinalIgnoreCase) ||
                   code.Equals("ABSENT_UNEXCUSED", StringComparison.OrdinalIgnoreCase);
        });
        var completed = rows.Count(r =>
            string.Equals(Convert.ToString(r.GetValueOrDefault("sessionStatusCode")), "COMPLETED", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(Convert.ToString(r.GetValueOrDefault("sessionStatusCode")), "APPROVED", StringComparison.OrdinalIgnoreCase));
        var dayTotals = await OneAsync(conn, @"
SELECT
    (SELECT COUNT(*)
     FROM dialysis.PatientDailyAttendance da
     INNER JOIN core.Patients p ON p.PatientID=da.PatientID
     LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=p.CurrentTreatmentGroupID
     WHERE da.AttendanceDate=CONVERT(date,@Date)
       AND da.AttendanceStatusCode=N'ABSENT_EXCUSED'
       AND (@ShiftTypeID IS NULL OR tg.ShiftTypeID=@ShiftTypeID)) AS AbsentExcused,
    (SELECT COUNT(*)
     FROM dialysis.PatientDailyAttendance da
     INNER JOIN core.Patients p ON p.PatientID=da.PatientID
     LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=p.CurrentTreatmentGroupID
     WHERE da.AttendanceDate=CONVERT(date,@Date)
       AND da.AttendanceStatusCode IN (N'ABSENT_UNEXCUSED', N'ABSENT')
       AND (@ShiftTypeID IS NULL OR tg.ShiftTypeID=@ShiftTypeID)) AS AbsentUnexcused,
    (SELECT COUNT(*)
     FROM dialysis.DialysisSessions ds
     INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
     WHERE ds.SessionDate=CONVERT(date,@Date)
       AND st.StatusCode=N'WAITING_DOCTOR_APPROVAL'
       AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)) AS WaitingApproval,
    (SELECT COUNT(*)
     FROM inventory.IssueVouchers v
     LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=v.DialysisSessionID
     WHERE CONVERT(date,v.IssueDate)=CONVERT(date,@Date)
       AND v.IssueStatus=N'APPROVED'
       AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)) AS IssueVouchers,
    (SELECT COUNT(*)
     FROM inventory.IssueVoucherItems i
     INNER JOIN inventory.IssueVouchers v ON v.IssueVoucherID=i.IssueVoucherID
     LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=v.DialysisSessionID
     WHERE CONVERT(date,v.IssueDate)=CONVERT(date,@Date)
       AND v.IssueStatus=N'APPROVED'
       AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)) AS IssuedItems,
    (SELECT ISNULL(SUM(ISNULL(v.TotalCost,0)),0)
     FROM inventory.IssueVouchers v
     LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=v.DialysisSessionID
     WHERE CONVERT(date,v.IssueDate)=CONVERT(date,@Date)
       AND v.IssueStatus=N'APPROVED'
       AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)) AS IssuedCost,
    (SELECT COUNT(*)
     FROM lab.LabOrders lo
     LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=lo.DialysisSessionID
     WHERE CONVERT(date,lo.OrderedAt)=CONVERT(date,@Date)
       AND lo.OrderStatus<>N'CANCELLED'
       AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)) AS LabOrders,
    (SELECT ISNULL(SUM(c.TotalCost),0)
     FROM costing.SessionCostBreakdown c
     LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=c.DialysisSessionID
     WHERE c.SessionDate=CONVERT(date,@Date)
       AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)) AS DayCost;",
            ("@Date", target.ToDateTime(TimeOnly.MinValue)), ("@ShiftTypeID", shiftTypeId));
        var summary = new
        {
            scheduled,
            pending,
            inactive = pending,
            present,
            open = rows.Count(r => string.Equals(Convert.ToString(r.GetValueOrDefault("sessionStatusCode")), "OPEN", StringComparison.OrdinalIgnoreCase)),
            completed,
            absent,
            absentExcused = dayTotals.GetValueOrDefault("absentExcused") ?? 0,
            absentUnexcused = dayTotals.GetValueOrDefault("absentUnexcused") ?? 0,
            cancelled = rows.Count(r => string.Equals(Convert.ToString(r.GetValueOrDefault("attendanceStatusCode")), "CANCELLED", StringComparison.OrdinalIgnoreCase) ||
                                        string.Equals(Convert.ToString(r.GetValueOrDefault("sessionStatusCode")), "CANCELLED", StringComparison.OrdinalIgnoreCase)),
            waitingApproval = dayTotals.GetValueOrDefault("waitingApproval") ?? 0,
            issueVouchers = dayTotals.GetValueOrDefault("issueVouchers") ?? 0,
            issuedItems = dayTotals.GetValueOrDefault("issuedItems") ?? 0,
            issuedCost = dayTotals.GetValueOrDefault("issuedCost") ?? 0,
            labOrders = dayTotals.GetValueOrDefault("labOrders") ?? 0,
            dayCost = dayTotals.GetValueOrDefault("dayCost") ?? 0,
            adherencePercent = scheduled == 0 ? 0 : Math.Round(present * 100m / scheduled, 2)
        };
        return Results.Ok(new { success = true, data = new { date = target, dayName, rows, summary } });
    }

    private static async Task<IResult> UpdateAttendanceAsync(HttpContext ctx, Db db, long sessionId, AttendanceInput input)
    {
        if (!Can(ctx, "SESSION.MANAGE", "SESSION.TODAY")) return PermissionExtensions.ForbiddenArabic();

        var attendanceCode = AttendanceStatusCode(input.AttendanceCode);
        var statusCode = SessionStatusForAttendanceCode(attendanceCode);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var affected = await ExecAsync(conn, null, @"
UPDATE dialysis.DialysisSessions
SET AttendanceStatusID=(SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=@AttendanceStatusCode),
    CheckedInAt=CASE WHEN @AttendanceStatusCode=N'CHECKED_IN' THEN COALESCE(CheckedInAt, SYSDATETIME()) ELSE CheckedInAt END,
    CheckedInByUserID=CASE WHEN @AttendanceStatusCode=N'CHECKED_IN' THEN @UserID ELSE CheckedInByUserID END,
    AbsenceReason=CASE WHEN @AttendanceStatusCode IN (N'ABSENT_EXCUSED', N'ABSENT_UNEXCUSED', N'CANCELLED_BY_CENTER') THEN @Note ELSE AbsenceReason END,
    AttendanceNote=@Note,
    SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=@SessionStatusCode),
    ActualStartTime=CASE WHEN @SessionStatusCode=N'OPEN' THEN COALESCE(ActualStartTime, SYSDATETIME()) ELSE ActualStartTime END,
    ClosedAt=CASE WHEN @SessionStatusCode IN (N'ABSENT', N'CANCELLED') THEN COALESCE(ClosedAt, SYSDATETIME()) ELSE ClosedAt END,
    ClosedByUserID=CASE WHEN @SessionStatusCode IN (N'ABSENT', N'CANCELLED') THEN COALESCE(ClosedByUserID, @UserID) ELSE ClosedByUserID END
WHERE DialysisSessionID=@ID
  AND SessionStatusID IN (SELECT SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode IN (N'PLANNED', N'OPEN'));",
            ("@AttendanceStatusCode", attendanceCode), ("@SessionStatusCode", statusCode), ("@UserID", UserId(ctx)), ("@Note", input.Note), ("@ID", sessionId));
        if (affected > 0) await AuditWriter.WriteAsync(conn, ctx, "SESSION_ATTENDANCE_UPDATE", "dialysis.DialysisSessions", sessionId.ToString(), null, input.AttendanceCode);
        return affected == 0
            ? Bad("لا يمكن تعديل الحضور إلا لجلسة غير نشطة أو مفتوحة. الجلسات المكتملة أو الغياب أو الملغاة لا تعدل من هنا.")
            : Results.Ok(new { success = true, message = "تم تحديث حالة الحضور" });
    }

    private static async Task<IResult> MarkTodayAttendanceAsync(HttpContext ctx, Db db, MarkAttendanceInput input)
    {
        if (!Can(ctx, "SESSION.MANAGE", "SESSION.TODAY")) return PermissionExtensions.ForbiddenArabic();
        if (input.SessionId is null && input.PatientId is null) return Bad("يجب إدخال رقم الجلسة أو رقم المريض");
        return await MarkGroupBasedTodayAttendanceAsync(ctx, db, input);
    }

    private static async Task<IResult> OpenSessionFromScheduleAsync(HttpContext ctx, Db db, OpenScheduledSessionInput input)
    {
        if (!Can(ctx, "SESSION.MANAGE", "SESSION.TODAY")) return PermissionExtensions.ForbiddenArabic();
        if (input.PatientId <= 0) return Bad("اختيار المريض مطلوب");
        return await MarkGroupBasedTodayAttendanceAsync(ctx, db, new MarkAttendanceInput(null, input.PatientId, input.SessionDate, "CHECKED_IN", null, input.MachineId, input.BedId));
    }

    private static async Task<IResult> SaveNursingReadingAsync(HttpContext ctx, Db db, long sessionId, NursingReadingInput input)
    {
        if (!Can(ctx, "SESSION.NURSING", "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var session = await OneAsync(conn, @"
SELECT DialysisSessionID, PatientID, SessionStatusID
FROM dialysis.DialysisSessions
WHERE DialysisSessionID=@SessionID;", ("@SessionID", sessionId));
        if (session.Count == 0) return Results.NotFound(new { success = false, message = "الجلسة غير موجودة" });
        var sessionStatusCode = await ScalarAsync<string?>(conn, null, @"
SELECT st.StatusCode
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
WHERE ds.DialysisSessionID=@SessionID;", ("@SessionID", sessionId));
        if (!string.Equals(sessionStatusCode, "OPEN", StringComparison.OrdinalIgnoreCase))
            return Bad("لا يمكن إدخال قراءات تمريضية إلا على جلسة مفتوحة. الجلسات غير النشطة أو الغياب أو الملغاة أو المنتهية للقراءة فقط.");

        var readingId = await ScalarAsync<long>(conn, null, @"
DECLARE @NewReadings TABLE (SessionReadingID BIGINT);
IF EXISTS (SELECT 1 FROM dialysis.SessionReadings WHERE DialysisSessionID=@SessionID AND ReadingHourNo=@HourNo)
BEGIN
    UPDATE dialysis.SessionReadings
    SET ReadingTime=COALESCE(@ReadingTime, SYSDATETIME()),
        BodyWeight_Kg=@BodyWeight,
        SystolicBP=@SystolicBP,
        DiastolicBP=@DiastolicBP,
        BFR_ML_Min=@BFR,
        VP=@VP,
        UFRate_ML_Hour=@UFRate,
        Temperature_C=@Temperature,
        Pulse=@Pulse,
        SPO2=@SPO2,
        Comments=@Comments,
        EnteredByUserID=@UserID
    WHERE DialysisSessionID=@SessionID AND ReadingHourNo=@HourNo;
    SELECT TOP 1 SessionReadingID FROM dialysis.SessionReadings WHERE DialysisSessionID=@SessionID AND ReadingHourNo=@HourNo;
END
ELSE
BEGIN
    INSERT INTO dialysis.SessionReadings
    (DialysisSessionID, ReadingTime, ReadingHourNo, BodyWeight_Kg, SystolicBP, DiastolicBP, BFR_ML_Min, VP, UFRate_ML_Hour, Temperature_C, Pulse, SPO2, Comments, EnteredByUserID)
    OUTPUT INSERTED.SessionReadingID INTO @NewReadings
    VALUES (@SessionID, COALESCE(@ReadingTime, SYSDATETIME()), @HourNo, @BodyWeight, @SystolicBP, @DiastolicBP, @BFR, @VP, @UFRate, @Temperature, @Pulse, @SPO2, @Comments, @UserID);
    SELECT TOP 1 SessionReadingID FROM @NewReadings;
END",
            ("@SessionID", sessionId), ("@HourNo", input.ReadingHourNo), ("@ReadingTime", input.ReadingTime),
            ("@BodyWeight", input.BodyWeightKg), ("@SystolicBP", input.SystolicBp), ("@DiastolicBP", input.DiastolicBp),
            ("@BFR", input.BfrMlMin), ("@VP", input.Vp), ("@UFRate", input.UfRateMlHour), ("@Temperature", input.TemperatureC),
            ("@Pulse", input.Pulse), ("@SPO2", input.Spo2), ("@Comments", input.Comments), ("@UserID", UserId(ctx)));

        if ((input.SystolicBp.HasValue && input.SystolicBp < 90) || (input.Spo2.HasValue && input.Spo2 < 92))
        {
            await ExecAsync(conn, null, @"
INSERT INTO alert.SystemIntegrationEvents
(PatientID, DialysisSessionID, EventSource, EventType, EventTitle, EventDetails, SeverityCode, IsOpen, SourceRecordID)
VALUES (@PatientID, @SessionID, N'NURSING', N'CRITICAL_VITALS', N'قراءة حيوية حرجة أثناء الجلسة',
        @Details, N'HIGH', 1, @ReadingID);",
                ("@PatientID", session["patientID"]), ("@SessionID", sessionId), ("@ReadingID", readingId),
                ("@Details", $"BP={input.SystolicBp}/{input.DiastolicBp}, SPO2={input.Spo2}, Pulse={input.Pulse}"));
        }

        await AuditWriter.WriteAsync(conn, ctx, "SESSION_NURSING_READING", "dialysis.SessionReadings", readingId.ToString(), null, $"Session={sessionId}");
        return Results.Ok(new { success = true, message = "تم حفظ قراءة التمريض وربطها بالجلسة والتنبيهات", data = new { readingId } });
    }

    private static async Task<IResult> AddSessionComplicationAsync(HttpContext ctx, Db db, long sessionId, SessionComplicationInput input)
    {
        if (!Can(ctx, "SESSION.COMPLICATIONS", "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var patientId = await ScalarAsync<int?>(conn, null, @"
SELECT ds.PatientID
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
WHERE ds.DialysisSessionID=@ID AND st.StatusCode=N'OPEN';", ("@ID", sessionId));
        if (patientId is null) return Bad("الجلسة غير موجودة أو مغلقة");
        var id = await ScalarAsync<long>(conn, null, @"
DECLARE @NewComplications TABLE (SessionComplicationID BIGINT);
INSERT INTO dialysis.SessionComplications
(DialysisSessionID, PatientID, ComplicationTypeID, OccurredAt, SeverityID, DescriptionText, ActionTaken, DoctorNotified, RecordedByUserID)
OUTPUT INSERTED.SessionComplicationID INTO @NewComplications
VALUES (@SessionID, @PatientID, @TypeID, COALESCE(@OccurredAt, SYSDATETIME()), @SeverityID, @Description, @ActionTaken, @DoctorNotified, @UserID);
SELECT TOP 1 SessionComplicationID FROM @NewComplications;",
            ("@SessionID", sessionId), ("@PatientID", patientId), ("@TypeID", input.ComplicationTypeId), ("@OccurredAt", input.OccurredAt), ("@SeverityID", input.SeverityId ?? 2),
            ("@Description", input.DescriptionText), ("@ActionTaken", input.ActionTaken), ("@DoctorNotified", input.DoctorNotified), ("@UserID", UserId(ctx)));
        return Results.Ok(new { success = true, message = "تم تسجيل مضاعفة الجلسة وإضافتها للملف الزمني", data = new { complicationId = id } });
    }

    // Kept for older screens and integrations: "complete" is the doctor's approval (see SessionLifecycle).
    private static Task<IResult> CompleteSessionAsync(HttpContext ctx, Db db, long sessionId, ApprovalInput input) =>
        SessionLifecycle.ApproveAsync(ctx, db, sessionId, input.Notes, RecalculateSessionCostCoreAsync);

    private static async Task<IResult> CreateSessionDirectIssueAsync(HttpContext ctx, Db db, long sessionId, SessionDirectIssueInput input)
    {
        if (!Can(ctx, "INVENTORY.ISSUES", "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (input.Items.Count == 0 || input.Items.All(x => x.InventoryItemId <= 0 || x.Quantity <= 0))
            return Bad("يجب اختيار صنف واحد على الأقل وكمية صحيحة للصرف");

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var session = await OneAsync(conn, (SqlTransaction)tx, @"
SELECT ds.DialysisSessionID, ds.PatientID, ds.ResponsibleDoctorID, ds.TreatmentGroupID, ds.SessionStatusID, st.StatusCode
FROM dialysis.DialysisSessions ds
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
WHERE ds.DialysisSessionID=@ID;", ("@ID", sessionId));
            if (session.Count == 0) return Results.NotFound(new { success = false, message = "الجلسة غير موجودة" });
            if (!string.Equals(Convert.ToString(session["statusCode"]), "OPEN", StringComparison.OrdinalIgnoreCase)) return Bad("لا يمكن صرف أدوية أو مستهلكات إلا على جلسة مفتوحة");

            // Default: the department store (else the main store), never the pharmacy.
            int? locationId = input.InventoryLocationId ?? await StockLedger.SessionStoreAsync(conn, (SqlTransaction)tx);
            if (locationId is null or <= 0) return Bad("لا يوجد مخزن فعال للصرف");

            var issueNo = await Numbering.NextAsync(conn, "ISSUE_VOUCHER", (SqlTransaction)tx);
            var issueId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
DECLARE @NewIssues TABLE (IssueVoucherID BIGINT);
INSERT INTO inventory.IssueVouchers
(IssueVoucherNo, IssueTypeCode, IssueStatus, PatientID, DialysisSessionID, DoctorStaffID, TreatmentGroupID, InventoryLocationID, IssueDate, IssuedByUserID, Notes)
OUTPUT INSERTED.IssueVoucherID INTO @NewIssues
VALUES (@IssueNo, N'DIALYSIS_SESSION', N'DRAFT', @PatientID, @SessionID, @DoctorID, @GroupID, @LocationID, SYSDATETIME(), @UserID, @Notes);
SELECT TOP 1 IssueVoucherID FROM @NewIssues;",
                ("@IssueNo", issueNo), ("@PatientID", session["patientID"]), ("@SessionID", sessionId),
                ("@DoctorID", session["responsibleDoctorID"]), ("@GroupID", session["treatmentGroupID"]),
                ("@LocationID", locationId), ("@UserID", UserId(ctx)), ("@Notes", input.Notes));

            decimal total = 0;
            var wanted = input.Items.Where(x => x.InventoryItemId > 0 && x.Quantity > 0).ToList();
            await StockLedger.LockAsync(conn, (SqlTransaction)tx, wanted.Select(x => (x.InventoryItemId, locationId.Value)));
            foreach (var item in wanted)
            {
                // FEFO across batches; each batch used becomes its own line and movement.
                foreach (var take in await StockLedger.AllocateAsync(conn, (SqlTransaction)tx, item.InventoryItemId, locationId.Value, item.Quantity))
                {
                    var unitCost = take.UnitCost ?? 0m;
                    total += take.Quantity * unitCost;
                    var lineId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
DECLARE @NewIssueItems TABLE (IssueVoucherItemID BIGINT);
INSERT INTO inventory.IssueVoucherItems
(IssueVoucherID, InventoryItemID, InventoryBatchID, DoseText, Quantity, UnitID, UnitCost, Notes, BatchNoSnapshot, LotNoSnapshot, ExpiryDateSnapshot)
OUTPUT INSERTED.IssueVoucherItemID INTO @NewIssueItems
VALUES (@IssueID, @ItemID, @BatchID, @DoseText, @Qty, @UnitID, @UnitCost, @Notes, @BatchNo, @LotNo, @ExpiryDate);
SELECT TOP 1 IssueVoucherItemID FROM @NewIssueItems;",
                        ("@IssueID", issueId), ("@ItemID", item.InventoryItemId), ("@BatchID", take.BatchId),
                        ("@DoseText", item.DoseText), ("@Qty", take.Quantity), ("@UnitID", item.UnitId),
                        ("@UnitCost", unitCost), ("@Notes", item.Notes), ("@BatchNo", take.BatchNo),
                        ("@LotNo", take.LotNo), ("@ExpiryDate", take.ExpiryDate));

                    var movementId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
DECLARE @NewMovements TABLE (StockMovementID BIGINT);
INSERT INTO inventory.StockMovements
(InventoryItemID, InventoryBatchID, InventoryLocationID, MovementDate, MovementType, QuantityIn, QuantityOut, UnitCost, ReferenceType, ReferenceID, Notes, CreatedByUserID, IssueVoucherID, IssueVoucherItemID)
OUTPUT INSERTED.StockMovementID INTO @NewMovements
VALUES (@ItemID, @BatchID, @LocationID, SYSDATETIME(), N'ISSUE', 0, @Qty, @UnitCost, N'DIALYSIS_SESSION', @SessionID, @Notes, @UserID, @IssueID, @LineID);
SELECT TOP 1 StockMovementID FROM @NewMovements;",
                        ("@ItemID", item.InventoryItemId), ("@BatchID", take.BatchId), ("@LocationID", locationId),
                        ("@Qty", take.Quantity), ("@UnitCost", unitCost), ("@SessionID", sessionId),
                        ("@Notes", item.Notes ?? input.Notes), ("@UserID", UserId(ctx)), ("@IssueID", issueId), ("@LineID", lineId));
                    await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.IssueVoucherItems SET StockMovementID=@MovementID WHERE IssueVoucherItemID=@LineID",
                        ("@MovementID", movementId), ("@LineID", lineId));
                }
            }

            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE inventory.IssueVouchers
SET IssueStatus=N'APPROVED', ApprovedAt=SYSDATETIME(), ApprovedByUserID=@UserID, TotalCost=@TotalCost
WHERE IssueVoucherID=@IssueID;",
                ("@IssueID", issueId), ("@UserID", UserId(ctx)), ("@TotalCost", total));

            await RecalculateSessionCostCoreAsync(conn, (SqlTransaction)tx, sessionId);
            await AuditWriter.WriteAsync(conn, ctx, "SESSION_DIRECT_ISSUE", "inventory.IssueVouchers", issueId.ToString(), null, issueNo, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم صرف الأدوية والمستهلكات وخصمها من المخزون وتحديث تكلفة الجلسة", data = new { issueVoucherId = issueId, issueNo, totalCost = total } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> GetNursingOpenSessionsAsync(HttpContext ctx, Db db, DateOnly? date, int? shiftTypeId)
    {
        if (!Can(ctx, "SESSION.NURSING", "SESSION.VIEW", "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var target = date ?? DateOnly.FromDateTime(DateTime.Today);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await RowsAsync(conn, @"
SELECT ds.DialysisSessionID, ds.SessionNo, ds.SessionDate, ds.ActualStartTime, ds.PlannedStartTime,
       ds.PreWeight_Kg AS PreWeightKg, ds.PostWeight_Kg AS PostWeightKg, ds.StartSystolicBP, ds.StartDiastolicBP, ds.EndSystolicBP, ds.EndDiastolicBP,
       p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName,
       doc.FullNameAr AS DoctorName, sh.ShiftNameAr,
       tg.GroupNameAr, m.MachineCode, m.MachineName,
       it.InfectionNameAr,
       lr.ReadingHourNo AS LastReadingHourNo,
       lr.ReadingTime AS LastReadingTime,
       lr.SystolicBP AS LastSystolicBP,
       lr.DiastolicBP AS LastDiastolicBP,
       lr.Pulse AS LastPulse,
       lr.SPO2 AS LastSPO2,
       lr.Temperature_C AS LastTemperatureC,
       lr.BFR_ML_Min AS LastBfrMlMin,
       lr.VP AS LastVP,
       lr.UFRate_ML_Hour AS LastUfRateMlHour,
       DATEDIFF(minute, ds.ActualStartTime, SYSDATETIME()) AS ElapsedMinutes,
       (SELECT COUNT(*) FROM dialysis.SessionReadings r WHERE r.DialysisSessionID=ds.DialysisSessionID) AS ReadingCount,
       (SELECT COUNT(*) FROM dialysis.SessionComplications c WHERE c.DialysisSessionID=ds.DialysisSessionID) AS ComplicationCount,
       (SELECT COUNT(*) FROM lab.LabOrders lo WHERE lo.DialysisSessionID=ds.DialysisSessionID AND lo.OrderStatus<>N'CANCELLED') AS LabOrderCount
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=ds.ResponsibleDoctorID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID=ds.ShiftTypeID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=ds.TreatmentGroupID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=ds.MachineID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID=ds.InfectionTypeID
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
OUTER APPLY
(
    SELECT TOP 1 r.*
    FROM dialysis.SessionReadings r
    WHERE r.DialysisSessionID=ds.DialysisSessionID
    ORDER BY ISNULL(r.ReadingHourNo, 99) DESC, r.ReadingTime DESC
) lr
WHERE st.StatusCode=N'OPEN'
  AND ds.SessionDate=CONVERT(date,@Date)
  AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)
ORDER BY sh.SortOrder, ds.ActualStartTime, p.FullNameAr;",
            ("@Date", target.ToDateTime(TimeOnly.MinValue)), ("@ShiftTypeID", shiftTypeId));
        var summary = new
        {
            openSessions = rows.Count,
            criticalVitals = rows.Count(r =>
            {
                var sys = r.GetValueOrDefault("lastSystolicBP");
                var spo2 = r.GetValueOrDefault("lastSPO2");
                return (sys is not null && Convert.ToInt32(sys) < 90) || (spo2 is not null && Convert.ToInt32(spo2) < 92);
            }),
            missingReadings = rows.Count(r => Convert.ToInt32(r.GetValueOrDefault("readingCount") ?? 0) == 0),
            complications = rows.Sum(r => Convert.ToInt32(r.GetValueOrDefault("complicationCount") ?? 0))
        };
        return Results.Ok(new { success = true, data = new { date = target, rows, summary } });
    }

    // A session is "overdue" when it is still OPEN after the day it was scheduled for.
    // It is "empty" when nothing clinical or stock-related was recorded on it, so cancelling it loses no data.
    private const string OverdueOpenSessionsSql = @"
SELECT ds.DialysisSessionID, ds.SessionNo, ds.SessionDate, ds.ActualStartTime,
       p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName,
       doc.FullNameAr AS DoctorName, sh.ShiftNameAr, tg.GroupNameAr, m.MachineCode,
       DATEDIFF(day, ds.SessionDate, CONVERT(date, GETDATE())) AS DaysOverdue,
       x.ReadingCount, x.MedicationCount, x.LabOrderCount, x.IssueCount, x.ComplicationCount, st.StatusCode,
       CASE WHEN st.StatusCode = N'OPEN'
             AND x.ReadingCount + x.MedicationCount + x.LabOrderCount + x.IssueCount + x.ComplicationCount = 0
            THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS IsEmpty
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=ds.ResponsibleDoctorID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID=ds.ShiftTypeID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=ds.TreatmentGroupID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=ds.MachineID
CROSS APPLY (
    SELECT
        (SELECT COUNT(*) FROM dialysis.SessionReadings r WHERE r.DialysisSessionID=ds.DialysisSessionID) AS ReadingCount,
        (SELECT COUNT(*) FROM dialysis.SessionMedications sm WHERE sm.DialysisSessionID=ds.DialysisSessionID) AS MedicationCount,
        (SELECT COUNT(*) FROM lab.LabOrders lo WHERE lo.DialysisSessionID=ds.DialysisSessionID AND lo.OrderStatus<>N'CANCELLED') AS LabOrderCount,
        (SELECT COUNT(*) FROM inventory.IssueVouchers iv WHERE iv.DialysisSessionID=ds.DialysisSessionID) AS IssueCount,
        (SELECT COUNT(*) FROM dialysis.SessionComplications c WHERE c.DialysisSessionID=ds.DialysisSessionID) AS ComplicationCount
) x
-- Still open, or ended by the nurse but never approved, after the day they were scheduled for.
WHERE st.StatusCode IN (N'OPEN', N'WAITING_DOCTOR_APPROVAL')
  AND ds.SessionDate < CONVERT(date, GETDATE())";

    private static async Task<IResult> GetOverdueOpenSessionsAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "SESSION.NURSING", "SESSION.VIEW", "SESSION.MANAGE", "SESSION.APPROVE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await RowsAsync(conn, OverdueOpenSessionsSql + " ORDER BY ds.SessionDate, p.FullNameAr;");
        var empty = rows.Count(r => Convert.ToBoolean(r["isEmpty"]));
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                rows,
                summary = new { total = rows.Count, empty, withData = rows.Count - empty },
                canBulkCancel = Can(ctx, "SESSION.MANAGE")
            }
        });
    }

    private static async Task<IResult> CancelEmptyOverdueSessionsAsync(HttpContext ctx, Db db, OverdueCancelInput input)
    {
        if (!Can(ctx, "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var reason = input.Reason?.Trim();
        if (string.IsNullOrWhiteSpace(reason) || reason.Length < 5) return Bad("سبب الإلغاء الجماعي مطلوب (5 أحرف على الأقل)");

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        // Re-evaluate on the server: only sessions that are still overdue, still open and still empty are touched.
        var candidates = await RowsAsync(conn, OverdueOpenSessionsSql + " ORDER BY ds.SessionDate;");
        var requested = input.SessionIds is { Count: > 0 } ? input.SessionIds.ToHashSet() : null;
        var targets = candidates
            .Where(r => Convert.ToBoolean(r["isEmpty"]))
            .Where(r => requested is null || requested.Contains(Convert.ToInt64(r["dialysisSessionID"])))
            .ToList();
        if (targets.Count == 0) return Bad("لا توجد جلسات متأخرة فارغة قابلة للإلغاء الجماعي");

        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var cancelled = 0;
            foreach (var row in targets)
            {
                var sessionId = Convert.ToInt64(row["dialysisSessionID"]);
                var affected = await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'CANCELLED'),
    AttendanceStatusID=(SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=N'CANCELLED_BY_CENTER'),
    AbsenceReason=@Reason,
    ClosedAt=SYSDATETIME(),
    ClosedByUserID=@UserID
WHERE DialysisSessionID=@ID
  AND SessionDate < CONVERT(date, GETDATE())
  AND SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'OPEN')
  AND NOT EXISTS (SELECT 1 FROM dialysis.SessionReadings r WHERE r.DialysisSessionID=@ID)
  AND NOT EXISTS (SELECT 1 FROM dialysis.SessionMedications sm WHERE sm.DialysisSessionID=@ID)
  AND NOT EXISTS (SELECT 1 FROM lab.LabOrders lo WHERE lo.DialysisSessionID=@ID AND lo.OrderStatus<>N'CANCELLED')
  AND NOT EXISTS (SELECT 1 FROM inventory.IssueVouchers iv WHERE iv.DialysisSessionID=@ID)
  AND NOT EXISTS (SELECT 1 FROM dialysis.SessionComplications c WHERE c.DialysisSessionID=@ID);",
                    ("@ID", sessionId), ("@Reason", reason), ("@UserID", UserId(ctx)));
                if (affected == 0) continue;

                await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.PatientDailyAttendance
SET AttendanceStatusCode=N'CANCELLED',
    AttendanceNote=@Reason,
    UpdatedAt=SYSDATETIME(),
    UpdatedByUserID=@UserID
WHERE DialysisSessionID=@ID;

UPDATE logu
SET ReleasedAt=COALESCE(ReleasedAt, SYSDATETIME()),
    ReleasedByUserID=COALESCE(ReleasedByUserID, @UserID),
    StatusAfterSessionID=1,
    Notes=COALESCE(logu.Notes + N' - ', N'') + N'تحرير الجهاز بعد إلغاء جلسة متأخرة'
FROM dialysis.MachineUsageLogs logu
WHERE logu.DialysisSessionID=@ID AND logu.ReleasedAt IS NULL;

UPDATE m
SET DeviceStatusID=1, UpdatedAt=SYSDATETIME(), UpdatedByUserID=@UserID
FROM dialysis.DialysisMachines m
INNER JOIN dialysis.DialysisSessions ds ON ds.MachineID=m.MachineID
WHERE ds.DialysisSessionID=@ID AND m.DeviceStatusID=2
  AND NOT EXISTS (
      SELECT 1 FROM dialysis.DialysisSessions other
      INNER JOIN ref.DialysisSessionStatuses ost ON ost.SessionStatusID=other.SessionStatusID
      WHERE other.MachineID=m.MachineID AND other.DialysisSessionID<>@ID AND ost.StatusCode=N'OPEN');",
                    ("@ID", sessionId), ("@Reason", reason), ("@UserID", UserId(ctx)));

                await AuditWriter.WriteAsync(conn, ctx, "SESSION_OVERDUE_BULK_CANCEL", "dialysis.DialysisSessions", sessionId.ToString(),
                    "مفتوحة (متأخرة وفارغة)", reason, (SqlTransaction)tx);
                cancelled++;
            }
            await tx.CommitAsync();
            var remaining = candidates.Count - cancelled;
            return Results.Ok(new
            {
                success = true,
                message = $"تم إلغاء {cancelled} جلسة متأخرة فارغة. المتبقي {remaining} جلسة تحتوي على بيانات وتحتاج اعتماد الطبيب أو مراجعة يدوية.",
                data = new { cancelled, remaining }
            });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> CloseShiftAsync(HttpContext ctx, Db db, ShiftCloseInput input)
    {
        if (!Can(ctx, "SESSION.SHIFT_CLOSE", "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var target = input.ClosureDate ?? DateOnly.FromDateTime(DateTime.Today);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        // A shift cannot be closed while any of its sessions is still open: they must be approved or cancelled first.
        var stillOpen = await ScalarAsync<int>(conn, null, @"
SELECT COUNT(*)
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
WHERE st.StatusCode=N'OPEN'
  AND ds.SessionDate=@Date
  AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)
  AND (@GroupID IS NULL OR ds.TreatmentGroupID=@GroupID);",
            ("@Date", target.ToDateTime(TimeOnly.MinValue)), ("@ShiftTypeID", input.ShiftTypeId), ("@GroupID", input.TreatmentGroupId));
        if (stillOpen > 0)
            return Bad($"لا يمكن إغلاق الوردية: توجد {stillOpen} جلسة ما زالت مفتوحة. يجب إنهاء/اعتماد الجلسات أو إلغاؤها أولًا.");

        var id = await ScalarAsync<long>(conn, null, @"
DECLARE @TotalScheduled INT = (SELECT COUNT(*) FROM dialysis.DialysisSessions WHERE SessionDate=@Date AND (@ShiftTypeID IS NULL OR ShiftTypeID=@ShiftTypeID));
DECLARE @TotalPresent INT = (
    SELECT COUNT(*)
    FROM dialysis.DialysisSessions ds
    INNER JOIN ref.PatientAttendanceStatuses ast ON ast.AttendanceStatusID=ds.AttendanceStatusID
    WHERE ds.SessionDate=@Date AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)
      AND ast.StatusCode IN (N'CHECKED_IN', N'COMPLETED')
);
DECLARE @TotalAbsent INT = (
    SELECT COUNT(*)
    FROM (" + ReportingSql.Absences + @") ab
    WHERE ab.AbsenceDate=@Date AND (@ShiftTypeID IS NULL OR ab.ShiftTypeID=@ShiftTypeID)
      AND (@GroupID IS NULL OR ab.TreatmentGroupID=@GroupID)
);
DECLARE @TotalCompleted INT = (
    SELECT COUNT(*)
    FROM dialysis.DialysisSessions ds
    INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
    WHERE ds.SessionDate=@Date AND (@ShiftTypeID IS NULL OR ds.ShiftTypeID=@ShiftTypeID)
      AND st.StatusCode IN (N'COMPLETED', N'APPROVED')
);
INSERT INTO dialysis.DailyShiftClosures
(ClosureDate, ShiftTypeID, TreatmentGroupID, TotalScheduled, TotalPresent, TotalAbsent, TotalLate, TotalCompleted, Notes, ClosedByUserID)
OUTPUT INSERTED.DailyShiftClosureID
VALUES (@Date, @ShiftTypeID, @GroupID, @TotalScheduled, @TotalPresent, @TotalAbsent, 0, @TotalCompleted, @Notes, @UserID);",
            ("@Date", target.ToDateTime(TimeOnly.MinValue)), ("@ShiftTypeID", input.ShiftTypeId), ("@GroupID", input.TreatmentGroupId), ("@Notes", input.Notes), ("@UserID", UserId(ctx)));
        return Results.Ok(new { success = true, message = "تم إغلاق الوردية وتثبيت تقرير نهاية الوردية", data = new { closureId = id } });
    }

    private static async Task<IResult> GetSessionReportsAsync(HttpContext ctx, Db db, DateOnly? from, DateOnly? to)
    {
        if (!Can(ctx, "REPORT.EXECUTIVE", "SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddDays(-7))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            daily = await RowsAsync(conn, "SELECT * FROM reporting.vw_DailySessions WHERE SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To) ORDER BY SessionDate DESC", ("@From", fromDate), ("@To", toDate)),
            absent = await RowsAsync(conn, @"
SELECT da.AttendanceDate AS SessionDate, CAST(NULL AS nvarchar(50)) AS SessionNo,
       p.MedicalRecordNo, p.FullNameAr, da.AbsenceReason, doc.FullNameAr AS DoctorName,
       tg.GroupNameAr, da.MarkedAt
FROM dialysis.PatientDailyAttendance da
INNER JOIN core.Patients p ON p.PatientID=da.PatientID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=da.TreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID=da.DoctorStaffID
WHERE da.AttendanceDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
  AND da.AttendanceStatusCode IN (N'ABSENT', N'ABSENT_EXCUSED', N'ABSENT_UNEXCUSED')
ORDER BY da.AttendanceDate DESC, p.FullNameAr;", ("@From", fromDate), ("@To", toDate)),
            waitingApproval = await RowsAsync(conn, @"
SELECT ds.SessionDate, ds.SessionNo, p.FullNameAr, p.MedicalRecordNo, doc.FullNameAr AS DoctorName, ds.ActualEndTime
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=ds.ResponsibleDoctorID
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
WHERE st.StatusCode=N'WAITING_DOCTOR_APPROVAL'
ORDER BY ds.SessionDate DESC;"),
            incomplete = await RowsAsync(conn, @"
SELECT ds.SessionDate, ds.SessionNo, p.FullNameAr, p.MedicalRecordNo, ds.PreWeight_Kg, ds.PostWeight_Kg, ds.StartSystolicBP, ds.EndSystolicBP
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
WHERE ds.SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
  AND (ds.PreWeight_Kg IS NULL OR ds.PostWeight_Kg IS NULL OR ds.StartSystolicBP IS NULL OR ds.EndSystolicBP IS NULL)
ORDER BY ds.SessionDate DESC;", ("@From", fromDate), ("@To", toDate))
        };
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> GetTreatmentGroupsAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "SCHEDULING.MANAGE", "SESSION.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            groups = await RowsAsync(conn, @"
SELECT tg.TreatmentGroupID, tg.GroupCode, tg.GroupNameAr, doc.FullNameAr AS DoctorName, tg.ScheduledDays, sh.ShiftNameAr,
       tg.StartTime, tg.EndTime, tg.MaxPatients, tg.AvailableMachines,
       (SELECT COUNT(*) FROM core.Patients p WHERE p.CurrentTreatmentGroupID=tg.TreatmentGroupID AND p.PatientStatusID IN (1,5,6)) AS CurrentPatients
FROM dialysis.TreatmentGroups tg
LEFT JOIN core.Staff doc ON doc.StaffID=tg.SupervisingDoctorID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID=tg.ShiftTypeID
ORDER BY tg.GroupNameAr;"),
            exceptions = await RowsAsync(conn, @"
SELECT TOP 100 e.TreatmentGroupScheduleExceptionID, tg.GroupNameAr, e.ExceptionDate, e.ExceptionType, e.ReplacementDate, e.ReasonText
FROM dialysis.TreatmentGroupScheduleExceptions e
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=e.TreatmentGroupID
ORDER BY e.ExceptionDate DESC;"),
            temporaryPlans = await RowsAsync(conn, @"
SELECT TOP 100 tp.PatientTemporarySessionPlanID, p.FullNameAr, p.MedicalRecordNo, tp.FromDate, tp.ToDate, tp.WeeklySessionCount, tp.ReasonText, doc.FullNameAr AS ApprovedByDoctor
FROM dialysis.PatientTemporarySessionPlans tp
LEFT JOIN core.Patients p ON p.PatientID=tp.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=tp.ApprovedByDoctorID
ORDER BY tp.CreatedAt DESC;")
        };
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> GenerateScheduledSessionsAsync(HttpContext ctx, Db db, GenerateSessionsInput input)
    {
        if (!Can(ctx, "SCHEDULING.MANAGE", "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var from = input.FromDate ?? DateOnly.FromDateTime(DateTime.Today);
        var to = input.ToDate ?? DateOnly.FromDateTime(DateTime.Today.AddDays(30));
        if (to < from) return Bad("تاريخ النهاية يجب أن يكون بعد تاريخ البداية");
        if ((to.ToDateTime(TimeOnly.MinValue) - from.ToDateTime(TimeOnly.MinValue)).TotalDays > 180)
            return Bad("لا يمكن توليد أكثر من 180 يومًا في عملية واحدة");

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var patients = new List<Dictionary<string, object?>>();
            await using (var cmd = conn.CreateCommand())
            {
                cmd.Transaction = (SqlTransaction)tx;
                cmd.CommandText = @"
SELECT p.PatientID, p.CurrentTreatmentGroupID, p.CurrentInfectionTypeID,
       tg.SupervisingDoctorID, tg.ShiftTypeID, tg.ScheduledDays, tg.StartTime
FROM core.Patients p
INNER JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=p.CurrentTreatmentGroupID
WHERE p.PatientStatusID NOT IN (3,4,9,10,11)
  AND tg.IsActive=1
  AND (@PatientID IS NULL OR p.PatientID=@PatientID)
  AND (@TreatmentGroupID IS NULL OR p.CurrentTreatmentGroupID=@TreatmentGroupID);";
                Add(cmd, "@PatientID", input.PatientId);
                Add(cmd, "@TreatmentGroupID", input.TreatmentGroupId);
                patients = await ReadAsync(cmd);
            }

            var created = 0;
            for (var day = from; day <= to; day = day.AddDays(1))
            {
                var dayName = ArabicDayNative(day.DayOfWeek);
                foreach (var patient in patients)
                {
                    var scheduledDays = Convert.ToString(patient.GetValueOrDefault("scheduledDays")) ?? "";
                    if (!scheduledDays.Contains(dayName, StringComparison.OrdinalIgnoreCase)) continue;

                    var exists = await ScalarAsync<int>(conn, (SqlTransaction)tx, @"
SELECT COUNT(*)
FROM dialysis.DialysisSessions
WHERE PatientID=@PatientID
  AND SessionDate=@SessionDate
  AND SessionStatusID NOT IN (SELECT SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'CANCELLED');",
                        ("@PatientID", patient.GetValueOrDefault("patientID")), ("@SessionDate", day.ToDateTime(TimeOnly.MinValue)));
                    if (exists > 0) continue;

                    var sessionNo = await Numbering.NextAsync(conn, "SESSION", (SqlTransaction)tx);
                    await ExecAsync(conn, (SqlTransaction)tx, @"
INSERT INTO dialysis.DialysisSessions
(SessionNo, PatientID, SessionDate, ShiftTypeID, ResponsibleDoctorID, SessionStatusID, PlannedStartTime,
 AttendanceStatusID, InfectionTypeID, WeeklySessionCount, ScheduledDays, TreatmentGroupID, CreatedByUserID)
VALUES
(@SessionNo, @PatientID, @SessionDate, @ShiftTypeID, @DoctorID, (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'PLANNED'),
 DATEADD(day, DATEDIFF(day,0,@SessionDate), CAST(COALESCE(@StartTime, '00:00') AS datetime)),
  (SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=N'SCHEDULED'), @InfectionTypeID, 3, @ScheduledDays, @GroupID, @UserID);",
                        ("@SessionNo", sessionNo), ("@PatientID", patient.GetValueOrDefault("patientID")), ("@SessionDate", day.ToDateTime(TimeOnly.MinValue)),
                        ("@ShiftTypeID", patient.GetValueOrDefault("shiftTypeID")), ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")),
                        ("@StartTime", patient.GetValueOrDefault("startTime")), ("@InfectionTypeID", patient.GetValueOrDefault("currentInfectionTypeID")),
                        ("@ScheduledDays", scheduledDays), ("@GroupID", patient.GetValueOrDefault("currentTreatmentGroupID")), ("@UserID", UserId(ctx)));
                    created++;
                }
            }

            await AuditWriter.WriteAsync(conn, ctx, "GENERATE_SCHEDULED_SESSIONS", "dialysis.DialysisSessions", null, null, $"From={from};To={to};Created={created}", (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم توليد الجلسات المستقبلية كجلسات غير نشطة", data = new { created, from, to } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> SaveTreatmentGroupAsync(HttpContext ctx, Db db, TreatmentGroupInput input)
    {
        if (!Can(ctx, "SCHEDULING.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.GroupNameAr)) return Bad("اسم المجموعة مطلوب");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var id = await ScalarAsync<int>(conn, null, @"
IF @TreatmentGroupID IS NULL
BEGIN
    INSERT INTO dialysis.TreatmentGroups
    (GroupCode, GroupNameAr, SupervisingDoctorID, ScheduledDays, ShiftTypeID, StartTime, EndTime, MaxPatients, AvailableMachines, IsActive, CreatedByUserID, AllowOverCapacity, RequiresIsolationPolicy)
    OUTPUT INSERTED.TreatmentGroupID
    VALUES (@GroupCode, @GroupNameAr, @DoctorID, @ScheduledDays, @ShiftTypeID, @StartTime, @EndTime, @MaxPatients, @AvailableMachines, 1, @UserID, @AllowOverCapacity, @RequiresIsolationPolicy);
END
ELSE
BEGIN
    UPDATE dialysis.TreatmentGroups
    SET GroupCode=@GroupCode, GroupNameAr=@GroupNameAr, SupervisingDoctorID=@DoctorID, ScheduledDays=@ScheduledDays,
        ShiftTypeID=@ShiftTypeID, StartTime=@StartTime, EndTime=@EndTime, MaxPatients=@MaxPatients,
        AvailableMachines=@AvailableMachines, AllowOverCapacity=@AllowOverCapacity, RequiresIsolationPolicy=@RequiresIsolationPolicy
    WHERE TreatmentGroupID=@TreatmentGroupID;
    SELECT @TreatmentGroupID;
END", ("@TreatmentGroupID", input.TreatmentGroupId), ("@GroupCode", input.GroupCode), ("@GroupNameAr", input.GroupNameAr), ("@DoctorID", input.SupervisingDoctorId),
            ("@ScheduledDays", input.ScheduledDays), ("@ShiftTypeID", input.ShiftTypeId), ("@StartTime", input.StartTime), ("@EndTime", input.EndTime),
            ("@MaxPatients", input.MaxPatients), ("@AvailableMachines", input.AvailableMachines), ("@AllowOverCapacity", input.AllowOverCapacity), ("@RequiresIsolationPolicy", input.RequiresIsolationPolicy), ("@UserID", UserId(ctx)));
        return Results.Ok(new { success = true, message = "تم حفظ المجموعة العلاجية", data = new { treatmentGroupId = id } });
    }

    private static async Task<IResult> SaveScheduleExceptionAsync(HttpContext ctx, Db db, ScheduleExceptionInput input)
    {
        if (!Can(ctx, "SCHEDULING.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var id = await ScalarAsync<long>(conn, null, @"
INSERT INTO dialysis.TreatmentGroupScheduleExceptions
(TreatmentGroupID, ExceptionDate, ExceptionType, ReplacementDate, ReplacementShiftTypeID, ReasonText, CreatedByUserID)
OUTPUT INSERTED.TreatmentGroupScheduleExceptionID
VALUES (@GroupID, @ExceptionDate, @ExceptionType, @ReplacementDate, @ReplacementShiftTypeID, @Reason, @UserID);",
            ("@GroupID", input.TreatmentGroupId), ("@ExceptionDate", input.ExceptionDate), ("@ExceptionType", input.ExceptionType ?? "HOLIDAY"), ("@ReplacementDate", input.ReplacementDate), ("@ReplacementShiftTypeID", input.ReplacementShiftTypeId), ("@Reason", input.ReasonText), ("@UserID", UserId(ctx)));
        return Results.Ok(new { success = true, message = "تم حفظ استثناء الجدولة", data = new { exceptionId = id } });
    }

    private static async Task<IResult> SaveTemporaryPlanAsync(HttpContext ctx, Db db, TemporaryPlanInput input)
    {
        if (!Can(ctx, "SCHEDULING.MANAGE", "SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var id = await ScalarAsync<long>(conn, null, @"
INSERT INTO dialysis.PatientTemporarySessionPlans
(PatientID, FromDate, ToDate, WeeklySessionCount, ReasonText, ApprovedByDoctorID, ApprovedAt, CreatedByUserID)
OUTPUT INSERTED.PatientTemporarySessionPlanID
VALUES (@PatientID, @FromDate, @ToDate, @WeeklySessionCount, @Reason, @DoctorID, SYSDATETIME(), @UserID);",
            ("@PatientID", input.PatientId), ("@FromDate", input.FromDate), ("@ToDate", input.ToDate), ("@WeeklySessionCount", input.WeeklySessionCount), ("@Reason", input.ReasonText), ("@DoctorID", input.ApprovedByDoctorId), ("@UserID", UserId(ctx)));
        return Results.Ok(new { success = true, message = "تم حفظ زيادة الجلسات المؤقتة", data = new { temporaryPlanId = id } });
    }

    private static async Task<IResult> GetItemCardAsync(HttpContext ctx, Db db, int itemId)
    {
        if (!Can(ctx, "INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            item = await OneAsync(conn, "SELECT * FROM inventory.InventoryItems WHERE InventoryItemID=@ItemID", ("@ItemID", itemId)),
            stock = await RowsAsync(conn, "SELECT * FROM inventory.vw_CurrentStock WHERE InventoryItemID=@ItemID ORDER BY ExpiryDate", ("@ItemID", itemId)),
            movements = await RowsAsync(conn, @"
SELECT TOP 200 sm.MovementDate, sm.MovementType, l.LocationNameAr, b.BatchNo, b.LotNo, b.ExpiryDate,
       sm.QuantityIn, sm.QuantityOut, sm.UnitCost, sm.ReferenceType, sm.ReferenceID, sm.Notes
FROM inventory.StockMovements sm
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID=sm.InventoryLocationID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID=sm.InventoryBatchID
WHERE sm.InventoryItemID=@ItemID
ORDER BY sm.MovementDate DESC;", ("@ItemID", itemId))
        };
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> GetInventoryAdvancedAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            stock = await RowsAsync(conn, "SELECT TOP 300 * FROM inventory.vw_CurrentStock ORDER BY IsExpired DESC, IsLowStock DESC, IsExpiringSoon DESC, ItemNameAr"),
            returns = await RowsAsync(conn, @"
SELECT v.ReturnVoucherID, v.ReturnVoucherNo, v.ReturnTypeCode, v.ReturnDate, v.ReturnStatus, v.Notes,
       l.LocationNameAr, s.SupplierNameAr, p.FullNameAr AS PatientName,
       COUNT(i.ReturnVoucherItemID) AS ItemsCount,
       SUM(i.Quantity * ISNULL(i.UnitCost, 0)) AS TotalCost
FROM inventory.ReturnVouchers v
LEFT JOIN inventory.ReturnVoucherItems i ON i.ReturnVoucherID = v.ReturnVoucherID
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
LEFT JOIN inventory.Suppliers s ON s.SupplierID = v.SupplierID
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
GROUP BY v.ReturnVoucherID, v.ReturnVoucherNo, v.ReturnTypeCode, v.ReturnDate, v.ReturnStatus, v.Notes, l.LocationNameAr, s.SupplierNameAr, p.FullNameAr
ORDER BY v.ReturnDate DESC;"),
            transfers = await RowsAsync(conn, @"
SELECT v.TransferVoucherID, v.TransferVoucherNo, v.TransferDate, v.TransferStatus, v.Notes,
       fl.LocationNameAr AS FromLocationNameAr, tl.LocationNameAr AS ToLocationNameAr,
       COUNT(i.TransferVoucherItemID) AS ItemsCount,
       SUM(i.Quantity * ISNULL(i.UnitCost, 0)) AS TotalCost
FROM inventory.TransferVouchers v
LEFT JOIN inventory.TransferVoucherItems i ON i.TransferVoucherID = v.TransferVoucherID
LEFT JOIN inventory.InventoryLocations fl ON fl.InventoryLocationID = v.FromLocationID
LEFT JOIN inventory.InventoryLocations tl ON tl.InventoryLocationID = v.ToLocationID
GROUP BY v.TransferVoucherID, v.TransferVoucherNo, v.TransferDate, v.TransferStatus, v.Notes, fl.LocationNameAr, tl.LocationNameAr
ORDER BY v.TransferDate DESC;"),
            adjustments = await RowsAsync(conn, @"
SELECT v.StockAdjustmentVoucherID, v.AdjustmentVoucherNo, v.AdjustmentTypeCode, v.AdjustmentDate, v.AdjustmentStatus, v.ReasonText,
       l.LocationNameAr,
       COUNT(i.StockAdjustmentVoucherItemID) AS ItemsCount,
       SUM(ABS(ISNULL(i.DifferenceQty, 0)) * ISNULL(i.UnitCost, 0)) AS TotalCost
FROM inventory.StockAdjustmentVouchers v
LEFT JOIN inventory.StockAdjustmentVoucherItems i ON i.StockAdjustmentVoucherID = v.StockAdjustmentVoucherID
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
GROUP BY v.StockAdjustmentVoucherID, v.AdjustmentVoucherNo, v.AdjustmentTypeCode, v.AdjustmentDate, v.AdjustmentStatus, v.ReasonText, l.LocationNameAr
ORDER BY v.AdjustmentDate DESC;"),
            disposals = await RowsAsync(conn, @"
SELECT v.DisposalVoucherID, v.DisposalVoucherNo, v.DisposalReasonCode, v.DisposalDate, v.DisposalStatus, v.Notes,
       l.LocationNameAr,
       COUNT(i.DisposalVoucherItemID) AS ItemsCount,
       SUM(i.Quantity * ISNULL(i.UnitCost, 0)) AS TotalCost
FROM inventory.DisposalVouchers v
LEFT JOIN inventory.DisposalVoucherItems i ON i.DisposalVoucherID = v.DisposalVoucherID
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
GROUP BY v.DisposalVoucherID, v.DisposalVoucherNo, v.DisposalReasonCode, v.DisposalDate, v.DisposalStatus, v.Notes, l.LocationNameAr
ORDER BY v.DisposalDate DESC;"),
            forecast = await RowsAsync(conn, "SELECT TOP 100 * FROM reporting.vw_InventoryForecast ORDER BY IsLowStock DESC, NearestExpiryDate")
        };
        return Results.Ok(new { success = true, data });
    }

    private static bool IsSupplierReturnType(string? type) => string.IsNullOrWhiteSpace(type) || type.Equals("SUPPLIER", StringComparison.OrdinalIgnoreCase);

    private static async Task<IResult> CreateReturnVoucherAsync(HttpContext ctx, Db db, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.RETURN", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (IsSupplierReturnType(input.VoucherType) && input.SupplierId is not > 0) return Bad("اختر المورد لمرتجع المورد");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var no = await Numbering.NextAsync(conn, "RETURN", (SqlTransaction)tx);
            var id = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO inventory.ReturnVouchers
(ReturnVoucherNo, ReturnTypeCode, SupplierID, PatientID, DialysisSessionID, InventoryLocationID, ReturnDate, ReturnStatus, Notes, CreatedByUserID)
OUTPUT INSERTED.ReturnVoucherID
VALUES (@No, @Type, @SupplierID, @PatientID, @SessionID, @LocationID, SYSDATETIME(), N'DRAFT', @Notes, @UserID);",
                ("@No", no), ("@Type", input.VoucherType ?? "SUPPLIER"), ("@SupplierID", input.SupplierId), ("@PatientID", input.PatientId), ("@SessionID", input.DialysisSessionId), ("@LocationID", input.InventoryLocationId), ("@Notes", input.Notes), ("@UserID", UserId(ctx)));
            foreach (var line in input.Items) await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.ReturnVoucherItems (ReturnVoucherID, InventoryItemID, InventoryBatchID, Quantity, UnitID, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@Qty,@UnitID,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@Qty", line.Quantity), ("@UnitID", line.UnitId), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إنشاء مرتجع مخزني كمسودة", data = new { voucherId = id, voucherNo = no } });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> CreateTransferVoucherAsync(HttpContext ctx, Db db, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.TRANSFER", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var no = await Numbering.NextAsync(conn, "TRANSFER", (SqlTransaction)tx);
            var id = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO inventory.TransferVouchers
(TransferVoucherNo, FromLocationID, ToLocationID, TransferDate, TransferStatus, Notes, CreatedByUserID)
OUTPUT INSERTED.TransferVoucherID
VALUES (@No, @FromLocationID, @ToLocationID, SYSDATETIME(), N'DRAFT', @Notes, @UserID);",
                ("@No", no), ("@FromLocationID", input.InventoryLocationId), ("@ToLocationID", input.ToInventoryLocationId), ("@Notes", input.Notes), ("@UserID", UserId(ctx)));
            foreach (var line in input.Items) await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.TransferVoucherItems (TransferVoucherID, InventoryItemID, InventoryBatchID, Quantity, UnitID, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@Qty,@UnitID,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@Qty", line.Quantity), ("@UnitID", line.UnitId), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إنشاء تحويل بين المخازن كمسودة", data = new { voucherId = id, voucherNo = no } });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> CreateAdjustmentVoucherAsync(HttpContext ctx, Db db, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.ADJUST", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var no = await Numbering.NextAsync(conn, "ADJUSTMENT", (SqlTransaction)tx);
            var id = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO inventory.StockAdjustmentVouchers
(AdjustmentVoucherNo, InventoryLocationID, AdjustmentTypeCode, AdjustmentDate, AdjustmentStatus, ReasonText, CreatedByUserID)
OUTPUT INSERTED.StockAdjustmentVoucherID
VALUES (@No, @LocationID, @Type, SYSDATETIME(), N'DRAFT', @Notes, @UserID);",
                ("@No", no), ("@LocationID", input.InventoryLocationId), ("@Type", input.VoucherType ?? "COUNT_DIFF"), ("@Notes", input.Notes), ("@UserID", UserId(ctx)));
            foreach (var line in input.Items) await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.StockAdjustmentVoucherItems (StockAdjustmentVoucherID, InventoryItemID, InventoryBatchID, SystemQty, PhysicalQty, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@SystemQty,@PhysicalQty,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@SystemQty", line.SystemQty), ("@PhysicalQty", line.PhysicalQty), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إنشاء تسوية مخزون كمسودة", data = new { voucherId = id, voucherNo = no } });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> CreateDisposalVoucherAsync(HttpContext ctx, Db db, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.DISPOSAL", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var no = await Numbering.NextAsync(conn, "DISPOSAL", (SqlTransaction)tx);
            var id = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO inventory.DisposalVouchers
(DisposalVoucherNo, InventoryLocationID, DisposalReasonCode, DisposalDate, DisposalStatus, Notes, CreatedByUserID)
OUTPUT INSERTED.DisposalVoucherID
VALUES (@No, @LocationID, @Type, SYSDATETIME(), N'DRAFT', @Notes, @UserID);",
                ("@No", no), ("@LocationID", input.InventoryLocationId), ("@Type", input.VoucherType ?? "EXPIRED"), ("@Notes", input.Notes), ("@UserID", UserId(ctx)));
            foreach (var line in input.Items) await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.DisposalVoucherItems (DisposalVoucherID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@Qty,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@Qty", line.Quantity), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إنشاء إهلاك مخزون كمسودة", data = new { voucherId = id, voucherNo = no } });
        }
        catch { await tx.RollbackAsync(); throw; }
    }


    private static async Task<IResult> GetReturnVoucherDetailsAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var header = await OneAsync(conn, null, @"
SELECT v.*, l.LocationNameAr, s.SupplierNameAr, p.FullNameAr AS PatientName, u.DisplayName AS CreatedByName
FROM inventory.ReturnVouchers v
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
LEFT JOIN inventory.Suppliers s ON s.SupplierID = v.SupplierID
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
LEFT JOIN sec.Users u ON u.UserID = v.CreatedByUserID
WHERE v.ReturnVoucherID = @ID;", ("@ID", id));
        if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند المرتجع غير موجود" });
        var items = await RowsAsync(conn, @"
SELECT i.*, it.ItemCode, it.ItemNameAr, u.UnitNameAr
FROM inventory.ReturnVoucherItems i
INNER JOIN inventory.InventoryItems it ON it.InventoryItemID = i.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
WHERE i.ReturnVoucherID = @ID;", ("@ID", id));
        return Results.Ok(new { success = true, data = new { header, items } });
    }

    private static async Task<IResult> UpdateReturnVoucherAsync(HttpContext ctx, Db db, long id, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.RETURN", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (IsSupplierReturnType(input.VoucherType) && input.SupplierId is not > 0) return Bad("اختر المورد لمرتجع المورد");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT ReturnStatus FROM inventory.ReturnVouchers WHERE ReturnVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند المرتجع غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن تعديل المرتجع إلا إذا كان مسودة");
            if (await ScalarAsync<long?>(conn, (SqlTransaction)tx, "SELECT SourceIssueVoucherID FROM inventory.ReturnVouchers WHERE ReturnVoucherID=@ID", ("@ID", id)) is not null)
                return Bad("هذا المرتجع منشأ من فاتورة صرف ولا تُعدل بنوده. احذفه وأنشئه من جديد من الفاتورة.");

            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE inventory.ReturnVouchers
SET ReturnTypeCode = @Type,
    SupplierID = @SupplierID,
    PatientID = @PatientID,
    DialysisSessionID = @SessionID,
    InventoryLocationID = @LocationID,
    Notes = @Notes
WHERE ReturnVoucherID = @ID AND ReturnStatus = N'DRAFT';",
                ("@Type", input.VoucherType ?? "SUPPLIER"), ("@SupplierID", input.SupplierId), ("@PatientID", input.PatientId), ("@SessionID", input.DialysisSessionId), ("@LocationID", input.InventoryLocationId), ("@Notes", input.Notes), ("@ID", id));

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.ReturnVoucherItems WHERE ReturnVoucherID = @ID;", ("@ID", id));
            foreach (var line in input.Items)
            {
                await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.ReturnVoucherItems (ReturnVoucherID, InventoryItemID, InventoryBatchID, Quantity, UnitID, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@Qty,@UnitID,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@Qty", line.Quantity), ("@UnitID", line.UnitId), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            }

            await AuditWriter.WriteAsync(conn, ctx, "UPDATE_RETURN_VOUCHER", "inventory.ReturnVouchers", id.ToString(), null, "Updated Return #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ تعديلات سند المرتجع بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> DeleteReturnVoucherAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.RETURN", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT ReturnStatus FROM inventory.ReturnVouchers WHERE ReturnVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند المرتجع غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن حذف سند المرتجع لأنه معتمد أو معالج، الحذف متاح للمسودات فقط");

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.ReturnVoucherItems WHERE ReturnVoucherID = @ID;", ("@ID", id));
            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.ReturnVouchers WHERE ReturnVoucherID = @ID AND ReturnStatus = N'DRAFT';", ("@ID", id));

            await AuditWriter.WriteAsync(conn, ctx, "DELETE_RETURN_VOUCHER", "inventory.ReturnVouchers", id.ToString(), null, "Deleted Return #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حذف سند المرتجع بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> GetTransferVoucherDetailsAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var header = await OneAsync(conn, null, @"
SELECT v.*, fl.LocationNameAr AS FromLocationNameAr, tl.LocationNameAr AS ToLocationNameAr, u.DisplayName AS CreatedByName
FROM inventory.TransferVouchers v
LEFT JOIN inventory.InventoryLocations fl ON fl.InventoryLocationID = v.FromLocationID
LEFT JOIN inventory.InventoryLocations tl ON tl.InventoryLocationID = v.ToLocationID
LEFT JOIN sec.Users u ON u.UserID = v.CreatedByUserID
WHERE v.TransferVoucherID = @ID;", ("@ID", id));
        if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند التحويل غير موجود" });
        var items = await RowsAsync(conn, @"
SELECT i.*, it.ItemCode, it.ItemNameAr, u.UnitNameAr
FROM inventory.TransferVoucherItems i
INNER JOIN inventory.InventoryItems it ON it.InventoryItemID = i.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
WHERE i.TransferVoucherID = @ID;", ("@ID", id));
        return Results.Ok(new { success = true, data = new { header, items } });
    }

    private static async Task<IResult> UpdateTransferVoucherAsync(HttpContext ctx, Db db, long id, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.TRANSFER", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT TransferStatus FROM inventory.TransferVouchers WHERE TransferVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند التحويل غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن تعديل سند التحويل إلا إذا كان مسودة");

            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE inventory.TransferVouchers
SET FromLocationID = @FromLocationID,
    ToLocationID = @ToLocationID,
    Notes = @Notes
WHERE TransferVoucherID = @ID AND TransferStatus = N'DRAFT';",
                ("@FromLocationID", input.InventoryLocationId), ("@ToLocationID", input.ToInventoryLocationId), ("@Notes", input.Notes), ("@ID", id));

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.TransferVoucherItems WHERE TransferVoucherID = @ID;", ("@ID", id));
            foreach (var line in input.Items)
            {
                await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.TransferVoucherItems (TransferVoucherID, InventoryItemID, InventoryBatchID, Quantity, UnitID, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@Qty,@UnitID,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@Qty", line.Quantity), ("@UnitID", line.UnitId), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            }

            await AuditWriter.WriteAsync(conn, ctx, "UPDATE_TRANSFER_VOUCHER", "inventory.TransferVouchers", id.ToString(), null, "Updated Transfer #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ تعديلات سند التحويل بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> DeleteTransferVoucherAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.TRANSFER", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT TransferStatus FROM inventory.TransferVouchers WHERE TransferVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند التحويل غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن حذف سند التحويل لأنه معتمد، الحذف متاح للمسودات فقط");

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.TransferVoucherItems WHERE TransferVoucherID = @ID;", ("@ID", id));
            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.TransferVouchers WHERE TransferVoucherID = @ID AND TransferStatus = N'DRAFT';", ("@ID", id));

            await AuditWriter.WriteAsync(conn, ctx, "DELETE_TRANSFER_VOUCHER", "inventory.TransferVouchers", id.ToString(), null, "Deleted Transfer #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حذف سند التحويل بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> GetAdjustmentVoucherDetailsAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var header = await OneAsync(conn, null, @"
SELECT v.*, l.LocationNameAr, u.DisplayName AS CreatedByName
FROM inventory.StockAdjustmentVouchers v
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
LEFT JOIN sec.Users u ON u.UserID = v.CreatedByUserID
WHERE v.StockAdjustmentVoucherID = @ID;", ("@ID", id));
        if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند التسوية غير موجود" });
        var items = await RowsAsync(conn, @"
SELECT i.*, it.ItemCode, it.ItemNameAr
FROM inventory.StockAdjustmentVoucherItems i
INNER JOIN inventory.InventoryItems it ON it.InventoryItemID = i.InventoryItemID
WHERE i.StockAdjustmentVoucherID = @ID;", ("@ID", id));
        return Results.Ok(new { success = true, data = new { header, items } });
    }

    private static async Task<IResult> UpdateAdjustmentVoucherAsync(HttpContext ctx, Db db, long id, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.ADJUST", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT AdjustmentStatus FROM inventory.StockAdjustmentVouchers WHERE StockAdjustmentVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند التسوية غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن تعديل سند التسوية إلا إذا كان مسودة");

            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE inventory.StockAdjustmentVouchers
SET InventoryLocationID = @LocationID,
    AdjustmentTypeCode = @Type,
    ReasonText = @Notes
WHERE StockAdjustmentVoucherID = @ID AND AdjustmentStatus = N'DRAFT';",
                ("@LocationID", input.InventoryLocationId), ("@Type", input.VoucherType ?? "COUNT_DIFF"), ("@Notes", input.Notes), ("@ID", id));

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.StockAdjustmentVoucherItems WHERE StockAdjustmentVoucherID = @ID;", ("@ID", id));
            foreach (var line in input.Items)
            {
                await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.StockAdjustmentVoucherItems (StockAdjustmentVoucherID, InventoryItemID, InventoryBatchID, SystemQty, PhysicalQty, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@SystemQty,@PhysicalQty,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@SystemQty", line.SystemQty), ("@PhysicalQty", line.PhysicalQty), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            }

            await AuditWriter.WriteAsync(conn, ctx, "UPDATE_STOCK_ADJUSTMENT", "inventory.StockAdjustmentVouchers", id.ToString(), null, "Updated Adjustment #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ تعديلات سند التسوية بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> DeleteAdjustmentVoucherAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.ADJUST", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT AdjustmentStatus FROM inventory.StockAdjustmentVouchers WHERE StockAdjustmentVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند التسوية غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن حذف سند التسوية لأنه معتمد، الحذف متاح للمسودات فقط");

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.StockAdjustmentVoucherItems WHERE StockAdjustmentVoucherID = @ID;", ("@ID", id));
            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.StockAdjustmentVouchers WHERE StockAdjustmentVoucherID = @ID AND AdjustmentStatus = N'DRAFT';", ("@ID", id));

            await AuditWriter.WriteAsync(conn, ctx, "DELETE_STOCK_ADJUSTMENT", "inventory.StockAdjustmentVouchers", id.ToString(), null, "Deleted Adjustment #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حذف سند التسوية بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> GetDisposalVoucherDetailsAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var header = await OneAsync(conn, null, @"
SELECT v.*, l.LocationNameAr, u.DisplayName AS CreatedByName
FROM inventory.DisposalVouchers v
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
LEFT JOIN sec.Users u ON u.UserID = v.CreatedByUserID
WHERE v.DisposalVoucherID = @ID;", ("@ID", id));
        if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند الإهلاك غير موجود" });
        var items = await RowsAsync(conn, @"
SELECT i.*, it.ItemCode, it.ItemNameAr
FROM inventory.DisposalVoucherItems i
INNER JOIN inventory.InventoryItems it ON it.InventoryItemID = i.InventoryItemID
WHERE i.DisposalVoucherID = @ID;", ("@ID", id));
        return Results.Ok(new { success = true, data = new { header, items } });
    }

    private static async Task<IResult> UpdateDisposalVoucherAsync(HttpContext ctx, Db db, long id, InventoryVoucherInput input)
    {
        if (!Can(ctx, "INVENTORY.DISPOSAL", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT DisposalStatus FROM inventory.DisposalVouchers WHERE DisposalVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند الإهلاك غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن تعديل سند الإهلاك إلا إذا كان مسودة");

            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE inventory.DisposalVouchers
SET InventoryLocationID = @LocationID,
    DisposalReasonCode = @Type,
    Notes = @Notes
WHERE DisposalVoucherID = @ID AND DisposalStatus = N'DRAFT';",
                ("@LocationID", input.InventoryLocationId), ("@Type", input.VoucherType ?? "EXPIRED"), ("@Notes", input.Notes), ("@ID", id));

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.DisposalVoucherItems WHERE DisposalVoucherID = @ID;", ("@ID", id));
            foreach (var line in input.Items)
            {
                await ExecAsync(conn, (SqlTransaction)tx, "INSERT INTO inventory.DisposalVoucherItems (DisposalVoucherID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, Notes) VALUES (@ID,@ItemID,@BatchID,@Qty,@Cost,@Notes)", ("@ID", id), ("@ItemID", line.InventoryItemId), ("@BatchID", line.InventoryBatchId), ("@Qty", line.Quantity), ("@Cost", line.UnitCost), ("@Notes", line.Notes));
            }

            await AuditWriter.WriteAsync(conn, ctx, "UPDATE_DISPOSAL_VOUCHER", "inventory.DisposalVouchers", id.ToString(), null, "Updated Disposal #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ تعديلات سند الإهلاك بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> DeleteDisposalVoucherAsync(HttpContext ctx, Db db, long id)
    {
        if (!Can(ctx, "INVENTORY.DISPOSAL", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT DisposalStatus FROM inventory.DisposalVouchers WHERE DisposalVoucherID=@ID", ("@ID", id));
            if (status is null) return Results.NotFound(new { success = false, message = "سند الإهلاك غير موجود" });
            if (status != "DRAFT") return Bad("لا يمكن حذف سند الإهلاك لأنه معتمد، الحذف متاح للمسودات فقط");

            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.DisposalVoucherItems WHERE DisposalVoucherID = @ID;", ("@ID", id));
            await ExecAsync(conn, (SqlTransaction)tx, "DELETE FROM inventory.DisposalVouchers WHERE DisposalVoucherID = @ID AND DisposalStatus = N'DRAFT';", ("@ID", id));

            await AuditWriter.WriteAsync(conn, ctx, "DELETE_DISPOSAL_VOUCHER", "inventory.DisposalVouchers", id.ToString(), null, "Deleted Disposal #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حذف سند الإهلاك بنجاح" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> ApproveReturnVoucherAsync(HttpContext ctx, Db db, long id, ApprovalInput input)
    {
        // The pharmacist approves returns into the pharmacy; every other store needs the stores return permission.
        var storesReturn = Can(ctx, "INVENTORY.RETURN", "INVENTORY.MANAGE");
        if (!storesReturn && !ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var header = await OneAsync(conn, (SqlTransaction)tx, "SELECT ReturnStatus, ReturnTypeCode, InventoryLocationID, SupplierID FROM inventory.ReturnVouchers WITH (UPDLOCK, HOLDLOCK) WHERE ReturnVoucherID=@ID", ("@ID", id));
            if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند المرتجع غير موجود" });
            if (Convert.ToString(header["returnStatus"]) == "APPROVED") return Bad("سند المرتجع معتمد مسبقا");
            if (Convert.ToString(header["returnStatus"]) != "DRAFT") return Bad("لا يمكن اعتماد سند مرتجع ملغى");
            var locationId = Convert.ToInt32(header["inventoryLocationID"]);
            if (!storesReturn && locationId != await StockLedger.PharmacyLocationAsync(conn, (SqlTransaction)tx)) return PermissionExtensions.ForbiddenArabic();
            var isSupplierReturn = Convert.ToString(header["returnTypeCode"])?.Equals("SUPPLIER", StringComparison.OrdinalIgnoreCase) == true;
            if (isSupplierReturn && header["supplierID"] is null) return Bad("لا يمكن اعتماد مرتجع مورد بدون مورد. عدّل السند واختر المورد أولًا");
            await StockControlEndpoints.EnsureReturnWithinIssueAsync(conn, (SqlTransaction)tx, id);
            var lines = await RowsAsync(conn, (SqlTransaction)tx, @"
SELECT ReturnVoucherItemID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, Notes
FROM inventory.ReturnVoucherItems
WHERE ReturnVoucherID=@ID;", ("@ID", id));
            if (lines.Count == 0) return Bad("لا توجد أصناف في سند المرتجع");
            await StockLedger.LockAsync(conn, (SqlTransaction)tx, lines.Select(l => (Convert.ToInt32(l["inventoryItemID"]), locationId)));
            foreach (var line in lines)
            {
                var itemId = Convert.ToInt32(line["inventoryItemID"]);
                var chosenBatch = line["inventoryBatchID"] is null ? (long?)null : Convert.ToInt64(line["inventoryBatchID"]);
                var qty = Convert.ToDecimal(line["quantity"]);
                var lineId = Convert.ToInt64(line["returnVoucherItemID"]);
                if (!isSupplierReturn)
                {
                    // Stock coming back in: it goes to the chosen batch, or the item's latest batch in this store.
                    var batchId = chosenBatch ?? await PickBatchAsync(conn, (SqlTransaction)tx, itemId, locationId) ?? await LatestBatchAsync(conn, (SqlTransaction)tx, itemId);
                    if (batchId is null) return Bad($"حدد التشغيلة للصنف «{await StockLedger.ItemNameAsync(conn, (SqlTransaction)tx, itemId)}» لأنه لا توجد له تشغيلة سابقة");
                    var movementIn = await InsertMovementAsync(conn, (SqlTransaction)tx, itemId, batchId.Value, locationId, "RETURN_IN", qty, 0, line["unitCost"], "RETURN_VOUCHER", id, line["notes"], UserId(ctx));
                    await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.ReturnVoucherItems SET InventoryBatchID=@BatchID, StockMovementID=@MovementID WHERE ReturnVoucherItemID=@LineID", ("@BatchID", batchId), ("@MovementID", movementIn), ("@LineID", lineId));
                    continue;
                }
                var takes = await StockLedger.TakeAsync(conn, (SqlTransaction)tx, itemId, locationId, chosenBatch, qty);
                for (var i = 0; i < takes.Count; i++)
                {
                    var take = takes[i];
                    var takeLineId = i == 0 ? lineId : await StockLedger.CopyLineAsync(conn, (SqlTransaction)tx, "inventory.ReturnVoucherItems", "ReturnVoucherItemID", lineId, "Quantity", take.Quantity, take.BatchId);
                    var movementId = await InsertMovementAsync(conn, (SqlTransaction)tx, itemId, take.BatchId, locationId, "RETURN_TO_SUPPLIER", 0, take.Quantity, line["unitCost"] ?? take.UnitCost, "RETURN_VOUCHER", id, line["notes"], UserId(ctx));
                    await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.ReturnVoucherItems SET InventoryBatchID=@BatchID, Quantity=@Qty, StockMovementID=@MovementID WHERE ReturnVoucherItemID=@LineID", ("@BatchID", take.BatchId), ("@Qty", take.Quantity), ("@MovementID", movementId), ("@LineID", takeLineId));
                }
            }
            await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.ReturnVouchers SET ReturnStatus=N'APPROVED', ApprovedByUserID=@UserID, ApprovedAt=SYSDATETIME() WHERE ReturnVoucherID=@ID", ("@UserID", UserId(ctx)), ("@ID", id));
            await AuditWriter.WriteAsync(conn, ctx, "APPROVE_RETURN_VOUCHER", "inventory.ReturnVouchers", id.ToString(), null, input.Notes, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد المرتجع وتحديث حركة المخزون" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> ApproveTransferVoucherAsync(HttpContext ctx, Db db, long id, ApprovalInput input)
    {
        if (!Can(ctx, "INVENTORY.TRANSFER", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var header = await OneAsync(conn, (SqlTransaction)tx, "SELECT TransferStatus, FromLocationID, ToLocationID FROM inventory.TransferVouchers WITH (UPDLOCK, HOLDLOCK) WHERE TransferVoucherID=@ID", ("@ID", id));
            if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند التحويل غير موجود" });
            if (Convert.ToString(header["transferStatus"]) == "APPROVED") return Bad("سند التحويل معتمد مسبقا");
            if (Convert.ToString(header["transferStatus"]) != "DRAFT") return Bad("لا يمكن اعتماد سند تحويل ملغى");
            var from = Convert.ToInt32(header["fromLocationID"]);
            var to = Convert.ToInt32(header["toLocationID"]);
            var lines = await RowsAsync(conn, (SqlTransaction)tx, "SELECT TransferVoucherItemID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, Notes FROM inventory.TransferVoucherItems WHERE TransferVoucherID=@ID", ("@ID", id));
            if (from == to) return Bad("لا يمكن التحويل إلى نفس المخزن");
            if (lines.Count == 0) return Bad("لا توجد أصناف في سند التحويل");
            await StockLedger.LockAsync(conn, (SqlTransaction)tx, lines.SelectMany(l => new[] { (Convert.ToInt32(l["inventoryItemID"]), from), (Convert.ToInt32(l["inventoryItemID"]), to) }));
            foreach (var line in lines)
            {
                var itemId = Convert.ToInt32(line["inventoryItemID"]);
                var chosenBatch = line["inventoryBatchID"] is null ? (long?)null : Convert.ToInt64(line["inventoryBatchID"]);
                var qty = Convert.ToDecimal(line["quantity"]);
                var lineId = Convert.ToInt64(line["transferVoucherItemID"]);
                // The same batches move: what leaves the source arrives in the destination with its expiry.
                var takes = await StockLedger.TakeAsync(conn, (SqlTransaction)tx, itemId, from, chosenBatch, qty);
                for (var i = 0; i < takes.Count; i++)
                {
                    var take = takes[i];
                    var takeLineId = i == 0 ? lineId : await StockLedger.CopyLineAsync(conn, (SqlTransaction)tx, "inventory.TransferVoucherItems", "TransferVoucherItemID", lineId, "Quantity", take.Quantity, take.BatchId);
                    var cost = line["unitCost"] ?? take.UnitCost;
                    var outMove = await InsertMovementAsync(conn, (SqlTransaction)tx, itemId, take.BatchId, from, "TRANSFER_OUT", 0, take.Quantity, cost, "TRANSFER_VOUCHER", id, line["notes"], UserId(ctx));
                    var inMove = await InsertMovementAsync(conn, (SqlTransaction)tx, itemId, take.BatchId, to, "TRANSFER_IN", take.Quantity, 0, cost, "TRANSFER_VOUCHER", id, line["notes"], UserId(ctx));
                    await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.TransferVoucherItems SET InventoryBatchID=@BatchID, Quantity=@Qty, OutStockMovementID=@OutMove, InStockMovementID=@InMove WHERE TransferVoucherItemID=@LineID", ("@BatchID", take.BatchId), ("@Qty", take.Quantity), ("@OutMove", outMove), ("@InMove", inMove), ("@LineID", takeLineId));
                }
            }
            await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.TransferVouchers SET TransferStatus=N'APPROVED', ApprovedByUserID=@UserID, ApprovedAt=SYSDATETIME() WHERE TransferVoucherID=@ID", ("@UserID", UserId(ctx)), ("@ID", id));
            await AuditWriter.WriteAsync(conn, ctx, "APPROVE_TRANSFER_VOUCHER", "inventory.TransferVouchers", id.ToString(), null, input.Notes, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد التحويل بين المخازن وتحديث الرصيد" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> ApproveAdjustmentVoucherAsync(HttpContext ctx, Db db, long id, ApprovalInput input)
    {
        if (!Can(ctx, "INVENTORY.ADJUST", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var header = await OneAsync(conn, (SqlTransaction)tx, "SELECT AdjustmentStatus, InventoryLocationID FROM inventory.StockAdjustmentVouchers WITH (UPDLOCK, HOLDLOCK) WHERE StockAdjustmentVoucherID=@ID", ("@ID", id));
            if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند التسوية غير موجود" });
            if (Convert.ToString(header["adjustmentStatus"]) == "APPROVED") return Bad("سند التسوية معتمد مسبقا");
            if (Convert.ToString(header["adjustmentStatus"]) != "DRAFT") return Bad("لا يمكن اعتماد سند تسوية ملغى");
            var locationId = Convert.ToInt32(header["inventoryLocationID"]);
            var lines = await RowsAsync(conn, (SqlTransaction)tx, "SELECT StockAdjustmentVoucherItemID, InventoryItemID, InventoryBatchID, DifferenceQty, UnitCost, Notes FROM inventory.StockAdjustmentVoucherItems WHERE StockAdjustmentVoucherID=@ID", ("@ID", id));
            await StockLedger.LockAsync(conn, (SqlTransaction)tx, lines.Select(l => (Convert.ToInt32(l["inventoryItemID"]), locationId)));
            foreach (var line in lines)
            {
                var itemId = Convert.ToInt32(line["inventoryItemID"]);
                var qty = Convert.ToDecimal(line["differenceQty"]);
                if (qty == 0) continue;
                var batchId = line["inventoryBatchID"] is null ? await PickBatchAsync(conn, (SqlTransaction)tx, itemId, locationId) : Convert.ToInt64(line["inventoryBatchID"]);
                if (batchId is null) return Bad($"لا توجد تشغيلة متاحة للصنف {itemId}");
                if (qty < 0 && await AvailableStockAsync(conn, (SqlTransaction)tx, itemId, locationId, batchId.Value) < Math.Abs(qty)) return Bad($"رصيد غير كاف للتسوية للصنف {itemId}");
                var movementId = await InsertMovementAsync(conn, (SqlTransaction)tx, itemId, batchId.Value, locationId, "ADJUSTMENT", qty > 0 ? qty : 0, qty < 0 ? Math.Abs(qty) : 0, line["unitCost"], "STOCK_ADJUSTMENT", id, line["notes"], UserId(ctx));
                await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.StockAdjustmentVoucherItems SET StockMovementID=@MovementID WHERE StockAdjustmentVoucherItemID=@LineID", ("@MovementID", movementId), ("@LineID", line["stockAdjustmentVoucherItemID"]));
            }
            await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.StockAdjustmentVouchers SET AdjustmentStatus=N'APPROVED', ApprovedByUserID=@UserID, ApprovedAt=SYSDATETIME() WHERE StockAdjustmentVoucherID=@ID", ("@UserID", UserId(ctx)), ("@ID", id));
            await AuditWriter.WriteAsync(conn, ctx, "APPROVE_STOCK_ADJUSTMENT", "inventory.StockAdjustmentVouchers", id.ToString(), null, input.Notes, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد تسوية المخزون وتسجيل الفروقات" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> ApproveDisposalVoucherAsync(HttpContext ctx, Db db, long id, ApprovalInput input)
    {
        if (!Can(ctx, "INVENTORY.DISPOSAL", "INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var header = await OneAsync(conn, (SqlTransaction)tx, "SELECT DisposalStatus, InventoryLocationID FROM inventory.DisposalVouchers WITH (UPDLOCK, HOLDLOCK) WHERE DisposalVoucherID=@ID", ("@ID", id));
            if (header.Count == 0) return Results.NotFound(new { success = false, message = "سند الإهلاك غير موجود" });
            if (Convert.ToString(header["disposalStatus"]) == "APPROVED") return Bad("سند الإهلاك معتمد مسبقا");
            if (Convert.ToString(header["disposalStatus"]) != "DRAFT") return Bad("لا يمكن اعتماد سند إهلاك ملغى");
            var locationId = Convert.ToInt32(header["inventoryLocationID"]);
            var lines = await RowsAsync(conn, (SqlTransaction)tx, "SELECT DisposalVoucherItemID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, Notes FROM inventory.DisposalVoucherItems WHERE DisposalVoucherID=@ID", ("@ID", id));
            if (lines.Count == 0) return Bad("لا توجد أصناف في سند الإهلاك");
            await StockLedger.LockAsync(conn, (SqlTransaction)tx, lines.Select(l => (Convert.ToInt32(l["inventoryItemID"]), locationId)));
            foreach (var line in lines)
            {
                var itemId = Convert.ToInt32(line["inventoryItemID"]);
                // Disposal is usually of expired stock, so the batch must be named; without one, the oldest batch with a balance.
                var batchId = line["inventoryBatchID"] is null ? await OldestBatchWithStockAsync(conn, (SqlTransaction)tx, itemId, locationId) : Convert.ToInt64(line["inventoryBatchID"]);
                var qty = Convert.ToDecimal(line["quantity"]);
                if (batchId is null) return Bad($"لا توجد تشغيلة برصيد للصنف «{await StockLedger.ItemNameAsync(conn, (SqlTransaction)tx, itemId)}»");
                if (await AvailableStockAsync(conn, (SqlTransaction)tx, itemId, locationId, batchId.Value) < qty) return Bad($"رصيد التشغيلة غير كاف لإهلاك الصنف «{await StockLedger.ItemNameAsync(conn, (SqlTransaction)tx, itemId)}»");
                var movementId = await InsertMovementAsync(conn, (SqlTransaction)tx, itemId, batchId.Value, locationId, "DISPOSAL", 0, qty, line["unitCost"], "DISPOSAL_VOUCHER", id, line["notes"], UserId(ctx));
                await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.DisposalVoucherItems SET StockMovementID=@MovementID WHERE DisposalVoucherItemID=@LineID", ("@MovementID", movementId), ("@LineID", line["disposalVoucherItemID"]));
            }
            await ExecAsync(conn, (SqlTransaction)tx, "UPDATE inventory.DisposalVouchers SET DisposalStatus=N'APPROVED', ApprovedByUserID=@UserID, ApprovedAt=SYSDATETIME() WHERE DisposalVoucherID=@ID", ("@UserID", UserId(ctx)), ("@ID", id));
            await AuditWriter.WriteAsync(conn, ctx, "APPROVE_DISPOSAL_VOUCHER", "inventory.DisposalVouchers", id.ToString(), null, input.Notes, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد الإهلاك وخصم الرصيد" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> GetMonthlyPrescriptionsAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "PHARMACY.MONTHLY_PRESCRIPTION", "PHARMACY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = await RowsAsync(conn, @"
SELECT TOP 150 mp.MonthlyMedicationPrescriptionID, mp.PrescriptionNo, p.FullNameAr AS PatientName, p.MedicalRecordNo,
       mp.PrescriptionYear, mp.PrescriptionMonth, doc.FullNameAr AS DoctorName, mp.PrescriptionStatus, mp.ApprovedAt, mp.ConvertedToBagID, mp.CreatedAt
FROM pharmacy.MonthlyMedicationPrescriptions mp
LEFT JOIN core.Patients p ON p.PatientID=mp.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=mp.PrescribedByDoctorID
ORDER BY mp.CreatedAt DESC;");
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> SaveMonthlyPrescriptionAsync(HttpContext ctx, Db db, MonthlyPrescriptionInput input)
    {
        if (!Can(ctx, "PHARMACY.MONTHLY_PRESCRIPTION", "PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var rxErrors = new List<string>();
        if (input.PatientId <= 0) rxErrors.Add("اختر المريض.");
        if (input.Month is < 1 or > 12 || input.Year < 2000) rxErrors.Add("حدد شهر وسنة الوصفة.");
        if (input.DoctorStaffId is not > 0) rxErrors.Add("حدد الطبيب الواصف.");
        var rxLines = input.Items ?? [];
        if (rxLines.Count == 0) rxErrors.Add("أضف دواء واحدا على الأقل.");
        for (var i = 0; i < rxLines.Count; i++)
        {
            if (rxLines[i].InventoryItemId is not > 0 && rxLines[i].MedicationId is not > 0) rxErrors.Add($"السطر {i + 1}: اختر الدواء.");
            if (rxLines[i].Quantity <= 0) rxErrors.Add($"السطر {i + 1}: الكمية يجب أن تكون أكبر من صفر.");
        }
        if (rxErrors.Count > 0) return Bad(string.Join(Environment.NewLine, rxErrors));
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var exists = await ScalarAsync<int>(conn, (SqlTransaction)tx, "SELECT COUNT(*) FROM pharmacy.MonthlyMedicationPrescriptions WHERE PatientID=@PatientID AND PrescriptionYear=@Year AND PrescriptionMonth=@Month AND PrescriptionStatus<>N'CANCELLED'", ("@PatientID", input.PatientId), ("@Year", input.Year), ("@Month", input.Month));
            if (exists > 0) return Bad("توجد وصفة شهرية لنفس المريض والشهر");
            var no = await Numbering.NextAsync(conn, "MONTHLY_RX", (SqlTransaction)tx);
            var id = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO pharmacy.MonthlyMedicationPrescriptions
(PrescriptionNo, PatientID, PrescriptionYear, PrescriptionMonth, PrescribedByDoctorID, PrescriptionDate, PrescriptionStatus, Notes, CreatedByUserID)
OUTPUT INSERTED.MonthlyMedicationPrescriptionID
VALUES (@No, @PatientID, @Year, @Month, @DoctorID, CONVERT(date, GETDATE()), N'DRAFT', @Notes, @UserID);",
                ("@No", no), ("@PatientID", input.PatientId), ("@Year", input.Year), ("@Month", input.Month), ("@DoctorID", input.DoctorStaffId), ("@Notes", input.Notes), ("@UserID", UserId(ctx)));
            foreach (var line in input.Items)
            {
                await ExecAsync(conn, (SqlTransaction)tx, @"
INSERT INTO pharmacy.MonthlyMedicationPrescriptionItems
(MonthlyMedicationPrescriptionID, InventoryItemID, MedicationID, DoseText, FrequencyText, Quantity, UnitID, Instructions)
VALUES (@ID, @ItemID, @MedicationID, @Dose, @Frequency, @Qty, @UnitID, @Notes);",
                    ("@ID", id), ("@ItemID", line.InventoryItemId), ("@MedicationID", line.MedicationId), ("@Dose", line.DoseText), ("@Frequency", line.FrequencyText), ("@Qty", line.Quantity), ("@UnitID", line.UnitId), ("@Notes", line.Notes));
            }
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إنشاء الوصفة الشهرية كمسودة", data = new { prescriptionId = id, prescriptionNo = no } });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> ApprovePrescriptionToBagAsync(HttpContext ctx, Db db, long id, ApprovalInput input)
    {
        if (!Can(ctx, "PHARMACY.MONTHLY_PRESCRIPTION", "PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var rx = await OneAsync(conn, (SqlTransaction)tx, @"
SELECT mp.PatientID, mp.PrescriptionYear, mp.PrescriptionMonth, mp.PrescribedByDoctorID, mp.PrescriptionStatus, mp.ConvertedToBagID
FROM pharmacy.MonthlyMedicationPrescriptions mp
WHERE mp.MonthlyMedicationPrescriptionID=@ID;", ("@ID", id));
            if (rx.Count == 0) return Results.NotFound(new { success = false, message = "الوصفة الشهرية غير موجودة" });
            if (rx["convertedToBagID"] is not null) return Bad("تم تحويل هذه الوصفة إلى شنطة مسبقا");
            var patientId = Convert.ToInt32(rx["patientID"]);
            var year = Convert.ToInt16(rx["prescriptionYear"]);
            var month = Convert.ToByte(rx["prescriptionMonth"]);
            var duplicate = await ScalarAsync<int>(conn, (SqlTransaction)tx, @"
SELECT COUNT(*) FROM pharmacy.MonthlyMedicationBags
WHERE PatientID=@PatientID AND BagYear=@Year AND BagMonth=@Month AND CancelledAt IS NULL;", ("@PatientID", patientId), ("@Year", year), ("@Month", month));
            if (duplicate > 0) return Bad("توجد شنطة دواء لنفس المريض والشهر");
            var bagNo = await Numbering.NextAsync(conn, "MED_BAG", (SqlTransaction)tx);
            var pickupDate = new DateTime(year, month, 1);
            var bagId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO pharmacy.MonthlyMedicationBags
(BagNo, PatientID, BagYear, BagMonth, MedicationBagStatusID, PrescribedByStaffID, ApprovedByStaffID, ApprovedAt,
 ExpectedPickupDate, CurrentDispenseDate, NextPickupDate, Notes, CreatedByUserID)
OUTPUT INSERTED.MedicationBagID
VALUES (@BagNo, @PatientID, @Year, @Month, 1, @DoctorID, @DoctorID, SYSDATETIME(),
        @PickupDate, @PickupDate, DATEADD(month, 1, @PickupDate), @Notes, @UserID);",
                ("@BagNo", bagNo), ("@PatientID", patientId), ("@Year", year), ("@Month", month), ("@DoctorID", rx["prescribedByDoctorID"]), ("@PickupDate", pickupDate), ("@Notes", input.Notes), ("@UserID", UserId(ctx)));
            await ExecAsync(conn, (SqlTransaction)tx, @"
INSERT INTO pharmacy.MonthlyMedicationBagItems
(MedicationBagID, InventoryItemID, MedicationID, DoseText, FrequencyText, Quantity, UnitID, UnitCost, Notes)
SELECT @BagID, InventoryItemID, MedicationID, DoseText, FrequencyText, Quantity, UnitID,
       ISNULL((SELECT TOP 1 LastPurchasePrice FROM inventory.InventoryItems i WHERE i.InventoryItemID = pi.InventoryItemID), 0),
       pi.Instructions
FROM pharmacy.MonthlyMedicationPrescriptionItems pi
WHERE pi.MonthlyMedicationPrescriptionID=@PrescriptionID;",
                ("@BagID", bagId), ("@PrescriptionID", id));
            await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE pharmacy.MonthlyMedicationPrescriptions
SET PrescriptionStatus=N'APPROVED', ApprovedByDoctorID=@DoctorID, ApprovedAt=SYSDATETIME(), ConvertedToBagID=@BagID
WHERE MonthlyMedicationPrescriptionID=@ID;
UPDATE pharmacy.MonthlyMedicationBags
SET BagTotalCost=(SELECT SUM(ISNULL(LineTotal, Quantity*ISNULL(UnitCost,0))) FROM pharmacy.MonthlyMedicationBagItems WHERE MedicationBagID=@BagID)
WHERE MedicationBagID=@BagID;", ("@DoctorID", rx["prescribedByDoctorID"]), ("@BagID", bagId), ("@ID", id));
            await AuditWriter.WriteAsync(conn, ctx, "APPROVE_MONTHLY_RX_TO_BAG", "pharmacy.MonthlyMedicationPrescriptions", id.ToString(), null, bagNo, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد الوصفة وتحويلها إلى شنطة دواء", data = new { medicationBagId = bagId, bagNo } });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> GetLabQueueAsync(HttpContext ctx, Db db, string? status, bool? criticalOnly)
    {
        if (!Can(ctx, "LAB.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            queue = await RowsAsync(conn, @"
SELECT TOP 200 lo.LabOrderID, lo.LabOrderNo, lo.OrderedAt, lo.OrderStatus, lo.PriorityCode, p.FullNameAr AS PatientName, p.MedicalRecordNo,
       ds.SessionNo, doc.FullNameAr AS OrderedBy, COUNT(lot.LabOrderTestID) AS TestCount,
       MAX(CASE WHEN lr.IsCritical=1 THEN 1 ELSE 0 END) AS HasCritical
FROM lab.LabOrders lo
INNER JOIN core.Patients p ON p.PatientID=lo.PatientID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=lo.DialysisSessionID
LEFT JOIN core.Staff doc ON doc.StaffID=lo.OrderedByStaffID
LEFT JOIN lab.LabOrderTests lot ON lot.LabOrderID=lo.LabOrderID
LEFT JOIN lab.LabResults lr ON lr.LabOrderTestID=lot.LabOrderTestID
WHERE (@Status IS NULL OR lo.OrderStatus=@Status)
GROUP BY lo.LabOrderID, lo.LabOrderNo, lo.OrderedAt, lo.OrderStatus, lo.PriorityCode, p.FullNameAr, p.MedicalRecordNo, ds.SessionNo, doc.FullNameAr
HAVING (@CriticalOnly IS NULL OR MAX(CASE WHEN lr.IsCritical=1 THEN 1 ELSE 0 END)=1)
ORDER BY lo.OrderedAt DESC;", ("@Status", Clean(status)), ("@CriticalOnly", criticalOnly == true ? 1 : null)),
            critical = await RowsAsync(conn, @"
SELECT TOP 100 n.LabCriticalNotificationID, n.NotificationStatus, n.NotificationText, n.CreatedAt, p.FullNameAr, p.MedicalRecordNo, doc.FullNameAr AS DoctorName
FROM lab.LabCriticalNotifications n
LEFT JOIN core.Patients p ON p.PatientID=n.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=n.DoctorStaffID
ORDER BY n.CreatedAt DESC;")
        };
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> UpdateLabSampleAsync(HttpContext ctx, Db db, long orderId, LabSampleInput input)
    {
        if (!Can(ctx, "LAB.SAMPLE.MANAGE", "LAB.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var status = input.Action?.ToUpperInvariant() switch
        {
            "COLLECT" => "SAMPLE_COLLECTED",
            "RECEIVE" => "PROCESSING",
            "REJECT" => "REJECTED",
            _ => "LAB_PENDING"
        };
        await ExecAsync(conn, null, @"
UPDATE lab.LabOrders
SET OrderStatus=@Status,
    SampleCollectedAt=CASE WHEN @Action=N'COLLECT' THEN SYSDATETIME() ELSE SampleCollectedAt END,
    ReceivedByLabAt=CASE WHEN @Action=N'RECEIVE' THEN SYSDATETIME() ELSE ReceivedByLabAt END,
    ClinicalNotes=CONCAT(ISNULL(ClinicalNotes,N''), CASE WHEN @Notes IS NULL THEN N'' ELSE CHAR(10)+@Notes END)
WHERE LabOrderID=@ID;", ("@Status", status), ("@Action", input.Action?.ToUpperInvariant()), ("@Notes", input.Notes), ("@ID", orderId));
        // The sample cycle belongs to the order, not to one result, so it goes to the general audit log.
        await AuditWriter.WriteAsync(conn, ctx, "LAB_SAMPLE_" + (input.Action?.ToUpperInvariant() ?? "PENDING"), "lab.LabOrders", orderId.ToString(), null, status + (input.Notes is null ? "" : ": " + input.Notes));
        return Results.Ok(new { success = true, message = "تم تحديث دورة العينة في المختبر" });
    }

    private static async Task<IResult> AcknowledgeCriticalLabAsync(HttpContext ctx, Db db, long notificationId, ApprovalInput input)
    {
        // The treating doctor is the one who should confirm they have seen a critical result.
        if (!Can(ctx, "LAB.RESULT.APPROVE", "LAB.MANAGE", "DOCTOR.WORKSPACE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var affected = await ExecAsync(conn, null, "UPDATE lab.LabCriticalNotifications SET NotificationStatus=N'ACKNOWLEDGED', AcknowledgedByUserID=@UserID, AcknowledgedAt=SYSDATETIME() WHERE LabCriticalNotificationID=@ID AND NotificationStatus=N'OPEN'", ("@UserID", UserId(ctx)), ("@ID", notificationId));
        if (affected == 0) return Bad("التنبيه غير موجود أو تمت مراجعته مسبقًا");
        await AuditWriter.WriteAsync(conn, ctx, "LAB_CRITICAL_ACK", "lab.LabCriticalNotifications", notificationId.ToString(), "OPEN", input.Notes ?? "تمت المراجعة");
        return Results.Ok(new { success = true, message = "تمت مراجعة التنبيه الحرج" });
    }

    private static async Task<IResult> GetInfectionRegistryAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "INFECTION.VIEW", "INFECTION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            active = await RowsAsync(conn, @"
SELECT h.PatientInfectionHistoryID, p.PatientID, p.FullNameAr, p.MedicalRecordNo, it.InfectionNameAr,
       COALESCE(h.TestDate, h.EffectiveFrom, CONVERT(date, h.RecordedAt)) AS StatusDate,
       h.SourceType, h.LabOrderID, h.LabResultID, h.ResultText, h.Notes
FROM infection.PatientInfectionHistory h
INNER JOIN core.Patients p ON p.PatientID=h.PatientID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID=h.InfectionTypeID
WHERE h.EffectiveTo IS NULL
ORDER BY COALESCE(h.TestDate, h.EffectiveFrom, CONVERT(date, h.RecordedAt)) DESC;"),
            approvals = await RowsAsync(conn, @"
SELECT TOP 100 a.InfectionStatusChangeApprovalID, p.FullNameAr, p.MedicalRecordNo, oldIt.InfectionNameAr AS OldInfection, newIt.InfectionNameAr AS NewInfection,
       a.SourceType, a.ChangeReason, a.ApprovalStatus, a.RequestedAt, a.ApprovedAt
FROM infection.InfectionStatusChangeApprovals a
LEFT JOIN core.Patients p ON p.PatientID=a.PatientID
LEFT JOIN ref.InfectionTypes oldIt ON oldIt.InfectionTypeID=a.OldInfectionTypeID
LEFT JOIN ref.InfectionTypes newIt ON newIt.InfectionTypeID=a.NewInfectionTypeID
ORDER BY a.RequestedAt DESC;")
        };
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> RequestInfectionChangeAsync(HttpContext ctx, Db db, InfectionChangeInput input)
    {
        if (!Can(ctx, "INFECTION.MANAGE", "INFECTION.APPROVAL")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var old = await ScalarAsync<int?>(conn, null, "SELECT CurrentInfectionTypeID FROM core.Patients WHERE PatientID=@PatientID", ("@PatientID", input.PatientId));
        var id = await ScalarAsync<long>(conn, null, @"
INSERT INTO infection.InfectionStatusChangeApprovals
(PatientID, OldInfectionTypeID, NewInfectionTypeID, SourceType, SourceRecordID, ChangeReason, ApprovalStatus, RequestedByUserID)
OUTPUT INSERTED.InfectionStatusChangeApprovalID
VALUES (@PatientID, @Old, @New, @SourceType, @SourceRecordID, @Reason, N'PENDING', @UserID);",
            ("@PatientID", input.PatientId), ("@Old", old), ("@New", input.NewInfectionTypeId), ("@SourceType", input.SourceType ?? "MANUAL"), ("@SourceRecordID", input.SourceRecordId), ("@Reason", input.ReasonText), ("@UserID", UserId(ctx)));
        return Results.Ok(new { success = true, message = "تم إنشاء طلب تغيير حالة العدوى بانتظار الاعتماد", data = new { requestId = id } });
    }

    private static async Task<IResult> ApproveInfectionChangeAsync(HttpContext ctx, Db db, long requestId, ApprovalInput input)
    {
        if (!Can(ctx, "INFECTION.APPROVAL", "INFECTION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var req = await OneAsync(conn, (SqlTransaction)tx, "SELECT PatientID, NewInfectionTypeID, SourceType, SourceRecordID, ChangeReason FROM infection.InfectionStatusChangeApprovals WHERE InfectionStatusChangeApprovalID=@ID", ("@ID", requestId));
            if (req.Count == 0) return Results.NotFound(new { success = false, message = "طلب الاعتماد غير موجود" });
            await ExecAsync(conn, (SqlTransaction)tx, "UPDATE infection.PatientInfectionHistory SET EffectiveTo=CONVERT(date, GETDATE()) WHERE PatientID=@PatientID AND EffectiveTo IS NULL", ("@PatientID", req["patientID"]));
            await ExecAsync(conn, (SqlTransaction)tx, @"
INSERT INTO infection.PatientInfectionHistory
(PatientID, InfectionTypeID, TestDate, ResultText, EffectiveFrom, SourceType, SourceRecordID, LabResultID, Notes, CreatedByUserID)
VALUES (@PatientID, @InfectionTypeID, CONVERT(date, GETDATE()), N'Positive/Manual', CONVERT(date, GETDATE()), @SourceType, @SourceRecordID, @SourceRecordID, @Notes, @UserID);",
                ("@PatientID", req["patientID"]), ("@InfectionTypeID", req["newInfectionTypeID"]), ("@SourceType", req["sourceType"]), ("@SourceRecordID", req["sourceRecordID"]), ("@Notes", req["changeReason"]), ("@UserID", UserId(ctx)));
            await ExecAsync(conn, (SqlTransaction)tx, "UPDATE core.Patients SET CurrentInfectionTypeID=@InfectionTypeID, UpdatedAt=SYSDATETIME(), UpdatedByUserID=@UserID WHERE PatientID=@PatientID", ("@InfectionTypeID", req["newInfectionTypeID"]), ("@UserID", UserId(ctx)), ("@PatientID", req["patientID"]));
            await ExecAsync(conn, (SqlTransaction)tx, "UPDATE infection.InfectionStatusChangeApprovals SET ApprovalStatus=N'APPROVED', ApprovedByStaffID=@UserID, ApprovedAt=SYSDATETIME(), ApprovalNotes=@Notes WHERE InfectionStatusChangeApprovalID=@ID", ("@UserID", UserId(ctx)), ("@Notes", input.Notes), ("@ID", requestId));
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد تغيير حالة العدوى وتحديث ملف المريض" });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    internal static async Task RecalculateSessionCostCoreAsync(SqlConnection conn, SqlTransaction tx, long sessionId)
    {
        var session = await OneAsync(conn, tx, @"
SELECT ds.DialysisSessionID, ds.PatientID, ds.ResponsibleDoctorID, ds.TreatmentGroupID, ds.MachineID, ds.SessionDate
FROM dialysis.DialysisSessions ds
WHERE ds.DialysisSessionID=@ID;", ("@ID", sessionId));
        if (session.Count == 0) return;

        var medicationCost = await ScalarAsync<decimal>(conn, tx, @"
SELECT ISNULL(SUM(ii.Quantity*ISNULL(ii.UnitCost,0)),0)
FROM inventory.IssueVoucherItems ii
INNER JOIN inventory.IssueVouchers v ON v.IssueVoucherID=ii.IssueVoucherID
WHERE v.DialysisSessionID=@ID AND v.IssueStatus=N'APPROVED';", ("@ID", sessionId));
        var labCost = await ScalarAsync<decimal>(conn, tx, @"
SELECT ISNULL(COUNT(*)*5,0)
FROM lab.LabOrderTests lot
INNER JOIN lab.LabOrders lo ON lo.LabOrderID=lot.LabOrderID
WHERE lo.DialysisSessionID=@ID;", ("@ID", sessionId));
        var machineCost = await ScalarAsync<decimal>(conn, tx, "SELECT ISNULL(MAX(UnitCost),0) FROM costing.OperatingCostRates WHERE IsActive=1 AND CostScope IN (N'MACHINE', N'MACHINE_HOUR')", Array.Empty<(string, object?)>());
        var operatingCost = await ScalarAsync<decimal>(conn, tx, "SELECT ISNULL(MAX(UnitCost),0) FROM costing.OperatingCostRates WHERE IsActive=1 AND CostScope IN (N'SESSION', N'OVERHEAD')", Array.Empty<(string, object?)>());
        var total = medicationCost + labCost + machineCost + operatingCost;

        await ExecAsync(conn, tx, @"
DELETE FROM costing.SessionCostBreakdown WHERE DialysisSessionID=@ID;
INSERT INTO costing.SessionCostBreakdown
(DialysisSessionID, PatientID, DoctorStaffID, TreatmentGroupID, MachineID, SessionDate, MedicationCost, ConsumableCost, LabCost, MachineCost, OperatingCost)
VALUES (@ID, @PatientID, @DoctorID, @GroupID, @MachineID, @Date, @MedicationCost, 0, @LabCost, @MachineCost, @OperatingCost);
UPDATE dialysis.DialysisSessions
SET InventoryCost=@MedicationCost,
    LabCost=@LabCost,
    MachineCost=@MachineCost,
    TotalSessionCost=@TotalCost
WHERE DialysisSessionID=@ID;",
            ("@ID", sessionId), ("@PatientID", session["patientID"]), ("@DoctorID", session["responsibleDoctorID"]), ("@GroupID", session["treatmentGroupID"]), ("@MachineID", session["machineID"]), ("@Date", session["sessionDate"]),
            ("@MedicationCost", medicationCost), ("@LabCost", labCost), ("@MachineCost", machineCost), ("@OperatingCost", operatingCost), ("@TotalCost", total));
    }

    private static async Task<IResult> RecalculateSessionCostAsync(HttpContext ctx, Db db, long sessionId)
    {
        if (!Can(ctx, "COSTING.MANAGE", "COSTING.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var session = await OneAsync(conn, (SqlTransaction)tx, @"
SELECT ds.DialysisSessionID, ds.PatientID, ds.ResponsibleDoctorID, ds.TreatmentGroupID, ds.MachineID, ds.SessionDate
FROM dialysis.DialysisSessions ds WHERE ds.DialysisSessionID=@ID;", ("@ID", sessionId));
            if (session.Count == 0) return Results.NotFound(new { success = false, message = "الجلسة غير موجودة" });
            var medicationCost = await ScalarAsync<decimal>(conn, (SqlTransaction)tx, "SELECT ISNULL(SUM(ii.Quantity*ISNULL(ii.UnitCost,0)),0) FROM inventory.IssueVoucherItems ii INNER JOIN inventory.IssueVouchers v ON v.IssueVoucherID=ii.IssueVoucherID WHERE v.DialysisSessionID=@ID AND v.IssueStatus=N'APPROVED'", ("@ID", sessionId));
            var labCost = await ScalarAsync<decimal>(conn, (SqlTransaction)tx, "SELECT ISNULL(COUNT(*)*5,0) FROM lab.LabOrderTests lot INNER JOIN lab.LabOrders lo ON lo.LabOrderID=lot.LabOrderID WHERE lo.DialysisSessionID=@ID", ("@ID", sessionId));
            var machineCost = await ScalarAsync<decimal>(conn, (SqlTransaction)tx, "SELECT ISNULL(MAX(UnitCost),0) FROM costing.OperatingCostRates WHERE IsActive=1 AND CostScope IN (N'MACHINE', N'MACHINE_HOUR')", Array.Empty<(string, object?)>());
            var operatingCost = await ScalarAsync<decimal>(conn, (SqlTransaction)tx, "SELECT ISNULL(MAX(UnitCost),0) FROM costing.OperatingCostRates WHERE IsActive=1 AND CostScope IN (N'SESSION', N'OVERHEAD')", Array.Empty<(string, object?)>());
            var total = medicationCost + labCost + machineCost + operatingCost;
            await ExecAsync(conn, (SqlTransaction)tx, @"
DELETE FROM costing.SessionCostBreakdown WHERE DialysisSessionID=@ID;
INSERT INTO costing.SessionCostBreakdown
(DialysisSessionID, PatientID, DoctorStaffID, TreatmentGroupID, MachineID, SessionDate, MedicationCost, ConsumableCost, LabCost, MachineCost, OperatingCost)
VALUES (@ID, @PatientID, @DoctorID, @GroupID, @MachineID, @Date, @MedicationCost, 0, @LabCost, @MachineCost, @OperatingCost);
UPDATE dialysis.DialysisSessions SET InventoryCost=@MedicationCost, LabCost=@LabCost, MachineCost=@MachineCost, TotalSessionCost=@TotalCost WHERE DialysisSessionID=@ID;",
                ("@ID", sessionId), ("@PatientID", session["patientID"]), ("@DoctorID", session["responsibleDoctorID"]), ("@GroupID", session["treatmentGroupID"]), ("@MachineID", session["machineID"]), ("@Date", session["sessionDate"]),
                ("@MedicationCost", medicationCost), ("@LabCost", labCost), ("@MachineCost", machineCost), ("@OperatingCost", operatingCost), ("@TotalCost", total));
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم احتساب تكلفة الجلسة", data = new { medicationCost, labCost, machineCost, operatingCost, totalCost = total } });
        }
        catch { await tx.RollbackAsync(); throw; }
    }

    private static async Task<IResult> GetCostingDashboardAsync(HttpContext ctx, Db db, DateOnly? from, DateOnly? to)
    {
        if (!Can(ctx, "COSTING.VIEW", "REPORT.EXECUTIVE")) return PermissionExtensions.ForbiddenArabic();
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddMonths(-1))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            byPatient = await RowsAsync(conn, @"
SELECT TOP 50 p.MedicalRecordNo, p.FullNameAr, SUM(c.TotalCost) AS TotalCost, COUNT(*) AS SessionCount
FROM costing.SessionCostBreakdown c
INNER JOIN core.Patients p ON p.PatientID=c.PatientID
WHERE c.SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
GROUP BY p.MedicalRecordNo, p.FullNameAr
ORDER BY TotalCost DESC;", ("@From", fromDate), ("@To", toDate)),
            byDoctor = await RowsAsync(conn, @"
SELECT TOP 50 doc.FullNameAr AS DoctorName, SUM(c.TotalCost) AS TotalCost, COUNT(*) AS SessionCount
FROM costing.SessionCostBreakdown c
LEFT JOIN core.Staff doc ON doc.StaffID=c.DoctorStaffID
WHERE c.SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
GROUP BY doc.FullNameAr
ORDER BY TotalCost DESC;", ("@From", fromDate), ("@To", toDate)),
            byMachine = await RowsAsync(conn, @"
SELECT TOP 50 m.MachineCode, m.MachineName, SUM(c.TotalCost) AS TotalCost, COUNT(*) AS SessionCount
FROM costing.SessionCostBreakdown c
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=c.MachineID
WHERE c.SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
GROUP BY m.MachineCode, m.MachineName
ORDER BY TotalCost DESC;", ("@From", fromDate), ("@To", toDate)),
            monthly = await RowsAsync(conn, "SELECT TOP 24 * FROM reporting.vw_ExecutiveMonthlyKpis ORDER BY KpiYear DESC, KpiMonth DESC")
        };
        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> GetReportCatalogAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "REPORT.EXECUTIVE", "REPORT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new { success = true, data = await RowsAsync(conn, "SELECT * FROM reporting.ReportCatalog WHERE IsActive=1 ORDER BY ModuleCode, ReportNameAr") });
    }

    private static async Task<IResult> RunReportAsync(HttpContext ctx, Db db, ReportRunInput input)
    {
        if (!Can(ctx, "REPORT.EXECUTIVE", "REPORT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var id = await ScalarAsync<long>(conn, null, @"
INSERT INTO reporting.ReportRunHistory
(ReportCode, FilterJson, OutputFormat, PrintedByUserID, PrintedAt)
OUTPUT INSERTED.ReportRunHistoryID
VALUES (@Code, @Params, @Format, @UserID, SYSDATETIME());",
            ("@Code", input.ReportCode), ("@UserID", UserId(ctx)), ("@Params", input.ParametersJson), ("@Format", input.OutputFormat ?? "PDF"));
        return Results.Ok(new { success = true, message = "تم تسجيل تشغيل التقرير في سجل التقارير", data = new { reportRunId = id } });
    }

    private static async Task<IResult> GetOfficialReportAsync(HttpContext ctx, Db db, string reportCode, DateOnly? from, DateOnly? to, int? doctorId, int? patientId)
    {
        if (!Can(ctx, "REPORT.EXECUTIVE", "REPORT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var report = FindReport(reportCode);
        if (report is null) return Results.NotFound(new { success = false, message = "التقرير غير معروف" });
        if (!CanSeeReport(ctx, report.Value)) return PermissionExtensions.ForbiddenArabic();
        if (from.HasValue && to.HasValue && from > to) return Bad("تاريخ البداية بعد تاريخ النهاية");
        if (report.Value.NeedsPatient && patientId is not > 0) return Bad("اختر المريض لهذا التقرير");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await LoadReportRowsAsync(conn, report.Value.Code, from, to, ReportDoctorScope(ctx, doctorId), patientId);
        await AuditWriter.WriteAsync(conn, ctx, "PRINT_OFFICIAL_REPORT", "reporting.ReportCatalog", report.Value.Code, null, $"Rows={rows.Count};From={from};To={to}");
        var title = report.Value.NameAr;
        if (report.Value.NeedsPatient)
        {
            var who = await ScalarAsync<string?>(conn, null, "SELECT FullNameAr + N' - ' + MedicalRecordNo FROM core.Patients WHERE PatientID=@ID", ("@ID", patientId));
            if (!string.IsNullOrWhiteSpace(who)) title += " — " + who;
        }
        return Results.Content(BuildOfficialReportHtml(title, rows, report.Value.UsesPeriod ? from : null, report.Value.UsesPeriod ? to : null), "text/html; charset=utf-8", Encoding.UTF8);
    }

    private static async Task<IResult> ExportReportAsync(HttpContext ctx, Db db, string reportCode, DateOnly? from, DateOnly? to, string? format, int? doctorId, int? patientId)
    {
        if (!Can(ctx, "REPORT.EXECUTIVE", "REPORT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var report = FindReport(reportCode);
        if (report is null) return Results.NotFound(new { success = false, message = "التقرير غير معروف" });
        if (!CanSeeReport(ctx, report.Value)) return PermissionExtensions.ForbiddenArabic();
        if (from.HasValue && to.HasValue && from > to) return Bad("تاريخ البداية بعد تاريخ النهاية");
        if (report.Value.NeedsPatient && patientId is not > 0) return Bad("اختر المريض لهذا التقرير");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await LoadReportRowsAsync(conn, report.Value.Code, from, to, ReportDoctorScope(ctx, doctorId), patientId);
        var asCsv = string.Equals(format, "CSV", StringComparison.OrdinalIgnoreCase);
        await AuditWriter.WriteAsync(conn, ctx, "EXPORT_REPORT", "reporting.ReportCatalog", reportCode, null, $"Rows={rows.Count};Format={(asCsv ? "CSV" : "XLSX")}");
        var stamp = DateTime.Now.ToString("yyyyMMdd-HHmm");
        if (asCsv)
        {
            var csv = Encoding.UTF8.GetPreamble().Concat(Encoding.UTF8.GetBytes(BuildCsv(rows))).ToArray();
            return Results.File(csv, "text/csv", $"{reportCode}-{stamp}.csv");
        }

        // Excel: Arabic headers, internal ids left out, real numbers and dates.
        var title = report.Value.NameAr;
        if (report.Value.NeedsPatient)
        {
            var who = await ScalarAsync<string?>(conn, null, "SELECT FullNameAr + N' - ' + MedicalRecordNo FROM core.Patients WHERE PatientID=@ID", ("@ID", patientId));
            if (!string.IsNullOrWhiteSpace(who)) title += " — " + who;
        }
        var columns = ReportLabels.VisibleColumns(rows.FirstOrDefault()?.Keys ?? Enumerable.Empty<string>())
            .Select(k => new XlsxWriter.Column(k, ReportLabels.Column(k))).ToList();
        var period = report.Value.UsesPeriod
            ? $"الفترة: {(from ?? DateOnly.FromDateTime(DateTime.Today.AddDays(-30))):yyyy-MM-dd} إلى {(to ?? DateOnly.FromDateTime(DateTime.Today)):yyyy-MM-dd} · "
            : "";
        var subtitle = $"{period}عدد السجلات: {rows.Count} · تاريخ الاستخراج: {DateTime.Now:yyyy-MM-dd HH:mm}";
        var xlsx = XlsxWriter.Build(title, subtitle, columns, rows);
        return Results.File(xlsx, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", $"{reportCode}-{stamp}.xlsx");
    }

    private static async Task<IResult> SearchAuditAsync(HttpContext ctx, Db db, string? user, string? action, DateOnly? from, DateOnly? to)
    {
        if (!Can(ctx, "AUDIT.VIEW", "USER.ACTIVITY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddDays(-7))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await RowsAsync(conn, @"
SELECT TOP 300 a.AuditLogID, u.LoginName, a.ActionName, a.EntityName, a.EntityID, a.PatientFileNo, a.VoucherNo, a.IPAddress, a.WorkstationName, a.ReasonText, a.IsSensitive, a.CreatedAt
FROM audit.AuditLogs a
LEFT JOIN sec.Users u ON u.UserID=a.UserID
WHERE a.CreatedAt BETWEEN @From AND @To
  AND (@User IS NULL OR u.LoginName LIKE @UserLike)
  AND (@Action IS NULL OR a.ActionName LIKE @ActionLike OR a.OperationType LIKE @ActionLike)
ORDER BY a.CreatedAt DESC;", ("@From", fromDate), ("@To", toDate), ("@User", Clean(user)), ("@UserLike", Like(user)), ("@Action", Clean(action)), ("@ActionLike", Like(action)));
        return Results.Ok(new { success = true, data = rows });
    }

    private static async Task<IResult> GetSystemHealthAsync(HttpContext ctx, Db db)
    {
        if (!Can(ctx, "SYSTEM.HEALTH")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var data = new
        {
            health = await RowsAsync(conn, "SELECT TOP 50 * FROM ops.SystemHealthChecks ORDER BY CheckedAt DESC"),
            backups = await RowsAsync(conn, "SELECT TOP 50 * FROM ops.BackupRuns ORDER BY StartedAt DESC"),
            slowQueries = await RowsAsync(conn, "SELECT TOP 50 * FROM ops.SlowQueryLogs ORDER BY LoggedAt DESC"),
            dr = await RowsAsync(conn, "SELECT TOP 20 * FROM ops.DisasterRecoveryPlans ORDER BY DisasterRecoveryPlanID DESC")
        };
        return Results.Ok(new { success = true, data });
    }

    // The official reports. Permissions: any one opens it. Clinical reports are open to anyone with report access;
    // cost, stock, bags and machines need their module's permission. The flags tell the screen which inputs to show.
    private readonly record struct OfficialReport(string Code, string NameAr, string[] Permissions, bool UsesPeriod = true, bool UsesDoctor = false, bool NeedsPatient = false);

    private static readonly string[] ClinicalReportPermissions = { "REPORT.VIEW", "REPORT.EXECUTIVE", "DOCTOR.WORKSPACE" };

    private static readonly OfficialReport[] OfficialReports =
    {
        new("DAILY_SESSIONS", "تقرير الجلسات اليومية", ClinicalReportPermissions),
        new("ABSENCE", "تقرير الغياب", ClinicalReportPermissions),
        new("LAB_CRITICAL", "تقرير المختبر والنتائج الحرجة", ClinicalReportPermissions),
        new("PATIENT_LAB_HISTORY", "السجل التراكمي لتحاليل المريض", ClinicalReportPermissions, NeedsPatient: true),
        new("LAB_COMPLIANCE", "الالتزام بالتحاليل الدورية (المتأخرة حتى اليوم)", ClinicalReportPermissions, UsesPeriod: false, UsesDoctor: true),
        new("DIALYSIS_ADEQUACY", "كفاءة الغسيل URR و Kt/V", ClinicalReportPermissions, UsesDoctor: true),
        new("LAB_QUALITY", "مؤشرات الجودة المخبرية (نسبة المرضى ضمن الهدف)", ClinicalReportPermissions, UsesDoctor: true),
        new("LAB_WORKLOAD", "عمل المختبر وزمن إصدار النتائج", new[] { "LAB.VIEW", "REPORT.EXECUTIVE" }),
        new("INFECTION", "تقرير مكافحة العدوى", ClinicalReportPermissions),
        new("PATIENTS_BY_CITY", "توزيع المرضى حسب المدن", ClinicalReportPermissions, UsesPeriod: false),
        new("PATIENTS_BY_DOCTOR", "المرضى حسب الطبيب المسؤول", ClinicalReportPermissions, UsesPeriod: false, UsesDoctor: true),
        new("DEATHS", "تقرير الوفيات", ClinicalReportPermissions),
        new("TRANSFERS", "تقرير التحويلات", ClinicalReportPermissions),
        new("COSTING", "تقرير التكلفة", new[] { "COSTING.VIEW", "REPORT.EXECUTIVE" }),
        new("INVENTORY", "تقرير المخزون", new[] { "INVENTORY.REPORTS", "REPORT.EXECUTIVE" }, UsesPeriod: false),
        new("BAGS", "تقرير شنط الأدوية", new[] { "PHARMACY.VIEW", "REPORT.EXECUTIVE" }),
        new("MACHINE_USAGE", "تقرير استخدام الأجهزة", new[] { "MACHINE.VIEW", "DEVICE.VIEW", "REPORT.EXECUTIVE" }),
        new("EXECUTIVE", "التقرير التنفيذي الشهري", new[] { "REPORT.EXECUTIVE" }, UsesPeriod: false),
        // Lists (كشوفات) for printing: staff, patients, lab, services, dispensed items, machines, prescriptions.
        new("STAFF_LIST", "كشف الموظفين", new[] { "STAFF.VIEW", "REPORT.EXECUTIVE" }, UsesPeriod: false),
        new("PATIENTS_LIST", "كشف المرضى", ClinicalReportPermissions, UsesPeriod: false, UsesDoctor: true),
        new("LAB_RESULTS_LIST", "كشف التحاليل المنجزة للمرضى", ClinicalReportPermissions, UsesDoctor: true),
        new("LAB_TESTS_SUMMARY", "كشف إحصائي بالتحاليل المنجزة حسب التحليل", new[] { "LAB.VIEW", "REPORT.VIEW", "REPORT.EXECUTIVE" }),
        new("SERVICES_PROVIDED", "كشف الخدمات المقدمة للمرضى", ClinicalReportPermissions, UsesDoctor: true),
        new("DISPENSED_ITEMS", "كشف الأدوية والمستهلكات المصروفة للمرضى", new[] { "PHARMACY.VIEW", "INVENTORY.REPORTS", "REPORT.EXECUTIVE" }),
        new("DISPENSED_ITEMS_SUMMARY", "إجمالي الأدوية والمستهلكات المصروفة حسب الصنف", new[] { "PHARMACY.VIEW", "INVENTORY.REPORTS", "REPORT.EXECUTIVE" }),
        new("E_PRESCRIPTIONS", "كشف الوصفات الإلكترونية", new[] { "PHARMACY.VIEW", "PHARMACY.DISPENSE", "REPORT.EXECUTIVE" }),
        new("MACHINE_SESSIONS", "عدد جلسات الغسيل لكل جهاز", new[] { "MACHINE.VIEW", "DEVICE.VIEW", "REPORT.EXECUTIVE" }),
        new("MACHINE_MAINTENANCE", "سجل صيانة أجهزة الغسيل", new[] { "MACHINE.VIEW", "DEVICE.VIEW", "MACHINE.MAINTENANCE", "REPORT.EXECUTIVE" }),
        // The dialysis schedule over a period (computed from the treatment groups' days, with attendance for past days).
        new("PATIENT_SCHEDULE", "جدول المرضى حسب الأيام", ClinicalReportPermissions, UsesDoctor: true),
        new("DOCTOR_SCHEDULE", "جدول الأطباء: مرضى كل طبيب في كل يوم", ClinicalReportPermissions, UsesDoctor: true),
    };

    // Older names (and the codes stored in reporting.ReportCatalog) mapped to the codes above.
    private static readonly Dictionary<string, string> ReportAliases = new(StringComparer.OrdinalIgnoreCase)
    {
        ["SESSIONS_DAILY"] = "DAILY_SESSIONS",
        ["SESSION_ABSENCE"] = "ABSENCE",
        ["ABSENCE_REPORT"] = "ABSENCE",
        ["STOCK"] = "INVENTORY",
        ["INVENTORY_STOCK"] = "INVENTORY",
        ["COST"] = "COSTING",
        ["COST_EXECUTIVE"] = "COSTING",
        ["LAB"] = "LAB_CRITICAL",
        ["INFECTION_MONTHLY"] = "INFECTION",
        ["MEDICATION_BAGS"] = "BAGS",
    };

    private static OfficialReport? FindReport(string code)
    {
        var canonical = ReportAliases.TryGetValue(code, out var alias) ? alias : code.ToUpperInvariant();
        foreach (var report in OfficialReports)
            if (report.Code == canonical) return report;
        return null;
    }

    // A doctor without "view all patients" sees only their own patients in doctor-based reports.
    private static int? ReportDoctorScope(HttpContext ctx, int? requestedDoctorId)
    {
        var limited = ctx.User.IsInRole("DOCTOR") && !ctx.User.HasPermission("PATIENT.VIEW.ALL") && !ctx.User.IsInRole("ADMIN") && !ctx.User.IsInRole("MANAGEMENT");
        if (limited) return StaffId(ctx) > 0 ? StaffId(ctx) : -1;
        return requestedDoctorId is > 0 ? requestedDoctorId : null;
    }

    private static bool CanSeeReport(HttpContext ctx, OfficialReport report) => Can(ctx, report.Permissions);

    private static IResult GetAvailableReportsAsync(HttpContext ctx)
    {
        var reports = OfficialReports.Where((r) => CanSeeReport(ctx, r))
            .Select((r) => new { code = r.Code, nameAr = r.NameAr, usesPeriod = r.UsesPeriod, usesDoctor = r.UsesDoctor, needsPatient = r.NeedsPatient });
        return Results.Ok(new { success = true, data = reports });
    }

    // Pre/post urea pairs (same session, or same order) with URR and Kt/V. Used by the adequacy and quality reports.
    // Session length defaults to 4 hours when start/end times are missing or implausible.
    internal const string UreaPairsCte = @"
WITH urea AS (
    SELECT r.LabResultID, r.PatientID, r.DialysisSessionID, r.LabOrderID, r.ResultDate, r.NumericValue, lt.TestCode
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    WHERE lt.TestCode IN (N'BLOOD_UREA', N'POST_UREA') AND r.NumericValue > 0
),
pairs AS (
    SELECT pre.PatientID, pre.ResultDate, pre.NumericValue AS PreUrea, post.NumericValue AS PostUrea,
           (pre.NumericValue - post.NumericValue) * 100.0 / pre.NumericValue AS Urr,
           CASE WHEN ds.PostWeight_Kg > 0 AND (post.NumericValue / pre.NumericValue) - 0.008 * calc.Hours > 0
                THEN -LOG((post.NumericValue / pre.NumericValue) - 0.008 * calc.Hours)
                     + (4 - 3.5 * (post.NumericValue / pre.NumericValue)) * ISNULL(ds.CalculatedUF_L, 0) / ds.PostWeight_Kg
           END AS KtV
    FROM urea pre
    INNER JOIN urea post ON post.TestCode = N'POST_UREA' AND post.PatientID = pre.PatientID
       AND ((pre.DialysisSessionID IS NOT NULL AND post.DialysisSessionID = pre.DialysisSessionID)
            OR (pre.DialysisSessionID IS NULL AND post.LabOrderID = pre.LabOrderID))
    LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = COALESCE(pre.DialysisSessionID, post.DialysisSessionID)
    CROSS APPLY (SELECT CASE WHEN DATEDIFF(minute, ds.ActualStartTime, ds.ActualEndTime) BETWEEN 60 AND 600
                             THEN DATEDIFF(minute, ds.ActualStartTime, ds.ActualEndTime) / 60.0 ELSE 4.0 END AS Hours) calc
    WHERE pre.TestCode = N'BLOOD_UREA'
)";

    private static List<Dictionary<string, object?>> PatientScheduleRows(List<Dictionary<string, object?>> rows) =>
        rows.Select(r => new Dictionary<string, object?>
        {
            ["التاريخ"] = r.GetValueOrDefault("scheduleDate"),
            ["اليوم"] = r.GetValueOrDefault("dayName"),
            ["الوردية"] = r.GetValueOrDefault("shiftNameAr"),
            ["الوقت"] = r.GetValueOrDefault("startTime"),
            ["المجموعة"] = r.GetValueOrDefault("groupNameAr"),
            ["رقم الملف"] = r.GetValueOrDefault("medicalRecordNo"),
            ["المريض"] = r.GetValueOrDefault("patientName"),
            ["الطبيب"] = r.GetValueOrDefault("doctorName"),
            ["الحالة"] = r.GetValueOrDefault("statusName"),
            ["ملاحظة"] = Equals(r.GetValueOrDefault("isExtra"), true) ? "جلسة خارج أيام المجموعة" : r.GetValueOrDefault("absenceReason"),
        }).ToList();

    private static List<Dictionary<string, object?>> DoctorScheduleRows(List<Dictionary<string, object?>> rows) =>
        rows.GroupBy(r => (Doctor: Convert.ToString(r.GetValueOrDefault("doctorName")) ?? "", Date: Convert.ToString(r.GetValueOrDefault("scheduleDate")) ?? ""))
            .OrderBy(g => g.Key.Doctor).ThenBy(g => g.Key.Date)
            .Select(g =>
            {
                var codes = g.Select(r => Convert.ToString(r.GetValueOrDefault("statusCode")) ?? "").ToList();
                return new Dictionary<string, object?>
                {
                    ["الطبيب"] = g.Key.Doctor,
                    ["التاريخ"] = g.Key.Date,
                    ["اليوم"] = g.First().GetValueOrDefault("dayName"),
                    ["عدد المرضى"] = g.Count(),
                    ["حضروا"] = codes.Count(c => c is "PRESENT" or "COMPLETED"),
                    ["غابوا"] = codes.Count(c => c.StartsWith("ABSENT", StringComparison.Ordinal)),
                    ["المرضى"] = string.Join("، ", g.Select(r => r.GetValueOrDefault("patientName"))),
                };
            }).ToList();

    private static async Task<List<Dictionary<string, object?>>> LoadReportRowsAsync(SqlConnection conn, string reportCode, DateOnly? from, DateOnly? to, int? doctorId = null, int? patientId = null)
    {
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddDays(-30))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        var code = reportCode.ToUpperInvariant();
        return code switch
        {
            "DAILY_SESSIONS" => await RowsAsync(conn, "SELECT * FROM reporting.vw_DailySessions WHERE SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To) ORDER BY SessionDate DESC", ("@From", fromDate), ("@To", toDate)),
            "ABSENCE" => await RowsAsync(conn, @"
SELECT ab.AbsenceDate, p.MedicalRecordNo, p.FullNameAr,
       CASE ab.AbsenceCode WHEN N'ABSENT_EXCUSED' THEN N'بعذر' ELSE N'بدون عذر' END AS AbsenceType,
       ab.AbsenceReason, tg.GroupNameAr, doc.FullNameAr AS DoctorName
FROM (" + ReportingSql.Absences + @") ab
INNER JOIN core.Patients p ON p.PatientID=ab.PatientID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=ab.TreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID=ab.DoctorStaffID
WHERE ab.AbsenceDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
ORDER BY ab.AbsenceDate DESC, p.FullNameAr", ("@From", fromDate), ("@To", toDate)),
            // Responsible doctor = supervising doctor of the patient's treatment group, else the one on the patient file
            // (the same rule as the patient list). Active and on-treatment files only.
            "PATIENTS_BY_DOCTOR" => await RowsAsync(conn, @"
SELECT COALESCE(doc.FullNameAr, N'بدون طبيب') AS DoctorName, p.MedicalRecordNo, p.FullNameAr,
       tg.GroupNameAr, tg.ScheduledDays, ps.StatusNameAr AS PatientStatus, it.InfectionNameAr, p.MobileNo
FROM core.Patients p
INNER JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
WHERE p.PatientStatusID NOT IN (2, 3, 4)
  AND (@DoctorID IS NULL OR doc.StaffID = @DoctorID)
ORDER BY CASE WHEN doc.FullNameAr IS NULL THEN 1 ELSE 0 END, doc.FullNameAr, tg.GroupNameAr, p.FullNameAr", ("@DoctorID", doctorId)),
            "PATIENTS_BY_CITY" => await RowsAsync(conn, @"
SELECT COALESCE(c.CityNameAr, NULLIF(p.CityName, N''), N'غير محدد') AS CityName, COUNT(*) AS PatientCount,
       SUM(CASE WHEN p.CurrentInfectionTypeID <> 1 THEN 1 ELSE 0 END) AS InfectionPositive
FROM core.Patients p
LEFT JOIN ref.Cities c ON c.CityID=p.CityID
WHERE p.PatientStatusID NOT IN (2, 3, 4)
GROUP BY COALESCE(c.CityNameAr, NULLIF(p.CityName, N''), N'غير محدد')
ORDER BY PatientCount DESC"),
            "MACHINE_USAGE" => await RowsAsync(conn, @"
SELECT m.MachineCode, m.MachineName, COUNT(u.MachineUsageLogID) AS UsageCount,
       SUM(COALESCE(u.DurationMinutes, DATEDIFF(minute, u.UsedAt, u.ReleasedAt))) AS TotalMinutes,
       SUM(CASE WHEN u.ReleasedAt IS NULL THEN 1 ELSE 0 END) AS NotReleased
FROM dialysis.DialysisMachines m
LEFT JOIN dialysis.MachineUsageLogs u ON u.MachineID=m.MachineID AND u.UsedAt BETWEEN @From AND @To
GROUP BY m.MachineCode, m.MachineName
ORDER BY UsageCount DESC, m.MachineCode", ("@From", fromDate), ("@To", toDate)),
            "INVENTORY" => await RowsAsync(conn, "SELECT TOP 1000 * FROM inventory.vw_CurrentStock ORDER BY IsExpired DESC, IsLowStock DESC, ItemNameAr"),
            "COSTING" => await RowsAsync(conn, @"SELECT p.MedicalRecordNo, p.FullNameAr, SUM(c.TotalCost) AS TotalCost, COUNT(*) AS SessionCount FROM costing.SessionCostBreakdown c INNER JOIN core.Patients p ON p.PatientID=c.PatientID WHERE c.SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To) GROUP BY p.MedicalRecordNo, p.FullNameAr ORDER BY TotalCost DESC", ("@From", fromDate), ("@To", toDate)),
            "LAB_CRITICAL" => await RowsAsync(conn, @"SELECT lr.ResultDate, p.MedicalRecordNo, p.FullNameAr, lt.TestNameAr, lr.NumericValue, lr.TextValue, lr.IsCritical, lr.IsAbnormal FROM lab.LabResults lr INNER JOIN core.Patients p ON p.PatientID=lr.PatientID LEFT JOIN ref.LabTests lt ON lt.LabTestID=lr.LabTestID WHERE lr.ResultDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To) AND (lr.IsCritical=1 OR lr.IsAbnormal=1) ORDER BY lr.ResultDate DESC", ("@From", fromDate), ("@To", toDate)),
            // 1. One patient's results over the period, grouped by test (newest first), with range and flag.
            "PATIENT_LAB_HISTORY" => await RowsAsync(conn, @"
SELECT c.CategoryNameAr AS [المجموعة], lt.TestNameAr AS [التحليل], r.ResultDate AS [التاريخ],
       COALESCE(CONVERT(NVARCHAR(40), CAST(r.NumericValue AS DECIMAL(18,2))), r.TextValue) AS [النتيجة],
       u.UnitCode AS [الوحدة],
       CASE WHEN lt.NormalLow IS NULL AND lt.NormalHigh IS NULL THEN N''
            ELSE ISNULL(CONVERT(NVARCHAR(20), CAST(lt.NormalLow AS DECIMAL(18,2))), N'') + N' - ' + ISNULL(CONVERT(NVARCHAR(20), CAST(lt.NormalHigh AS DECIMAL(18,2))), N'') END AS [المدى الطبيعي],
       CASE WHEN r.IsCritical = 1 THEN N'حرج' WHEN r.IsAbnormal = 1 THEN N'غير طبيعي' ELSE N'طبيعي' END AS [التقييم]
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
LEFT JOIN ref.LabTestCategories c ON c.LabTestCategoryID = lt.LabTestCategoryID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = lt.UnitID
INNER JOIN core.Patients p ON p.PatientID = r.PatientID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
WHERE r.PatientID = @PatientID
  AND r.ResultDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To)
  AND (@DoctorID IS NULL OR COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID) = @DoctorID)
ORDER BY ISNULL(c.SortOrder, 99), lt.SortOrder, lt.TestNameAr, r.ResultDate DESC", ("@PatientID", patientId), ("@From", fromDate), ("@To", toDate), ("@DoctorID", doctorId)),

            // 2. Active patients missing a periodic test as of today (monthly 30 days, quarterly 90, half-yearly 180).
            "LAB_COMPLIANCE" => await RowsAsync(conn, @"
WITH schedule AS (
    SELECT TestCode, Days, Frequency FROM (VALUES
        (N'HB', 30, N'شهري'), (N'POTASSIUM', 30, N'شهري'), (N'CALCIUM', 30, N'شهري'), (N'PHOSPHORUS', 30, N'شهري'),
        (N'BLOOD_UREA', 30, N'شهري'), (N'POST_UREA', 30, N'شهري'),
        (N'ALBUMIN', 90, N'ربع سنوي'), (N'FERRITIN', 90, N'ربع سنوي'), (N'PTH', 90, N'ربع سنوي'), (N'ALP', 90, N'ربع سنوي'),
        (N'HBV', 180, N'نصف سنوي'), (N'HCV', 180, N'نصف سنوي'), (N'HIV', 180, N'نصف سنوي')
    ) v(TestCode, Days, Frequency)
),
patients AS (
    SELECT p.PatientID, p.MedicalRecordNo, p.FullNameAr, doc.FullNameAr AS DoctorName
    FROM core.Patients p
    LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
    LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
    WHERE p.PatientStatusID IN (1, 5, 6)
      AND (@DoctorID IS NULL OR doc.StaffID = @DoctorID)
),
overdue AS (
    SELECT pt.PatientID, s.Frequency, lt.TestNameAr
    FROM patients pt
    CROSS JOIN schedule s
    INNER JOIN ref.LabTests lt ON lt.TestCode = s.TestCode AND lt.IsActive = 1
    WHERE NOT EXISTS (
        SELECT 1 FROM lab.LabResults r
        WHERE r.PatientID = pt.PatientID AND r.LabTestID = lt.LabTestID
          AND r.ResultDate > DATEADD(day, -s.Days, CONVERT(date, GETDATE())))
)
SELECT pt.DoctorName AS [الطبيب], pt.MedicalRecordNo AS [رقم الملف], pt.FullNameAr AS [المريض],
       STUFF((SELECT N'، ' + o.TestNameAr FROM overdue o WHERE o.PatientID = pt.PatientID AND o.Frequency = N'شهري' FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 2, N'') AS [متأخر شهري],
       STUFF((SELECT N'، ' + o.TestNameAr FROM overdue o WHERE o.PatientID = pt.PatientID AND o.Frequency = N'ربع سنوي' FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 2, N'') AS [متأخر ربع سنوي],
       STUFF((SELECT N'، ' + o.TestNameAr FROM overdue o WHERE o.PatientID = pt.PatientID AND o.Frequency = N'نصف سنوي' FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 2, N'') AS [متأخر نصف سنوي],
       (SELECT COUNT(*) FROM overdue o WHERE o.PatientID = pt.PatientID) AS [عدد المتأخر]
FROM patients pt
WHERE EXISTS (SELECT 1 FROM overdue o WHERE o.PatientID = pt.PatientID)
ORDER BY pt.DoctorName, [عدد المتأخر] DESC, pt.FullNameAr", ("@DoctorID", doctorId)),

            // 3. Dialysis adequacy from pre/post urea of the same session (or the same order).
            //    URR = (pre - post) / pre.  Kt/V by Daugirdas II: -ln(R - 0.008 t) + (4 - 3.5 R) x UF / W.
            //    Target: URR >= 65% and Kt/V >= 1.2 (when Kt/V can be calculated).
            "DIALYSIS_ADEQUACY" => await RowsAsync(conn, UreaPairsCte + @"
SELECT pr.ResultDate AS [التاريخ], p.MedicalRecordNo AS [رقم الملف], p.FullNameAr AS [المريض], doc.FullNameAr AS [الطبيب],
       pr.PreUrea AS [يوريا قبل], pr.PostUrea AS [يوريا بعد],
       CAST(ROUND(pr.Urr, 1) AS DECIMAL(6,1)) AS [URR %],
       CAST(ROUND(pr.KtV, 2) AS DECIMAL(6,2)) AS [Kt/V],
       CASE WHEN pr.Urr >= 65 AND (pr.KtV IS NULL OR pr.KtV >= 1.2) THEN N'ضمن الهدف' ELSE N'دون الهدف' END AS [التقييم]
FROM pairs pr
INNER JOIN core.Patients p ON p.PatientID = pr.PatientID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
WHERE pr.ResultDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To)
  AND (@DoctorID IS NULL OR doc.StaffID = @DoctorID)
ORDER BY pr.ResultDate DESC, p.FullNameAr", ("@From", fromDate), ("@To", toDate), ("@DoctorID", doctorId)),

            // 4. Share of patients within the usual dialysis targets, using each patient's latest value in the period.
            "LAB_QUALITY" => await RowsAsync(conn, UreaPairsCte + @",
targets AS (
    SELECT * FROM (VALUES
        (1, N'HB',         N'الهيموغلوبين',  N'10 - 12 g/dL',          CAST(10 AS DECIMAL(18,4)),  CAST(12 AS DECIMAL(18,4))),
        (2, N'POTASSIUM',  N'البوتاسيوم',    N'3.5 - 5.5 mmol/L',      3.5,  5.5),
        (3, N'CALCIUM',    N'الكالسيوم',     N'8.4 - 10.2 mg/dL',      8.4,  10.2),
        (4, N'PHOSPHORUS', N'الفوسفور',      N'3.5 - 5.5 mg/dL',       3.5,  5.5),
        (5, N'PTH',        N'PTH',           N'130 - 585 pg/mL',       130,  585),
        (6, N'ALBUMIN',    N'الألبومين',     N'3.5 g/dL أو أكثر',      3.5,  NULL),
        (7, N'FERRITIN',   N'الفيريتين',     N'200 - 800 ng/mL',       200,  800)
    ) v(SortNo, TestCode, NameAr, TargetText, LowTarget, HighTarget)
),
scoped AS (
    SELECT p.PatientID
    FROM core.Patients p
    LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
    WHERE @DoctorID IS NULL OR COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID) = @DoctorID
),
latest AS (
    SELECT r.PatientID, lt.TestCode, r.NumericValue,
           ROW_NUMBER() OVER (PARTITION BY r.PatientID, lt.TestCode ORDER BY r.ResultDate DESC, r.LabResultID DESC) AS rn
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    INNER JOIN scoped sc ON sc.PatientID = r.PatientID
    WHERE r.NumericValue IS NOT NULL AND r.ResultDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To)
),
latestUrr AS (
    SELECT pr.PatientID, pr.Urr, ROW_NUMBER() OVER (PARTITION BY pr.PatientID ORDER BY pr.ResultDate DESC) AS rn
    FROM pairs pr INNER JOIN scoped sc ON sc.PatientID = pr.PatientID
    WHERE pr.ResultDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To)
)
SELECT [المؤشر], [الهدف], [عدد المرضى المفحوصين], [ضمن الهدف],
       CASE WHEN [عدد المرضى المفحوصين] = 0 THEN NULL ELSE CAST(ROUND([ضمن الهدف] * 100.0 / [عدد المرضى المفحوصين], 1) AS DECIMAL(5,1)) END AS [النسبة %]
FROM (
    SELECT t.SortNo, t.NameAr AS [المؤشر], t.TargetText AS [الهدف],
           COUNT(l.PatientID) AS [عدد المرضى المفحوصين],
           SUM(CASE WHEN l.PatientID IS NOT NULL
                     AND (t.LowTarget IS NULL OR l.NumericValue >= t.LowTarget)
                     AND (t.HighTarget IS NULL OR l.NumericValue <= t.HighTarget) THEN 1 ELSE 0 END) AS [ضمن الهدف]
    FROM targets t
    LEFT JOIN latest l ON l.TestCode = t.TestCode AND l.rn = 1
    GROUP BY t.SortNo, t.NameAr, t.TargetText
    UNION ALL
    SELECT 8, N'كفاءة الغسيل URR', N'65% أو أكثر', COUNT(u.PatientID), ISNULL(SUM(CASE WHEN u.Urr >= 65 THEN 1 ELSE 0 END), 0)
    FROM latestUrr u WHERE u.rn = 1
) x
ORDER BY x.SortNo", ("@From", fromDate), ("@To", toDate), ("@DoctorID", doctorId)),

            // 5. Lab workload per test: ordered, resulted, pending, average turnaround (order -> result entry), critical.
            "LAB_WORKLOAD" => await RowsAsync(conn, @"
SELECT lt.TestNameAr AS [التحليل],
       COUNT(ot.LabOrderTestID) AS [المطلوب],
       SUM(CASE WHEN r.LabResultID IS NOT NULL THEN 1 ELSE 0 END) AS [صدرت نتيجته],
       SUM(CASE WHEN r.LabResultID IS NULL THEN 1 ELSE 0 END) AS [معلق],
       CAST(ROUND(AVG(CASE WHEN r.EnteredAt IS NOT NULL AND r.EnteredAt >= o.OrderedAt
                           THEN DATEDIFF(minute, o.OrderedAt, r.EnteredAt) / 60.0 END), 1) AS DECIMAL(10,1)) AS [متوسط زمن النتيجة (ساعة)],
       SUM(CASE WHEN r.IsCritical = 1 THEN 1 ELSE 0 END) AS [نتائج حرجة]
FROM lab.LabOrderTests ot
INNER JOIN lab.LabOrders o ON o.LabOrderID = ot.LabOrderID
INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID = ot.LabOrderTestID
WHERE o.OrderedAt BETWEEN @From AND @To
  AND o.OrderStatus <> N'CANCELLED'
  AND ISNULL(ot.TestStatus, N'') <> N'CANCELLED'
GROUP BY lt.TestNameAr
ORDER BY [المطلوب] DESC, lt.TestNameAr", ("@From", fromDate), ("@To", toDate)),
            "INFECTION" => await RowsAsync(conn, @"SELECT p.MedicalRecordNo, p.FullNameAr, it.InfectionNameAr, h.ResultText, COALESCE(h.TestDate,h.EffectiveFrom,CONVERT(date,h.RecordedAt)) AS StatusDate, h.SourceType FROM infection.PatientInfectionHistory h INNER JOIN core.Patients p ON p.PatientID=h.PatientID LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID=h.InfectionTypeID WHERE COALESCE(h.TestDate,h.EffectiveFrom,CONVERT(date,h.RecordedAt)) BETWEEN CONVERT(date,@From) AND CONVERT(date,@To) ORDER BY StatusDate DESC", ("@From", fromDate), ("@To", toDate)),
            "BAGS" => await RowsAsync(conn, @"SELECT b.BagNo, p.MedicalRecordNo, p.FullNameAr, b.BagYear, b.BagMonth, b.CurrentDispenseDate, b.NextPickupDate, b.BagTotalCost FROM pharmacy.MonthlyMedicationBags b INNER JOIN core.Patients p ON p.PatientID=b.PatientID WHERE b.CreatedAt BETWEEN @From AND @To ORDER BY b.CreatedAt DESC", ("@From", fromDate), ("@To", toDate)),
            "DEATHS" => await RowsAsync(conn, @"SELECT MedicalRecordNo, FullNameAr, DeceasedAt, CityName FROM core.Patients WHERE IsDeceased=1 AND DeceasedAt BETWEEN @From AND @To ORDER BY DeceasedAt DESC", ("@From", fromDate), ("@To", toDate)),
            "TRANSFERS" => await RowsAsync(conn, @"SELECT p.MedicalRecordNo, p.FullNameAr, t.TransferDate, fd.FullNameAr AS FromDoctor, td.FullNameAr AS ToDoctor, fg.GroupNameAr AS FromGroup, tg.GroupNameAr AS ToGroup, t.TransferReason FROM core.PatientTransferHistory t INNER JOIN core.Patients p ON p.PatientID=t.PatientID LEFT JOIN core.Staff fd ON fd.StaffID=t.FromDoctorStaffID LEFT JOIN core.Staff td ON td.StaffID=t.ToDoctorStaffID LEFT JOIN dialysis.TreatmentGroups fg ON fg.TreatmentGroupID=t.FromTreatmentGroupID LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=t.ToTreatmentGroupID WHERE t.TransferDate BETWEEN @From AND @To ORDER BY t.TransferDate DESC", ("@From", fromDate), ("@To", toDate)),
            "STAFF_LIST" => await RowsAsync(conn, @"
SELECT s.StaffNo AS [الرقم الوظيفي], s.FullNameAr AS [الاسم], sc.CategoryNameAr AS [الفئة], s.JobTitleAr AS [المسمى الوظيفي],
       d.DepartmentNameAr AS [القسم], ct.ContractNameAr AS [نوع التعاقد], s.HiringDate AS [تاريخ التعيين], s.MobileNo AS [الهاتف],
       s.LicenseNo AS [رقم الترخيص], CASE WHEN s.IsActive = 1 THEN N'على رأس العمل' ELSE N'موقوف' END AS [الحالة]
FROM core.Staff s
LEFT JOIN ref.StaffCategories sc ON sc.StaffCategoryID = s.StaffCategoryID
LEFT JOIN core.Departments d ON d.DepartmentID = s.DepartmentID
LEFT JOIN ref.ContractTypes ct ON ct.ContractTypeID = s.ContractTypeID
ORDER BY s.IsActive DESC, ISNULL(sc.SortOrder, 99), s.FullNameAr"),
            "PATIENTS_LIST" => await RowsAsync(conn, @"
SELECT p.MedicalRecordNo AS [رقم الملف], p.FullNameAr AS [الاسم], p.NationalNo AS [الرقم الوطني], g.GenderNameAr AS [الجنس],
       DATEDIFF(year, p.DateOfBirth, GETDATE()) AS [العمر], p.MobileNo AS [الهاتف],
       COALESCE(c.CityNameAr, NULLIF(p.CityName, N'')) AS [المدينة], tg.GroupNameAr AS [المجموعة], doc.FullNameAr AS [الطبيب المسؤول],
       it.InfectionNameAr AS [العدوى], ps.StatusNameAr AS [حالة الملف], p.FirstDialysisDate AS [أول غسيل]
FROM core.Patients p
INNER JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
LEFT JOIN ref.Genders g ON g.GenderID = p.GenderID
LEFT JOIN ref.Cities c ON c.CityID = p.CityID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
WHERE (@DoctorID IS NULL OR COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID) = @DoctorID)
ORDER BY ps.PatientStatusID, p.FullNameAr", ("@DoctorID", doctorId)),
            "LAB_RESULTS_LIST" => await RowsAsync(conn, @"
SELECT r.ResultDate AS [التاريخ], p.MedicalRecordNo AS [رقم الملف], p.FullNameAr AS [المريض], lt.TestNameAr AS [التحليل],
       COALESCE(CONVERT(NVARCHAR(40), CAST(r.NumericValue AS DECIMAL(18,2))), r.TextValue) AS [النتيجة], u.UnitCode AS [الوحدة],
       CASE WHEN r.IsCritical = 1 THEN N'حرج' WHEN r.IsAbnormal = 1 THEN N'غير طبيعي' ELSE N'طبيعي' END AS [التقييم]
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = lt.UnitID
INNER JOIN core.Patients p ON p.PatientID = r.PatientID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
WHERE r.ResultDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To) AND (@DoctorID IS NULL OR COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID) = @DoctorID)
ORDER BY r.ResultDate DESC, p.FullNameAr, lt.SortOrder", ("@From", fromDate), ("@To", toDate), ("@DoctorID", doctorId)),
            "LAB_TESTS_SUMMARY" => await RowsAsync(conn, @"
SELECT c.CategoryNameAr AS [المجموعة], lt.TestCode AS [الرمز], lt.TestNameAr AS [التحليل], COUNT(*) AS [عدد النتائج],
       COUNT(DISTINCT r.PatientID) AS [عدد المرضى], SUM(CASE WHEN r.IsAbnormal = 1 THEN 1 ELSE 0 END) AS [غير طبيعي],
       SUM(CASE WHEN r.IsCritical = 1 THEN 1 ELSE 0 END) AS [حرج]
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
LEFT JOIN ref.LabTestCategories c ON c.LabTestCategoryID = lt.LabTestCategoryID
WHERE r.ResultDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To)
GROUP BY c.CategoryNameAr, c.SortOrder, lt.TestCode, lt.TestNameAr, lt.SortOrder
ORDER BY ISNULL(c.SortOrder, 99), lt.SortOrder, lt.TestNameAr", ("@From", fromDate), ("@To", toDate)),
            "SERVICES_PROVIDED" => await RowsAsync(conn, @"
WITH s AS (SELECT ds.PatientID, COUNT(*) AS Sessions, MAX(ds.SessionDate) AS LastSession
           FROM dialysis.DialysisSessions ds INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
           WHERE st.StatusCode IN (N'OPEN', N'IN_PROGRESS', N'COMPLETED', N'WAITING_DOCTOR_APPROVAL', N'APPROVED', N'EMERGENCY_STOP') AND ds.SessionDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To)
           GROUP BY ds.PatientID),
     l AS (SELECT PatientID, COUNT(*) AS Results FROM lab.LabResults WHERE ResultDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To) GROUP BY PatientID),
     v AS (SELECT PatientID, COUNT(*) AS Vouchers, SUM(CASE WHEN MedicationBagID IS NOT NULL THEN 1 ELSE 0 END) AS Bags, SUM(ISNULL(TotalCost, 0)) AS Cost
           FROM inventory.IssueVouchers WHERE IssueStatus = N'APPROVED' AND PatientID IS NOT NULL AND IssueDate BETWEEN @From AND @To GROUP BY PatientID)
SELECT p.MedicalRecordNo AS [رقم الملف], p.FullNameAr AS [المريض], tg.GroupNameAr AS [المجموعة],
       ISNULL(s.Sessions, 0) AS [جلسات الغسيل], ISNULL(l.Results, 0) AS [نتائج التحاليل], ISNULL(v.Vouchers, 0) AS [أذونات صرف الأدوية],
       ISNULL(v.Bags, 0) AS [منها شنط شهرية], CAST(ISNULL(v.Cost, 0) AS DECIMAL(18,3)) AS [تكلفة المصروف], s.LastSession AS [آخر جلسة]
FROM core.Patients p
LEFT JOIN s ON s.PatientID = p.PatientID
LEFT JOIN l ON l.PatientID = p.PatientID
LEFT JOIN v ON v.PatientID = p.PatientID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
WHERE (s.PatientID IS NOT NULL OR l.PatientID IS NOT NULL OR v.PatientID IS NOT NULL) AND (@DoctorID IS NULL OR COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID) = @DoctorID)
ORDER BY ISNULL(s.Sessions, 0) DESC, p.FullNameAr", ("@From", fromDate), ("@To", toDate), ("@DoctorID", doctorId)),
            "DISPENSED_ITEMS" => await RowsAsync(conn, @"
SELECT v.IssueDate AS [التاريخ], v.IssueVoucherNo AS [رقم الإذن],
       CASE WHEN v.MedicationBagID IS NOT NULL THEN N'شنطة شهرية' WHEN v.IssueTypeCode = N'PHARMACY_DIRECT' THEN N'صيدلية بوصفة'
            WHEN v.DialysisSessionID IS NOT NULL THEN N'أثناء الجلسة' ELSE N'صرف لمريض' END AS [نوع الصرف],
       p.MedicalRecordNo AS [رقم الملف], p.FullNameAr AS [المريض], i.ItemCode AS [رمز الصنف], i.ItemNameAr AS [الصنف],
       vi.Quantity AS [الكمية], u.UnitNameAr AS [الوحدة], vi.BatchNoSnapshot AS [التشغيلة], v.PrescriptionRef AS [الوصفة],
       v.ReceivedByName AS [المستلم]
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID = v.IssueVoucherID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = vi.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = vi.UnitID
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
WHERE v.IssueStatus = N'APPROVED' AND v.PatientID IS NOT NULL AND v.IssueDate BETWEEN @From AND @To
ORDER BY v.IssueDate DESC, v.IssueVoucherNo, i.ItemNameAr", ("@From", fromDate), ("@To", toDate)),
            "DISPENSED_ITEMS_SUMMARY" => await RowsAsync(conn, @"
SELECT i.ItemCode AS [رمز الصنف], i.ItemNameAr AS [الصنف], SUM(vi.Quantity) AS [الكمية المصروفة], u.UnitNameAr AS [الوحدة],
       COUNT(DISTINCT v.PatientID) AS [عدد المرضى], COUNT(DISTINCT v.IssueVoucherID) AS [عدد الأذونات],
       CAST(SUM(vi.Quantity * ISNULL(vi.UnitCost, 0)) AS DECIMAL(18,3)) AS [التكلفة]
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID = v.IssueVoucherID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = vi.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
WHERE v.IssueStatus = N'APPROVED' AND v.PatientID IS NOT NULL AND v.IssueDate BETWEEN @From AND @To
GROUP BY i.ItemCode, i.ItemNameAr, u.UnitNameAr
ORDER BY SUM(vi.Quantity) DESC, i.ItemNameAr", ("@From", fromDate), ("@To", toDate)),
            "E_PRESCRIPTIONS" => await RowsAsync(conn, @"
SELECT rx.PrescriptionNo AS [رقم الوصفة], rx.PrescriptionDate AS [التاريخ], p.MedicalRecordNo AS [رقم الملف], p.FullNameAr AS [المريض],
       doc.FullNameAr AS [الطبيب], (SELECT COUNT(*) FROM pharmacy.PrescriptionItems x WHERE x.PrescriptionID = rx.PrescriptionID) AS [عدد الأصناف],
       CASE rx.PrescriptionStatus WHEN N'PENDING' THEN N'بانتظار الصرف' WHEN N'DISPENSED' THEN N'صُرفت' WHEN N'PARTIAL' THEN N'صُرفت جزئيا' ELSE N'ملغاة' END AS [الحالة],
       rx.DispensedAt AS [تاريخ الصرف], rx.CancelReason AS [سبب الإلغاء]
FROM pharmacy.Prescriptions rx
INNER JOIN core.Patients p ON p.PatientID = rx.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID = rx.DoctorStaffID
WHERE rx.PrescriptionDate BETWEEN @From AND @To
ORDER BY rx.PrescriptionDate DESC", ("@From", fromDate), ("@To", toDate)),
            "MACHINE_SESSIONS" => await RowsAsync(conn, @"
SELECT m.MachineCode AS [رمز الجهاز], m.MachineName AS [الجهاز], st.StatusNameAr AS [الحالة الحالية],
       COUNT(ds.DialysisSessionID) AS [جلسات الغسيل], COUNT(DISTINCT ds.PatientID) AS [عدد المرضى],
       SUM(CASE WHEN ss.StatusCode = N'EMERGENCY_STOP' THEN 1 ELSE 0 END) AS [إيقاف طارئ], MAX(ds.SessionDate) AS [آخر جلسة]
FROM dialysis.DialysisMachines m
INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID = m.DeviceStatusID
LEFT JOIN (dialysis.DialysisSessions ds INNER JOIN ref.DialysisSessionStatuses ss ON ss.SessionStatusID = ds.SessionStatusID AND ss.StatusCode IN (N'OPEN', N'IN_PROGRESS', N'COMPLETED', N'WAITING_DOCTOR_APPROVAL', N'APPROVED', N'EMERGENCY_STOP'))
       ON ds.MachineID = m.MachineID AND ds.SessionDate BETWEEN CONVERT(date, @From) AND CONVERT(date, @To)
GROUP BY m.MachineCode, m.MachineName, st.StatusNameAr
ORDER BY COUNT(ds.DialysisSessionID) DESC, m.MachineCode", ("@From", fromDate), ("@To", toDate)),
            "MACHINE_MAINTENANCE" => await RowsAsync(conn, @"
SELECT r.MaintenanceDate AS [التاريخ], m.MachineCode AS [رمز الجهاز], m.MachineName AS [الجهاز], r.MaintenanceType AS [الصيانة],
       CASE WHEN r.MaintenancePlanID IS NULL THEN N'غير دورية' ELSE N'دورية' END AS [النوع], r.Description AS [ما تم], r.PerformedBy AS [نفذها],
       CASE r.ResultCode WHEN N'OK' THEN N'سليم' WHEN N'NEEDS_FOLLOW_UP' THEN N'يحتاج متابعة' ELSE N'أوقف عن الخدمة' END AS [النتيجة],
       r.CostAmount AS [التكلفة], r.NextMaintenanceDate AS [الصيانة القادمة]
FROM ops.MachineMaintenance r
INNER JOIN dialysis.DialysisMachines m ON m.MachineID = r.MachineID
WHERE r.MaintenanceDate BETWEEN @From AND @To
ORDER BY r.MaintenanceDate DESC", ("@From", fromDate), ("@To", toDate)),
            "EXECUTIVE" => await RowsAsync(conn, "SELECT TOP 100 * FROM reporting.vw_ExecutiveMonthlyKpis ORDER BY KpiYear DESC, KpiMonth DESC"),
            "PATIENT_SCHEDULE" => PatientScheduleRows(await ScheduleEndpoints.LoadAsync(conn, DateOnly.FromDateTime(fromDate), DateOnly.FromDateTime(toDate), doctorId)),
            "DOCTOR_SCHEDULE" => DoctorScheduleRows(await ScheduleEndpoints.LoadAsync(conn, DateOnly.FromDateTime(fromDate), DateOnly.FromDateTime(toDate), doctorId)),
            _ => throw new ArgumentOutOfRangeException(nameof(reportCode), reportCode, "Unknown report")
        };
    }

    private static string BuildOfficialReportHtml(string reportCode, List<Dictionary<string, object?>> rows, DateOnly? from, DateOnly? to)
    {
        // Arabic headers and values; internal ids are left out (the Excel export carries every other column).
        var keys = ReportLabels.VisibleColumns(rows.FirstOrDefault()?.Keys ?? Enumerable.Empty<string>()).Take(14).ToArray();
        static string Cell(object? value) => value switch
        {
            null or DBNull => "-",
            bool b => b ? "نعم" : "لا",
            DateTime dt => dt.TimeOfDay == TimeSpan.Zero ? dt.ToString("yyyy-MM-dd") : dt.ToString("yyyy-MM-dd HH:mm"),
            _ => Convert.ToString(ReportLabels.Value(value), System.Globalization.CultureInfo.InvariantCulture) ?? "-"
        };
        var body = rows.Count == 0
            ? "<tr><td>لا توجد بيانات</td></tr>"
            : string.Join("", rows.Select(r => $"<tr>{string.Join("", keys.Select(k => $"<td>{WebUtility.HtmlEncode(Cell(r[k]))}</td>"))}</tr>"));
        var head = keys.Length == 0 ? "<th>البيان</th>" : string.Join("", keys.Select(k => $"<th>{WebUtility.HtmlEncode(ReportLabels.Column(k))}</th>"));
        return $@"<!doctype html><html lang=""ar"" dir=""rtl""><head><meta charset=""utf-8"" />
<title>تقرير رسمي - {WebUtility.HtmlEncode(reportCode)}</title>
<style>
@page {{ size:A4; margin:12mm; }} body {{ font-family:Tahoma,Arial,sans-serif; color:#0f172a; margin:0; }}
.actions{{position:sticky;top:0;background:#fff;border-bottom:1px solid #ddd;padding:8px;text-align:center}} .actions button{{border:0;border-radius:8px;padding:9px 18px;font-weight:800;background:#0284c7;color:white;cursor:pointer}}
header{{border-bottom:3px solid #0284c7;padding:14px 0;margin-bottom:14px;display:flex;justify-content:space-between;gap:20px}} h1{{margin:0;color:#075985;font-size:22px}} .meta{{font-size:12px;color:#475569}}
table{{width:100%;border-collapse:collapse;table-layout:fixed}} th,td{{border:1px solid #cbd5e1;padding:7px;font-size:11px;vertical-align:top;word-break:break-word}} th{{background:#e0f2fe;color:#075985}}
.signatures{{margin-top:32px;display:grid;grid-template-columns:repeat(3,1fr);gap:14px}} .sign{{min-height:90px;border:1px solid #94a3b8;border-radius:10px;padding:10px}} .line{{margin-top:34px;border-top:1px solid #111;text-align:center;padding-top:6px;font-weight:800}}
footer{{margin-top:16px;border-top:1px solid #cbd5e1;padding-top:8px;font-size:11px;color:#64748b;display:flex;justify-content:space-between}} @media print{{.actions{{display:none}}}}
</style></head><body><div class=""actions""><button onclick=""window.print()"">طباعة / حفظ PDF</button></div><main>
<header><div><h1>تقرير رسمي معتمد</h1><div class=""meta"">منظومة إدارة مركز أمراض الكلى والغسيل الكلوي</div></div><div class=""meta"">كود التقرير: {WebUtility.HtmlEncode(reportCode)}<br/>الفترة: {from?.ToString("yyyy-MM-dd") ?? "-"} إلى {to?.ToString("yyyy-MM-dd") ?? "-"}</div></header>
<table><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table>
<div class=""signatures""><div class=""sign"">معد التقرير<div class=""line"">الاسم والتوقيع</div></div><div class=""sign"">الاعتماد الطبي/الإداري<div class=""line"">الاسم والتوقيع</div></div><div class=""sign"">الختم الرسمي<div class=""line"">الختم</div></div></div>
<footer><span>NephroCareSys</span><span>تاريخ الطباعة: {DateTime.Now:yyyy-MM-dd HH:mm}</span></footer></main></body></html>";
    }

    private static string BuildCsv(List<Dictionary<string, object?>> rows)
    {
        if (rows.Count == 0) return "No Data\r\n";
        var keys = rows[0].Keys.ToArray();
        static string Cell(object? value) => $"\"{Convert.ToString(value)?.Replace("\"", "\"\"")}\"";
        var sb = new StringBuilder();
        sb.AppendLine(string.Join(",", keys.Select(Cell)));
        foreach (var row in rows) sb.AppendLine(string.Join(",", keys.Select(k => Cell(row[k]))));
        return sb.ToString();
    }

    private static async Task<long?> PickBatchAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId)
    {
        return await ScalarAsync<long?>(conn, tx, @"
SELECT TOP 1 sm.InventoryBatchID
FROM inventory.StockMovements sm
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID=sm.InventoryBatchID
WHERE sm.InventoryItemID=@ItemID AND sm.InventoryLocationID=@LocationID AND sm.InventoryBatchID IS NOT NULL
GROUP BY sm.InventoryBatchID, b.ExpiryDate
HAVING SUM(sm.QuantityIn-sm.QuantityOut) > 0
   AND (b.ExpiryDate IS NULL OR b.ExpiryDate >= CONVERT(date, GETDATE()))
ORDER BY CASE WHEN b.ExpiryDate IS NULL THEN 1 ELSE 0 END, b.ExpiryDate, sm.InventoryBatchID;", ("@ItemID", itemId), ("@LocationID", locationId));
    }

    /// <summary>Oldest batch (expired or not) that still has a balance here: what a disposal without a named batch removes.</summary>
    private static async Task<long?> OldestBatchWithStockAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId)
    {
        return await ScalarAsync<long?>(conn, tx, @"
SELECT TOP 1 sm.InventoryBatchID
FROM inventory.StockMovements sm
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID=sm.InventoryBatchID
WHERE sm.InventoryItemID=@ItemID AND sm.InventoryLocationID=@LocationID AND sm.InventoryBatchID IS NOT NULL
GROUP BY sm.InventoryBatchID, b.ExpiryDate
HAVING SUM(sm.QuantityIn-sm.QuantityOut) > 0
ORDER BY CASE WHEN b.ExpiryDate IS NULL THEN 1 ELSE 0 END, b.ExpiryDate, sm.InventoryBatchID;", ("@ItemID", itemId), ("@LocationID", locationId));
    }

    /// <summary>The item's most recently received batch, for stock returned to a store that has none of it left.</summary>
    private static async Task<long?> LatestBatchAsync(SqlConnection conn, SqlTransaction tx, int itemId)
    {
        return await ScalarAsync<long?>(conn, tx, "SELECT TOP 1 InventoryBatchID FROM inventory.InventoryBatches WHERE InventoryItemID=@ItemID ORDER BY InventoryBatchID DESC;", ("@ItemID", itemId));
    }

    private static async Task<decimal> AvailableStockAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, long batchId)
    {
        return await ScalarAsync<decimal>(conn, tx, @"
SELECT ISNULL(SUM(QuantityIn-QuantityOut),0)
FROM inventory.StockMovements
WHERE InventoryItemID=@ItemID AND InventoryLocationID=@LocationID AND InventoryBatchID=@BatchID;", ("@ItemID", itemId), ("@LocationID", locationId), ("@BatchID", batchId));
    }

    private static async Task<long> InsertMovementAsync(SqlConnection conn, SqlTransaction tx, int itemId, long batchId, int locationId, string type, decimal qtyIn, decimal qtyOut, object? unitCost, string referenceType, long referenceId, object? notes, int userId)
    {
        return await ScalarAsync<long>(conn, tx, @"
DECLARE @NewMovementIds TABLE (ID BIGINT);
INSERT INTO inventory.StockMovements
(InventoryItemID, InventoryBatchID, InventoryLocationID, MovementDate, MovementType, QuantityIn, QuantityOut, UnitCost, ReferenceType, ReferenceID, Notes, CreatedByUserID)
OUTPUT INSERTED.StockMovementID INTO @NewMovementIds
VALUES (@ItemID, @BatchID, @LocationID, SYSDATETIME(), @Type, @QtyIn, @QtyOut, @UnitCost, @ReferenceType, @ReferenceID, @Notes, @UserID);
SELECT TOP 1 ID FROM @NewMovementIds;",
            ("@ItemID", itemId), ("@BatchID", batchId), ("@LocationID", locationId), ("@Type", type), ("@QtyIn", qtyIn), ("@QtyOut", qtyOut), ("@UnitCost", unitCost), ("@ReferenceType", referenceType), ("@ReferenceID", referenceId), ("@Notes", notes), ("@UserID", userId));
    }

    // "Backup now": a full backup through the same service as the automatic ones (same folder, second copy,
    // retention and ops.BackupRuns record). The target folder is set in Backup:Folder, not by the caller.
    private static async Task<IResult> RunBackupAsync(HttpContext ctx, Db db, AutoBackupService backups)
    {
        if (!Can(ctx, "SYSTEM.DR", "SYSTEM.HEALTH")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var (ok, message, file) = await backups.BackupAsync(conn, "FULL", ctx.RequestAborted, UserId(ctx));
        // The record id column is short: the file name identifies the backup, the full path is in ops.BackupRuns.
        await AuditWriter.WriteAsync(conn, ctx, "RUN_BACKUP", "ops.BackupRuns", file is null ? "-" : Path.GetFileName(file), null, message);
        return ok
            ? Results.Ok(new { success = true, message, data = new { file } })
            : Results.Json(new { success = false, message }, statusCode: StatusCodes.Status500InternalServerError);
    }

    private static async Task<IResult> MarkGroupBasedTodayAttendanceAsync(HttpContext ctx, Db db, MarkAttendanceInput input)
    {
        var targetDate = input.SessionDate ?? DateOnly.FromDateTime(DateTime.Today);
        var dayName = ArabicDayForSchedule(targetDate.DayOfWeek);
        var code = (input.AttendanceCode ?? "CHECKED_IN").Trim().ToUpperInvariant();
        var isAbsent = code is "ABSENT" or "ABSENT_EXCUSED" or "ABSENT_UNEXCUSED" or "EXCUSED";
        var isCancelled = code is "RESCHEDULED" or "CANCELLED" or "CANCELLED_BY_CENTER";
        var absenceCode = code is "ABSENT_EXCUSED" or "EXCUSED" ? "ABSENT_EXCUSED" : "ABSENT_UNEXCUSED";
        var isPresent = !isAbsent && !isCancelled;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var patientId = input.PatientId;
            if (patientId is null && input.SessionId is not null)
            {
                patientId = await ScalarAsync<int?>(conn, (SqlTransaction)tx,
                    "SELECT PatientID FROM dialysis.DialysisSessions WHERE DialysisSessionID=@SessionID",
                    ("@SessionID", input.SessionId));
            }
            if (patientId is null || patientId <= 0) return Bad("اختيار المريض مطلوب لتسجيل حضور أو غياب اليوم");

            var patient = await OneAsync(conn, (SqlTransaction)tx, @"
SELECT p.PatientID, p.MedicalRecordNo, p.FullNameAr, p.CurrentInfectionTypeID,
       p.CurrentTreatmentGroupID, tg.SupervisingDoctorID, tg.ShiftTypeID, tg.ScheduledDays,
       tg.StartTime, tg.EndTime, tg.GroupStartDate, tg.IsActive
FROM core.Patients p
INNER JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=p.CurrentTreatmentGroupID
WHERE p.PatientID=@PatientID
  AND p.PatientStatusID NOT IN (3,4,9,10,11);", ("@PatientID", patientId));
            if (patient.Count == 0) return Bad("لا يمكن تسجيل حضور أو غياب لمريض غير موجود أو منتهي العلاج أو متوفى أو محول");

            var scheduledDays = Convert.ToString(patient.GetValueOrDefault("scheduledDays")) ?? "";
            if (!Convert.ToBoolean(patient.GetValueOrDefault("isActive") ?? false)) return Bad("المجموعة العلاجية للمريض موقوفة");
            if (!scheduledDays.Contains(dayName, StringComparison.OrdinalIgnoreCase)) return Bad("هذا المريض غير مجدول في هذا اليوم حسب مجموعته العلاجية");

            var activeOther = await ScalarAsync<int>(conn, (SqlTransaction)tx, @"
SELECT COUNT(*)
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
WHERE ds.PatientID=@PatientID AND st.StatusCode IN (N'IN_PROGRESS', N'OPEN', N'WAITING_DOCTOR_APPROVAL')
  AND (@SessionID IS NULL OR DialysisSessionID<>@SessionID);",
                ("@PatientID", patientId), ("@SessionID", input.SessionId));
            if (activeOther > 0) return Bad("يوجد جلسة مفتوحة أو قيد المتابعة لهذا المريض ولا يمكن فتح جلسة أخرى");

            var existing = await OneAsync(conn, (SqlTransaction)tx, @"
SELECT TOP 1 ds.DialysisSessionID, ds.SessionNo, ds.SessionStatusID, st.StatusCode
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
WHERE ds.PatientID=@PatientID
  AND ds.SessionDate=@Date
  AND st.StatusCode IN (N'PLANNED', N'COMPLETED', N'CANCELLED', N'OPEN', N'WAITING_DOCTOR_APPROVAL', N'APPROVED', N'ABSENT')
ORDER BY ds.DialysisSessionID DESC;",
                ("@PatientID", patientId), ("@Date", targetDate.ToDateTime(TimeOnly.MinValue)));

            if (isAbsent)
            {
                var existingStatusCode = Convert.ToString(existing.GetValueOrDefault("statusCode")) ?? "";
                if (existing.Count > 0 && (existingStatusCode.Equals("PLANNED", StringComparison.OrdinalIgnoreCase) || existingStatusCode.Equals("ABSENT", StringComparison.OrdinalIgnoreCase)))
                {
                    await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'ABSENT'), AttendanceStatusID=@AttendanceStatusID, AbsenceReason=@Note, AttendanceNote=@Note,
    ClosedAt=SYSDATETIME(), ClosedByUserID=@UserID
WHERE DialysisSessionID=@SessionID
  AND SessionStatusID IN (SELECT SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode IN (N'PLANNED', N'ABSENT'));",
                        ("@SessionID", existing.GetValueOrDefault("dialysisSessionID")), ("@AttendanceStatusID", AttendanceId(code)), ("@Note", input.Note), ("@UserID", UserId(ctx)));
                }
                else if (existing.Count > 0 && !existingStatusCode.Equals("CANCELLED", StringComparison.OrdinalIgnoreCase))
                    return Bad("لا يمكن تسجيل غياب لمريض لديه جلسة فعلية مفتوحة أو منتهية اليوم");

                await ExecAsync(conn, (SqlTransaction)tx, @"
IF EXISTS (SELECT 1 FROM dialysis.PatientDailyAttendance WHERE AttendanceDate=@Date AND PatientID=@PatientID)
BEGIN
    UPDATE dialysis.PatientDailyAttendance
    SET AttendanceStatusCode=@AttendanceStatusCode,
        DialysisSessionID=NULL,
        AbsenceReason=@Note,
        AttendanceNote=@Note,
        MarkedAt=SYSDATETIME(),
        MarkedByUserID=@UserID,
        UpdatedAt=SYSDATETIME(),
        UpdatedByUserID=@UserID
    WHERE AttendanceDate=@Date AND PatientID=@PatientID;
END
ELSE
BEGIN
    INSERT INTO dialysis.PatientDailyAttendance
    (AttendanceDate, PatientID, TreatmentGroupID, DoctorStaffID, ShiftTypeID, PlannedStartTime, PlannedEndTime,
     AttendanceStatusCode, AbsenceReason, AttendanceNote, MarkedAt, MarkedByUserID, CreatedByUserID)
    VALUES
    (@Date, @PatientID, @GroupID, @DoctorID, @ShiftTypeID,
     DATEADD(day, DATEDIFF(day,0,@Date), CAST(COALESCE(@StartTime, '00:00') AS datetime)),
     DATEADD(day, DATEDIFF(day,0,@Date), CAST(COALESCE(@EndTime, '00:00') AS datetime)),
     @AttendanceStatusCode, @Note, @Note, SYSDATETIME(), @UserID, @UserID);
END",
                    ("@Date", targetDate.ToDateTime(TimeOnly.MinValue)), ("@PatientID", patientId),
                    ("@GroupID", patient.GetValueOrDefault("currentTreatmentGroupID")), ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")),
                    ("@ShiftTypeID", patient.GetValueOrDefault("shiftTypeID")), ("@StartTime", patient.GetValueOrDefault("startTime")),
                    ("@EndTime", patient.GetValueOrDefault("endTime")), ("@AttendanceStatusCode", absenceCode), ("@Note", input.Note), ("@UserID", UserId(ctx)));

                await AuditWriter.WriteAsync(conn, ctx, "SESSION_ABSENCE_REGISTER", "dialysis.PatientDailyAttendance", patientId.ToString(), null, input.Note, (SqlTransaction)tx);
                await tx.CommitAsync();
                return Results.Ok(new { success = true, message = "تم تسجيل غياب المريض لهذا اليوم بدون فتح جلسة غسيل", data = new { patientId, sessionId = (long?)null, attendanceStatus = absenceCode } });
            }

            if (isCancelled)
            {
                await ExecAsync(conn, (SqlTransaction)tx, @"
IF EXISTS (SELECT 1 FROM dialysis.PatientDailyAttendance WHERE AttendanceDate=@Date AND PatientID=@PatientID)
BEGIN
    UPDATE dialysis.PatientDailyAttendance
    SET AttendanceStatusCode=N'CANCELLED', DialysisSessionID=NULL, AbsenceReason=@Note, AttendanceNote=@Note,
        MarkedAt=SYSDATETIME(), MarkedByUserID=@UserID, UpdatedAt=SYSDATETIME(), UpdatedByUserID=@UserID
    WHERE AttendanceDate=@Date AND PatientID=@PatientID;
END
ELSE
BEGIN
    INSERT INTO dialysis.PatientDailyAttendance
    (AttendanceDate, PatientID, TreatmentGroupID, DoctorStaffID, ShiftTypeID, PlannedStartTime, PlannedEndTime,
     AttendanceStatusCode, AbsenceReason, AttendanceNote, MarkedAt, MarkedByUserID, CreatedByUserID)
    VALUES
    (@Date, @PatientID, @GroupID, @DoctorID, @ShiftTypeID,
     DATEADD(day, DATEDIFF(day,0,@Date), CAST(COALESCE(@StartTime, '00:00') AS datetime)),
     DATEADD(day, DATEDIFF(day,0,@Date), CAST(COALESCE(@EndTime, '00:00') AS datetime)),
     N'CANCELLED', @Note, @Note, SYSDATETIME(), @UserID, @UserID);
END",
                    ("@Date", targetDate.ToDateTime(TimeOnly.MinValue)), ("@PatientID", patientId),
                    ("@GroupID", patient.GetValueOrDefault("currentTreatmentGroupID")), ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")),
                    ("@ShiftTypeID", patient.GetValueOrDefault("shiftTypeID")), ("@StartTime", patient.GetValueOrDefault("startTime")),
                    ("@EndTime", patient.GetValueOrDefault("endTime")), ("@Note", input.Note), ("@UserID", UserId(ctx)));
                await AuditWriter.WriteAsync(conn, ctx, "SESSION_ATTENDANCE_CANCEL", "dialysis.PatientDailyAttendance", patientId.ToString(), null, input.Note, (SqlTransaction)tx);
                await tx.CommitAsync();
                return Results.Ok(new { success = true, message = "تم تسجيل إلغاء أو إعادة جدولة حضور المريض لهذا اليوم", data = new { patientId, sessionId = (long?)null, attendanceStatus = "CANCELLED" } });
            }

            long sessionId;
            string? sessionNo;
            if (existing.Count > 0)
            {
                var existingStatusCode = Convert.ToString(existing["statusCode"]) ?? "";
                if (existingStatusCode.Equals("COMPLETED", StringComparison.OrdinalIgnoreCase) || existingStatusCode.Equals("APPROVED", StringComparison.OrdinalIgnoreCase)) return Bad("جلسة اليوم منتهية ولا يمكن فتحها مرة أخرى");
                if (existingStatusCode.Equals("CANCELLED", StringComparison.OrdinalIgnoreCase)) return Bad("جلسة اليوم ملغاة ولا يمكن استخدامها للحضور");
                sessionId = Convert.ToInt64(existing["dialysisSessionID"]);
                sessionNo = Convert.ToString(existing["sessionNo"]);
                if (existingStatusCode.Equals("PLANNED", StringComparison.OrdinalIgnoreCase))
                {
                    if (input.MachineId.HasValue)
                    {
                        var available = await ScalarAsync<int>(conn, (SqlTransaction)tx, "SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE MachineID=@MachineID AND IsActive=1 AND DeviceStatusID=1", ("@MachineID", input.MachineId));
                        if (available == 0) return Bad("الجهاز غير متاح أو مشغول أو تحت الصيانة");
                    }

                    await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'OPEN'),
    AttendanceStatusID=(SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode=N'CHECKED_IN'),
    CheckedInAt=SYSDATETIME(),
    CheckedInByUserID=@UserID,
    ActualStartTime=SYSDATETIME(),
    MachineID=COALESCE(@MachineID, MachineID),
    BedID=COALESCE(@BedID, BedID),
    ResponsibleDoctorID=COALESCE(ResponsibleDoctorID, @DoctorID),
    TreatmentGroupID=COALESCE(TreatmentGroupID, @GroupID)
WHERE DialysisSessionID=@SessionID
  AND SessionStatusID=(SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'PLANNED');",
                        ("@SessionID", sessionId), ("@MachineID", input.MachineId), ("@BedID", input.BedId),
                        ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")), ("@GroupID", patient.GetValueOrDefault("currentTreatmentGroupID")),
                        ("@UserID", UserId(ctx)));

                    if (input.MachineId.HasValue)
                    {
                        await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.DialysisMachines SET DeviceStatusID=2, UpdatedAt=SYSDATETIME(), UpdatedByUserID=@UserID WHERE MachineID=@MachineID;
INSERT INTO dialysis.MachineUsageLogs (MachineID, DialysisSessionID, PatientID, DoctorStaffID, UsedAt, OpenedByUserID, Notes)
VALUES (@MachineID, @SessionID, @PatientID, @DoctorID, SYSDATETIME(), @UserID, N'فتح جلسة فعلية من سجل قديم بانتظار الحضور');",
                            ("@MachineID", input.MachineId), ("@UserID", UserId(ctx)), ("@SessionID", sessionId),
                            ("@PatientID", patientId), ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")));
                    }
                }
            }
            else
            {
                if (input.MachineId.HasValue)
                {
                    var available = await ScalarAsync<int>(conn, (SqlTransaction)tx, "SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE MachineID=@MachineID AND IsActive=1 AND DeviceStatusID=1", ("@MachineID", input.MachineId));
                    if (available == 0) return Bad("الجهاز غير متاح أو مشغول أو تحت الصيانة");
                }

                sessionNo = await Numbering.NextAsync(conn, "SESSION", (SqlTransaction)tx);
                sessionId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
DECLARE @NewSessions TABLE (DialysisSessionID BIGINT);
INSERT INTO dialysis.DialysisSessions
(SessionNo, PatientID, SessionDate, ShiftTypeID, MachineID, BedID, ResponsibleDoctorID, SessionStatusID,
 PlannedStartTime, ActualStartTime, AttendanceStatusID, CheckedInAt, CheckedInByUserID, InfectionTypeID,
 WeeklySessionCount, ScheduledDays, TreatmentGroupID, CreatedByUserID)
OUTPUT INSERTED.DialysisSessionID INTO @NewSessions
VALUES
(@SessionNo, @PatientID, @Date, @ShiftTypeID, @MachineID, @BedID, @DoctorID, (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode=N'OPEN'),
 DATEADD(day, DATEDIFF(day,0,@Date), CAST(COALESCE(@StartTime, '00:00') AS datetime)),
 SYSDATETIME(), 2, SYSDATETIME(), @UserID, @InfectionTypeID,
 3, @ScheduledDays, @GroupID, @UserID);
SELECT TOP 1 DialysisSessionID FROM @NewSessions;",
                    ("@SessionNo", sessionNo), ("@PatientID", patientId), ("@Date", targetDate.ToDateTime(TimeOnly.MinValue)),
                    ("@ShiftTypeID", patient.GetValueOrDefault("shiftTypeID")), ("@MachineID", input.MachineId), ("@BedID", input.BedId),
                    ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")), ("@StartTime", patient.GetValueOrDefault("startTime")),
                    ("@UserID", UserId(ctx)), ("@InfectionTypeID", patient.GetValueOrDefault("currentInfectionTypeID")),
                    ("@ScheduledDays", scheduledDays), ("@GroupID", patient.GetValueOrDefault("currentTreatmentGroupID")));

                if (input.MachineId.HasValue)
                {
                    await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.DialysisMachines SET DeviceStatusID=2, UpdatedAt=SYSDATETIME(), UpdatedByUserID=@UserID WHERE MachineID=@MachineID;
INSERT INTO dialysis.MachineUsageLogs (MachineID, DialysisSessionID, PatientID, DoctorStaffID, UsedAt, OpenedByUserID, Notes)
VALUES (@MachineID, @SessionID, @PatientID, @DoctorID, SYSDATETIME(), @UserID, N'فتح جلسة فعلية من شاشة مرضى اليوم');",
                        ("@MachineID", input.MachineId), ("@UserID", UserId(ctx)), ("@SessionID", sessionId),
                        ("@PatientID", patientId), ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")));
                }
            }

            await ExecAsync(conn, (SqlTransaction)tx, @"
IF EXISTS (SELECT 1 FROM dialysis.PatientDailyAttendance WHERE AttendanceDate=@Date AND PatientID=@PatientID)
BEGIN
    UPDATE dialysis.PatientDailyAttendance
    SET AttendanceStatusCode=N'PRESENT',
        DialysisSessionID=@SessionID,
        AbsenceReason=NULL,
        AttendanceNote=@Note,
        MarkedAt=SYSDATETIME(),
        MarkedByUserID=@UserID,
        UpdatedAt=SYSDATETIME(),
        UpdatedByUserID=@UserID
    WHERE AttendanceDate=@Date AND PatientID=@PatientID;
END
ELSE
BEGIN
    INSERT INTO dialysis.PatientDailyAttendance
    (AttendanceDate, PatientID, TreatmentGroupID, DoctorStaffID, ShiftTypeID, PlannedStartTime, PlannedEndTime,
     AttendanceStatusCode, DialysisSessionID, AttendanceNote, MarkedAt, MarkedByUserID, CreatedByUserID)
    VALUES
    (@Date, @PatientID, @GroupID, @DoctorID, @ShiftTypeID,
     DATEADD(day, DATEDIFF(day,0,@Date), CAST(COALESCE(@StartTime, '00:00') AS datetime)),
     DATEADD(day, DATEDIFF(day,0,@Date), CAST(COALESCE(@EndTime, '00:00') AS datetime)),
     N'PRESENT', @SessionID, @Note, SYSDATETIME(), @UserID, @UserID);
END",
                ("@Date", targetDate.ToDateTime(TimeOnly.MinValue)), ("@PatientID", patientId),
                ("@GroupID", patient.GetValueOrDefault("currentTreatmentGroupID")), ("@DoctorID", patient.GetValueOrDefault("supervisingDoctorID")),
                ("@ShiftTypeID", patient.GetValueOrDefault("shiftTypeID")), ("@StartTime", patient.GetValueOrDefault("startTime")),
                ("@EndTime", patient.GetValueOrDefault("endTime")), ("@SessionID", sessionId), ("@Note", input.Note), ("@UserID", UserId(ctx)));

            await AuditWriter.WriteAsync(conn, ctx, "SESSION_OPEN_FROM_GROUP_ATTENDANCE", "dialysis.DialysisSessions", sessionId.ToString(), null, sessionNo, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تسجيل حضور المريض وفتح جلسة غسيل فعلية لهذا اليوم", data = new { patientId, sessionId, sessionNo, attendanceStatus = "PRESENT" } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static string ArabicDayForSchedule(DayOfWeek day) => day switch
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

    private static bool Can(HttpContext ctx, params string[] permissions) => permissions.Length == 0 || permissions.Any(ctx.User.HasPermission);
    private static int AttendanceId(string? code) => AttendanceStatusCode(code) switch
    {
        "CHECKED_IN" => 2,
        "COMPLETED" => 3,
        "ABSENT_EXCUSED" => 4,
        "ABSENT_UNEXCUSED" => 5,
        "CANCELLED_BY_CENTER" => 6,
        _ => 2
    };

    private static string AttendanceStatusCode(string? code) => code?.Trim().ToUpperInvariant() switch
    {
        "PRESENT" or "CHECKED_IN" or "LATE" => "CHECKED_IN",
        "COMPLETED" => "COMPLETED",
        "ABSENT_EXCUSED" or "EXCUSED" => "ABSENT_EXCUSED",
        "ABSENT" or "ABSENT_UNEXCUSED" => "ABSENT_UNEXCUSED",
        "RESCHEDULED" or "CANCELLED" or "CANCELLED_BY_CENTER" => "CANCELLED_BY_CENTER",
        _ => "CHECKED_IN"
    };

    private static string SessionStatusForAttendanceCode(string attendanceCode) => attendanceCode switch
    {
        "ABSENT_EXCUSED" or "ABSENT_UNEXCUSED" => "ABSENT",
        "CANCELLED_BY_CENTER" => "CANCELLED",
        _ => "OPEN"
    };
    private static int UserId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");
    private static int StaffId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("staff_id")?.Value ?? "0");
    private static IResult Bad(string message) => Results.BadRequest(new { success = false, message });
    private static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();
    private static string Like(string? value) => $"%{Clean(value)}%";

    private static void Add(SqlCommand cmd, string name, object? value)
    {
        cmd.Parameters.AddWithValue(name, value switch
        {
            null => DBNull.Value,
            DateOnly d => d.ToDateTime(TimeOnly.MinValue),
            TimeOnly t => t.ToTimeSpan(),
            _ => value
        });
    }

    private static async Task<int> ExecAsync(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var p in parameters) Add(cmd, p.Name, p.Value);
        return await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<T> ScalarAsync<T>(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var p in parameters) Add(cmd, p.Name, p.Value);
        var value = await cmd.ExecuteScalarAsync();
        if (value is null or DBNull) return default!;
        return (T)Convert.ChangeType(value, Nullable.GetUnderlyingType(typeof(T)) ?? typeof(T));
    }

    private static async Task<Dictionary<string, object?>> OneAsync(SqlConnection conn, string sql, params (string Name, object? Value)[] parameters) => await OneAsync(conn, null, sql, parameters);

    private static async Task<Dictionary<string, object?>> OneAsync(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var p in parameters) Add(cmd, p.Name, p.Value);
        var rows = await ReadAsync(cmd);
        return rows.FirstOrDefault() ?? new Dictionary<string, object?>();
    }

    private static Task<List<Dictionary<string, object?>>> RowsAsync(SqlConnection conn, string sql, params (string Name, object? Value)[] parameters) =>
        RowsAsync(conn, null, sql, parameters);

    private static async Task<List<Dictionary<string, object?>>> RowsAsync(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var p in parameters) Add(cmd, p.Name, p.Value);
        return await ReadAsync(cmd);
    }

    private static async Task<List<Dictionary<string, object?>>> ReadAsync(SqlCommand cmd)
    {
        var rows = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
            for (var i = 0; i < reader.FieldCount; i++)
            {
                var key = char.ToLowerInvariant(reader.GetName(i)[0]) + reader.GetName(i)[1..];
                row[key] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            }
            rows.Add(row);
        }
        return rows;
    }

    private static string ArabicDay(DayOfWeek day) => day switch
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

    public sealed record ApprovalInput(string? Notes);
    public sealed record PatientStatusInput(int NewStatusId, DateOnly? EffectiveDate, string? ReasonText, int? ResponsibleDoctorId, string? Notes, bool RequiresApproval);
    public sealed record TransferInput(int? ToDoctorStaffId, int? ToTreatmentGroupId, string? ReasonText);
    public sealed record AttendanceInput(string? AttendanceCode, string? Note);
    public sealed record MarkAttendanceInput(long? SessionId, int? PatientId, DateOnly? SessionDate, string? AttendanceCode, string? Note, int? MachineId = null, int? BedId = null);
    public sealed record OpenScheduledSessionInput(int PatientId, int? MachineId, int? BedId, DateOnly? SessionDate);
    public sealed record NursingReadingInput(int ReadingHourNo, DateTime? ReadingTime, decimal? BodyWeightKg, int? SystolicBp, int? DiastolicBp, int? BfrMlMin, int? Vp, int? UfRateMlHour, decimal? TemperatureC, int? Pulse, int? Spo2, string? Comments);
    public sealed record SessionComplicationInput(int ComplicationTypeId, DateTime? OccurredAt, int? SeverityId, string? DescriptionText, string? ActionTaken, bool DoctorNotified);
    public sealed record SessionDirectIssueInput(int? InventoryLocationId, string? Notes, List<SessionDirectIssueLineInput> Items);
    public sealed record SessionDirectIssueLineInput(int InventoryItemId, decimal Quantity, int? UnitId, string? DoseText, string? Notes);
    public sealed record ShiftCloseInput(DateOnly? ClosureDate, int? ShiftTypeId, int? TreatmentGroupId, string? Notes);
    public sealed record OverdueCancelInput(string? Reason, IReadOnlyCollection<long>? SessionIds);
    public sealed record TreatmentGroupInput(int? TreatmentGroupId, string? GroupCode, string GroupNameAr, int? SupervisingDoctorId, string? ScheduledDays, int? ShiftTypeId, TimeOnly? StartTime, TimeOnly? EndTime, int? MaxPatients, int? AvailableMachines, bool AllowOverCapacity, bool RequiresIsolationPolicy);
    public sealed record GenerateSessionsInput(DateOnly? FromDate, DateOnly? ToDate, int? TreatmentGroupId, int? PatientId);
    public sealed record ScheduleExceptionInput(int TreatmentGroupId, DateOnly ExceptionDate, string? ExceptionType, DateOnly? ReplacementDate, int? ReplacementShiftTypeId, string? ReasonText);
    public sealed record TemporaryPlanInput(int PatientId, DateOnly FromDate, DateOnly ToDate, int WeeklySessionCount, string? ReasonText, int? ApprovedByDoctorId);
    public sealed record InventoryVoucherInput(string? VoucherType, int? SupplierId, int? PatientId, long? DialysisSessionId, int? InventoryLocationId, int? ToInventoryLocationId, string? Notes, List<InventoryVoucherLineInput> Items);
    public sealed record InventoryVoucherLineInput(int InventoryItemId, long? InventoryBatchId, decimal Quantity, int? UnitId, decimal? UnitCost, decimal? SystemQty, decimal? PhysicalQty, string? Notes);
    public sealed record MonthlyPrescriptionInput(int PatientId, short Year, byte Month, int? DoctorStaffId, string? Notes, List<MonthlyPrescriptionLineInput> Items);
    public sealed record MonthlyPrescriptionLineInput(int? InventoryItemId, int? MedicationId, string? DoseText, string? FrequencyText, decimal Quantity, int? UnitId, string? Notes);
    public sealed record LabSampleInput(string? Action, string? Notes);
    public sealed record InfectionChangeInput(int PatientId, int NewInfectionTypeId, string? SourceType, long? SourceRecordId, string? ReasonText);
    public sealed record ReportRunInput(string ReportCode, string? ParametersJson, string? OutputFormat, string? Notes);
}


