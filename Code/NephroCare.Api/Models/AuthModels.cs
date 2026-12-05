namespace NephroCare.Api.Models;

public sealed record LoginRequest(string LoginName, string Password);

public sealed record ChangePasswordRequest(string CurrentPassword, string NewPassword);

public sealed record AuthUser(
    int UserId,
    int StaffId,
    string LoginName,
    string DisplayName,
    bool MustChangePassword,
    string StaffName,
    IReadOnlyCollection<string> Roles);

public sealed record LoginResponse(
    string Token,
    AuthUser User,
    IReadOnlyCollection<string> Permissions);
