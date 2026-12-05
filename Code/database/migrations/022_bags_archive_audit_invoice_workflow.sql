USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF COL_LENGTH(N'dbo.Tools', N'ArchivePath') IS NULL
    ALTER TABLE dbo.Tools ADD ArchivePath NVARCHAR(500) NULL;
GO
IF COL_LENGTH(N'dbo.Tools', N'MedicationBagAlertDays') IS NULL
    ALTER TABLE dbo.Tools ADD MedicationBagAlertDays INT NOT NULL CONSTRAINT DF_Tools_MedicationBagAlertDays DEFAULT(7);
GO
UPDATE dbo.Tools
SET ArchivePath = ISNULL(ArchivePath, N'D:\MySystems\NephroCare System\Archive'),
    UpdatedAt = SYSDATETIME()
WHERE ToolID = 1;
GO

IF COL_LENGTH(N'inventory.PurchaseReceipts', N'ReceiptStatus') IS NULL
    ALTER TABLE inventory.PurchaseReceipts ADD ReceiptStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_PurchaseReceipts_Status DEFAULT(N'APPROVED');
GO
IF COL_LENGTH(N'inventory.PurchaseReceipts', N'ApprovedAt') IS NULL
    ALTER TABLE inventory.PurchaseReceipts ADD ApprovedAt DATETIME2(0) NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceipts', N'ApprovedByUserID') IS NULL
    ALTER TABLE inventory.PurchaseReceipts ADD ApprovedByUserID INT NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceipts', N'CancelledAt') IS NULL
    ALTER TABLE inventory.PurchaseReceipts ADD CancelledAt DATETIME2(0) NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceipts', N'CancelledByUserID') IS NULL
    ALTER TABLE inventory.PurchaseReceipts ADD CancelledByUserID INT NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceipts', N'CancelReason') IS NULL
    ALTER TABLE inventory.PurchaseReceipts ADD CancelReason NVARCHAR(500) NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceipts', N'ApprovalNotes') IS NULL
    ALTER TABLE inventory.PurchaseReceipts ADD ApprovalNotes NVARCHAR(500) NULL;
GO
UPDATE inventory.PurchaseReceipts
SET ReceiptStatus = ISNULL(ReceiptStatus, N'APPROVED'),
    ApprovedAt = ISNULL(ApprovedAt, CreatedAt),
    ApprovedByUserID = ISNULL(ApprovedByUserID, ReceivedByUserID)
WHERE ReceiptStatus IS NULL OR ReceiptStatus = N'APPROVED';
GO

IF COL_LENGTH(N'inventory.PurchaseReceiptItems', N'BatchNo') IS NULL
    ALTER TABLE inventory.PurchaseReceiptItems ADD BatchNo NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceiptItems', N'LotNo') IS NULL
    ALTER TABLE inventory.PurchaseReceiptItems ADD LotNo NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceiptItems', N'ManufacturingDate') IS NULL
    ALTER TABLE inventory.PurchaseReceiptItems ADD ManufacturingDate DATE NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceiptItems', N'Notes') IS NULL
    ALTER TABLE inventory.PurchaseReceiptItems ADD Notes NVARCHAR(500) NULL;
GO
IF COL_LENGTH(N'inventory.PurchaseReceiptItems', N'LineTotal') IS NULL
    ALTER TABLE inventory.PurchaseReceiptItems ADD LineTotal AS (Quantity * ISNULL(UnitCost, 0));
GO

IF COL_LENGTH(N'inventory.IssueVouchers', N'IssueTypeCode') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD IssueTypeCode NVARCHAR(40) NOT NULL CONSTRAINT DF_IssueVouchers_Type DEFAULT(N'PATIENT');
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'IssueStatus') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD IssueStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_IssueVouchers_Status DEFAULT(N'APPROVED');
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'ApprovedAt') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD ApprovedAt DATETIME2(0) NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'ApprovedByUserID') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD ApprovedByUserID INT NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'CancelledAt') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD CancelledAt DATETIME2(0) NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'CancelledByUserID') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD CancelledByUserID INT NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'CancelReason') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD CancelReason NVARCHAR(500) NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'MedicationBagID') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD MedicationBagID BIGINT NULL;
GO
IF COL_LENGTH(N'inventory.IssueVouchers', N'TotalCost') IS NULL
    ALTER TABLE inventory.IssueVouchers ADD TotalCost DECIMAL(18,4) NULL;
