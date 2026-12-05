SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID(N'dialysis.trg_DialysisSessions_ApprovalCosting', N'TR') IS NOT NULL
    DROP TRIGGER dialysis.trg_DialysisSessions_ApprovalCosting;
GO

CREATE TRIGGER dialysis.trg_DialysisSessions_ApprovalCosting
ON dialysis.DialysisSessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ApprovedSessions TABLE
    (
        DialysisSessionID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        ResponsibleDoctorID INT NULL,
        TreatmentGroupID INT NULL,
        MachineID INT NULL,
        SessionDate DATE NOT NULL,
        ClosedByUserID INT NULL
    );

    DECLARE @Costs TABLE
    (
        DialysisSessionID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        ResponsibleDoctorID INT NULL,
        TreatmentGroupID INT NULL,
        MachineID INT NULL,
        SessionDate DATE NOT NULL,
        MedicationCost DECIMAL(18,4) NOT NULL,
        ConsumableCost DECIMAL(18,4) NOT NULL,
        LabCost DECIMAL(18,4) NOT NULL,
        MachineCost DECIMAL(18,4) NOT NULL,
        OperatingCost DECIMAL(18,4) NOT NULL
    );

    INSERT INTO @ApprovedSessions (DialysisSessionID, PatientID, ResponsibleDoctorID, TreatmentGroupID, MachineID, SessionDate, ClosedByUserID)
    SELECT i.DialysisSessionID, i.PatientID, i.ResponsibleDoctorID, i.TreatmentGroupID,
           i.MachineID, i.SessionDate, i.ClosedByUserID
    FROM inserted i
    INNER JOIN deleted d ON d.DialysisSessionID = i.DialysisSessionID
    WHERE i.SessionStatusID = 8
      AND ISNULL(d.SessionStatusID, 0) <> 8;

    INSERT INTO @Costs
    (DialysisSessionID, PatientID, ResponsibleDoctorID, TreatmentGroupID, MachineID, SessionDate,
     MedicationCost, ConsumableCost, LabCost, MachineCost, OperatingCost)
    SELECT s.DialysisSessionID, s.PatientID, s.ResponsibleDoctorID, s.TreatmentGroupID,
               s.MachineID, s.SessionDate,
               ISNULL((
                    SELECT SUM(CASE WHEN ISNULL(ii.ItemTypeCode, N'') IN (N'MEDICATION', N'DRUG') THEN vi.Quantity * ISNULL(vi.UnitCost, 0) ELSE 0 END)
                    FROM inventory.IssueVouchers v
                    INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID = v.IssueVoucherID
                    INNER JOIN inventory.InventoryItems ii ON ii.InventoryItemID = vi.InventoryItemID
                    WHERE v.DialysisSessionID = s.DialysisSessionID AND v.IssueStatus = N'APPROVED'
               ), 0) AS MedicationCost,
               ISNULL((
                    SELECT SUM(CASE WHEN ISNULL(ii.ItemTypeCode, N'') NOT IN (N'MEDICATION', N'DRUG') THEN vi.Quantity * ISNULL(vi.UnitCost, 0) ELSE 0 END)
                    FROM inventory.IssueVouchers v
                    INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID = v.IssueVoucherID
                    INNER JOIN inventory.InventoryItems ii ON ii.InventoryItemID = vi.InventoryItemID
                    WHERE v.DialysisSessionID = s.DialysisSessionID AND v.IssueStatus = N'APPROVED'
               ), 0) AS ConsumableCost,
               ISNULL((
                    SELECT SUM(ISNULL(lt.UnitCost, 0))
                    FROM lab.LabOrders lo
                    INNER JOIN lab.LabOrderTests lot ON lot.LabOrderID = lo.LabOrderID AND lot.TestStatus <> N'CANCELLED'
                    INNER JOIN ref.LabTests lt ON lt.LabTestID = lot.LabTestID
                    WHERE lo.DialysisSessionID = s.DialysisSessionID AND lo.OrderStatus <> N'CANCELLED'
               ), 0) AS LabCost,
               ISNULL((SELECT TOP 1 CostPerSession FROM dialysis.DialysisMachines WHERE MachineID = s.MachineID), 0) AS MachineCost,
               ISNULL((SELECT MAX(UnitCost) FROM costing.OperatingCostRates WHERE IsActive = 1 AND CostScope IN (N'SESSION', N'OVERHEAD')), 0) AS OperatingCost
        FROM @ApprovedSessions s;

    MERGE costing.SessionCostBreakdown AS target
    USING @Costs AS src
       ON target.DialysisSessionID = src.DialysisSessionID
    WHEN MATCHED THEN
        UPDATE SET
            PatientID = src.PatientID,
            DoctorStaffID = src.ResponsibleDoctorID,
            TreatmentGroupID = src.TreatmentGroupID,
            MachineID = src.MachineID,
            SessionDate = src.SessionDate,
            MedicationCost = src.MedicationCost,
            ConsumableCost = src.ConsumableCost,
            LabCost = src.LabCost,
            MachineCost = src.MachineCost,
            OperatingCost = src.OperatingCost,
            CalculatedAt = SYSDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (DialysisSessionID, PatientID, DoctorStaffID, TreatmentGroupID, MachineID, SessionDate,
                MedicationCost, ConsumableCost, LabCost, MachineCost, OperatingCost)
        VALUES (src.DialysisSessionID, src.PatientID, src.ResponsibleDoctorID, src.TreatmentGroupID, src.MachineID, src.SessionDate,
                src.MedicationCost, src.ConsumableCost, src.LabCost, src.MachineCost, src.OperatingCost);

    UPDATE ds
    SET InventoryCost = c.MedicationCost + c.ConsumableCost,
        LabCost = c.LabCost,
        MachineCost = c.MachineCost,
        TotalSessionCost = c.MedicationCost + c.ConsumableCost + c.LabCost + c.MachineCost + c.OperatingCost,
        ActualEndTime = ISNULL(ds.ActualEndTime, SYSDATETIME()),
        ClosedAt = ISNULL(ds.ClosedAt, SYSDATETIME())
    FROM dialysis.DialysisSessions ds
    INNER JOIN @Costs c ON c.DialysisSessionID = ds.DialysisSessionID;

    UPDATE logu
    SET ReleasedAt = ISNULL(logu.ReleasedAt, SYSDATETIME()),
        ReleasedByUserID = COALESCE(logu.ReleasedByUserID, a.ClosedByUserID),
        StatusAfterSessionID = 1,
        Notes = COALESCE(logu.Notes + N' - ', N'') + N'إغلاق تلقائي بعد اعتماد الجلسة'
    FROM dialysis.MachineUsageLogs logu
    INNER JOIN @ApprovedSessions a ON a.DialysisSessionID = logu.DialysisSessionID
    WHERE logu.ReleasedAt IS NULL;

    UPDATE m
    SET DeviceStatusID = 1,
        UpdatedAt = SYSDATETIME(),
        UpdatedByUserID = COALESCE(a.ClosedByUserID, m.UpdatedByUserID)
    FROM dialysis.DialysisMachines m
    INNER JOIN @ApprovedSessions a ON a.MachineID = m.MachineID
    WHERE m.DeviceStatusID = 2;

    MERGE costing.PatientMonthlyCostSummary AS target
    USING (
        SELECT PatientID, YEAR(SessionDate) AS CostYear, MONTH(SessionDate) AS CostMonth,
               COUNT(*) AS SessionsCount,
               SUM(MedicationCost) AS MedicationCost,
               SUM(ConsumableCost) AS ConsumableCost,
               SUM(LabCost) AS LabCost,
               SUM(MachineCost) AS MachineCost,
               CAST(0 AS DECIMAL(18,4)) AS MedicationBagCost,
               SUM(TotalCost) AS TotalCost
        FROM costing.SessionCostBreakdown
        WHERE PatientID IN (SELECT PatientID FROM @ApprovedSessions)
        GROUP BY PatientID, YEAR(SessionDate), MONTH(SessionDate)
    ) AS src
       ON target.PatientID = src.PatientID AND target.CostYear = src.CostYear AND target.CostMonth = src.CostMonth
    WHEN MATCHED THEN
        UPDATE SET SessionsCount = src.SessionsCount,
                   MedicationCost = src.MedicationCost,
                   ConsumableCost = src.ConsumableCost,
                   LabCost = src.LabCost,
                   MachineCost = src.MachineCost,
                   MedicationBagCost = src.MedicationBagCost,
                   CalculatedAt = SYSDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (PatientID, CostYear, CostMonth, SessionsCount, MedicationCost, ConsumableCost, LabCost, MachineCost, MedicationBagCost)
        VALUES (src.PatientID, src.CostYear, src.CostMonth, src.SessionsCount, src.MedicationCost, src.ConsumableCost, src.LabCost, src.MachineCost, src.MedicationBagCost);
