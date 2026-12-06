/*
    039 - Registry of patients treated at the center, and documents from other centers.

    core.PatientDocuments gets:
      - IsExternal          : the document comes from another center / hospital (not produced here);
      - SourceFacilityName  : which center or hospital issued it.
    Apply with: sqlcmd -f 65001 -i 039_patient_registry_external_documents.sql
*/
SET NOCOUNT ON;
GO

IF COL_LENGTH(N'core.PatientDocuments', N'IsExternal') IS NULL
    ALTER TABLE core.PatientDocuments ADD IsExternal BIT NOT NULL CONSTRAINT DF_PatientDocuments_IsExternal DEFAULT (0);
GO
IF COL_LENGTH(N'core.PatientDocuments', N'SourceFacilityName') IS NULL
    ALTER TABLE core.PatientDocuments ADD SourceFacilityName NVARCHAR(300) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientDocuments_Patient' AND object_id = OBJECT_ID(N'core.PatientDocuments'))
    CREATE INDEX IX_PatientDocuments_Patient ON core.PatientDocuments (PatientID, IsDeleted) INCLUDE (IsExternal, UploadedAt);
GO
