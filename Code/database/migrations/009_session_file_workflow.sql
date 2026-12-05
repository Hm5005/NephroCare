USE NephroCareSys;
GO

UPDATE ref.PatientStatuses SET StatusNameAr = N'نشط' WHERE StatusCode = N'ACTIVE';
UPDATE ref.PatientStatuses SET StatusNameAr = N'غير نشط' WHERE StatusCode = N'INACTIVE';
UPDATE ref.PatientStatuses SET StatusNameAr = N'محول' WHERE StatusCode = N'TRANSFERRED';
UPDATE ref.PatientStatuses SET StatusNameAr = N'متوفى' WHERE StatusCode = N'DECEASED';

UPDATE ref.DialysisSessionStatuses SET StatusNameAr = N'مجدولة' WHERE StatusCode = N'PLANNED';
UPDATE ref.DialysisSessionStatuses SET StatusNameAr = N'قيد التنفيذ' WHERE StatusCode = N'IN_PROGRESS';
UPDATE ref.DialysisSessionStatuses SET StatusNameAr = N'مكتملة' WHERE StatusCode = N'COMPLETED';
UPDATE ref.DialysisSessionStatuses SET StatusNameAr = N'ملغاة' WHERE StatusCode = N'CANCELLED';
UPDATE ref.DialysisSessionStatuses SET StatusNameAr = N'إيقاف طارئ' WHERE StatusCode = N'EMERGENCY_STOP';

UPDATE ref.ShiftTypes SET ShiftNameAr = N'الفترة الصباحية' WHERE ShiftCode = N'MORNING';
UPDATE ref.ShiftTypes SET ShiftNameAr = N'فترة الظهيرة' WHERE ShiftCode = N'MIDDAY';
UPDATE ref.ShiftTypes SET ShiftNameAr = N'الفترة المسائية' WHERE ShiftCode = N'EVENING';

UPDATE ref.InfectionTypes SET InfectionNameAr = N'سلبي' WHERE InfectionCode = N'NEGATIVE';
UPDATE ref.InfectionTypes SET InfectionNameAr = N'التهاب كبدي B' WHERE InfectionCode = N'HBV_POSITIVE';
UPDATE ref.InfectionTypes SET InfectionNameAr = N'التهاب كبدي C' WHERE InfectionCode = N'HCV_POSITIVE';
UPDATE ref.InfectionTypes SET InfectionNameAr = N'فيروس HIV' WHERE InfectionCode = N'HIV_POSITIVE';

UPDATE ref.MedicationRoutes SET RouteNameAr = N'وريدي' WHERE RouteCode = N'IV';
UPDATE ref.MedicationRoutes SET RouteNameAr = N'عن طريق الفم' WHERE RouteCode = N'PO';
UPDATE ref.MedicationRoutes SET RouteNameAr = N'تحت الجلد' WHERE RouteCode = N'SC';
UPDATE ref.MedicationRoutes SET RouteNameAr = N'عضلي' WHERE RouteCode = N'IM';
UPDATE ref.MedicationRoutes SET RouteNameAr = N'عبر خط الغسيل' WHERE RouteCode = N'DIALYSIS_LINE';
GO

IF COL_LENGTH('dialysis.DialysisSessions', 'InfectionTypeID') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD InfectionTypeID TINYINT NOT NULL CONSTRAINT DF_DialysisSessions_InfectionType DEFAULT(1);
GO

IF COL_LENGTH('dialysis.DialysisSessions', 'WeeklySessionCount') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD WeeklySessionCount TINYINT NULL;
GO

IF COL_LENGTH('dialysis.DialysisSessions', 'ScheduledDays') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD ScheduledDays NVARCHAR(100) NULL;
GO

IF COL_LENGTH('dialysis.DialysisSessions', 'TreatmentPlanText') IS NULL
    ALTER TABLE dialysis.DialysisSessions ADD TreatmentPlanText NVARCHAR(2000) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_DialysisSessions_InfectionType')
    ALTER TABLE dialysis.DialysisSessions ADD CONSTRAINT FK_DialysisSessions_InfectionType FOREIGN KEY (InfectionTypeID) REFERENCES ref.InfectionTypes(InfectionTypeID);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_DialysisSessions_Patient_Date' AND object_id = OBJECT_ID(N'dialysis.DialysisSessions'))
    CREATE INDEX IX_DialysisSessions_Patient_Date ON dialysis.DialysisSessions(PatientID, SessionDate DESC);
GO
