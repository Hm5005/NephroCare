/*
  NephroCareSys Migration 004
  Lab session sample workflow:
  - Link lab orders/results to dialysis sessions.
  - Track patient samples from collection to lab receipt/rejection.
  - Add permissions for every new lab operation.
  Target DBMS: SQL Server 2014
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ============================================================
   1) Reference tables for sample workflow
   ============================================================ */

IF OBJECT_ID(N'ref.SampleTypes', N'U') IS NULL
BEGIN
    CREATE TABLE ref.SampleTypes (
        SampleTypeID TINYINT NOT NULL CONSTRAINT PK_SampleTypes PRIMARY KEY,
        SampleTypeCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_SampleTypes_Code UNIQUE,
        SampleTypeNameAr NVARCHAR(100) NOT NULL,
        SampleTypeNameEn NVARCHAR(100) NULL,
        DefaultTubeColorAr NVARCHAR(100) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_SampleTypes_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.SampleTypes)
INSERT INTO ref.SampleTypes (SampleTypeID, SampleTypeCode, SampleTypeNameAr, SampleTypeNameEn, DefaultTubeColorAr)
VALUES
(1, N'BLOOD_SERUM', N'دم - مصل', N'Blood Serum', N'أصفر'),
(2, N'BLOOD_EDTA', N'دم - EDTA', N'Blood EDTA', N'بنفسجي'),
(3, N'BLOOD_CITRATE', N'دم - سترات', N'Blood Citrate', N'أزرق'),
(4, N'PLASMA', N'بلازما', N'Plasma', NULL),
(5, N'URINE', N'بول', N'Urine', NULL),
(6, N'SWAB', N'مسحة', N'Swab', NULL),
(7, N'OTHER', N'أخرى', N'Other', NULL);
GO

IF OBJECT_ID(N'ref.LabSampleStatuses', N'U') IS NULL
BEGIN
    CREATE TABLE ref.LabSampleStatuses (
        SampleStatusID TINYINT NOT NULL CONSTRAINT PK_LabSampleStatuses PRIMARY KEY,
        StatusCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_LabSampleStatuses_Code UNIQUE,
        StatusNameAr NVARCHAR(100) NOT NULL,
        StatusNameEn NVARCHAR(100) NULL,
        IsFinal BIT NOT NULL CONSTRAINT DF_LabSampleStatuses_IsFinal DEFAULT(0),
        SortOrder INT NOT NULL CONSTRAINT DF_LabSampleStatuses_Sort DEFAULT(0)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.LabSampleStatuses)
INSERT INTO ref.LabSampleStatuses (SampleStatusID, StatusCode, StatusNameAr, StatusNameEn, IsFinal, SortOrder)
VALUES
(1, N'REQUESTED', N'مطلوبة', N'Requested', 0, 1),
(2, N'COLLECTED', N'تم أخذ العينة', N'Collected', 0, 2),
(3, N'SENT_TO_LAB', N'مرسلة للمعمل', N'Sent to Lab', 0, 3),
(4, N'RECEIVED_BY_LAB', N'استلمها المعمل', N'Received by Lab', 0, 4),
(5, N'REJECTED', N'مرفوضة', N'Rejected', 1, 5),
(6, N'RESULTED', N'تم إدخال النتائج', N'Resulted', 1, 6),
(7, N'CANCELLED', N'ملغاة', N'Cancelled', 1, 7);
GO

/* ============================================================
   2) Extend existing lab orders/results
   ============================================================ */

IF COL_LENGTH('lab.LabOrders', 'DialysisSessionID') IS NULL
    ALTER TABLE lab.LabOrders ADD DialysisSessionID BIGINT NULL;
GO
IF COL_LENGTH('lab.LabOrders', 'OrderSource') IS NULL
    ALTER TABLE lab.LabOrders ADD OrderSource NVARCHAR(50) NOT NULL CONSTRAINT DF_LabOrders_OrderSource DEFAULT(N'GENERAL');
GO
IF COL_LENGTH('lab.LabOrders', 'PriorityCode') IS NULL
    ALTER TABLE lab.LabOrders ADD PriorityCode NVARCHAR(30) NOT NULL CONSTRAINT DF_LabOrders_Priority DEFAULT(N'ROUTINE');
GO
IF COL_LENGTH('lab.LabOrders', 'PatientMedicalRecordNoSnapshot') IS NULL
    ALTER TABLE lab.LabOrders ADD PatientMedicalRecordNoSnapshot NVARCHAR(50) NULL;