END;
GO

IF OBJECT_ID(N'dialysis.trg_DialysisSessions_AttendanceAlerts', N'TR') IS NOT NULL
    DROP TRIGGER dialysis.trg_DialysisSessions_AttendanceAlerts;
GO

CREATE TRIGGER dialysis.trg_DialysisSessions_AttendanceAlerts
ON dialysis.DialysisSessions
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO alert.SystemIntegrationEvents
    (PatientID, DialysisSessionID, EventSource, EventType, EventTitle, EventDetails, SeverityCode, IsOpen, SourceRecordID)
    SELECT i.PatientID, i.DialysisSessionID, N'DIALYSIS', N'PATIENT_ABSENCE',
           N'غياب مريض عن جلسة غسيل',
           N'تم تسجيل غياب المريض عن الجلسة رقم ' + ISNULL(i.SessionNo, N''),
           CASE WHEN i.AttendanceStatusID = 5 THEN N'HIGH' ELSE N'MEDIUM' END,
           1, i.DialysisSessionID
    FROM inserted i
    LEFT JOIN deleted d ON d.DialysisSessionID = i.DialysisSessionID
    WHERE i.AttendanceStatusID IN (4,5)
      AND ISNULL(d.AttendanceStatusID, 0) <> i.AttendanceStatusID
      AND NOT EXISTS (
          SELECT 1 FROM alert.SystemIntegrationEvents e
          WHERE e.EventSource = N'DIALYSIS'
            AND e.EventType = N'PATIENT_ABSENCE'
            AND e.SourceRecordID = i.DialysisSessionID
      );
