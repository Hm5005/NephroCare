/*
  NephroCareSys Migration 006
  Coverage for technical offer gaps:
  - Patient visits, interventions, surgeries, doctor assignments.
  - Physician specialties, qualifications, working hours.
  - Session attendance/absence and smart-card verification.
  - Suppliers, purchase receipts, inventory procurement.
  - Digital archive document types and legal consents.
  - External referrals/integration facilities.
  - Backup job/run tracking.
  Target DBMS: SQL Server 2014
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'admin') EXEC(N'CREATE SCHEMA admin');
GO

/* ============================================================
   1) Reference tables
   ============================================================ */

IF OBJECT_ID(N'ref.GeographicRegions', N'U') IS NULL
BEGIN
    CREATE TABLE ref.GeographicRegions (
        GeographicRegionID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_GeographicRegions PRIMARY KEY,
        RegionCode NVARCHAR(50) NULL,
        RegionNameAr NVARCHAR(150) NOT NULL,
        RegionNameEn NVARCHAR(150) NULL,
        ParentRegionID INT NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_GeographicRegions_IsActive DEFAULT(1),
        CONSTRAINT FK_GeographicRegions_Parent FOREIGN KEY (ParentRegionID) REFERENCES ref.GeographicRegions(GeographicRegionID)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_GeographicRegions_Code_NotNull' AND object_id = OBJECT_ID(N'ref.GeographicRegions'))
    CREATE UNIQUE INDEX UX_GeographicRegions_Code_NotNull ON ref.GeographicRegions(RegionCode) WHERE RegionCode IS NOT NULL;
GO

IF OBJECT_ID(N'ref.DocumentTypes', N'U') IS NULL
BEGIN
    CREATE TABLE ref.DocumentTypes (
        DocumentTypeID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DocumentTypes PRIMARY KEY,
        DocumentTypeCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_DocumentTypes_Code UNIQUE,
        DocumentTypeNameAr NVARCHAR(150) NOT NULL,
        DocumentTypeNameEn NVARCHAR(150) NULL,
        IsMedical BIT NOT NULL CONSTRAINT DF_DocumentTypes_IsMedical DEFAULT(0),
        IsLegal BIT NOT NULL CONSTRAINT DF_DocumentTypes_IsLegal DEFAULT(0),
        IsActive BIT NOT NULL CONSTRAINT DF_DocumentTypes_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.DocumentTypes)
INSERT INTO ref.DocumentTypes (DocumentTypeCode, DocumentTypeNameAr, DocumentTypeNameEn, IsMedical, IsLegal)
VALUES
(N'MEDICAL_REPORT', N'تقرير طبي', N'Medical Report', 1, 0),
(N'LAB_REPORT', N'تقرير معمل', N'Lab Report', 1, 0),
(N'RADIOLOGY_REPORT', N'تقرير أشعة', N'Radiology Report', 1, 0),
(N'CONSENT', N'موافقة قانونية', N'Consent', 0, 1),
(N'IDENTITY', N'إثبات هوية', N'Identity Document', 0, 1),
(N'REFERRAL', N'تحويل طبي', N'Referral', 1, 0),
(N'OTHER', N'أخرى', N'Other', 0, 0);
GO

IF OBJECT_ID(N'ref.PatientAttendanceStatuses', N'U') IS NULL
BEGIN
    CREATE TABLE ref.PatientAttendanceStatuses (
        AttendanceStatusID TINYINT NOT NULL CONSTRAINT PK_PatientAttendanceStatuses PRIMARY KEY,
        StatusCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_PatientAttendanceStatuses_Code UNIQUE,
        StatusNameAr NVARCHAR(100) NOT NULL,
        StatusNameEn NVARCHAR(100) NULL,
        CountsAsPresent BIT NOT NULL CONSTRAINT DF_PatientAttendanceStatuses_Present DEFAULT(0),
        CountsAsAbsent BIT NOT NULL CONSTRAINT DF_PatientAttendanceStatuses_Absent DEFAULT(0),
        SortOrder INT NOT NULL CONSTRAINT DF_PatientAttendanceStatuses_Sort DEFAULT(0)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.PatientAttendanceStatuses)
INSERT INTO ref.PatientAttendanceStatuses (AttendanceStatusID, StatusCode, StatusNameAr, StatusNameEn, CountsAsPresent, CountsAsAbsent, SortOrder)
VALUES
(1, N'SCHEDULED', N'مجدول', N'Scheduled', 0, 0, 1),
(2, N'CHECKED_IN', N'حضر', N'Checked In', 1, 0, 2),
(3, N'COMPLETED', N'حضر وأكمل الجلسة', N'Completed', 1, 0, 3),
(4, N'ABSENT_EXCUSED', N'غياب بعذر', N'Absent Excused', 0, 1, 4),
(5, N'ABSENT_UNEXCUSED', N'غياب بدون عذر', N'Absent Unexcused', 0, 1, 5),
(6, N'CANCELLED_BY_CENTER', N'ملغاة من المركز', N'Cancelled by Center', 0, 0, 6),
(7, N'EMERGENCY', N'جلسة طارئة', N'Emergency', 1, 0, 7);
GO

IF OBJECT_ID(N'ref.MedicalSpecialties', N'U') IS NULL
BEGIN
    CREATE TABLE ref.MedicalSpecialties (
        MedicalSpecialtyID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MedicalSpecialties PRIMARY KEY,
        SpecialtyCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_MedicalSpecialties_Code UNIQUE,
        SpecialtyNameAr NVARCHAR(150) NOT NULL,
        SpecialtyNameEn NVARCHAR(150) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_MedicalSpecialties_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.MedicalSpecialties)
INSERT INTO ref.MedicalSpecialties (SpecialtyCode, SpecialtyNameAr, SpecialtyNameEn)
VALUES
(N'NEPHROLOGY', N'أمراض الكلى', N'Nephrology'),
(N'DIALYSIS', N'الغسيل الكلوي', N'Dialysis'),
(N'INTERNAL_MEDICINE', N'باطنة', N'Internal Medicine'),
(N'CARDIOLOGY', N'قلب', N'Cardiology'),
(N'INFECTIOUS_DISEASE', N'أمراض معدية', N'Infectious Disease'),
(N'RADIOLOGY', N'أشعة', N'Radiology'),
(N'LAB_MEDICINE', N'طب المختبرات', N'Laboratory Medicine'),
(N'OTHER', N'أخرى', N'Other');
GO

IF OBJECT_ID(N'ref.ReferralStatuses', N'U') IS NULL
BEGIN
    CREATE TABLE ref.ReferralStatuses (
        ReferralStatusID TINYINT NOT NULL CONSTRAINT PK_ReferralStatuses PRIMARY KEY,
        StatusCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_ReferralStatuses_Code UNIQUE,
        StatusNameAr NVARCHAR(100) NOT NULL,
        StatusNameEn NVARCHAR(100) NULL,
        IsFinal BIT NOT NULL CONSTRAINT DF_ReferralStatuses_IsFinal DEFAULT(0),
        SortOrder INT NOT NULL CONSTRAINT DF_ReferralStatuses_Sort DEFAULT(0)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.ReferralStatuses)
INSERT INTO ref.ReferralStatuses (ReferralStatusID, StatusCode, StatusNameAr, StatusNameEn, IsFinal, SortOrder)
VALUES
(1, N'DRAFT', N'مسودة', N'Draft', 0, 1),
(2, N'SENT', N'مرسل', N'Sent', 0, 2),
(3, N'ACCEPTED', N'مقبول', N'Accepted', 0, 3),
(4, N'REJECTED', N'مرفوض', N'Rejected', 1, 4),
(5, N'COMPLETED', N'مكتمل', N'Completed', 1, 5),
(6, N'CANCELLED', N'ملغى', N'Cancelled', 1, 6);
GO

/* ============================================================
   2) Extend patient archive and demographics
   ============================================================ */

IF COL_LENGTH('core.Patients', 'GeographicRegionID') IS NULL
    ALTER TABLE core.Patients ADD GeographicRegionID INT NULL;
GO
IF COL_LENGTH('core.Patients', 'CityName') IS NULL
    ALTER TABLE core.Patients ADD CityName NVARCHAR(150) NULL;
GO
IF COL_LENGTH('core.Patients', 'IdentityVerifiedAt') IS NULL
    ALTER TABLE core.Patients ADD IdentityVerifiedAt DATETIME2(0) NULL;
GO
IF COL_LENGTH('core.Patients', 'IdentityVerifiedByUserID') IS NULL
    ALTER TABLE core.Patients ADD IdentityVerifiedByUserID INT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Patients_GeographicRegion')
    ALTER TABLE core.Patients ADD CONSTRAINT FK_Patients_GeographicRegion FOREIGN KEY (GeographicRegionID) REFERENCES ref.GeographicRegions(GeographicRegionID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Patients_IdentityVerifiedByUser')
    ALTER TABLE core.Patients ADD CONSTRAINT FK_Patients_IdentityVerifiedByUser FOREIGN KEY (IdentityVerifiedByUserID) REFERENCES sec.Users(UserID);
GO

IF COL_LENGTH('core.PatientDocuments', 'DocumentTypeID') IS NULL
    ALTER TABLE core.PatientDocuments ADD DocumentTypeID INT NULL;
GO
IF COL_LENGTH('core.PatientDocuments', 'DocumentDate') IS NULL
    ALTER TABLE core.PatientDocuments ADD DocumentDate DATE NULL;
GO
IF COL_LENGTH('core.PatientDocuments', 'SearchKeywords') IS NULL
    ALTER TABLE core.PatientDocuments ADD SearchKeywords NVARCHAR(500) NULL;
GO
IF COL_LENGTH('core.PatientDocuments', 'IsLegalConsent') IS NULL
    ALTER TABLE core.PatientDocuments ADD IsLegalConsent BIT NOT NULL CONSTRAINT DF_PatientDocuments_IsLegalConsent DEFAULT(0);
GO
IF COL_LENGTH('core.PatientDocuments', 'SignedByPatient') IS NULL
    ALTER TABLE core.PatientDocuments ADD SignedByPatient BIT NOT NULL CONSTRAINT DF_PatientDocuments_SignedByPatient DEFAULT(0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_PatientDocuments_DocumentType')
    ALTER TABLE core.PatientDocuments ADD CONSTRAINT FK_PatientDocuments_DocumentType FOREIGN KEY (DocumentTypeID) REFERENCES ref.DocumentTypes(DocumentTypeID);
GO

IF OBJECT_ID(N'core.PatientConsents', N'U') IS NULL
BEGIN
    CREATE TABLE core.PatientConsents (
        PatientConsentID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientConsents PRIMARY KEY,
        PatientID INT NOT NULL,
        ConsentCode NVARCHAR(50) NULL,
        ConsentTitle NVARCHAR(200) NOT NULL,
        ConsentText NVARCHAR(MAX) NULL,
        ConsentDate DATE NOT NULL,
        ValidUntil DATE NULL,
        IsSigned BIT NOT NULL CONSTRAINT DF_PatientConsents_IsSigned DEFAULT(0),
        SignedByName NVARCHAR(200) NULL,
        WitnessName NVARCHAR(200) NULL,
        PatientDocumentID INT NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientConsents_CreatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT FK_PatientConsents_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientConsents_Document FOREIGN KEY (PatientDocumentID) REFERENCES core.PatientDocuments(PatientDocumentID),
        CONSTRAINT FK_PatientConsents_CreatedByUser FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* ============================================================
   3) Smart patient card and scans
   ============================================================ */

IF OBJECT_ID(N'core.PatientSmartCards', N'U') IS NULL
BEGIN
    CREATE TABLE core.PatientSmartCards (
        PatientSmartCardID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientSmartCards PRIMARY KEY,
        PatientID INT NOT NULL,
        CardNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_PatientSmartCards_CardNo UNIQUE,
        QRCodeValue NVARCHAR(200) NOT NULL,
        IssuedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientSmartCards_IssuedAt DEFAULT(SYSDATETIME()),
        IssuedByUserID INT NULL,
        ExpireAt DATETIME2(0) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_PatientSmartCards_IsActive DEFAULT(1),
        DeactivatedAt DATETIME2(0) NULL,
        DeactivationReason NVARCHAR(500) NULL,
        CONSTRAINT FK_PatientSmartCards_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientSmartCards_IssuedByUser FOREIGN KEY (IssuedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'core.PatientCardScans', N'U') IS NULL
BEGIN
    CREATE TABLE core.PatientCardScans (
        PatientCardScanID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientCardScans PRIMARY KEY,
        PatientSmartCardID BIGINT NULL,
        PatientID INT NOT NULL,
        ScanPurpose NVARCHAR(100) NOT NULL,
        DialysisSessionID BIGINT NULL,
        IsSuccessful BIT NOT NULL,
        FailureReason NVARCHAR(500) NULL,
        ScannedByUserID INT NULL,
        ScannedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientCardScans_ScannedAt DEFAULT(SYSDATETIME()),
        DeviceInfo NVARCHAR(300) NULL,
        CONSTRAINT FK_PatientCardScans_Card FOREIGN KEY (PatientSmartCardID) REFERENCES core.PatientSmartCards(PatientSmartCardID),
        CONSTRAINT FK_PatientCardScans_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientCardScans_Session FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_PatientCardScans_User FOREIGN KEY (ScannedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* ============================================================
   4) Physician/staff advanced profile
   ============================================================ */

IF OBJECT_ID(N'core.StaffSpecialties', N'U') IS NULL
BEGIN
    CREATE TABLE core.StaffSpecialties (
        StaffSpecialtyID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StaffSpecialties PRIMARY KEY,
        StaffID INT NOT NULL,
        MedicalSpecialtyID INT NOT NULL,
        IsPrimary BIT NOT NULL CONSTRAINT DF_StaffSpecialties_IsPrimary DEFAULT(0),
        Notes NVARCHAR(500) NULL,
        CONSTRAINT UQ_StaffSpecialties_Staff_Specialty UNIQUE (StaffID, MedicalSpecialtyID),
        CONSTRAINT FK_StaffSpecialties_Staff FOREIGN KEY (StaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_StaffSpecialties_Specialty FOREIGN KEY (MedicalSpecialtyID) REFERENCES ref.MedicalSpecialties(MedicalSpecialtyID)
    );
END
GO

IF OBJECT_ID(N'core.StaffQualifications', N'U') IS NULL
BEGIN
    CREATE TABLE core.StaffQualifications (
        StaffQualificationID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StaffQualifications PRIMARY KEY,
        StaffID INT NOT NULL,
        QualificationName NVARCHAR(250) NOT NULL,
        InstitutionName NVARCHAR(250) NULL,
        GraduationYear SMALLINT NULL,
        CertificatePath NVARCHAR(500) NULL,
        Notes NVARCHAR(500) NULL,
        CONSTRAINT FK_StaffQualifications_Staff FOREIGN KEY (StaffID) REFERENCES core.Staff(StaffID)
    );
END
GO

IF OBJECT_ID(N'core.StaffWorkingHours', N'U') IS NULL
BEGIN
    CREATE TABLE core.StaffWorkingHours (
        StaffWorkingHourID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StaffWorkingHours PRIMARY KEY,
        StaffID INT NOT NULL,
        WeekDayNo TINYINT NOT NULL,
        ShiftTypeID TINYINT NULL,
        StartTime TIME(0) NOT NULL,
        EndTime TIME(0) NOT NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_StaffWorkingHours_IsActive DEFAULT(1),
        Notes NVARCHAR(500) NULL,
        CONSTRAINT FK_StaffWorkingHours_Staff FOREIGN KEY (StaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_StaffWorkingHours_Shift FOREIGN KEY (ShiftTypeID) REFERENCES ref.ShiftTypes(ShiftTypeID),
        CONSTRAINT CK_StaffWorkingHours_Day CHECK (WeekDayNo BETWEEN 1 AND 7)
    );
END
GO

IF OBJECT_ID(N'core.PatientDoctorAssignments', N'U') IS NULL
BEGIN
    CREATE TABLE core.PatientDoctorAssignments (
        PatientDoctorAssignmentID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientDoctorAssignments PRIMARY KEY,
        PatientID INT NOT NULL,
        DoctorStaffID INT NOT NULL,
        AssignmentType NVARCHAR(100) NOT NULL CONSTRAINT DF_PatientDoctorAssignments_Type DEFAULT(N'PRIMARY'),
        StartDate DATE NOT NULL,
        EndDate DATE NULL,
        IsPrimary BIT NOT NULL CONSTRAINT DF_PatientDoctorAssignments_IsPrimary DEFAULT(1),
        Notes NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientDoctorAssignments_CreatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT FK_PatientDoctorAssignments_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientDoctorAssignments_Doctor FOREIGN KEY (DoctorStaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_PatientDoctorAssignments_CreatedByUser FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* ============================================================
   5) Clinical visits, interventions, surgeries, referrals
   ============================================================ */

IF OBJECT_ID(N'clinical.PatientSurgicalHistory', N'U') IS NULL
BEGIN
    CREATE TABLE clinical.PatientSurgicalHistory (
        PatientSurgicalHistoryID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientSurgicalHistory PRIMARY KEY,
        PatientID INT NOT NULL,
        SurgeryName NVARCHAR(250) NOT NULL,
        SurgeryDate DATE NULL,
        HospitalName NVARCHAR(250) NULL,
        SurgeonName NVARCHAR(200) NULL,
        Complications NVARCHAR(1000) NULL,
        Notes NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientSurgicalHistory_CreatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT FK_PatientSurgicalHistory_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientSurgicalHistory_CreatedByUser FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'clinical.PatientVisits', N'U') IS NULL
BEGIN
    CREATE TABLE clinical.PatientVisits (
        PatientVisitID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientVisits PRIMARY KEY,
        PatientID INT NOT NULL,
        VisitNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_PatientVisits_VisitNo UNIQUE,
        VisitDateTime DATETIME2(0) NOT NULL,
        VisitType NVARCHAR(100) NOT NULL,
        DepartmentID INT NULL,
        DoctorStaffID INT NULL,
        DialysisSessionID BIGINT NULL,
        ChiefComplaint NVARCHAR(1000) NULL,
        ClinicalFindings NVARCHAR(2000) NULL,
        DoctorNotes NVARCHAR(2000) NULL,
        Recommendations NVARCHAR(2000) NULL,
        NextVisitDate DATE NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientVisits_CreatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT FK_PatientVisits_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientVisits_Department FOREIGN KEY (DepartmentID) REFERENCES core.Departments(DepartmentID),
        CONSTRAINT FK_PatientVisits_Doctor FOREIGN KEY (DoctorStaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_PatientVisits_Session FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID),
        CONSTRAINT FK_PatientVisits_CreatedByUser FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'clinical.PatientVisitActions', N'U') IS NULL
BEGIN
    CREATE TABLE clinical.PatientVisitActions (
        PatientVisitActionID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientVisitActions PRIMARY KEY,
        PatientVisitID BIGINT NOT NULL,
        ActionType NVARCHAR(100) NOT NULL,
        ActionText NVARCHAR(2000) NOT NULL,
        DueDate DATE NULL,
        IsCompleted BIT NOT NULL CONSTRAINT DF_PatientVisitActions_IsCompleted DEFAULT(0),
        CompletedAt DATETIME2(0) NULL,
        CompletedByUserID INT NULL,
        CONSTRAINT FK_PatientVisitActions_Visit FOREIGN KEY (PatientVisitID) REFERENCES clinical.PatientVisits(PatientVisitID),
        CONSTRAINT FK_PatientVisitActions_CompletedByUser FOREIGN KEY (CompletedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'core.ExternalFacilities', N'U') IS NULL
BEGIN
    CREATE TABLE core.ExternalFacilities (
        ExternalFacilityID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ExternalFacilities PRIMARY KEY,
        FacilityCode NVARCHAR(50) NULL,
        FacilityNameAr NVARCHAR(250) NOT NULL,
        FacilityNameEn NVARCHAR(250) NULL,
        FacilityType NVARCHAR(100) NULL,
        CityName NVARCHAR(150) NULL,
        PhoneNo NVARCHAR(50) NULL,
        Email NVARCHAR(150) NULL,
        AddressText NVARCHAR(500) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_ExternalFacilities_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_ExternalFacilities_Code_NotNull' AND object_id = OBJECT_ID(N'core.ExternalFacilities'))
    CREATE UNIQUE INDEX UX_ExternalFacilities_Code_NotNull ON core.ExternalFacilities(FacilityCode) WHERE FacilityCode IS NOT NULL;
GO

IF OBJECT_ID(N'clinical.PatientReferrals', N'U') IS NULL
BEGIN
    CREATE TABLE clinical.PatientReferrals (
        PatientReferralID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientReferrals PRIMARY KEY,
        ReferralNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_PatientReferrals_ReferralNo UNIQUE,
        PatientID INT NOT NULL,
        FromFacilityID INT NULL,
        ToFacilityID INT NOT NULL,
        ReferralStatusID TINYINT NOT NULL CONSTRAINT DF_PatientReferrals_Status DEFAULT(1),
        ReferralDate DATETIME2(0) NOT NULL,
        ReferralReason NVARCHAR(1000) NOT NULL,
        ClinicalSummary NVARCHAR(MAX) NULL,
        EmergencyFlag BIT NOT NULL CONSTRAINT DF_PatientReferrals_Emergency DEFAULT(0),
        SentAt DATETIME2(0) NULL,
        ResponseAt DATETIME2(0) NULL,
        ResponseNotes NVARCHAR(2000) NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientReferrals_CreatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT FK_PatientReferrals_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientReferrals_FromFacility FOREIGN KEY (FromFacilityID) REFERENCES core.ExternalFacilities(ExternalFacilityID),
        CONSTRAINT FK_PatientReferrals_ToFacility FOREIGN KEY (ToFacilityID) REFERENCES core.ExternalFacilities(ExternalFacilityID),
        CONSTRAINT FK_PatientReferrals_Status FOREIGN KEY (ReferralStatusID) REFERENCES ref.ReferralStatuses(ReferralStatusID),
        CONSTRAINT FK_PatientReferrals_CreatedByUser FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* ============================================================
   6) Dialysis attendance/absence
   ============================================================ */

IF COL_LENGTH('dialysis.DialysisSessions', 'AttendanceStatusID') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD AttendanceStatusID TINYINT NOT NULL CONSTRAINT DF_DialysisSessions_AttendanceStatus DEFAULT(1);
GO
IF COL_LENGTH('dialysis.DialysisSessions', 'CheckedInAt') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD CheckedInAt DATETIME2(0) NULL;
GO
IF COL_LENGTH('dialysis.DialysisSessions', 'CheckedInByUserID') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD CheckedInByUserID INT NULL;
GO
IF COL_LENGTH('dialysis.DialysisSessions', 'AbsenceReason') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD AbsenceReason NVARCHAR(500) NULL;
GO
IF COL_LENGTH('dialysis.DialysisSessions', 'PatientCardScanID') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD PatientCardScanID BIGINT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_DialysisSessions_AttendanceStatus')
    ALTER TABLE dialysis.DialysisSessions ADD CONSTRAINT FK_DialysisSessions_AttendanceStatus FOREIGN KEY (AttendanceStatusID) REFERENCES ref.PatientAttendanceStatuses(AttendanceStatusID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_DialysisSessions_CheckedInByUser')
    ALTER TABLE dialysis.DialysisSessions ADD CONSTRAINT FK_DialysisSessions_CheckedInByUser FOREIGN KEY (CheckedInByUserID) REFERENCES sec.Users(UserID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_DialysisSessions_PatientCardScan')
    ALTER TABLE dialysis.DialysisSessions ADD CONSTRAINT FK_DialysisSessions_PatientCardScan FOREIGN KEY (PatientCardScanID) REFERENCES core.PatientCardScans(PatientCardScanID);
GO

/* ============================================================
   7) Suppliers, purchase receipts, backup tracking
   ============================================================ */

IF OBJECT_ID(N'inventory.Suppliers', N'U') IS NULL
BEGIN
    CREATE TABLE inventory.Suppliers (
        SupplierID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Suppliers PRIMARY KEY,
        SupplierCode NVARCHAR(50) NULL,
        SupplierNameAr NVARCHAR(250) NOT NULL,
        SupplierNameEn NVARCHAR(250) NULL,
        ContactPerson NVARCHAR(200) NULL,
        PhoneNo NVARCHAR(50) NULL,
        Email NVARCHAR(150) NULL,
        AddressText NVARCHAR(500) NULL,
        TaxNo NVARCHAR(100) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_Suppliers_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Suppliers_Code_NotNull' AND object_id = OBJECT_ID(N'inventory.Suppliers'))
    CREATE UNIQUE INDEX UX_Suppliers_Code_NotNull ON inventory.Suppliers(SupplierCode) WHERE SupplierCode IS NOT NULL;
GO

IF OBJECT_ID(N'inventory.PurchaseReceipts', N'U') IS NULL
BEGIN
    CREATE TABLE inventory.PurchaseReceipts (
        PurchaseReceiptID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PurchaseReceipts PRIMARY KEY,
        ReceiptNo NVARCHAR(50) NOT NULL CONSTRAINT UQ_PurchaseReceipts_ReceiptNo UNIQUE,
        SupplierID INT NULL,
        InventoryLocationID INT NOT NULL,
        ReceiptDate DATETIME2(0) NOT NULL,
        InvoiceNo NVARCHAR(100) NULL,
        TotalCost DECIMAL(18,3) NULL,
        ReceivedByUserID INT NULL,
        Notes NVARCHAR(1000) NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PurchaseReceipts_CreatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT FK_PurchaseReceipts_Supplier FOREIGN KEY (SupplierID) REFERENCES inventory.Suppliers(SupplierID),
        CONSTRAINT FK_PurchaseReceipts_Location FOREIGN KEY (InventoryLocationID) REFERENCES inventory.InventoryLocations(InventoryLocationID),
        CONSTRAINT FK_PurchaseReceipts_ReceivedByUser FOREIGN KEY (ReceivedByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'inventory.PurchaseReceiptItems', N'U') IS NULL
BEGIN
    CREATE TABLE inventory.PurchaseReceiptItems (
        PurchaseReceiptItemID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PurchaseReceiptItems PRIMARY KEY,
        PurchaseReceiptID BIGINT NOT NULL,
        InventoryItemID INT NOT NULL,
        InventoryBatchID BIGINT NULL,
        Quantity DECIMAL(18,3) NOT NULL,
        UnitCost DECIMAL(18,4) NULL,
        ExpiryDate DATE NULL,
        StockMovementID BIGINT NULL,
        CONSTRAINT FK_PurchaseReceiptItems_Receipt FOREIGN KEY (PurchaseReceiptID) REFERENCES inventory.PurchaseReceipts(PurchaseReceiptID),
        CONSTRAINT FK_PurchaseReceiptItems_Item FOREIGN KEY (InventoryItemID) REFERENCES inventory.InventoryItems(InventoryItemID),
        CONSTRAINT FK_PurchaseReceiptItems_Batch FOREIGN KEY (InventoryBatchID) REFERENCES inventory.InventoryBatches(InventoryBatchID),
        CONSTRAINT FK_PurchaseReceiptItems_StockMovement FOREIGN KEY (StockMovementID) REFERENCES inventory.StockMovements(StockMovementID)
    );
END
GO

IF COL_LENGTH('inventory.StockMovements', 'SupplierID') IS NULL
    ALTER TABLE inventory.StockMovements ADD SupplierID INT NULL;
GO
IF COL_LENGTH('inventory.StockMovements', 'PurchaseReceiptID') IS NULL
    ALTER TABLE inventory.StockMovements ADD PurchaseReceiptID BIGINT NULL;
GO
IF COL_LENGTH('inventory.StockMovements', 'PurchaseReceiptItemID') IS NULL
    ALTER TABLE inventory.StockMovements ADD PurchaseReceiptItemID BIGINT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_StockMovements_Supplier')
    ALTER TABLE inventory.StockMovements ADD CONSTRAINT FK_StockMovements_Supplier FOREIGN KEY (SupplierID) REFERENCES inventory.Suppliers(SupplierID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_StockMovements_PurchaseReceipt')
    ALTER TABLE inventory.StockMovements ADD CONSTRAINT FK_StockMovements_PurchaseReceipt FOREIGN KEY (PurchaseReceiptID) REFERENCES inventory.PurchaseReceipts(PurchaseReceiptID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_StockMovements_PurchaseReceiptItem')
    ALTER TABLE inventory.StockMovements ADD CONSTRAINT FK_StockMovements_PurchaseReceiptItem FOREIGN KEY (PurchaseReceiptItemID) REFERENCES inventory.PurchaseReceiptItems(PurchaseReceiptItemID);
GO

IF OBJECT_ID(N'ops.BackupJobs', N'U') IS NULL
BEGIN
    CREATE TABLE ops.BackupJobs (
        BackupJobID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_BackupJobs PRIMARY KEY,
        JobName NVARCHAR(150) NOT NULL,
        BackupType NVARCHAR(50) NOT NULL,
        ScheduleText NVARCHAR(200) NULL,
        TargetPath NVARCHAR(500) NOT NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_BackupJobs_IsActive DEFAULT(1),
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_BackupJobs_CreatedAt DEFAULT(SYSDATETIME())
    );
END
GO

IF OBJECT_ID(N'ops.BackupRuns', N'U') IS NULL
BEGIN
    CREATE TABLE ops.BackupRuns (
        BackupRunID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_BackupRuns PRIMARY KEY,
        BackupJobID INT NOT NULL,
        StartedAt DATETIME2(0) NOT NULL,
        FinishedAt DATETIME2(0) NULL,
        RunStatus NVARCHAR(50) NOT NULL,
        BackupFilePath NVARCHAR(500) NULL,
        FileSizeBytes BIGINT NULL,
        ErrorMessage NVARCHAR(2000) NULL,
        TriggeredByUserID INT NULL,
        CONSTRAINT FK_BackupRuns_Job FOREIGN KEY (BackupJobID) REFERENCES ops.BackupJobs(BackupJobID),
        CONSTRAINT FK_BackupRuns_TriggeredByUser FOREIGN KEY (TriggeredByUserID) REFERENCES sec.Users(UserID)
    );
END
GO

/* ============================================================
   8) Indexes
   ============================================================ */

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientDoctorAssignments_Patient' AND object_id = OBJECT_ID(N'core.PatientDoctorAssignments'))
    CREATE INDEX IX_PatientDoctorAssignments_Patient ON core.PatientDoctorAssignments(PatientID, IsPrimary, StartDate DESC);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientVisits_Patient_Date' AND object_id = OBJECT_ID(N'clinical.PatientVisits'))
    CREATE INDEX IX_PatientVisits_Patient_Date ON clinical.PatientVisits(PatientID, VisitDateTime DESC);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_DialysisSessions_Attendance' AND object_id = OBJECT_ID(N'dialysis.DialysisSessions'))
    CREATE INDEX IX_DialysisSessions_Attendance ON dialysis.DialysisSessions(SessionDate, AttendanceStatusID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientCardScans_Patient' AND object_id = OBJECT_ID(N'core.PatientCardScans'))
    CREATE INDEX IX_PatientCardScans_Patient ON core.PatientCardScans(PatientID, ScannedAt DESC);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PurchaseReceipts_Date_Supplier' AND object_id = OBJECT_ID(N'inventory.PurchaseReceipts'))
    CREATE INDEX IX_PurchaseReceipts_Date_Supplier ON inventory.PurchaseReceipts(ReceiptDate DESC, SupplierID);
GO

/* ============================================================
   9) Permissions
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
(N'PATIENT.CARD.VIEW',N'PATIENT',N'عرض البطاقة الذكية',N'View smart card',N'VIEW',N'عرض بيانات البطاقة الذكية للمريض.',0,210),
(N'PATIENT.CARD.ISSUE',N'PATIENT',N'إصدار بطاقة ذكية',N'Issue smart card',N'CREATE',N'إصدار بطاقة أو QR للمريض.',1,211),
(N'PATIENT.CARD.SCAN',N'PATIENT',N'مسح بطاقة المريض',N'Scan patient card',N'CREATE',N'تسجيل مسح بطاقة المريض للحضور أو الصرف.',1,212),
(N'PATIENT.CONSENT.MANAGE',N'PATIENT',N'إدارة الموافقات القانونية',N'Manage consents',N'MANAGE',N'إدارة موافقات المريض القانونية والطبية.',1,213),
(N'PATIENT.GEOGRAPHY.MANAGE',N'PATIENT',N'إدارة المنطقة الجغرافية للمريض',N'Manage patient geography',N'UPDATE',N'تحديد المدينة أو المنطقة الجغرافية للمريض.',1,214),

(N'PHYSICIAN.SPECIALTY.MANAGE',N'STAFF',N'إدارة تخصصات الأطباء',N'Manage physician specialties',N'MANAGE',N'إدارة تخصصات ومؤهلات الأطباء.',1,350),
(N'PHYSICIAN.WORKING_HOURS.MANAGE',N'STAFF',N'إدارة ساعات عمل الأطباء',N'Manage physician working hours',N'MANAGE',N'إدارة ساعات عمل الأطباء والمختصين.',1,351),
(N'PHYSICIAN.PATIENT_ASSIGN',N'STAFF',N'ربط طبيب بمرضى',N'Assign physician to patients',N'MANAGE',N'ربط الطبيب بمجموعة مرضى للمتابعة.',1,352),

(N'EMR.VISIT.VIEW',N'EMR',N'عرض زيارات المريض',N'View patient visits',N'VIEW',N'عرض زيارات وملاحظات الطبيب.',0,560),
(N'EMR.VISIT.CREATE',N'EMR',N'إضافة زيارة طبية',N'Create patient visit',N'CREATE',N'إضافة زيارة أو تدخل طبي.',1,561),
(N'EMR.VISIT.UPDATE',N'EMR',N'تعديل زيارة طبية',N'Update patient visit',N'UPDATE',N'تعديل بيانات زيارة أو ملاحظات الطبيب.',1,562),
(N'EMR.SURGERY.MANAGE',N'EMR',N'إدارة تاريخ العمليات',N'Manage surgical history',N'MANAGE',N'تسجيل العمليات الجراحية السابقة.',1,563),
(N'EMR.REFERRAL.VIEW',N'EMR',N'عرض التحويلات الطبية',N'View referrals',N'VIEW',N'عرض تحويلات المريض للمستشفيات الخارجية.',0,564),
(N'EMR.REFERRAL.CREATE',N'EMR',N'إنشاء تحويل طبي',N'Create referral',N'CREATE',N'إنشاء تحويل لمستشفى أو مركز خارجي.',1,565),
(N'EMR.REFERRAL.UPDATE',N'EMR',N'تعديل تحويل طبي',N'Update referral',N'UPDATE',N'تعديل حالة أو بيانات تحويل طبي.',1,566),

(N'SESSION.ATTENDANCE.CHECKIN',N'SESSION',N'تسجيل حضور المريض للجلسة',N'Patient session check-in',N'CREATE',N'تسجيل حضور المريض باستخدام البطاقة أو يدوياً.',1,935),
(N'SESSION.ATTENDANCE.MARK_ABSENT',N'SESSION',N'تسجيل غياب المريض عن الجلسة',N'Mark patient absent',N'UPDATE',N'تسجيل غياب المريض مع السبب.',1,936),
(N'SESSION.ATTENDANCE.REPORT',N'SESSION',N'تقرير حضور وغياب الجلسات',N'Session attendance report',N'VIEW',N'عرض تقارير الحضور والغياب المتكرر.',0,937),

(N'INVENTORY.SUPPLIER.VIEW',N'INVENTORY',N'عرض الموردين',N'View suppliers',N'VIEW',N'عرض موردي الأدوية والمستهلكات.',0,1520),
(N'INVENTORY.SUPPLIER.MANAGE',N'INVENTORY',N'إدارة الموردين',N'Manage suppliers',N'MANAGE',N'إضافة وتعديل بيانات الموردين.',1,1521),
(N'INVENTORY.PURCHASE_RECEIPT.VIEW',N'INVENTORY',N'عرض التوريدات',N'View purchase receipts',N'VIEW',N'عرض أوامر وتوريدات المخزون.',0,1522),
(N'INVENTORY.PURCHASE_RECEIPT.CREATE',N'INVENTORY',N'تسجيل توريد مخزون',N'Create purchase receipt',N'CREATE',N'تسجيل توريد من مورد مع الدفعات والصلاحيات.',1,1523),
(N'INVENTORY.PURCHASE_RECEIPT.UPDATE',N'INVENTORY',N'تعديل توريد مخزون',N'Update purchase receipt',N'UPDATE',N'تعديل بيانات التوريد.',1,1524),

(N'ADMIN.EXTERNAL_FACILITY.MANAGE',N'SYSTEM',N'إدارة الجهات الخارجية',N'Manage external facilities',N'MANAGE',N'إدارة المستشفيات والمراكز الخارجية للتكامل والتحويل.',1,2250),
(N'SYSTEM.BACKUP.JOB.MANAGE',N'SYSTEM',N'إدارة مهام النسخ الاحتياطي',N'Manage backup jobs',N'MANAGE',N'إعداد ومتابعة مهام النسخ الاحتياطي.',1,2251),
(N'SYSTEM.BACKUP.RUN.VIEW',N'SYSTEM',N'عرض سجل النسخ الاحتياطي',N'View backup runs',N'VIEW',N'عرض نتائج تشغيل النسخ الاحتياطي.',0,2252);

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
SELECT N'ADMIN', PermissionCode FROM sec.Permissions
WHERE PermissionCode IN (
N'PATIENT.CARD.VIEW',N'PATIENT.CARD.ISSUE',N'PATIENT.CARD.SCAN',N'PATIENT.CONSENT.MANAGE',N'PATIENT.GEOGRAPHY.MANAGE',
N'PHYSICIAN.SPECIALTY.MANAGE',N'PHYSICIAN.WORKING_HOURS.MANAGE',N'PHYSICIAN.PATIENT_ASSIGN',
N'EMR.VISIT.VIEW',N'EMR.VISIT.CREATE',N'EMR.VISIT.UPDATE',N'EMR.SURGERY.MANAGE',N'EMR.REFERRAL.VIEW',N'EMR.REFERRAL.CREATE',N'EMR.REFERRAL.UPDATE',
N'SESSION.ATTENDANCE.CHECKIN',N'SESSION.ATTENDANCE.MARK_ABSENT',N'SESSION.ATTENDANCE.REPORT',
N'INVENTORY.SUPPLIER.VIEW',N'INVENTORY.SUPPLIER.MANAGE',N'INVENTORY.PURCHASE_RECEIPT.VIEW',N'INVENTORY.PURCHASE_RECEIPT.CREATE',N'INVENTORY.PURCHASE_RECEIPT.UPDATE',
N'ADMIN.EXTERNAL_FACILITY.MANAGE',N'SYSTEM.BACKUP.JOB.MANAGE',N'SYSTEM.BACKUP.RUN.VIEW');

INSERT INTO #RolePermissionSeed (RoleCode, PermissionCode)
VALUES
(N'DOCTOR',N'PATIENT.CARD.VIEW'),(N'DOCTOR',N'PATIENT.CONSENT.MANAGE'),(N'DOCTOR',N'PHYSICIAN.PATIENT_ASSIGN'),
(N'DOCTOR',N'EMR.VISIT.VIEW'),(N'DOCTOR',N'EMR.VISIT.CREATE'),(N'DOCTOR',N'EMR.VISIT.UPDATE'),(N'DOCTOR',N'EMR.SURGERY.MANAGE'),(N'DOCTOR',N'EMR.REFERRAL.VIEW'),(N'DOCTOR',N'EMR.REFERRAL.CREATE'),(N'DOCTOR',N'EMR.REFERRAL.UPDATE'),
(N'DOCTOR',N'SESSION.ATTENDANCE.REPORT'),

(N'NURSE',N'PATIENT.CARD.VIEW'),(N'NURSE',N'PATIENT.CARD.SCAN'),(N'NURSE',N'EMR.VISIT.VIEW'),(N'NURSE',N'SESSION.ATTENDANCE.CHECKIN'),(N'NURSE',N'SESSION.ATTENDANCE.MARK_ABSENT'),(N'NURSE',N'SESSION.ATTENDANCE.REPORT'),

(N'RECEPTION',N'PATIENT.CARD.VIEW'),(N'RECEPTION',N'PATIENT.CARD.ISSUE'),(N'RECEPTION',N'PATIENT.CARD.SCAN'),(N'RECEPTION',N'PATIENT.CONSENT.MANAGE'),(N'RECEPTION',N'PATIENT.GEOGRAPHY.MANAGE'),(N'RECEPTION',N'EMR.VISIT.VIEW'),(N'RECEPTION',N'SESSION.ATTENDANCE.CHECKIN'),

(N'PHARMACY',N'PATIENT.CARD.SCAN'),(N'PHARMACY',N'INVENTORY.SUPPLIER.VIEW'),(N'PHARMACY',N'INVENTORY.PURCHASE_RECEIPT.VIEW'),

(N'MANAGEMENT',N'SESSION.ATTENDANCE.REPORT'),(N'MANAGEMENT',N'INVENTORY.SUPPLIER.VIEW'),(N'MANAGEMENT',N'INVENTORY.PURCHASE_RECEIPT.VIEW'),(N'MANAGEMENT',N'EMR.REFERRAL.VIEW'),(N'MANAGEMENT',N'SYSTEM.BACKUP.RUN.VIEW'),

(N'TECH_SUPPORT',N'PATIENT.CARD.VIEW'),(N'TECH_SUPPORT',N'ADMIN.EXTERNAL_FACILITY.MANAGE'),(N'TECH_SUPPORT',N'SYSTEM.BACKUP.JOB.MANAGE'),(N'TECH_SUPPORT',N'SYSTEM.BACKUP.RUN.VIEW'),

(N'INFECTION_CONTROL',N'PATIENT.CARD.VIEW'),(N'INFECTION_CONTROL',N'EMR.VISIT.VIEW'),(N'INFECTION_CONTROL',N'EMR.REFERRAL.VIEW');

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM #RolePermissionSeed rp
JOIN sec.Roles r ON r.RoleCode = rp.RoleCode
JOIN sec.Permissions p ON p.PermissionCode = rp.PermissionCode
WHERE NOT EXISTS (
    SELECT 1 FROM sec.RolePermissions existing
    WHERE existing.RoleID = r.RoleID
      AND existing.PermissionID = p.PermissionID
);
GO

PRINT N'Migration 006 completed: technical offer gaps covered.';
GO