GO
UPDATE inventory.IssueVouchers
SET IssueStatus = ISNULL(IssueStatus, N'APPROVED'),
    ApprovedAt = ISNULL(ApprovedAt, IssueDate),
    ApprovedByUserID = ISNULL(ApprovedByUserID, IssuedByUserID)
WHERE IssueStatus IS NULL OR IssueStatus = N'APPROVED';
GO

IF COL_LENGTH(N'inventory.IssueVoucherItems', N'BatchNoSnapshot') IS NULL
    ALTER TABLE inventory.IssueVoucherItems ADD BatchNoSnapshot NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'inventory.IssueVoucherItems', N'LotNoSnapshot') IS NULL
    ALTER TABLE inventory.IssueVoucherItems ADD LotNoSnapshot NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'inventory.IssueVoucherItems', N'ExpiryDateSnapshot') IS NULL
    ALTER TABLE inventory.IssueVoucherItems ADD ExpiryDateSnapshot DATE NULL;
GO
IF COL_LENGTH(N'inventory.IssueVoucherItems', N'LineTotal') IS NULL
    ALTER TABLE inventory.IssueVoucherItems ADD LineTotal AS (Quantity * ISNULL(UnitCost, 0));
GO

IF COL_LENGTH(N'pharmacy.MonthlyMedicationBags', N'BagTotalCost') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBags ADD BagTotalCost DECIMAL(18,4) NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBags', N'IssueVoucherID') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBags ADD IssueVoucherID BIGINT NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBags', N'CurrentDispenseDate') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBags ADD CurrentDispenseDate DATE NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBags', N'NextPickupDate') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBags ADD NextPickupDate DATE NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBags', N'PickupPrintCount') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBags ADD PickupPrintCount INT NOT NULL CONSTRAINT DF_MedicationBags_PrintCount DEFAULT(0);
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBags', N'PickupPrintedAt') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBags ADD PickupPrintedAt DATETIME2(0) NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBagItems', N'UnitCost') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBagItems ADD UnitCost DECIMAL(18,4) NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBagItems', N'LineTotal') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBagItems ADD LineTotal AS (Quantity * ISNULL(UnitCost, 0));
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBagItems', N'BatchNoSnapshot') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBagItems ADD BatchNoSnapshot NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBagItems', N'LotNoSnapshot') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBagItems ADD LotNoSnapshot NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'pharmacy.MonthlyMedicationBagItems', N'ExpiryDateSnapshot') IS NULL
    ALTER TABLE pharmacy.MonthlyMedicationBagItems ADD ExpiryDateSnapshot DATE NULL;
GO
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'pharmacy.MonthlyMedicationBagItems') AND name = N'MedicationID' AND is_nullable = 0)
    ALTER TABLE pharmacy.MonthlyMedicationBagItems ALTER COLUMN MedicationID INT NULL;
GO

UPDATE ref.MedicationBagStatuses SET StatusNameAr = N'قيد التجهيز' WHERE StatusCode IN (N'DRAFT', N'PREPARING');
UPDATE ref.MedicationBagStatuses SET StatusNameAr = N'جاهزة للاستلام' WHERE StatusCode IN (N'READY');
UPDATE ref.MedicationBagStatuses SET StatusNameAr = N'تم التسليم' WHERE StatusCode IN (N'DISPENSED', N'DELIVERED');
UPDATE ref.MedicationBagStatuses SET StatusNameAr = N'ملغاة' WHERE StatusCode IN (N'CANCELLED');
GO

IF COL_LENGTH(N'core.PatientDocuments', N'DocumentCode') IS NULL
    ALTER TABLE core.PatientDocuments ADD DocumentCode NVARCHAR(50) NULL;
