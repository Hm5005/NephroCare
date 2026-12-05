SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF COL_LENGTH(N'inventory.InventoryItems', N'ItemNameEn') IS NULL
    ALTER TABLE inventory.InventoryItems ADD ItemNameEn NVARCHAR(250) NULL;
GO
IF COL_LENGTH(N'inventory.InventoryItems', N'ManufacturerName') IS NULL
    ALTER TABLE inventory.InventoryItems ADD ManufacturerName NVARCHAR(200) NULL;
GO
IF COL_LENGTH(N'inventory.InventoryItems', N'OriginCountry') IS NULL
    ALTER TABLE inventory.InventoryItems ADD OriginCountry NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'inventory.InventoryItems', N'ImagePath') IS NULL
    ALTER TABLE inventory.InventoryItems ADD ImagePath NVARCHAR(500) NULL;
GO
IF COL_LENGTH(N'inventory.InventoryItems', N'ReorderPointQty') IS NULL
    ALTER TABLE inventory.InventoryItems ADD ReorderPointQty DECIMAL(18,3) NULL;
GO
IF COL_LENGTH(N'inventory.InventoryItems', N'ItemTypeCode') IS NULL
    ALTER TABLE inventory.InventoryItems ADD ItemTypeCode NVARCHAR(50) NULL;
GO
IF COL_LENGTH(N'inventory.InventoryItems', N'NotesText') IS NULL
    ALTER TABLE inventory.InventoryItems ADD NotesText NVARCHAR(1000) NULL;
GO

IF COL_LENGTH(N'inventory.InventoryBatches', N'LotNo') IS NULL
    ALTER TABLE inventory.InventoryBatches ADD LotNo NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'inventory.InventoryBatches', N'ManufacturingDate') IS NULL
    ALTER TABLE inventory.InventoryBatches ADD ManufacturingDate DATE NULL;
GO

IF COL_LENGTH(N'ref.LabTests', N'UnitCost') IS NULL
    ALTER TABLE ref.LabTests ADD UnitCost DECIMAL(18,4) NULL;
GO

IF COL_LENGTH(N'dialysis.DialysisMachines', N'CostPerSession') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD CostPerSession DECIMAL(18,4) NULL;
GO
IF COL_LENGTH(N'dialysis.DialysisMachines', N'HourlyRunningCost') IS NULL
    ALTER TABLE dialysis.DialysisMachines ADD HourlyRunningCost DECIMAL(18,4) NULL;
GO

IF COL_LENGTH(N'dialysis.DialysisSessions', N'InventoryCost') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD InventoryCost DECIMAL(18,4) NULL;
GO
IF COL_LENGTH(N'dialysis.DialysisSessions', N'LabCost') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD LabCost DECIMAL(18,4) NULL;
GO
IF COL_LENGTH(N'dialysis.DialysisSessions', N'MachineCost') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD MachineCost DECIMAL(18,4) NULL;
GO
IF COL_LENGTH(N'dialysis.DialysisSessions', N'TotalSessionCost') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD TotalSessionCost DECIMAL(18,4) NULL;
GO

IF OBJECT_ID(N'inventory.InventoryCounts', N'U') IS NULL
BEGIN
    CREATE TABLE inventory.InventoryCounts
    (
        InventoryCountID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_InventoryCounts PRIMARY KEY,
        CountNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_InventoryCounts_CountNo UNIQUE,
        InventoryLocationID INT NOT NULL,
        CountType NVARCHAR(30) NOT NULL,
        CountDate DATETIME2(0) NOT NULL CONSTRAINT DF_InventoryCounts_CountDate DEFAULT(SYSDATETIME()),
        CountStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_InventoryCounts_Status DEFAULT(N'DRAFT'),
        StartedByUserID INT NULL,
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2(0) NULL,
        Notes NVARCHAR(1000) NULL,
        CONSTRAINT FK_InventoryCounts_Location FOREIGN KEY (InventoryLocationID) REFERENCES inventory.InventoryLocations(InventoryLocationID)
    );
