SET NOCOUNT ON;

DECLARE @AdminRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'ADMIN');
DECLARE @ManagementRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'MANAGEMENT');
DECLARE @DoctorRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'DOCTOR');
DECLARE @LabRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'LAB');
DECLARE @PharmacyRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'PHARMACY');
DECLARE @InfectionRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'INFECTION_CONTROL');

IF @AdminRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @AdminRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE NOT EXISTS (
        SELECT 1 FROM sec.RolePermissions rp
        WHERE rp.RoleID = @AdminRoleID AND rp.PermissionID = p.PermissionID
    );
END;

IF @ManagementRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @ManagementRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE p.PermissionCode IN (
        N'REPORT.EXECUTIVE', N'COSTING.VIEW', N'SYSTEM.HEALTH',
        N'SESSION.TODAY', N'SESSION.SHIFT_CLOSE',
        N'PATIENT.STATUS.APPROVE', N'PATIENT.TRANSFER',
        N'INVENTORY.RETURN', N'INVENTORY.TRANSFER', N'INVENTORY.ADJUST', N'INVENTORY.DISPOSAL'
    )
      AND NOT EXISTS (
        SELECT 1 FROM sec.RolePermissions rp
        WHERE rp.RoleID = @ManagementRoleID AND rp.PermissionID = p.PermissionID
    );
END;

IF @DoctorRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @DoctorRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE p.PermissionCode IN (
        N'PATIENT.STATUS.CHANGE', N'SESSION.TODAY', N'SESSION.COMPLICATIONS',
        N'PHARMACY.MONTHLY_PRESCRIPTION', N'COSTING.VIEW'
    )
      AND NOT EXISTS (
        SELECT 1 FROM sec.RolePermissions rp
        WHERE rp.RoleID = @DoctorRoleID AND rp.PermissionID = p.PermissionID
    );
END;

IF @LabRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @LabRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE p.PermissionCode IN (N'LAB.SAMPLE.MANAGE', N'LAB.RESULT.AUDIT')
      AND NOT EXISTS (
        SELECT 1 FROM sec.RolePermissions rp
        WHERE rp.RoleID = @LabRoleID AND rp.PermissionID = p.PermissionID
    );
END;

IF @PharmacyRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @PharmacyRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE p.PermissionCode IN (N'PHARMACY.MONTHLY_PRESCRIPTION')
      AND NOT EXISTS (
        SELECT 1 FROM sec.RolePermissions rp
        WHERE rp.RoleID = @PharmacyRoleID AND rp.PermissionID = p.PermissionID
    );
END;

IF @InfectionRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @InfectionRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE p.PermissionCode IN (N'INFECTION.APPROVAL')
      AND NOT EXISTS (
        SELECT 1 FROM sec.RolePermissions rp
        WHERE rp.RoleID = @InfectionRoleID AND rp.PermissionID = p.PermissionID
    );
END;
