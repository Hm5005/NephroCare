using System.Data;
using System.Net;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class PatientEndpoints
{
    public static IEndpointRouteBuilder MapPatientEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/patients").RequireAuthorization().WithTags("Patients");

        group.MapGet("/lookups", GetLookupsAsync);
        group.MapGet("/", SearchAsync);
        group.MapGet("/{id:int}", GetAsync);
        group.MapGet("/{id:int}/timeline", GetTimelineAsync);
        group.MapGet("/{id:int}/context", GetContextAsync);
        group.MapPost("/", SaveAsync);
        group.MapPut("/{id:int}", UpdateAsync);
        group.MapDelete("/{id:int}", DeleteAsync);
        group.MapGet("/{id:int}/photo", GetPhotoAsync);
        group.MapPost("/{id:int}/photo", UploadPhotoAsync).DisableAntiforgery();
        group.MapPost("/{id:int}/smart-card", IssueSmartCardAsync);
        group.MapGet("/{id:int}/smart-card/print", PrintSmartCardAsync);

        return app;
    }

    private static async Task<IResult> GetLookupsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var data = new
        {
            Nationalities = await LoadLookupAsync(conn, "SELECT NationalityID, NationalityCode, NationalityNameAr FROM ref.Nationalities WHERE IsActive = 1 ORDER BY NationalityNameAr"),
            Cities = await LoadLookupAsync(conn, "SELECT CityID, CityCode, CityNameAr FROM ref.Cities WHERE IsActive = 1 ORDER BY CityNameAr"),
            BloodGroups = await LoadLookupAsync(conn, "SELECT BloodGroupID, BloodGroupCode, BloodGroupCode FROM ref.BloodGroups WHERE IsActive = 1 ORDER BY BloodGroupID"),
            MaritalStatuses = await LoadLookupAsync(conn, "SELECT MaritalStatusID, CAST(MaritalStatusID AS NVARCHAR(20)), StatusNameAr FROM ref.MaritalStatuses WHERE IsActive = 1 ORDER BY MaritalStatusID"),
            TreatmentGroups = await LoadLookupAsync(conn, "SELECT TreatmentGroupID, GroupCode, GroupNameAr FROM dialysis.TreatmentGroups WHERE IsActive = 1 ORDER BY GroupNameAr"),
            PatientStatuses = await LoadLookupAsync(conn, "SELECT PatientStatusID, StatusCode, StatusNameAr FROM ref.PatientStatuses ORDER BY PatientStatusID"),
            Doctors = await LoadLookupAsync(conn, "SELECT StaffID, ISNULL(StaffNo, N''), FullNameAr FROM core.Staff WHERE IsActive = 1 AND IsDoctor = 1 ORDER BY FullNameAr")
        };

        return Results.Ok(new { success = true, data });
    }

    private static async Task<IResult> SearchAsync(
        string? search,
        string? fileNo,
        string? registrationNo,
        string? nationalNo,
        string? phone,
        string? city,
        string? nationality,
        string? gender,
        string? doctor,
        string? treatmentGroup,
        string? patientStatus,
        string? infection,
        bool? infectionPositive,
        int? doctorId,
        int? page,
        int? pageSize,
        Db db,
        HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var size = Math.Clamp(pageSize ?? 50, 10, 200);
        var pageNo = Math.Max(page ?? 1, 1);

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT p.PatientID, p.MedicalRecordNo, p.RegistrationNo, p.FullNameAr, p.NationalNo,
       g.GenderNameAr, ps.StatusNameAr, p.MobileNo, COALESCE(c.CityNameAr, p.CityName) AS CityName,
       n.NationalityNameAr, tg.GroupNameAr, doc.FullNameAr AS DoctorName, it.InfectionNameAr,
       COUNT(*) OVER() AS TotalCount
FROM core.Patients p
INNER JOIN ref.Genders g ON g.GenderID = p.GenderID
INNER JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
LEFT JOIN ref.Cities c ON c.CityID = p.CityID
LEFT JOIN ref.Nationalities n ON n.NationalityID = p.NationalityID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
WHERE p.PatientStatusID <> 2
  AND (@LimitToAssigned = 0 OR tg.SupervisingDoctorID = @StaffID OR p.SupervisingDoctorID = @StaffID
       OR EXISTS (SELECT 1 FROM core.PatientDoctorAssignments a WHERE a.PatientID = p.PatientID AND a.DoctorStaffID = @StaffID AND a.IsPrimary = 1 AND a.EndDate IS NULL)
       OR EXISTS (SELECT 1 FROM dialysis.DialysisSessions ds WHERE ds.PatientID = p.PatientID AND ds.ResponsibleDoctorID = @StaffID))
  AND (@Search IS NULL
       OR p.FullNameAr LIKE @Like
       OR p.MedicalRecordNo LIKE @Like
       OR p.RegistrationNo LIKE @Like
       OR p.NationalNo LIKE @Like
       OR p.MobileNo LIKE @Like
       OR p.PhoneNo LIKE @Like
       OR p.CityName LIKE @Like
       OR c.CityNameAr LIKE @Like
       OR n.NationalityNameAr LIKE @Like
       OR doc.FullNameAr LIKE @Like
       OR tg.GroupNameAr LIKE @Like)
  AND (@FileNo IS NULL OR p.MedicalRecordNo LIKE @FileNoLike)
  AND (@RegistrationNo IS NULL OR p.RegistrationNo LIKE @RegistrationNoLike)
  AND (@NationalNo IS NULL OR p.NationalNo LIKE @NationalNoLike)
  AND (@Phone IS NULL OR p.MobileNo LIKE @PhoneLike OR p.PhoneNo LIKE @PhoneLike)
  AND (@City IS NULL OR p.CityName LIKE @CityLike OR c.CityNameAr LIKE @CityLike)
  AND (@Nationality IS NULL OR n.NationalityNameAr LIKE @NationalityLike)
  AND (@Gender IS NULL OR g.GenderNameAr LIKE @GenderLike)
  AND (@Doctor IS NULL OR doc.FullNameAr LIKE @DoctorLike)
  AND (@DoctorID IS NULL OR doc.StaffID = @DoctorID)
  AND (@TreatmentGroup IS NULL OR tg.GroupNameAr LIKE @TreatmentGroupLike)
  AND (@PatientStatus IS NULL OR ps.StatusNameAr LIKE @PatientStatusLike)
  AND (@Infection IS NULL OR it.InfectionNameAr LIKE @InfectionLike)
  AND (@InfectionPositive IS NULL OR p.CurrentInfectionTypeID <> 1)
ORDER BY p.PatientID DESC
OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;";
        cmd.Parameters.AddWithValue("@Skip", (pageNo - 1) * size);
        cmd.Parameters.AddWithValue("@Take", size);
        var term = string.IsNullOrWhiteSpace(search) ? null : search.Trim();
        cmd.Parameters.AddWithValue("@Search", (object?)term ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Like", $"%{term}%");
        AddSearchParam(cmd, "@FileNo", fileNo);
        AddSearchParam(cmd, "@RegistrationNo", registrationNo);
        AddSearchParam(cmd, "@NationalNo", nationalNo);
        AddSearchParam(cmd, "@Phone", phone);
        AddSearchParam(cmd, "@City", city);
        AddSearchParam(cmd, "@Nationality", nationality);
        AddSearchParam(cmd, "@Gender", gender);
        AddSearchParam(cmd, "@Doctor", doctor);
        AddSearchParam(cmd, "@TreatmentGroup", treatmentGroup);
        AddSearchParam(cmd, "@PatientStatus", patientStatus);
        AddSearchParam(cmd, "@Infection", infection);
        cmd.Parameters.AddWithValue("@InfectionPositive", infectionPositive == true ? 1 : DBNull.Value);
        cmd.Parameters.AddWithValue("@DoctorID", doctorId is > 0 ? doctorId.Value : DBNull.Value);
        cmd.Parameters.AddWithValue("@LimitToAssigned", LimitToAssignedPatients(ctx) ? 1 : 0);
        cmd.Parameters.AddWithValue("@StaffID", GetStaffId(ctx));

        var rows = new List<PatientListItem>();
        var total = 0;
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            total = reader.GetInt32(13);
            rows.Add(new PatientListItem(
                reader.GetInt32(0),
                reader.GetString(1),
                reader.IsDBNull(2) ? null : reader.GetString(2),
                reader.GetString(3),
                reader.IsDBNull(4) ? null : reader.GetString(4),
                reader.GetString(5),
                reader.GetString(6),
                reader.IsDBNull(7) ? null : reader.GetString(7),
                reader.IsDBNull(8) ? null : reader.GetString(8),
                reader.IsDBNull(9) ? null : reader.GetString(9),
                reader.IsDBNull(10) ? null : reader.GetString(10),
                reader.IsDBNull(11) ? null : reader.GetString(11),
                reader.IsDBNull(12) ? null : reader.GetString(12)));
        }

        if (rows.Count == 0 && pageNo > 1)
        {
            // Page beyond the end (e.g. after a filter change): report the real total so the UI can step back.
            await reader.CloseAsync();
            cmd.Parameters["@Skip"].Value = 0;
            cmd.Parameters["@Take"].Value = 1;
            total = await CountOnlyAsync(cmd);
        }

        return Results.Ok(new { success = true, data = new { items = rows, total, page = pageNo, pageSize = size } });
    }

    private static async Task<int> CountOnlyAsync(SqlCommand cmd)
    {
        await using var reader = await cmd.ExecuteReaderAsync();
        return await reader.ReadAsync() ? reader.GetInt32(13) : 0;
    }

    private static void AddSearchParam(SqlCommand cmd, string name, string? value)
    {
        var clean = string.IsNullOrWhiteSpace(value) ? null : value.Trim();
        cmd.Parameters.AddWithValue(name, (object?)clean ?? DBNull.Value);
        cmd.Parameters.AddWithValue($"{name}Like", $"%{clean}%");
    }

    private static async Task<IResult> GetAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var patient = await FindPatientAsync(conn, id);
        if (patient is not null && !await CanAccessPatientAsync(conn, ctx, id))
        {
            await AuditWriter.WriteAsync(conn, ctx, "UNAUTHORIZED_PATIENT_ACCESS", "core.Patients", id.ToString(), null, "رفض فتح ملف مريض خارج مجموعة الطبيب");
            return PermissionExtensions.ForbiddenArabic();
        }
        return patient is null
            ? Results.NotFound(new { success = false, message = "المريض غير موجود" })
            : Results.Ok(new { success = true, data = patient });
    }

    private static async Task<IResult> GetTimelineAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW") && !ctx.User.HasPermission("EMR.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var patient = await FindPatientAsync(conn, id);
        if (patient is null) return Results.NotFound(new { success = false, message = "المريض غير موجود" });
        if (!await CanAccessPatientAsync(conn, ctx, id))
        {
            await AuditWriter.WriteAsync(conn, ctx, "UNAUTHORIZED_PATIENT_TIMELINE_ACCESS", "core.Patients", id.ToString(), null, "رفض فتح Timeline مريض خارج مجموعة الطبيب");
            return PermissionExtensions.ForbiddenArabic();
        }

        // Same rule as the medical file: each kind of event only for the users allowed to see that section.
        bool Any(params string[] codes) => codes.Any(ctx.User.HasPermission);
        var sessions = Any("SESSION.VIEW", "DOCTOR.WORKSPACE", "EMR.VIEW");
        var labs = Any("LAB.VIEW", "DOCTOR.WORKSPACE", "EMR.VIEW");
        var meds = Any("PHARMACY.VIEW", "INVENTORY.VIEW", "DOCTOR.WORKSPACE", "EMR.VIEW");
        var items = (await LoadTimelineAsync(conn, id)).Where(i => i.EventType switch
        {
            "SESSION" or "ATTENDANCE_ABSENCE" => sessions,
            "LAB_ORDER" or "LAB_RESULT" => labs,
            "MEDICATION" => meds,
            _ => true
        }).ToList();
        return Results.Ok(new { success = true, data = new PatientTimelineResponse(patient, items) });
    }

    private static async Task<IResult> SaveAsync(SavePatientRequest request, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var validation = Validate(request);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var mrn = await Numbering.NextAsync(conn, "PATIENT_FILE");
        var registrationNo = await Numbering.NextAsync(conn, "PATIENT_REG");

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO core.Patients
(
    MedicalRecordNo, RegistrationNo, NationalNo, FullNameAr, FullNameEn, GenderID, DateOfBirth, MobileNo, PhoneNo,
    PhotoPath,
    AddressText, CityName, CityID, NationalityID, BloodGroupID, MaritalStatusID,
    ContactPersonName, EmergencyPhone, Occupation, RegistrationDate, PrimaryDiagnosis,
    KidneyFailureCause, ChronicDiseasesText, HasDiabetes, HasHypertension, HasHeartDisease,
    HasLiverDisease, OtherDiseasesText, DrugAllergiesText, AdditionalMedicalNotes,
    CurrentTreatmentGroupID, CurrentInfectionTypeID, PatientStatusID, QRCodeValue, CreatedByUserID
)
OUTPUT INSERTED.PatientID
VALUES
(
    @MedicalRecordNo, @RegistrationNo, @NationalNo, @FullNameAr, @FullNameEn, @GenderID, @DateOfBirth, @MobileNo, @PhoneNo,
    (SELECT TOP 1 PhotoPath + N'\' + @MedicalRecordNo + N'.jpg' FROM dbo.Tools WHERE ToolID = 1),
    @AddressText, @CityName, @CityID, @NationalityID, @BloodGroupID, @MaritalStatusID,
    @ContactPersonName, @EmergencyPhone, @Occupation, @RegistrationDate, @PrimaryDiagnosis,
    @KidneyFailureCause, @ChronicDiseasesText, @HasDiabetes, @HasHypertension, @HasHeartDisease,
    @HasLiverDisease, @OtherDiseasesText, @DrugAllergiesText, @AdditionalMedicalNotes,
    @CurrentTreatmentGroupID, 1, @PatientStatusID, @QRCodeValue, @UserID
);";
        AddPatientParameters(cmd, request, mrn, registrationNo, GetUserId(ctx));
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        await AssignTreatmentGroupAsync(conn, id, request.CurrentTreatmentGroupId, GetUserId(ctx));
        return Results.Created($"/api/patients/{id}", new { success = true, message = "تم حفظ المريض بنجاح", data = new { patientId = id } });
    }

    private static async Task<IResult> UpdateAsync(int id, SavePatientRequest request, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var validation = Validate(request);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE core.Patients
SET NationalNo = @NationalNo,
    FullNameAr = @FullNameAr,
    FullNameEn = @FullNameEn,
    GenderID = @GenderID,
    DateOfBirth = @DateOfBirth,
    MobileNo = @MobileNo,
    PhoneNo = @PhoneNo,
    AddressText = @AddressText,
    CityName = @CityName,
    CityID = @CityID,
    NationalityID = @NationalityID,
    BloodGroupID = @BloodGroupID,
    MaritalStatusID = @MaritalStatusID,
    ContactPersonName = @ContactPersonName,
    EmergencyPhone = @EmergencyPhone,
    Occupation = @Occupation,
    RegistrationDate = @RegistrationDate,
    PrimaryDiagnosis = @PrimaryDiagnosis,
    KidneyFailureCause = @KidneyFailureCause,
    ChronicDiseasesText = @ChronicDiseasesText,
    HasDiabetes = @HasDiabetes,
    HasHypertension = @HasHypertension,
    HasHeartDisease = @HasHeartDisease,
    HasLiverDisease = @HasLiverDisease,
    OtherDiseasesText = @OtherDiseasesText,
    DrugAllergiesText = @DrugAllergiesText,
    AdditionalMedicalNotes = @AdditionalMedicalNotes,
    CurrentTreatmentGroupID = @CurrentTreatmentGroupID,
    PatientStatusID = @PatientStatusID,
    UpdatedAt = SYSDATETIME(),
    UpdatedByUserID = @UserID
WHERE PatientID = @PatientID;";
        AddPatientParameters(cmd, request, request.MedicalRecordNo ?? "", request.RegistrationNo, GetUserId(ctx));
        cmd.Parameters.AddWithValue("@PatientID", id);
        var affected = await cmd.ExecuteNonQueryAsync();
        if (affected > 0) await AssignTreatmentGroupAsync(conn, id, request.CurrentTreatmentGroupId, GetUserId(ctx));
        return affected == 0
            ? Results.NotFound(new { success = false, message = "المريض غير موجود" })
            : Results.Ok(new { success = true, message = "تم تحديث بيانات المريض" });
    }

    private static async Task<IResult> DeleteAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE core.Patients
SET PatientStatusID = 2,
    UpdatedAt = SYSDATETIME(),
    UpdatedByUserID = @UserID
WHERE PatientID = @PatientID;";
        cmd.Parameters.AddWithValue("@PatientID", id);
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        var affected = await cmd.ExecuteNonQueryAsync();
        return affected == 0
            ? Results.NotFound(new { success = false, message = "المريض غير موجود" })
            : Results.Ok(new { success = true, message = "تم إيقاف ملف المريض" });
    }

    private static async Task<IResult> IssueSmartCardAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.CARD")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var patient = await FindPatientAsync(conn, id);
        if (patient is null) return Results.NotFound(new { success = false, message = "المريض غير موجود" });

        var cardNo = $"CARD-{patient.PatientId:D6}-{DateTime.Now:yyMMddHHmm}";
        var qr = $"NEPHROCARE|PATIENT|{patient.MedicalRecordNo}";

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE core.PatientSmartCards SET IsActive = 0, DeactivatedAt = SYSDATETIME(), DeactivationReason = N'إصدار بطاقة جديدة'
WHERE PatientID = @PatientID AND IsActive = 1;