GO
IF COL_LENGTH('lab.LabOrders', 'PatientNameSnapshot') IS NULL
    ALTER TABLE lab.LabOrders ADD PatientNameSnapshot NVARCHAR(250) NULL;
GO
IF COL_LENGTH('lab.LabOrders', 'RequestedByUserID') IS NULL
    ALTER TABLE lab.LabOrders ADD RequestedByUserID INT NULL;
GO
IF COL_LENGTH('lab.LabOrders', 'SentToLabAt') IS NULL
    ALTER TABLE lab.LabOrders ADD SentToLabAt DATETIME2(0) NULL;
GO
IF COL_LENGTH('lab.LabOrders', 'ReceivedByLabAt') IS NULL
    ALTER TABLE lab.LabOrders ADD ReceivedByLabAt DATETIME2(0) NULL;
GO
IF COL_LENGTH('lab.LabOrders', 'CancelledAt') IS NULL
    ALTER TABLE lab.LabOrders ADD CancelledAt DATETIME2(0) NULL;
GO
IF COL_LENGTH('lab.LabOrders', 'CancelReason') IS NULL
    ALTER TABLE lab.LabOrders ADD CancelReason NVARCHAR(500) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabOrders_DialysisSession')
    ALTER TABLE lab.LabOrders ADD CONSTRAINT FK_LabOrders_DialysisSession FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabOrders_RequestedByUser')
    ALTER TABLE lab.LabOrders ADD CONSTRAINT FK_LabOrders_RequestedByUser FOREIGN KEY (RequestedByUserID) REFERENCES sec.Users(UserID);
GO

/* ============================================================
   3) Lab samples and sample-test mapping
   ============================================================ */

