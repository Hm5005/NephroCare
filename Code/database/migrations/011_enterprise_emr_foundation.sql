USE NephroCareSys;
GO

/* 1) Patient final statuses required by the real nephrology workflow. */
IF NOT EXISTS (SELECT 1 FROM ref.PatientStatuses WHERE StatusCode = N'ON_TREATMENT')
    INSERT INTO ref.PatientStatuses (PatientStatusID, StatusCode, StatusNameAr, StatusNameEn, IsActive)
    VALUES (5, N'ON_TREATMENT', N'مستمر بالعلاج', N'On Treatment', 1);

IF NOT EXISTS (SELECT 1 FROM ref.PatientStatuses WHERE StatusCode = N'REGULAR')
    INSERT INTO ref.PatientStatuses (PatientStatusID, StatusCode, StatusNameAr, StatusNameEn, IsActive)
    VALUES (6, N'REGULAR', N'منتظم في الجلسات', N'Regular', 1);

IF NOT EXISTS (SELECT 1 FROM ref.PatientStatuses WHERE StatusCode = N'TEMP_STOPPED')
    INSERT INTO ref.PatientStatuses (PatientStatusID, StatusCode, StatusNameAr, StatusNameEn, IsActive)
    VALUES (7, N'TEMP_STOPPED', N'متوقف مؤقتا', N'Temporarily Stopped', 1);

IF NOT EXISTS (SELECT 1 FROM ref.PatientStatuses WHERE StatusCode = N'ABSENT')
    INSERT INTO ref.PatientStatuses (PatientStatusID, StatusCode, StatusNameAr, StatusNameEn, IsActive)
    VALUES (8, N'ABSENT', N'متغيب', N'Absent', 1);

IF NOT EXISTS (SELECT 1 FROM ref.PatientStatuses WHERE StatusCode = N'IMPROVED')
    INSERT INTO ref.PatientStatuses (PatientStatusID, StatusCode, StatusNameAr, StatusNameEn, IsActive)
    VALUES (9, N'IMPROVED', N'انتهى العلاج بتحسن', N'Improved', 1);

IF NOT EXISTS (SELECT 1 FROM ref.PatientStatuses WHERE StatusCode = N'TRANSPLANTED')
    INSERT INTO ref.PatientStatuses (PatientStatusID, StatusCode, StatusNameAr, StatusNameEn, IsActive)
    VALUES (10, N'TRANSPLANTED', N'زراعة كلى', N'Kidney Transplant', 1);

IF NOT EXISTS (SELECT 1 FROM ref.PatientStatuses WHERE StatusCode = N'HOSPITAL_REFERRAL')
    INSERT INTO ref.PatientStatuses (PatientStatusID, StatusCode, StatusNameAr, StatusNameEn, IsActive)
    VALUES (11, N'HOSPITAL_REFERRAL', N'تحويل لمستشفى آخر', N'Hospital Referral', 1);
GO

UPDATE ref.PatientStatuses SET StatusNameAr = N'نشط' WHERE StatusCode = N'ACTIVE';
UPDATE ref.PatientStatuses SET StatusNameAr = N'غير نشط' WHERE StatusCode = N'INACTIVE';
UPDATE ref.PatientStatuses SET StatusNameAr = N'انتقال إلى مركز غسيل آخر' WHERE StatusCode = N'TRANSFERRED';
UPDATE ref.PatientStatuses SET StatusNameAr = N'وفاة' WHERE StatusCode = N'DECEASED';
GO