INSERT INTO core.PatientSmartCards (PatientID, CardNo, QRCodeValue, IssuedByUserID)
VALUES (@PatientID, @CardNo, @QRCodeValue, @UserID);

UPDATE core.Patients SET QRCodeValue = @QRCodeValue WHERE PatientID = @PatientID;";
        cmd.Parameters.AddWithValue("@PatientID", id);
        cmd.Parameters.AddWithValue("@CardNo", cardNo);
        cmd.Parameters.AddWithValue("@QRCodeValue", qr);
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        await cmd.ExecuteNonQueryAsync();

        return Results.Ok(new { success = true, message = "تم إصدار البطاقة الذكية", data = new { cardNo, qrCodeValue = qr } });
    }

    private static async Task<IResult> GetPhotoAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW") && !ctx.User.HasPermission("EMR.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await CanAccessPatientAsync(conn, ctx, id)) return PermissionExtensions.ForbiddenArabic();

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT PhotoPath FROM core.Patients WHERE PatientID = @PatientID;";
        cmd.Parameters.AddWithValue("@PatientID", id);
        var photoPath = Convert.ToString(await cmd.ExecuteScalarAsync());
        if (string.IsNullOrWhiteSpace(photoPath) || !File.Exists(photoPath))
            return Results.NotFound(new { success = false, message = "لا توجد صورة محفوظة لهذا المريض" });

        var bytes = await File.ReadAllBytesAsync(photoPath);
        return Results.File(bytes, ContentTypeFor(photoPath));
    }

    private static async Task<IResult> UploadPhotoAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (!ctx.Request.HasFormContentType)
            return Results.BadRequest(new { success = false, message = "يجب إرسال الصورة بصيغة multipart/form-data" });

        var form = await ctx.Request.ReadFormAsync();
        var file = form.Files.GetFile("file");
        if (file is null || file.Length == 0)
            return Results.BadRequest(new { success = false, message = "اختيار الصورة مطلوب" });
        if (file.Length > 5 * 1024 * 1024)
            return Results.BadRequest(new { success = false, message = "حجم الصورة يجب ألا يتجاوز 5MB" });

        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (extension is not ".jpg" and not ".jpeg" and not ".png" and not ".webp")
            return Results.BadRequest(new { success = false, message = "صيغة الصورة المسموحة: JPG أو PNG أو WEBP" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        await using var patientCmd = conn.CreateCommand();
        patientCmd.CommandText = "SELECT MedicalRecordNo FROM core.Patients WHERE PatientID = @PatientID;";
        patientCmd.Parameters.AddWithValue("@PatientID", id);
        var medicalRecordNo = Convert.ToString(await patientCmd.ExecuteScalarAsync());
        if (string.IsNullOrWhiteSpace(medicalRecordNo))
            return Results.NotFound(new { success = false, message = "المريض غير موجود" });

        await using var toolsCmd = conn.CreateCommand();
        toolsCmd.CommandText = "SELECT TOP 1 PhotoPath FROM dbo.Tools ORDER BY ToolID;";
        var root = Convert.ToString(await toolsCmd.ExecuteScalarAsync());
        if (string.IsNullOrWhiteSpace(root))
            return Results.BadRequest(new { success = false, message = "مسار الصور غير محدد في Tools.PhotoPath" });

        Directory.CreateDirectory(root);
        var fileName = $"{SanitizeFileName(medicalRecordNo)}{extension}";
        var physicalPath = Path.Combine(root, fileName);
        await using (var stream = File.Create(physicalPath))
        {
            await file.CopyToAsync(stream);
        }

        await using var updateCmd = conn.CreateCommand();
        updateCmd.CommandText = @"
UPDATE core.Patients
SET PhotoPath = @PhotoPath,
    UpdatedAt = SYSDATETIME(),
    UpdatedByUserID = @UserID
WHERE PatientID = @PatientID;";
        updateCmd.Parameters.AddWithValue("@PhotoPath", physicalPath);
        updateCmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        updateCmd.Parameters.AddWithValue("@PatientID", id);
        await updateCmd.ExecuteNonQueryAsync();

        await AuditWriter.WriteAsync(conn, ctx, "UPLOAD_PATIENT_PHOTO", "core.Patients", id.ToString(), null, physicalPath);
        return Results.Ok(new { success = true, message = "تم حفظ صورة المريض", data = new { photoPath = physicalPath, photoUrl = $"/api/patients/{id}/photo" } });
    }

    private static async Task<IResult> PrintSmartCardAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.CARD")) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1
    p.PatientID, p.FullNameAr, p.MedicalRecordNo, p.RegistrationNo, p.NationalNo,
    g.GenderNameAr, n.NationalityNameAr, COALESCE(c.CityNameAr, p.CityName) AS CityName,
    p.RegistrationDate, p.MobileNo, ps.StatusNameAr,
    tg.GroupNameAr, tg.ScheduledDays, tg.StartTime, tg.EndTime,
    doc.FullNameAr AS DoctorName, sh.ShiftNameAr, it.InfectionNameAr,
    sc.PatientSmartCardID, sc.CardNo
FROM core.Patients p
LEFT JOIN ref.Genders g ON g.GenderID = p.GenderID
LEFT JOIN ref.Nationalities n ON n.NationalityID = p.NationalityID
LEFT JOIN ref.Cities c ON c.CityID = p.CityID
LEFT JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID = tg.SupervisingDoctorID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = tg.ShiftTypeID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
LEFT JOIN core.PatientSmartCards sc ON sc.PatientID = p.PatientID AND sc.IsActive = 1
WHERE p.PatientID = @PatientID
ORDER BY sc.PatientSmartCardID DESC;";
        cmd.Parameters.AddWithValue("@PatientID", id);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return Results.NotFound(new { success = false, message = "المريض غير موجود" });

        var payload = new Dictionary<string, string?>
        {
            ["name"] = ReadString(reader, 1),
            ["fileNo"] = ReadString(reader, 2),
            ["registrationNo"] = ReadString(reader, 3),
            ["nationalNo"] = ReadString(reader, 4),
            ["gender"] = ReadString(reader, 5),
            ["nationality"] = ReadString(reader, 6),
            ["city"] = ReadString(reader, 7),
            ["registrationDate"] = reader.IsDBNull(8) ? null : reader.GetDateTime(8).ToString("yyyy-MM-dd"),
            ["phone"] = ReadString(reader, 9),
            ["status"] = ReadString(reader, 10),
            ["treatmentGroup"] = ReadString(reader, 11),
            ["days"] = ReadString(reader, 12),
            ["startTime"] = reader.IsDBNull(13) ? null : reader.GetTimeSpan(13).ToString(@"hh\:mm"),
            ["endTime"] = reader.IsDBNull(14) ? null : reader.GetTimeSpan(14).ToString(@"hh\:mm"),
            ["doctor"] = ReadString(reader, 15),
            ["shift"] = ReadString(reader, 16),
            ["infection"] = ReadString(reader, 17)
        };
        var cardId = reader.IsDBNull(18) ? 0 : reader.GetInt64(18);
        var cardNo = reader.IsDBNull(19) ? $"CARD-{id:D6}" : reader.GetString(19);
        // Keep Arabic readable (not escaped) so the QR stays compact and scannable.
        var qrPayload = JsonSerializer.Serialize(payload, new JsonSerializerOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping });
        await reader.CloseAsync();

        if (cardId == 0)
        {
            await using var issue = conn.CreateCommand();
            issue.CommandText = @"
INSERT INTO core.PatientSmartCards (PatientID, CardNo, QRCodeValue, IssuedByUserID, CardSnapshotJson)
OUTPUT INSERTED.PatientSmartCardID
VALUES (@PatientID, @CardNo, @QRCodeValue, @UserID, @Snapshot);";
            issue.Parameters.AddWithValue("@PatientID", id);
            issue.Parameters.AddWithValue("@CardNo", cardNo);
            // QRCodeValue is a short lookup reference (same format as the card-issue endpoint); the full data goes in CardSnapshotJson.
            issue.Parameters.AddWithValue("@QRCodeValue", $"NEPHROCARE|PATIENT|{payload["fileNo"]}");
            issue.Parameters.AddWithValue("@UserID", GetUserId(ctx));
            issue.Parameters.AddWithValue("@Snapshot", qrPayload);
            cardId = Convert.ToInt64(await issue.ExecuteScalarAsync());
        }

        await using var log = conn.CreateCommand();
        log.CommandText = @"
