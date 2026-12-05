using System.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class AuthEndpoints
{
    private static readonly HashSet<string> CommonPasswords = new(StringComparer.OrdinalIgnoreCase)
    {
        "123456", "1234567", "12345678", "123456789", "1234567890", "000000", "111111", "123123", "654321",
        "password", "admin", "admin123", "qwerty", "abc123", "nephrocare", "123qwe"
    };

    public static IEndpointRouteBuilder MapAuthEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/auth").WithTags("Auth");

        group.MapPost("/login", LoginAsync);
        group.MapPost("/change-password", ChangePasswordAsync).RequireAuthorization();
        group.MapGet("/me", [Authorize] (HttpContext ctx) =>
        {
            return Results.Ok(new
            {
                success = true,
                data = new
                {
                    userId = int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0"),
                    loginName = ctx.User.Identity?.Name,
                    displayName = ctx.User.FindFirst("display_name")?.Value,
                    staffId = int.Parse(ctx.User.FindFirst("staff_id")?.Value ?? "0"),
                    roles = ctx.User.FindAll(System.Security.Claims.ClaimTypes.Role).Select(c => c.Value),
                    permissions = ctx.User.FindAll("permission").Select(c => c.Value)
                }
            });
        });

        return app;
    }

    private static async Task<IResult> LoginAsync(LoginRequest request, Db db, JwtTokenService jwt)
    {
        if (string.IsNullOrWhiteSpace(request.LoginName) || string.IsNullOrWhiteSpace(request.Password))
            return Results.BadRequest(new { success = false, message = "اسم المستخدم وكلمة المرور مطلوبان" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var userRow = await GetUserAsync(conn, request.LoginName.Trim());
        if (userRow is null || !BCrypt.Net.BCrypt.Verify(request.Password, userRow.PasswordHash))
        {
            await LogAttemptAsync(conn, request.LoginName, userRow?.UserId, false, "INVALID_LOGIN");
            return Results.Json(new { success = false, message = "بيانات الدخول غير صحيحة" }, statusCode: StatusCodes.Status401Unauthorized);
        }

        if (userRow.LockedUntil.HasValue && userRow.LockedUntil.Value > DateTime.UtcNow)
        {
            await LogAttemptAsync(conn, request.LoginName, userRow.UserId, false, "USER_LOCKED");
            return Results.Json(new { success = false, message = "تم قفل المستخدم مؤقتًا بسبب محاولات دخول خاطئة متكررة. حاول لاحقًا أو راجع مدير النظام." }, statusCode: StatusCodes.Status423Locked);
        }

        if (!userRow.IsActive)
            return Results.Json(new { success = false, message = "المستخدم غير نشط" }, statusCode: StatusCodes.Status403Forbidden);

        var roles = await GetRolesAsync(conn, userRow.UserId);
        var permissions = await GetPermissionsAsync(conn, userRow.UserId);
        var user = new AuthUser(userRow.UserId, userRow.StaffId, userRow.LoginName, userRow.DisplayName, userRow.MustChangePassword, userRow.StaffName, roles);
        var token = jwt.CreateToken(user, permissions);

        await MarkLoginSuccessAsync(conn, userRow.UserId, request.LoginName);
        return Results.Ok(new { success = true, data = new LoginResponse(token, user, permissions) });
    }

    private static async Task<UserRow?> GetUserAsync(SqlConnection conn, string loginName)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 u.UserID, u.StaffID, u.LoginName, u.PasswordHash, u.DisplayName,
       u.IsActive, u.MustChangePassword, s.FullNameAr AS StaffName, u.LockedUntil
FROM sec.Users u
INNER JOIN core.Staff s ON s.StaffID = u.StaffID
WHERE u.LoginName = @LoginName;";
        cmd.Parameters.AddWithValue("@LoginName", loginName);

        await using var reader = await cmd.ExecuteReaderAsync(CommandBehavior.SingleRow);
        if (!await reader.ReadAsync()) return null;

        return new UserRow(
            reader.GetInt32(0),
            reader.GetInt32(1),
            reader.GetString(2),
            reader.GetString(3),
            reader.IsDBNull(4) ? reader.GetString(2) : reader.GetString(4),
            reader.GetBoolean(5),
            reader.GetBoolean(6),
            reader.GetString(7),
            reader.IsDBNull(8) ? null : reader.GetDateTime(8));
    }

    private static async Task<IReadOnlyCollection<string>> GetRolesAsync(SqlConnection conn, int userId)
    {
        var result = new List<string>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT r.RoleCode
FROM sec.UserRoles ur
INNER JOIN sec.Roles r ON r.RoleID = ur.RoleID
WHERE ur.UserID = @UserID AND r.IsActive = 1;";
        cmd.Parameters.AddWithValue("@UserID", userId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync()) result.Add(reader.GetString(0));
        return result;
    }

    private static async Task<IReadOnlyCollection<string>> GetPermissionsAsync(SqlConnection conn, int userId)
    {
        var result = new List<string>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT DISTINCT p.PermissionCode
FROM sec.UserRoles ur
INNER JOIN sec.RolePermissions rp ON rp.RoleID = ur.RoleID
INNER JOIN sec.Permissions p ON p.PermissionID = rp.PermissionID
WHERE ur.UserID = @UserID AND p.IsActive = 1
UNION
SELECT DISTINCT p.PermissionCode
FROM sec.UserPermissions up
INNER JOIN sec.Permissions p ON p.PermissionID = up.PermissionID
WHERE up.UserID = @UserID AND up.IsGranted = 1 AND p.IsActive = 1;";
        cmd.Parameters.AddWithValue("@UserID", userId);
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync()) result.Add(reader.GetString(0));
        return result;
    }

    private static async Task MarkLoginSuccessAsync(SqlConnection conn, int userId, string loginName)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE sec.Users SET LastLoginAt = SYSDATETIME(), FailedLoginCount = 0, LockedUntil = NULL WHERE UserID = @UserID;