END;
GO

IF OBJECT_ID(N'lab.trg_LabResults_PositiveInfectionSync', N'TR') IS NOT NULL
    DROP TRIGGER lab.trg_LabResults_PositiveInfectionSync;
GO

CREATE TRIGGER lab.trg_LabResults_PositiveInfectionSync
ON lab.LabResults
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Resolved TABLE
    (
        LabResultID BIGINT NOT NULL,
        LabOrderID BIGINT NULL,
        PatientID INT NOT NULL,
        DialysisSessionID BIGINT NULL,
        TextValue NVARCHAR(500) NULL,
        TestCode NVARCHAR(50) NOT NULL,
        InfectionCode NVARCHAR(50) NOT NULL,
        InfectionTypeID TINYINT NOT NULL
    );

    INSERT INTO @Resolved (LabResultID, LabOrderID, PatientID, DialysisSessionID, TextValue, TestCode, InfectionCode, InfectionTypeID)
    SELECT p.LabResultID, p.LabOrderID, p.PatientID, p.DialysisSessionID, p.TextValue, p.TestCode, p.InfectionCode, it.InfectionTypeID
    FROM
    (
        SELECT i.LabResultID, i.LabOrderID, i.PatientID, i.DialysisSessionID, i.TextValue,
               lt.TestCode,
               CASE
                   WHEN UPPER(lt.TestCode) LIKE N'%HIV%' THEN N'HIV_POSITIVE'
                   WHEN UPPER(lt.TestCode) LIKE N'%HBV%' OR UPPER(lt.TestCode) LIKE N'%HBSAG%' THEN N'HBV_POSITIVE'
                   WHEN UPPER(lt.TestCode) LIKE N'%HCV%' THEN N'HCV_POSITIVE'
               END AS InfectionCode
        FROM inserted i
        INNER JOIN ref.LabTests lt ON lt.LabTestID = i.LabTestID
        WHERE (
              UPPER(ISNULL(i.TextValue, N'')) LIKE N'%POSITIVE%'
           OR ISNULL(i.TextValue, N'') LIKE N'%موجب%'
           OR ISNULL(i.TextValue, N'') LIKE N'%+%'
        )
          AND (
              UPPER(lt.TestCode) LIKE N'%HIV%'
           OR UPPER(lt.TestCode) LIKE N'%HBV%'
           OR UPPER(lt.TestCode) LIKE N'%HBSAG%'
           OR UPPER(lt.TestCode) LIKE N'%HCV%'
          )
    ) p
    INNER JOIN ref.InfectionTypes it ON it.InfectionCode = p.InfectionCode
    WHERE p.InfectionCode IS NOT NULL;

    UPDATE cp
    SET CurrentInfectionTypeID = r.InfectionTypeID,
        UpdatedAt = SYSDATETIME()
    FROM core.Patients cp
    INNER JOIN @Resolved r ON r.PatientID = cp.PatientID;

    INSERT INTO infection.PatientInfectionHistory
    (PatientID, InfectionTypeID, TestDate, ResultText, EffectiveFrom, Notes, RecordedByUserID, SourceType,
     SourceTable, SourceRecordID, LabOrderID, LabResultID, ChangeReason, CreatedByUserID)
    SELECT r.PatientID, r.InfectionTypeID, CONVERT(date, GETDATE()), r.TextValue, CONVERT(date, GETDATE()),
           N'تحديث تلقائي من نتيجة مختبر موجبة', NULL, N'LAB_RESULT',
           N'lab.LabResults', r.LabResultID, r.LabOrderID, r.LabResultID,
           N'نتيجة عدوى موجبة', NULL
    FROM @Resolved r
    WHERE NOT EXISTS (
        SELECT 1 FROM infection.PatientInfectionHistory h
        WHERE h.LabResultID = r.LabResultID
    );

    INSERT INTO alert.SystemIntegrationEvents
    (PatientID, DialysisSessionID, EventSource, EventType, EventTitle, EventDetails, SeverityCode, IsOpen, SourceRecordID)
    SELECT r.PatientID, r.DialysisSessionID, N'LAB', N'POSITIVE_INFECTION',
           N'نتيجة عدوى موجبة',
           N'تم اعتماد أو حفظ نتيجة موجبة لتحليل ' + r.TestCode + N': ' + ISNULL(r.TextValue, N''),
           N'CRITICAL', 1, r.LabResultID
    FROM @Resolved r
    WHERE NOT EXISTS (
        SELECT 1 FROM alert.SystemIntegrationEvents e
        WHERE e.EventSource = N'LAB'
          AND e.EventType = N'POSITIVE_INFECTION'
          AND e.SourceRecordID = r.LabResultID
    );
