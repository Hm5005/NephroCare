using System.Security.Claims;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Infrastructure;

/// <summary>
/// The one place where a dialysis session changes state after it is opened. Every route that ends, approves,
/// re-opens or cancels a session (in /api/sessions and /api/enterprise) calls these methods, so the rules,
/// machine release, attendance, cost and audit are the same whichever screen is used.
///
///   OPEN ──nurse "end"──► WAITING_DOCTOR_APPROVAL ──doctor "approve"──► APPROVED
///    │                                                   ▲                  │
///    └──────────────doctor may approve directly──────────┘    doctor "re-open" with a reason ──► OPEN
///   PLANNED / OPEN ──"cancel"──► CANCELLED
///   OPEN ──"emergency stop" (reason required)──► EMERGENCY_STOP ──doctor "approve"──► APPROVED
///
/// Pre/post weight and blood pressure are saved with SaveVitalsAsync; a session cannot be ended without them.
///
/// Opening (PLANNED → OPEN) goes through daily attendance in EnterpriseEndpoints, and extra/emergency sessions
/// through SessionEndpoints.CreateAsync, which applies the same checks.
/// </summary>
public static class SessionLifecycle
{
    private sealed record SessionState(long SessionId, int PatientId, DateTime SessionDate, string StatusCode, int ReadingCount, string? SessionNo);