INSERT INTO sec.LoginAttempts (LoginName, UserID, IsSuccess) VALUES (@LoginName, @UserID, 1);";
        cmd.Parameters.AddWithValue("@UserID", userId);
        cmd.Parameters.AddWithValue("@LoginName", loginName);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task LogAttemptAsync(SqlConnection conn, string loginName, int? userId, bool success, string reason)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO sec.LoginAttempts (LoginName, UserID, IsSuccess, FailureReason) VALUES (@LoginName, @UserID, @IsSuccess, @Reason);

IF @UserID IS NOT NULL AND @IsSuccess = 0
BEGIN
    UPDATE sec.Users
    SET FailedLoginCount = ISNULL(FailedLoginCount, 0) + 1,
        LockedUntil = CASE WHEN ISNULL(FailedLoginCount, 0) + 1 >= 5 THEN DATEADD(minute, 15, SYSUTCDATETIME()) ELSE LockedUntil END
    WHERE UserID = @UserID;
END";
        cmd.Parameters.AddWithValue("@LoginName", loginName);
        cmd.Parameters.AddWithValue("@UserID", (object?)userId ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@IsSuccess", success);
        cmd.Parameters.AddWithValue("@Reason", reason);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<IResult> ChangePasswordAsync(ChangePasswordRequest request, HttpContext ctx, Db db)
    {
        // The JWT handler maps "sub" to NameIdentifier, so read both (as AuditWriter does).
        var userIdStr = ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
        if (!int.TryParse(userIdStr, out var userId) || userId <= 0)
            return Results.Unauthorized();

        if (string.IsNullOrWhiteSpace(request.CurrentPassword))
            return Results.BadRequest(new { success = false, message = "يرجى إدخال كلمة المرور الحالية" });

        if (string.IsNullOrWhiteSpace(request.NewPassword))
            return Results.BadRequest(new { success = false, message = "يرجى إدخال كلمة المرور الجديدة" });

        // البساطة وعدم التعقيد: فقط حروف وأرقام بحد أدنى 6 خانات
        if (request.NewPassword.Length < 6)
            return Results.BadRequest(new { success = false, message = "كلمة المرور الجديدة يجب ألا تقل عن 6 خانات (أرقام أو حروف)" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        string? currentHash = null;
        await using (var cmd = conn.CreateCommand())
        {
            cmd.CommandText = "SELECT PasswordHash FROM sec.Users WHERE UserID = @UserID;";
            cmd.Parameters.AddWithValue("@UserID", userId);
            var result = await cmd.ExecuteScalarAsync();
            if (result != null && result != DBNull.Value)
                currentHash = result.ToString();
        }

        if (string.IsNullOrEmpty(currentHash) || !BCrypt.Net.BCrypt.Verify(request.CurrentPassword, currentHash))
            return Results.BadRequest(new { success = false, message = "كلمة المرور الحالية غير صحيحة" });

        // The new password must actually change, and must not be one of the passwords everyone tries first
        // (the default admin password 123456 included).
        if (request.NewPassword == request.CurrentPassword)
            return Results.BadRequest(new { success = false, message = "كلمة المرور الجديدة يجب أن تختلف عن الحالية" });
        if (CommonPasswords.Contains(request.NewPassword.Trim()))
            return Results.BadRequest(new { success = false, message = "كلمة المرور هذه شائعة وسهلة التخمين، اختر كلمة أخرى" });

        var newHash = BCrypt.Net.BCrypt.HashPassword(request.NewPassword);

        await using (var cmd = conn.CreateCommand())
        {
            cmd.CommandText = @"
UPDATE sec.Users
SET PasswordHash = @PasswordHash,
    MustChangePassword = 0
WHERE UserID = @UserID;";
            cmd.Parameters.AddWithValue("@PasswordHash", newHash);
            cmd.Parameters.AddWithValue("@UserID", userId);
            await cmd.ExecuteNonQueryAsync();
        }

        return Results.Ok(new { success = true, message = "تم تغيير كلمة المرور بنجاح" });
    }

    private sealed record UserRow(int UserId, int StaffId, string LoginName, string PasswordHash, string DisplayName, bool IsActive, bool MustChangePassword, string StaffName, DateTime? LockedUntil);
}