END;
GO

IF OBJECT_ID(N'dialysis.trg_BlockSessionReadingsAfterApproval', N'TR') IS NOT NULL DROP TRIGGER dialysis.trg_BlockSessionReadingsAfterApproval;
GO
CREATE TRIGGER dialysis.trg_BlockSessionReadingsAfterApproval ON dialysis.SessionReadings AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1 FROM (
            SELECT DialysisSessionID FROM inserted
            UNION
            SELECT DialysisSessionID FROM deleted
        ) x INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=x.DialysisSessionID
        WHERE ds.SessionStatusID = 8
    )
    BEGIN
        RAISERROR(N'لا يمكن تعديل قراءات جلسة معتمدة ومغلقة.', 16, 1);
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
        SELECT 1 FROM (
            SELECT DialysisSessionID FROM inserted
            UNION
            SELECT DialysisSessionID FROM deleted
        ) x INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=x.DialysisSessionID
        WHERE ds.SessionStatusID = 8
    )
    BEGIN
        RAISERROR(N'لا يمكن تعديل أدوية جلسة معتمدة ومغلقة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

IF OBJECT_ID(N'lab.trg_BlockLabOrdersAfterSessionApproval', N'TR') IS NOT NULL DROP TRIGGER lab.trg_BlockLabOrdersAfterSessionApproval;
GO
CREATE TRIGGER lab.trg_BlockLabOrdersAfterSessionApproval ON lab.LabOrders AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1 FROM (
            SELECT DialysisSessionID FROM inserted WHERE DialysisSessionID IS NOT NULL
            UNION
            SELECT DialysisSessionID FROM deleted WHERE DialysisSessionID IS NOT NULL
        ) x INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=x.DialysisSessionID
        WHERE ds.SessionStatusID = 8
    )
    BEGIN
        RAISERROR(N'لا يمكن تعديل أو إضافة طلبات مختبر لجلسة معتمدة ومغلقة.', 16, 1);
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
        SELECT 1 FROM (
            SELECT DialysisSessionID FROM inserted WHERE DialysisSessionID IS NOT NULL
            UNION
            SELECT DialysisSessionID FROM deleted WHERE DialysisSessionID IS NOT NULL
        ) x INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=x.DialysisSessionID
        WHERE ds.SessionStatusID = 8
    )
    BEGIN
        RAISERROR(N'لا يمكن تعديل أو إضافة صرف مخزني لجلسة معتمدة ومغلقة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_Patients_Search_Enterprise' AND object_id=OBJECT_ID(N'core.Patients'))
    CREATE INDEX IX_Patients_Search_Enterprise ON core.Patients (PatientStatusID, CityID, CurrentTreatmentGroupID, CurrentInfectionTypeID) INCLUDE (MedicalRecordNo, RegistrationNo, FullNameAr, NationalNo, MobileNo, SupervisingDoctorID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_DialysisSessions_Day_Status' AND object_id=OBJECT_ID(N'dialysis.DialysisSessions'))
    CREATE INDEX IX_DialysisSessions_Day_Status ON dialysis.DialysisSessions (SessionDate, SessionStatusID, AttendanceStatusID) INCLUDE (PatientID, TreatmentGroupID, MachineID, ResponsibleDoctorID, ShiftTypeID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_LabOrders_Status_Date' AND object_id=OBJECT_ID(N'lab.LabOrders'))
    CREATE INDEX IX_LabOrders_Status_Date ON lab.LabOrders (OrderStatus, OrderedAt) INCLUDE (PatientID, DialysisSessionID, PriorityCode, LabOrderNo);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_LabResults_Critical' AND object_id=OBJECT_ID(N'lab.LabResults'))
    CREATE INDEX IX_LabResults_Critical ON lab.LabResults (IsCritical, ResultDate) INCLUDE (PatientID, LabOrderID, LabTestID, TextValue, ResultStatus);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_StockMovements_Balance' AND object_id=OBJECT_ID(N'inventory.StockMovements'))
    CREATE INDEX IX_StockMovements_Balance ON inventory.StockMovements (InventoryItemID, InventoryLocationID, InventoryBatchID) INCLUDE (QuantityIn, QuantityOut, UnitCost, MovementDate);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_AuditLogs_Search' AND object_id=OBJECT_ID(N'audit.AuditLogs'))
    CREATE INDEX IX_AuditLogs_Search ON audit.AuditLogs (CreatedAt, UserID, ActionName) INCLUDE (EntityName, EntityID, PatientID, DialysisSessionID, VoucherNo);
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode=N'SESSION.NURSING')
BEGIN
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, IsActive, RequiresAudit, SortOrder)
    VALUES (N'SESSION.NURSING', N'تسجيل قراءات التمريض أثناء الجلسة', N'Record nursing dialysis readings', N'SESSION', N'CREATE', 1, 1, 35);
END;
GO

DECLARE @AdminRoleID INT = (SELECT TOP 1 RoleID FROM sec.Roles WHERE RoleCode=N'ADMIN');
IF @AdminRoleID IS NOT NULL
BEGIN
    INSERT INTO sec.RolePermissions (RoleID, PermissionID)
    SELECT @AdminRoleID, p.PermissionID
    FROM sec.Permissions p
    WHERE p.IsActive=1
      AND NOT EXISTS (
          SELECT 1 FROM sec.RolePermissions rp
          WHERE rp.RoleID=@AdminRoleID AND rp.PermissionID=p.PermissionID
      );
END;
GO
