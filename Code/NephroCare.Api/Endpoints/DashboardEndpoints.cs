using Microsoft.AspNetCore.Authorization;
using NephroCare.Api.Infrastructure;

namespace NephroCare.Api.Endpoints;

public static class DashboardEndpoints
{
    public static IEndpointRouteBuilder MapDashboardEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/dashboard").RequireAuthorization().WithTags("Dashboard");

        group.MapGet("/summary", async (Db db) =>
        {
            await using var conn = db.CreateConnection();
            await conn.OpenAsync();
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = @"
SELECT
    (SELECT COUNT(*) FROM core.Patients WHERE PatientStatusID = 1) AS ActivePatients,
    (SELECT COUNT(*) FROM dialysis.DialysisSessions WHERE SessionDate = CONVERT(date, GETDATE())) AS TodaySessions,
    (SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE IsActive = 1) AS Machines,
    (SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE DeviceStatusID IN (3,4)) AS StoppedMachines,
    (SELECT COUNT(*) FROM lab.LabResults WHERE IsCritical = 1 AND ResultDate >= DATEADD(day,-7,CONVERT(date, GETDATE()))) AS CriticalLabs,
    (SELECT COUNT(*) FROM alert.Alerts WHERE IsAcknowledged = 0) AS OpenAlerts,
    (SELECT COUNT(*) FROM core.Patients WHERE CurrentInfectionTypeID <> 1 AND PatientStatusID = 1) AS InfectionPatients,
    (SELECT COUNT(*) FROM dialysis.DialysisSessions ds INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
      WHERE st.StatusCode IN (N'OPEN', N'WAITING_DOCTOR_APPROVAL') AND ds.SessionDate < CONVERT(date, GETDATE())) AS OverdueOpenSessions,
    -- Today
    (SELECT COUNT(*) FROM dialysis.DialysisSessions ds INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
      WHERE st.StatusCode = N'OPEN' AND ds.SessionDate = CONVERT(date, GETDATE())) AS OpenSessionsToday,
    (SELECT COUNT(*) FROM dialysis.DialysisSessions ds INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
      WHERE st.StatusCode IN (N'APPROVED', N'COMPLETED') AND ds.SessionDate = CONVERT(date, GETDATE())) AS CompletedToday,
    (SELECT COUNT(*) FROM (" + ReportingSql.Absences + @") ab WHERE ab.AbsenceDate = CONVERT(date, GETDATE())) AS AbsentToday,
    -- This month (1st of the month to today)
    (SELECT COUNT(*) FROM dialysis.DialysisSessions ds INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
      WHERE st.StatusCode IN (N'APPROVED', N'COMPLETED')
        AND ds.SessionDate BETWEEN DATEADD(day, 1 - DAY(GETDATE()), CONVERT(date, GETDATE())) AND CONVERT(date, GETDATE())) AS CompletedMonth,
    (SELECT COUNT(*) FROM (" + ReportingSql.Absences + @") ab
      WHERE ab.AbsenceDate BETWEEN DATEADD(day, 1 - DAY(GETDATE()), CONVERT(date, GETDATE())) AND CONVERT(date, GETDATE())) AS AbsentMonth,
    (SELECT COUNT(*) FROM lab.LabCriticalNotifications n
      WHERE n.CreatedAt >= DATEADD(day, 1 - DAY(GETDATE()), CONVERT(date, GETDATE()))) AS CriticalMonth,
    (SELECT COUNT(*) FROM lab.LabCriticalNotifications n
      WHERE n.CreatedAt >= DATEADD(day, 1 - DAY(GETDATE()), CONVERT(date, GETDATE())) AND n.NotificationStatus <> N'OPEN') AS CriticalReviewedMonth;";

            await using var reader = await cmd.ExecuteReaderAsync();
            await reader.ReadAsync();

            return Results.Ok(new
            {
                success = true,
                data = new
                {
                    activePatients = reader.GetInt32(0),
                    todaySessions = reader.GetInt32(1),
                    machines = reader.GetInt32(2),
                    stoppedMachines = reader.GetInt32(3),
                    criticalLabs = reader.GetInt32(4),
                    openAlerts = reader.GetInt32(5),
                    infectionPatients = reader.GetInt32(6),
                    overdueOpenSessions = reader.GetInt32(7),
                    openSessionsToday = reader.GetInt32(8),
                    completedToday = reader.GetInt32(9),
                    absentToday = reader.GetInt32(10),
                    completedMonth = reader.GetInt32(11),
                    absentMonth = reader.GetInt32(12),
                    criticalMonth = reader.GetInt32(13),
                    criticalReviewedMonth = reader.GetInt32(14)
                }
            });
        });

        return app;
    }
}