END
GO

IF OBJECT_ID(N'inventory.InventoryCountItems', N'U') IS NULL
BEGIN
    CREATE TABLE inventory.InventoryCountItems
    (
        InventoryCountItemID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_InventoryCountItems PRIMARY KEY,
        InventoryCountID BIGINT NOT NULL,
        InventoryItemID INT NOT NULL,
        InventoryBatchID BIGINT NULL,
        BookQty DECIMAL(18,3) NOT NULL CONSTRAINT DF_InventoryCountItems_BookQty DEFAULT(0),
        CountedQty DECIMAL(18,3) NOT NULL CONSTRAINT DF_InventoryCountItems_CountedQty DEFAULT(0),
        DifferenceQty AS (CountedQty - BookQty),
        UnitCost DECIMAL(18,4) NULL,
        AdjustmentStockMovementID BIGINT NULL,
        Notes NVARCHAR(500) NULL,
        CONSTRAINT FK_InventoryCountItems_Count FOREIGN KEY (InventoryCountID) REFERENCES inventory.InventoryCounts(InventoryCountID),
        CONSTRAINT FK_InventoryCountItems_Item FOREIGN KEY (InventoryItemID) REFERENCES inventory.InventoryItems(InventoryItemID),
        CONSTRAINT FK_InventoryCountItems_Batch FOREIGN KEY (InventoryBatchID) REFERENCES inventory.InventoryBatches(InventoryBatchID)
    );
END
GO

IF OBJECT_ID(N'inventory.vw_CurrentStock', N'V') IS NOT NULL DROP VIEW inventory.vw_CurrentStock;
GO
CREATE VIEW inventory.vw_CurrentStock
AS
SELECT
    i.InventoryItemID,
    i.ItemCode,
    i.ItemNameAr,
    i.ItemNameEn,
    i.ItemTypeCode,
    c.CategoryNameAr,
    u.UnitNameAr,
    l.InventoryLocationID,
    l.LocationNameAr,
    b.InventoryBatchID,
    b.BatchNo,
    b.LotNo,
    b.ManufacturingDate,
    b.ExpiryDate,
    ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) AS CurrentQty,
    ISNULL(MAX(COALESCE(sm.UnitCost, b.UnitCost, i.LastPurchasePrice)), 0) AS LastUnitCost,
    ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) * ISNULL(MAX(COALESCE(sm.UnitCost, b.UnitCost, i.LastPurchasePrice)), 0) AS StockValue,
    i.MinStockQty,
    i.MaxStockQty,
    i.ReorderPointQty,
    CASE WHEN i.MinStockQty IS NOT NULL AND ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) <= i.MinStockQty THEN 1 ELSE 0 END AS IsLowStock,
    CASE WHEN ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) <= 0 THEN 1 ELSE 0 END AS IsOutOfStock,
    CASE WHEN b.ExpiryDate IS NOT NULL AND b.ExpiryDate < CONVERT(date, GETDATE()) THEN 1 ELSE 0 END AS IsExpired,
    CASE WHEN b.ExpiryDate IS NOT NULL AND b.ExpiryDate >= CONVERT(date, GETDATE()) AND b.ExpiryDate <= DATEADD(day, 90, CONVERT(date, GETDATE())) THEN 1 ELSE 0 END AS IsExpiringSoon
FROM inventory.InventoryItems i
LEFT JOIN ref.InventoryItemCategories c ON c.ItemCategoryID = i.ItemCategoryID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
LEFT JOIN inventory.StockMovements sm ON sm.InventoryItemID = i.InventoryItemID
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = sm.InventoryLocationID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = sm.InventoryBatchID
WHERE i.IsActive = 1
GROUP BY i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemNameEn, i.ItemTypeCode, c.CategoryNameAr, u.UnitNameAr,
         l.InventoryLocationID, l.LocationNameAr, b.InventoryBatchID, b.BatchNo, b.LotNo, b.ManufacturingDate, b.ExpiryDate,
         i.MinStockQty, i.MaxStockQty, i.ReorderPointQty;
