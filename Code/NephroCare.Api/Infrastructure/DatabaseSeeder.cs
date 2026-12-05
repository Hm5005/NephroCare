using Microsoft.Data.SqlClient;

namespace NephroCare.Api.Infrastructure;

public sealed class DatabaseSeeder(Db db)
{
    public async Task EnsureSeedDataAsync()
    {
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var userCount = await ScalarAsync<int>(conn, "SELECT COUNT(*) FROM sec.Users;");
        if (userCount > 0) return;

        var passwordHash = BCrypt.Net.BCrypt.HashPassword("123456");

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
DECLARE @DepartmentID INT;
IF NOT EXISTS (SELECT 1 FROM core.Departments WHERE DepartmentNameAr = N'إدارة النظام')
BEGIN
    INSERT INTO core.Departments (DepartmentCode, DepartmentNameAr, DepartmentNameEn, IsClinical)
    VALUES (N'ADMIN', N'إدارة النظام', N'System Administration', 0);
END
SELECT @DepartmentID = DepartmentID FROM core.Departments WHERE DepartmentNameAr = N'إدارة النظام';

INSERT INTO core.Staff
(
    StaffNo, FullNameAr, DepartmentID, JobTitleAr, MobileNo,
    IsDoctor, IsNurse, IsLabStaff, IsPharmacist,
    StaffCategoryID, StaffAttribute, ContractTypeID, SalaryTypeID
)
VALUES
(
    N'ADMIN', N'مدير النظام', @DepartmentID, N'مدير النظام', N'',
    0, 0, 0, 0,
    4, N'إداري', 1, 1
);

DECLARE @StaffID INT = SCOPE_IDENTITY();

INSERT INTO sec.Users (StaffID, LoginName, PasswordHash, DisplayName, IsActive, MustChangePassword)
VALUES (@StaffID, N'admin', @PasswordHash, N'مدير النظام', 1, 1); -- first login must replace the default password

DECLARE @UserID INT = SCOPE_IDENTITY();
DECLARE @RoleID INT = (SELECT RoleID FROM sec.Roles WHERE RoleCode = N'ADMIN');

INSERT INTO sec.UserRoles (UserID, RoleID, AssignedByUserID)
VALUES (@UserID, @RoleID, @UserID);
";
        cmd.Parameters.AddWithValue("@PasswordHash", passwordHash);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<T> ScalarAsync<T>(SqlConnection conn, string sql)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        var value = await cmd.ExecuteScalarAsync();
        return (T)Convert.ChangeType(value!, typeof(T));
    }
}
