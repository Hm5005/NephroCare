using System.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class UserEndpoints
{
    public static IEndpointRouteBuilder MapUserEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/users").RequireAuthorization().WithTags("Users");

        group.MapGet("/", GetUsersAsync);
        group.MapGet("/roles", GetRolesAsync);
        group.MapGet("/permissions", GetPermissionsAsync);
        group.MapGet("/available-staff", GetAvailableStaffAsync);
        group.MapPost("/", CreateUserAsync);
        group.MapPut("/{id:int}", UpdateUserAsync);

        return app;
    }

    private static async Task<IResult> GetUsersAsync(HttpContext ctx, Db db, string? search)
    {
        if (!ctx.User.HasPermission("SECURITY.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var users = new Dictionary<int, UserListItemBuilder>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200
    u.UserID, u.StaffID, u.LoginName, ISNULL(u.DisplayName, s.FullNameAr) AS DisplayName,
    s.FullNameAr AS StaffName, c.CategoryNameAr, u.IsActive, u.MustChangePassword, u.LastLoginAt,
    r.RoleCode
FROM sec.Users u
INNER JOIN core.Staff s ON s.StaffID = u.StaffID
LEFT JOIN ref.StaffCategories c ON c.StaffCategoryID = s.StaffCategoryID
LEFT JOIN sec.UserRoles ur ON ur.UserID = u.UserID
LEFT JOIN sec.Roles r ON r.RoleID = ur.RoleID
WHERE @Search IS NULL
   OR u.LoginName LIKE @Like
   OR s.FullNameAr LIKE @Like
   OR u.DisplayName LIKE @Like
ORDER BY u.UserID DESC;";
        AddNullable(cmd, "@Search", string.IsNullOrWhiteSpace(search) ? null : search.Trim());
        cmd.Parameters.AddWithValue("@Like", $"%{search?.Trim()}%");

        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var userId = reader.GetInt32(0);
            if (!users.TryGetValue(userId, out var item))
            {
                item = new UserListItemBuilder(
                    userId,
                    reader.GetInt32(1),
                    reader.GetString(2),
                    reader.GetString(3),
                    reader.GetString(4),
                    reader.IsDBNull(5) ? null : reader.GetString(5),
                    reader.GetBoolean(6),
                    reader.GetBoolean(7),
                    reader.IsDBNull(8) ? null : reader.GetDateTime(8));
                users.Add(userId, item);
            }

            if (!reader.IsDBNull(9)) item.Roles.Add(reader.GetString(9));
        }

        await reader.DisposeAsync();
        await LoadUserPermissionCodesAsync(conn, users);
        return Results.Ok(new { success = true, data = users.Values.Select(x => x.Build()) });
    }

    private static async Task<IResult> GetRolesAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("SECURITY.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var roles = await LoadRolesAsync(conn);
        return Results.Ok(new { success = true, data = roles });
    }

    private static async Task<IResult> GetPermissionsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("SECURITY.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var permissions = new List<PermissionLookupItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT PermissionID, PermissionCode, PermissionNameAr, ModuleCode, OperationType
FROM sec.Permissions
WHERE IsActive = 1
ORDER BY ISNULL(ModuleCode, N''), ISNULL(SortOrder, 9999), PermissionCode;";
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            permissions.Add(new PermissionLookupItem(
                reader.GetInt32(0),
                reader.GetString(1),
                reader.IsDBNull(2) ? reader.GetString(1) : reader.GetString(2),
                reader.IsDBNull(3) ? null : reader.GetString(3),
                reader.IsDBNull(4) ? null : reader.GetString(4)));

        return Results.Ok(new { success = true, data = permissions });
    }

    private static async Task<IResult> GetAvailableStaffAsync(HttpContext ctx, Db db, int? userId)
    {
        if (!ctx.User.HasPermission("SECURITY.VIEW"))
            return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT s.StaffID, ISNULL(s.StaffNo, N''), s.FullNameAr
FROM core.Staff s
LEFT JOIN sec.Users u ON u.StaffID = s.StaffID
WHERE s.IsActive = 1
  AND (u.UserID IS NULL OR u.UserID = @UserID)
ORDER BY s.FullNameAr;";
        cmd.Parameters.AddWithValue("@UserID", (object?)userId ?? DBNull.Value);

        var result = new List<LookupItem>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new LookupItem(reader.GetInt32(0), reader.GetString(1), reader.GetString(2)));

        return Results.Ok(new { success = true, data = result });
    }

    private static async Task<IResult> CreateUserAsync(HttpContext ctx, Db db, SaveUserRequest request)
    {
        if (!ctx.User.HasPermission("SECURITY.MANAGE"))
            return PermissionExtensions.ForbiddenArabic();

        var validation = Validate(request, isCreate: true);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var userId = await InsertUserAsync(conn, (SqlTransaction)tx, request);
            await ReplaceRolesAsync(conn, (SqlTransaction)tx, userId, request.RoleIds, GetUserId(ctx));
            await ReplaceDirectPermissionsAsync(conn, (SqlTransaction)tx, userId, request.PermissionIds ?? [], GetUserId(ctx));
            await AuditWriter.WriteAsync(conn, ctx, "USER_CREATE", "sec.Users", userId.ToString(), null,
                await UserSnapshotAsync(conn, (SqlTransaction)tx, userId), (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, data = new { userId }, message = "تم إنشاء المستخدم بنجاح" });
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            await tx.RollbackAsync();
            return Results.BadRequest(new { success = false, message = "اسم الدخول أو الموظف مرتبط بمستخدم آخر" });
        }
    }

    private static async Task<IResult> UpdateUserAsync(HttpContext ctx, Db db, int id, SaveUserRequest request)
    {
        if (!ctx.User.HasPermission("SECURITY.MANAGE"))
            return PermissionExtensions.ForbiddenArabic();

        var validation = Validate(request, isCreate: false);
        if (validation is not null) return validation;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var before = await UserSnapshotAsync(conn, (SqlTransaction)tx, id);
            var affected = await UpdateUserRowAsync(conn, (SqlTransaction)tx, id, request);
            if (affected == 0)
            {
                await tx.RollbackAsync();
                return Results.NotFound(new { success = false, message = "المستخدم غير موجود" });
            }

            await ReplaceRolesAsync(conn, (SqlTransaction)tx, id, request.RoleIds, GetUserId(ctx));
            await ReplaceDirectPermissionsAsync(conn, (SqlTransaction)tx, id, request.PermissionIds ?? [], GetUserId(ctx));
            var after = await UserSnapshotAsync(conn, (SqlTransaction)tx, id);
            if (!string.IsNullOrWhiteSpace(request.Password)) after += " | تم تغيير كلمة المرور";
            await AuditWriter.WriteAsync(conn, ctx, "USER_UPDATE", "sec.Users", id.ToString(), before, after, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, data = new { userId = id }, message = "تم حفظ المستخدم بنجاح" });
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            await tx.RollbackAsync();
            return Results.BadRequest(new { success = false, message = "اسم الدخول أو الموظف مرتبط بمستخدم آخر" });
        }
    }

    private static IResult? Validate(SaveUserRequest request, bool isCreate)
    {
        if (request.StaffId <= 0)
            return Results.BadRequest(new { success = false, message = "يجب ربط المستخدم بموظف" });
        if (string.IsNullOrWhiteSpace(request.LoginName))
            return Results.BadRequest(new { success = false, message = "اسم الدخول مطلوب" });
        if (isCreate && string.IsNullOrWhiteSpace(request.Password))
            return Results.BadRequest(new { success = false, message = "كلمة المرور مطلوبة" });
        if (!string.IsNullOrWhiteSpace(request.Password) && request.Password.Length < 6)
            return Results.BadRequest(new { success = false, message = "كلمة المرور يجب ألا تقل عن 6 أرقام أو أحرف" });
        if (request.RoleIds.Count == 0)
            return Results.BadRequest(new { success = false, message = "يجب اختيار دور واحد على الأقل" });
        return null;
    }

    private static async Task<int> InsertUserAsync(SqlConnection conn, SqlTransaction tx, SaveUserRequest request)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
