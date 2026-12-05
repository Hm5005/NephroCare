using System.Data;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class DoctorEndpoints
{
    public static IEndpointRouteBuilder MapDoctorEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/doctor").RequireAuthorization().WithTags("Doctor Workspace");

        group.MapGet("/workspace", GetWorkspaceAsync);
        group.MapGet("/inbox", GetInboxAsync);
        group.MapGet("/alerts", GetAlertsAsync);
        group.MapGet("/lookups", GetLookupsAsync);
        group.MapGet("/patients/{patientId:int}/clinical-dashboard", GetClinicalDashboardAsync);
        group.MapGet("/patients/{patientId:int}/trends", GetTrendsAsync);
        group.MapPost("/sessions/{sessionId:long}/actions", CreateDoctorActionAsync);

        return app;
    }

    // Polled by every open screen of a doctor (about every 30 s): what must reach the doctor at once,
    // even when the doctor's page is not open: open critical lab results and emergency-stopped sessions.
    private static async Task<IResult> GetAlertsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("DOCTOR.WORKSPACE")) return Results.Ok(new { success = true, data = new { items = Array.Empty<object>() } });
        var staffId = GetStaffId(ctx);
        var canViewAll = CanViewAllPatients(ctx);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var items = await ScopedRowsAsync(conn, staffId, canViewAll, @"
SELECT TOP 30 *
FROM (
    SELECT N'CRITICAL_LAB' AS Kind, CONCAT(N'lab-', n.LabCriticalNotificationID) AS AlertKey, n.LabCriticalNotificationID AS RefID,
           n.NotificationText AS Text, n.CreatedAt, p.PatientID, p.FullNameAr AS PatientName, p.MedicalRecordNo, lo.LabOrderID, CAST(NULL AS BIGINT) AS DialysisSessionID
    FROM lab.LabCriticalNotifications n
    INNER JOIN core.Patients p ON p.PatientID = n.PatientID
    LEFT JOIN lab.LabResults r ON r.LabResultID = n.LabResultID
    LEFT JOIN lab.LabOrderTests lot ON lot.LabOrderTestID = r.LabOrderTestID
    LEFT JOIN lab.LabOrders lo ON lo.LabOrderID = lot.LabOrderID
    WHERE n.NotificationStatus = N'OPEN'
      AND (@CanViewAll = 1 OR n.DoctorStaffID = @StaffID)
    UNION ALL
    SELECT N'EMERGENCY_STOP', CONCAT(N'stop-', ds.DialysisSessionID), ds.DialysisSessionID,
           CONCAT(N'إيقاف طارئ للجلسة ', ds.SessionNo), COALESCE(ds.ActualEndTime, ds.CreatedAt), p.PatientID, p.FullNameAr, p.MedicalRecordNo, NULL, ds.DialysisSessionID
    FROM dialysis.DialysisSessions ds
    INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
    INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
    WHERE st.StatusCode = N'EMERGENCY_STOP'
      AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID)
) a
ORDER BY CreatedAt DESC;");
        return Results.Ok(new { success = true, data = new { items } });
    }

    // "Awaiting your decision": everything that needs the doctor today, in one list.
    // Scope matches the workspace: the doctor's own sessions/patients unless they may view all.
    private static async Task<IResult> GetInboxAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("DOCTOR.WORKSPACE")) return PermissionExtensions.ForbiddenArabic();
        var staffId = GetStaffId(ctx);
        var canViewAll = CanViewAllPatients(ctx);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var openSessions = await ScopedRowsAsync(conn, staffId, canViewAll, @"
SELECT ds.DialysisSessionID, ds.SessionNo, p.PatientID, p.FullNameAr AS PatientName, p.MedicalRecordNo, st.StatusCode, ds.SessionDate,
       ds.ActualStartTime, DATEDIFF(minute, ds.ActualStartTime, COALESCE(ds.ActualEndTime, SYSDATETIME())) AS ElapsedMinutes,
       (SELECT COUNT(*) FROM dialysis.SessionReadings r WHERE r.DialysisSessionID = ds.DialysisSessionID) AS ReadingCount,
       (SELECT COUNT(*) FROM dialysis.SessionComplications c WHERE c.DialysisSessionID = ds.DialysisSessionID) AS ComplicationCount
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
-- Ended by the nurse (or stopped as an emergency) and waiting for the doctor (any day), plus today's sessions still running.
WHERE (st.StatusCode IN (N'WAITING_DOCTOR_APPROVAL', N'EMERGENCY_STOP')
       OR (st.StatusCode = N'OPEN' AND ds.SessionDate = CONVERT(date, GETDATE())))
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID)
ORDER BY CASE st.StatusCode WHEN N'EMERGENCY_STOP' THEN 0 WHEN N'WAITING_DOCTOR_APPROVAL' THEN 1 ELSE 2 END, ds.SessionDate, ds.ActualStartTime;");

        var criticalAlerts = await ScopedRowsAsync(conn, staffId, canViewAll, @"
SELECT TOP 50 n.LabCriticalNotificationID, n.NotificationText, n.CreatedAt,
       p.PatientID, p.FullNameAr AS PatientName, p.MedicalRecordNo, lo.LabOrderID
FROM lab.LabCriticalNotifications n
INNER JOIN core.Patients p ON p.PatientID = n.PatientID
LEFT JOIN lab.LabResults r ON r.LabResultID = n.LabResultID
LEFT JOIN lab.LabOrderTests lot ON lot.LabOrderTestID = r.LabOrderTestID
LEFT JOIN lab.LabOrders lo ON lo.LabOrderID = lot.LabOrderID
WHERE n.NotificationStatus = N'OPEN'
  AND (@CanViewAll = 1 OR n.DoctorStaffID = @StaffID)
ORDER BY n.CreatedAt DESC;");

        var newResults = await ScopedRowsAsync(conn, staffId, canViewAll, @"
SELECT TOP 30 lo.LabOrderID, lo.LabOrderNo, lo.ResultedAt, p.PatientID, p.FullNameAr AS PatientName, p.MedicalRecordNo,
       (SELECT COUNT(*) FROM lab.LabOrderTests t WHERE t.LabOrderID = lo.LabOrderID) AS TestCount
FROM lab.LabOrders lo
INNER JOIN core.Patients p ON p.PatientID = lo.PatientID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = lo.DialysisSessionID
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = lo.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
WHERE lo.OrderStatus = N'RESULTED'
  AND COALESCE(lo.ResultedAt, lo.OrderedAt) >= DATEADD(hour, -48, SYSDATETIME())
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID OR a.DoctorStaffID = @StaffID)
ORDER BY COALESCE(lo.ResultedAt, lo.OrderedAt) DESC;");

        return Results.Ok(new
        {
            success = true,
            data = new
            {
                openSessions,
                criticalAlerts,
                newResults,
                canApprove = ctx.User.HasPermission("SESSION.APPROVE") || ctx.User.HasPermission("SESSION.MANAGE"),
                total = openSessions.Count + criticalAlerts.Count + newResults.Count
            }
        });
    }

    private static async Task<List<Dictionary<string, object?>>> ScopedRowsAsync(SqlConnection conn, int staffId, bool canViewAll, string sql)
    {
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, sql);
        var rows = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
            for (var i = 0; i < reader.FieldCount; i++)
            {
                var name = reader.GetName(i);
                row[char.ToLowerInvariant(name[0]) + name[1..]] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            }
            rows.Add(row);
        }
        return rows;
    }

    private static async Task<IResult> GetWorkspaceAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("DOCTOR.WORKSPACE") && !ctx.User.HasPermission("DASHBOARD.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        var staffId = GetStaffId(ctx);
        var canViewAll = CanViewAllPatients(ctx);

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var summary = new DoctorWorkspaceSummary(
            await CountAssignedPatientsAsync(conn, staffId, canViewAll),
            await CountTodaySessionsAsync(conn, staffId, canViewAll),
            await CountPendingLabsAsync(conn, staffId, canViewAll),
            await CountCriticalLabsAsync(conn, staffId, canViewAll),
            await CountAbsentPatientsAsync(conn, staffId, canViewAll));

        var response = new DoctorWorkspaceResponse(
            summary,
            await LoadPatientsAsync(conn, staffId, canViewAll),
            await LoadTodaySessionsAsync(conn, staffId, canViewAll),
            await LoadPendingLabsAsync(conn, staffId, canViewAll),
            await LoadCriticalLabsAsync(conn, staffId, canViewAll));

        return Results.Ok(new { success = true, data = response });
    }

    private static async Task<IResult> GetClinicalDashboardAsync(HttpContext ctx, Db db, int patientId)
    {
        if (!ctx.User.HasPermission("DOCTOR.WORKSPACE") && !ctx.User.HasPermission("DASHBOARD.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        var staffId = GetStaffId(ctx);
        var canViewAll = CanViewAllPatients(ctx);

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        if (!canViewAll && !await DoctorCanAccessPatientAsync(conn, staffId, patientId))
            return PermissionExtensions.ForbiddenArabic();

        var patient = await LoadClinicalPatientHeaderAsync(conn, patientId);
        if (patient is null)
            return Results.NotFound(new { success = false, message = "المريض غير موجود" });

        var session = await LoadClinicalSessionAsync(conn, patientId);
        var labs = await LoadClinicalLabsAsync(conn, patientId);
        var monthly = await LoadMonthlyEvaluationAsync(conn, patientId);
        var timeline = await LoadClinicalTimelineAsync(conn, patientId);
        var analytics = await LoadClinicalAnalyticsAsync(conn, patientId);
        var alerts = BuildClinicalAlerts(patient, session, labs, analytics);

        return Results.Ok(new
        {
            success = true,
            data = new DoctorClinicalDashboard(
                patient,
                session,
                await LoadPrescriptionAsync(conn, patientId, session?.DialysisSessionId),
                labs,
                monthly,
                timeline,
                alerts,
                analytics)
        });
    }

    // Lab tests shown first in the trends tab: the ones a dialysis doctor follows monthly.
    private static readonly string[] KeyTrendTests =
    [
        "HB", "PHOSPHORUS", "CALCIUM", "POTASSIUM", "ALBUMIN", "PTH", "FERRITIN", "TSAT",
        "BLOOD_UREA", "S_CREATININE", "SODIUM", "BICARBONATE", "MAGNESIUM", "HEMATOCRIT", "CRP"
    ];

    // Values over time for one patient: numeric lab results, weight / blood pressure / UF per session, URR and Kt/V.
    private static async Task<IResult> GetTrendsAsync(HttpContext ctx, Db db, int patientId, int? months)
    {
        if (!ctx.User.HasPermission("DOCTOR.WORKSPACE") && !ctx.User.HasPermission("DASHBOARD.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        var staffId = GetStaffId(ctx);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!CanViewAllPatients(ctx) && !await DoctorCanAccessPatientAsync(conn, staffId, patientId))
            return PermissionExtensions.ForbiddenArabic();

        static decimal? Num(object? value) => value is null ? null : Convert.ToDecimal(value);
        static int KeyRank(string code) { var i = Array.IndexOf(KeyTrendTests, code); return i >= 0 ? i : KeyTrendTests.Length; }
        var span = Math.Clamp(months ?? 12, 1, 60);
        var from = DateTime.Today.AddMonths(-span);

        var labRows = await ReadRowsAsync(conn, @"
SELECT lt.TestCode, lt.TestNameAr, u.UnitCode, lt.NormalLow, lt.NormalHigh, lt.CriticalLow, lt.CriticalHigh,
       CONVERT(NVARCHAR(10), r.ResultDate, 120) AS ResultDate, r.NumericValue, r.IsCritical, r.IsAbnormal
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = lt.UnitID
WHERE r.PatientID = @PatientID
  AND r.NumericValue IS NOT NULL
  AND r.ResultDate >= @From
  AND ISNULL(r.ResultStatus, N'') NOT IN (N'CANCELLED', N'REJECTED')
ORDER BY lt.TestCode, r.ResultDate, r.LabResultID;", ("@PatientID", patientId), ("@From", from));

        var labs = labRows
            .GroupBy(r => (string)r["TestCode"]!)
            .Select(g =>
            {
                var first = g.First();
                return new
                {
                    testCode = g.Key,
                    testNameAr = (string?)first["TestNameAr"],
                    unit = (string?)first["UnitCode"],
                    normalLow = Num(first["NormalLow"]),
                    normalHigh = Num(first["NormalHigh"]),
                    criticalLow = Num(first["CriticalLow"]),
                    criticalHigh = Num(first["CriticalHigh"]),
                    points = g.Select(r => new
                    {
                        date = (string)r["ResultDate"]!,
                        value = Convert.ToDecimal(r["NumericValue"]),
                        isCritical = r["IsCritical"] is true,
                        isAbnormal = r["IsAbnormal"] is true
                    }).ToList()
                };
            })
            .OrderBy(t => KeyRank(t.testCode))
            .ThenByDescending(t => t.points.Count)
            .ThenBy(t => t.testNameAr)
            .ToList();

        // The session file records weight and blood pressure as readings: the first reading is "before",
        // the last one "after" (the session's own columns win when they are filled).
        var sessionRows = await ReadRowsAsync(conn, @"
SELECT CONVERT(NVARCHAR(10), ds.SessionDate, 120) AS SessionDate, ds.SessionNo,
       COALESCE(ds.PreWeight_Kg, fw.BodyWeight_Kg) AS PreWeight,
       COALESCE(ds.PostWeight_Kg, CASE WHEN lw.SessionReadingID <> fw.SessionReadingID THEN lw.BodyWeight_Kg END) AS PostWeight,
       COALESCE(ds.StartSystolicBP, fb.SystolicBP) AS PreSys, COALESCE(ds.StartDiastolicBP, fb.DiastolicBP) AS PreDia,
       COALESCE(ds.EndSystolicBP, CASE WHEN lb.SessionReadingID <> fb.SessionReadingID THEN lb.SystolicBP END) AS PostSys,
       COALESCE(ds.EndDiastolicBP, CASE WHEN lb.SessionReadingID <> fb.SessionReadingID THEN lb.DiastolicBP END) AS PostDia,
       ds.CalculatedUF_L AS Uf
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
OUTER APPLY (SELECT TOP 1 r.SessionReadingID, r.BodyWeight_Kg FROM dialysis.SessionReadings r
             WHERE r.DialysisSessionID = ds.DialysisSessionID AND r.BodyWeight_Kg > 0 ORDER BY r.ReadingTime, r.SessionReadingID) fw
OUTER APPLY (SELECT TOP 1 r.SessionReadingID, r.BodyWeight_Kg FROM dialysis.SessionReadings r
             WHERE r.DialysisSessionID = ds.DialysisSessionID AND r.BodyWeight_Kg > 0 ORDER BY r.ReadingTime DESC, r.SessionReadingID DESC) lw
OUTER APPLY (SELECT TOP 1 r.SessionReadingID, r.SystolicBP, r.DiastolicBP FROM dialysis.SessionReadings r
             WHERE r.DialysisSessionID = ds.DialysisSessionID AND r.SystolicBP > 0 ORDER BY r.ReadingTime, r.SessionReadingID) fb
OUTER APPLY (SELECT TOP 1 r.SessionReadingID, r.SystolicBP, r.DiastolicBP FROM dialysis.SessionReadings r
             WHERE r.DialysisSessionID = ds.DialysisSessionID AND r.SystolicBP > 0 ORDER BY r.ReadingTime DESC, r.SessionReadingID DESC) lb
WHERE ds.PatientID = @PatientID
  AND ds.SessionDate >= @From
  AND st.StatusCode NOT IN (N'PLANNED', N'CANCELLED', N'ABSENT')
ORDER BY ds.SessionDate, ds.ActualStartTime, ds.DialysisSessionID;", ("@PatientID", patientId), ("@From", from));

        var sessions = sessionRows.Select(r => new
        {
            date = (string)r["SessionDate"]!,
            sessionNo = (string?)r["SessionNo"],
            preWeight = Num(r["PreWeight"]),
            postWeight = Num(r["PostWeight"]),
            preSys = Num(r["PreSys"]),
            preDia = Num(r["PreDia"]),
            postSys = Num(r["PostSys"]),
            postDia = Num(r["PostDia"]),
            uf = Num(r["Uf"])
        }).ToList();

        var adequacyRows = await ReadRowsAsync(conn, EnterpriseEndpoints.UreaPairsCte + @"
SELECT CONVERT(NVARCHAR(10), ResultDate, 120) AS ResultDate, Urr, KtV
FROM pairs
WHERE PatientID = @PatientID AND ResultDate >= @From
ORDER BY ResultDate;", ("@PatientID", patientId), ("@From", from));
        var adequacy = adequacyRows.Select(r => new
        {
            date = (string)r["ResultDate"]!,
            urr = Num(r["Urr"]) is decimal urr ? Math.Round(urr, 1) : (decimal?)null,
            ktV = Num(r["KtV"]) is decimal ktv ? Math.Round(ktv, 2) : (decimal?)null
        }).ToList();

        var dryWeight = await ScalarAsync<decimal?>(conn, null, @"
SELECT TOP 1 DryWeight_Kg FROM dialysis.DialysisPrescriptions
WHERE PatientID = @PatientID AND IsActive = 1 AND DryWeight_Kg > 0
ORDER BY EffectiveFrom DESC, DialysisPrescriptionID DESC;", ("@PatientID", patientId));

        return Results.Ok(new
        {
            success = true,
            data = new { months = span, from = from.ToString("yyyy-MM-dd"), dryWeight, labs, sessions, adequacy }
        });
    }

    private static async Task<IResult> GetLookupsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("DOCTOR.WORKSPACE") && !ctx.User.HasPermission("DASHBOARD.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        return Results.Ok(new
        {
            success = true,
            data = new
            {
                radiologyExamTypes = await ReadRowsAsync(conn, @"
SELECT RadiologyExamTypeID AS Id, ExamCode AS Code, ExamNameAr AS Name
FROM ref.RadiologyExamTypes
WHERE IsActive=1
ORDER BY RadiologyExamTypeID;"),
                inventoryItems = await ReadRowsAsync(conn, @"
SELECT TOP 300 InventoryItemID AS Id, ItemCode AS Code, ItemNameAr AS Name
FROM inventory.InventoryItems
WHERE IsActive=1
ORDER BY ItemNameAr;")
            }
        });
    }

    private static async Task<IResult> CreateDoctorActionAsync(HttpContext ctx, Db db, long sessionId, DoctorSessionActionInput input)
    {
        if (!ctx.User.HasPermission("DOCTOR.WORKSPACE") && !ctx.User.HasPermission("SESSION.ORDERS") && !ctx.User.HasPermission("SESSION.MANAGE"))
            return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.Details))
            return Results.BadRequest(new { success = false, message = "يجب إدخال تفاصيل القرار أو الأمر الطبي" });

        var staffId = GetStaffId(ctx);
        var userId = GetUserId(ctx);
        var canViewAll = CanViewAllPatients(ctx);
        var actionType = string.IsNullOrWhiteSpace(input.ActionType) ? "NOTE" : input.ActionType.Trim().ToUpperInvariant();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var session = await ReadOneAsync(conn, (SqlTransaction)tx, @"
SELECT ds.DialysisSessionID, ds.PatientID, ds.SessionNo, ds.SessionStatusID, ds.ResponsibleDoctorID,
       p.MedicalRecordNo, p.FullNameAr
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
WHERE ds.DialysisSessionID=@SessionID;",
                ("@SessionID", sessionId));
            if (session.Count == 0)
                return Results.NotFound(new { success = false, message = "الجلسة غير موجودة" });
            if (Convert.ToInt32(session["SessionStatusID"]) != 6)
                return Results.BadRequest(new { success = false, message = "لا يمكن تنفيذ أوامر الطبيب إلا على جلسة مفتوحة" });
            var patientId = Convert.ToInt32(session["PatientID"]);
            if (!canViewAll && !await DoctorCanAccessPatientAsync(conn, staffId, patientId))
                return PermissionExtensions.ForbiddenArabic();

            var decisionId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO clinical.DoctorClinicalDecisions
(PatientID, DialysisSessionID, DoctorStaffID, DecisionType, DecisionText, RequiresFollowUp, FollowUpDate, CreatedByUserID)
OUTPUT INSERTED.DoctorClinicalDecisionID
VALUES (@PatientID, @SessionID, @DoctorStaffID, @DecisionType, @DecisionText, @RequiresFollowUp, @FollowUpDate, @UserID);",
                ("@PatientID", patientId),
                ("@SessionID", sessionId),
                ("@DoctorStaffID", staffId <= 0 ? null : staffId),
                ("@DecisionType", actionType),
                ("@DecisionText", input.Details.Trim()),
                ("@RequiresFollowUp", input.RequiresFollowUp),
                ("@FollowUpDate", input.FollowUpDate),
                ("@UserID", userId <= 0 ? null : userId));

            long? sessionOrderId = null;
            long? radiologyOrderId = null;
            if (actionType is "RADIOLOGY" or "CONSULTATION" or "PROCEDURE" or "PLAN_CHANGE")
            {
                var orderTypeId = actionType == "RADIOLOGY" ? 2 : actionType == "PLAN_CHANGE" ? 4 : 5;
                var orderNo = await Numbering.NextAsync(conn, "SESSION_ORDER", (SqlTransaction)tx);
                sessionOrderId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO dialysis.SessionOrders
(DialysisSessionID, PatientID, SessionOrderTypeID, SessionOrderStatusID, OrderNo, OrderTitle, OrderPriority, RelatedEntityName, RelatedEntityID, RequestedByStaffID, RequestedByUserID, Notes)
OUTPUT INSERTED.SessionOrderID
VALUES (@SessionID, @PatientID, @OrderTypeID, 1, @OrderNo, @Title, @Priority, N'clinical.DoctorClinicalDecisions', @DecisionID, @StaffID, @UserID, @Notes);",
                    ("@SessionID", sessionId), ("@PatientID", patientId), ("@OrderTypeID", orderTypeId),
                    ("@OrderNo", orderNo), ("@Title", input.Title ?? ActionTitle(actionType)), ("@Priority", input.PriorityCode ?? "ROUTINE"),
                    ("@DecisionID", decisionId), ("@StaffID", staffId <= 0 ? null : staffId), ("@UserID", userId <= 0 ? null : userId),
                    ("@Notes", input.Details.Trim()));

                if (actionType == "RADIOLOGY")
                {
                    if (!ctx.User.HasPermission("RADIOLOGY.ORDER.CREATE") && !ctx.User.HasPermission("RADIOLOGY.MANAGE") && !ctx.User.HasPermission("SESSION.MANAGE"))
                        return PermissionExtensions.ForbiddenArabic();
                    var examTypeId = input.RadiologyExamTypeId ?? await ScalarAsync<int?>(conn, (SqlTransaction)tx, "SELECT TOP 1 RadiologyExamTypeID FROM ref.RadiologyExamTypes WHERE IsActive=1 ORDER BY RadiologyExamTypeID");
                    if (examTypeId is null)
                        return Results.BadRequest(new { success = false, message = "لا توجد أنواع فحوصات أشعة معرفة" });

                    var radiologyNo = await Numbering.NextAsync(conn, "RADIOLOGY_ORDER", (SqlTransaction)tx);
                    radiologyOrderId = await ScalarAsync<long>(conn, (SqlTransaction)tx, @"
INSERT INTO radiology.RadiologyOrders
(SessionOrderID, RadiologyOrderNo, PatientID, DialysisSessionID, PatientMedicalRecordNoSnapshot, PatientNameSnapshot,
 OrderedByStaffID, RequestedByUserID, PriorityCode, OrderStatus, ClinicalNotes)
OUTPUT INSERTED.RadiologyOrderID
VALUES (@SessionOrderID, @RadiologyNo, @PatientID, @SessionID, @FileNo, @PatientName,
        @StaffID, @UserID, @Priority, N'ORDERED', @Notes);",
                        ("@SessionOrderID", sessionOrderId), ("@RadiologyNo", radiologyNo), ("@PatientID", patientId),
                        ("@SessionID", sessionId), ("@FileNo", session["MedicalRecordNo"]), ("@PatientName", session["FullNameAr"]),
                        ("@StaffID", staffId <= 0 ? null : staffId), ("@UserID", userId <= 0 ? null : userId),
                        ("@Priority", input.PriorityCode ?? "ROUTINE"), ("@Notes", input.Details.Trim()));
                    await ExecAsync(conn, (SqlTransaction)tx, @"
INSERT INTO radiology.RadiologyOrderExams (RadiologyOrderID, RadiologyExamTypeID, ExamStatus, Notes)
VALUES (@RadiologyOrderID, @ExamTypeID, N'ORDERED', @Notes);",
                        ("@RadiologyOrderID", radiologyOrderId), ("@ExamTypeID", examTypeId), ("@Notes", input.Details.Trim()));

                    await ExecAsync(conn, (SqlTransaction)tx, @"
UPDATE dialysis.SessionOrders
SET RelatedEntityName=N'radiology.RadiologyOrders', RelatedEntityID=@RadiologyOrderID
WHERE SessionOrderID=@SessionOrderID;",
                        ("@SessionOrderID", sessionOrderId), ("@RadiologyOrderID", radiologyOrderId));
                }
            }

            await ExecAsync(conn, (SqlTransaction)tx, @"
INSERT INTO alert.SystemIntegrationEvents
(PatientID, DialysisSessionID, EventSource, EventType, EventTitle, EventDetails, SeverityCode, IsOpen, SourceRecordID)
VALUES (@PatientID, @SessionID, N'DOCTOR', @EventType, @Title, @Details, @Severity, 1, @DecisionID);",
                ("@PatientID", patientId), ("@SessionID", sessionId), ("@EventType", actionType),
                ("@Title", input.Title ?? ActionTitle(actionType)), ("@Details", input.Details.Trim()),
                ("@Severity", (input.PriorityCode ?? "").Equals("STAT", StringComparison.OrdinalIgnoreCase) ? "HIGH" : "INFO"),
                ("@DecisionID", decisionId));

            await AuditWriter.WriteAsync(conn, ctx, "DOCTOR_SESSION_ACTION", "clinical.DoctorClinicalDecisions", decisionId.ToString(), null, $"{actionType};Session={sessionId}", (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ إجراء الطبيب وربطه بالجلسة وملف المريض", data = new { decisionId, sessionOrderId, radiologyOrderId } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<int> CountAssignedPatientsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT COUNT(DISTINCT p.PatientID)
FROM core.Patients p
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = p.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
WHERE p.PatientStatusID NOT IN (2,3,4,9,10,11)
  AND (@CanViewAll = 1 OR a.DoctorStaffID = @StaffID);");
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task<int> CountTodaySessionsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT COUNT(*)
FROM dialysis.DialysisSessions ds
WHERE ds.SessionDate = CONVERT(date, GETDATE())
  AND ds.SessionStatusID <> 4
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID);");
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task<int> CountPendingLabsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT COUNT(DISTINCT o.LabOrderID)
FROM lab.LabOrders o
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = o.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
WHERE o.OrderStatus NOT IN (N'RESULTED', N'CANCELLED')
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID OR a.DoctorStaffID = @StaffID);");
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task<int> CountCriticalLabsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT COUNT(*)
FROM lab.LabResults r
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = r.DialysisSessionID
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = r.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
WHERE r.IsCritical = 1
  AND r.ResultDate >= DATEADD(day, -14, CONVERT(date, GETDATE()))
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID OR a.DoctorStaffID = @StaffID);");
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task<int> CountAbsentPatientsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT COUNT(DISTINCT ab.PatientID)
FROM (" + ReportingSql.Absences + @") ab
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = ab.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
WHERE ab.AbsenceDate >= DATEADD(day, -30, CONVERT(date, GETDATE()))
  AND (@CanViewAll = 1 OR a.DoctorStaffID = @StaffID OR ab.DoctorStaffID = @StaffID);");
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task<IReadOnlyCollection<DoctorPatientItem>> LoadPatientsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        var result = new List<DoctorPatientItem>();
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT TOP 30 p.PatientID, p.MedicalRecordNo, p.FullNameAr, p.MobileNo,
       ps.StatusNameAr, d.FullNameAr AS DoctorName, a.StartDate
FROM core.Patients p
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = p.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
LEFT JOIN core.Staff d ON d.StaffID = a.DoctorStaffID
INNER JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
WHERE p.PatientStatusID <> 2
  AND (@CanViewAll = 1 OR a.DoctorStaffID = @StaffID)
ORDER BY p.FullNameAr;");
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorPatientItem(
                reader.GetInt32(0),
                reader.GetString(1),
                reader.GetString(2),
                ReadString(reader, 3),
                reader.GetString(4),
                ReadString(reader, 5),
                reader.IsDBNull(6) ? null : reader.GetDateTime(6)));
        }
        return result;
    }

    private static async Task<IReadOnlyCollection<DoctorSessionItem>> LoadTodaySessionsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        var result = new List<DoctorSessionItem>();
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT TOP 40 ds.DialysisSessionID, ds.SessionNo, p.PatientID, p.FullNameAr, p.MedicalRecordNo,
       ds.SessionDate, ds.PlannedStartTime, st.StatusNameAr, it.InfectionNameAr
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = ds.InfectionTypeID
WHERE ds.SessionDate = CONVERT(date, GETDATE())
  AND ds.SessionStatusID <> 4
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID)
ORDER BY ds.PlannedStartTime, ds.DialysisSessionID;");
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorSessionItem(
                reader.GetInt64(0),
                reader.GetString(1),
                reader.GetInt32(2),
                reader.GetString(3),
                reader.GetString(4),
                reader.GetDateTime(5),
                reader.IsDBNull(6) ? null : reader.GetDateTime(6).ToString("HH:mm"),
                reader.GetString(7),
                ReadString(reader, 8)));
        }
        return result;
    }

    private static async Task<IReadOnlyCollection<DoctorLabOrderItem>> LoadPendingLabsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        var result = new List<DoctorLabOrderItem>();
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT TOP 30 o.LabOrderID, o.LabOrderNo, p.PatientID, p.FullNameAr, p.MedicalRecordNo,
       ds.SessionNo, o.OrderedAt, o.OrderStatus, o.PriorityCode, COUNT(ot.LabOrderTestID)
