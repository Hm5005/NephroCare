/*
    037 - Direct dispensing from the pharmacy (single prescription, outside the monthly bag).

    1. inventory.IssueVouchers gets the receiver and prescription reference, so a pharmacy dispense
       records who took the medicine and on which prescription.
    2. Permission PHARMACY.DISPENSE, given to the pharmacist role and to ADMIN.

    A direct dispense is an issue voucher of type PHARMACY_DIRECT from the pharmacy location,
    created and approved in one step (FEFO, respects stock reserved for prepared bags).
    Apply with: sqlcmd -f 65001 -i 037_pharmacy_direct_dispense.sql
*/
SET NOCOUNT ON;
GO

IF COL_LENGTH(N'inventory.IssueVouchers', N'ReceivedByName') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD ReceivedByName NVARCHAR(200) NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'ReceiverRelationship') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD ReceiverRelationship NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'PrescriptionRef') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD PrescriptionRef NVARCHAR(100) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'PHARMACY.DISPENSE')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, IsActive, RequiresAudit, SortOrder)
    VALUES (N'PHARMACY.DISPENSE', N'صرف دواء مباشر من الصيدلية بوصفة', N'Direct dispense from the pharmacy', N'PHARMACY', N'CREATE', 1, 1, 965);
GO

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode IN (N'PHARMACY', N'ADMIN')
  AND p.PermissionCode = N'PHARMACY.DISPENSE'
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);
GO
