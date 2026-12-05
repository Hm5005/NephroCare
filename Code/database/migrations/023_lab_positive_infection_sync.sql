SET NOCOUNT ON;

IF COL_LENGTH('infection.PatientInfectionHistory', 'SourceType') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD SourceType NVARCHAR(30) NULL;

IF COL_LENGTH('infection.PatientInfectionHistory', 'SourceTable') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD SourceTable NVARCHAR(128) NULL;

IF COL_LENGTH('infection.PatientInfectionHistory', 'SourceRecordID') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD SourceRecordID BIGINT NULL;

IF COL_LENGTH('infection.PatientInfectionHistory', 'LabOrderID') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD LabOrderID BIGINT NULL;

IF COL_LENGTH('infection.PatientInfectionHistory', 'LabResultID') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD LabResultID BIGINT NULL;

IF COL_LENGTH('infection.PatientInfectionHistory', 'ChangeReason') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD ChangeReason NVARCHAR(500) NULL;

IF COL_LENGTH('infection.PatientInfectionHistory', 'ApprovedByStaffID') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD ApprovedByStaffID INT NULL;

IF COL_LENGTH('infection.PatientInfectionHistory', 'CreatedByUserID') IS NULL
    ALTER TABLE infection.PatientInfectionHistory ADD CreatedByUserID INT NULL;

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_PatientInfectionHistory_LabResult'
      AND object_id = OBJECT_ID('infection.PatientInfectionHistory')
)
BEGIN
    CREATE INDEX IX_PatientInfectionHistory_LabResult
    ON infection.PatientInfectionHistory(PatientID, LabResultID, InfectionTypeID);
END;
