using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

/// <summary>
/// The patients' dialysis schedule over a period (a week, a month): one row per patient per day they are due,
/// computed from their treatment group's days (the same rule as the daily attendance board), plus any session held
/// on a day outside the group's days. Past days carry what happened (attended, absent, completed, not recorded);
/// future days are "scheduled". The responsible doctor is the group's supervising doctor, else the doctor on the
/// patient file (the same rule as the patient list). Doctors limited to their own patients only see their own.
/// </summary>
public static class ScheduleEndpoints
{
    public const int MaxDays = 93;

    public static IEndpointRouteBuilder MapScheduleEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/schedule").RequireAuthorization().WithTags("Schedule");
        group.MapGet("/calendar", GetCalendarAsync);
        return app;
    }

    private static readonly string[] ViewPermissions =
        ["SESSION.TODAY", "SESSION.VIEW", "SCHEDULING.MANAGE", "DOCTOR.WORKSPACE", "REPORT.VIEW", "REPORT.EXECUTIVE"];

    private static int StaffId(HttpContext ctx) => int.TryParse(ctx.User.FindFirst("staff_id")?.Value, out var id) ? id : 0;

    /// <summary>A doctor without access to all patients sees only their own; everyone else may pick a doctor.</summary>
    public static int? DoctorScope(HttpContext ctx, int? requestedDoctorId, bool mine = false)
    {
        var limited = ctx.User.IsInRole("DOCTOR") && !ctx.User.HasPermission("PATIENT.VIEW.ALL")
            && !ctx.User.IsInRole("ADMIN") && !ctx.User.IsInRole("MANAGEMENT");
        if (limited || mine) return StaffId(ctx) > 0 ? StaffId(ctx) : -1;
        return requestedDoctorId is > 0 ? requestedDoctorId : null;
    }

    private static async Task<IResult> GetCalendarAsync(HttpContext ctx, Db db, DateOnly? from, DateOnly? to,
        int? doctorId, int? treatmentGroupId, int? shiftTypeId, bool? mine)
    {
        if (!ViewPermissions.Any(ctx.User.HasPermission)) return PermissionExtensions.ForbiddenArabic();
        var start = from ?? DateOnly.FromDateTime(DateTime.Today);
        var end = to ?? start.AddDays(6);
        if (end < start) return Results.BadRequest(new { success = false, message = "تاريخ النهاية يجب أن يكون بعد تاريخ البداية" });
        if (end.DayNumber - start.DayNumber + 1 > MaxDays)
            return Results.BadRequest(new { success = false, message = $"أقصى مدة للجدول {MaxDays} يوماً" });

        var scopedDoctor = DoctorScope(ctx, doctorId, mine == true);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await LoadAsync(conn, start, end, scopedDoctor, treatmentGroupId, shiftTypeId);

        // Filter choices: the active groups (with their doctor and shift) and the doctors responsible for patients.
        var groups = await ReadAsync(conn, @"
SELECT tg.TreatmentGroupID AS TreatmentGroupId, tg.GroupNameAr, tg.ScheduledDays, tg.ShiftTypeID AS ShiftTypeId, sh.ShiftNameAr, tg.StartTime,
       tg.SupervisingDoctorID AS SupervisingDoctorId, doc.FullNameAr AS DoctorName
FROM dialysis.TreatmentGroups tg
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = tg.ShiftTypeID
LEFT JOIN core.Staff doc ON doc.StaffID = tg.SupervisingDoctorID
WHERE tg.IsActive = 1
ORDER BY sh.SortOrder, tg.StartTime, tg.GroupNameAr;");
        var doctors = await ReadAsync(conn, @"
SELECT DISTINCT doc.StaffID AS StaffId, doc.FullNameAr
FROM core.Patients p
INNER JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID AND tg.IsActive = 1
INNER JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
WHERE p.PatientStatusID NOT IN (3,4,9,10,11)
  AND (@DoctorID IS NULL OR doc.StaffID = @DoctorID)
ORDER BY doc.FullNameAr;", ("@DoctorID", scopedDoctor));

        return Results.Ok(new
        {
            success = true,
            data = new
            {
                from = start.ToString("yyyy-MM-dd"),
                to = end.ToString("yyyy-MM-dd"),
                today = DateTime.Today.ToString("yyyy-MM-dd"),
                doctorId = scopedDoctor,
                rows,
                groups,
                doctors
            }
        });
    }

    /// <summary>One row per patient per due day (plus sessions held on other days), with the day's outcome.</summary>
    public static async Task<List<Dictionary<string, object?>>> LoadAsync(SqlConnection conn, DateOnly from, DateOnly to,
        int? doctorId, int? treatmentGroupId = null, int? shiftTypeId = null)
    {
        if (to.DayNumber - from.DayNumber + 1 > MaxDays) to = from.AddDays(MaxDays - 1);
        var rows = await ReadAsync(conn, CalendarSql,
            ("@From", from.ToDateTime(TimeOnly.MinValue)), ("@To", to.ToDateTime(TimeOnly.MinValue)),
            ("@Today", DateTime.Today), ("@DoctorID", doctorId), ("@TreatmentGroupID", treatmentGroupId), ("@ShiftTypeID", shiftTypeId));
        foreach (var row in rows)
        {
            var code = Convert.ToString(row.GetValueOrDefault("statusCode")) ?? "";
            if (code == "CHECKED_IN") row["statusCode"] = code = "PRESENT";
            row["statusName"] = StatusName(code);
            if (row.GetValueOrDefault("scheduleDate") is DateTime d) row["scheduleDate"] = d.ToString("yyyy-MM-dd");
            if (row.GetValueOrDefault("startTime") is TimeSpan t) row["startTime"] = t.ToString(@"hh\:mm");
        }
        return rows;
    }

    public static string StatusName(string code) => code switch
    {
        "COMPLETED" => "أكمل الجلسة",
        "PRESENT" => "حاضر",
        "ABSENT_EXCUSED" => "غائب بعذر",
        "ABSENT_UNEXCUSED" => "غائب بدون عذر",
        "ABSENT" => "غائب",
        "CANCELLED" => "ملغاة",
        "PENDING" => "بانتظار التحديد",
        "NOT_RECORDED" => "لم يُسجَّل",
        _ => "مجدول"
    };

    // 1900-01-01 was a Monday, so DATEDIFF(day, '19000101', d) % 7 gives the weekday without depending on DATEFIRST.
    private const string CalendarSql = @"
;WITH d AS
(
    SELECT CAST(@From AS date) AS D
    UNION ALL
    SELECT DATEADD(day, 1, D) FROM d WHERE D < CAST(@To AS date)
),
dn AS
(
    SELECT D,
           CASE DATEDIFF(day, CAST('19000101' AS date), D) % 7
               WHEN 0 THEN N'الاثنين' WHEN 1 THEN N'الثلاثاء' WHEN 2 THEN N'الأربعاء' WHEN 3 THEN N'الخميس'
               WHEN 4 THEN N'الجمعة' WHEN 5 THEN N'السبت' ELSE N'الأحد' END AS DayName
    FROM d
),
pt AS
(
    SELECT p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName,
           tg.TreatmentGroupID, tg.GroupNameAr, tg.ScheduledDays, tg.GroupStartDate,
           tg.ShiftTypeID, sh.ShiftNameAr, COALESCE(sh.SortOrder, 99) AS ShiftSort, tg.StartTime,
           doc.StaffID AS DoctorStaffID, COALESCE(doc.FullNameAr, N'بدون طبيب') AS DoctorName
    FROM core.Patients p
    INNER JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
    LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
    LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = tg.ShiftTypeID
    WHERE p.PatientStatusID NOT IN (3,4,9,10,11)
      AND tg.IsActive = 1
      AND (@DoctorID IS NULL OR doc.StaffID = @DoctorID)
      AND (@TreatmentGroupID IS NULL OR tg.TreatmentGroupID = @TreatmentGroupID)
      AND (@ShiftTypeID IS NULL OR tg.ShiftTypeID = @ShiftTypeID)
),
x AS
(
    SELECT dn.D, dn.DayName, pt.PatientID, CAST(0 AS bit) AS IsExtra
    FROM dn
    INNER JOIN pt ON pt.ScheduledDays LIKE N'%' + dn.DayName + N'%'
                 AND (pt.GroupStartDate IS NULL OR pt.GroupStartDate <= dn.D)
    UNION
    SELECT dn.D, dn.DayName, pt.PatientID, CAST(1 AS bit)
    FROM dialysis.DialysisSessions ds
    INNER JOIN dn ON dn.D = ds.SessionDate
    INNER JOIN pt ON pt.PatientID = ds.PatientID
    INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
    WHERE st.StatusCode <> N'CANCELLED'
      AND NOT (pt.ScheduledDays LIKE N'%' + dn.DayName + N'%' AND (pt.GroupStartDate IS NULL OR pt.GroupStartDate <= dn.D))
)
SELECT x.D AS ScheduleDate, x.DayName, x.IsExtra,
       pt.PatientID AS PatientId, pt.MedicalRecordNo, pt.PatientName, pt.TreatmentGroupID AS TreatmentGroupId, pt.GroupNameAr, pt.ScheduledDays,
       pt.ShiftTypeID AS ShiftTypeId, pt.ShiftNameAr, pt.ShiftSort, pt.StartTime, pt.DoctorStaffID AS DoctorStaffId, pt.DoctorName,
       CASE
           WHEN da.AttendanceStatusCode = N'COMPLETED' OR ss.StatusCode IN (N'COMPLETED', N'APPROVED') THEN N'COMPLETED'
           WHEN da.AttendanceStatusCode IS NOT NULL AND da.AttendanceStatusCode <> N'PENDING' THEN da.AttendanceStatusCode
           WHEN ss.StatusCode = N'CANCELLED' THEN N'CANCELLED'
           WHEN ss.StatusCode = N'ABSENT' THEN N'ABSENT'
           WHEN os.DialysisSessionID IS NOT NULL THEN N'PRESENT'
           WHEN x.D > CAST(@Today AS date) THEN N'SCHEDULED'
           WHEN x.D = CAST(@Today AS date) THEN N'PENDING'
           ELSE N'NOT_RECORDED'
       END AS StatusCode,
       os.DialysisSessionID AS DialysisSessionId, os.SessionNo, m.MachineCode, da.AbsenceReason
FROM x
INNER JOIN pt ON pt.PatientID = x.PatientID
LEFT JOIN dialysis.PatientDailyAttendance da ON da.PatientID = x.PatientID AND da.AttendanceDate = x.D
OUTER APPLY
(
    SELECT TOP 1 ds.DialysisSessionID, ds.SessionNo, ds.MachineID, ds.SessionStatusID
    FROM dialysis.DialysisSessions ds
    WHERE ds.PatientID = x.PatientID AND ds.SessionDate = x.D
    ORDER BY ds.DialysisSessionID DESC
) os
LEFT JOIN ref.DialysisSessionStatuses ss ON ss.SessionStatusID = os.SessionStatusID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID = os.MachineID
ORDER BY x.D, pt.ShiftSort, pt.StartTime, pt.GroupNameAr, pt.PatientName
OPTION (MAXRECURSION 400);";

    private static async Task<List<Dictionary<string, object?>>> ReadAsync(SqlConnection conn, string sql, params (string Name, object? Value)[] args)
    {
        var result = new List<Dictionary<string, object?>>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        foreach (var (name, value) in args) cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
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
