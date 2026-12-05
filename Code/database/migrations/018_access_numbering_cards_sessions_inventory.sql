SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.Tools', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Tools
    (
        ToolID INT NOT NULL CONSTRAINT PK_Tools PRIMARY KEY CONSTRAINT DF_Tools_ID DEFAULT (1),
        PhotoPath NVARCHAR(300) NULL,
        UpdatedAt DATETIME2(0) NULL,
        UpdatedByUserID INT NULL,
        CONSTRAINT CK_Tools_SingleRow CHECK (ToolID = 1)
    );
END;

IF NOT EXISTS (SELECT 1 FROM dbo.Tools WHERE ToolID = 1)
    INSERT INTO dbo.Tools (ToolID, PhotoPath, UpdatedAt)
    VALUES (1, N'D:\MySystems\NephroCare System\PatientPhotos', SYSDATETIME());

IF OBJECT_ID(N'app.NumberSequences', N'U') IS NULL
BEGIN
    IF SCHEMA_ID(N'app') IS NULL EXEC(N'CREATE SCHEMA app');
    CREATE TABLE app.NumberSequences
    (
        SequenceCode NVARCHAR(30) NOT NULL,
        SequenceYear SMALLINT NOT NULL,
        Prefix NVARCHAR(20) NOT NULL,
        NextValue BIGINT NOT NULL CONSTRAINT DF_NumberSequences_NextValue DEFAULT(0),
        Padding TINYINT NOT NULL CONSTRAINT DF_NumberSequences_Padding DEFAULT(6),
        UpdatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_NumberSequences_UpdatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT PK_NumberSequences PRIMARY KEY (SequenceCode, SequenceYear)
    );
END;

DECLARE @Y SMALLINT = DATEPART(year, GETDATE());
INSERT INTO app.NumberSequences (SequenceCode, SequenceYear, Prefix, NextValue, Padding)
SELECT v.SequenceCode, @Y, v.Prefix, 0, 6
FROM (VALUES
    (N'PATIENT_FILE', N'PAT'),
    (N'PATIENT_REG', N'REG'),
    (N'SESSION', N'SES'),
    (N'LAB_ORDER', N'LAB'),
    (N'ISSUE_VOUCHER', N'ISS'),
    (N'RECEIPT', N'RCV'),
    (N'SUPPLIER', N'SUP'),
    (N'ITEM', N'ITM')
) v(SequenceCode, Prefix)
WHERE NOT EXISTS (
    SELECT 1 FROM app.NumberSequences s
    WHERE s.SequenceCode = v.SequenceCode AND s.SequenceYear = @Y
);

IF COL_LENGTH(N'core.Patients', N'RegistrationNo') IS NULL
    ALTER TABLE core.Patients ADD RegistrationNo NVARCHAR(50) NULL;

IF COL_LENGTH(N'core.Patients', N'CardLockedAt') IS NULL
    ALTER TABLE core.Patients ADD CardLockedAt DATETIME2(0) NULL;

IF COL_LENGTH(N'core.Patients', N'CardLockedByUserID') IS NULL
    ALTER TABLE core.Patients ADD CardLockedByUserID INT NULL;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Patients_RegistrationNo' AND object_id = OBJECT_ID(N'core.Patients'))
    EXEC(N'CREATE UNIQUE INDEX UX_Patients_RegistrationNo ON core.Patients(RegistrationNo) WHERE RegistrationNo IS NOT NULL');

IF COL_LENGTH(N'core.PatientSmartCards', N'PrintCount') IS NULL
    ALTER TABLE core.PatientSmartCards ADD PrintCount INT NOT NULL CONSTRAINT DF_PatientSmartCards_PrintCount DEFAULT(0);

IF COL_LENGTH(N'core.PatientSmartCards', N'LastPrintedAt') IS NULL
    ALTER TABLE core.PatientSmartCards ADD LastPrintedAt DATETIME2(0) NULL;

IF COL_LENGTH(N'core.PatientSmartCards', N'LastPrintedByUserID') IS NULL
    ALTER TABLE core.PatientSmartCards ADD LastPrintedByUserID INT NULL;

IF COL_LENGTH(N'core.PatientSmartCards', N'CardSnapshotJson') IS NULL
    ALTER TABLE core.PatientSmartCards ADD CardSnapshotJson NVARCHAR(MAX) NULL;

