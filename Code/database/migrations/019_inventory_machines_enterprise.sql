SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;

UPDATE ref.DeviceStatuses SET StatusNameAr = N'شاغر / صالح للاستخدام', StatusNameEn = N'Available', IsAvailableForDialysis = 1 WHERE StatusCode = N'AVAILABLE';
UPDATE ref.DeviceStatuses SET StatusNameAr = N'مشغول', StatusNameEn = N'Busy', IsAvailableForDialysis = 0 WHERE StatusCode = N'IN_USE';
UPDATE ref.DeviceStatuses SET StatusNameAr = N'تحت الصيانة', StatusNameEn = N'Under Maintenance', IsAvailableForDialysis = 0 WHERE StatusCode = N'MAINTENANCE';
UPDATE ref.DeviceStatuses SET StatusNameAr = N'خارج الخدمة', StatusNameEn = N'Out of Service', IsAvailableForDialysis = 0 WHERE StatusCode = N'OUT_OF_SERVICE';

IF NOT EXISTS (SELECT 1 FROM ref.DeviceStatuses WHERE StatusCode = N'INACTIVE')
    INSERT INTO ref.DeviceStatuses (DeviceStatusID, StatusCode, StatusNameAr, StatusNameEn, IsAvailableForDialysis)
    VALUES (5, N'INACTIVE', N'غير نشط', N'Inactive', 0);

IF COL_LENGTH(N'dialysis.DialysisMachines', N'MachineNo') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD MachineNo NVARCHAR(50) NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'InternalCode') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD InternalCode NVARCHAR(50) NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'SupplyDate') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD SupplyDate DATE NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'LocationText') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD LocationText NVARCHAR(200) NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'RoomName') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD RoomName NVARCHAR(100) NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'ShiftTypeID') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD ShiftTypeID TINYINT NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'DisabledReason') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD DisabledReason NVARCHAR(500) NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'MaintenanceNotes') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD MaintenanceNotes NVARCHAR(1000) NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'UpdatedAt') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD UpdatedAt DATETIME2(0) NULL;

IF COL_LENGTH(N'dialysis.DialysisMachines', N'UpdatedByUserID') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD UpdatedByUserID INT NULL;

IF OBJECT_ID(N'dialysis.MachineUsageLogs', N'U') IS NULL
BEGIN
    CREATE TABLE dialysis.MachineUsageLogs
    (
        MachineUsageLogID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MachineUsageLogs PRIMARY KEY,
        MachineID INT NOT NULL,
        DialysisSessionID BIGINT NULL,
        PatientID INT NULL,
        DoctorStaffID INT NULL,
        UsedAt DATETIME2(0) NOT NULL CONSTRAINT DF_MachineUsageLogs_UsedAt DEFAULT(SYSDATETIME()),
        ReleasedAt DATETIME2(0) NULL,
        DurationMinutes AS CASE WHEN ReleasedAt IS NULL THEN NULL ELSE DATEDIFF(minute, UsedAt, ReleasedAt) END,
        OpenedByUserID INT NULL,
        ReleasedByUserID INT NULL,
        StatusAfterSessionID TINYINT NULL,
        Notes NVARCHAR(500) NULL,
        CONSTRAINT FK_MachineUsageLogs_Machine FOREIGN KEY (MachineID) REFERENCES dialysis.DialysisMachines(MachineID),
        CONSTRAINT FK_MachineUsageLogs_Session FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_MachineUsageLogs_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID)
    );
END;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_MachineUsageLogs_Machine_Date' AND object_id = OBJECT_ID(N'dialysis.MachineUsageLogs'))
    CREATE INDEX IX_MachineUsageLogs_Machine_Date ON dialysis.MachineUsageLogs(MachineID, UsedAt DESC);

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'MACHINE.VIEW')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'MACHINE.VIEW', N'عرض أجهزة الغسيل', N'View dialysis machines', N'DEVICE', N'VIEW', N'عرض أجهزة الغسيل وسجل الاستخدام.', 0, 610, 1);

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'MACHINE.MANAGE')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'MACHINE.MANAGE', N'إدارة أجهزة الغسيل', N'Manage dialysis machines', N'DEVICE', N'UPDATE', N'إضافة وتعديل وتعطيل أجهزة الغسيل.', 1, 620, 1);

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'INVENTORY.RECEIPTS')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'INVENTORY.RECEIPTS', N'فواتير توريد المخزون', N'Inventory receipts', N'INVENTORY', N'CREATE', N'إدارة فواتير التوريد والدفعات.', 1, 520, 1);

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'INVENTORY.ISSUES')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'INVENTORY.ISSUES', N'فواتير صرف المخزون', N'Inventory issue vouchers', N'INVENTORY', N'CREATE', N'إدارة فواتير الصرف والخصم من المخزون.', 1, 530, 1);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode = N'ADMIN'
  AND p.PermissionCode IN (N'MACHINE.VIEW', N'MACHINE.MANAGE', N'INVENTORY.RECEIPTS', N'INVENTORY.ISSUES')
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode IN (N'TECH_SUPPORT', N'MANAGEMENT')
  AND p.PermissionCode IN (N'MACHINE.VIEW', N'MACHINE.MANAGE')
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode IN (N'PHARMACY', N'MANAGEMENT')
  AND p.PermissionCode IN (N'INVENTORY.RECEIPTS', N'INVENTORY.ISSUES')
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);

COMMIT TRANSACTION;

PRINT 'Enterprise inventory and dialysis machine management foundation is ready.';
