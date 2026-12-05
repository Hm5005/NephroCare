using Microsoft.Data.SqlClient;

namespace NephroCare.Api.Infrastructure;

/// <summary>
/// Automatic backups, run by the application itself so they do not depend on SQL Server Agent or on someone
/// remembering:
///   • a full backup every day at Backup:DailyAt, and at start-up when the last full backup is over a day old
///     (the computer was off at the scheduled time);
///   • a transaction-log backup every Backup:LogEveryMinutes, so at most that much work can be lost and the log
///     file stops growing (the database uses the FULL recovery model);
///   • each file is also copied to Backup:CopyTo (another disk, a USB drive or a network share), and files older
///     than Backup:KeepDays are removed from both places.
/// BACKUP writes the file as the SQL Server service account: Backup:Folder must be a local folder of the SQL
/// Server machine that this account can write to. Every run is recorded in ops.BackupRuns (System health screen).
/// </summary>
public sealed class AutoBackupService(IConfiguration config, Db db, ILogger<AutoBackupService> log) : BackgroundService
{
    private const string FullJobName = "نسخ احتياطي تلقائي كامل";
    private const string LogJobName = "نسخ احتياطي تلقائي للسجل";
    private static readonly TimeSpan CheckEvery = TimeSpan.FromMinutes(5);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        if (!config.GetValue("Backup:Enabled", true))
        {
            log.LogInformation("Automatic backups are disabled (Backup:Enabled=false).");
            return;
        }

