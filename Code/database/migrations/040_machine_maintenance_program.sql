/*
    040 - Dialysis machine maintenance program.

    1. ops.MaintenancePlans: periodic tasks, every N days, N sessions or N operating hours, for one machine
       or for every machine (MachineID NULL).
    2. ops.MachineMaintenance (existing, unused until now) gets the plan it fulfils, the result, and the
       machine's session / operating-hour counters at the time, so the next due point is computed from there.
    3. Permission MACHINE.MAINTENANCE (record maintenance, manage plans) for ADMIN and TECH_SUPPORT.
    4. Default plans for all machines (monthly preventive, filters every 500 hours,
       yearly calibration) - the center edits or stops them from the screen.
    Apply with: sqlcmd -f 65001 -i 040_machine_maintenance_program.sql
*/
SET NOCOUNT ON;
GO

IF OBJECT_ID(N'ops.MaintenancePlans', N'U') IS NULL
CREATE TABLE ops.MaintenancePlans
(
    MaintenancePlanID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MaintenancePlans PRIMARY KEY,
    MachineID         INT            NULL CONSTRAINT FK_MaintenancePlans_Machine REFERENCES dialysis.DialysisMachines (MachineID),
    TaskNameAr        NVARCHAR(200)  NOT NULL,
    IntervalType      NVARCHAR(20)   NOT NULL CONSTRAINT CK_MaintenancePlans_Type CHECK (IntervalType IN (N'DAYS', N'SESSIONS', N'HOURS')),
    IntervalValue     INT            NOT NULL CONSTRAINT CK_MaintenancePlans_Value CHECK (IntervalValue > 0),
    WarnBefore        INT            NULL,
    Instructions      NVARCHAR(2000) NULL,
    IsActive          BIT            NOT NULL CONSTRAINT DF_MaintenancePlans_Active DEFAULT (1),
    CreatedAt         DATETIME2(0)   NOT NULL CONSTRAINT DF_MaintenancePlans_Created DEFAULT (SYSDATETIME()),
    CreatedByUserID   INT            NULL
);
GO

IF COL_LENGTH(N'ops.MachineMaintenance', N'MaintenancePlanID') IS NULL
    ALTER TABLE ops.MachineMaintenance ADD MaintenancePlanID INT NULL CONSTRAINT FK_MachineMaintenance_Plan REFERENCES ops.MaintenancePlans (MaintenancePlanID);
GO
IF COL_LENGTH(N'ops.MachineMaintenance', N'ResultCode') IS NULL
    ALTER TABLE ops.MachineMaintenance ADD ResultCode NVARCHAR(30) NOT NULL CONSTRAINT DF_MachineMaintenance_Result DEFAULT (N'OK')
        CONSTRAINT CK_MachineMaintenance_Result CHECK (ResultCode IN (N'OK', N'NEEDS_FOLLOW_UP', N'OUT_OF_SERVICE'));
GO
IF COL_LENGTH(N'ops.MachineMaintenance', N'SessionsAtMaintenance') IS NULL
    ALTER TABLE ops.MachineMaintenance ADD SessionsAtMaintenance INT NULL, OperatingMinutesAtMaintenance INT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_MachineMaintenance_Machine' AND object_id = OBJECT_ID(N'ops.MachineMaintenance'))
    CREATE INDEX IX_MachineMaintenance_Machine ON ops.MachineMaintenance (MachineID, MaintenanceDate) INCLUDE (MaintenancePlanID);
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'MACHINE.MAINTENANCE')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, IsActive, RequiresAudit, SortOrder)
    VALUES (N'MACHINE.MAINTENANCE', N'تسجيل صيانة الأجهزة وإدارة برنامج الصيانة', N'Record machine maintenance and manage plans', N'MACHINE', N'UPDATE', 1, 1, 1210);
GO
INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r CROSS JOIN sec.Permissions p
WHERE r.RoleCode IN (N'ADMIN', N'TECH_SUPPORT') AND p.PermissionCode = N'MACHINE.MAINTENANCE'
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);
GO

IF NOT EXISTS (SELECT 1 FROM ops.MaintenancePlans)
    INSERT INTO ops.MaintenancePlans (MachineID, TaskNameAr, IntervalType, IntervalValue, WarnBefore, Instructions)
    VALUES
     (NULL, N'صيانة وقائية شهرية', N'DAYS', 30, 5, N'فحص التسريب، الحساسات، المضخات، وإنذارات الجهاز.'),
     (NULL, N'تغيير الفلاتر', N'HOURS', 500, 50, N'تغيير فلاتر الماء والسوائل حسب ساعات التشغيل.'),
     (NULL, N'معايرة سنوية من الشركة', N'DAYS', 365, 30, N'معايرة الموصلية والحرارة والضغط وإصدار شهادة.');
GO