IF OBJECT_ID(N'core.PatientSmartCardPrints', N'U') IS NULL
BEGIN
    CREATE TABLE core.PatientSmartCardPrints
    (
        PatientSmartCardPrintID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientSmartCardPrints PRIMARY KEY,
        PatientSmartCardID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        PrintedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientSmartCardPrints_PrintedAt DEFAULT(SYSDATETIME()),
        PrintedByUserID INT NULL,
        PrintReason NVARCHAR(200) NULL,
        SnapshotJson NVARCHAR(MAX) NULL,
        CONSTRAINT FK_PatientSmartCardPrints_Card FOREIGN KEY (PatientSmartCardID) REFERENCES core.PatientSmartCards(PatientSmartCardID),
        CONSTRAINT FK_PatientSmartCardPrints_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID)
    );
END;

IF NOT EXISTS (SELECT 1 FROM ref.DialysisSessionStatuses WHERE StatusCode = N'OPEN')
    INSERT INTO ref.DialysisSessionStatuses (SessionStatusID, StatusCode, StatusNameAr, StatusNameEn, IsClosed, IsActive)
    VALUES (6, N'OPEN', N'مفتوحة', N'Open', 0, 1);

IF NOT EXISTS (SELECT 1 FROM ref.DialysisSessionStatuses WHERE StatusCode = N'WAITING_DOCTOR_APPROVAL')
    INSERT INTO ref.DialysisSessionStatuses (SessionStatusID, StatusCode, StatusNameAr, StatusNameEn, IsClosed, IsActive)
    VALUES (7, N'WAITING_DOCTOR_APPROVAL', N'بانتظار اعتماد الطبيب', N'Waiting Doctor Approval', 0, 1);

IF NOT EXISTS (SELECT 1 FROM ref.DialysisSessionStatuses WHERE StatusCode = N'APPROVED')
    INSERT INTO ref.DialysisSessionStatuses (SessionStatusID, StatusCode, StatusNameAr, StatusNameEn, IsClosed, IsActive)
    VALUES (8, N'APPROVED', N'معتمدة ومغلقة', N'Approved and Closed', 1, 1);

UPDATE ref.DialysisSessionStatuses SET StatusNameAr = N'قيد المتابعة', StatusNameEn = N'Under Monitoring' WHERE StatusCode = N'IN_PROGRESS';
UPDATE ref.DialysisSessionStatuses SET StatusNameAr = N'مغلقة', StatusNameEn = N'Closed' WHERE StatusCode = N'COMPLETED';

IF COL_LENGTH(N'dialysis.DialysisSessions', N'ApprovedAt') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD ApprovedAt DATETIME2(0) NULL;

IF COL_LENGTH(N'dialysis.DialysisSessions', N'ApprovedByDoctorID') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD ApprovedByDoctorID INT NULL;

IF COL_LENGTH(N'dialysis.DialysisSessions', N'ApprovalRevokedAt') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD ApprovalRevokedAt DATETIME2(0) NULL;

IF COL_LENGTH(N'dialysis.DialysisSessions', N'ApprovalRevokedByUserID') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD ApprovalRevokedByUserID INT NULL;

IF COL_LENGTH(N'dialysis.DialysisSessions', N'ApprovalRevocationReason') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD ApprovalRevocationReason NVARCHAR(500) NULL;

IF COL_LENGTH(N'dialysis.DialysisSessions', N'AttendanceNote') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD AttendanceNote NVARCHAR(500) NULL;

IF COL_LENGTH(N'lab.LabOrderTests', N'AddedByLabUserID') IS NULL
    ALTER TABLE lab.LabOrderTests ADD AddedByLabUserID INT NULL;

IF COL_LENGTH(N'lab.LabOrderTests', N'AddedByLabAt') IS NULL
    ALTER TABLE lab.LabOrderTests ADD AddedByLabAt DATETIME2(0) NULL;

IF COL_LENGTH(N'lab.LabOrderTests', N'CancelledByLabUserID') IS NULL
    ALTER TABLE lab.LabOrderTests ADD CancelledByLabUserID INT NULL;

IF COL_LENGTH(N'lab.LabOrderTests', N'CancelledByLabAt') IS NULL
    ALTER TABLE lab.LabOrderTests ADD CancelledByLabAt DATETIME2(0) NULL;

IF COL_LENGTH(N'lab.LabOrderTests', N'LabActionNotes') IS NULL
    ALTER TABLE lab.LabOrderTests ADD LabActionNotes NVARCHAR(500) NULL;

IF COL_LENGTH(N'lab.LabOrderTests', N'IsAddedByLab') IS NULL
    ALTER TABLE lab.LabOrderTests ADD IsAddedByLab BIT NOT NULL CONSTRAINT DF_LabOrderTests_IsAddedByLab DEFAULT(0);

