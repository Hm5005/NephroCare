SET NOCOUNT ON;

IF COL_LENGTH('dialysis.TreatmentGroups', 'GroupStartDate') IS NULL
BEGIN
    ALTER TABLE dialysis.TreatmentGroups ADD GroupStartDate date NULL;
END
GO

IF OBJECT_ID('dialysis.PatientDailyAttendance', 'U') IS NULL
BEGIN
    CREATE TABLE dialysis.PatientDailyAttendance
    (
        PatientDailyAttendanceID bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_PatientDailyAttendance PRIMARY KEY,
        AttendanceDate date NOT NULL,
        PatientID int NOT NULL,
        TreatmentGroupID int NOT NULL,
        DoctorStaffID int NULL,
        ShiftTypeID tinyint NULL,
        PlannedStartTime datetime2 NULL,
        PlannedEndTime datetime2 NULL,
        AttendanceStatusCode nvarchar(30) NOT NULL CONSTRAINT DF_PatientDailyAttendance_Status DEFAULT (N'PENDING'),
        DialysisSessionID bigint NULL,
        AbsenceReason nvarchar(500) NULL,
        AttendanceNote nvarchar(500) NULL,
        MarkedAt datetime2 NULL,
        MarkedByUserID int NULL,
        CreatedAt datetime2 NOT NULL CONSTRAINT DF_PatientDailyAttendance_CreatedAt DEFAULT (SYSDATETIME()),
        CreatedByUserID int NULL,
        UpdatedAt datetime2 NULL,
        UpdatedByUserID int NULL,
        CONSTRAINT UQ_PatientDailyAttendance_DatePatient UNIQUE (AttendanceDate, PatientID),
        CONSTRAINT FK_PatientDailyAttendance_Patient FOREIGN KEY (PatientID) REFERENCES core.Patients(PatientID),
        CONSTRAINT FK_PatientDailyAttendance_Group FOREIGN KEY (TreatmentGroupID) REFERENCES dialysis.TreatmentGroups(TreatmentGroupID),
        CONSTRAINT FK_PatientDailyAttendance_Doctor FOREIGN KEY (DoctorStaffID) REFERENCES core.Staff(StaffID),
        CONSTRAINT FK_PatientDailyAttendance_Session FOREIGN KEY (DialysisSessionID) REFERENCES dialysis.DialysisSessions(DialysisSessionID)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_PatientDailyAttendance_DateStatus' AND object_id = OBJECT_ID('dialysis.PatientDailyAttendance'))
BEGIN
    CREATE INDEX IX_PatientDailyAttendance_DateStatus ON dialysis.PatientDailyAttendance (AttendanceDate, AttendanceStatusCode, TreatmentGroupID, DoctorStaffID);
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_PatientDailyAttendance_Session' AND object_id = OBJECT_ID('dialysis.PatientDailyAttendance'))
BEGIN
    CREATE INDEX IX_PatientDailyAttendance_Session ON dialysis.PatientDailyAttendance (DialysisSessionID);
END
GO

UPDATE ref.DialysisSessionStatuses
SET StatusNameAr = N'بانتظار الحضور', StatusNameEn = N'Waiting Attendance'
WHERE SessionStatusID = 1 AND StatusCode = N'PLANNED';

UPDATE ref.DialysisSessionStatuses
SET StatusNameAr = N'منتهية', StatusNameEn = N'Ended'
WHERE SessionStatusID = 8 AND StatusCode = N'APPROVED';
GO
