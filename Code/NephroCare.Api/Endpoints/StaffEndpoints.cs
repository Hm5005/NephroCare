using System.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class StaffEndpoints
{
    public static IEndpointRouteBuilder MapStaffEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/staff").RequireAuthorization().WithTags("Staff");

        group.MapGet("/lookups", GetLookupsAsync);
        group.MapGet("/", GetStaffAsync);
        group.MapGet("/{id:int}", GetStaffByIdAsync);
        group.MapPost("/", CreateStaffAsync);
        group.MapPut("/{id:int}", UpdateStaffAsync);

        return app;
    }

    private static async Task<IResult> GetLookupsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("STAFF.VIEW") && !ctx.User.HasPermission("SECURITY.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var lookups = new StaffLookups(
            await LoadLookupAsync(conn, "SELECT StaffCategoryID, CategoryCode, CategoryNameAr FROM ref.StaffCategories WHERE IsActive = 1 ORDER BY SortOrder"),
            await LoadLookupAsync(conn, "SELECT ContractTypeID, ContractCode, ContractNameAr FROM ref.ContractTypes WHERE IsActive = 1 ORDER BY ContractTypeID"),
            await LoadLookupAsync(conn, "SELECT SalaryTypeID, SalaryCode, SalaryNameAr FROM ref.SalaryTypes WHERE IsActive = 1 ORDER BY SalaryTypeID"),
            await LoadLookupAsync(conn, "SELECT DepartmentID, ISNULL(DepartmentCode, N''), DepartmentNameAr FROM core.Departments WHERE IsActive = 1 ORDER BY DepartmentNameAr"),
            await LoadRolesAsync(conn));

        return Results.Ok(new { success = true, data = lookups });
    }

    private static async Task<IResult> GetStaffAsync(HttpContext ctx, Db db, string? search)
    {
        if (!ctx.User.HasPermission("STAFF.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200
    s.StaffID, s.StaffNo, s.FullNameAr, s.NationalNo, s.MobileNo, s.JobTitleAr,
    c.CategoryNameAr, d.DepartmentNameAr, s.IsActive,
    CASE WHEN u.UserID IS NULL THEN CAST(0 AS bit) ELSE CAST(1 AS bit) END AS HasUser
FROM core.Staff s
INNER JOIN ref.StaffCategories c ON c.StaffCategoryID = s.StaffCategoryID
LEFT JOIN core.Departments d ON d.DepartmentID = s.DepartmentID
LEFT JOIN sec.Users u ON u.StaffID = s.StaffID
WHERE @Search IS NULL
   OR s.FullNameAr LIKE @Like
   OR s.NationalNo LIKE @Like
   OR s.MobileNo LIKE @Like
   OR s.StaffNo LIKE @Like
ORDER BY s.StaffID DESC;";
        AddNullable(cmd, "@Search", string.IsNullOrWhiteSpace(search) ? null : search.Trim());
        cmd.Parameters.AddWithValue("@Like", $"%{search?.Trim()}%");

        var result = new List<StaffListItem>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            result.Add(new StaffListItem(
                reader.GetInt32(0),
                ReadString(reader, 1),
                reader.GetString(2),
                ReadString(reader, 3),
                ReadString(reader, 4),
                ReadString(reader, 5),
                reader.GetString(6),
                ReadString(reader, 7),
                reader.GetBoolean(8),
                reader.GetBoolean(9)));
        }

        return Results.Ok(new { success = true, data = result });
    }

    private static async Task<IResult> GetStaffByIdAsync(HttpContext ctx, Db db, int id)
    {
        if (!ctx.User.HasPermission("STAFF.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT StaffID, StaffNo, FullNameAr, DateOfBirth, NationalNo, AddressText, JobTitleAr, StaffAttribute,
       MobileNo, Email, AdditionalNotes, HiringDate, JoiningDate, PracticePermitDate,
       StaffCategoryID, ContractTypeID, SalaryTypeID, DepartmentID, IsActive
FROM core.Staff
WHERE StaffID = @StaffID;";
        cmd.Parameters.AddWithValue("@StaffID", id);

        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync())
            return Results.NotFound(new { success = false, message = "الموظف غير موجود" });

        var item = new StaffDetails(
            reader.GetInt32(0),
            ReadString(reader, 1),
            reader.GetString(2),
            ReadDate(reader, 3),
            ReadString(reader, 4),
            ReadString(reader, 5),
            ReadString(reader, 6),
            ReadString(reader, 7),
            ReadString(reader, 8),
            ReadString(reader, 9),
            ReadString(reader, 10),
            ReadDate(reader, 11),
            ReadDate(reader, 12),
            ReadDate(reader, 13),
            reader.GetByte(14),
            reader.GetByte(15),
            reader.GetByte(16),
            reader.IsDBNull(17) ? null : reader.GetInt32(17),
            reader.GetBoolean(18));

        return Results.Ok(new { success = true, data = item });
    }

    private static async Task<IResult> CreateStaffAsync(HttpContext ctx, Db db, SaveStaffRequest request)
    {
        if (!ctx.User.HasPermission("STAFF.MANAGE"))
            return PermissionExtensions.ForbiddenArabic();

        var validation = Validate(request);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
DECLARE @CategoryCode NVARCHAR(50) = (SELECT CategoryCode FROM ref.StaffCategories WHERE StaffCategoryID = @StaffCategoryID);

INSERT INTO core.Staff (
    StaffNo, FullNameAr, DateOfBirth, NationalNo, AddressText, JobTitleAr, StaffAttribute,
    MobileNo, Email, AdditionalNotes, HiringDate, JoiningDate, PracticePermitDate,
    StaffCategoryID, ContractTypeID, SalaryTypeID, DepartmentID, IsActive,
    IsDoctor, IsNurse, IsLabStaff, IsPharmacist
)
VALUES (
    @StaffNo, @FullNameAr, @DateOfBirth, @NationalNo, @AddressText, @JobTitleAr, @StaffAttribute,
    @MobileNo, @Email, @AdditionalNotes, @HiringDate, @JoiningDate, @PracticePermitDate,
    @StaffCategoryID, @ContractTypeID, @SalaryTypeID, @DepartmentID, @IsActive,
    CASE WHEN @CategoryCode = N'DOCTOR' THEN 1 ELSE 0 END,
    CASE WHEN @CategoryCode = N'NURSE' THEN 1 ELSE 0 END,
    CASE WHEN @CategoryCode = N'LAB_TECHNICIAN' THEN 1 ELSE 0 END,
    CASE WHEN @CategoryCode = N'PHARMACY' THEN 1 ELSE 0 END
);

SELECT CAST(SCOPE_IDENTITY() AS int);";
        AddStaffParameters(cmd, request);
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        await AuditWriter.WriteAsync(conn, ctx, "STAFF_CREATE", "core.Staff", id.ToString(), null,
            $"{request.StaffNo} | {request.FullNameAr} | فئة: {request.StaffCategoryId} | نشط: {request.IsActive}");
        return await GetStaffByIdAsync(ctx, db, id);
    }

    private static async Task<IResult> UpdateStaffAsync(HttpContext ctx, Db db, int id, SaveStaffRequest request)
    {
        if (!ctx.User.HasPermission("STAFF.MANAGE"))
            return PermissionExtensions.ForbiddenArabic();

        var validation = Validate(request);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
DECLARE @CategoryCode NVARCHAR(50) = (SELECT CategoryCode FROM ref.StaffCategories WHERE StaffCategoryID = @StaffCategoryID);

UPDATE core.Staff SET
    StaffNo = @StaffNo,
    FullNameAr = @FullNameAr,
    DateOfBirth = @DateOfBirth,
    NationalNo = @NationalNo,
    AddressText = @AddressText,
    JobTitleAr = @JobTitleAr,
    StaffAttribute = @StaffAttribute,
    MobileNo = @MobileNo,
    Email = @Email,
    AdditionalNotes = @AdditionalNotes,
    HiringDate = @HiringDate,
    JoiningDate = @JoiningDate,
    PracticePermitDate = @PracticePermitDate,
    StaffCategoryID = @StaffCategoryID,
    ContractTypeID = @ContractTypeID,
    SalaryTypeID = @SalaryTypeID,
    DepartmentID = @DepartmentID,
    IsActive = @IsActive,
    IsDoctor = CASE WHEN @CategoryCode = N'DOCTOR' THEN 1 ELSE 0 END,
    IsNurse = CASE WHEN @CategoryCode = N'NURSE' THEN 1 ELSE 0 END,
    IsLabStaff = CASE WHEN @CategoryCode = N'LAB_TECHNICIAN' THEN 1 ELSE 0 END,
    IsPharmacist = CASE WHEN @CategoryCode = N'PHARMACY' THEN 1 ELSE 0 END
WHERE StaffID = @StaffID;";
        cmd.Parameters.AddWithValue("@StaffID", id);
        AddStaffParameters(cmd, request);
        var affected = await cmd.ExecuteNonQueryAsync();
        if (affected == 0)
            return Results.NotFound(new { success = false, message = "الموظف غير موجود" });

        await AuditWriter.WriteAsync(conn, ctx, "STAFF_UPDATE", "core.Staff", id.ToString(), null,
            $"{request.StaffNo} | {request.FullNameAr} | فئة: {request.StaffCategoryId} | نشط: {request.IsActive}");
        return await GetStaffByIdAsync(ctx, db, id);
    }

    private static IResult? Validate(SaveStaffRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.FullNameAr))
            return Results.BadRequest(new { success = false, message = "اسم الموظف مطلوب" });
        if (request.StaffCategoryId <= 0)
            return Results.BadRequest(new { success = false, message = "تصنيف الموظف مطلوب" });
        if (request.ContractTypeId <= 0)
            return Results.BadRequest(new { success = false, message = "نوع التعاقد مطلوب" });
        if (request.SalaryTypeId <= 0)
            return Results.BadRequest(new { success = false, message = "نوع المرتب مطلوب" });
        return null;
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

    private static async Task<IReadOnlyCollection<RoleLookupItem>> LoadRolesAsync(SqlConnection conn)
    {
        var result = new List<RoleLookupItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT RoleID, RoleCode, RoleNameAr FROM sec.Roles WHERE IsActive = 1 ORDER BY RoleID;";
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new RoleLookupItem(reader.GetInt32(0), reader.GetString(1), reader.GetString(2)));
        return result;
    }

    private static void AddStaffParameters(SqlCommand cmd, SaveStaffRequest request)
    {
        AddNullable(cmd, "@StaffNo", request.StaffNo);
        cmd.Parameters.AddWithValue("@FullNameAr", request.FullNameAr.Trim());
        AddDate(cmd, "@DateOfBirth", request.DateOfBirth);
        AddNullable(cmd, "@NationalNo", request.NationalNo);
        AddNullable(cmd, "@AddressText", request.AddressText);
        AddNullable(cmd, "@JobTitleAr", request.JobTitleAr);
        AddNullable(cmd, "@StaffAttribute", request.StaffAttribute);
        AddNullable(cmd, "@MobileNo", request.MobileNo);
        AddNullable(cmd, "@Email", request.Email);
        AddNullable(cmd, "@AdditionalNotes", request.AdditionalNotes);
        AddDate(cmd, "@HiringDate", request.HiringDate);
        AddDate(cmd, "@JoiningDate", request.JoiningDate);
        AddDate(cmd, "@PracticePermitDate", request.PracticePermitDate);
        cmd.Parameters.AddWithValue("@StaffCategoryID", request.StaffCategoryId);
        cmd.Parameters.AddWithValue("@ContractTypeID", request.ContractTypeId);
        cmd.Parameters.AddWithValue("@SalaryTypeID", request.SalaryTypeId);
        cmd.Parameters.AddWithValue("@DepartmentID", (object?)request.DepartmentId ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@IsActive", request.IsActive);
    }

    private static string? ReadString(SqlDataReader reader, int ordinal) => reader.IsDBNull(ordinal) ? null : reader.GetString(ordinal);

    private static DateOnly? ReadDate(SqlDataReader reader, int ordinal)
        => reader.IsDBNull(ordinal) ? null : DateOnly.FromDateTime(reader.GetDateTime(ordinal));

    private static void AddNullable(SqlCommand cmd, string name, string? value)
        => cmd.Parameters.AddWithValue(name, string.IsNullOrWhiteSpace(value) ? DBNull.Value : value.Trim());

    private static void AddDate(SqlCommand cmd, string name, DateOnly? value)
        => cmd.Parameters.AddWithValue(name, value.HasValue ? value.Value.ToDateTime(TimeOnly.MinValue) : DBNull.Value);
}