IF COL_LENGTH(N'inventory.Suppliers', N'LicenseNo') IS NULL
    ALTER TABLE inventory.Suppliers ADD LicenseNo NVARCHAR(100) NULL;

IF COL_LENGTH(N'inventory.InventoryItems', N'DefaultIssueUnitID') IS NULL
    ALTER TABLE inventory.InventoryItems ADD DefaultIssueUnitID INT NULL;

IF COL_LENGTH(N'inventory.InventoryItems', N'LastPurchasePrice') IS NULL
    ALTER TABLE inventory.InventoryItems ADD LastPurchasePrice DECIMAL(18,4) NULL;

IF OBJECT_ID(N'inventory.IssueVouchers', N'U') IS NULL
BEGIN
    CREATE TABLE inventory.IssueVouchers
    (
        IssueVoucherID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_IssueVouchers PRIMARY KEY,
        IssueVoucherNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_IssueVouchers_No UNIQUE,
        PatientID INT NULL,
        DialysisSessionID BIGINT NULL,
        DoctorStaffID INT NULL,
        TreatmentGroupID INT NULL,
        InventoryLocationID INT NOT NULL,
        IssueDate DATETIME2(0) NOT NULL CONSTRAINT DF_IssueVouchers_IssueDate DEFAULT(SYSDATETIME()),
        IssuedByUserID INT NULL,
        Notes NVARCHAR(1000) NULL,
        CONSTRAINT FK_IssueVouchers_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_IssueVouchers_Session FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_IssueVouchers_Location FOREIGN KEY (InventoryLocationID) REFERENCES inventory.InventoryLocations(InventoryLocationID)
    );
END;

IF OBJECT_ID(N'inventory.IssueVoucherItems', N'U') IS NULL
BEGIN
    CREATE TABLE inventory.IssueVoucherItems
    (
        IssueVoucherItemID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_IssueVoucherItems PRIMARY KEY,
        IssueVoucherID BIGINT NOT NULL,
        InventoryItemID INT NOT NULL,
        InventoryBatchID BIGINT NULL,
        DoseText NVARCHAR(100) NULL,
        Quantity DECIMAL(18,3) NOT NULL,
        UnitID INT NULL,
        UnitCost DECIMAL(18,4) NULL,
        StockMovementID BIGINT NULL,
        Notes NVARCHAR(500) NULL,
        CONSTRAINT FK_IssueVoucherItems_Voucher FOREIGN KEY (IssueVoucherID) REFERENCES inventory.IssueVouchers(IssueVoucherID),
        CONSTRAINT FK_IssueVoucherItems_Item FOREIGN KEY (InventoryItemID) REFERENCES inventory.InventoryItems(InventoryItemID)
    );
END;

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'SESSION.APPROVE')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'SESSION.APPROVE', N'اعتماد وإغلاق الجلسات', N'Approve dialysis sessions', N'SESSION', N'APPROVE', N'اعتماد الجلسة ومنع تعديلها.', 1, 380, 1);

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'LAB.ORDER.ADJUST')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'LAB.ORDER.ADJUST', N'تعديل طلبات التحاليل من المختبر', N'Adjust lab orders', N'LAB', N'UPDATE', N'إضافة أو إلغاء تحليل من شاشة المختبر.', 1, 470, 1);

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'MANAGEMENT.DOCTORS')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'MANAGEMENT.DOCTORS', N'متابعة أداء الأطباء', N'Doctor performance monitor', N'REPORT', N'VIEW', N'متابعة الأطباء والحالات النشطة.', 0, 720, 1);

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'PATIENT.SEARCH.ADVANCED')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES (N'PATIENT.SEARCH.ADVANCED', N'البحث المتقدم عن المرضى', N'Advanced patient search', N'PATIENT', N'VIEW', N'استخدام فلاتر البحث المتقدم.', 0, 215, 1);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode = N'ADMIN'
  AND p.PermissionCode IN (N'SESSION.APPROVE', N'LAB.ORDER.ADJUST', N'MANAGEMENT.DOCTORS', N'PATIENT.SEARCH.ADVANCED')
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode = N'DOCTOR'
  AND p.PermissionCode IN (N'SESSION.APPROVE', N'PATIENT.SEARCH.ADVANCED')
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode = N'LAB'
  AND p.PermissionCode = N'LAB.ORDER.ADJUST'
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode = N'MANAGEMENT'
  AND p.PermissionCode IN (N'MANAGEMENT.DOCTORS', N'PATIENT.SEARCH.ADVANCED')
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);

COMMIT TRANSACTION;

PRINT 'Access, numbering, card, session approval, lab adjustment, and inventory foundations are ready.';