    // ---------- end (nurse): the patient is off the machine, the doctor still has to approve ----------
    public static async Task<IResult> EndAsync(HttpContext ctx, Db db, long sessionId, string? notes, SessionVitals? vitals = null)
    {
        if (!HasAny(ctx, "SESSION.MANAGE", "SESSION.MONITOR", "SESSION.NURSING")) return PermissionExtensions.ForbiddenArabic();
        if (vitals is not null && ValidateVitals(vitals) is { } invalid) return Bad(invalid);

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var s = await LoadForUpdateAsync(conn, tx, sessionId);
            if (s is null) return NotFound();
            if (s.StatusCode != "OPEN") return Bad("لا يمكن إنهاء إلا جلسة مفتوحة.");
            if (s.ReadingCount == 0) return Bad("سجّل قراءة تمريضية واحدة على الأقل قبل إنهاء الجلسة.");
            if (vitals is not null) await WriteVitalsAsync(conn, tx, sessionId, vitals);
            if (await MissingVitalsAsync(conn, tx, sessionId) is { } missing)
                return Bad($"لا يمكن إنهاء الجلسة قبل تسجيل: {missing}.");

            await ExecAsync(conn, tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode = N'WAITING_DOCTOR_APPROVAL'),
    AttendanceStatusID = (SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode = N'COMPLETED'),
    ActualEndTime = COALESCE(ActualEndTime, SYSDATETIME())
WHERE DialysisSessionID = @ID;", ("@ID", sessionId));
            await MarkDailyAttendanceAsync(conn, tx, s, "COMPLETED", notes, UserId(ctx));
            await ReleaseMachineAsync(conn, tx, sessionId, UserId(ctx), "تحرير الجهاز بعد إنهاء الجلسة");
            await AuditWriter.WriteAsync(conn, ctx, "SESSION_END", "dialysis.DialysisSessions", sessionId.ToString(), "مفتوحة", notes ?? "إنهاء الجلسة وإرسالها للطبيب", tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إنهاء الجلسة وتحرير الجهاز، وأُرسلت للطبيب للاعتماد." });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    // ---------- approve (doctor): locks the session and calculates its cost ----------
    public static async Task<IResult> ApproveAsync(HttpContext ctx, Db db, long sessionId, string? notes, Func<SqlConnection, SqlTransaction, long, Task> recalculateCost)
    {
        if (!ctx.User.HasPermission("SESSION.APPROVE")) return PermissionExtensions.ForbiddenArabic();
        var outcome = await ApproveOneAsync(ctx, db, sessionId, notes, recalculateCost, waitingOnly: false);
        return outcome.Code switch
        {
            ApproveCode.Approved => Results.Ok(new { success = true, message = outcome.Message }),
            ApproveCode.NotFound => NotFound(),
            ApproveCode.Forbidden => PermissionExtensions.ForbiddenArabic(),
            _ => Bad(outcome.Message)
        };
    }

    /// <summary>
    /// Approves several sessions the nurses have ended, each in its own transaction: one session that cannot be
    /// approved (another doctor's patient, already approved, re-opened meanwhile) does not stop the others.
    /// Only WAITING_DOCTOR_APPROVAL sessions qualify; a session still running is approved one at a time.
    /// </summary>
    public static async Task<IResult> ApproveManyAsync(HttpContext ctx, Db db, IReadOnlyCollection<long>? sessionIds, string? notes, Func<SqlConnection, SqlTransaction, long, Task> recalculateCost)
    {
        if (!ctx.User.HasPermission("SESSION.APPROVE")) return PermissionExtensions.ForbiddenArabic();
        var ids = (sessionIds ?? []).Where(id => id > 0).Distinct().ToList();
        if (ids.Count == 0) return Bad("اختر جلسة واحدة على الأقل.");
        if (ids.Count > 200) return Bad("الحد الأقصى 200 جلسة في المرة الواحدة.");

        var approved = new List<long>();
        var failed = new List<object>();
        foreach (var id in ids)
        {
            var outcome = await ApproveOneAsync(ctx, db, id, notes ?? "اعتماد جماعي", recalculateCost, waitingOnly: true);
            if (outcome.Code == ApproveCode.Approved) approved.Add(id);
            else failed.Add(new { sessionId = id, sessionNo = outcome.SessionNo, reason = outcome.Message });
        }

        var message = failed.Count == 0
            ? $"تم اعتماد {approved.Count} جلسة وقفلها واحتساب تكلفتها."
            : $"تم اعتماد {approved.Count} من {ids.Count} جلسة؛ لم تُعتمد {failed.Count}.";
        return Results.Ok(new { success = true, message, data = new { approved, failed } });
    }

    private enum ApproveCode { Approved, NotFound, Forbidden, Invalid }
    private sealed record ApproveOutcome(ApproveCode Code, string Message, string? SessionNo = null);

    private static async Task<ApproveOutcome> ApproveOneAsync(HttpContext ctx, Db db, long sessionId, string? notes, Func<SqlConnection, SqlTransaction, long, Task> recalculateCost, bool waitingOnly)
    {
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var s = await LoadForUpdateAsync(conn, tx, sessionId);
            if (s is null) return new(ApproveCode.NotFound, "الجلسة غير موجودة.");
            if (!await CanApproveAsync(conn, tx, ctx, sessionId)) return new(ApproveCode.Forbidden, "ليست من مرضاك.", s.SessionNo);
            if (s.StatusCode == "APPROVED") return new(ApproveCode.Invalid, "الجلسة معتمدة مسبقًا.", s.SessionNo);
            if (waitingOnly && s.StatusCode != "WAITING_DOCTOR_APPROVAL")
                return new(ApproveCode.Invalid, "لم يُنهها الممرض بعد؛ اعتمدها من ملف الجلسة.", s.SessionNo);
            if (s.StatusCode is not ("OPEN" or "WAITING_DOCTOR_APPROVAL" or "EMERGENCY_STOP"))
                return new(ApproveCode.Invalid, "لا يمكن اعتماد إلا جلسة مفتوحة أو بانتظار الاعتماد أو موقوفة طارئًا.", s.SessionNo);
            // An emergency stop can happen before the first reading; the doctor reviews it as it is.
            if (s.ReadingCount == 0 && s.StatusCode != "EMERGENCY_STOP")
                return new(ApproveCode.Invalid, "لا يمكن الاعتماد قبل تسجيل قراءة تمريضية واحدة على الأقل.", s.SessionNo);

            var staffId = StaffId(ctx);
            await ExecAsync(conn, tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode = N'APPROVED'),
    AttendanceStatusID = (SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode = N'COMPLETED'),
    ActualEndTime = COALESCE(ActualEndTime, SYSDATETIME()),
    ApprovedAt = SYSDATETIME(),
    ApprovedByDoctorID = @StaffID,
    ClosedAt = SYSDATETIME(),
    ClosedByUserID = @UserID
WHERE DialysisSessionID = @ID;", ("@ID", sessionId), ("@StaffID", staffId > 0 ? staffId : null), ("@UserID", UserId(ctx)));
            await MarkDailyAttendanceAsync(conn, tx, s, "COMPLETED", notes, UserId(ctx));
            await ReleaseMachineAsync(conn, tx, sessionId, UserId(ctx), "تحرير الجهاز عند اعتماد الجلسة");
            await recalculateCost(conn, tx, sessionId);
            await AuditWriter.WriteAsync(conn, ctx, "SESSION_APPROVE", "dialysis.DialysisSessions", sessionId.ToString(),
                s.StatusCode switch { "OPEN" => "مفتوحة", "EMERGENCY_STOP" => "إيقاف طارئ", _ => "بانتظار الاعتماد" }, notes ?? "اعتماد الجلسة وقفلها", tx);
            await tx.CommitAsync();
            return new(ApproveCode.Approved, "تم اعتماد الجلسة وقفلها واحتساب التكلفة.", s.SessionNo);
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    // ---------- re-open (doctor): undo an approval to correct the record; a reason is required ----------
    public static async Task<IResult> ReopenAsync(HttpContext ctx, Db db, long sessionId, string? reason)
    {
        if (!ctx.User.HasPermission("SESSION.APPROVE")) return PermissionExtensions.ForbiddenArabic();
        var why = reason?.Trim();
        if (string.IsNullOrWhiteSpace(why) || why.Length < 5) return Bad("سبب الرجوع عن الاعتماد مطلوب (5 أحرف على الأقل).");

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var s = await LoadForUpdateAsync(conn, tx, sessionId);
            if (s is null) return NotFound();
            if (!await CanApproveAsync(conn, tx, ctx, sessionId)) return PermissionExtensions.ForbiddenArabic();
            if (s.StatusCode != "APPROVED") return Bad("لا توجد جلسة معتمدة للرجوع عنها.");

            await ExecAsync(conn, tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode = N'OPEN'),
    ApprovalRevokedAt = SYSDATETIME(),
    ApprovalRevokedByUserID = @UserID,
    ApprovalRevocationReason = @Reason,
    ClosedAt = NULL,
    ClosedByUserID = NULL
WHERE DialysisSessionID = @ID;", ("@ID", sessionId), ("@UserID", UserId(ctx)), ("@Reason", why));
            await AuditWriter.WriteAsync(conn, ctx, "SESSION_APPROVAL_REVOKE", "dialysis.DialysisSessions", sessionId.ToString(), "معتمدة", why, tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم الرجوع عن الاعتماد وأصبحت الجلسة قابلة للتصحيح. اعتمدها مجددًا بعد التصحيح." });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    // ---------- emergency stop (nurse or doctor): the session is stopped early for the patient's safety ----------
    public static async Task<IResult> EmergencyStopAsync(HttpContext ctx, Db db, long sessionId, string? reason, SessionVitals? vitals)
    {
        if (!HasAny(ctx, "SESSION.MANAGE", "SESSION.MONITOR", "SESSION.NURSING", "SESSION.APPROVE")) return PermissionExtensions.ForbiddenArabic();
        var why = reason?.Trim();
        if (string.IsNullOrWhiteSpace(why) || why.Length < 5) return Bad("سبب الإيقاف الطارئ مطلوب (5 أحرف على الأقل).");
        if (vitals is not null && ValidateVitals(vitals) is { } invalid) return Bad(invalid);

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var s = await LoadForUpdateAsync(conn, tx, sessionId);
            if (s is null) return NotFound();
            if (s.StatusCode != "OPEN") return Bad("الإيقاف الطارئ لجلسة مفتوحة فقط.");
            if (vitals is not null) await WriteVitalsAsync(conn, tx, sessionId, vitals);

            await ExecAsync(conn, tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode = N'EMERGENCY_STOP'),
    AttendanceStatusID = (SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode = N'COMPLETED'),
    EmergencyOccurred = 1,
    ActualEndTime = COALESCE(ActualEndTime, SYSDATETIME()),
    SessionNotes = LEFT(CONCAT(SessionNotes, CASE WHEN SessionNotes IS NULL OR SessionNotes = N'' THEN N'' ELSE CHAR(13) + CHAR(10) END, N'[إيقاف طارئ] ', @Reason), 4000)
WHERE DialysisSessionID = @ID;", ("@ID", sessionId), ("@Reason", why));
            await MarkDailyAttendanceAsync(conn, tx, s, "COMPLETED", "إيقاف طارئ: " + why, UserId(ctx));
            await ReleaseMachineAsync(conn, tx, sessionId, UserId(ctx), "تحرير الجهاز بعد إيقاف طارئ");
            await AuditWriter.WriteAsync(conn, ctx, "SESSION_EMERGENCY_STOP", "dialysis.DialysisSessions", sessionId.ToString(), "مفتوحة", why, tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إيقاف الجلسة طارئًا وتحرير الجهاز، وأُبلغ الطبيب لمراجعتها واعتمادها." });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    // ---------- weight and blood pressure before and after the session ----------
    public static async Task<IResult> SaveVitalsAsync(HttpContext ctx, Db db, long sessionId, SessionVitals vitals)
    {
        if (!HasAny(ctx, "SESSION.MANAGE", "SESSION.MONITOR", "SESSION.NURSING")) return PermissionExtensions.ForbiddenArabic();
        if (ValidateVitals(vitals) is { } invalid) return Bad(invalid);

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var s = await LoadForUpdateAsync(conn, tx, sessionId);
            if (s is null) return NotFound();
            if (s.StatusCode is not ("OPEN" or "WAITING_DOCTOR_APPROVAL" or "EMERGENCY_STOP"))
                return Bad("يمكن تسجيل الوزن والضغط للجلسة المفتوحة أو قبل اعتمادها فقط.");
            await WriteVitalsAsync(conn, tx, sessionId, vitals);
            await AuditWriter.WriteAsync(conn, ctx, "SESSION_VITALS", "dialysis.DialysisSessions", sessionId.ToString(), null, DescribeVitals(vitals), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ الوزن والضغط" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    /// <summary>Plausibility limits for an adult dialysis patient; anything outside is a typing mistake.</summary>
    private static string? ValidateVitals(SessionVitals v)
    {
        static bool Weight(decimal? x) => x is null or (>= 20 and <= 250);
        static bool Sys(int? x) => x is null or (>= 50 and <= 260);
        static bool Dia(int? x) => x is null or (>= 20 and <= 160);
        if (!Weight(v.PreWeightKg) || !Weight(v.PostWeightKg)) return "الوزن يجب أن يكون بين 20 و250 كجم.";
        if (!Sys(v.PreSystolicBp) || !Sys(v.PostSystolicBp)) return "الضغط الانقباضي يجب أن يكون بين 50 و260.";
        if (!Dia(v.PreDiastolicBp) || !Dia(v.PostDiastolicBp)) return "الضغط الانبساطي يجب أن يكون بين 20 و160.";
        if (v.PreSystolicBp <= v.PreDiastolicBp || v.PostSystolicBp <= v.PostDiastolicBp) return "الضغط الانقباضي يجب أن يكون أكبر من الانبساطي.";
        if ((v.PreSystolicBp is null) != (v.PreDiastolicBp is null) || (v.PostSystolicBp is null) != (v.PostDiastolicBp is null))
            return "أدخل الضغط كاملًا (الانقباضي والانبساطي).";
        if (v.PreWeightKg is { } pre && v.PostWeightKg is { } post && Math.Abs(pre - post) > 10)
            return "الفرق بين الوزن قبل الجلسة وبعدها أكبر من 10 كجم؛ راجع الأرقام.";
        return null;
    }

    /// <summary>Only the values sent are changed; the others keep what was recorded before.</summary>
    private static Task WriteVitalsAsync(SqlConnection conn, SqlTransaction tx, long sessionId, SessionVitals v) =>
        ExecAsync(conn, tx, @"
UPDATE dialysis.DialysisSessions
SET PreWeight_Kg = COALESCE(@PreW, PreWeight_Kg),
    PostWeight_Kg = COALESCE(@PostW, PostWeight_Kg),
    StartSystolicBP = COALESCE(@PreS, StartSystolicBP),
    StartDiastolicBP = COALESCE(@PreD, StartDiastolicBP),
    EndSystolicBP = COALESCE(@PostS, EndSystolicBP),
    EndDiastolicBP = COALESCE(@PostD, EndDiastolicBP)
WHERE DialysisSessionID = @ID;", ("@ID", sessionId), ("@PreW", v.PreWeightKg), ("@PostW", v.PostWeightKg),
            ("@PreS", v.PreSystolicBp), ("@PreD", v.PreDiastolicBp), ("@PostS", v.PostSystolicBp), ("@PostD", v.PostDiastolicBp));

    private static async Task<string?> MissingVitalsAsync(SqlConnection conn, SqlTransaction tx, long sessionId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT PreWeight_Kg, PostWeight_Kg, StartSystolicBP, EndSystolicBP FROM dialysis.DialysisSessions WHERE DialysisSessionID = @ID;";
        cmd.Parameters.AddWithValue("@ID", sessionId);
        await using var r = await cmd.ExecuteReaderAsync();
        if (!await r.ReadAsync()) return null;
        var missing = new List<string>();
        if (r.IsDBNull(0)) missing.Add("الوزن قبل الجلسة");
        if (r.IsDBNull(1)) missing.Add("الوزن بعد الجلسة");
        if (r.IsDBNull(2)) missing.Add("الضغط قبل الجلسة");
        if (r.IsDBNull(3)) missing.Add("الضغط بعد الجلسة");
        return missing.Count == 0 ? null : string.Join("، ", missing);
    }

    private static string DescribeVitals(SessionVitals v) =>
        $"قبل: {v.PreWeightKg?.ToString() ?? "-"} كجم {v.PreSystolicBp?.ToString() ?? "-"}/{v.PreDiastolicBp?.ToString() ?? "-"}، بعد: {v.PostWeightKg?.ToString() ?? "-"} كجم {v.PostSystolicBp?.ToString() ?? "-"}/{v.PostDiastolicBp?.ToString() ?? "-"}";

    // ---------- cancel: only a session that has not been ended or approved ----------
    public static async Task<IResult> CancelAsync(HttpContext ctx, Db db, long sessionId, string? reason)
    {
        if (!ctx.User.HasPermission("SESSION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var why = string.IsNullOrWhiteSpace(reason) ? "إلغاء الجلسة" : reason.Trim();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var s = await LoadForUpdateAsync(conn, tx, sessionId);
            if (s is null) return NotFound();
            if (s.StatusCode is not ("PLANNED" or "OPEN"))
                return Bad("لا يمكن إلغاء جلسة منتهية أو معتمدة أو مسجلة غياب. للتصحيح استخدم الرجوع عن الاعتماد أولًا.");

            await ExecAsync(conn, tx, @"
UPDATE dialysis.DialysisSessions
SET SessionStatusID = (SELECT TOP 1 SessionStatusID FROM ref.DialysisSessionStatuses WHERE StatusCode = N'CANCELLED'),
    AttendanceStatusID = (SELECT TOP 1 AttendanceStatusID FROM ref.PatientAttendanceStatuses WHERE StatusCode = N'CANCELLED_BY_CENTER'),
    AbsenceReason = COALESCE(AbsenceReason, @Reason),
    ClosedAt = SYSDATETIME(),
    ClosedByUserID = @UserID
WHERE DialysisSessionID = @ID;", ("@ID", sessionId), ("@Reason", why), ("@UserID", UserId(ctx)));
            await MarkDailyAttendanceAsync(conn, tx, s, "CANCELLED", why, UserId(ctx));
            await ReleaseMachineAsync(conn, tx, sessionId, UserId(ctx), "تحرير الجهاز بعد إلغاء الجلسة");
            await AuditWriter.WriteAsync(conn, ctx, "SESSION_CANCEL", "dialysis.DialysisSessions", sessionId.ToString(), s.StatusCode, why, tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم إلغاء الجلسة" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    // ---------- shared helpers ----------

    /// <summary>Doctors approve their own patients' sessions; admins, management and "view all" approve any.</summary>
    public static async Task<bool> CanApproveAsync(SqlConnection conn, SqlTransaction? tx, HttpContext ctx, long sessionId)
    {
        if (ctx.User.IsInRole("ADMIN") || ctx.User.IsInRole("MANAGEMENT") || ctx.User.HasPermission("PATIENT.VIEW.ALL")) return true;
        var staffId = StaffId(ctx);
        if (staffId == 0) return false;
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT COUNT(1)
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = COALESCE(ds.TreatmentGroupID, p.CurrentTreatmentGroupID)
WHERE ds.DialysisSessionID = @ID
  AND (ds.ResponsibleDoctorID = @StaffID OR tg.SupervisingDoctorID = @StaffID OR p.SupervisingDoctorID = @StaffID);";
        cmd.Parameters.AddWithValue("@ID", sessionId);
        cmd.Parameters.AddWithValue("@StaffID", staffId);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync()) > 0;
    }

    /// <summary>Frees the session's machine and closes its usage log. Safe to call more than once.</summary>
    public static async Task ReleaseMachineAsync(SqlConnection conn, SqlTransaction? tx, long sessionId, int? userId, string note)
    {
        await ExecAsync(conn, tx, @"
UPDATE logu
SET ReleasedAt = COALESCE(ReleasedAt, SYSDATETIME()),
    ReleasedByUserID = COALESCE(ReleasedByUserID, @UserID),
    StatusAfterSessionID = 1,
    Notes = COALESCE(logu.Notes + N' - ', N'') + @Note
FROM dialysis.MachineUsageLogs logu
WHERE logu.DialysisSessionID = @ID AND logu.ReleasedAt IS NULL;

-- Free the machine unless another open session is still using it.
UPDATE m
SET DeviceStatusID = 1, UpdatedAt = SYSDATETIME(), UpdatedByUserID = COALESCE(@UserID, m.UpdatedByUserID)
FROM dialysis.DialysisMachines m
INNER JOIN dialysis.DialysisSessions ds ON ds.MachineID = m.MachineID
WHERE ds.DialysisSessionID = @ID AND m.DeviceStatusID = 2
  AND NOT EXISTS (
      SELECT 1 FROM dialysis.DialysisSessions other
      INNER JOIN ref.DialysisSessionStatuses ost ON ost.SessionStatusID = other.SessionStatusID
      WHERE other.MachineID = m.MachineID AND other.DialysisSessionID <> @ID AND ost.StatusCode = N'OPEN');",
            ("@ID", sessionId), ("@UserID", userId is > 0 ? userId : null), ("@Note", note));
    }

    private static async Task<SessionState?> LoadForUpdateAsync(SqlConnection conn, SqlTransaction tx, long sessionId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        // UPDLOCK: two people pressing "end"/"approve" at the same moment are applied one after the other.
        cmd.CommandText = @"
SELECT ds.DialysisSessionID, ds.PatientID, ds.SessionDate, st.StatusCode,
       (SELECT COUNT(*) FROM dialysis.SessionReadings r WHERE r.DialysisSessionID = ds.DialysisSessionID) AS ReadingCount,
       ds.SessionNo
FROM dialysis.DialysisSessions ds WITH (UPDLOCK, ROWLOCK)
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
WHERE ds.DialysisSessionID = @ID;";
        cmd.Parameters.AddWithValue("@ID", sessionId);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return null;
        return new SessionState(reader.GetInt64(0), reader.GetInt32(1), Convert.ToDateTime(reader.GetValue(2)), reader.GetString(3), reader.GetInt32(4), reader.IsDBNull(5) ? null : reader.GetString(5));
    }

    private static Task MarkDailyAttendanceAsync(SqlConnection conn, SqlTransaction tx, SessionState s, string attendanceCode, string? note, int userId) =>
        ExecAsync(conn, tx, @"
UPDATE dialysis.PatientDailyAttendance
SET AttendanceStatusCode = @Code,
    DialysisSessionID = @SessionID,
    AttendanceNote = COALESCE(NULLIF(@Note, N''), AttendanceNote),
    UpdatedAt = SYSDATETIME(),
    UpdatedByUserID = @UserID
WHERE PatientID = @PatientID AND AttendanceDate = CONVERT(date, @SessionDate)
  AND (DialysisSessionID = @SessionID OR DialysisSessionID IS NULL);",
            ("@Code", attendanceCode), ("@SessionID", s.SessionId), ("@Note", note), ("@UserID", userId),
            ("@PatientID", s.PatientId), ("@SessionDate", s.SessionDate));

    private static async Task ExecAsync(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var (name, value) in parameters) cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
        await cmd.ExecuteNonQueryAsync();
    }

    private static bool HasAny(HttpContext ctx, params string[] permissions) => permissions.Any(ctx.User.HasPermission);
    private static IResult Bad(string message) => Results.BadRequest(new { success = false, message });
    private static IResult NotFound() => Results.NotFound(new { success = false, message = "ملف الجلسة غير موجود" });

    private static int UserId(HttpContext ctx) =>
        int.TryParse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(ClaimTypes.NameIdentifier)?.Value, out var id) ? id : 0;

    private static int StaffId(HttpContext ctx) =>
        int.TryParse(ctx.User.FindFirst("staff_id")?.Value, out var id) ? id : 0;
}