IF OBJECT_ID(N'lab.LabSamples', N'U') IS NULL
BEGIN
    CREATE TABLE lab.LabSamples (
        LabSampleID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LabSamples PRIMARY KEY,
        LabOrderID BIGINT NOT NULL,
        DialysisSessionID BIGINT NULL,
        PatientID INT NOT NULL,
        SampleNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_LabSamples_SampleNo UNIQUE,
        SampleBarcode NVARCHAR(100) NULL,
        SampleTypeID TINYINT NOT NULL,
        SampleStatusID TINYINT NOT NULL CONSTRAINT DF_LabSamples_Status DEFAULT(1),
        CollectedAt DATETIME2(0) NULL,
        CollectedByUserID INT NULL,
        SentToLabAt DATETIME2(0) NULL,
        SentByUserID INT NULL,
        ReceivedAt DATETIME2(0) NULL,
        ReceivedByUserID INT NULL,
        RejectedAt DATETIME2(0) NULL,
        RejectedByUserID INT NULL,
        RejectionReason NVARCHAR(500) NULL,
        Notes NVARCHAR(1000) NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_LabSamples_CreatedAt DEFAULT(SYSDATETIME()),
        CreatedByUserID INT NULL,
        CONSTRAINT FK_LabSamples_Order FOREIGN KEY (LabOrderID) REFERENCES lab.LabOrders(LabOrderID),
        CONSTRAINT FK_LabSamples_Session FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_LabSamples_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_LabSamples_SampleType FOREIGN KEY (SampleTypeID) REFERENCES ref.SampleTypes(SampleTypeID),
        CONSTRAINT FK_LabSamples_Status FOREIGN KEY (SampleStatusID) REFERENCES ref.LabSampleStatuses(SampleStatusID),
        CONSTRAINT FK_LabSamples_CollectedByUser FOREIGN KEY (CollectedByUserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_LabSamples_SentByUser FOREIGN KEY (SentByUserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_LabSamples_ReceivedByUser FOREIGN KEY (ReceivedByUserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_LabSamples_RejectedByUser FOREIGN KEY (RejectedByUserID) REFERENCES sec.Users(UserID),
        CONSTRAINT FK_LabSamples_CreatedByUser FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF COL_LENGTH('lab.LabOrderTests', 'SampleTypeID') IS NULL
    ALTER TABLE lab.LabOrderTests ADD SampleTypeID TINYINT NULL;
GO
IF COL_LENGTH('lab.LabOrderTests', 'LabSampleID') IS NULL
    ALTER TABLE lab.LabOrderTests ADD LabSampleID BIGINT NULL;
GO
IF COL_LENGTH('lab.LabOrderTests', 'TestStatus') IS NULL
    ALTER TABLE lab.LabOrderTests ADD TestStatus NVARCHAR(50) NOT NULL CONSTRAINT DF_LabOrderTests_Status DEFAULT(N'ORDERED');
GO
IF COL_LENGTH('lab.LabOrderTests', 'SortOrder') IS NULL
    ALTER TABLE lab.LabOrderTests ADD SortOrder INT NOT NULL CONSTRAINT DF_LabOrderTests_Sort DEFAULT(0);
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabOrderTests_SampleType')
    ALTER TABLE lab.LabOrderTests ADD CONSTRAINT FK_LabOrderTests_SampleType FOREIGN KEY (SampleTypeID) REFERENCES ref.SampleTypes(SampleTypeID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabOrderTests_Sample')
    ALTER TABLE lab.LabOrderTests ADD CONSTRAINT FK_LabOrderTests_Sample FOREIGN KEY (LabSampleID) REFERENCES lab.LabSamples(LabSampleID);
GO

IF COL_LENGTH('lab.LabResults', 'DialysisSessionID') IS NULL
    ALTER TABLE lab.LabResults ADD DialysisSessionID BIGINT NULL;
GO
IF COL_LENGTH('lab.LabResults', 'LabSampleID') IS NULL
    ALTER TABLE lab.LabResults ADD LabSampleID BIGINT NULL;
GO
IF COL_LENGTH('lab.LabResults', 'LabOrderTestID') IS NULL
    ALTER TABLE lab.LabResults ADD LabOrderTestID BIGINT NULL;
GO
IF COL_LENGTH('lab.LabResults', 'ResultStatus') IS NULL
    ALTER TABLE lab.LabResults ADD ResultStatus NVARCHAR(50) NOT NULL CONSTRAINT DF_LabResults_ResultStatus DEFAULT(N'DRAFT');
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabResults_DialysisSession')
    ALTER TABLE lab.LabResults ADD CONSTRAINT FK_LabResults_DialysisSession FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabResults_Sample')
    ALTER TABLE lab.LabResults ADD CONSTRAINT FK_LabResults_Sample FOREIGN KEY (LabSampleID) REFERENCES lab.LabSamples(LabSampleID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_LabResults_OrderTest')
    ALTER TABLE lab.LabResults ADD CONSTRAINT FK_LabResults_OrderTest FOREIGN KEY (LabOrderTestID) REFERENCES lab.LabOrderTests(LabOrderTestID);
GO

/* ============================================================
   4) Indexes and clinical comparison view
   ============================================================ */

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_LabOrders_Session' AND object_id = OBJECT_ID(N'lab.LabOrders'))
    CREATE INDEX IX_LabOrders_Session ON lab.LabOrders(DialysisSessionID, OrderedAt DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_LabSamples_Order_Status' AND object_id = OBJECT_ID(N'lab.LabSamples'))
    CREATE INDEX IX_LabSamples_Order_Status ON lab.LabSamples(LabOrderID, SampleStatusID);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_LabSamples_Patient_Status' AND object_id = OBJECT_ID(N'lab.LabSamples'))
    CREATE INDEX IX_LabSamples_Patient_Status ON lab.LabSamples(PatientID, SampleStatusID, CreatedAt DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_LabResults_Session_Test' AND object_id = OBJECT_ID(N'lab.LabResults'))
    CREATE INDEX IX_LabResults_Session_Test ON lab.LabResults(DialysisSessionID, LabTestID, ResultDate DESC);
GO

IF OBJECT_ID(N'lab.vwPatientLabTimeline', N'V') IS NULL
BEGIN
    EXEC(N'
    CREATE VIEW lab.vwPatientLabTimeline
    AS
    SELECT
        r.LabResultID,
        r.PatientID,
        p.MedicalRecordNo,
        p.FullNameAr AS PatientName,
        r.DialysisSessionID,
        ds.SessionNo,
        ds.SessionDate,
        r.LabOrderID,
        o.LabOrderNo,
        r.LabSampleID,
        s.SampleNo,
        lt.LabTestID,
        lt.TestCode,
        lt.TestNameAr,
        c.CategoryCode,
        c.CategoryNameAr,
        r.ResultDate,
        r.NumericValue,
        r.TextValue,
        u.UnitCode,
        r.IsCritical,
        r.IsAbnormal,
        r.ResultStatus,
        r.InterpretationText,
        r.RecommendationText,
        r.EnteredAt,
        r.VerifiedAt
    FROM lab.LabResults r
    INNER JOIN core.Patients p ON p.PatientID = r.PatientID
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    INNER JOIN ref.LabTestCategories c ON c.LabTestCategoryID = lt.LabTestCategoryID
    LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = r.ResultUnitID
    LEFT JOIN lab.LabOrders o ON o.LabOrderID = r.LabOrderID
    LEFT JOIN lab.LabSamples s ON s.LabSampleID = r.LabSampleID
    LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = r.DialysisSessionID;
    ');
END
GO

/* ============================================================
   5) Permissions for new lab operations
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
(N'LAB.SAMPLE.VIEW',N'LAB',N'عرض عينات التحاليل',N'View lab samples',N'VIEW',N'عرض عينات التحاليل المرتبطة بالمريض أو الجلسة.',0,1091),
(N'LAB.SAMPLE.CREATE',N'LAB',N'إنشاء عينة تحليل',N'Create lab sample',N'CREATE',N'إنشاء عينة تحليل مرتبطة بطلب التحليل والجلسة.',1,1092),
(N'LAB.SAMPLE.COLLECT',N'LAB',N'تسجيل أخذ العينة',N'Collect sample',N'UPDATE',N'تسجيل وقت أخذ العينة ومن أخذها.',1,1093),
(N'LAB.SAMPLE.SEND',N'LAB',N'إرسال العينة للمعمل',N'Send sample to lab',N'UPDATE',N'تسجيل إرسال العينة إلى المعمل.',1,1094),
(N'LAB.SAMPLE.RECEIVE',N'LAB',N'استلام العينة في المعمل',N'Receive sample in lab',N'UPDATE',N'تسجيل استلام العينة داخل المعمل.',1,1095),
(N'LAB.SAMPLE.REJECT',N'LAB',N'رفض العينة',N'Reject sample',N'UPDATE',N'رفض العينة مع سبب الرفض.',1,1096),
(N'LAB.SAMPLE.PRINT_BARCODE',N'LAB',N'طباعة باركود العينة',N'Print sample barcode',N'PRINT',N'طباعة باركود العينة.',1,1097),
(N'LAB.RESULT.COMPARE',N'LAB',N'مقارنة نتائج التحاليل السابقة',N'Compare lab results',N'VIEW',N'مقارنة نتائج التحاليل الحالية مع السابقة للمريض.',0,1098);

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
SELECT N'ADMIN', PermissionCode FROM sec.Permissions WHERE PermissionCode LIKE N'LAB.SAMPLE.%' OR PermissionCode = N'LAB.RESULT.COMPARE';

INSERT INTO #RolePermissionSeed (RoleCode, PermissionCode)
VALUES
(N'DOCTOR',N'LAB.SAMPLE.VIEW'),(N'DOCTOR',N'LAB.RESULT.COMPARE'),
(N'NURSE',N'LAB.SAMPLE.VIEW'),(N'NURSE',N'LAB.SAMPLE.CREATE'),(N'NURSE',N'LAB.SAMPLE.COLLECT'),(N'NURSE',N'LAB.SAMPLE.SEND'),(N'NURSE',N'LAB.SAMPLE.PRINT_BARCODE'),
(N'LAB',N'LAB.SAMPLE.VIEW'),(N'LAB',N'LAB.SAMPLE.CREATE'),(N'LAB',N'LAB.SAMPLE.COLLECT'),(N'LAB',N'LAB.SAMPLE.SEND'),(N'LAB',N'LAB.SAMPLE.RECEIVE'),(N'LAB',N'LAB.SAMPLE.REJECT'),(N'LAB',N'LAB.SAMPLE.PRINT_BARCODE'),(N'LAB',N'LAB.RESULT.COMPARE'),
(N'INFECTION_CONTROL',N'LAB.SAMPLE.VIEW'),(N'INFECTION_CONTROL',N'LAB.RESULT.COMPARE'),
(N'MANAGEMENT',N'LAB.SAMPLE.VIEW'),(N'MANAGEMENT',N'LAB.RESULT.COMPARE'),
(N'TECH_SUPPORT',N'LAB.SAMPLE.VIEW');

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

PRINT N'Migration 004 completed: lab session sample workflow created.';
GO
