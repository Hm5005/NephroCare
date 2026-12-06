using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

/// <summary>
/// Registry of every patient treated at the center, current and former (deceased, transferred, transplanted,
/// stopped...), with their treatment period, and their archived documents including those from other centers.
/// The historical medical file itself is the existing patient file page.
/// </summary>
public static class PatientRegistryEndpoints
{
    public static IEndpointRouteBuilder MapPatientRegistryEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/patient-registry").RequireAuthorization().WithTags("Patient registry");
        group.MapGet("", GetRegistryAsync);
        group.MapGet("/{id:int}/documents", GetDocumentsAsync);
        app.MapGroup("/api/archive").RequireAuthorization().MapGet("/documents/{id:int}/file", GetDocumentFileAsync);
        return app;
    }

    private static bool CanOpenArchive(HttpContext ctx) => ctx.User.HasPermission("ARCHIVE.OPEN") || ctx.User.HasPermission("PATIENT.ARCHIVE");

    private static async Task<IResult> GetRegistryAsync(HttpContext ctx, Db db, string? status, string? search, string? scope)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW") && !CanOpenArchive(ctx)) return PermissionExtensions.ForbiddenArabic();
        // A doctor limited to their own patients keeps that limit here too.
        if (PatientEndpoints.LimitToAssignedPatients(ctx) && !CanOpenArchive(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
;WITH S AS
(
    SELECT ds.PatientID, COUNT(*) AS SessionsCount, MIN(ds.SessionDate) AS FirstSession, MAX(ds.SessionDate) AS LastSession
    FROM dialysis.DialysisSessions ds
    INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
    WHERE st.StatusCode IN (N'OPEN', N'IN_PROGRESS', N'COMPLETED', N'WAITING_DOCTOR_APPROVAL', N'APPROVED', N'EMERGENCY_STOP')
    GROUP BY ds.PatientID
),
D AS
(
    SELECT PatientID, COUNT(*) AS DocumentsCount, SUM(CASE WHEN IsExternal = 1 THEN 1 ELSE 0 END) AS ExternalDocuments
    FROM core.PatientDocuments WHERE IsDeleted = 0 GROUP BY PatientID
)
SELECT TOP 1000 p.PatientID, p.MedicalRecordNo, p.FullNameAr, p.NationalNo, p.DateOfBirth, p.MobileNo, p.CreatedAt AS RegisteredAt,
       ps.StatusCode, ps.StatusNameAr, tg.GroupNameAr,
       ISNULL(S.SessionsCount, 0) AS SessionsCount, S.FirstSession, S.LastSession,
       ISNULL(D.DocumentsCount, 0) AS DocumentsCount, ISNULL(D.ExternalDocuments, 0) AS ExternalDocuments,
       CAST(CASE WHEN ps.StatusCode IN (N'ACTIVE', N'ON_TREATMENT', N'REGULAR', N'ABSENT', N'TEMP_STOPPED', N'HOSPITAL_REFERRAL') THEN 1 ELSE 0 END AS BIT) AS IsCurrent
FROM core.Patients p
LEFT JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN S ON S.PatientID = p.PatientID
LEFT JOIN D ON D.PatientID = p.PatientID
WHERE (@Status IS NULL OR ps.StatusCode = @Status)
  AND (@Scope IS NULL
       OR (@Scope = N'former' AND ps.StatusCode NOT IN (N'ACTIVE', N'ON_TREATMENT', N'REGULAR', N'ABSENT', N'TEMP_STOPPED', N'HOSPITAL_REFERRAL'))
       OR (@Scope = N'current' AND ps.StatusCode IN (N'ACTIVE', N'ON_TREATMENT', N'REGULAR', N'ABSENT', N'TEMP_STOPPED', N'HOSPITAL_REFERRAL')))
  AND (@Search IS NULL OR p.FullNameAr LIKE N'%' + @Search + N'%' OR p.MedicalRecordNo LIKE N'%' + @Search + N'%'
       OR p.NationalNo LIKE N'%' + @Search + N'%' OR p.MobileNo LIKE N'%' + @Search + N'%')
ORDER BY CASE WHEN S.LastSession IS NULL THEN 1 ELSE 0 END, S.LastSession DESC, p.FullNameAr;";
        cmd.Parameters.AddWithValue("@Status", string.IsNullOrWhiteSpace(status) ? DBNull.Value : status.Trim());
        cmd.Parameters.AddWithValue("@Scope", scope is "former" or "current" ? scope : DBNull.Value);
        cmd.Parameters.AddWithValue("@Search", string.IsNullOrWhiteSpace(search) ? DBNull.Value : search.Trim());
        var rows = await ReadAsync(cmd);
        await using var st = conn.CreateCommand();
        st.CommandText = "SELECT StatusCode AS Code, StatusNameAr AS Name FROM ref.PatientStatuses ORDER BY PatientStatusID";
        return Results.Ok(new { success = true, data = new { patients = rows, statuses = await ReadAsync(st) } });
    }

    private static async Task<IResult> GetDocumentsAsync(HttpContext ctx, Db db, int id)
    {
        if (!CanOpenArchive(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT d.PatientDocumentID, d.DocumentCode, d.DocumentTitle, d.DocumentType, d.DocumentDate, d.UploadedAt, d.OriginalFileName,
       d.FileExtension, d.FileSizeBytes, d.IsExternal, d.SourceFacilityName, u.DisplayName AS UploadedBy
FROM core.PatientDocuments d
LEFT JOIN sec.Users u ON u.UserID = d.UploadedByUserID
WHERE d.PatientID = @ID AND d.IsDeleted = 0
ORDER BY COALESCE(d.DocumentDate, CONVERT(date, d.UploadedAt)) DESC, d.PatientDocumentID DESC;";
        cmd.Parameters.AddWithValue("@ID", id);
        return Results.Ok(new { success = true, data = await ReadAsync(cmd) });
    }

    /// <summary>Streams one archived document. Only files inside the archive root are served.</summary>
    private static async Task<IResult> GetDocumentFileAsync(HttpContext ctx, Db db, int id)
    {
        if (!CanOpenArchive(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT COALESCE(d.PhysicalFilePath, d.FilePath), d.OriginalFileName, d.FileExtension, d.PatientID,
       (SELECT TOP 1 ArchivePath FROM dbo.Tools ORDER BY ToolID)
FROM core.PatientDocuments d WHERE d.PatientDocumentID = @ID AND d.IsDeleted = 0;";
        cmd.Parameters.AddWithValue("@ID", id);
        string? path, name, ext, root; int patientId;
        await using (var reader = await cmd.ExecuteReaderAsync())
        {
            if (!await reader.ReadAsync()) return Results.NotFound(new { success = false, message = "المستند غير موجود" });
            path = reader.IsDBNull(0) ? null : reader.GetString(0);
            name = reader.IsDBNull(1) ? null : reader.GetString(1);
            ext = reader.IsDBNull(2) ? null : reader.GetString(2);
            patientId = reader.GetInt32(3);
            root = reader.IsDBNull(4) ? null : reader.GetString(4);
        }
        if (string.IsNullOrWhiteSpace(path) || string.IsNullOrWhiteSpace(root)) return Results.NotFound(new { success = false, message = "مسار المستند غير محدد" });
        var full = Path.GetFullPath(path);
        var rootFull = Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
        if (!full.StartsWith(rootFull, StringComparison.OrdinalIgnoreCase)) return PermissionExtensions.ForbiddenArabic();
        if (!File.Exists(full)) return Results.NotFound(new { success = false, message = "ملف المستند غير موجود في مجلد الأرشيف" });
        await AuditWriter.WriteAsync(conn, ctx, "OPEN_ARCHIVE_DOCUMENT", "core.PatientDocuments", id.ToString(), null, $"patient={patientId}");
        var extension = (ext ?? Path.GetExtension(full)).ToLowerInvariant();
        var type = extension switch
        {
            ".pdf" => "application/pdf", ".png" => "image/png", ".jpg" or ".jpeg" => "image/jpeg", ".bmp" => "image/bmp",
            ".tif" or ".tiff" => "image/tiff", ".txt" => "text/plain; charset=utf-8", _ => "application/octet-stream",
        };
        return Results.File(full, type, name ?? Path.GetFileName(full), enableRangeProcessing: true);
    }

    private static async Task<List<Dictionary<string, object?>>> ReadAsync(SqlCommand cmd)
    {
        var result = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
            for (var i = 0; i < reader.FieldCount; i++)
            {
                var n = reader.GetName(i);
                row[char.ToLowerInvariant(n[0]) + n[1..]] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            }
            result.Add(row);
        }
        return result;
    }
}
