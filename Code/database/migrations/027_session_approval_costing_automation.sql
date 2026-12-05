SET NOCOUNT ON;

IF OBJECT_ID(N'dialysis.trg_DialysisSessions_ApprovalCosting', N'TR') IS NOT NULL
    DROP TRIGGER dialysis.trg_DialysisSessions_ApprovalCosting;
GO

CREATE TRIGGER dialysis.trg_DialysisSessions_ApprovalCosting
ON dialysis.DialysisSessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH ApprovedSessions AS
    (
        SELECT i.DialysisSessionID, i.PatientID, i.ResponsibleDoctorID, i.TreatmentGroupID,
               i.MachineID, i.SessionDate
        FROM inserted i
        INNER JOIN deleted d ON d.DialysisSessionID = i.DialysisSessionID
        WHERE i.SessionStatusID = 8
          AND ISNULL(d.SessionStatusID, 0) <> 8
    ),
    Costs AS
    (
        SELECT s.DialysisSessionID, s.PatientID, s.ResponsibleDoctorID, s.TreatmentGroupID,
               s.MachineID, s.SessionDate,
               ISNULL((
                    SELECT SUM(ii.Quantity * ISNULL(ii.UnitCost, 0))
                    FROM inventory.IssueVouchers v
                    INNER JOIN inventory.IssueVoucherItems ii ON ii.IssueVoucherID = v.IssueVoucherID
                    WHERE v.DialysisSessionID = s.DialysisSessionID
                      AND v.IssueStatus = N'APPROVED'
               ), 0) AS MedicationCost,
               ISNULL((
                    SELECT COUNT(*) * 5
                    FROM lab.LabOrders lo
                    INNER JOIN lab.LabOrderTests lot ON lot.LabOrderID = lo.LabOrderID
                    WHERE lo.DialysisSessionID = s.DialysisSessionID
               ), 0) AS LabCost,
               ISNULL((SELECT MAX(UnitCost) FROM costing.OperatingCostRates WHERE IsActive = 1 AND CostScope IN (N'MACHINE', N'MACHINE_HOUR')), 0) AS MachineCost,
               ISNULL((SELECT MAX(UnitCost) FROM costing.OperatingCostRates WHERE IsActive = 1 AND CostScope IN (N'SESSION', N'OVERHEAD')), 0) AS OperatingCost
        FROM ApprovedSessions s
    )
    INSERT INTO costing.SessionCostBreakdown
    (DialysisSessionID, PatientID, DoctorStaffID, TreatmentGroupID, MachineID, SessionDate,
     MedicationCost, ConsumableCost, LabCost, MachineCost, OperatingCost)
    SELECT c.DialysisSessionID, c.PatientID, c.ResponsibleDoctorID, c.TreatmentGroupID, c.MachineID, c.SessionDate,
           c.MedicationCost, 0, c.LabCost, c.MachineCost, c.OperatingCost
    FROM Costs c
    WHERE NOT EXISTS (
        SELECT 1 FROM costing.SessionCostBreakdown old
        WHERE old.DialysisSessionID = c.DialysisSessionID
    );

    UPDATE ds
    SET InventoryCost = c.MedicationCost,
        LabCost = c.LabCost,
        MachineCost = c.MachineCost,
        TotalSessionCost = c.MedicationCost + c.LabCost + c.MachineCost + c.OperatingCost
    FROM dialysis.DialysisSessions ds
    INNER JOIN Costs c ON c.DialysisSessionID = ds.DialysisSessionID;
END;
GO