INSERT INTO sec.Users (StaffID, LoginName, PasswordHash, DisplayName, IsActive, MustChangePassword)
VALUES (@StaffID, @LoginName, @PasswordHash, @DisplayName, @IsActive, @MustChangePassword);
SELECT CAST(SCOPE_IDENTITY() AS int);";
        AddBaseUserParameters(cmd, request);
        cmd.Parameters.AddWithValue("@PasswordHash", BCrypt.Net.BCrypt.HashPassword(request.Password!));
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task<int> UpdateUserRowAsync(SqlConnection conn, SqlTransaction tx, int userId, SaveUserRequest request)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = string.IsNullOrWhiteSpace(request.Password)
            ? @"
UPDATE sec.Users SET
    StaffID = @StaffID,
    LoginName = @LoginName,
    DisplayName = @DisplayName,
    IsActive = @IsActive,
    MustChangePassword = @MustChangePassword
WHERE UserID = @UserID;"
            : @"
UPDATE sec.Users SET
    StaffID = @StaffID,
    LoginName = @LoginName,
    PasswordHash = @PasswordHash,
    DisplayName = @DisplayName,
    IsActive = @IsActive,
    MustChangePassword = @MustChangePassword
WHERE UserID = @UserID;";
        cmd.Parameters.AddWithValue("@UserID", userId);
        AddBaseUserParameters(cmd, request);
        if (!string.IsNullOrWhiteSpace(request.Password))
            cmd.Parameters.AddWithValue("@PasswordHash", BCrypt.Net.BCrypt.HashPassword(request.Password));

        return await cmd.ExecuteNonQueryAsync();
    }

    private static async Task ReplaceRolesAsync(SqlConnection conn, SqlTransaction tx, int userId, IReadOnlyCollection<int> roleIds, int assignedByUserId)
    {
        await using var delete = conn.CreateCommand();
        delete.Transaction = tx;
        delete.CommandText = "DELETE FROM sec.UserRoles WHERE UserID = @UserID;";
        delete.Parameters.AddWithValue("@UserID", userId);
        await delete.ExecuteNonQueryAsync();

        foreach (var roleId in roleIds.Distinct())
        {
            await using var insert = conn.CreateCommand();
            insert.Transaction = tx;
            insert.CommandText = "INSERT INTO sec.UserRoles (UserID, RoleID, AssignedByUserID) VALUES (@UserID, @RoleID, @AssignedByUserID);";
            insert.Parameters.AddWithValue("@UserID", userId);
            insert.Parameters.AddWithValue("@RoleID", roleId);
            insert.Parameters.AddWithValue("@AssignedByUserID", assignedByUserId == 0 ? DBNull.Value : assignedByUserId);
            await insert.ExecuteNonQueryAsync();
        }
    }

    // Readable summary of a user's security state for the audit log (never includes the password hash).
    private static async Task<string> UserSnapshotAsync(SqlConnection conn, SqlTransaction tx, int userId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT u.LoginName, u.IsActive, u.MustChangePassword,
       STUFF((SELECT N', ' + r.RoleCode FROM sec.UserRoles ur INNER JOIN sec.Roles r ON r.RoleID = ur.RoleID
              WHERE ur.UserID = u.UserID ORDER BY r.RoleCode FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 2, N'') AS Roles,
       STUFF((SELECT N', ' + p.PermissionCode FROM sec.UserPermissions up INNER JOIN sec.Permissions p ON p.PermissionID = up.PermissionID
              WHERE up.UserID = u.UserID AND up.IsGranted = 1 ORDER BY p.PermissionCode FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 2, N'') AS Permissions
FROM sec.Users u
WHERE u.UserID = @UserID;";
        cmd.Parameters.AddWithValue("@UserID", userId);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return "";
        string Text(int i) => reader.IsDBNull(i) ? "-" : Convert.ToString(reader.GetValue(i)) ?? "-";
        return $"دخول: {Text(0)} | نشط: {Text(1)} | يجب تغيير كلمة المرور: {Text(2)} | الأدوار: {Text(3)} | صلاحيات مباشرة: {Text(4)}";
    }

    private static async Task ReplaceDirectPermissionsAsync(SqlConnection conn, SqlTransaction tx, int userId, IReadOnlyCollection<int> permissionIds, int assignedByUserId)
    {
        await using var delete = conn.CreateCommand();
        delete.Transaction = tx;
        delete.CommandText = "DELETE FROM sec.UserPermissions WHERE UserID = @UserID;";
        delete.Parameters.AddWithValue("@UserID", userId);
        await delete.ExecuteNonQueryAsync();

        foreach (var permissionId in permissionIds.Distinct())
        {
            await using var insert = conn.CreateCommand();
            insert.Transaction = tx;
            insert.CommandText = @"
INSERT INTO sec.UserPermissions (UserID, PermissionID, IsGranted, AssignedByUserID)
VALUES (@UserID, @PermissionID, 1, @AssignedByUserID);";
            insert.Parameters.AddWithValue("@UserID", userId);
            insert.Parameters.AddWithValue("@PermissionID", permissionId);
            insert.Parameters.AddWithValue("@AssignedByUserID", assignedByUserId == 0 ? DBNull.Value : assignedByUserId);
            await insert.ExecuteNonQueryAsync();
        }
    }

    private static async Task LoadUserPermissionCodesAsync(SqlConnection conn, Dictionary<int, UserListItemBuilder> users)
    {
        if (users.Count == 0) return;

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT x.UserID, x.PermissionCode, x.SourceType
FROM (
    SELECT ur.UserID, p.PermissionCode, CAST(N'ROLE' AS nvarchar(20)) AS SourceType
    FROM sec.UserRoles ur
    INNER JOIN sec.RolePermissions rp ON rp.RoleID = ur.RoleID
    INNER JOIN sec.Permissions p ON p.PermissionID = rp.PermissionID
    WHERE p.IsActive = 1
    UNION ALL
    SELECT up.UserID, p.PermissionCode, CAST(N'DIRECT' AS nvarchar(20)) AS SourceType
    FROM sec.UserPermissions up
    INNER JOIN sec.Permissions p ON p.PermissionID = up.PermissionID
    WHERE up.IsGranted = 1 AND p.IsActive = 1
) x
ORDER BY x.UserID, x.PermissionCode;";

        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var userId = reader.GetInt32(0);
            if (!users.TryGetValue(userId, out var user)) continue;

            var code = reader.GetString(1);
            user.EffectivePermissions.Add(code);
            if (reader.GetString(2) == "DIRECT") user.DirectPermissions.Add(code);
        }
    }

    private static void AddBaseUserParameters(SqlCommand cmd, SaveUserRequest request)
    {
        cmd.Parameters.AddWithValue("@StaffID", request.StaffId);
        cmd.Parameters.AddWithValue("@LoginName", request.LoginName.Trim());
        cmd.Parameters.AddWithValue("@DisplayName", string.IsNullOrWhiteSpace(request.DisplayName) ? DBNull.Value : request.DisplayName.Trim());
        cmd.Parameters.AddWithValue("@IsActive", request.IsActive);
        cmd.Parameters.AddWithValue("@MustChangePassword", request.MustChangePassword);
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

    private static void AddNullable(SqlCommand cmd, string name, string? value)
        => cmd.Parameters.AddWithValue(name, string.IsNullOrWhiteSpace(value) ? DBNull.Value : value.Trim());

    private static int GetUserId(HttpContext ctx)
        => int.TryParse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value, out var id) ? id : 0;

    private sealed class UserListItemBuilder
    {
        public UserListItemBuilder(int userId, int staffId, string loginName, string displayName, string staffName, string? staffCategoryNameAr, bool isActive, bool mustChangePassword, DateTime? lastLoginAt)
        {
            UserId = userId;
            StaffId = staffId;
            LoginName = loginName;
            DisplayName = displayName;
            StaffName = staffName;
            StaffCategoryNameAr = staffCategoryNameAr;
            IsActive = isActive;
            MustChangePassword = mustChangePassword;
            LastLoginAt = lastLoginAt;
        }

        private int UserId { get; }
        private int StaffId { get; }
        private string LoginName { get; }
        private string DisplayName { get; }
        private string StaffName { get; }
        private string? StaffCategoryNameAr { get; }
        private bool IsActive { get; }
        private bool MustChangePassword { get; }
        private DateTime? LastLoginAt { get; }
        public List<string> Roles { get; } = [];
        public HashSet<string> DirectPermissions { get; } = new(StringComparer.OrdinalIgnoreCase);
        public HashSet<string> EffectivePermissions { get; } = new(StringComparer.OrdinalIgnoreCase);

        public UserListItem Build()
            => new(UserId, StaffId, LoginName, DisplayName, StaffName, StaffCategoryNameAr, IsActive, MustChangePassword, LastLoginAt, Roles, DirectPermissions.OrderBy(x => x).ToArray(), EffectivePermissions.OrderBy(x => x).ToArray());
    }
}