        // Let the application finish starting before the first check.
        try { await Task.Delay(TimeSpan.FromSeconds(30), stoppingToken); } catch (OperationCanceledException) { return; }

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await RunDueBackupsAsync(stoppingToken);
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                log.LogError(ex, "Automatic backup check failed.");
            }

            try { await Task.Delay(CheckEvery, stoppingToken); } catch (OperationCanceledException) { return; }
        }
    }

    private async Task RunDueBackupsAsync(CancellationToken ct)
    {
        await using var conn = db.CreateConnection();
        await conn.OpenAsync(ct);

        var lastFull = await LastSuccessAsync(conn, "FULL", ct);
        var now = DateTime.Now;
        var dailyAt = TimeOnly.TryParse(config["Backup:DailyAt"], out var at) ? at : new TimeOnly(22, 0);
        var todaysSlot = now.Date + dailyAt.ToTimeSpan();
        var fullDue = lastFull is null
            || now - lastFull.Value > TimeSpan.FromHours(24)
            || (now >= todaysSlot && lastFull.Value < todaysSlot);
        if (fullDue)
        {
            await BackupAsync(conn, "FULL", ct);
            return;
        }

        var logEvery = config.GetValue("Backup:LogEveryMinutes", 60);
        if (logEvery <= 0) return;
        var recovery = await ScalarAsync<string>(conn, "SELECT recovery_model_desc FROM sys.databases WHERE name = DB_NAME();", ct);
        if (recovery == "SIMPLE") return;
        var lastLog = await LastSuccessAsync(conn, "LOG", ct);
        var since = lastLog is null || lastLog < lastFull ? lastFull!.Value : lastLog.Value;
        if (now - since >= TimeSpan.FromMinutes(logEvery))
            await BackupAsync(conn, "LOG", ct);
    }

    /// <summary>Runs one backup now. Also used by the "backup now" button.</summary>
    public async Task<(bool Ok, string Message, string? File)> BackupAsync(SqlConnection conn, string type, CancellationToken ct, int? userId = null)
    {
        var dbName = await ScalarAsync<string>(conn, "SELECT DB_NAME();", ct);
        var folder = await ResolveFolderAsync(conn, ct);
        // The folder may live where only SQL Server can write (its own data folder): then BACKUP reports any problem.
        try { Directory.CreateDirectory(folder); } catch (Exception ex) { log.LogWarning(ex, "Could not create {Folder}.", folder); }
        var isLog = type == "LOG";
        var file = Path.Combine(folder, $"{dbName}-{(isLog ? "LOG" : "FULL")}-{DateTime.Now:yyyyMMdd-HHmmss}.{(isLog ? "trn" : "bak")}");

        var jobId = await EnsureJobAsync(conn, isLog ? LogJobName : FullJobName, isLog ? "LOG" : "FULL", folder, ct);
        var runId = await ScalarAsync<long>(conn, @"
INSERT INTO ops.BackupRuns (BackupJobID, StartedAt, RunStatus, BackupFilePath, TriggeredByUserID)
OUTPUT INSERTED.BackupRunID
VALUES (@JobID, SYSDATETIME(), N'RUNNING', @Path, @UserID);", ct, ("@JobID", jobId), ("@Path", file), ("@UserID", userId));

        try
        {
            // CHECKSUM: SQL Server verifies every page while reading it, so a damaged page fails the backup
            // instead of being copied silently. The database name is quoted with QUOTENAME.
            var sql = isLog
                ? "DECLARE @s nvarchar(400) = N'BACKUP LOG ' + QUOTENAME(DB_NAME()) + N' TO DISK = @Path WITH INIT, CHECKSUM, NAME = N''NephroCare automatic log backup'';'; EXEC sp_executesql @s, N'@Path nvarchar(4000)', @Path;"
                : "DECLARE @s nvarchar(400) = N'BACKUP DATABASE ' + QUOTENAME(DB_NAME()) + N' TO DISK = @Path WITH INIT, CHECKSUM, NAME = N''NephroCare automatic full backup'';'; EXEC sp_executesql @s, N'@Path nvarchar(4000)', @Path;";
            await ExecAsync(conn, sql, ct, timeoutSeconds: 3600, ("@Path", file));

            var size = File.Exists(file) ? new FileInfo(file).Length : (long?)null;
            var copyNote = CopyToSecondPlace(file);
            await ExecAsync(conn, "UPDATE ops.BackupRuns SET FinishedAt = SYSDATETIME(), RunStatus = N'SUCCESS', FileSizeBytes = @Size, ErrorMessage = @Note WHERE BackupRunID = @ID;",
                ct, 30, ("@Size", size), ("@Note", copyNote), ("@ID", runId));
            RemoveOldFiles();
            log.LogInformation("{Type} backup written to {File}. {Note}", type, file, copyNote ?? "");
            return (true, copyNote is null ? "تم إنشاء النسخة الاحتياطية." : $"تم إنشاء النسخة الاحتياطية. {copyNote}", file);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            log.LogError(ex, "{Type} backup to {File} failed.", type, file);
            await ExecAsync(conn, "UPDATE ops.BackupRuns SET FinishedAt = SYSDATETIME(), RunStatus = N'FAILED', ErrorMessage = @Error WHERE BackupRunID = @ID;",
                ct, 30, ("@Error", ex.Message.Length > 1000 ? ex.Message[..1000] : ex.Message), ("@ID", runId));
            return (false, "فشل النسخ الاحتياطي: " + ex.Message, null);
        }
    }

    // Backup:Folder, or a "Backups" folder next to the database's own data file (a folder SQL Server can write to).
    private async Task<string> ResolveFolderAsync(SqlConnection conn, CancellationToken ct)
    {
        var configured = config["Backup:Folder"];
        if (!string.IsNullOrWhiteSpace(configured)) return configured;
        var dataFile = await ScalarAsync<string>(conn, "SELECT TOP 1 physical_name FROM sys.database_files WHERE type = 0 ORDER BY file_id;", ct);
        return Path.Combine(Path.GetDirectoryName(dataFile) ?? ".", "Backups");
    }

    private string? CopyToSecondPlace(string file)
    {
        var copyTo = config["Backup:CopyTo"];
        if (string.IsNullOrWhiteSpace(copyTo)) return null;
        try
        {
            Directory.CreateDirectory(copyTo);
            File.Copy(file, Path.Combine(copyTo, Path.GetFileName(file)), overwrite: true);
            return null;
        }
        catch (Exception ex)
        {
            // The backup itself succeeded; say clearly that the second copy did not.
            log.LogWarning(ex, "Copying {File} to {CopyTo} failed.", file, copyTo);
            return $"تعذر نسخ الملف إلى المكان الثاني ({copyTo}): {ex.Message}";
        }
    }

    private void RemoveOldFiles()
    {
        var keepDays = Math.Max(config.GetValue("Backup:KeepDays", 30), 2);
        var cutoff = DateTime.Now.AddDays(-keepDays);
        foreach (var folder in new[] { config["Backup:Folder"], config["Backup:CopyTo"] }.Where(f => !string.IsNullOrWhiteSpace(f) && Directory.Exists(f)))
        {
            foreach (var path in Directory.EnumerateFiles(folder!, "*-FULL-*.bak").Concat(Directory.EnumerateFiles(folder!, "*-LOG-*.trn")))
            {
                try
                {
                    if (File.GetLastWriteTime(path) < cutoff) File.Delete(path);
                }
                catch (Exception ex)
                {
                    log.LogWarning(ex, "Could not remove old backup {File}.", path);
                }
            }
        }
    }

    private static async Task<DateTime?> LastSuccessAsync(SqlConnection conn, string type, CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        // Only this database's automatic files (name-FULL-... / name-LOG-...), not manual or copied backups.
        cmd.CommandText = @"
SELECT MAX(r.StartedAt)
FROM ops.BackupRuns r
INNER JOIN ops.BackupJobs j ON j.BackupJobID = r.BackupJobID
WHERE r.RunStatus = N'SUCCESS' AND j.BackupType = @Type
  AND r.BackupFilePath LIKE N'%' + DB_NAME() + N'-' + @Type + N'-%';";
        cmd.Parameters.AddWithValue("@Type", type);
        var value = await cmd.ExecuteScalarAsync(ct);
        return value is DateTime dt ? dt : null;
    }

    private static async Task<int> EnsureJobAsync(SqlConnection conn, string name, string type, string folder, CancellationToken ct)
    {
        var id = await ScalarAsync<int?>(conn, "SELECT TOP 1 BackupJobID FROM ops.BackupJobs WHERE JobName = @Name ORDER BY BackupJobID;", ct, ("@Name", name));
        if (id is not null)
        {
            await ExecAsync(conn, "UPDATE ops.BackupJobs SET TargetPath = @Path, IsActive = 1 WHERE BackupJobID = @ID;", ct, 30, ("@Path", folder), ("@ID", id));
            return id.Value;
        }
        return await ScalarAsync<int>(conn, @"
INSERT INTO ops.BackupJobs (JobName, BackupType, ScheduleText, TargetPath, IsActive)
OUTPUT INSERTED.BackupJobID
VALUES (@Name, @Type, @Schedule, @Path, 1);", ct, ("@Name", name), ("@Type", type), ("@Schedule", type == "LOG" ? "كل ساعة" : "يوميًا"), ("@Path", folder));
    }

    private static async Task<T> ScalarAsync<T>(SqlConnection conn, string sql, CancellationToken ct, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        foreach (var (name, value) in parameters) cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
        var result = await cmd.ExecuteScalarAsync(ct);
        if (result is null or DBNull) return default!;
        return (T)Convert.ChangeType(result, Nullable.GetUnderlyingType(typeof(T)) ?? typeof(T));
    }

    private static async Task ExecAsync(SqlConnection conn, string sql, CancellationToken ct, int timeoutSeconds = 30, params (string Name, object? Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        cmd.CommandTimeout = timeoutSeconds;
        foreach (var (name, value) in parameters) cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
        await cmd.ExecuteNonQueryAsync(ct);
    }
}
