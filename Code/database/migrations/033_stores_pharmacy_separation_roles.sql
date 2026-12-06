/*
  033 - Stores and pharmacy separated; store keeper role; missing lab permissions.

  What this script does (safe to run more than once):
    1. inventory.InventoryLocations.IsMainStore: the main store receives from suppliers.
       The pharmacy (IsPharmacy = 1) is loaded from the main store by a transfer voucher and
       dispenses to patients from its own stock. Other locations are department stores.
    2. Adds the main store location if there is none.
    3. Permissions: PHARMACY.REQUEST (ask the store to load the pharmacy), LAB.RESULT.APPROVE
       (used by the application but never created), LAB.RESULT.EDIT_APPROVED (correct an approved result).
    4. Role STOREKEEPER (store keeper): stores only.
       Role PHARMACY: pharmacy and medication bags only (store operations removed).
    5. ADMIN keeps every permission.
*/
SET NOCOUNT ON;
GO

/* ---------- 1. Main store flag ---------- */
IF COL_LENGTH(N'inventory.InventoryLocations', N'IsMainStore') IS NULL
    ALTER TABLE inventory.InventoryLocations ADD IsMainStore BIT NOT NULL CONSTRAINT DF_InventoryLocations_IsMainStore DEFAULT (0);
GO

/* ---------- 2. Main store location ---------- */
IF NOT EXISTS (SELECT 1 FROM inventory.InventoryLocations WHERE IsMainStore = 1)
BEGIN
    IF EXISTS (SELECT 1 FROM inventory.InventoryLocations WHERE LocationCode = N'MAIN_STORE')
        UPDATE inventory.InventoryLocations SET IsMainStore = 1, IsPharmacy = 0, IsActive = 1 WHERE LocationCode = N'MAIN_STORE';
    ELSE
        INSERT INTO inventory.InventoryLocations (LocationCode, LocationNameAr, IsPharmacy, IsActive, IsMainStore)
        VALUES (N'MAIN_STORE', N'المخزن الرئيسي', 0, 1, 1);
END;
GO

/* ---------- 3. Permissions ---------- */
DECLARE @P TABLE (Code NVARCHAR(100), NameAr NVARCHAR(200), NameEn NVARCHAR(200), Module NVARCHAR(50), Op NVARCHAR(30), SortOrder INT);
INSERT INTO @P VALUES
 (N'PHARMACY.REQUEST',          N'طلب تحميل أدوية من المخزن للصيدلية', N'Request stock from the main store', N'PHARMACY', N'CREATE', 960),
 (N'LAB.RESULT.APPROVE',        N'اعتماد نتائج التحاليل',              N'Approve lab results',               N'LAB',      N'APPROVE', 640),
 (N'LAB.RESULT.EDIT_APPROVED',  N'تعديل نتيجة تحليل معتمدة',           N'Correct an approved lab result',    N'LAB',      N'UPDATE', 645);
INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, IsActive, RequiresAudit, SortOrder)
SELECT p.Code, p.NameAr, p.NameEn, p.Module, p.Op, 1, 1, p.SortOrder
FROM @P p
WHERE NOT EXISTS (SELECT 1 FROM sec.Permissions x WHERE x.PermissionCode = p.Code);
GO

/* ---------- 4. Roles ---------- */
IF NOT EXISTS (SELECT 1 FROM sec.Roles WHERE RoleCode = N'STOREKEEPER')
    INSERT INTO sec.Roles (RoleCode, RoleNameAr, RoleNameEn, IsSystemRole, IsActive)
    VALUES (N'STOREKEEPER', N'أمين المخزن', N'Store keeper', 1, 1);
GO

DECLARE @Store INT = (SELECT RoleID FROM sec.Roles WHERE RoleCode = N'STOREKEEPER');
INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT @Store, p.PermissionID
FROM sec.Permissions p
WHERE p.IsActive = 1
  AND (p.PermissionCode LIKE N'INVENTORY.%' OR p.PermissionCode IN (N'ALERT.VIEW', N'DASHBOARD.VIEW', N'REPORT.VIEW'))
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = @Store AND rp.PermissionID = p.PermissionID);
GO

-- The pharmacist works in the pharmacy and the medication bags; store operations belong to the store keeper.
DECLARE @Pharm INT = (SELECT RoleID FROM sec.Roles WHERE RoleCode = N'PHARMACY');
IF @Pharm IS NOT NULL
BEGIN
    DELETE rp
    FROM sec.RolePermissions rp
    INNER JOIN sec.Permissions p ON p.PermissionID = rp.PermissionID
    WHERE rp.RoleID = @Pharm AND p.PermissionCode LIKE N'INVENTORY.%';

    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @Pharm, p.PermissionID
    FROM sec.Permissions p
    WHERE p.IsActive = 1
      AND p.PermissionCode IN (N'PHARMACY.VIEW', N'PHARMACY.MANAGE', N'PHARMACY.REQUEST', N'PHARMACY.MONTHLY_PRESCRIPTION',
                               N'PHARMACY.BAG.PREPARE', N'PHARMACY.BAG.DELIVER', N'PHARMACY.BAG.PRINT', N'PHARMACY.BAG.COST')
      AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = @Pharm AND rp.PermissionID = p.PermissionID);
END;
GO

DECLARE @Lab INT = (SELECT RoleID FROM sec.Roles WHERE RoleCode = N'LAB');
IF @Lab IS NOT NULL
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @Lab, p.PermissionID FROM sec.Permissions p
    WHERE p.PermissionCode = N'LAB.RESULT.APPROVE'
      AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = @Lab AND rp.PermissionID = p.PermissionID);
GO

/* ---------- 5. ADMIN keeps everything ---------- */
DECLARE @Admin INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode = N'ADMIN');
IF @Admin IS NOT NULL
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @Admin, p.PermissionID FROM sec.Permissions p
    WHERE p.IsActive = 1
      AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = @Admin AND rp.PermissionID = p.PermissionID);
GO
