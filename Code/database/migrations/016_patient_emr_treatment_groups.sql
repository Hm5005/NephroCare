SET NOCOUNT ON;

IF OBJECT_ID(N'ref.Nationalities', N'U') IS NULL
BEGIN
    CREATE TABLE ref.Nationalities (
        NationalityID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Nationalities PRIMARY KEY,
        NationalityCode NVARCHAR(30) NOT NULL CONSTRAINT UQ_Nationalities_Code UNIQUE,
        NationalityNameAr NVARCHAR(150) NOT NULL,
        NationalityNameEn NVARCHAR(150) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_Nationalities_IsActive DEFAULT(1)
    );
END;

IF OBJECT_ID(N'ref.Cities', N'U') IS NULL
BEGIN
    CREATE TABLE ref.Cities (
        CityID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Cities PRIMARY KEY,
        CityCode NVARCHAR(30) NOT NULL CONSTRAINT UQ_Cities_Code UNIQUE,
        CityNameAr NVARCHAR(150) NOT NULL,
        CityNameEn NVARCHAR(150) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_Cities_IsActive DEFAULT(1)
    );
END;

IF OBJECT_ID(N'ref.Diseases', N'U') IS NULL
BEGIN
    CREATE TABLE ref.Diseases (
        DiseaseID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Diseases PRIMARY KEY,
        DiseaseCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_Diseases_Code UNIQUE,
        DiseaseNameAr NVARCHAR(200) NOT NULL,
        DiseaseNameEn NVARCHAR(200) NULL,
        DiseaseCategory NVARCHAR(80) NULL,
        IsChronic BIT NOT NULL CONSTRAINT DF_Diseases_IsChronic DEFAULT(0),
        IsActive BIT NOT NULL CONSTRAINT DF_Diseases_IsActive DEFAULT(1)
    );
END;

IF OBJECT_ID(N'dialysis.TreatmentUnits', N'U') IS NULL
BEGIN
    CREATE TABLE dialysis.TreatmentUnits (
        TreatmentUnitID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_TreatmentUnits PRIMARY KEY,
        UnitCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_TreatmentUnits_Code UNIQUE,
        UnitNameAr NVARCHAR(200) NOT NULL,
        UnitNameEn NVARCHAR(200) NULL,
        LocationText NVARCHAR(300) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_TreatmentUnits_IsActive DEFAULT(1)
    );
END;

