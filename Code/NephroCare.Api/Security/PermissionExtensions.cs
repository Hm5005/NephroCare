using System.Security.Claims;

namespace NephroCare.Api.Security;

public static class PermissionExtensions
{
    public static bool HasPermission(this ClaimsPrincipal user, string permissionCode)
    {
        return user.Claims.Any(c => c.Type == "permission" && c.Value == permissionCode);
    }

    public static IResult ForbiddenArabic()
    {
        return Results.Json(new { success = false, message = "ليست لديك صلاحية لتنفيذ هذه العملية" }, statusCode: StatusCodes.Status403Forbidden);
    }
}