UPDATE core.PatientSmartCards
SET PrintCount = PrintCount + 1,
    LastPrintedAt = SYSDATETIME(),
    LastPrintedByUserID = @UserID,
    CardSnapshotJson = @Snapshot
WHERE PatientSmartCardID = @CardID;

INSERT INTO core.PatientSmartCardPrints (PatientSmartCardID, PatientID, PrintedByUserID, PrintReason, SnapshotJson)
VALUES (@CardID, @PatientID, @UserID, N'طباعة بطاقة المريض', @Snapshot);

UPDATE core.Patients
SET CardLockedAt = ISNULL(CardLockedAt, SYSDATETIME()),
    CardLockedByUserID = ISNULL(CardLockedByUserID, @UserID)
WHERE PatientID = @PatientID;";
        log.Parameters.AddWithValue("@CardID", cardId);
        log.Parameters.AddWithValue("@PatientID", id);
        log.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        log.Parameters.AddWithValue("@Snapshot", qrPayload);
        await log.ExecuteNonQueryAsync();

        string V(string key) => H(payload.TryGetValue(key, out var value) ? value : "");
        var qrUrl = BuildLocalQrDataUri(qrPayload);
        var html = $@"<!doctype html><html lang=""ar"" dir=""rtl""><head><meta charset=""utf-8""><title>بطاقة مريض</title>