/* 2) Full historical tracking for doctor assignment and patient final state decisions. */
IF OBJECT_ID(N'core.PatientStatusHistory', N'U') IS NULL
BEGIN
    CREATE TABLE core.PatientStatusHistory (
        PatientStatusHistoryID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientStatusHistory PRIMARY KEY,
        PatientID INT NOT NULL,
        OldStatusID TINYINT NULL,
        NewStatusID TINYINT NOT NULL,
        StatusChangedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientStatusHistory_ChangedAt DEFAULT(SYSDATETIME()),
        EffectiveDate DATE NULL,
        ReasonText NVARCHAR(1000) NULL,
        ResponsibleDoctorID INT NULL,
        DecisionNotes NVARCHAR(2000) NULL,
        CreatedByUserID INT NULL,
        CONSTRAINT FK_PatientStatusHistory_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientStatusHistory_OldStatus FOREIGN KEY (OldStatusID) REFERENCES ref.PatientStatuses(PatientStatusID),
        CONSTRAINT FK_PatientStatusHistory_NewStatus FOREIGN KEY (NewStatusID) REFERENCES ref.PatientStatuses(PatientStatusID),
        CONSTRAINT FK_PatientStatusHistory_Doctor FOREIGN KEY (ResponsibleDoctorID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_PatientStatusHistory_User FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'core.PatientOutcomeEvents', N'U') IS NULL
BEGIN
    CREATE TABLE core.PatientOutcomeEvents (
        PatientOutcomeEventID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientOutcomeEvents PRIMARY KEY,
        PatientID INT NOT NULL,
        OutcomeType NVARCHAR(50) NOT NULL,
        OutcomeDate DATETIME2(0) NOT NULL,
        OutcomePlace NVARCHAR(250) NULL,
        CauseText NVARCHAR(1000) NULL,
        DestinationCenterName NVARCHAR(250) NULL,
        DestinationHospitalName NVARCHAR(250) NULL,
        LastDialysisSessionID BIGINT NULL,
        ResponsibleDoctorID INT NULL,
        LastComplications NVARCHAR(2000) NULL,
        AdministrativeNotes NVARCHAR(2000) NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientOutcomeEvents_CreatedAt DEFAULT(SYSDATETIME()),
        CreatedByUserID INT NULL,
        CONSTRAINT FK_PatientOutcomeEvents_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientOutcomeEvents_LastSession FOREIGN KEY (LastDialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_PatientOutcomeEvents_Doctor FOREIGN KEY (ResponsibleDoctorID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_PatientOutcomeEvents_User FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientStatusHistory_Patient' AND object_id = OBJECT_ID(N'core.PatientStatusHistory'))
    CREATE INDEX IX_PatientStatusHistory_Patient ON core.PatientStatusHistory(PatientID, StatusChangedAt DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientOutcomeEvents_Patient' AND object_id = OBJECT_ID(N'core.PatientOutcomeEvents'))
    CREATE INDEX IX_PatientOutcomeEvents_Patient ON core.PatientOutcomeEvents(PatientID, OutcomeDate DESC);
GO

/* 3) Composite / profile-based lab tests. */
IF COL_LENGTH('ref.LabTests', 'IsComposite') IS NULL
    ALTER TABLE ref.LabTests ADD IsComposite BIT NOT NULL CONSTRAINT DF_LabTests_IsComposite DEFAULT(0);
GO

IF COL_LENGTH('ref.LabTests', 'AllowAttachments') IS NULL
    ALTER TABLE ref.LabTests ADD AllowAttachments BIT NOT NULL CONSTRAINT DF_LabTests_AllowAttachments DEFAULT(0);
GO

IF OBJECT_ID(N'ref.LabTestComponents', N'U') IS NULL
BEGIN
    CREATE TABLE ref.LabTestComponents (
        LabTestComponentID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LabTestComponents PRIMARY KEY,
        ParentLabTestID INT NOT NULL,
        ComponentCode NVARCHAR(80) NOT NULL,
        ComponentNameAr NVARCHAR(150) NOT NULL,
        ComponentNameEn NVARCHAR(150) NULL,
        DataType NVARCHAR(30) NOT NULL CONSTRAINT DF_LabTestComponents_DataType DEFAULT(N'TEXT'),
        UnitID INT NULL,
        NormalLow DECIMAL(18,4) NULL,
        NormalHigh DECIMAL(18,4) NULL,
        CriticalLow DECIMAL(18,4) NULL,
        CriticalHigh DECIMAL(18,4) NULL,
        OptionsText NVARCHAR(1000) NULL,
        SortOrder INT NOT NULL CONSTRAINT DF_LabTestComponents_Sort DEFAULT(0),
        IsRequired BIT NOT NULL CONSTRAINT DF_LabTestComponents_Required DEFAULT(0),
        IsActive BIT NOT NULL CONSTRAINT DF_LabTestComponents_Active DEFAULT(1),
        CONSTRAINT FK_LabTestComponents_Parent FOREIGN KEY (ParentLabTestID) REFERENCES ref.LabTests(LabTestID),
        CONSTRAINT FK_LabTestComponents_Unit FOREIGN KEY (UnitID) REFERENCES ref.UnitsOfMeasure(UnitID),
        CONSTRAINT UQ_LabTestComponents_Code UNIQUE (ParentLabTestID, ComponentCode)
    );
END
GO

IF OBJECT_ID(N'lab.LabResultComponents', N'U') IS NULL
BEGIN
    CREATE TABLE lab.LabResultComponents (
        LabResultComponentID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LabResultComponents PRIMARY KEY,
        LabResultID BIGINT NOT NULL,
        LabOrderTestID BIGINT NULL,
        LabTestComponentID INT NOT NULL,
        NumericValue DECIMAL(18,4) NULL,
        TextValue NVARCHAR(1000) NULL,
        IsCritical BIT NOT NULL CONSTRAINT DF_LabResultComponents_IsCritical DEFAULT(0),
        IsAbnormal BIT NOT NULL CONSTRAINT DF_LabResultComponents_IsAbnormal DEFAULT(0),
        Notes NVARCHAR(1000) NULL,
        EnteredAt DATETIME2(0) NOT NULL CONSTRAINT DF_LabResultComponents_EnteredAt DEFAULT(SYSDATETIME()),
        EnteredByUserID INT NULL,
        CONSTRAINT FK_LabResultComponents_Result FOREIGN KEY (LabResultID) REFERENCES lab.LabResults(LabResultID),
        CONSTRAINT FK_LabResultComponents_OrderTest FOREIGN KEY (LabOrderTestID) REFERENCES lab.LabOrderTests(LabOrderTestID),
        CONSTRAINT FK_LabResultComponents_Component FOREIGN KEY (LabTestComponentID) REFERENCES ref.LabTestComponents(LabTestComponentID),
        CONSTRAINT FK_LabResultComponents_User FOREIGN KEY (EnteredByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'lab.LabResultAttachments', N'U') IS NULL
BEGIN
    CREATE TABLE lab.LabResultAttachments (
        LabResultAttachmentID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LabResultAttachments PRIMARY KEY,
        LabResultID BIGINT NOT NULL,
        FileName NVARCHAR(255) NOT NULL,
        FilePath NVARCHAR(1000) NOT NULL,
        ContentType NVARCHAR(100) NULL,
        FileSizeBytes BIGINT NULL,
        AttachmentNotes NVARCHAR(1000) NULL,
        UploadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_LabResultAttachments_UploadedAt DEFAULT(SYSDATETIME()),
        UploadedByUserID INT NULL,
        CONSTRAINT FK_LabResultAttachments_Result FOREIGN KEY (LabResultID) REFERENCES lab.LabResults(LabResultID),
        CONSTRAINT FK_LabResultAttachments_User FOREIGN KEY (UploadedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* 4) Seed composite test profiles. */
DECLARE @UrineES INT, @Culture INT, @ABG INT;

IF NOT EXISTS (SELECT 1 FROM ref.LabTests WHERE TestCode = N'URINE_ES')
    INSERT INTO ref.LabTests (LabTestCategoryID, TestCode, TestNameAr, TestNameEn, IsNumeric, SortOrder, IsActive, IsComposite, AllowAttachments)
    VALUES ((SELECT TOP 1 LabTestCategoryID FROM ref.LabTestCategories WHERE CategoryCode = N'INFECTION'), N'URINE_ES', N'Urine E/S', N'Urine E/S', 0, 300, 1, 1, 1);

IF NOT EXISTS (SELECT 1 FROM ref.LabTests WHERE TestCode = N'CULTURE_SENSITIVITY')
    INSERT INTO ref.LabTests (LabTestCategoryID, TestCode, TestNameAr, TestNameEn, IsNumeric, SortOrder, IsActive, IsComposite, AllowAttachments)
    VALUES ((SELECT TOP 1 LabTestCategoryID FROM ref.LabTestCategories WHERE CategoryCode = N'INFECTION'), N'CULTURE_SENSITIVITY', N'Culture & Sensitivity', N'Culture & Sensitivity', 0, 310, 1, 1, 1);

IF NOT EXISTS (SELECT 1 FROM ref.LabTests WHERE TestCode = N'ABG')
    INSERT INTO ref.LabTests (LabTestCategoryID, TestCode, TestNameAr, TestNameEn, IsNumeric, SortOrder, IsActive, IsComposite, AllowAttachments)
    VALUES ((SELECT TOP 1 LabTestCategoryID FROM ref.LabTestCategories WHERE CategoryCode = N'ELECTROLYTES'), N'ABG', N'ABG', N'Arterial Blood Gas', 0, 320, 1, 1, 0);

SELECT @UrineES = LabTestID FROM ref.LabTests WHERE TestCode = N'URINE_ES';
SELECT @Culture = LabTestID FROM ref.LabTests WHERE TestCode = N'CULTURE_SENSITIVITY';
SELECT @ABG = LabTestID FROM ref.LabTests WHERE TestCode = N'ABG';

IF NOT EXISTS (SELECT 1 FROM ref.LabTestComponents WHERE ParentLabTestID = @UrineES)
BEGIN
    INSERT INTO ref.LabTestComponents (ParentLabTestID, ComponentCode, ComponentNameAr, DataType, SortOrder) VALUES
    (@UrineES,N'COLOR',N'اللون',N'TEXT',1),(@UrineES,N'APPEARANCE',N'المظهر',N'TEXT',2),
    (@UrineES,N'PH',N'PH',N'NUMERIC',3),(@UrineES,N'PROTEIN',N'البروتين',N'TEXT',4),
    (@UrineES,N'SUGAR',N'السكر',N'TEXT',5),(@UrineES,N'RBC',N'RBC',N'TEXT',6),
    (@UrineES,N'WBC',N'WBC',N'TEXT',7),(@UrineES,N'CASTS',N'Casts',N'TEXT',8),
    (@UrineES,N'CRYSTALS',N'Crystals',N'TEXT',9),(@UrineES,N'ORGANISM',N'Organism',N'TEXT',10),
    (@UrineES,N'CULTURE_RESULT',N'Culture Result',N'TEXT',11),(@UrineES,N'SENSITIVITY',N'Sensitivity',N'TEXT',12);
END

IF NOT EXISTS (SELECT 1 FROM ref.LabTestComponents WHERE ParentLabTestID = @Culture)
BEGIN
    INSERT INTO ref.LabTestComponents (ParentLabTestID, ComponentCode, ComponentNameAr, DataType, SortOrder) VALUES
    (@Culture,N'SPECIMEN',N'العينة',N'TEXT',1),(@Culture,N'ORGANISM',N'الكائن',N'TEXT',2),
    (@Culture,N'COLONY_COUNT',N'عدد المستعمرات',N'TEXT',3),(@Culture,N'SENSITIVITY',N'الحساسية',N'TEXT',4),
    (@Culture,N'RESISTANCE',N'المقاومة',N'TEXT',5),(@Culture,N'REMARKS',N'ملاحظات',N'TEXT',6);
END

IF NOT EXISTS (SELECT 1 FROM ref.LabTestComponents WHERE ParentLabTestID = @ABG)
BEGIN
    INSERT INTO ref.LabTestComponents (ParentLabTestID, ComponentCode, ComponentNameAr, DataType, SortOrder) VALUES
    (@ABG,N'PH',N'pH',N'NUMERIC',1),(@ABG,N'PCO2',N'PCO2',N'NUMERIC',2),
    (@ABG,N'PO2',N'PO2',N'NUMERIC',3),(@ABG,N'HCO3',N'HCO3',N'NUMERIC',4),
    (@ABG,N'BE',N'Base Excess',N'NUMERIC',5),(@ABG,N'SAO2',N'SaO2',N'NUMERIC',6);
END
GO
