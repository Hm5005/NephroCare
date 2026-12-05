namespace NephroCare.Api.Models;

public sealed record LookupItem(int Id, string Code, string Name);

public sealed record StaffLookups(
    IReadOnlyCollection<LookupItem> StaffCategories,
    IReadOnlyCollection<LookupItem> ContractTypes,
    IReadOnlyCollection<LookupItem> SalaryTypes,
    IReadOnlyCollection<LookupItem> Departments,
    IReadOnlyCollection<RoleLookupItem> Roles);

public sealed record RoleLookupItem(int RoleId, string RoleCode, string RoleNameAr);

public sealed record PermissionLookupItem(
    int PermissionId,
    string PermissionCode,
    string PermissionNameAr,
    string? ModuleCode,
    string? OperationType);

public sealed record StaffListItem(
    int StaffId,
    string? StaffNo,
    string FullNameAr,
    string? NationalNo,
    string? MobileNo,
    string? JobTitleAr,
    string StaffCategoryNameAr,
    string? DepartmentNameAr,
    bool IsActive,
    bool HasUser);

public sealed record StaffDetails(
    int StaffId,
    string? StaffNo,
    string FullNameAr,
    DateOnly? DateOfBirth,
    string? NationalNo,
    string? AddressText,
    string? JobTitleAr,
    string? StaffAttribute,
    string? MobileNo,
    string? Email,
    string? AdditionalNotes,
    DateOnly? HiringDate,
    DateOnly? JoiningDate,
    DateOnly? PracticePermitDate,
    int StaffCategoryId,
    int ContractTypeId,
    int SalaryTypeId,
    int? DepartmentId,
    bool IsActive);

public sealed record SaveStaffRequest(
    string? StaffNo,
    string FullNameAr,
    DateOnly? DateOfBirth,
    string? NationalNo,
    string? AddressText,
    string? JobTitleAr,
    string? StaffAttribute,
    string? MobileNo,
    string? Email,
    string? AdditionalNotes,
    DateOnly? HiringDate,
    DateOnly? JoiningDate,
    DateOnly? PracticePermitDate,
    int StaffCategoryId,
    int ContractTypeId,
    int SalaryTypeId,
    int? DepartmentId,
    bool IsActive);

public sealed record UserListItem(
    int UserId,
    int StaffId,
    string LoginName,
    string DisplayName,
    string StaffName,
    string? StaffCategoryNameAr,
    bool IsActive,
    bool MustChangePassword,
    DateTime? LastLoginAt,
    IReadOnlyCollection<string> Roles,
    IReadOnlyCollection<string> DirectPermissions,
    IReadOnlyCollection<string> EffectivePermissions);

public sealed record SaveUserRequest(
    int StaffId,
    string LoginName,
    string? Password,
    string? DisplayName,
    bool IsActive,
    bool MustChangePassword,
    IReadOnlyCollection<int> RoleIds,
    IReadOnlyCollection<int>? PermissionIds);