<style>
body{{font-family:Arial,Tahoma,sans-serif;background:#f1f5f9;margin:0;padding:24px;color:#0f172a}}.sheet{{width:210mm;margin:auto;display:grid;grid-template-columns:1fr 1fr;gap:14mm}}.card{{width:85.6mm;height:54mm;background:white;border:1px solid #0ea5e9;border-radius:10px;box-shadow:0 10px 30px #0002;padding:12px;box-sizing:border-box;position:relative;overflow:hidden}}.brand{{font-weight:900;color:#0369a1;font-size:14px;border-bottom:1px solid #bae6fd;padding-bottom:5px;margin-bottom:8px}}.name{{font-size:17px;font-weight:900;margin:2px 0 8px}}.grid{{display:grid;grid-template-columns:1fr 1fr;gap:4px 8px;font-size:10px}}.label{{color:#64748b}}.value{{font-weight:800}}.photo{{position:absolute;left:10px;top:38px;width:22mm;height:25mm;border:1px solid #cbd5e1;border-radius:7px;background:#e0f2fe;display:flex;align-items:center;justify-content:center;font-size:10px;color:#0369a1}}.back .qr{{display:block;width:30mm;height:30mm;margin:3mm auto 2mm}}.hint{{font-size:8px;text-align:center;color:#64748b;margin-top:2mm}}@media print{{body{{background:white;padding:0}}.sheet{{box-shadow:none;margin:12mm auto}}.card{{box-shadow:none;break-inside:avoid}}button{{display:none}}}}
</style></head>
<body><button onclick=""window.print()"">طباعة البطاقة</button><div class=""sheet"">
<section class=""card""><div class=""brand"">NephroCareSys - بطاقة مريض</div><div class=""photo"">صورة</div><div class=""name"">{V("name")}</div><div class=""grid""><span class=""label"">رقم الملف</span><span class=""value"">{V("fileNo")}</span><span class=""label"">رقم التسجيل</span><span class=""value"">{V("registrationNo")}</span><span class=""label"">الرقم الوطني</span><span class=""value"">{V("nationalNo")}</span><span class=""label"">الجنس</span><span class=""value"">{V("gender")}</span><span class=""label"">الجنسية</span><span class=""value"">{V("nationality")}</span><span class=""label"">المدينة</span><span class=""value"">{V("city")}</span><span class=""label"">الطبيب</span><span class=""value"">{V("doctor")}</span><span class=""label"">المجموعة</span><span class=""value"">{V("treatmentGroup")}</span><span class=""label"">الأيام</span><span class=""value"">{V("days")}</span><span class=""label"">الهاتف</span><span class=""value"">{V("phone")}</span></div></section>
<section class=""card back""><div class=""brand"">الوجه الخلفي - بيانات QR</div><img class=""qr"" src=""{qrUrl}""><div class=""grid""><span class=""label"">الوردية</span><span class=""value"">{V("shift")}</span><span class=""label"">وقت الجلسة</span><span class=""value"">{V("startTime")} - {V("endTime")}</span><span class=""label"">تاريخ التسجيل</span><span class=""value"">{V("registrationDate")}</span><span class=""label"">حالة الملف</span><span class=""value"">{V("status")}</span></div><div class=""hint"">حالة العدوى وباقي بيانات الملف محفوظة داخل رمز QR فقط.</div></section>
</div></body></html>";
        return Results.Content(html, "text/html; charset=utf-8");
    }

    // Compact header data shown on every screen that works on one patient (session, lab, file).
    // Allergies and infection are included on purpose: they must be visible wherever the patient is treated.
    private static async Task<IResult> GetContextAsync(int id, Db db, HttpContext ctx)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await CanAccessPatientAsync(conn, ctx, id)) return PermissionExtensions.ForbiddenArabic();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT p.PatientID, p.FullNameAr, p.MedicalRecordNo, ps.StatusNameAr,
       DATEDIFF(year, p.DateOfBirth, GETDATE()) AS Age,
       it.InfectionNameAr, p.CurrentInfectionTypeID,
       tg.GroupNameAr, doc.FullNameAr AS DoctorName,
       p.DrugAllergiesText, bg.BloodGroupCode