GO
IF COL_LENGTH(N'core.PatientDocuments', N'OriginalFileName') IS NULL
    ALTER TABLE core.PatientDocuments ADD OriginalFileName NVARCHAR(255) NULL;
GO
IF COL_LENGTH(N'core.PatientDocuments', N'FileExtension') IS NULL
    ALTER TABLE core.PatientDocuments ADD FileExtension NVARCHAR(20) NULL;
GO
IF COL_LENGTH(N'core.PatientDocuments', N'RelatedEntityName') IS NULL
    ALTER TABLE core.PatientDocuments ADD RelatedEntityName NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'core.PatientDocuments', N'RelatedEntityID') IS NULL
    ALTER TABLE core.PatientDocuments ADD RelatedEntityID BIGINT NULL;
GO
IF COL_LENGTH(N'core.PatientDocuments', N'PhysicalFilePath') IS NULL
    ALTER TABLE core.PatientDocuments ADD PhysicalFilePath NVARCHAR(1000) NULL;
GO

IF OBJECT_ID(N'infection.PatientInfectionHistory', N'U') IS NULL
BEGIN
    CREATE TABLE infection.PatientInfectionHistory
    (
        PatientInfectionHistoryID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientInfectionHistory PRIMARY KEY,
        PatientID INT NOT NULL,
        InfectionTypeID TINYINT NOT NULL,
        StatusDate DATETIME2(0) NOT NULL CONSTRAINT DF_PatientInfectionHistory_StatusDate DEFAULT(SYSDATETIME()),
        SourceType NVARCHAR(30) NOT NULL,
        SourceTable NVARCHAR(100) NULL,
        SourceRecordID BIGINT NULL,
        LabOrderID BIGINT NULL,
        LabResultID BIGINT NULL,
        ResultText NVARCHAR(200) NULL,
        ChangeReason NVARCHAR(1000) NULL,
        ApprovedByStaffID INT NULL,
        CreatedByUserID INT NULL,
        CONSTRAINT FK_PatientInfectionHistory_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientInfectionHistory_Type FOREIGN KEY (InfectionTypeID) REFERENCES ref.InfectionTypes(InfectionTypeID)
    );
END
GO
IF COL_LENGTH(N'infection.InfectionScreenings', N'SourceType') IS NULL
    ALTER TABLE infection.InfectionScreenings ADD SourceType NVARCHAR(30) NULL;
GO
IF COL_LENGTH(N'infection.InfectionScreenings', N'LabOrderID') IS NULL
    ALTER TABLE infection.InfectionScreenings ADD LabOrderID BIGINT NULL;
GO
IF COL_LENGTH(N'infection.InfectionScreenings', N'LabResultID') IS NULL
    ALTER TABLE infection.InfectionScreenings ADD LabResultID BIGINT NULL;
GO

IF COL_LENGTH(N'audit.AuditLogs', N'ScreenName') IS NULL
    ALTER TABLE audit.AuditLogs ADD ScreenName NVARCHAR(150) NULL;
GO
IF COL_LENGTH(N'audit.AuditLogs', N'OperationType') IS NULL
    ALTER TABLE audit.AuditLogs ADD OperationType NVARCHAR(80) NULL;
GO
IF COL_LENGTH(N'audit.AuditLogs', N'PatientID') IS NULL
    ALTER TABLE audit.AuditLogs ADD PatientID INT NULL;
GO
IF COL_LENGTH(N'audit.AuditLogs', N'DialysisSessionID') IS NULL
    ALTER TABLE audit.AuditLogs ADD DialysisSessionID BIGINT NULL;
GO
IF COL_LENGTH(N'audit.AuditLogs', N'VoucherNo') IS NULL
    ALTER TABLE audit.AuditLogs ADD VoucherNo NVARCHAR(50) NULL;
GO
IF COL_LENGTH(N'audit.AuditLogs', N'Notes') IS NULL
    ALTER TABLE audit.AuditLogs ADD Notes NVARCHAR(1000) NULL;
GO

