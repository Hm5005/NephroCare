USE [NephroCareSys];
GO

SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM ref.DialysisSessionStatuses WHERE SessionStatusID = 9)
BEGIN
    INSERT INTO ref.DialysisSessionStatuses (SessionStatusID, StatusCode, StatusNameAr, StatusNameEn, IsClosed, IsActive)
    VALUES (9, N'ABSENT', N'غياب', N'Absent', 1, 1);
END
GO

UPDATE ref.DialysisSessionStatuses
SET StatusCode = N'ABSENT',
    StatusNameAr = N'غياب',
    StatusNameEn = N'Absent',
    IsClosed = 1,
    IsActive = 1
WHERE SessionStatusID = 9;
GO

UPDATE ref.DialysisSessionStatuses
SET StatusCode = N'PLANNED',
    StatusNameAr = N'غير نشط',
    StatusNameEn = N'Scheduled / Inactive',
    IsClosed = 0,
    IsActive = 1
WHERE SessionStatusID = 1;
GO

UPDATE ref.DialysisSessionStatuses
SET StatusCode = N'OPEN',
    StatusNameAr = N'مفتوحة',
    StatusNameEn = N'Open',
    IsClosed = 0,
    IsActive = 1
WHERE SessionStatusID = 6;
GO

UPDATE ref.DialysisSessionStatuses
SET StatusNameAr = N'مكتملة',
    StatusNameEn = N'Completed',
    IsClosed = 1,
    IsActive = 1
WHERE SessionStatusID = 8;
GO

UPDATE ref.DialysisSessionStatuses
SET StatusNameAr = N'ملغاة',
    StatusNameEn = N'Cancelled',
    IsClosed = 1,
    IsActive = 1
WHERE SessionStatusID = 4;
GO

UPDATE ref.PatientAttendanceStatuses SET StatusNameAr = N'غير نشط / مجدول' WHERE AttendanceStatusID = 1;
UPDATE ref.PatientAttendanceStatuses SET StatusNameAr = N'حضر' WHERE AttendanceStatusID = 2;
UPDATE ref.PatientAttendanceStatuses SET StatusNameAr = N'أكمل الجلسة' WHERE AttendanceStatusID = 3;
UPDATE ref.PatientAttendanceStatuses SET StatusNameAr = N'غائب بعذر' WHERE AttendanceStatusID = 4;
UPDATE ref.PatientAttendanceStatuses SET StatusNameAr = N'غائب بدون عذر' WHERE AttendanceStatusID = 5;
UPDATE ref.PatientAttendanceStatuses SET StatusNameAr = N'ملغاة / أعيدت جدولتها' WHERE AttendanceStatusID = 6;
UPDATE ref.PatientAttendanceStatuses SET StatusNameAr = N'جلسة طارئة' WHERE AttendanceStatusID = 7;
GO

IF OBJECT_ID(N'dialysis.trg_BlockSessionReadingsAfterApproval', N'TR') IS NOT NULL DROP TRIGGER dialysis.trg_BlockSessionReadingsAfterApproval;
GO
CREATE TRIGGER dialysis.trg_BlockSessionReadingsAfterApproval ON dialysis.SessionReadings AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT DialysisSessionID FROM inserted
            UNION
            SELECT DialysisSessionID FROM deleted
        ) x
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = x.DialysisSessionID
        WHERE ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن إدخال أو تعديل قراءات التمريض إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

IF OBJECT_ID(N'dialysis.trg_BlockSessionMedicationsAfterApproval', N'TR') IS NOT NULL DROP TRIGGER dialysis.trg_BlockSessionMedicationsAfterApproval;
GO
CREATE TRIGGER dialysis.trg_BlockSessionMedicationsAfterApproval ON dialysis.SessionMedications AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT DialysisSessionID FROM inserted
            UNION
            SELECT DialysisSessionID FROM deleted
        ) x
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = x.DialysisSessionID
        WHERE ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن إدخال أو تعديل أدوية الجلسة إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

IF OBJECT_ID(N'lab.trg_BlockLabOrdersAfterSessionApproval', N'TR') IS NOT NULL DROP TRIGGER lab.trg_BlockLabOrdersAfterSessionApproval;
GO
CREATE TRIGGER lab.trg_BlockLabOrdersAfterSessionApproval ON lab.LabOrders AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF (
        NOT EXISTS (SELECT 1 FROM deleted)
        OR UPDATE(DialysisSessionID)
    )
    AND EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = i.DialysisSessionID
        WHERE i.DialysisSessionID IS NOT NULL
          AND ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن ربط طلب تحليل بجلسة إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    IF EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = d.DialysisSessionID
        WHERE d.DialysisSessionID IS NOT NULL
          AND ds.SessionStatusID IN (8, 9, 4)
    )
    BEGIN
        RAISERROR(N'لا يمكن حذف طلب تحليل مرتبط بجلسة مكتملة أو غياب أو ملغاة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

IF OBJECT_ID(N'inventory.trg_BlockIssueVouchersAfterSessionApproval', N'TR') IS NOT NULL DROP TRIGGER inventory.trg_BlockIssueVouchersAfterSessionApproval;
GO
CREATE TRIGGER inventory.trg_BlockIssueVouchersAfterSessionApproval ON inventory.IssueVouchers AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT DialysisSessionID FROM inserted WHERE DialysisSessionID IS NOT NULL
            UNION
            SELECT DialysisSessionID FROM deleted WHERE DialysisSessionID IS NOT NULL
        ) x
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = x.DialysisSessionID
        WHERE ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن إنشاء أو تعديل صرف مخزني مرتبط بجلسة إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_DialysisSessions_Today_StateMachine' AND object_id=OBJECT_ID(N'dialysis.DialysisSessions'))
    CREATE INDEX IX_DialysisSessions_Today_StateMachine
    ON dialysis.DialysisSessions (SessionDate, SessionStatusID, ShiftTypeID, TreatmentGroupID)
    INCLUDE (PatientID, MachineID, BedID, AttendanceStatusID, ResponsibleDoctorID, PlannedStartTime, ActualStartTime, ActualEndTime);
GO