FROM core.Patients p
INNER JOIN ref.PatientStatuses ps ON ps.PatientStatusID = p.PatientStatusID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID = p.CurrentInfectionTypeID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID = COALESCE(tg.SupervisingDoctorID, p.SupervisingDoctorID)
LEFT JOIN ref.BloodGroups bg ON bg.BloodGroupID = p.BloodGroupID
WHERE p.PatientID = @ID;";
        cmd.Parameters.AddWithValue("@ID", id);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return Results.NotFound(new { success = false, message = "المريض غير موجود" });
        string? Text(int i) => reader.IsDBNull(i) ? null : Convert.ToString(reader.GetValue(i));
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                patientId = reader.GetInt32(0),
                fullNameAr = Text(1),
                medicalRecordNo = Text(2),
                statusNameAr = Text(3),
                age = reader.IsDBNull(4) ? (int?)null : reader.GetInt32(4),
                infectionNameAr = Text(5),
                infectionTypeId = reader.IsDBNull(6) ? (int?)null : Convert.ToInt32(reader.GetValue(6)),
                treatmentGroupNameAr = Text(7),
                doctorName = Text(8),
                drugAllergiesText = Text(9),
                bloodGroupName = Text(10)
            }
        });
    }

    private static string H(string? value) => WebUtility.HtmlEncode(value ?? "");

    // QR is generated on the server so patient data never leaves the center's network.
    private static string BuildLocalQrDataUri(string payload)
    {
        using var generator = new QRCoder.QRCodeGenerator();
        using var data = generator.CreateQrCode(payload, QRCoder.QRCodeGenerator.ECCLevel.M, forceUtf8: true);
        var png = new QRCoder.PngByteQRCode(data).GetGraphic(6);
        return "data:image/png;base64," + Convert.ToBase64String(png);
    }

    private static IResult? Validate(SavePatientRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.FullNameAr))
            return Results.BadRequest(new { success = false, message = "اسم المريض مطلوب" });
        if (request.GenderId is < 1 or > 2)
            return Results.BadRequest(new { success = false, message = "الجنس غير صحيح" });
        return null;
    }

    private static async Task<PatientDetails?> FindPatientAsync(SqlConnection conn, int id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT PatientID, MedicalRecordNo, RegistrationNo, FullNameAr, FullNameEn, NationalNo, GenderID, DateOfBirth, MobileNo, PhoneNo,
       AddressText, CityName, CityID, NationalityID, BloodGroupID, MaritalStatusID, ContactPersonName,
       EmergencyPhone, Occupation, RegistrationDate, PrimaryDiagnosis, KidneyFailureCause, ChronicDiseasesText,
       HasDiabetes, HasHypertension, HasHeartDisease, HasLiverDisease, OtherDiseasesText, DrugAllergiesText,
       AdditionalMedicalNotes, CurrentTreatmentGroupID, PatientStatusID, QRCodeValue
       , PhotoPath
FROM core.Patients
WHERE PatientID = @PatientID;";
        cmd.Parameters.AddWithValue("@PatientID", id);
        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        return new PatientDetails(
            reader.GetInt32(0),
            reader.GetString(1),
            ReadString(reader, 2),
            reader.GetString(3),
            ReadString(reader, 4),
            ReadString(reader, 5),
            reader.GetByte(6),
            reader.IsDBNull(7) ? null : reader.GetDateTime(7),
            ReadString(reader, 8),
            ReadString(reader, 9),
            ReadString(reader, 10),
            ReadString(reader, 11),
            ReadInt(reader, 12),
            ReadInt(reader, 13),
            ReadByte(reader, 14),
            ReadByte(reader, 15),
            ReadString(reader, 16),
            ReadString(reader, 17),
            ReadString(reader, 18),
            reader.IsDBNull(19) ? null : reader.GetDateTime(19),
            ReadString(reader, 20),
            ReadString(reader, 21),
            ReadString(reader, 22),
            reader.GetBoolean(23),
            reader.GetBoolean(24),
            reader.GetBoolean(25),
            reader.GetBoolean(26),
            ReadString(reader, 27),
            ReadString(reader, 28),
            ReadString(reader, 29),
            ReadInt(reader, 30),
            reader.GetByte(31),
            ReadString(reader, 32),
            ReadString(reader, 33));
    }

    private static void AddPatientParameters(SqlCommand cmd, SavePatientRequest request, string medicalRecordNo, string? registrationNo, int userId)
    {
        cmd.Parameters.AddWithValue("@MedicalRecordNo", medicalRecordNo);
        cmd.Parameters.AddWithValue("@RegistrationNo", DbValue(registrationNo));
        cmd.Parameters.AddWithValue("@NationalNo", DbValue(request.NationalNo));
        cmd.Parameters.AddWithValue("@FullNameAr", request.FullNameAr.Trim());
        cmd.Parameters.AddWithValue("@FullNameEn", DbValue(request.FullNameEn));
        cmd.Parameters.AddWithValue("@GenderID", request.GenderId);
        cmd.Parameters.AddWithValue("@DateOfBirth", DbValue(request.DateOfBirth));
        cmd.Parameters.AddWithValue("@MobileNo", DbValue(request.MobileNo));
        cmd.Parameters.AddWithValue("@PhoneNo", DbValue(request.PhoneNo));
        cmd.Parameters.AddWithValue("@AddressText", DbValue(request.AddressText));
        cmd.Parameters.AddWithValue("@CityName", DbValue(request.CityName));
        cmd.Parameters.AddWithValue("@CityID", DbValue(request.CityId));
        cmd.Parameters.AddWithValue("@NationalityID", DbValue(request.NationalityId));
        cmd.Parameters.AddWithValue("@BloodGroupID", DbValue(request.BloodGroupId));
        cmd.Parameters.AddWithValue("@MaritalStatusID", DbValue(request.MaritalStatusId));
        cmd.Parameters.AddWithValue("@ContactPersonName", DbValue(request.ContactPersonName));
        cmd.Parameters.AddWithValue("@EmergencyPhone", DbValue(request.EmergencyPhone));
        cmd.Parameters.AddWithValue("@Occupation", DbValue(request.Occupation));
        cmd.Parameters.AddWithValue("@RegistrationDate", DbValue(request.RegistrationDate));
        cmd.Parameters.AddWithValue("@PrimaryDiagnosis", DbValue(request.PrimaryDiagnosis));
        cmd.Parameters.AddWithValue("@KidneyFailureCause", DbValue(request.KidneyFailureCause));
        cmd.Parameters.AddWithValue("@ChronicDiseasesText", DbValue(request.ChronicDiseasesText));
        cmd.Parameters.AddWithValue("@HasDiabetes", request.HasDiabetes);
        cmd.Parameters.AddWithValue("@HasHypertension", request.HasHypertension);
        cmd.Parameters.AddWithValue("@HasHeartDisease", request.HasHeartDisease);
        cmd.Parameters.AddWithValue("@HasLiverDisease", request.HasLiverDisease);
        cmd.Parameters.AddWithValue("@OtherDiseasesText", DbValue(request.OtherDiseasesText));
        cmd.Parameters.AddWithValue("@DrugAllergiesText", DbValue(request.DrugAllergiesText));
        cmd.Parameters.AddWithValue("@AdditionalMedicalNotes", DbValue(request.AdditionalMedicalNotes));
        cmd.Parameters.AddWithValue("@CurrentTreatmentGroupID", DbValue(request.CurrentTreatmentGroupId));
        cmd.Parameters.AddWithValue("@PatientStatusID", request.PatientStatusId == 0 ? 1 : request.PatientStatusId);
        cmd.Parameters.AddWithValue("@QRCodeValue", string.IsNullOrWhiteSpace(medicalRecordNo) ? DBNull.Value : $"NEPHROCARE|PATIENT|{medicalRecordNo}");
        cmd.Parameters.AddWithValue("@UserID", userId);
    }

    private static async Task AssignTreatmentGroupAsync(SqlConnection conn, int patientId, int? treatmentGroupId, int userId)
    {
        if (treatmentGroupId is null or <= 0) return;

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE dialysis.PatientTreatmentGroupAssignments
SET IsCurrent = 0,
    AssignedTo = CONVERT(date, DATEADD(day, -1, GETDATE()))
WHERE PatientID = @PatientID
  AND IsCurrent = 1
  AND TreatmentGroupID <> @TreatmentGroupID;

IF NOT EXISTS (
    SELECT 1
    FROM dialysis.PatientTreatmentGroupAssignments
    WHERE PatientID = @PatientID
      AND TreatmentGroupID = @TreatmentGroupID
      AND IsCurrent = 1
)
BEGIN
    INSERT INTO dialysis.PatientTreatmentGroupAssignments
    (PatientID, TreatmentGroupID, AssignedFrom, IsCurrent, Notes, CreatedByUserID)
    VALUES (@PatientID, @TreatmentGroupID, CONVERT(date, GETDATE()), 1, N'ربط من ملف المريض', @UserID);
END;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        cmd.Parameters.AddWithValue("@TreatmentGroupID", treatmentGroupId.Value);
        cmd.Parameters.AddWithValue("@UserID", userId);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<IReadOnlyCollection<PatientTimelineItem>> LoadTimelineAsync(SqlConnection conn, int patientId)
    {
        var result = new List<PatientTimelineItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 160 EventAt, EventType, Title, Details, ReferenceNo, Severity
FROM (
    SELECT
        COALESCE(ds.ActualStartTime, ds.PlannedStartTime, CAST(ds.SessionDate AS DATETIME2(0))) AS EventAt,
        N'SESSION' AS EventType,
        N'جلسة غسيل' AS Title,
        N'الحالة: ' + st.StatusNameAr + ISNULL(N' - الطبيب: ' + doc.FullNameAr, N'') AS Details,
        ds.SessionNo AS ReferenceNo,
        CASE WHEN ds.EmergencyOccurred = 1 OR ds.SessionStatusID = 5 THEN N'critical' ELSE N'normal' END AS Severity
    FROM dialysis.DialysisSessions ds
    INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
    LEFT JOIN core.Staff doc ON doc.StaffID = ds.ResponsibleDoctorID
    WHERE ds.PatientID = @PatientID

    UNION ALL

    SELECT
        COALESCE(da.MarkedAt, CAST(da.AttendanceDate AS DATETIME2(0))) AS EventAt,
        N'ATTENDANCE_ABSENCE' AS EventType,
        N'غياب عن جلسة اليوم' AS Title,
        CASE da.AttendanceStatusCode
            WHEN N'ABSENT_EXCUSED' THEN N'غائب بعذر'
            WHEN N'ABSENT_UNEXCUSED' THEN N'غائب بدون عذر'
            ELSE N'غائب'
        END + ISNULL(N' - السبب: ' + NULLIF(da.AbsenceReason, N''), N'') AS Details,
        CAST(da.PatientDailyAttendanceID AS NVARCHAR(50)) AS ReferenceNo,
        CASE WHEN da.AttendanceStatusCode = N'ABSENT_UNEXCUSED' THEN N'warning' ELSE N'normal' END AS Severity
    FROM dialysis.PatientDailyAttendance da
    WHERE da.PatientID = @PatientID
      AND da.AttendanceStatusCode IN (N'ABSENT', N'ABSENT_EXCUSED', N'ABSENT_UNEXCUSED')

    UNION ALL

    SELECT
        o.OrderedAt AS EventAt,
        N'LAB_ORDER' AS EventType,
        N'طلب تحاليل' AS Title,
        N'الأولوية: ' + o.PriorityCode + N' - الحالة: ' + o.OrderStatus AS Details,
        o.LabOrderNo AS ReferenceNo,
        CASE WHEN o.PriorityCode IN (N'STAT', N'URGENT') THEN N'warning' ELSE N'normal' END AS Severity
    FROM lab.LabOrders o
    WHERE o.PatientID = @PatientID

    UNION ALL

    SELECT
        CAST(r.ResultDate AS DATETIME2(0)) AS EventAt,
        N'LAB_RESULT' AS EventType,
        N'نتيجة تحليل: ' + lt.TestNameAr AS Title,
        COALESCE(CONVERT(NVARCHAR(80), r.NumericValue), r.TextValue, N'') + ISNULL(N' - ' + r.InterpretationText, N'') AS Details,
        CAST(r.LabResultID AS NVARCHAR(50)) AS ReferenceNo,
        CASE WHEN r.IsCritical = 1 THEN N'critical' WHEN r.IsAbnormal = 1 THEN N'warning' ELSE N'normal' END AS Severity
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    WHERE r.PatientID = @PatientID

    UNION ALL

    SELECT
        ISNULL(sm.GivenAt, ds.SessionDate) AS EventAt,
        N'MEDICATION' AS EventType,
        N'دواء أثناء الجلسة' AS Title,
        sm.MedicationName + ISNULL(N' - الجرعة: ' + sm.DoseText, N'') AS Details,
        ds.SessionNo AS ReferenceNo,
        N'normal' AS Severity
    FROM dialysis.SessionMedications sm
    INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = sm.DialysisSessionID
    WHERE ds.PatientID = @PatientID

    UNION ALL

    SELECT
        h.StatusChangedAt AS EventAt,
        N'STATUS' AS EventType,
        N'تغيير حالة المريض' AS Title,
        ISNULL(old.StatusNameAr, N'') + N' ← ' + new.StatusNameAr + ISNULL(N' - السبب: ' + h.ReasonText, N'') AS Details,
        CAST(h.PatientStatusHistoryID AS NVARCHAR(50)) AS ReferenceNo,
        CASE WHEN new.StatusCode IN (N'DECEASED', N'TRANSFERRED', N'HOSPITAL_REFERRAL') THEN N'critical' ELSE N'normal' END AS Severity
    FROM core.PatientStatusHistory h
    LEFT JOIN ref.PatientStatuses old ON old.PatientStatusID = h.OldStatusID
    INNER JOIN ref.PatientStatuses new ON new.PatientStatusID = h.NewStatusID
    WHERE h.PatientID = @PatientID

    UNION ALL

    SELECT
        e.OutcomeDate AS EventAt,
        N'OUTCOME' AS EventType,
        N'قرار نهائي للملف' AS Title,
        e.OutcomeType + ISNULL(N' - السبب: ' + e.CauseText, N'') AS Details,
        CAST(e.PatientOutcomeEventID AS NVARCHAR(50)) AS ReferenceNo,
        N'critical' AS Severity
    FROM core.PatientOutcomeEvents e
    WHERE e.PatientID = @PatientID
) x
ORDER BY EventAt DESC;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new PatientTimelineItem(
                reader.GetDateTime(0),
                reader.GetString(1),
                reader.GetString(2),
                reader.IsDBNull(3) ? null : reader.GetString(3),
                reader.IsDBNull(4) ? null : reader.GetString(4),
                reader.GetString(5)));
        }
        return result;
    }

    /// <summary>A doctor without PATIENT.VIEW.ALL sees only their own patients (used by every patient-level screen).</summary>
    internal static async Task<bool> CanAccessPatientAsync(SqlConnection conn, HttpContext ctx, int patientId)
    {
        if (!LimitToAssignedPatients(ctx)) return true;
        return await IsDoctorsPatientAsync(conn, GetStaffId(ctx), patientId);
    }

    /// <summary>
    /// The one rule for "this is the doctor's patient": the doctor supervises the patient's group, is the patient's supervising
    /// or primary assigned doctor, or is responsible for one of the patient's sessions. The doctor screen, the patient file and
    /// the clinical EMR all use it, so a patient listed for a doctor can always be opened by that doctor.
    /// </summary>
    internal static async Task<bool> IsDoctorsPatientAsync(SqlConnection conn, int staffId, int patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT CASE WHEN EXISTS (
    SELECT 1 FROM core.Patients p
    LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
    WHERE p.PatientID = @PatientID AND (tg.SupervisingDoctorID = @StaffID OR p.SupervisingDoctorID = @StaffID))
  OR EXISTS (SELECT 1 FROM core.PatientDoctorAssignments a
             WHERE a.PatientID = @PatientID AND a.DoctorStaffID = @StaffID AND a.IsPrimary = 1 AND a.EndDate IS NULL)
  OR EXISTS (SELECT 1 FROM dialysis.DialysisSessions ds WHERE ds.PatientID = @PatientID AND ds.ResponsibleDoctorID = @StaffID)
THEN 1 ELSE 0 END;";
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        cmd.Parameters.AddWithValue("@StaffID", staffId);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync()) == 1;
    }

    internal static bool LimitToAssignedPatients(HttpContext ctx)
    {
        return ctx.User.IsInRole("DOCTOR")
            && !ctx.User.HasPermission("PATIENT.VIEW.ALL")
            && !ctx.User.IsInRole("ADMIN")
            && !ctx.User.IsInRole("MANAGEMENT");
    }

    private static async Task<IReadOnlyCollection<LookupItem>> LoadLookupAsync(SqlConnection conn, string sql)
    {
        var items = new List<LookupItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            items.Add(new LookupItem(
                Convert.ToInt32(reader.GetValue(0)),
                reader.IsDBNull(1) ? "" : reader.GetString(1),
                reader.IsDBNull(2) ? "" : reader.GetString(2)));
        }
        return items;
    }

    private static object DbValue<T>(T? value) => value is null ? DBNull.Value : value;
    private static string? ReadString(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : reader.GetString(ordinal);
    private static int? ReadInt(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : Convert.ToInt32(reader.GetValue(ordinal));
    private static byte? ReadByte(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : reader.GetByte(ordinal);
    private static string ContentTypeFor(string path) => Path.GetExtension(path).ToLowerInvariant() switch
    {
        ".png" => "image/png",
        ".webp" => "image/webp",
        _ => "image/jpeg"
    };
    private static string SanitizeFileName(string value)
    {
        var invalid = Path.GetInvalidFileNameChars();
        return new string(value.Select(ch => invalid.Contains(ch) ? '_' : ch).ToArray());
    }
    private static int GetUserId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");
    private static int GetStaffId(HttpContext ctx) => int.Parse(ctx.User.FindFirst("staff_id")?.Value ?? "0");
}