IF OBJECT_ID(N'dialysis.TreatmentGroups', N'U') IS NULL
BEGIN
    CREATE TABLE dialysis.TreatmentGroups (
        TreatmentGroupID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_TreatmentGroups PRIMARY KEY,
        GroupCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_TreatmentGroups_Code UNIQUE,
        GroupNameAr NVARCHAR(200) NOT NULL,
        GroupNameEn NVARCHAR(200) NULL,
        TreatmentUnitID INT NULL,
        SupervisingDoctorID INT NULL,
        ScheduledDays NVARCHAR(200) NOT NULL,
        ShiftTypeID TINYINT NULL,
        StartTime TIME(0) NULL,
        EndTime TIME(0) NULL,
        MaxPatients INT NOT NULL CONSTRAINT DF_TreatmentGroups_MaxPatients DEFAULT(0),
        AvailableMachines INT NOT NULL CONSTRAINT DF_TreatmentGroups_AvailableMachines DEFAULT(0),
        IsActive BIT NOT NULL CONSTRAINT DF_TreatmentGroups_IsActive DEFAULT(1),
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_TreatmentGroups_CreatedAt DEFAULT(SYSDATETIME()),
        CreatedByUserID INT NULL,
        CONSTRAINT FK_TreatmentGroups_Unit FOREIGN KEY (TreatmentUnitID) REFERENCES dialysis.TreatmentUnits(TreatmentUnitID),
        CONSTRAINT FK_TreatmentGroups_Doctor FOREIGN KEY (SupervisingDoctorID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_TreatmentGroups_Shift FOREIGN KEY (ShiftTypeID) REFERENCES ref.ShiftTypes(ShiftTypeID),
        CONSTRAINT FK_TreatmentGroups_User FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END;

IF OBJECT_ID(N'dialysis.PatientTreatmentGroupAssignments', N'U') IS NULL
BEGIN
    CREATE TABLE dialysis.PatientTreatmentGroupAssignments (
        PatientTreatmentGroupAssignmentID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientTreatmentGroupAssignments PRIMARY KEY,
        PatientID INT NOT NULL,
        TreatmentGroupID INT NOT NULL,
        AssignedFrom DATE NOT NULL CONSTRAINT DF_PatientTreatmentGroupAssignments_From DEFAULT(CONVERT(date, GETDATE())),
        AssignedTo DATE NULL,
        IsCurrent BIT NOT NULL CONSTRAINT DF_PatientTreatmentGroupAssignments_Current DEFAULT(1),
        Notes NVARCHAR(500) NULL,
        CreatedAt DATETIME2(0) NOT NULL CONSTRAINT DF_PatientTreatmentGroupAssignments_CreatedAt DEFAULT(SYSDATETIME()),
        CreatedByUserID INT NULL,
        CONSTRAINT FK_PatientTreatmentGroupAssignments_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientTreatmentGroupAssignments_Group FOREIGN KEY (TreatmentGroupID) REFERENCES dialysis.TreatmentGroups(TreatmentGroupID),
        CONSTRAINT FK_PatientTreatmentGroupAssignments_User FOREIGN KEY (CreatedByUserID) REFERENCES sec.Users(UserID)
    );
END;

IF COL_LENGTH('core.Patients', 'FullNameEn') IS NULL ALTER TABLE core.Patients ADD FullNameEn NVARCHAR(250) NULL;
IF COL_LENGTH('core.Patients', 'NationalityID') IS NULL ALTER TABLE core.Patients ADD NationalityID INT NULL;
IF COL_LENGTH('core.Patients', 'CityID') IS NULL ALTER TABLE core.Patients ADD CityID INT NULL;
IF COL_LENGTH('core.Patients', 'ContactPersonName') IS NULL ALTER TABLE core.Patients ADD ContactPersonName NVARCHAR(200) NULL;
IF COL_LENGTH('core.Patients', 'EmergencyPhone') IS NULL ALTER TABLE core.Patients ADD EmergencyPhone NVARCHAR(50) NULL;
IF COL_LENGTH('core.Patients', 'Occupation') IS NULL ALTER TABLE core.Patients ADD Occupation NVARCHAR(150) NULL;
IF COL_LENGTH('core.Patients', 'RegistrationDate') IS NULL ALTER TABLE core.Patients ADD RegistrationDate DATE NULL;
IF COL_LENGTH('core.Patients', 'PrimaryDiagnosis') IS NULL ALTER TABLE core.Patients ADD PrimaryDiagnosis NVARCHAR(500) NULL;
IF COL_LENGTH('core.Patients', 'KidneyFailureCause') IS NULL ALTER TABLE core.Patients ADD KidneyFailureCause NVARCHAR(500) NULL;
IF COL_LENGTH('core.Patients', 'ChronicDiseasesText') IS NULL ALTER TABLE core.Patients ADD ChronicDiseasesText NVARCHAR(1000) NULL;
IF COL_LENGTH('core.Patients', 'HasDiabetes') IS NULL ALTER TABLE core.Patients ADD HasDiabetes BIT NOT NULL CONSTRAINT DF_Patients_HasDiabetes DEFAULT(0);
IF COL_LENGTH('core.Patients', 'HasHypertension') IS NULL ALTER TABLE core.Patients ADD HasHypertension BIT NOT NULL CONSTRAINT DF_Patients_HasHypertension DEFAULT(0);
IF COL_LENGTH('core.Patients', 'HasHeartDisease') IS NULL ALTER TABLE core.Patients ADD HasHeartDisease BIT NOT NULL CONSTRAINT DF_Patients_HasHeartDisease DEFAULT(0);
IF COL_LENGTH('core.Patients', 'HasLiverDisease') IS NULL ALTER TABLE core.Patients ADD HasLiverDisease BIT NOT NULL CONSTRAINT DF_Patients_HasLiverDisease DEFAULT(0);
IF COL_LENGTH('core.Patients', 'OtherDiseasesText') IS NULL ALTER TABLE core.Patients ADD OtherDiseasesText NVARCHAR(1000) NULL;
IF COL_LENGTH('core.Patients', 'DrugAllergiesText') IS NULL ALTER TABLE core.Patients ADD DrugAllergiesText NVARCHAR(1000) NULL;
IF COL_LENGTH('core.Patients', 'AdditionalMedicalNotes') IS NULL ALTER TABLE core.Patients ADD AdditionalMedicalNotes NVARCHAR(2000) NULL;
IF COL_LENGTH('core.Patients', 'CurrentTreatmentGroupID') IS NULL ALTER TABLE core.Patients ADD CurrentTreatmentGroupID INT NULL;

IF COL_LENGTH('dialysis.DialysisSessions', 'TreatmentGroupID') IS NULL ALTER TABLE dialysis.DialysisSessions ADD TreatmentGroupID INT NULL;
IF COL_LENGTH('dialysis.DialysisSessions', 'RespiratoryRate') IS NULL ALTER TABLE dialysis.DialysisSessions ADD RespiratoryRate INT NULL;
IF COL_LENGTH('dialysis.DialysisSessions', 'SPO2') IS NULL ALTER TABLE dialysis.DialysisSessions ADD SPO2 INT NULL;
IF COL_LENGTH('dialysis.DialysisSessions', 'TMP') IS NULL ALTER TABLE dialysis.DialysisSessions ADD TMP INT NULL;
IF COL_LENGTH('dialysis.DialysisSessions', 'HeparinDose') IS NULL ALTER TABLE dialysis.DialysisSessions ADD HeparinDose DECIMAL(18,3) NULL;

IF NOT EXISTS (SELECT 1 FROM ref.Nationalities WHERE NationalityCode = N'LY')
    INSERT INTO ref.Nationalities (NationalityCode, NationalityNameAr, NationalityNameEn) VALUES (N'LY', N'ليبي', N'Libyan');

IF NOT EXISTS (SELECT 1 FROM ref.Cities WHERE CityCode = N'AJDABIYA')
    INSERT INTO ref.Cities (CityCode, CityNameAr, CityNameEn) VALUES (N'AJDABIYA', N'اجدابيا', N'Ajdabiya');

IF NOT EXISTS (SELECT 1 FROM ref.Diseases WHERE DiseaseCode = N'DIABETES')
    INSERT INTO ref.Diseases (DiseaseCode, DiseaseNameAr, DiseaseNameEn, DiseaseCategory, IsChronic) VALUES (N'DIABETES', N'السكري', N'Diabetes', N'CHRONIC', 1);
IF NOT EXISTS (SELECT 1 FROM ref.Diseases WHERE DiseaseCode = N'HYPERTENSION')
    INSERT INTO ref.Diseases (DiseaseCode, DiseaseNameAr, DiseaseNameEn, DiseaseCategory, IsChronic) VALUES (N'HYPERTENSION', N'ارتفاع ضغط الدم', N'Hypertension', N'CHRONIC', 1);
IF NOT EXISTS (SELECT 1 FROM ref.Diseases WHERE DiseaseCode = N'HEART_DISEASE')
    INSERT INTO ref.Diseases (DiseaseCode, DiseaseNameAr, DiseaseNameEn, DiseaseCategory, IsChronic) VALUES (N'HEART_DISEASE', N'أمراض القلب', N'Heart Disease', N'CHRONIC', 1);
IF NOT EXISTS (SELECT 1 FROM ref.Diseases WHERE DiseaseCode = N'LIVER_DISEASE')
    INSERT INTO ref.Diseases (DiseaseCode, DiseaseNameAr, DiseaseNameEn, DiseaseCategory, IsChronic) VALUES (N'LIVER_DISEASE', N'أمراض الكبد', N'Liver Disease', N'CHRONIC', 1);

IF NOT EXISTS (SELECT 1 FROM dialysis.TreatmentUnits WHERE UnitCode = N'MAIN_DIALYSIS')
    INSERT INTO dialysis.TreatmentUnits (UnitCode, UnitNameAr, UnitNameEn, LocationText) VALUES (N'MAIN_DIALYSIS', N'وحدة الغسيل الرئيسية', N'Main Dialysis Unit', N'المركز الرئيسي');

DECLARE @UnitID INT = (SELECT TOP 1 TreatmentUnitID FROM dialysis.TreatmentUnits WHERE UnitCode = N'MAIN_DIALYSIS');
DECLARE @MorningShift TINYINT = (SELECT TOP 1 ShiftTypeID FROM ref.ShiftTypes ORDER BY SortOrder, ShiftTypeID);
DECLARE @FirstDoctor INT = (SELECT TOP 1 StaffID FROM core.Staff WHERE IsDoctor = 1 AND IsActive = 1 ORDER BY StaffID);

IF NOT EXISTS (SELECT 1 FROM dialysis.TreatmentGroups WHERE GroupCode = N'GROUP_A')
    INSERT INTO dialysis.TreatmentGroups (GroupCode, GroupNameAr, GroupNameEn, TreatmentUnitID, SupervisingDoctorID, ScheduledDays, ShiftTypeID, StartTime, EndTime, MaxPatients, AvailableMachines)
    VALUES (N'GROUP_A', N'المجموعة A', N'Group A', @UnitID, @FirstDoctor, N'السبت,الاثنين,الأربعاء', @MorningShift, '08:00', '12:00', 12, 12);

IF NOT EXISTS (SELECT 1 FROM dialysis.TreatmentGroups WHERE GroupCode = N'GROUP_B')
    INSERT INTO dialysis.TreatmentGroups (GroupCode, GroupNameAr, GroupNameEn, TreatmentUnitID, SupervisingDoctorID, ScheduledDays, ShiftTypeID, StartTime, EndTime, MaxPatients, AvailableMachines)
    VALUES (N'GROUP_B', N'المجموعة B', N'Group B', @UnitID, @FirstDoctor, N'الأحد,الثلاثاء,الخميس', @MorningShift, '08:00', '12:00', 12, 12);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientTreatmentGroups_Current' AND object_id = OBJECT_ID(N'dialysis.PatientTreatmentGroupAssignments'))
    CREATE INDEX IX_PatientTreatmentGroups_Current ON dialysis.PatientTreatmentGroupAssignments(PatientID, IsCurrent, AssignedFrom DESC);

PRINT N'Patient EMR and treatment groups foundation is ready.';
