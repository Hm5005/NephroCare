using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public sealed record MaintenancePlanInput(
    int? MachineId, string? TaskNameAr, string? IntervalType, int IntervalValue, int? WarnBefore, string? Instructions, bool IsActive);

public sealed record MaintenanceRecordInput(
    int MachineId, int? MaintenancePlanId, DateTime? MaintenanceDate, string? MaintenanceType, string? Description,
    string? PerformedBy, decimal? CostAmount, string? ResultCode, DateTime? NextMaintenanceDate);

/// <summary>
/// Dialysis machine maintenance program (schema 040): periodic plans (every N days, N sessions or N operating
/// hours, for one machine or all), the due schedule per machine computed from the last record of each plan and
/// the machine's usage log, and the maintenance records themselves, which also update the machine's last/next
/// maintenance dates and, by result, its status.
/// </summary>
public static class MaintenanceEndpoints
{
    private static readonly string[] IntervalTypes = ["DAYS", "SESSIONS", "HOURS"];
    private static readonly string[] ResultCodes = ["OK", "NEEDS_FOLLOW_UP", "OUT_OF_SERVICE"];

    public static IEndpointRouteBuilder MapMaintenanceEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/machines/maintenance").RequireAuthorization().WithTags("Machine maintenance");
        group.MapGet("/plans", GetPlansAsync);
        group.MapPost("/plans", CreatePlanAsync);
        group.MapPut("/plans/{id:int}", UpdatePlanAsync);
        group.MapGet("/schedule", GetScheduleAsync);
        group.MapGet("/history", GetHistoryAsync);
        group.MapPost("", RecordAsync);
        app.MapGet("/api/machines/statistics", GetStatisticsAsync).RequireAuthorization().WithTags("Machine maintenance");
        return app;
    }

    private static bool CanView(HttpContext ctx) =>
        new[] { "MACHINE.VIEW", "DEVICE.VIEW", "MACHINE.MAINTENANCE" }.Any(ctx.User.HasPermission);
    private static bool CanManage(HttpContext ctx) => ctx.User.HasPermission("MACHINE.MAINTENANCE");

    private static async Task<IResult> GetPlansAsync(HttpContext ctx, Db db)
    {
        if (!CanView(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await ReadAsync(Command(conn, null, @"
SELECT p.MaintenancePlanID, p.MachineID, m.MachineCode, m.MachineName, p.TaskNameAr, p.IntervalType, p.IntervalValue,
       p.WarnBefore, p.Instructions, p.IsActive, p.CreatedAt,
       (SELECT COUNT(*) FROM ops.MachineMaintenance r WHERE r.MaintenancePlanID = p.MaintenancePlanID) AS TimesDone
FROM ops.MaintenancePlans p
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID = p.MachineID
ORDER BY p.IsActive DESC, CASE WHEN p.MachineID IS NULL THEN 0 ELSE 1 END, m.MachineCode, p.TaskNameAr;"));
        return Results.Ok(new { success = true, data = rows });
    }

    private static string? ValidatePlan(MaintenancePlanInput input)
    {
        if (string.IsNullOrWhiteSpace(input.TaskNameAr)) return "اسم مهمة الصيانة مطلوب";
        if (!IntervalTypes.Contains(input.IntervalType?.Trim().ToUpperInvariant())) return "نوع الفترة غير صحيح (أيام، جلسات، ساعات تشغيل)";
        if (input.IntervalValue <= 0) return "قيمة الفترة يجب أن تكون أكبر من صفر";
        if (input.WarnBefore is < 0) return "مدة التنبيه المسبق لا يمكن أن تكون سالبة";
        if (input.WarnBefore >= input.IntervalValue) return "التنبيه المسبق يجب أن يكون أقل من الفترة نفسها";
        return null;
    }

    private static (string, object?)[] PlanParams(MaintenancePlanInput i) =>
    [
        ("@MachineID", i.MachineId), ("@TaskNameAr", i.TaskNameAr!.Trim()), ("@IntervalType", i.IntervalType!.Trim().ToUpperInvariant()),
        ("@IntervalValue", i.IntervalValue), ("@WarnBefore", i.WarnBefore), ("@Instructions", Clean(i.Instructions)), ("@IsActive", i.IsActive)
    ];

    private static string DescribePlan(MaintenancePlanInput i) =>
        $"{i.TaskNameAr?.Trim()} machine={(i.MachineId?.ToString() ?? "ALL")} every {i.IntervalValue} {i.IntervalType} warn={i.WarnBefore} active={i.IsActive}";

    private static async Task<IResult> CreatePlanAsync(HttpContext ctx, Db db, MaintenancePlanInput input)
    {
        if (!CanManage(ctx)) return PermissionExtensions.ForbiddenArabic();
        if (ValidatePlan(input) is { } error) return Bad(error);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            if (input.MachineId is { } machineId && await ScalarAsync(conn, tx, "SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE MachineID = @Id", ("@Id", machineId)) == 0)
                return Bad("الجهاز غير موجود");
            var args = PlanParams(input).Append(("@UserID", (object?)AuditWriterUser(ctx))).ToArray();
            var id = await ScalarAsync(conn, tx, @"
INSERT INTO ops.MaintenancePlans (MachineID, TaskNameAr, IntervalType, IntervalValue, WarnBefore, Instructions, IsActive, CreatedByUserID)
OUTPUT INSERTED.MaintenancePlanID
VALUES (@MachineID, @TaskNameAr, @IntervalType, @IntervalValue, @WarnBefore, @Instructions, @IsActive, @UserID);", args);
            await AuditWriter.WriteAsync(conn, ctx, "MAINTENANCE_PLAN_CREATE", "ops.MaintenancePlans", id.ToString(), null, DescribePlan(input), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ مهمة الصيانة الدورية", data = new { maintenancePlanId = id } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> UpdatePlanAsync(HttpContext ctx, Db db, int id, MaintenancePlanInput input)
    {
        if (!CanManage(ctx)) return PermissionExtensions.ForbiddenArabic();
        if (ValidatePlan(input) is { } error) return Bad(error);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var before = await ReadAsync(Command(conn, tx, "SELECT MachineID, TaskNameAr, IntervalType, IntervalValue, WarnBefore, IsActive FROM ops.MaintenancePlans WITH (UPDLOCK) WHERE MaintenancePlanID = @Id", ("@Id", id)));
            if (before.Count == 0) return Results.NotFound(new { success = false, message = "مهمة الصيانة غير موجودة" });
            var b = before[0];
            var old = $"{b["taskNameAr"]} machine={(b["machineID"]?.ToString() ?? "ALL")} every {b["intervalValue"]} {b["intervalType"]} warn={b["warnBefore"]} active={b["isActive"]}";
            await using (var cmd = Command(conn, tx, @"
UPDATE ops.MaintenancePlans
SET MachineID = @MachineID, TaskNameAr = @TaskNameAr, IntervalType = @IntervalType, IntervalValue = @IntervalValue,
    WarnBefore = @WarnBefore, Instructions = @Instructions, IsActive = @IsActive
WHERE MaintenancePlanID = @Id;", PlanParams(input).Append(("@Id", (object?)id)).ToArray()))
                await cmd.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "MAINTENANCE_PLAN_UPDATE", "ops.MaintenancePlans", id.ToString(), old, DescribePlan(input), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تحديث مهمة الصيانة" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    /// <summary>One row per (machine, applicable active plan) with how far the machine is from the next due point.</summary>
    private static async Task<IResult> GetScheduleAsync(HttpContext ctx, Db db, int? machineId, string? status)
    {
        if (!CanView(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await ReadAsync(Command(conn, null, @"
SELECT m.MachineID, m.MachineCode, m.MachineName, st.StatusCode, st.StatusNameAr, m.SupplyDate,
       p.MaintenancePlanID, p.TaskNameAr, p.IntervalType, p.IntervalValue, ISNULL(p.WarnBefore, 0) AS WarnBefore, p.Instructions, p.CreatedAt AS PlanCreatedAt,
       u.TotalSessions, u.TotalMinutes,
       lastRec.MaintenanceDate AS LastDoneAt, lastRec.SessionsAtMaintenance, lastRec.OperatingMinutesAtMaintenance, lastRec.PerformedBy AS LastPerformedBy
FROM dialysis.DialysisMachines m
INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID = m.DeviceStatusID
INNER JOIN ops.MaintenancePlans p ON p.IsActive = 1 AND (p.MachineID IS NULL OR p.MachineID = m.MachineID)
CROSS APPLY (SELECT COUNT(*) AS TotalSessions, ISNULL(SUM(x.DurationMinutes), 0) AS TotalMinutes
             FROM dialysis.MachineUsageLogs x WHERE x.MachineID = m.MachineID) u
OUTER APPLY (SELECT TOP 1 r.MaintenanceDate, r.SessionsAtMaintenance, r.OperatingMinutesAtMaintenance, r.PerformedBy
             FROM ops.MachineMaintenance r
             WHERE r.MachineID = m.MachineID AND r.MaintenancePlanID = p.MaintenancePlanID
             ORDER BY r.MaintenanceDate DESC, r.MachineMaintenanceID DESC) lastRec
WHERE m.DeviceStatusID <> 5 AND (@MachineID IS NULL OR m.MachineID = @MachineID)
ORDER BY m.MachineCode, p.TaskNameAr;", ("@MachineID", machineId)));

        var today = DateTime.Today;
        foreach (var r in rows)
        {
            var type = (string)r["intervalType"]!;
            var interval = Convert.ToInt32(r["intervalValue"]);
            var warn = Convert.ToInt32(r["warnBefore"]);
            var hasLast = r["lastDoneAt"] is not null;
            double remaining;
            string unit;
            DateTime? dueDate = null;
            switch (type)
            {
                case "DAYS":
                    var start = (r["lastDoneAt"] as DateTime?) ?? (r["supplyDate"] as DateTime?) ?? (DateTime)r["planCreatedAt"]!;
                    dueDate = start.Date.AddDays(interval);
                    remaining = (dueDate.Value - today).TotalDays;
                    unit = "يوم";
                    break;
                case "SESSIONS":
                    var sessionsSince = Convert.ToInt32(r["totalSessions"]) - (hasLast ? Convert.ToInt32(r["sessionsAtMaintenance"] ?? 0) : 0);
                    r["usedSinceLast"] = sessionsSince;
                    remaining = interval - sessionsSince;
                    unit = "جلسة";
                    break;
                default:
                    var minutesSince = Convert.ToInt32(r["totalMinutes"]) - (hasLast ? Convert.ToInt32(r["operatingMinutesAtMaintenance"] ?? 0) : 0);
                    var hoursSince = Math.Round(minutesSince / 60.0, 1);
                    r["usedSinceLast"] = hoursSince;
                    remaining = Math.Round(interval - hoursSince, 1);
                    unit = "ساعة";
                    break;
            }
            r["dueDate"] = dueDate;
            r["remaining"] = remaining;
            r["remainingUnit"] = unit;
            r["dueStatus"] = remaining <= 0 ? "OVERDUE" : remaining <= warn ? "DUE_SOON" : "OK";
            r.Remove("planCreatedAt");
        }
        if (!string.IsNullOrWhiteSpace(status))
        {
            var wanted = status.Trim().ToUpperInvariant();
            rows = wanted == "ATTENTION"
                ? rows.Where(r => (string)r["dueStatus"]! != "OK").ToList()
                : rows.Where(r => (string)r["dueStatus"]! == wanted).ToList();
        }
        rows = rows.OrderBy(r => (string)r["dueStatus"]! switch { "OVERDUE" => 0, "DUE_SOON" => 1, _ => 2 })
                   .ThenBy(r => (string?)r["machineCode"]).ToList();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                items = rows,
                summary = new
                {
                overdue = rows.Count(r => (string)r["dueStatus"]! == "OVERDUE"),
                dueSoon = rows.Count(r => (string)r["dueStatus"]! == "DUE_SOON"),
                ok = rows.Count(r => (string)r["dueStatus"]! == "OK")
                }
            }
        });
    }

    private static async Task<IResult> GetHistoryAsync(HttpContext ctx, Db db, int? machineId, DateTime? from, DateTime? to, string? search)
    {
        if (!CanView(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await ReadAsync(Command(conn, null, @"
SELECT TOP 500 r.MachineMaintenanceID, r.MachineID, m.MachineCode, m.MachineName, r.MaintenanceDate, r.MaintenanceType,
       r.MaintenancePlanID, p.TaskNameAr AS PlanName, r.Description, r.PerformedBy, r.CostAmount, r.ResultCode,
       r.NextMaintenanceDate, r.SessionsAtMaintenance, r.OperatingMinutesAtMaintenance, us.DisplayName AS RecordedBy, r.CreatedAt
FROM ops.MachineMaintenance r
INNER JOIN dialysis.DialysisMachines m ON m.MachineID = r.MachineID
LEFT JOIN ops.MaintenancePlans p ON p.MaintenancePlanID = r.MaintenancePlanID
LEFT JOIN sec.Users us ON us.UserID = r.CreatedByUserID
WHERE (@MachineID IS NULL OR r.MachineID = @MachineID)
  AND (@From IS NULL OR r.MaintenanceDate >= @From)
  AND (@To IS NULL OR r.MaintenanceDate < DATEADD(day, 1, @To))
  AND (@Search IS NULL OR r.MaintenanceType LIKE @Like OR r.Description LIKE @Like OR r.PerformedBy LIKE @Like OR m.MachineCode LIKE @Like)
ORDER BY r.MaintenanceDate DESC, r.MachineMaintenanceID DESC;",
            ("@MachineID", machineId), ("@From", from?.Date), ("@To", to?.Date),
            ("@Search", Clean(search)), ("@Like", $"%{search?.Trim()}%")));
        return Results.Ok(new
        {
            success = true,
            data = new { items = rows, summary = new { count = rows.Count, totalCost = rows.Sum(r => r["costAmount"] is null ? 0m : Convert.ToDecimal(r["costAmount"])) } }
        });
    }

    private static async Task<IResult> RecordAsync(HttpContext ctx, Db db, MaintenanceRecordInput input)
    {
        if (!CanManage(ctx)) return PermissionExtensions.ForbiddenArabic();
        var result = string.IsNullOrWhiteSpace(input.ResultCode) ? "OK" : input.ResultCode.Trim().ToUpperInvariant();
        if (!ResultCodes.Contains(result)) return Bad("نتيجة الصيانة غير صحيحة");
        // Whole seconds: the column is datetime2(0); an unrounded "now" would be stored rounded up and later compare as newer.
        var raw = input.MaintenanceDate ?? DateTime.Now;
        var date = new DateTime(raw.Ticks - raw.Ticks % TimeSpan.TicksPerSecond, raw.Kind);
        if (date > DateTime.Now.AddMinutes(5)) return Bad("لا يمكن تسجيل صيانة بتاريخ مستقبلي");
        if (input.CostAmount is < 0) return Bad("التكلفة لا يمكن أن تكون سالبة");
        if (input.NextMaintenanceDate is { } next && next.Date <= date.Date) return Bad("موعد الصيانة القادمة يجب أن يكون بعد تاريخ هذه الصيانة");
        if (result == "OUT_OF_SERVICE" && string.IsNullOrWhiteSpace(input.Description)) return Bad("اكتب سبب إيقاف الجهاز في الوصف");

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var machine = await ReadAsync(Command(conn, tx, @"
SELECT m.MachineCode, m.DeviceStatusID, st.StatusNameAr, m.LastMaintenanceAt, m.NextMaintenanceAt
FROM dialysis.DialysisMachines m WITH (UPDLOCK, ROWLOCK)
INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID = m.DeviceStatusID
WHERE m.MachineID = @Id;", ("@Id", input.MachineId)));
            if (machine.Count == 0) return Results.NotFound(new { success = false, message = "الجهاز غير موجود" });
            var statusId = Convert.ToInt32(machine[0]["deviceStatusID"]);
            if (result == "OUT_OF_SERVICE" && statusId == 2)
                return Bad("الجهاز مشغول بجلسة غسيل الآن. أنهِ الجلسة أولًا ثم سجّل إيقافه");

            string type;
            int? planDays = null;
            if (input.MaintenancePlanId is { } planId)
            {
                var plan = await ReadAsync(Command(conn, tx, "SELECT MachineID, TaskNameAr, IntervalType, IntervalValue FROM ops.MaintenancePlans WHERE MaintenancePlanID = @Id", ("@Id", planId)));
                if (plan.Count == 0) return Bad("مهمة الصيانة غير موجودة");
                if (plan[0]["machineID"] is { } pm && Convert.ToInt32(pm) != input.MachineId) return Bad("مهمة الصيانة هذه خاصة بجهاز آخر");
                type = Clean(input.MaintenanceType) ?? (string)plan[0]["taskNameAr"]!;
                if ((string)plan[0]["intervalType"]! == "DAYS") planDays = Convert.ToInt32(plan[0]["intervalValue"]);
            }
            else
            {
                type = Clean(input.MaintenanceType) ?? "";
                if (type.Length == 0) return Bad("نوع الصيانة مطلوب (مثل: إصلاح عطل، صيانة طارئة)");
            }

            var counters = await ReadAsync(Command(conn, tx,
                "SELECT COUNT(*) AS Sessions, ISNULL(SUM(DurationMinutes), 0) AS Minutes FROM dialysis.MachineUsageLogs WHERE MachineID = @Id",
                ("@Id", input.MachineId)));
            var nextDate = input.NextMaintenanceDate?.Date ?? (planDays is { } d ? date.Date.AddDays(d) : (DateTime?)null);

            var id = await ScalarAsync(conn, tx, @"
INSERT INTO ops.MachineMaintenance
 (MachineID, MaintenanceDate, MaintenanceType, Description, PerformedBy, NextMaintenanceDate, CostAmount, CreatedByUserID,
  MaintenancePlanID, ResultCode, SessionsAtMaintenance, OperatingMinutesAtMaintenance)
OUTPUT INSERTED.MachineMaintenanceID
VALUES (@MachineID, @Date, @Type, @Description, @PerformedBy, @Next, @Cost, @UserID, @PlanID, @Result, @Sessions, @Minutes);",
                ("@MachineID", input.MachineId), ("@Date", date), ("@Type", type), ("@Description", Clean(input.Description)),
                ("@PerformedBy", Clean(input.PerformedBy)), ("@Next", nextDate), ("@Cost", input.CostAmount), ("@UserID", AuditWriterUser(ctx)),
                ("@PlanID", input.MaintenancePlanId), ("@Result", result),
                ("@Sessions", counters[0]["sessions"]), ("@Minutes", counters[0]["minutes"]));

            // Machine card: last maintenance is the latest date on record; next is the one given/computed here when this
            // is the latest record. Status: out-of-service result stops the machine; a good result returns a machine that was
            // under maintenance to service. A machine in a session (IN_USE) is never switched.
            var newStatus = result == "OUT_OF_SERVICE" ? 4 : (result == "OK" && statusId == 3 ? 1 : statusId);
            await using (var cmd = Command(conn, tx, @"
UPDATE dialysis.DialysisMachines
SET LastMaintenanceAt = CASE WHEN LastMaintenanceAt IS NULL OR LastMaintenanceAt <= @Date THEN @Date ELSE LastMaintenanceAt END,
    NextMaintenanceAt = CASE WHEN @Next IS NOT NULL AND (LastMaintenanceAt IS NULL OR LastMaintenanceAt <= @Date) THEN @Next ELSE NextMaintenanceAt END,
    DeviceStatusID = @Status,
    DisabledReason = CASE WHEN @Status = 4 THEN @Reason WHEN @Status = 1 AND DeviceStatusID = 3 THEN NULL ELSE DisabledReason END,
    UpdatedAt = SYSDATETIME(), UpdatedByUserID = @UserID
WHERE MachineID = @MachineID;",
                ("@Date", date), ("@Next", nextDate), ("@Status", newStatus), ("@Reason", Clean(input.Description)),
                ("@UserID", AuditWriterUser(ctx)), ("@MachineID", input.MachineId)))
                await cmd.ExecuteNonQueryAsync();

            await AuditWriter.WriteAsync(conn, ctx, "MACHINE_MAINTENANCE_RECORD", "ops.MachineMaintenance", id.ToString(),
                $"{machine[0]["machineCode"]} status={statusId}",
                $"{machine[0]["machineCode"]} {type} result={result} date={date:yyyy-MM-dd} next={nextDate:yyyy-MM-dd} cost={input.CostAmount} status={newStatus}", tx);
            await tx.CommitAsync();

            var message = newStatus != statusId
                ? newStatus == 4 ? "تم تسجيل الصيانة وإيقاف الجهاز عن الخدمة" : "تم تسجيل الصيانة وإعادة الجهاز إلى الخدمة"
                : "تم تسجيل الصيانة";
            return Results.Ok(new { success = true, message, data = new { machineMaintenanceId = id, deviceStatusId = newStatus } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private const string CountedSessionStatuses = "N'OPEN', N'IN_PROGRESS', N'COMPLETED', N'WAITING_DOCTOR_APPROVAL', N'APPROVED', N'EMERGENCY_STOP'";

    /// <summary>Dialysis sessions per machine in a date range (all machines, or one), with patients, operating hours,
    /// emergency stops and maintenance in the same range, plus a per-month breakdown.</summary>
    private static async Task<IResult> GetStatisticsAsync(HttpContext ctx, Db db, DateTime? from, DateTime? to, int? machineId)
    {
        if (!CanView(ctx)) return PermissionExtensions.ForbiddenArabic();
        var toDate = (to ?? DateTime.Today).Date;
        var fromDate = (from ?? new DateTime(toDate.Year, 1, 1)).Date;
        if (fromDate > toDate) return Bad("تاريخ البداية بعد تاريخ النهاية");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        (string, object?)[] args = [("@From", fromDate), ("@To", toDate), ("@MachineID", machineId)];
        var machines = await ReadAsync(Command(conn, null, $@"
SELECT m.MachineID, m.MachineCode, m.MachineName, st.StatusNameAr,
       ISNULL(s.SessionsCount, 0) AS SessionsCount, ISNULL(s.PatientsCount, 0) AS PatientsCount,
       ISNULL(s.EmergencyStops, 0) AS EmergencyStops, s.FirstSession, s.LastSession,
       CAST(ISNULL(u.Minutes, 0) / 60.0 AS DECIMAL(18,1)) AS OperatingHours,
       ISNULL(mt.MaintenanceCount, 0) AS MaintenanceCount, ISNULL(mt.MaintenanceCost, 0) AS MaintenanceCost
FROM dialysis.DialysisMachines m
INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID = m.DeviceStatusID
OUTER APPLY (SELECT COUNT(*) AS SessionsCount, COUNT(DISTINCT ds.PatientID) AS PatientsCount,
                    SUM(CASE WHEN ss.StatusCode = N'EMERGENCY_STOP' THEN 1 ELSE 0 END) AS EmergencyStops,
                    MIN(ds.SessionDate) AS FirstSession, MAX(ds.SessionDate) AS LastSession
             FROM dialysis.DialysisSessions ds
             INNER JOIN ref.DialysisSessionStatuses ss ON ss.SessionStatusID = ds.SessionStatusID
             WHERE ds.MachineID = m.MachineID AND ss.StatusCode IN ({CountedSessionStatuses})
               AND ds.SessionDate >= @From AND ds.SessionDate < DATEADD(day, 1, @To)) s
OUTER APPLY (SELECT SUM(x.DurationMinutes) AS Minutes FROM dialysis.MachineUsageLogs x
             WHERE x.MachineID = m.MachineID AND x.UsedAt >= @From AND x.UsedAt < DATEADD(day, 1, @To)) u
OUTER APPLY (SELECT COUNT(*) AS MaintenanceCount, SUM(ISNULL(r.CostAmount, 0)) AS MaintenanceCost FROM ops.MachineMaintenance r
             WHERE r.MachineID = m.MachineID AND r.MaintenanceDate >= @From AND r.MaintenanceDate < DATEADD(day, 1, @To)) mt
WHERE (@MachineID IS NULL OR m.MachineID = @MachineID)
  AND (m.DeviceStatusID <> 5 OR s.SessionsCount > 0)
ORDER BY SessionsCount DESC, m.MachineCode;", args));
        var monthly = await ReadAsync(Command(conn, null, $@"
SELECT ds.MachineID, m.MachineCode, YEAR(ds.SessionDate) AS [Year], MONTH(ds.SessionDate) AS [Month], COUNT(*) AS SessionsCount
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses ss ON ss.SessionStatusID = ds.SessionStatusID
INNER JOIN dialysis.DialysisMachines m ON m.MachineID = ds.MachineID
WHERE ss.StatusCode IN ({CountedSessionStatuses})
  AND ds.SessionDate >= @From AND ds.SessionDate < DATEADD(day, 1, @To)
  AND (@MachineID IS NULL OR ds.MachineID = @MachineID)
GROUP BY ds.MachineID, m.MachineCode, YEAR(ds.SessionDate), MONTH(ds.SessionDate)
ORDER BY [Year], [Month], m.MachineCode;", args));
        return Results.Ok(new
        {
            success = true,
            data = new { machines, monthly, summary = new
            {
                from = fromDate, to = toDate,
                sessions = machines.Sum(r => Convert.ToInt32(r["sessionsCount"])),
                machines = machines.Count,
                operatingHours = machines.Sum(r => Convert.ToDecimal(r["operatingHours"])),
                maintenance = machines.Sum(r => Convert.ToInt32(r["maintenanceCount"]))
            } }
        });
    }

    private static int? AuditWriterUser(HttpContext ctx)
    {
        var raw = ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
        return int.TryParse(raw, out var id) && id > 0 ? id : null;
    }

    private static IResult Bad(string message) => Results.BadRequest(new { success = false, message });
    private static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    private static SqlCommand Command(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] args)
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
