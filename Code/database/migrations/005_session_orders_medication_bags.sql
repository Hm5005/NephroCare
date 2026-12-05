/*
  NephroCareSys Migration 005
  Session orders, radiology workflow, inventory-linked session medications,
  and monthly patient medication bags.
  Target DBMS: SQL Server 2014
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'radiology') EXEC(N'CREATE SCHEMA radiology');
GO

/* ============================================================
   1) Session order umbrella
   ============================================================ */

IF OBJECT_ID(N'ref.SessionOrderTypes', N'U') IS NULL
BEGIN
    CREATE TABLE ref.SessionOrderTypes (
        SessionOrderTypeID TINYINT NOT NULL CONSTRAINT PK_SessionOrderTypes PRIMARY KEY,
        OrderTypeCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_SessionOrderTypes_Code UNIQUE,
        OrderTypeNameAr NVARCHAR(100) NOT NULL,
        OrderTypeNameEn NVARCHAR(100) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_SessionOrderTypes_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.SessionOrderTypes)
INSERT INTO ref.SessionOrderTypes (SessionOrderTypeID, OrderTypeCode, OrderTypeNameAr, OrderTypeNameEn)
VALUES
(1, N'LAB', N'تحاليل', N'Laboratory'),
(2, N'RADIOLOGY', N'أشعة', N'Radiology'),
(3, N'MEDICATION', N'دواء أثناء الجلسة', N'Session Medication'),
(4, N'PROCEDURE', N'إجراء طبي', N'Procedure'),
(5, N'OTHER', N'أخرى', N'Other');
GO

IF OBJECT_ID(N'ref.SessionOrderStatuses', N'U') IS NULL
BEGIN
    CREATE TABLE ref.SessionOrderStatuses (
        SessionOrderStatusID TINYINT NOT NULL CONSTRAINT PK_SessionOrderStatuses PRIMARY KEY,
        StatusCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_SessionOrderStatuses_Code UNIQUE,
        StatusNameAr NVARCHAR(100) NOT NULL,
        StatusNameEn NVARCHAR(100) NULL,
        IsFinal BIT NOT NULL CONSTRAINT DF_SessionOrderStatuses_IsFinal DEFAULT(0),
        SortOrder INT NOT NULL CONSTRAINT DF_SessionOrderStatuses_Sort DEFAULT(0)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.SessionOrderStatuses)
INSERT INTO ref.SessionOrderStatuses (SessionOrderStatusID, StatusCode, StatusNameAr, StatusNameEn, IsFinal, SortOrder)
VALUES
(1, N'REQUESTED', N'مطلوب', N'Requested', 0, 1),
(2, N'IN_PROGRESS', N'قيد التنفيذ', N'In Progress', 0, 2),
(3, N'COMPLETED', N'مكتمل', N'Completed', 1, 3),
(4, N'CANCELLED', N'ملغى', N'Cancelled', 1, 4),
(5, N'REJECTED', N'مرفوض', N'Rejected', 1, 5);
GO