GO

IF OBJECT_ID(N'inventory.vw_SessionInventoryCost', N'V') IS NOT NULL DROP VIEW inventory.vw_SessionInventoryCost;
GO
CREATE VIEW inventory.vw_SessionInventoryCost
AS
SELECT
    v.DialysisSessionID,
    v.PatientID,
    v.DoctorStaffID,
    v.TreatmentGroupID,
    SUM(i.Quantity * ISNULL(i.UnitCost, 0)) AS InventoryCost
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems i ON i.IssueVoucherID = v.IssueVoucherID
WHERE v.DialysisSessionID IS NOT NULL
GROUP BY v.DialysisSessionID, v.PatientID, v.DoctorStaffID, v.TreatmentGroupID;
GO

IF OBJECT_ID(N'dialysis.vw_SessionCostSummary', N'V') IS NOT NULL DROP VIEW dialysis.vw_SessionCostSummary;
GO
CREATE VIEW dialysis.vw_SessionCostSummary
AS
SELECT
    ds.DialysisSessionID,
    ds.SessionNo,
    ds.PatientID,
    p.FullNameAr AS PatientName,
    p.MedicalRecordNo,
    ds.ResponsibleDoctorID,
    doc.FullNameAr AS DoctorName,
    ds.TreatmentGroupID,
    tg.GroupNameAr,
    ds.MachineID,
    m.MachineCode,
    ds.SessionDate,
    ISNULL(ic.InventoryCost, 0) AS InventoryCost,
    ISNULL(lc.LabCost, 0) AS LabCost,
    ISNULL(COALESCE(ds.MachineCost, m.CostPerSession), 0) AS MachineCost,
    ISNULL(ic.InventoryCost, 0) + ISNULL(lc.LabCost, 0) + ISNULL(COALESCE(ds.MachineCost, m.CostPerSession), 0) AS TotalSessionCost
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID = ds.ResponsibleDoctorID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = ds.TreatmentGroupID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID = ds.MachineID
LEFT JOIN inventory.vw_SessionInventoryCost ic ON ic.DialysisSessionID = ds.DialysisSessionID
LEFT JOIN (
    SELECT o.DialysisSessionID, SUM(ISNULL(lt.UnitCost, 0)) AS LabCost
    FROM lab.LabOrders o
    INNER JOIN lab.LabOrderTests ot ON ot.LabOrderID = o.LabOrderID AND ot.TestStatus <> N'CANCELLED'
    INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID
    WHERE o.DialysisSessionID IS NOT NULL AND o.OrderStatus <> N'CANCELLED'
    GROUP BY o.DialysisSessionID
) lc ON lc.DialysisSessionID = ds.DialysisSessionID;
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'INVENTORY.COUNT')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'INVENTORY.COUNT', N'إدارة الجرد والتسويات', N'Inventory count and adjustments', N'INVENTORY', N'MANAGE', N'إنشاء واعتماد الجرد والتسويات المخزنية.', 1, 540, 1);
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'INVENTORY.REPORTS')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'INVENTORY.REPORTS', N'تقارير المخزون والتكاليف', N'Inventory and costing reports', N'INVENTORY', N'VIEW', N'تقارير استهلاك المرضى والجلسات والأطباء والأجهزة.', 0, 550, 1);
GO

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode IN (N'ADMIN', N'MANAGEMENT', N'PHARMACY')
  AND p.PermissionCode IN (N'INVENTORY.COUNT', N'INVENTORY.REPORTS')
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);
GO

INSERT INTO app.NumberSequences (SequenceCode, SequenceYear, Prefix, NextValue, Padding)
SELECT N'INV_COUNT', YEAR(GETDATE()), N'CNT', 0, 6
WHERE NOT EXISTS (SELECT 1 FROM app.NumberSequences WHERE SequenceCode = N'INV_COUNT' AND SequenceYear = YEAR(GETDATE()));
GO

PRINT 'Enterprise inventory costing, FEFO metadata, count tables, and costing views are ready.';
