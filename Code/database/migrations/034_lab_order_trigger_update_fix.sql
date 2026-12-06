/*
  034 - Lab order trigger: block DELETE only, not every UPDATE.

  lab.trg_BlockLabOrdersAfterSessionApproval was written to stop deleting a lab order linked to a
  completed, absent or cancelled session. Its second check read the "deleted" table, which SQL Server
  also fills on UPDATE, so after a session closed the laboratory could not save, approve or correct any
  result of that order (the order status update was rolled back with the delete message).

  The trigger is recreated with the delete check limited to real deletions. Safe to run more than once.
*/
SET NOCOUNT ON;
GO

IF OBJECT_ID(N'lab.trg_BlockLabOrdersAfterSessionApproval', N'TR') IS NOT NULL
    DROP TRIGGER lab.trg_BlockLabOrdersAfterSessionApproval;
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

    IF NOT EXISTS (SELECT 1 FROM inserted)
       AND EXISTS (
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