IF OBJECT_ID(N'dialysis.SessionOrders', N'U') IS NULL
BEGIN
    CREATE TABLE dialysis.SessionOrders (
        SessionOrderID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SessionOrders PRIMARY KEY,
        DialysisSessionID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        SessionOrderTypeID TINYINT NOT NULL,
        SessionOrderStatusID TINYINT NOT NULL CONSTRAINT DF_SessionOrders_Status DEFAULT(1),
        OrderNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_SessionOrders_OrderNo UNIQUE,
        OrderTitle NVARCHAR(250) NOT NULL,
        OrderPriority NVARCHAR(30) NOT NULL CONSTRAINT DF_SessionOrders_Priority DEFAULT(N'ROUTINE'),
        RelatedEntityName NVARCHAR(100) NULL,
        RelatedEntityID BIGINT NULL,
        RequestedByStaffID INT NULL,
        RequestedByUserID INT NULL,
        RequestedAt DATETIME2(0) NOT NULL CONSTRAINT DF_SessionOrders_RequestedAt DEFAULT(SYSDATETIME()),
        CompletedAt DATETIME2(0) NULL,
        CancelledAt DATETIME2(0) NULL,
        CancelReason NVARCHAR(500) NULL,
        Notes NVARCHAR(1000) NULL,
        CONSTRAINT FK_SessionOrders_Session FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_SessionOrders_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_SessionOrders_Type FOREIGN KEY (SessionOrderTypeID) REFERENCES ref.SessionOrderTypes(SessionOrderTypeID),
        CONSTRAINT FK_SessionOrders_Status FOREIGN KEY (SessionOrderStatusID) REFERENCES ref.SessionOrderStatuses(SessionOrderStatusID),
        CONSTRAINT FK_SessionOrders_Staff FOREIGN KEY (RequestedByStaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_SessionOrders_User FOREIGN KEY (RequestedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* Link existing lab/radiology/session medication entities to the umbrella order when needed */
IF COL_LENGTH('lab.LabOrders', 'SessionOrderID') IS NULL
    ALTER TABLE lab.LabOrders ADD SessionOrderID BIGINT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabOrders_SessionOrder')
    ALTER TABLE lab.LabOrders ADD CONSTRAINT FK_LabOrders_SessionOrder FOREIGN KEY (SessionOrderID) REFERENCES dialysis.SessionOrders(SessionOrderID);
GO

/* ============================================================
   2) Radiology workflow
   ============================================================ */

IF OBJECT_ID(N'ref.RadiologyExamCategories', N'U') IS NULL
BEGIN
    CREATE TABLE ref.RadiologyExamCategories (
        RadiologyExamCategoryID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RadiologyExamCategories PRIMARY KEY,
        CategoryCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_RadiologyExamCategories_Code UNIQUE,
        CategoryNameAr NVARCHAR(150) NOT NULL,
        CategoryNameEn NVARCHAR(150) NULL,
        SortOrder INT NOT NULL CONSTRAINT DF_RadiologyExamCategories_Sort DEFAULT(0),
        IsActive BIT NOT NULL CONSTRAINT DF_RadiologyExamCategories_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.RadiologyExamCategories)
INSERT INTO ref.RadiologyExamCategories (CategoryCode, CategoryNameAr, CategoryNameEn, SortOrder)
VALUES
(N'XRAY', N'الأشعة السينية', N'X-Ray', 1),
(N'ULTRASOUND', N'الموجات فوق الصوتية', N'Ultrasound', 2),
(N'ECHO', N'الإيكو', N'Echo', 3),
(N'ECG', N'تخطيط القلب', N'ECG', 4),
(N'OTHER', N'أخرى', N'Other', 99);
GO

IF OBJECT_ID(N'ref.RadiologyExamTypes', N'U') IS NULL
BEGIN
    CREATE TABLE ref.RadiologyExamTypes (
        RadiologyExamTypeID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RadiologyExamTypes PRIMARY KEY,
        RadiologyExamCategoryID INT NOT NULL,
        ExamCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_RadiologyExamTypes_Code UNIQUE,
        ExamNameAr NVARCHAR(200) NOT NULL,
        ExamNameEn NVARCHAR(200) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_RadiologyExamTypes_IsActive DEFAULT(1),
        CONSTRAINT FK_RadiologyExamTypes_Category FOREIGN KEY (RadiologyExamCategoryID) REFERENCES ref.RadiologyExamCategories(RadiologyExamCategoryID)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.RadiologyExamTypes)
BEGIN
    DECLARE @XRAY INT = (SELECT RadiologyExamCategoryID FROM ref.RadiologyExamCategories WHERE CategoryCode=N'XRAY');
    DECLARE @US INT = (SELECT RadiologyExamCategoryID FROM ref.RadiologyExamCategories WHERE CategoryCode=N'ULTRASOUND');
    DECLARE @ECHO INT = (SELECT RadiologyExamCategoryID FROM ref.RadiologyExamCategories WHERE CategoryCode=N'ECHO');
    DECLARE @ECG INT = (SELECT RadiologyExamCategoryID FROM ref.RadiologyExamCategories WHERE CategoryCode=N'ECG');

    INSERT INTO ref.RadiologyExamTypes (RadiologyExamCategoryID, ExamCode, ExamNameAr, ExamNameEn)
    VALUES
    (@XRAY, N'XRAY_CHEST', N'أشعة صدر', N'Chest X-Ray'),
    (@XRAY, N'XRAY_ABDOMEN', N'أشعة بطن', N'Abdomen X-Ray'),
    (@US, N'US_ABDOMEN', N'سونار بطن', N'Abdominal Ultrasound'),
    (@US, N'US_KIDNEY', N'سونار كلى', N'Kidney Ultrasound'),
    (@ECHO, N'ECHO_HEART', N'إيكو القلب', N'Echocardiography'),
    (@ECG, N'ECG_12_LEAD', N'تخطيط قلب', N'12 Lead ECG');
END
GO

IF OBJECT_ID(N'radiology.RadiologyOrders', N'U') IS NULL
BEGIN
    CREATE TABLE radiology.RadiologyOrders (
        RadiologyOrderID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RadiologyOrders PRIMARY KEY,
        SessionOrderID BIGINT NULL,
        RadiologyOrderNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_RadiologyOrders_No UNIQUE,
        PatientID INT NOT NULL,
        DialysisSessionID BIGINT NULL,
        PatientMedicalRecordNoSnapshot NVARCHAR(50) NULL,
        PatientNameSnapshot NVARCHAR(250) NULL,
        OrderedByStaffID INT NULL,
        RequestedByUserID INT NULL,
        OrderedAt DATETIME2(0) NOT NULL CONSTRAINT DF_RadiologyOrders_OrderedAt DEFAULT(SYSDATETIME()),
        PriorityCode NVARCHAR(30) NOT NULL CONSTRAINT DF_RadiologyOrders_Priority DEFAULT(N'ROUTINE'),
        OrderStatus NVARCHAR(50) NOT NULL CONSTRAINT DF_RadiologyOrders_Status DEFAULT(N'ORDERED'),
        ClinicalNotes NVARCHAR(1000) NULL,
        PerformedAt DATETIME2(0) NULL,
        ResultedAt DATETIME2(0) NULL,
        CancelledAt DATETIME2(0) NULL,
        CancelReason NVARCHAR(500) NULL,
        CONSTRAINT FK_RadiologyOrders_SessionOrder FOREIGN KEY (SessionOrderID) REFERENCES dialysis.SessionOrders(SessionOrderID),
        CONSTRAINT FK_RadiologyOrders_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_RadiologyOrders_DialysisSession FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_RadiologyOrders_Staff FOREIGN KEY (OrderedByStaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_RadiologyOrders_User FOREIGN KEY (RequestedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'radiology.RadiologyOrderExams', N'U') IS NULL
BEGIN
    CREATE TABLE radiology.RadiologyOrderExams (
        RadiologyOrderExamID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RadiologyOrderExams PRIMARY KEY,
        RadiologyOrderID BIGINT NOT NULL,
        RadiologyExamTypeID INT NOT NULL,
        ExamStatus NVARCHAR(50) NOT NULL CONSTRAINT DF_RadiologyOrderExams_Status DEFAULT(N'ORDERED'),
        Notes NVARCHAR(1000) NULL,
        CONSTRAINT UQ_RadiologyOrderExams_Order_Exam UNIQUE (RadiologyOrderID, RadiologyExamTypeID),
        CONSTRAINT FK_RadiologyOrderExams_Order FOREIGN KEY (RadiologyOrderID) REFERENCES radiology.RadiologyOrders(RadiologyOrderID),
        CONSTRAINT FK_RadiologyOrderExams_ExamType FOREIGN KEY (RadiologyExamTypeID) REFERENCES ref.RadiologyExamTypes(RadiologyExamTypeID)
    );
END
GO

IF OBJECT_ID(N'radiology.RadiologyResults', N'U') IS NULL
BEGIN
    CREATE TABLE radiology.RadiologyResults (
        RadiologyResultID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RadiologyResults PRIMARY KEY,
        RadiologyOrderID BIGINT NOT NULL,
        RadiologyOrderExamID BIGINT NULL,
        PatientID INT NOT NULL,
        DialysisSessionID BIGINT NULL,
        ResultDate DATE NOT NULL,
        ReportText NVARCHAR(MAX) NULL,
        ImpressionText NVARCHAR(2000) NULL,
        RecommendationText NVARCHAR(2000) NULL,
        AttachmentPath NVARCHAR(500) NULL,
        ResultStatus NVARCHAR(50) NOT NULL CONSTRAINT DF_RadiologyResults_Status DEFAULT(N'DRAFT'),
        EnteredByUserID INT NULL,
        EnteredAt DATETIME2(0) NOT NULL CONSTRAINT DF_RadiologyResults_EnteredAt DEFAULT(SYSDATETIME()),
        VerifiedByStaffID INT NULL,
        VerifiedAt DATETIME2(0) NULL,
        CONSTRAINT FK_RadiologyResults_Order FOREIGN KEY (RadiologyOrderID) REFERENCES radiology.RadiologyOrders(RadiologyOrderID),
        CONSTRAINT FK_RadiologyResults_OrderExam FOREIGN KEY (RadiologyOrderExamID) REFERENCES radiology.RadiologyOrderExams(RadiologyOrderExamID),
        CONSTRAINT FK_RadiologyResults_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_RadiologyResults_DialysisSession FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_RadiologyResults_EnteredByUser FOREIGN KEY (EnteredByUserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_RadiologyResults_VerifiedByStaff FOREIGN KEY (VerifiedByStaffID) REFERENCES core.Staff(StaffID)
    );
END
GO

/* ============================================================
   3) Inventory-linked session medications
   ============================================================ */

IF COL_LENGTH('dialysis.SessionMedications', 'SessionOrderID') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD SessionOrderID BIGINT NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'MedicationID') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD MedicationID INT NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'InventoryItemID') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD InventoryItemID INT NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'InventoryBatchID') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD InventoryBatchID BIGINT NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'InventoryLocationID') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD InventoryLocationID INT NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'Quantity') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD Quantity DECIMAL(18,3) NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'UnitID') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD UnitID INT NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'StockMovementID') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD StockMovementID BIGINT NULL;
GO
IF COL_LENGTH('dialysis.SessionMedications', 'IsFromInventory') IS NULL
    ALTER TABLE dialysis.SessionMedications ADD IsFromInventory BIT NOT NULL CONSTRAINT DF_SessionMedications_IsFromInventory DEFAULT(0);
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_SessionMedications_SessionOrder')
    ALTER TABLE dialysis.SessionMedications ADD CONSTRAINT FK_SessionMedications_SessionOrder FOREIGN KEY (SessionOrderID) REFERENCES dialysis.SessionOrders(SessionOrderID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_SessionMedications_Medication')
    ALTER TABLE dialysis.SessionMedications ADD CONSTRAINT FK_SessionMedications_Medication FOREIGN KEY (MedicationID) REFERENCES pharmacy.Medications(MedicationID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_SessionMedications_InventoryItem')
    ALTER TABLE dialysis.SessionMedications ADD CONSTRAINT FK_SessionMedications_InventoryItem FOREIGN KEY (InventoryItemID) REFERENCES inventory.InventoryItems(InventoryItemID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_SessionMedications_InventoryBatch')
    ALTER TABLE dialysis.SessionMedications ADD CONSTRAINT FK_SessionMedications_InventoryBatch FOREIGN KEY (InventoryBatchID) REFERENCES inventory.InventoryBatches(InventoryBatchID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_SessionMedications_InventoryLocation')
    ALTER TABLE dialysis.SessionMedications ADD CONSTRAINT FK_SessionMedications_InventoryLocation FOREIGN KEY (InventoryLocationID) REFERENCES inventory.InventoryLocations(InventoryLocationID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_SessionMedications_Unit')
    ALTER TABLE dialysis.SessionMedications ADD CONSTRAINT FK_SessionMedications_Unit FOREIGN KEY (UnitID) REFERENCES ref.UnitsOfMeasure(UnitID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_SessionMedications_StockMovement')
    ALTER TABLE dialysis.SessionMedications ADD CONSTRAINT FK_SessionMedications_StockMovement FOREIGN KEY (StockMovementID) REFERENCES inventory.StockMovements(StockMovementID);
GO

/* ============================================================
   4) Monthly medication bags
   ============================================================ */

IF OBJECT_ID(N'ref.MedicationBagStatuses', N'U') IS NULL
BEGIN
    CREATE TABLE ref.MedicationBagStatuses (
        MedicationBagStatusID TINYINT NOT NULL CONSTRAINT PK_MedicationBagStatuses PRIMARY KEY,
        StatusCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_MedicationBagStatuses_Code UNIQUE,
        StatusNameAr NVARCHAR(100) NOT NULL,
        StatusNameEn NVARCHAR(100) NULL,
        IsFinal BIT NOT NULL CONSTRAINT DF_MedicationBagStatuses_IsFinal DEFAULT(0),
        SortOrder INT NOT NULL CONSTRAINT DF_MedicationBagStatuses_Sort DEFAULT(0)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.MedicationBagStatuses)
INSERT INTO ref.MedicationBagStatuses (MedicationBagStatusID, StatusCode, StatusNameAr, StatusNameEn, IsFinal, SortOrder)
VALUES
(1, N'DRAFT', N'مسودة', N'Draft', 0, 1),
(2, N'APPROVED', N'معتمدة من الطبيب', N'Approved', 0, 2),
(3, N'PREPARED', N'تم تجهيزها', N'Prepared', 0, 3),
(4, N'DISPENSED', N'تم صرفها', N'Dispensed', 1, 4),
(5, N'CANCELLED', N'ملغاة', N'Cancelled', 1, 5);
GO

IF OBJECT_ID(N'pharmacy.MonthlyMedicationBags', N'U') IS NULL
BEGIN
    CREATE TABLE pharmacy.MonthlyMedicationBags (
        MedicationBagID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MonthlyMedicationBags PRIMARY KEY,
        BagNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_MonthlyMedicationBags_BagNo UNIQUE,
        PatientID INT NOT NULL,
        BagYear SMALLINT NOT NULL,
        BagMonth TINYINT NOT NULL,
        MedicationBagStatusID TINYINT NOT NULL CONSTRAINT DF_MonthlyMedicationBags_Status DEFAULT(1),
        PrescribedByStaffID INT NULL,
        ApprovedByStaffID INT NULL,
        ApprovedAt DATETIME2(0) NULL,
        PreparedByUserID INT NULL,
        PreparedAt DATETIME2(0) NULL,
        DispensedByUserID INT NULL,
        DispensedAt DATETIME2(0) NULL,
        ExpectedPickupDate DATE NULL,
        ReceivedByName NVARCHAR(200) NULL,
        ReceiverRelationship NVARCHAR(100) NULL,
        ReceiverMobileNo NVARCHAR(30) NULL,
        Notes NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_MonthlyMedicationBags_CreatedAt DEFAULT(SYSDATETIME()),
        CancelledAt DATETIME2(0) NULL,
        CancelReason NVARCHAR(500) NULL,
        CONSTRAINT UQ_MonthlyMedicationBags_Patient_Period UNIQUE (PatientID, BagYear, BagMonth),
        CONSTRAINT CK_MonthlyMedicationBags_Month CHECK (BagMonth BETWEEN 1 AND 12),
        CONSTRAINT FK_MonthlyMedicationBags_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_MonthlyMedicationBags_Status FOREIGN KEY (MedicationBagStatusID) REFERENCES ref.MedicationBagStatuses(MedicationBagStatusID),
        CONSTRAINT FK_MonthlyMedicationBags_PrescribedBy FOREIGN KEY (PrescribedByStaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_MonthlyMedicationBags_ApprovedBy FOREIGN KEY (ApprovedByStaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_MonthlyMedicationBags_PreparedBy FOREIGN KEY (PreparedByUserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_MonthlyMedicationBags_DispensedBy FOREIGN KEY (DispensedByUserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_MonthlyMedicationBags_CreatedBy FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'pharmacy.MonthlyMedicationBagItems', N'U') IS NULL
BEGIN
    CREATE TABLE pharmacy.MonthlyMedicationBagItems (
        MedicationBagItemID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MonthlyMedicationBagItems PRIMARY KEY,
        MedicationBagID BIGINT NOT NULL,
        MedicationID INT NOT NULL,
        InventoryItemID INT NULL,
        InventoryBatchID BIGINT NULL,
        InventoryLocationID INT NULL,
        RouteID TINYINT NULL,
        DoseText NVARCHAR(100) NULL,
        FrequencyText NVARCHAR(100) NULL,
        DaysSupply INT NULL,
        Quantity DECIMAL(18,3) NOT NULL,
        UnitID INT NULL,
        Instructions NVARCHAR(1000) NULL,
        StockMovementID BIGINT NULL,
        IsPrepared BIT NOT NULL CONSTRAINT DF_MonthlyMedicationBagItems_IsPrepared DEFAULT(0),
        PreparedAt DATETIME2(0) NULL,
        Notes NVARCHAR(1000) NULL,
        CONSTRAINT FK_MonthlyMedicationBagItems_Bag FOREIGN KEY (MedicationBagID) REFERENCES pharmacy.MonthlyMedicationBags(MedicationBagID),
        CONSTRAINT FK_MonthlyMedicationBagItems_Medication FOREIGN KEY (MedicationID) REFERENCES pharmacy.Medications(MedicationID),
        CONSTRAINT FK_MonthlyMedicationBagItems_Item FOREIGN KEY (InventoryItemID) REFERENCES inventory.InventoryItems(InventoryItemID),
        CONSTRAINT FK_MonthlyMedicationBagItems_Batch FOREIGN KEY (InventoryBatchID) REFERENCES inventory.InventoryBatches(InventoryBatchID),
        CONSTRAINT FK_MonthlyMedicationBagItems_Location FOREIGN KEY (InventoryLocationID) REFERENCES inventory.InventoryLocations(InventoryLocationID),
        CONSTRAINT FK_MonthlyMedicationBagItems_Route FOREIGN KEY (RouteID) REFERENCES ref.MedicationRoutes(RouteID),
        CONSTRAINT FK_MonthlyMedicationBagItems_Unit FOREIGN KEY (UnitID) REFERENCES ref.UnitsOfMeasure(UnitID),
        CONSTRAINT FK_MonthlyMedicationBagItems_StockMovement FOREIGN KEY (StockMovementID) REFERENCES inventory.StockMovements(StockMovementID)
    );
END
GO

IF OBJECT_ID(N'pharmacy.MonthlyMedicationBagEvents', N'U') IS NULL
BEGIN
    CREATE TABLE pharmacy.MonthlyMedicationBagEvents (
        MedicationBagEventID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MonthlyMedicationBagEvents PRIMARY KEY,
        MedicationBagID BIGINT NOT NULL,
        EventType NVARCHAR(100) NOT NULL,
        EventNotes NVARCHAR(1000) NULL,
        EventByUserID INT NULL,
        EventAt DATETIME2(0) NOT NULL CONSTRAINT DF_MonthlyMedicationBagEvents_EventAt DEFAULT(SYSDATETIME()),
        CONSTRAINT FK_MonthlyMedicationBagEvents_Bag FOREIGN KEY (MedicationBagID) REFERENCES pharmacy.MonthlyMedicationBags(MedicationBagID),
        CONSTRAINT FK_MonthlyMedicationBagEvents_User FOREIGN KEY (EventByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* ============================================================
   5) Indexes
   ============================================================ */

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SessionOrders_Session_Status' AND object_id = OBJECT_ID(N'dialysis.SessionOrders'))
    CREATE INDEX IX_SessionOrders_Session_Status ON dialysis.SessionOrders(DialysisSessionID, SessionOrderStatusID, RequestedAt DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RadiologyOrders_Patient_Date' AND object_id = OBJECT_ID(N'radiology.RadiologyOrders'))
    CREATE INDEX IX_RadiologyOrders_Patient_Date ON radiology.RadiologyOrders(PatientID, OrderedAt DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RadiologyOrders_Session' AND object_id = OBJECT_ID(N'radiology.RadiologyOrders'))
    CREATE INDEX IX_RadiologyOrders_Session ON radiology.RadiologyOrders(DialysisSessionID, OrderedAt DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SessionMedications_Inventory' AND object_id = OBJECT_ID(N'dialysis.SessionMedications'))
    CREATE INDEX IX_SessionMedications_Inventory ON dialysis.SessionMedications(InventoryItemID, InventoryBatchID, GivenAt DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_MonthlyMedicationBags_Period' AND object_id = OBJECT_ID(N'pharmacy.MonthlyMedicationBags'))
    CREATE INDEX IX_MonthlyMedicationBags_Period ON pharmacy.MonthlyMedicationBags(BagYear, BagMonth, MedicationBagStatusID);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_MonthlyMedicationBags_Patient' AND object_id = OBJECT_ID(N'pharmacy.MonthlyMedicationBags'))
    CREATE INDEX IX_MonthlyMedicationBags_Patient ON pharmacy.MonthlyMedicationBags(PatientID, BagYear DESC, BagMonth DESC);
GO

/* ============================================================
   6) Permissions
   ============================================================ */

IF OBJECT_ID('tempdb..#PermissionSeed') IS NOT NULL DROP TABLE #PermissionSeed;
CREATE TABLE #PermissionSeed (
    PermissionCode NVARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
    ModuleCode NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL,
    PermissionNameAr NVARCHAR(200) COLLATE DATABASE_DEFAULT NOT NULL,
    PermissionNameEn NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
    OperationType NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL,
    DescriptionAr NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL,
    RequiresAudit BIT NOT NULL,
    SortOrder INT NOT NULL
);

INSERT INTO #PermissionSeed (PermissionCode, ModuleCode, PermissionNameAr, PermissionNameEn, OperationType, DescriptionAr, RequiresAudit, SortOrder)
VALUES
(N'SESSION.ORDER.VIEW',N'SESSION',N'عرض طلبات الجلسة',N'View session orders',N'VIEW',N'عرض طلبات التحاليل والأشعة والأدوية المرتبطة بجلسة الغسيل.',0,930),
(N'SESSION.ORDER.CREATE',N'SESSION',N'إنشاء طلب جلسة',N'Create session order',N'CREATE',N'إنشاء طلب مرتبط بجلسة الغسيل.',1,931),
(N'SESSION.ORDER.UPDATE',N'SESSION',N'تعديل طلب جلسة',N'Update session order',N'UPDATE',N'تعديل طلب مرتبط بجلسة الغسيل.',1,932),
(N'SESSION.ORDER.CANCEL',N'SESSION',N'إلغاء طلب جلسة',N'Cancel session order',N'CANCEL',N'إلغاء طلب مرتبط بجلسة الغسيل.',1,933),
(N'SESSION.MEDICATION.DISPENSE_FROM_STOCK',N'SESSION',N'صرف دواء جلسة من المخزون',N'Dispense session medication from stock',N'CREATE',N'صرف دواء أثناء الجلسة وربطه بحركة مخزون.',1,934),

(N'RADIOLOGY.EXAM_TYPE.VIEW',N'RADIOLOGY',N'عرض أنواع فحوصات الأشعة',N'View radiology exam types',N'VIEW',N'عرض أنواع فحوصات الأشعة.',0,2131),
(N'RADIOLOGY.EXAM_TYPE.MANAGE',N'RADIOLOGY',N'إدارة أنواع فحوصات الأشعة',N'Manage radiology exam types',N'MANAGE',N'إدارة أنواع وتصنيفات فحوصات الأشعة.',1,2132),
(N'RADIOLOGY.ORDER.UPDATE',N'RADIOLOGY',N'تعديل طلب أشعة',N'Update radiology order',N'UPDATE',N'تعديل طلب أشعة.',1,2133),
(N'RADIOLOGY.ORDER.CANCEL',N'RADIOLOGY',N'إلغاء طلب أشعة',N'Cancel radiology order',N'CANCEL',N'إلغاء طلب أشعة.',1,2134),
(N'RADIOLOGY.RESULT.UPDATE',N'RADIOLOGY',N'تعديل نتيجة أشعة',N'Update radiology result',N'UPDATE',N'تعديل تقرير أو نتيجة أشعة.',1,2135),
(N'RADIOLOGY.RESULT.VERIFY',N'RADIOLOGY',N'اعتماد نتيجة أشعة',N'Verify radiology result',N'APPROVE',N'اعتماد تقرير الأشعة.',1,2136),
(N'RADIOLOGY.RESULT.COMPARE',N'RADIOLOGY',N'مقارنة نتائج الأشعة السابقة',N'Compare radiology results',N'VIEW',N'عرض ومقارنة نتائج الأشعة السابقة للمريض.',0,2137),

(N'PHARMACY.MONTHLY_BAG.VIEW',N'PHARMACY',N'عرض شنط الدواء الشهرية',N'View monthly medication bags',N'VIEW',N'عرض شنط الدواء الشهرية للمرضى.',0,1370),
(N'PHARMACY.MONTHLY_BAG.CREATE',N'PHARMACY',N'إنشاء شنطة دواء شهرية',N'Create monthly medication bag',N'CREATE',N'إنشاء شنطة دواء شهرية للمريض.',1,1371),
(N'PHARMACY.MONTHLY_BAG.UPDATE',N'PHARMACY',N'تعديل شنطة دواء شهرية',N'Update monthly medication bag',N'UPDATE',N'تعديل محتويات شنطة الدواء الشهرية.',1,1372),
(N'PHARMACY.MONTHLY_BAG.APPROVE',N'PHARMACY',N'اعتماد شنطة الدواء الشهرية',N'Approve monthly medication bag',N'APPROVE',N'اعتماد شنطة الدواء من الطبيب.',1,1373),
(N'PHARMACY.MONTHLY_BAG.PREPARE',N'PHARMACY',N'تجهيز شنطة الدواء الشهرية',N'Prepare monthly medication bag',N'UPDATE',N'تجهيز محتويات الشنطة من المخزون.',1,1374),
(N'PHARMACY.MONTHLY_BAG.DISPENSE',N'PHARMACY',N'صرف شنطة الدواء الشهرية',N'Dispense monthly medication bag',N'CREATE',N'تسليم الشنطة للمريض أو المرافق.',1,1375),
(N'PHARMACY.MONTHLY_BAG.CANCEL',N'PHARMACY',N'إلغاء شنطة الدواء الشهرية',N'Cancel monthly medication bag',N'CANCEL',N'إلغاء شنطة دواء شهرية.',1,1376),
(N'PHARMACY.MONTHLY_BAG.PRINT',N'PHARMACY',N'طباعة ملصق شنطة الدواء',N'Print medication bag label',N'PRINT',N'طباعة ملصق أو إيصال شنطة الدواء.',1,1377);

INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
SELECT s.PermissionCode, s.PermissionNameAr, s.PermissionNameEn, s.ModuleCode, s.OperationType, s.DescriptionAr, s.RequiresAudit, s.SortOrder, 1
FROM #PermissionSeed s
WHERE NOT EXISTS (SELECT 1 FROM sec.Permissions p WHERE p.PermissionCode = s.PermissionCode);

UPDATE p
SET p.PermissionNameAr = s.PermissionNameAr,
    p.PermissionNameEn = s.PermissionNameEn,
    p.ModuleCode = s.ModuleCode,
    p.OperationType = s.OperationType,
    p.DescriptionAr = s.DescriptionAr,
    p.RequiresAudit = s.RequiresAudit,
    p.SortOrder = s.SortOrder,
    p.IsActive = 1
FROM sec.Permissions p
JOIN #PermissionSeed s ON s.PermissionCode = p.PermissionCode;
GO

IF OBJECT_ID('tempdb..#RolePermissionSeed') IS NOT NULL DROP TABLE #RolePermissionSeed;
CREATE TABLE #RolePermissionSeed (
    RoleCode NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL,
    PermissionCode NVARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL,
    PRIMARY KEY (RoleCode, PermissionCode)
);

INSERT INTO #RolePermissionSeed (RoleCode, PermissionCode)
SELECT N'ADMIN', PermissionCode
FROM sec.Permissions
WHERE PermissionCode LIKE N'SESSION.ORDER.%'
   OR PermissionCode = N'SESSION.MEDICATION.DISPENSE_FROM_STOCK'
   OR PermissionCode LIKE N'RADIOLOGY.%'
   OR PermissionCode LIKE N'PHARMACY.MONTHLY_BAG.%';

INSERT INTO #RolePermissionSeed (RoleCode, PermissionCode)
VALUES
(N'DOCTOR',N'SESSION.ORDER.VIEW'),(N'DOCTOR',N'SESSION.ORDER.CREATE'),(N'DOCTOR',N'SESSION.ORDER.UPDATE'),(N'DOCTOR',N'SESSION.ORDER.CANCEL'),
(N'DOCTOR',N'RADIOLOGY.EXAM_TYPE.VIEW'),(N'DOCTOR',N'RADIOLOGY.ORDER.VIEW'),(N'DOCTOR',N'RADIOLOGY.ORDER.CREATE'),(N'DOCTOR',N'RADIOLOGY.ORDER.UPDATE'),(N'DOCTOR',N'RADIOLOGY.ORDER.CANCEL'),(N'DOCTOR',N'RADIOLOGY.RESULT.VIEW'),(N'DOCTOR',N'RADIOLOGY.RESULT.COMPARE'),
(N'DOCTOR',N'PHARMACY.MONTHLY_BAG.VIEW'),(N'DOCTOR',N'PHARMACY.MONTHLY_BAG.CREATE'),(N'DOCTOR',N'PHARMACY.MONTHLY_BAG.UPDATE'),(N'DOCTOR',N'PHARMACY.MONTHLY_BAG.APPROVE'),(N'DOCTOR',N'PHARMACY.MONTHLY_BAG.PRINT'),

(N'NURSE',N'SESSION.ORDER.VIEW'),(N'NURSE',N'SESSION.ORDER.CREATE'),(N'NURSE',N'SESSION.ORDER.UPDATE'),(N'NURSE',N'SESSION.MEDICATION.DISPENSE_FROM_STOCK'),
(N'NURSE',N'RADIOLOGY.ORDER.VIEW'),(N'NURSE',N'RADIOLOGY.ORDER.CREATE'),(N'NURSE',N'RADIOLOGY.RESULT.VIEW'),(N'NURSE',N'PHARMACY.MONTHLY_BAG.VIEW'),

(N'LAB',N'SESSION.ORDER.VIEW'),
(N'PHARMACY',N'SESSION.ORDER.VIEW'),(N'PHARMACY',N'SESSION.MEDICATION.DISPENSE_FROM_STOCK'),
(N'PHARMACY',N'PHARMACY.MONTHLY_BAG.VIEW'),(N'PHARMACY',N'PHARMACY.MONTHLY_BAG.CREATE'),(N'PHARMACY',N'PHARMACY.MONTHLY_BAG.UPDATE'),(N'PHARMACY',N'PHARMACY.MONTHLY_BAG.PREPARE'),(N'PHARMACY',N'PHARMACY.MONTHLY_BAG.DISPENSE'),(N'PHARMACY',N'PHARMACY.MONTHLY_BAG.CANCEL'),(N'PHARMACY',N'PHARMACY.MONTHLY_BAG.PRINT'),

(N'MANAGEMENT',N'SESSION.ORDER.VIEW'),(N'MANAGEMENT',N'RADIOLOGY.ORDER.VIEW'),(N'MANAGEMENT',N'RADIOLOGY.RESULT.VIEW'),(N'MANAGEMENT',N'PHARMACY.MONTHLY_BAG.VIEW'),
(N'TECH_SUPPORT',N'SESSION.ORDER.VIEW'),(N'TECH_SUPPORT',N'RADIOLOGY.EXAM_TYPE.VIEW'),(N'TECH_SUPPORT',N'RADIOLOGY.EXAM_TYPE.MANAGE'),(N'TECH_SUPPORT',N'PHARMACY.MONTHLY_BAG.VIEW');

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM #RolePermissionSeed rp
JOIN sec.Roles r ON r.RoleCode = rp.RoleCode
JOIN sec.Permissions p ON p.PermissionCode = rp.PermissionCode
WHERE NOT EXISTS (
    SELECT 1
    FROM sec.RolePermissions existing
    WHERE existing.RoleID = r.RoleID
      AND existing.PermissionID = p.PermissionID
);
GO

PRINT N'Migration 005 completed: session orders, radiology, inventory session medications, and monthly medication bags.';
GO