FROM lab.LabOrders o
INNER JOIN core.Patients p ON p.PatientID = o.PatientID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = o.DialysisSessionID
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = o.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
LEFT JOIN lab.LabOrderTests ot ON ot.LabOrderID = o.LabOrderID
WHERE o.OrderStatus NOT IN (N'RESULTED', N'CANCELLED')
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID OR a.DoctorStaffID = @StaffID)
GROUP BY o.LabOrderID, o.LabOrderNo, p.PatientID, p.FullNameAr, p.MedicalRecordNo,
         ds.SessionNo, o.OrderedAt, o.OrderStatus, o.PriorityCode
ORDER BY CASE WHEN o.PriorityCode = N'STAT' THEN 0 WHEN o.PriorityCode = N'URGENT' THEN 1 ELSE 2 END, o.OrderedAt DESC;");
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorLabOrderItem(
                reader.GetInt64(0),
                reader.GetString(1),
                reader.GetInt32(2),
                reader.GetString(3),
                reader.GetString(4),
                ReadString(reader, 5),
                reader.GetDateTime(6),
                reader.GetString(7),
                reader.GetString(8),
                reader.GetInt32(9)));
        }
        return result;
    }

    private static async Task<IReadOnlyCollection<DoctorCriticalLabItem>> LoadCriticalLabsAsync(SqlConnection conn, int staffId, bool canViewAll)
    {
        var result = new List<DoctorCriticalLabItem>();
        await using var cmd = CreateScopedCommand(conn, staffId, canViewAll, @"
SELECT TOP 30 r.LabResultID, p.PatientID, p.FullNameAr, p.MedicalRecordNo,
       lt.TestNameAr, r.NumericValue, r.TextValue, r.ResultDate, r.ResultStatus
FROM lab.LabResults r
INNER JOIN core.Patients p ON p.PatientID = r.PatientID
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = r.DialysisSessionID
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = r.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
WHERE r.IsCritical = 1
  AND r.ResultDate >= DATEADD(day, -14, CONVERT(date, GETDATE()))
  AND (@CanViewAll = 1 OR ds.ResponsibleDoctorID = @StaffID OR a.DoctorStaffID = @StaffID)
ORDER BY r.ResultDate DESC, r.LabResultID DESC;");
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorCriticalLabItem(
                reader.GetInt64(0),
                reader.GetInt32(1),
                reader.GetString(2),
                reader.GetString(3),
                reader.GetString(4),
                ReadDecimal(reader, 5),
                ReadString(reader, 6),
                reader.GetDateTime(7),
                reader.GetString(8)));
        }
        return result;
    }

    private static async Task<bool> DoctorCanAccessPatientAsync(SqlConnection conn, int staffId, int patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT COUNT(1)
FROM core.PatientDoctorAssignments
WHERE PatientID = @PatientID
  AND DoctorStaffID = @StaffID
  AND IsPrimary = 1
  AND EndDate IS NULL;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        cmd.Parameters.AddWithValue("@StaffID", staffId);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync()) > 0;
    }

    private static async Task<DoctorClinicalPatientHeader?> LoadClinicalPatientHeaderAsync(SqlConnection conn, int patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 p.PatientID, p.MedicalRecordNo, p.FullNameAr, p.PhotoPath,
       CASE WHEN p.DateOfBirth IS NULL THEN NULL ELSE DATEDIFF(year, p.DateOfBirth, GETDATE()) END AS Age,
       g.GenderNameAr, p.MobileNo, ps.StatusNameAr, it.InfectionNameAr,
       COALESCE(lastSession.ScheduledDays, p.RegularDialysisDays) AS ScheduledDays,
       sh.ShiftNameAr, COALESCE(doc.FullNameAr, assigned.FullNameAr) AS DoctorName,
       CONVERT(NVARCHAR(10), p.FirstDialysisDate, 120) AS FirstDialysisDate,
       CASE WHEN p.FirstDialysisDate IS NULL THEN 0 ELSE DATEDIFF(day, p.FirstDialysisDate, GETDATE()) END AS TreatmentDays,
       CONVERT(NVARCHAR(10), lastSession.SessionDate, 120) AS LastSessionDate,
       p.QRCodeValue, m.MachineName,
       CASE WHEN m.RoomID IS NULL THEN NULL ELSE N'Room ' + CONVERT(NVARCHAR(20), m.RoomID) END AS RoomName
FROM core.Patients p
LEFT JOIN ref.Genders g ON g.GenderID = p.GenderID
LEFT JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = p.PreferredShiftTypeID
LEFT JOIN core.Staff doc ON doc.StaffID = p.SupervisingDoctorID
LEFT JOIN core.PatientDoctorAssignments a ON a.PatientID = p.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
LEFT JOIN core.Staff assigned ON assigned.StaffID = a.DoctorStaffID
OUTER APPLY (
    SELECT TOP 1 ds.SessionDate, ds.ScheduledDays, ds.MachineID
    FROM dialysis.DialysisSessions ds
    WHERE ds.PatientID = p.PatientID
    ORDER BY ds.SessionDate DESC, ds.DialysisSessionID DESC
) lastSession
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID = lastSession.MachineID
WHERE p.PatientID = @PatientID;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        return new DoctorClinicalPatientHeader(
            reader.GetInt32(0),
            reader.GetString(1),
            reader.GetString(2),
            ReadString(reader, 3),
            reader.IsDBNull(4) ? null : reader.GetInt32(4),
            ReadString(reader, 5),
            ReadString(reader, 6),
            ReadString(reader, 7),
            ReadString(reader, 8),
            ReadString(reader, 9),
            ReadString(reader, 10),
            ReadString(reader, 11),
            ReadString(reader, 12),
            reader.IsDBNull(13) ? 0 : reader.GetInt32(13),
            ReadString(reader, 14),
            ReadString(reader, 15),
            ReadString(reader, 16),
            ReadString(reader, 17));
    }

    private static async Task<DoctorClinicalSession?> LoadClinicalSessionAsync(SqlConnection conn, int patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 ds.DialysisSessionID, ds.SessionNo, CONVERT(NVARCHAR(10), ds.SessionDate, 120), st.StatusNameAr,
       CASE WHEN ds.SessionStatusID=6 THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS IsOpen,
       CASE WHEN ds.SessionStatusID IN (3,4,8,9) THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS IsLocked,
       CONVERT(NVARCHAR(5), ds.PlannedStartTime, 108), CONVERT(NVARCHAR(5), ds.ActualStartTime, 108),
       CONVERT(NVARCHAR(5), ds.ActualEndTime, 108),
       ISNULL(pr.DialysisTimeMinutes, 240) AS DialysisTimeMinutes,
       CASE WHEN ds.ActualStartTime IS NULL THEN 0 ELSE DATEDIFF(minute, ds.ActualStartTime, ISNULL(ds.ActualEndTime, SYSDATETIME())) END AS ElapsedMinutes,
       ds.PreWeight_Kg, ds.PostWeight_Kg, pr.UFGoal_L, ds.CalculatedUF_L, pr.BFR_ML_Min, pr.UFRate_ML_Hour,
       COALESCE(latest.SystolicBP, ds.StartSystolicBP, ds.EndSystolicBP) AS LatestSystolicBP,
       COALESCE(latest.DiastolicBP, ds.StartDiastolicBP, ds.EndDiastolicBP) AS LatestDiastolicBP,
       latest.Pulse, latest.SPO2, latest.Temperature_C, latest.VP,
       CASE WHEN st.StatusCode = N'WAITING_DOCTOR_APPROVAL' THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS IsAwaitingApproval
FROM dialysis.DialysisSessions ds
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
LEFT JOIN dialysis.DialysisPrescriptions pr ON pr.DialysisPrescriptionID = ds.DialysisPrescriptionID
OUTER APPLY (
    SELECT TOP 1 r.SystolicBP, r.DiastolicBP, r.Pulse, r.SPO2, r.Temperature_C, r.VP
    FROM dialysis.SessionReadings r
    WHERE r.DialysisSessionID = ds.DialysisSessionID
    ORDER BY r.ReadingTime DESC, r.SessionReadingID DESC
) latest
WHERE ds.PatientID = @PatientID
ORDER BY CASE WHEN ds.SessionDate = CONVERT(date, GETDATE()) THEN 0 ELSE 1 END,
         ds.SessionDate DESC, ds.DialysisSessionID DESC;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        var awaitingApproval = reader.GetBoolean(reader.GetOrdinal("IsAwaitingApproval"));
        var sessionId = reader.GetInt64(0);
        var sessionNo = reader.GetString(1);
        var sessionDate = reader.GetString(2);
        var statusName = ReadString(reader, 3);
        var isOpen = reader.GetBoolean(4);
        var isLocked = reader.GetBoolean(5);
        var plannedStartTime = ReadString(reader, 6);
        var actualStartTime = ReadString(reader, 7);
        var actualEndTime = ReadString(reader, 8);
        var dialysisTime = reader.GetInt32(9);
        var elapsed = Math.Max(0, reader.IsDBNull(10) ? 0 : reader.GetInt32(10));
        var remaining = Math.Max(0, dialysisTime - elapsed);
        var progress = dialysisTime <= 0 ? 0 : Math.Clamp((int)Math.Round(elapsed * 100m / dialysisTime), 0, 100);
        var preWeight = ReadDecimal(reader, 11);
        var postWeight = ReadDecimal(reader, 12);
        var ufGoal = ReadDecimal(reader, 13);
        var ufRemoved = ReadDecimal(reader, 14);
        var bfr = ReadInt(reader, 15);
        var ufRate = ReadInt(reader, 16);
        var latestSystolic = ReadInt(reader, 17);
        var latestDiastolic = ReadInt(reader, 18);
        var pulse = ReadInt(reader, 19);
        var spo2 = ReadInt(reader, 20);
        var temperature = ReadDecimal(reader, 21);
        var vp = ReadInt(reader, 22);
        await reader.DisposeAsync();

        var readings = await LoadClinicalReadingsAsync(conn, sessionId);
        var medications = await LoadClinicalMedicationsAsync(conn, sessionId);

        return new DoctorClinicalSession(
            sessionId,
            sessionNo,
            sessionDate,
            statusName,
            isOpen,
            isLocked,
            plannedStartTime,
            actualStartTime,
            actualEndTime,
            dialysisTime,
            elapsed,
            remaining,
            progress,
            preWeight,
            postWeight,
            ufGoal,
            ufRemoved,
            bfr,
            ufRate,
            latestSystolic,
            latestDiastolic,
            pulse,
            spo2,
            temperature,
            vp,
            readings,
            medications,
            awaitingApproval);
    }

    private static async Task<IReadOnlyCollection<DoctorClinicalReading>> LoadClinicalReadingsAsync(SqlConnection conn, long sessionId)
    {
        var result = new List<DoctorClinicalReading>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 12 CONVERT(NVARCHAR(5), ReadingTime, 108), ReadingHourNo, BodyWeight_Kg, SystolicBP, DiastolicBP,
       BFR_ML_Min, VP, UFRate_ML_Hour, Temperature_C, Pulse, SPO2, Comments
FROM dialysis.SessionReadings
WHERE DialysisSessionID = @SessionID
ORDER BY ReadingTime, SessionReadingID;";
        cmd.Parameters.AddWithValue("@SessionID", sessionId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorClinicalReading(
                ReadString(reader, 0),
                ReadInt(reader, 1),
                ReadDecimal(reader, 2),
                ReadInt(reader, 3),
                ReadInt(reader, 4),
                ReadInt(reader, 5),
                ReadInt(reader, 6),
                ReadInt(reader, 7),
                ReadDecimal(reader, 8),
                ReadInt(reader, 9),
                ReadInt(reader, 10),
                ReadString(reader, 11)));
        }
        return result;
    }

    private static async Task<IReadOnlyCollection<DoctorClinicalMedication>> LoadClinicalMedicationsAsync(SqlConnection conn, long sessionId)
    {
        var result = new List<DoctorClinicalMedication>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 10 sm.MedicationName, sm.DoseText, r.RouteNameAr, CONVERT(NVARCHAR(16), sm.GivenAt, 120), sm.Notes
FROM dialysis.SessionMedications sm
LEFT JOIN ref.MedicationRoutes r ON r.RouteID = sm.RouteID
WHERE sm.DialysisSessionID = @SessionID
ORDER BY sm.GivenAt, sm.SessionMedicationID;";
        cmd.Parameters.AddWithValue("@SessionID", sessionId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorClinicalMedication(
                reader.GetString(0),
                ReadString(reader, 1),
                ReadString(reader, 2),
                ReadString(reader, 3),
                ReadString(reader, 4)));
        }
        return result;
    }

    private static async Task<DoctorClinicalPrescription?> LoadPrescriptionAsync(SqlConnection conn, int patientId, long? sessionId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 pr.DialysisTimeMinutes, pr.DialyzerType, pr.NeedleSize, pr.BFR_ML_Min, pr.UFGoal_L,
       pr.UFRate_ML_Hour, pr.DryWeight_Kg, pr.TotalHeparinDose, pr.ExtracorporealDose, pr.InfusionDose,
       pr.TotalHeparinVolumeML, pr.ErythropoietinName, pr.ErythropoietinWeeklyDose, pr.IsApproved, pr.Notes
FROM dialysis.DialysisPrescriptions pr
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisPrescriptionID = pr.DialysisPrescriptionID
WHERE (@SessionID IS NOT NULL AND ds.DialysisSessionID = @SessionID)
   OR (@SessionID IS NULL AND pr.PatientID = @PatientID AND pr.IsActive = 1)
ORDER BY pr.EffectiveFrom DESC, pr.DialysisPrescriptionID DESC;";
        cmd.Parameters.AddWithValue("@SessionID", sessionId is null ? DBNull.Value : sessionId);
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;
        return new DoctorClinicalPrescription(
            ReadInt(reader, 0),
            ReadString(reader, 1),
            ReadString(reader, 2),
            ReadInt(reader, 3),
            ReadDecimal(reader, 4),
            ReadInt(reader, 5),
            ReadDecimal(reader, 6),
            ReadDecimal(reader, 7),
            ReadDecimal(reader, 8),
            ReadDecimal(reader, 9),
            ReadDecimal(reader, 10),
            ReadString(reader, 11),
            ReadDecimal(reader, 12),
            reader.GetBoolean(13),
            ReadString(reader, 14));
    }

    private static async Task<IReadOnlyCollection<DoctorClinicalLabResult>> LoadClinicalLabsAsync(SqlConnection conn, int patientId)
    {
        var result = new List<DoctorClinicalLabResult>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
WITH ranked AS (
    SELECT lt.TestCode, lt.TestNameAr, r.ResultDate, r.NumericValue, r.TextValue, r.IsCritical, r.IsAbnormal,
           r.ResultStatus, r.InterpretationText, c.CategoryNameAr,
           ROW_NUMBER() OVER (PARTITION BY lt.TestCode ORDER BY r.ResultDate DESC, r.LabResultID DESC) AS rn
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    INNER JOIN ref.LabTestCategories c ON c.LabTestCategoryID = lt.LabTestCategoryID
    WHERE r.PatientID = @PatientID
)
SELECT TOP 30 TestCode, TestNameAr, CONVERT(NVARCHAR(10), ResultDate, 120), NumericValue, TextValue,
       IsCritical, IsAbnormal, ResultStatus, InterpretationText, CategoryNameAr
FROM ranked
WHERE rn = 1
ORDER BY CASE WHEN IsCritical = 1 THEN 0 WHEN IsAbnormal = 1 THEN 1 ELSE 2 END, TestNameAr;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorClinicalLabResult(
                reader.GetString(0),
                reader.GetString(1),
                ReadString(reader, 2),
                ReadDecimal(reader, 3),
                ReadString(reader, 4),
                reader.GetBoolean(5),
                reader.GetBoolean(6),
                ReadString(reader, 7),
                ReadString(reader, 8),
                reader.GetString(9)));
        }
        return result;
    }

    private static async Task<DoctorClinicalMonthlyEvaluation?> LoadMonthlyEvaluationAsync(SqlConnection conn, int patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 CONVERT(NVARCHAR(10), EvaluationDate, 120), GeneralExam, CardiovascularExam, AVFExam,
       RespiratoryExam, CNSExam, PsychologicalStatus, MusculoskeletalExam, DoctorNotes, ClinicalRiskScore
FROM clinical.MonthlyEvaluations
WHERE PatientID = @PatientID
ORDER BY EvaluationDate DESC, MonthlyEvaluationID DESC;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;
        return new DoctorClinicalMonthlyEvaluation(
            reader.GetString(0),
            ReadString(reader, 1),
            ReadString(reader, 2),
            ReadString(reader, 3),
            ReadString(reader, 4),
            ReadString(reader, 5),
            ReadString(reader, 6),
            ReadString(reader, 7),
            ReadString(reader, 8),
            ReadDecimal(reader, 9));
    }

    private static async Task<IReadOnlyCollection<DoctorClinicalTimelineItem>> LoadClinicalTimelineAsync(SqlConnection conn, int patientId)
    {
        var result = new List<DoctorClinicalTimelineItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 40 CONVERT(NVARCHAR(16), EventAt, 120), EventType, Title, Details, Severity
FROM (
    SELECT ds.SessionDate AS EventAt, N'SESSION' AS EventType, N'جلسة غسيل' AS Title,
           ds.SessionNo + N' - ' + ISNULL(st.StatusNameAr, N'') AS Details,
           CASE WHEN ds.EmergencyOccurred = 1 THEN N'critical' ELSE N'normal' END AS Severity
    FROM dialysis.DialysisSessions ds
    LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
    WHERE ds.PatientID = @PatientID
    UNION ALL
    SELECT CAST(r.ResultDate AS DATETIME2(0)), N'LAB', lt.TestNameAr,
           COALESCE(CONVERT(NVARCHAR(50), r.NumericValue), r.TextValue, r.InterpretationText),
           CASE WHEN r.IsCritical = 1 THEN N'critical' WHEN r.IsAbnormal = 1 THEN N'warning' ELSE N'normal' END
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    WHERE r.PatientID = @PatientID
    UNION ALL
    SELECT VisitDateTime, N'VISIT', ISNULL(VisitType, N'زيارة سريرية'), COALESCE(DoctorNotes, Recommendations, ClinicalFindings), N'normal'
    FROM clinical.PatientVisits
    WHERE PatientID = @PatientID
    UNION ALL
    SELECT d.CreatedAt, N'DOCTOR_DECISION',
           CASE d.DecisionType
                WHEN N'RADIOLOGY' THEN N'طلب أشعة'
                WHEN N'CONSULTATION' THEN N'طلب استشارة'
                WHEN N'PLAN_CHANGE' THEN N'تعديل خطة علاج'
                WHEN N'PRESCRIPTION' THEN N'وصفة علاجية'
                ELSE N'قرار طبي'
           END,
           d.DecisionText,
           CASE WHEN d.RequiresFollowUp=1 THEN N'warning' ELSE N'normal' END
    FROM clinical.DoctorClinicalDecisions d
    WHERE d.PatientID=@PatientID
    UNION ALL
    SELECT ro.OrderedAt, N'RADIOLOGY', N'طلب أشعة',
           ro.RadiologyOrderNo + N' - ' + ISNULL(ro.ClinicalNotes,N''),
           CASE WHEN ro.PriorityCode IN (N'STAT',N'URGENT') THEN N'warning' ELSE N'normal' END
    FROM radiology.RadiologyOrders ro
    WHERE ro.PatientID=@PatientID
) x
ORDER BY EventAt DESC;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new DoctorClinicalTimelineItem(
                reader.GetString(0),
                reader.GetString(1),
                reader.GetString(2),
                ReadString(reader, 3),
                reader.GetString(4)));
        }
        return result;
    }

    private static async Task<DoctorClinicalAnalytics> LoadClinicalAnalyticsAsync(SqlConnection conn, int patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT
    SUM(CASE WHEN ds.SessionDate >= DATEADD(day, -30, CONVERT(date, GETDATE())) THEN 1 ELSE 0 END) AS SessionsLast30,
    SUM(CASE WHEN sst.StatusCode = N'EMERGENCY_STOP' THEN 1 ELSE 0 END)
      + (SELECT COUNT(*) FROM (" + ReportingSql.Absences + @") ab
         WHERE ab.PatientID = @PatientID AND ab.AbsenceDate >= DATEADD(day, -30, CONVERT(date, GETDATE()))) AS MissedSessions,
    AVG(CAST(ds.CalculatedUF_L AS DECIMAL(18,4))) AS AvgUF,
    AVG(CAST(COALESCE(sr.SystolicBP, ds.StartSystolicBP, ds.EndSystolicBP) AS DECIMAL(18,4))) AS AvgSys,
    AVG(CAST(COALESCE(sr.DiastolicBP, ds.StartDiastolicBP, ds.EndDiastolicBP) AS DECIMAL(18,4))) AS AvgDia
FROM dialysis.DialysisSessions ds
LEFT JOIN ref.DialysisSessionStatuses sst ON sst.SessionStatusID = ds.SessionStatusID
LEFT JOIN ref.PatientAttendanceStatuses ats ON ats.AttendanceStatusID = ds.AttendanceStatusID
OUTER APPLY (
    SELECT TOP 1 SystolicBP, DiastolicBP
    FROM dialysis.SessionReadings r
    WHERE r.DialysisSessionID = ds.DialysisSessionID
    ORDER BY r.ReadingTime DESC, r.SessionReadingID DESC
) sr
WHERE ds.PatientID = @PatientID
  AND ds.SessionDate >= DATEADD(day, -30, CONVERT(date, GETDATE()));";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        var sessions = 0;
        var missed = 0;
        decimal? avgUf = null;
        decimal? avgSys = null;
        decimal? avgDia = null;
        if (await reader.ReadAsync())
        {
            sessions = reader.IsDBNull(0) ? 0 : Convert.ToInt32(reader.GetValue(0));
            missed = reader.IsDBNull(1) ? 0 : Convert.ToInt32(reader.GetValue(1));
            avgUf = ReadDecimal(reader, 2);
            avgSys = ReadDecimal(reader, 3);
            avgDia = ReadDecimal(reader, 4);
        }
        await reader.DisposeAsync();

        await using var labCmd = conn.CreateCommand();
        labCmd.CommandText = @"
SELECT COUNT(*)
FROM lab.LabResults
WHERE PatientID = @PatientID
  AND IsCritical = 1
  AND ResultDate >= DATEADD(day, -30, CONVERT(date, GETDATE()));";
        labCmd.Parameters.AddWithValue("@PatientID", patientId);
        var criticalLabs = Convert.ToInt32(await labCmd.ExecuteScalarAsync());
        var adherence = sessions + missed == 0 ? 100 : Math.Round((sessions - missed) * 100m / (sessions + missed), 1);
        return new DoctorClinicalAnalytics(sessions, missed, criticalLabs, avgUf, avgSys, avgDia, adherence);
    }

    private static IReadOnlyCollection<DoctorClinicalAlert> BuildClinicalAlerts(
        DoctorClinicalPatientHeader patient,
        DoctorClinicalSession? session,
        IReadOnlyCollection<DoctorClinicalLabResult> labs,
        DoctorClinicalAnalytics analytics)
    {
        var alerts = new List<DoctorClinicalAlert>();
        foreach (var lab in labs.Where(x => x.IsCritical).Take(6))
            alerts.Add(new DoctorClinicalAlert("LAB", $"{lab.TestNameAr} Critical", $"{lab.NumericValue?.ToString("0.####") ?? lab.TextValue ?? "-"} - {lab.ResultDate}", "critical"));

        if (session?.LatestSystolicBp is < 90)
            alerts.Add(new DoctorClinicalAlert("VITAL", "انخفاض ضغط أثناء الجلسة", $"{session.LatestSystolicBp}/{session.LatestDiastolicBp}", "critical"));
        if (session?.Spo2 is < 90)
            alerts.Add(new DoctorClinicalAlert("VITAL", "انخفاض الأكسجين", $"SPO2 {session.Spo2}%", "critical"));
        if (session?.UfGoalL is not null && session.UfRemovedL is not null && session.UfRemovedL > session.UfGoalL * 1.15m)
            alerts.Add(new DoctorClinicalAlert("UF", "UF Excess", $"UF Removed {session.UfRemovedL:0.##}L / Goal {session.UfGoalL:0.##}L", "warning"));
        if (!string.IsNullOrWhiteSpace(patient.InfectionStatus) && !patient.InfectionStatus.Contains("سلبي"))
            alerts.Add(new DoctorClinicalAlert("INFECTION", "Infection Alert", patient.InfectionStatus!, "warning"));
        if (analytics.MissedSessions > 0)
            alerts.Add(new DoctorClinicalAlert("ADHERENCE", "Missed Sessions", $"{analytics.MissedSessions} خلال آخر 30 يوم", "warning"));

        return alerts;
    }

    private static SqlCommand CreateScopedCommand(SqlConnection conn, int staffId, bool canViewAll, string commandText)
    {
        var cmd = conn.CreateCommand();
        cmd.CommandText = commandText;
        cmd.Parameters.AddWithValue("@StaffID", staffId);
        cmd.Parameters.AddWithValue("@CanViewAll", canViewAll ? 1 : 0);
        return cmd;
    }

    private static bool CanViewAllPatients(HttpContext ctx)
    {
        return ctx.User.HasPermission("PATIENT.VIEW.ALL")
            || ctx.User.IsInRole("ADMIN")
            || ctx.User.IsInRole("MANAGEMENT")
            || !ctx.User.IsInRole("DOCTOR");
    }

    private static int GetStaffId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("staff_id")?.Value ?? "0");
    private static int GetUserId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");

    private static string ActionTitle(string actionType) => actionType switch
    {
        "RADIOLOGY" => "طلب أشعة",
        "CONSULTATION" => "طلب استشارة",
        "PLAN_CHANGE" => "تعديل خطة علاج",
        "PRESCRIPTION" => "وصفة علاجية",
        "FOLLOW_UP" => "متابعة لاحقة",
        _ => "قرار طبي"
    };

    private static void Add(SqlCommand cmd, string name, object? value)
    {
        cmd.Parameters.AddWithValue(name, value switch
        {
            null => DBNull.Value,
            DateOnly d => d.ToDateTime(TimeOnly.MinValue),
            _ => value
        });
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

    private static async Task<int> ExecAsync(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var p in parameters) Add(cmd, p.Name, p.Value);
        return await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<Dictionary<string, object?>> ReadOneAsync(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        var rows = await ReadRowsAsync(conn, tx, sql, parameters);
        return rows.FirstOrDefault() ?? new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
    }

    private static Task<List<Dictionary<string, object?>>> ReadRowsAsync(SqlConnection conn, string sql, params (string Name, object? Value)[] parameters)
        => ReadRowsAsync(conn, null, sql, parameters);

    private static async Task<List<Dictionary<string, object?>>> ReadRowsAsync(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var p in parameters) Add(cmd, p.Name, p.Value);
        var rows = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
            for (var i = 0; i < reader.FieldCount; i++)
                row[reader.GetName(i)] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            rows.Add(row);
        }
        return rows;
    }

    private static string? ReadString(SqlDataReader reader, int index) => reader.IsDBNull(index) ? null : reader.GetString(index);
    private static decimal? ReadDecimal(SqlDataReader reader, int index) => reader.IsDBNull(index) ? null : reader.GetDecimal(index);
    private static int? ReadInt(SqlDataReader reader, int index) => reader.IsDBNull(index) ? null : Convert.ToInt32(reader.GetValue(index));

    private sealed record DoctorSessionActionInput(
        string? ActionType,
        string? Title,
        string Details,
        string? PriorityCode,
        int? RadiologyExamTypeId,
        bool RequiresFollowUp,
        DateOnly? FollowUpDate);
}
