IF OBJECT_ID(N'sec.UserPermissions', N'U') IS NULL
BEGIN
    CREATE TABLE sec.UserPermissions
    (
        UserPermissionID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_UserPermissions PRIMARY KEY,
        UserID INT NOT NULL,
        PermissionID INT NOT NULL,
        IsGranted BIT NOT NULL CONSTRAINT DF_UserPermissions_IsGranted DEFAULT (1),
        AssignedByUserID INT NULL,
        AssignedAt DATETIME2 NOT NULL CONSTRAINT DF_UserPermissions_AssignedAt DEFAULT (SYSDATETIME()),
        Notes NVARCHAR(500) NULL,
        CONSTRAINT FK_UserPermissions_Users FOREIGN KEY (UserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_UserPermissions_Permissions FOREIGN KEY (PermissionID) REFERENCES sec.Permissions(PermissionID),
        CONSTRAINT FK_UserPermissions_AssignedBy FOREIGN KEY (AssignedByUserID) REFERENCES sec.Users(UserID)
    );

    CREATE UNIQUE INDEX UX_UserPermissions_User_Permission
        ON sec.UserPermissions(UserID, PermissionID);
END;

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'ARCHIVE.UPLOAD')
BEGIN
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, IsActive, RequiresAudit, SortOrder)
    VALUES (N'ARCHIVE.UPLOAD', N'رفع مستندات الأرشفة', N'Upload archive documents', N'ARCHIVE', N'CREATE', 1, 1, 10);
END;

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'ARCHIVE.OPEN')
BEGIN
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, IsActive, RequiresAudit, SortOrder)
    VALUES (N'ARCHIVE.OPEN', N'فتح مستندات الأرشفة', N'Open archive documents', N'ARCHIVE', N'VIEW', 1, 1, 20);
END;

DECLARE @AdminRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'ADMIN');
IF @AdminRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @AdminRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE p.IsActive = 1
      AND NOT EXISTS (
          SELECT 1
          FROM sec.RolePermissions rp
          WHERE rp.RoleID = @AdminRoleID AND rp.PermissionID = p.PermissionID
      );
END;