DECLARE @Y SMALLINT = DATEPART(year, GETDATE());
INSERT INTO app.NumberSequences (SequenceCode, SequenceYear, Prefix, NextValue, Padding)
SELECT v.SequenceCode, @Y, v.Prefix, 0, 6
FROM (VALUES
    (N'MED_BAG', N'BAG'),
    (N'DOCUMENT', N'DOC')
) v(SequenceCode, Prefix)
WHERE NOT EXISTS (SELECT 1 FROM app.NumberSequences s WHERE s.SequenceCode = v.SequenceCode AND s.SequenceYear = @Y);
GO

DECLARE @Permissions TABLE(Code NVARCHAR(100), NameAr NVARCHAR(200), ModuleCode NVARCHAR(50), OperationType NVARCHAR(50), SortOrder INT);
INSERT INTO @Permissions VALUES
(N'INVENTORY.ITEM.CREATE', N'إضافة صنف', N'INVENTORY', N'CREATE', 551),
(N'INVENTORY.ITEM.UPDATE', N'تعديل صنف', N'INVENTORY', N'UPDATE', 552),
(N'INVENTORY.ITEM.DELETE', N'حذف صنف', N'INVENTORY', N'DELETE', 553),
(N'INVENTORY.RECEIPT.APPROVE', N'اعتماد فاتورة توريد', N'INVENTORY', N'APPROVE', 554),
(N'INVENTORY.RECEIPT.CANCEL', N'إلغاء فاتورة توريد', N'INVENTORY', N'CANCEL', 555),
(N'INVENTORY.ISSUE.APPROVE', N'اعتماد فاتورة صرف', N'INVENTORY', N'APPROVE', 556),
(N'INVENTORY.ISSUE.CANCEL', N'إلغاء فاتورة صرف', N'INVENTORY', N'CANCEL', 557),
(N'PHARMACY.BAG.PREPARE', N'تجهيز شنطة دواء', N'PHARMACY', N'UPDATE', 558),
(N'PHARMACY.BAG.DELIVER', N'تسليم شنطة دواء', N'PHARMACY', N'APPROVE', 559),
(N'PHARMACY.BAG.COST', N'عرض تكلفة شنطة الدواء', N'PHARMACY', N'VIEW', 560),
(N'PHARMACY.BAG.PRINT', N'طباعة ورقة استلام الشنطة', N'PHARMACY', N'PRINT', 561),
(N'ARCHIVE.MANAGE', N'إدارة الأرشفة', N'ARCHIVE', N'MANAGE', 650),
(N'ARCHIVE.UPLOAD', N'رفع مستند', N'ARCHIVE', N'CREATE', 651),
(N'ARCHIVE.OPEN', N'فتح مستند', N'ARCHIVE', N'VIEW', 652),
(N'ARCHIVE.DELETE', N'حذف مستند', N'ARCHIVE', N'DELETE', 653),
(N'INFECTION.CHANGE', N'تغيير حالة العدوى', N'INFECTION', N'UPDATE', 654),
(N'INFECTION.APPROVE', N'اعتماد تغيير حالة العدوى', N'INFECTION', N'APPROVE', 655),
(N'AUDIT.VIEW', N'عرض سجل حركة المستخدمين', N'AUDIT', N'VIEW', 656),
(N'PATIENT.PRINT_FULL', N'طباعة ملف المريض الكامل', N'PATIENT', N'PRINT', 657),
(N'PATIENT.COST.VIEW', N'عرض تكلفة علاج المريض', N'PATIENT', N'VIEW', 658);

INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
SELECT p.Code, p.NameAr, p.Code, p.ModuleCode, p.OperationType, p.NameAr, 1, p.SortOrder, 1
FROM @Permissions p
WHERE NOT EXISTS (SELECT 1 FROM sec.Permissions x WHERE x.PermissionCode = p.Code);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode = N'ADMIN'
  AND p.PermissionCode IN (SELECT Code FROM @Permissions)
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);
GO

PRINT 'Medication bags, invoice approvals, archive path, infection history, audit filters, and permissions are ready.';
GO
