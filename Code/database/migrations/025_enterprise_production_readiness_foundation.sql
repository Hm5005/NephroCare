SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'costing') EXEC(N'CREATE SCHEMA costing');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'reporting') EXEC(N'CREATE SCHEMA reporting');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'scheduling') EXEC(N'CREATE SCHEMA scheduling');

/* 1) EMR: status approvals, addresses, transfers, external referrals */
IF COL_LENGTH('core.PatientStatusHistory', 'RequiresApproval') IS NULL
    ALTER TABLE core.PatientStatusHistory ADD RequiresApproval BIT NOT NULL CONSTRAINT DF_PatientStatusHistory_RequiresApproval DEFAULT(0);
IF COL_LENGTH('core.PatientStatusHistory', 'ApprovedByUserID') IS NULL
    ALTER TABLE core.PatientStatusHistory ADD ApprovedByUserID INT NULL;
IF COL_LENGTH('core.PatientStatusHistory', 'ApprovedAt') IS NULL
    ALTER TABLE core.PatientStatusHistory ADD ApprovedAt DATETIME2 NULL;
IF COL_LENGTH('core.PatientStatusHistory', 'ApprovalNotes') IS NULL
    ALTER TABLE core.PatientStatusHistory ADD ApprovalNotes NVARCHAR(500) NULL;
IF COL_LENGTH('core.PatientStatusHistory', 'AttachmentDocumentID') IS NULL
    ALTER TABLE core.PatientStatusHistory ADD AttachmentDocumentID INT NULL;

IF OBJECT_ID('core.PatientAddressHistory','U') IS NULL
BEGIN
    CREATE TABLE core.PatientAddressHistory
    (
        PatientAddressHistoryID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        CityID INT NULL,
        CityName NVARCHAR(150) NULL,
        GeographicRegionID INT NULL,
        RegionName NVARCHAR(150) NULL,
        AddressText NVARCHAR(500) NULL,
        DistanceKm DECIMAL(10,2) NULL,
        SourceFacilityID INT NULL,
        SourceFacilityName NVARCHAR(200) NULL,
        IsCurrent BIT NOT NULL CONSTRAINT DF_PatientAddressHistory_IsCurrent DEFAULT(1),
        EffectiveFrom DATE NOT NULL CONSTRAINT DF_PatientAddressHistory_EffectiveFrom DEFAULT(CONVERT(date,GETDATE())),
        EffectiveTo DATE NULL,
        Notes NVARCHAR(500) NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_PatientAddressHistory_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('core.PatientTransferHistory','U') IS NULL
BEGIN
    CREATE TABLE core.PatientTransferHistory
    (
        PatientTransferHistoryID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        FromDoctorStaffID INT NULL,
        ToDoctorStaffID INT NULL,
        FromTreatmentGroupID INT NULL,
        ToTreatmentGroupID INT NULL,
        TransferDate DATETIME2 NOT NULL CONSTRAINT DF_PatientTransferHistory_TransferDate DEFAULT(SYSDATETIME()),
        TransferReason NVARCHAR(500) NULL,
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2 NULL,
        AttachmentDocumentID INT NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_PatientTransferHistory_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('core.PatientReferralSources','U') IS NULL
BEGIN
    CREATE TABLE core.PatientReferralSources
    (
        PatientReferralSourceID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        ReferralSourceType NVARCHAR(50) NOT NULL,
        SourceCityID INT NULL,
        SourceCityName NVARCHAR(150) NULL,
        SourceFacilityID INT NULL,
        SourceFacilityName NVARCHAR(200) NULL,
        ReferralDate DATE NULL,
        ReferralReason NVARCHAR(500) NULL,
        IsCurrent BIT NOT NULL CONSTRAINT DF_PatientReferralSources_IsCurrent DEFAULT(1),
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_PatientReferralSources_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

/* 2) Sessions: structured complications, shift close, rescheduling */
IF OBJECT_ID('ref.SessionComplicationTypes','U') IS NULL
BEGIN
    CREATE TABLE ref.SessionComplicationTypes
    (
        SessionComplicationTypeID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        ComplicationCode NVARCHAR(50) NOT NULL UNIQUE,
        ComplicationNameAr NVARCHAR(150) NOT NULL,
        ComplicationNameEn NVARCHAR(150) NULL,
        DefaultSeverityID TINYINT NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_SessionComplicationTypes_IsActive DEFAULT(1)
    );
END;

IF NOT EXISTS (SELECT 1 FROM ref.SessionComplicationTypes WHERE ComplicationCode=N'HYPOTENSION')
INSERT INTO ref.SessionComplicationTypes (ComplicationCode,ComplicationNameAr,ComplicationNameEn) VALUES
(N'HYPOTENSION',N'هبوط ضغط',N'Hypotension'),
(N'CONVULSIONS',N'تشنجات',N'Convulsions'),
(N'BLEEDING',N'نزيف',N'Bleeding'),
(N'DYSPNEA',N'ضيق تنفس',N'Dyspnea'),
(N'EMERGENCY_STOP',N'توقف الجلسة',N'Emergency Stop'),
(N'EMERGENCY_INTERVENTION',N'تدخل طارئ',N'Emergency Intervention'),
(N'CRAMPS',N'تقلصات',N'Cramps'),
(N'CHEST_PAIN',N'ألم صدر',N'Chest Pain');

IF OBJECT_ID('dialysis.SessionComplications','U') IS NULL
BEGIN
    CREATE TABLE dialysis.SessionComplications
    (
        SessionComplicationID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        DialysisSessionID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        ComplicationTypeID INT NOT NULL,
        OccurredAt DATETIME2 NOT NULL CONSTRAINT DF_SessionComplications_OccurredAt DEFAULT(SYSDATETIME()),
        SeverityID TINYINT NULL,
        DescriptionText NVARCHAR(1000) NULL,
        ActionTaken NVARCHAR(1000) NULL,
        DoctorNotified BIT NOT NULL CONSTRAINT DF_SessionComplications_DoctorNotified DEFAULT(0),
        RecordedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_SessionComplications_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('dialysis.DailyShiftClosures','U') IS NULL
BEGIN
    CREATE TABLE dialysis.DailyShiftClosures
    (
        DailyShiftClosureID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        ClosureDate DATE NOT NULL,
        ShiftTypeID TINYINT NULL,
        TreatmentGroupID INT NULL,
        TotalScheduled INT NOT NULL CONSTRAINT DF_DailyShiftClosures_TotalScheduled DEFAULT(0),
        TotalPresent INT NOT NULL CONSTRAINT DF_DailyShiftClosures_TotalPresent DEFAULT(0),
        TotalAbsent INT NOT NULL CONSTRAINT DF_DailyShiftClosures_TotalAbsent DEFAULT(0),
        TotalLate INT NOT NULL CONSTRAINT DF_DailyShiftClosures_TotalLate DEFAULT(0),
        TotalCompleted INT NOT NULL CONSTRAINT DF_DailyShiftClosures_TotalCompleted DEFAULT(0),
        Notes NVARCHAR(1000) NULL,
        ClosedByUserID INT NULL,
        ClosedAt DATETIME2 NOT NULL CONSTRAINT DF_DailyShiftClosures_ClosedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT UQ_DailyShiftClosures UNIQUE(ClosureDate, ShiftTypeID, TreatmentGroupID)
    );
END;

IF OBJECT_ID('dialysis.SessionRescheduleRequests','U') IS NULL
BEGIN
    CREATE TABLE dialysis.SessionRescheduleRequests
    (
        SessionRescheduleRequestID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        OriginalDialysisSessionID BIGINT NULL,
        OriginalDate DATE NOT NULL,
        NewDate DATE NOT NULL,
        NewShiftTypeID TINYINT NULL,
        NewMachineID INT NULL,
        RequestReason NVARCHAR(500) NULL,
        RequestStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_SessionRescheduleRequests_Status DEFAULT(N'DRAFT'),
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2 NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_SessionRescheduleRequests_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

/* 3) Treatment groups and scheduling exceptions */
IF OBJECT_ID('dialysis.TreatmentGroupScheduleExceptions','U') IS NULL
BEGIN
    CREATE TABLE dialysis.TreatmentGroupScheduleExceptions
    (
        TreatmentGroupScheduleExceptionID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        TreatmentGroupID INT NOT NULL,
        ExceptionDate DATE NOT NULL,
        ExceptionType NVARCHAR(30) NOT NULL,
        ReplacementDate DATE NULL,
        ReplacementShiftTypeID TINYINT NULL,
        ReasonText NVARCHAR(500) NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_TreatmentGroupScheduleExceptions_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('dialysis.PatientTemporarySessionPlans','U') IS NULL
BEGIN
    CREATE TABLE dialysis.PatientTemporarySessionPlans
    (
        PatientTemporarySessionPlanID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        FromDate DATE NOT NULL,
        ToDate DATE NOT NULL,
        WeeklySessionCount TINYINT NOT NULL,
        ReasonText NVARCHAR(500) NULL,
        ApprovedByDoctorID INT NULL,
        ApprovedAt DATETIME2 NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_PatientTemporarySessionPlans_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

IF COL_LENGTH('dialysis.TreatmentGroups','AllowOverCapacity') IS NULL
    ALTER TABLE dialysis.TreatmentGroups ADD AllowOverCapacity BIT NOT NULL CONSTRAINT DF_TreatmentGroups_AllowOverCapacity DEFAULT(0);
IF COL_LENGTH('dialysis.TreatmentGroups','RequiresIsolationPolicy') IS NULL
    ALTER TABLE dialysis.TreatmentGroups ADD RequiresIsolationPolicy BIT NOT NULL CONSTRAINT DF_TreatmentGroups_RequiresIsolationPolicy DEFAULT(0);

/* 4) Inventory: returns, transfers, adjustments, disposals */
IF OBJECT_ID('inventory.ReturnVouchers','U') IS NULL
BEGIN
    CREATE TABLE inventory.ReturnVouchers
    (
        ReturnVoucherID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        ReturnVoucherNo NVARCHAR(50) NOT NULL UNIQUE,
        ReturnTypeCode NVARCHAR(30) NOT NULL,
        SupplierID INT NULL,
        PatientID INT NULL,
        DialysisSessionID BIGINT NULL,
        InventoryLocationID INT NOT NULL,
        ReturnDate DATETIME2 NOT NULL CONSTRAINT DF_ReturnVouchers_ReturnDate DEFAULT(SYSDATETIME()),
        ReturnStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_ReturnVouchers_Status DEFAULT(N'DRAFT'),
        Notes NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2 NULL,
        CancelledByUserID INT NULL,
        CancelledAt DATETIME2 NULL,
        CancelReason NVARCHAR(500) NULL
    );
END;

IF OBJECT_ID('inventory.ReturnVoucherItems','U') IS NULL
BEGIN
    CREATE TABLE inventory.ReturnVoucherItems
    (
        ReturnVoucherItemID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        ReturnVoucherID BIGINT NOT NULL,
        InventoryItemID INT NOT NULL,
        InventoryBatchID BIGINT NULL,
        Quantity DECIMAL(18,3) NOT NULL,
        UnitID INT NULL,
        UnitCost DECIMAL(18,4) NULL,
        Notes NVARCHAR(500) NULL,
        StockMovementID BIGINT NULL
    );
END;

IF OBJECT_ID('inventory.TransferVouchers','U') IS NULL
BEGIN
    CREATE TABLE inventory.TransferVouchers
    (
        TransferVoucherID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        TransferVoucherNo NVARCHAR(50) NOT NULL UNIQUE,
        FromLocationID INT NOT NULL,
        ToLocationID INT NOT NULL,
        TransferDate DATETIME2 NOT NULL CONSTRAINT DF_TransferVouchers_TransferDate DEFAULT(SYSDATETIME()),
        TransferStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_TransferVouchers_Status DEFAULT(N'DRAFT'),
        Notes NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2 NULL,
        CancelledByUserID INT NULL,
        CancelledAt DATETIME2 NULL,
        CancelReason NVARCHAR(500) NULL
    );
END;

IF OBJECT_ID('inventory.TransferVoucherItems','U') IS NULL
BEGIN
    CREATE TABLE inventory.TransferVoucherItems
    (
        TransferVoucherItemID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        TransferVoucherID BIGINT NOT NULL,
        InventoryItemID INT NOT NULL,
        InventoryBatchID BIGINT NULL,
        Quantity DECIMAL(18,3) NOT NULL,
        UnitID INT NULL,
        UnitCost DECIMAL(18,4) NULL,
        OutStockMovementID BIGINT NULL,
        InStockMovementID BIGINT NULL,
        Notes NVARCHAR(500) NULL
    );
END;

IF OBJECT_ID('inventory.StockAdjustmentVouchers','U') IS NULL
BEGIN
    CREATE TABLE inventory.StockAdjustmentVouchers
    (
        StockAdjustmentVoucherID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        AdjustmentVoucherNo NVARCHAR(50) NOT NULL UNIQUE,
        InventoryLocationID INT NOT NULL,
        AdjustmentTypeCode NVARCHAR(30) NOT NULL,
        AdjustmentDate DATETIME2 NOT NULL CONSTRAINT DF_StockAdjustmentVouchers_AdjustmentDate DEFAULT(SYSDATETIME()),
        AdjustmentStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_StockAdjustmentVouchers_Status DEFAULT(N'DRAFT'),
        ReasonText NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2 NULL
    );
END;

IF OBJECT_ID('inventory.StockAdjustmentVoucherItems','U') IS NULL
BEGIN
    CREATE TABLE inventory.StockAdjustmentVoucherItems
    (
        StockAdjustmentVoucherItemID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        StockAdjustmentVoucherID BIGINT NOT NULL,
        InventoryItemID INT NOT NULL,
        InventoryBatchID BIGINT NULL,
        SystemQty DECIMAL(18,3) NULL,
        PhysicalQty DECIMAL(18,3) NOT NULL,
        DifferenceQty AS (ISNULL(PhysicalQty,0)-ISNULL(SystemQty,0)) PERSISTED,
        UnitCost DECIMAL(18,4) NULL,
        StockMovementID BIGINT NULL,
        Notes NVARCHAR(500) NULL
    );
END;

IF OBJECT_ID('inventory.DisposalVouchers','U') IS NULL
BEGIN
    CREATE TABLE inventory.DisposalVouchers
    (
        DisposalVoucherID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        DisposalVoucherNo NVARCHAR(50) NOT NULL UNIQUE,
        InventoryLocationID INT NOT NULL,
        DisposalReasonCode NVARCHAR(50) NOT NULL,
        DisposalDate DATETIME2 NOT NULL CONSTRAINT DF_DisposalVouchers_DisposalDate DEFAULT(SYSDATETIME()),
        DisposalStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_DisposalVouchers_Status DEFAULT(N'DRAFT'),
        Notes NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2 NULL
    );
END;

IF OBJECT_ID('inventory.DisposalVoucherItems','U') IS NULL
BEGIN
    CREATE TABLE inventory.DisposalVoucherItems
    (
        DisposalVoucherItemID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        DisposalVoucherID BIGINT NOT NULL,
        InventoryItemID INT NOT NULL,
        InventoryBatchID BIGINT NULL,
        Quantity DECIMAL(18,3) NOT NULL,
        UnitCost DECIMAL(18,4) NULL,
        StockMovementID BIGINT NULL,
        Notes NVARCHAR(500) NULL
    );
END;

/* 5) Pharmacy: monthly prescription before medication bag */
IF OBJECT_ID('pharmacy.MonthlyMedicationPrescriptions','U') IS NULL
BEGIN
    CREATE TABLE pharmacy.MonthlyMedicationPrescriptions
    (
        MonthlyMedicationPrescriptionID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PrescriptionNo NVARCHAR(50) NOT NULL UNIQUE,
        PatientID INT NOT NULL,
        PrescriptionYear SMALLINT NOT NULL,
        PrescriptionMonth TINYINT NOT NULL,
        PrescribedByDoctorID INT NULL,
        PrescriptionDate DATE NOT NULL CONSTRAINT DF_MonthlyMedicationPrescriptions_Date DEFAULT(CONVERT(date,GETDATE())),
        PrescriptionStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_MonthlyMedicationPrescriptions_Status DEFAULT(N'DRAFT'),
        ApprovedByDoctorID INT NULL,
        ApprovedAt DATETIME2 NULL,
        ConvertedToBagID BIGINT NULL,
        Notes NVARCHAR(1000) NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_MonthlyMedicationPrescriptions_CreatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT UQ_MonthlyMedicationPrescriptions UNIQUE(PatientID, PrescriptionYear, PrescriptionMonth)
    );
END;

IF OBJECT_ID('pharmacy.MonthlyMedicationPrescriptionItems','U') IS NULL
BEGIN
    CREATE TABLE pharmacy.MonthlyMedicationPrescriptionItems
    (
        MonthlyMedicationPrescriptionItemID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        MonthlyMedicationPrescriptionID BIGINT NOT NULL,
        MedicationID INT NULL,
        InventoryItemID INT NULL,
        DoseText NVARCHAR(100) NULL,
        FrequencyText NVARCHAR(100) NULL,
        DaysSupply INT NOT NULL CONSTRAINT DF_MonthlyMedicationPrescriptionItems_DaysSupply DEFAULT(30),
        Quantity DECIMAL(18,3) NOT NULL,
        UnitID INT NULL,
        Instructions NVARCHAR(500) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_MonthlyMedicationPrescriptionItems_IsActive DEFAULT(1)
    );
END;

/* 6) Doctor decisions and high-risk registry */
IF OBJECT_ID('clinical.DoctorClinicalDecisions','U') IS NULL
BEGIN
    CREATE TABLE clinical.DoctorClinicalDecisions
    (
        DoctorClinicalDecisionID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        DialysisSessionID BIGINT NULL,
        DoctorStaffID INT NULL,
        DecisionType NVARCHAR(50) NOT NULL,
        DecisionText NVARCHAR(2000) NOT NULL,
        RelatedLabResultID BIGINT NULL,
        RelatedMedicationBagID BIGINT NULL,
        RequiresFollowUp BIT NOT NULL CONSTRAINT DF_DoctorClinicalDecisions_RequiresFollowUp DEFAULT(0),
        FollowUpDate DATE NULL,
        CreatedByUserID INT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_DoctorClinicalDecisions_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('clinical.PatientRiskFlags','U') IS NULL
BEGIN
    CREATE TABLE clinical.PatientRiskFlags
    (
        PatientRiskFlagID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        RiskCode NVARCHAR(50) NOT NULL,
        RiskTitle NVARCHAR(200) NOT NULL,
        RiskDetails NVARCHAR(1000) NULL,
        SeverityCode NVARCHAR(20) NOT NULL CONSTRAINT DF_PatientRiskFlags_Severity DEFAULT(N'WARNING'),
        SourceType NVARCHAR(50) NULL,
        SourceRecordID BIGINT NULL,
        IsOpen BIT NOT NULL CONSTRAINT DF_PatientRiskFlags_IsOpen DEFAULT(1),
        ClosedByUserID INT NULL,
        ClosedAt DATETIME2 NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_PatientRiskFlags_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

/* 7) Laboratory audit, critical notification, printing metadata */
IF OBJECT_ID('lab.LabResultAuditLog','U') IS NULL
BEGIN
    CREATE TABLE lab.LabResultAuditLog
    (
        LabResultAuditLogID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        LabResultID BIGINT NOT NULL,
        LabOrderID BIGINT NOT NULL,
        LabOrderTestID BIGINT NULL,
        ActionType NVARCHAR(50) NOT NULL,
        OldValue NVARCHAR(MAX) NULL,
        NewValue NVARCHAR(MAX) NULL,
        ReasonText NVARCHAR(500) NULL,
        ActionByUserID INT NULL,
        ActionAt DATETIME2 NOT NULL CONSTRAINT DF_LabResultAuditLog_ActionAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('lab.LabCriticalNotifications','U') IS NULL
BEGIN
    CREATE TABLE lab.LabCriticalNotifications
    (
        LabCriticalNotificationID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        LabResultID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        DoctorStaffID INT NULL,
        NotificationStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_LabCriticalNotifications_Status DEFAULT(N'OPEN'),
        NotificationText NVARCHAR(1000) NOT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_LabCriticalNotifications_CreatedAt DEFAULT(SYSDATETIME()),
        AcknowledgedByUserID INT NULL,
        AcknowledgedAt DATETIME2 NULL
    );
END;

IF COL_LENGTH('ref.LabTests','ResultOptionsText') IS NULL
    ALTER TABLE ref.LabTests ADD ResultOptionsText NVARCHAR(1000) NULL;
EXEC(N'
UPDATE ref.LabTests SET ResultOptionsText=N''Negative|Positive|Reactive|Non Reactive|Indeterminate''
WHERE (UPPER(TestCode) LIKE N''%HIV%'' OR UPPER(TestCode) LIKE N''%HCV%'' OR UPPER(TestCode) LIKE N''%HBV%'' OR UPPER(TestCode) LIKE N''%HBSAG%'')
  AND ResultOptionsText IS NULL;
');

/* 8) Infection: approvals, isolation policies, room/machine restrictions */
IF OBJECT_ID('infection.InfectionStatusChangeApprovals','U') IS NULL
BEGIN
    CREATE TABLE infection.InfectionStatusChangeApprovals
    (
        InfectionStatusChangeApprovalID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        OldInfectionTypeID TINYINT NULL,
        NewInfectionTypeID TINYINT NOT NULL,
        SourceType NVARCHAR(50) NOT NULL,
        SourceRecordID BIGINT NULL,
        ChangeReason NVARCHAR(500) NULL,
        ApprovalStatus NVARCHAR(30) NOT NULL CONSTRAINT DF_InfectionStatusChangeApprovals_Status DEFAULT(N'PENDING'),
        RequestedByUserID INT NULL,
        RequestedAt DATETIME2 NOT NULL CONSTRAINT DF_InfectionStatusChangeApprovals_RequestedAt DEFAULT(SYSDATETIME()),
        ApprovedByStaffID INT NULL,
        ApprovedAt DATETIME2 NULL,
        ApprovalNotes NVARCHAR(500) NULL
    );
END;

IF OBJECT_ID('infection.InfectionIsolationPolicies','U') IS NULL
BEGIN
    CREATE TABLE infection.InfectionIsolationPolicies
    (
        InfectionIsolationPolicyID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        InfectionTypeID TINYINT NOT NULL,
        RoomID INT NULL,
        MachineID INT NULL,
        TreatmentGroupID INT NULL,
        PolicyNameAr NVARCHAR(200) NOT NULL,
        PolicyRules NVARCHAR(1000) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_InfectionIsolationPolicies_IsActive DEFAULT(1),
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_InfectionIsolationPolicies_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

/* 9) Costing and operational KPIs */
IF OBJECT_ID('costing.SessionCostBreakdown','U') IS NULL
BEGIN
    CREATE TABLE costing.SessionCostBreakdown
    (
        SessionCostBreakdownID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        DialysisSessionID BIGINT NOT NULL UNIQUE,
        PatientID INT NOT NULL,
        DoctorStaffID INT NULL,
        TreatmentGroupID INT NULL,
        MachineID INT NULL,
        SessionDate DATE NOT NULL,
        MedicationCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_SessionCostBreakdown_Medication DEFAULT(0),
        ConsumableCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_SessionCostBreakdown_Consumable DEFAULT(0),
        LabCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_SessionCostBreakdown_Lab DEFAULT(0),
        MachineCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_SessionCostBreakdown_Machine DEFAULT(0),
        OperatingCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_SessionCostBreakdown_Operating DEFAULT(0),
        TotalCost AS (MedicationCost + ConsumableCost + LabCost + MachineCost + OperatingCost) PERSISTED,
        CalculatedAt DATETIME2 NOT NULL CONSTRAINT DF_SessionCostBreakdown_CalculatedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('costing.PatientMonthlyCostSummary','U') IS NULL
BEGIN
    CREATE TABLE costing.PatientMonthlyCostSummary
    (
        PatientMonthlyCostSummaryID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NOT NULL,
        CostYear SMALLINT NOT NULL,
        CostMonth TINYINT NOT NULL,
        SessionsCount INT NOT NULL CONSTRAINT DF_PatientMonthlyCostSummary_Sessions DEFAULT(0),
        MedicationCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_PatientMonthlyCostSummary_Medication DEFAULT(0),
        ConsumableCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_PatientMonthlyCostSummary_Consumable DEFAULT(0),
        LabCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_PatientMonthlyCostSummary_Lab DEFAULT(0),
        MachineCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_PatientMonthlyCostSummary_Machine DEFAULT(0),
        MedicationBagCost DECIMAL(18,4) NOT NULL CONSTRAINT DF_PatientMonthlyCostSummary_Bag DEFAULT(0),
        TotalCost AS (MedicationCost + ConsumableCost + LabCost + MachineCost + MedicationBagCost) PERSISTED,
        CalculatedAt DATETIME2 NOT NULL CONSTRAINT DF_PatientMonthlyCostSummary_CalculatedAt DEFAULT(SYSDATETIME()),
        CONSTRAINT UQ_PatientMonthlyCostSummary UNIQUE(PatientID, CostYear, CostMonth)
    );
END;

IF OBJECT_ID('costing.OperatingCostRates','U') IS NULL
BEGIN
    CREATE TABLE costing.OperatingCostRates
    (
        OperatingCostRateID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        CostCode NVARCHAR(50) NOT NULL UNIQUE,
        CostNameAr NVARCHAR(200) NOT NULL,
        CostScope NVARCHAR(50) NOT NULL,
        UnitCost DECIMAL(18,4) NOT NULL,
        EffectiveFrom DATE NOT NULL,
        EffectiveTo DATE NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_OperatingCostRates_IsActive DEFAULT(1)
    );
END;

/* 10-11) Reporting catalog and executive snapshots */
IF OBJECT_ID('reporting.ReportCatalog','U') IS NULL
BEGIN
    CREATE TABLE reporting.ReportCatalog
    (
        ReportCatalogID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        ReportCode NVARCHAR(80) NOT NULL UNIQUE,
        ReportNameAr NVARCHAR(250) NOT NULL,
        ModuleCode NVARCHAR(50) NOT NULL,
        DescriptionAr NVARCHAR(1000) NULL,
        SupportsPdf BIT NOT NULL CONSTRAINT DF_ReportCatalog_Pdf DEFAULT(1),
        SupportsExcel BIT NOT NULL CONSTRAINT DF_ReportCatalog_Excel DEFAULT(1),
        RequiresApproval BIT NOT NULL CONSTRAINT DF_ReportCatalog_RequiresApproval DEFAULT(0),
        PermissionCode NVARCHAR(100) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_ReportCatalog_IsActive DEFAULT(1)
    );
END;

IF NOT EXISTS (SELECT 1 FROM reporting.ReportCatalog WHERE ReportCode=N'DAILY_SESSIONS')
INSERT INTO reporting.ReportCatalog (ReportCode,ReportNameAr,ModuleCode,DescriptionAr,PermissionCode) VALUES
(N'DAILY_SESSIONS',N'تقرير الجلسات اليومي',N'DIALYSIS',N'الجلسات حسب التاريخ والوردية والطبيب والمجموعة',N'REPORT.VIEW'),
(N'ABSENCE_REPORT',N'تقرير الغياب',N'DIALYSIS',N'غياب المرضى حسب الفترة والطبيب والمدينة',N'REPORT.VIEW'),
(N'PATIENTS_BY_CITY',N'المرضى حسب المدينة',N'EMR',N'إحصاء المرضى حسب المدن والمناطق',N'REPORT.VIEW'),
(N'INFECTION_MONTHLY',N'تقرير مكافحة العدوى الشهري',N'INFECTION',N'HBV/HCV/HIV والحالات الجديدة والسلبية',N'REPORT.VIEW'),
(N'INVENTORY_STOCK',N'تقرير رصيد المخزون',N'INVENTORY',N'الرصيد حسب الصنف والمخزن والتشغيلة',N'INVENTORY.REPORTS'),
(N'COST_EXECUTIVE',N'تقرير التكلفة التنفيذي',N'COSTING',N'تكلفة المريض والجلسة والجهاز والطبيب',N'PATIENT.COST.VIEW'),
(N'MACHINE_USAGE',N'تقرير الأجهزة والصيانة',N'MACHINES',N'ساعات تشغيل الأجهزة وعدد الجلسات والصيانة القادمة',N'MACHINE.VIEW'),
(N'MEDICATION_BAGS',N'تقرير شنط الأدوية',N'PHARMACY',N'الشنط المسلمة والمتأخرة والتكلفة الشهرية',N'PHARMACY.VIEW');

IF OBJECT_ID('reporting.ReportRunHistory','U') IS NULL
BEGIN
    CREATE TABLE reporting.ReportRunHistory
    (
        ReportRunHistoryID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        ReportCode NVARCHAR(80) NOT NULL,
        FilterJson NVARCHAR(MAX) NULL,
        OutputFormat NVARCHAR(20) NULL,
        FilePath NVARCHAR(500) NULL,
        PrintedByUserID INT NULL,
        PrintedAt DATETIME2 NOT NULL CONSTRAINT DF_ReportRunHistory_PrintedAt DEFAULT(SYSDATETIME()),
        ApprovedByUserID INT NULL,
        ApprovedAt DATETIME2 NULL
    );
END;

/* 12-13) Security and audit hardening */
IF OBJECT_ID('sec.PasswordPolicies','U') IS NULL
BEGIN
    CREATE TABLE sec.PasswordPolicies
    (
        PasswordPolicyID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PolicyName NVARCHAR(100) NOT NULL,
        MinLength INT NOT NULL CONSTRAINT DF_PasswordPolicies_MinLength DEFAULT(6),
        RequireUpper BIT NOT NULL CONSTRAINT DF_PasswordPolicies_Upper DEFAULT(0),
        RequireLower BIT NOT NULL CONSTRAINT DF_PasswordPolicies_Lower DEFAULT(0),
        RequireDigit BIT NOT NULL CONSTRAINT DF_PasswordPolicies_Digit DEFAULT(0),
        RequireSpecial BIT NOT NULL CONSTRAINT DF_PasswordPolicies_Special DEFAULT(0),
        MaxFailedAttempts INT NOT NULL CONSTRAINT DF_PasswordPolicies_MaxFailed DEFAULT(5),
        LockMinutes INT NOT NULL CONSTRAINT DF_PasswordPolicies_Lock DEFAULT(15),
        SessionTimeoutMinutes INT NOT NULL CONSTRAINT DF_PasswordPolicies_Session DEFAULT(60),
        IsActive BIT NOT NULL CONSTRAINT DF_PasswordPolicies_IsActive DEFAULT(1)
    );
END;

IF NOT EXISTS (SELECT 1 FROM sec.PasswordPolicies WHERE IsActive=1)
    INSERT INTO sec.PasswordPolicies (PolicyName,MinLength,MaxFailedAttempts,LockMinutes,SessionTimeoutMinutes) VALUES (N'السياسة الافتراضية',6,5,15,60);

IF COL_LENGTH('audit.AuditLogs','WorkstationName') IS NULL
    ALTER TABLE audit.AuditLogs ADD WorkstationName NVARCHAR(150) NULL;
IF COL_LENGTH('audit.AuditLogs','PatientFileNo') IS NULL
    ALTER TABLE audit.AuditLogs ADD PatientFileNo NVARCHAR(50) NULL;
IF COL_LENGTH('audit.AuditLogs','ReasonText') IS NULL
    ALTER TABLE audit.AuditLogs ADD ReasonText NVARCHAR(1000) NULL;
IF COL_LENGTH('audit.AuditLogs','IsSensitive') IS NULL
    ALTER TABLE audit.AuditLogs ADD IsSensitive BIT NOT NULL CONSTRAINT DF_AuditLogs_IsSensitive DEFAULT(0);

/* 14) Operations: health, slow queries, DR policy */
IF OBJECT_ID('ops.SystemHealthChecks','U') IS NULL
BEGIN
    CREATE TABLE ops.SystemHealthChecks
    (
        SystemHealthCheckID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        CheckCode NVARCHAR(80) NOT NULL,
        CheckNameAr NVARCHAR(200) NOT NULL,
        CheckStatus NVARCHAR(30) NOT NULL,
        Details NVARCHAR(2000) NULL,
        CheckedAt DATETIME2 NOT NULL CONSTRAINT DF_SystemHealthChecks_CheckedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('ops.SlowQueryLogs','U') IS NULL
BEGIN
    CREATE TABLE ops.SlowQueryLogs
    (
        SlowQueryLogID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        ScreenName NVARCHAR(150) NULL,
        QueryName NVARCHAR(150) NULL,
        DurationMs INT NOT NULL,
        ParametersText NVARCHAR(1000) NULL,
        LoggedAt DATETIME2 NOT NULL CONSTRAINT DF_SlowQueryLogs_LoggedAt DEFAULT(SYSDATETIME())
    );
END;

IF OBJECT_ID('ops.DisasterRecoveryPlans','U') IS NULL
BEGIN
    CREATE TABLE ops.DisasterRecoveryPlans
    (
        DisasterRecoveryPlanID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PlanNameAr NVARCHAR(200) NOT NULL,
        BackupFrequencyText NVARCHAR(200) NOT NULL,
        RestoreTestFrequencyText NVARCHAR(200) NULL,
        RecoveryPointObjectiveMinutes INT NULL,
        RecoveryTimeObjectiveMinutes INT NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_DisasterRecoveryPlans_IsActive DEFAULT(1),
        Notes NVARCHAR(1000) NULL
    );
END;

/* 15) Integration support: unified timeline view and alerts */
IF OBJECT_ID('alert.SystemIntegrationEvents','U') IS NULL
BEGIN
    CREATE TABLE alert.SystemIntegrationEvents
    (
        SystemIntegrationEventID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PatientID INT NULL,
        DialysisSessionID BIGINT NULL,
        EventSource NVARCHAR(80) NOT NULL,
        EventType NVARCHAR(80) NOT NULL,
        EventTitle NVARCHAR(300) NOT NULL,
        EventDetails NVARCHAR(2000) NULL,
        SeverityCode NVARCHAR(20) NOT NULL CONSTRAINT DF_SystemIntegrationEvents_Severity DEFAULT(N'INFO'),
        IsOpen BIT NOT NULL CONSTRAINT DF_SystemIntegrationEvents_IsOpen DEFAULT(1),
        SourceRecordID BIGINT NULL,
        CreatedAt DATETIME2 NOT NULL CONSTRAINT DF_SystemIntegrationEvents_CreatedAt DEFAULT(SYSDATETIME())
    );
END;

/* Permissions for new operational surface */
DECLARE @Permissions TABLE(Code NVARCHAR(100), NameAr NVARCHAR(250), ModuleCode NVARCHAR(50), OperationType NVARCHAR(50));
INSERT INTO @Permissions VALUES
(N'PATIENT.STATUS.CHANGE',N'تغيير حالة المريض',N'PATIENT',N'UPDATE'),
(N'PATIENT.STATUS.APPROVE',N'اعتماد تغيير حالة المريض',N'PATIENT',N'APPROVE'),
(N'PATIENT.TRANSFER',N'نقل المريض بين الأطباء والمجموعات',N'PATIENT',N'UPDATE'),
(N'SESSION.TODAY',N'إدارة جلسات اليوم',N'SESSION',N'VIEW'),
(N'SESSION.COMPLICATIONS',N'تسجيل مضاعفات الجلسة',N'SESSION',N'CREATE'),
(N'SESSION.SHIFT_CLOSE',N'إغلاق وردية الجلسات',N'SESSION',N'APPROVE'),
(N'SCHEDULING.MANAGE',N'إدارة الجدولة والمجموعات العلاجية',N'SCHEDULING',N'MANAGE'),
(N'INVENTORY.RETURN',N'إدارة مرتجعات المخزون',N'INVENTORY',N'MANAGE'),
(N'INVENTORY.TRANSFER',N'إدارة تحويلات المخزون',N'INVENTORY',N'MANAGE'),
(N'INVENTORY.ADJUST',N'إدارة تسويات المخزون',N'INVENTORY',N'APPROVE'),
(N'INVENTORY.DISPOSAL',N'إدارة إهلاك الأصناف',N'INVENTORY',N'APPROVE'),
(N'PHARMACY.MONTHLY_PRESCRIPTION',N'إدارة الوصفة الشهرية',N'PHARMACY',N'MANAGE'),
(N'LAB.SAMPLE.MANAGE',N'إدارة عينات المختبر',N'LAB',N'MANAGE'),
(N'LAB.RESULT.AUDIT',N'مراجعة سجل تعديل نتائج المختبر',N'LAB',N'VIEW'),
(N'INFECTION.APPROVAL',N'اعتماد تغييرات مكافحة العدوى',N'INFECTION',N'APPROVE'),
(N'COSTING.VIEW',N'عرض التكلفة التشغيلية',N'COSTING',N'VIEW'),
(N'COSTING.MANAGE',N'إدارة معدلات التكلفة',N'COSTING',N'MANAGE'),
(N'REPORT.EXECUTIVE',N'التقارير التنفيذية العليا',N'REPORT',N'VIEW'),
(N'SYSTEM.HEALTH',N'مراقبة صحة النظام',N'SYSTEM',N'VIEW'),
(N'SYSTEM.DR',N'إدارة خطة النسخ والاستعادة',N'SYSTEM',N'MANAGE');

INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, ModuleCode, IsActive, PermissionNameEn, OperationType, DescriptionAr, RequiresAudit, SortOrder)
SELECT p.Code, p.NameAr, p.ModuleCode, 1, p.Code, p.OperationType, p.NameAr, 1, 900
FROM @Permissions p
WHERE NOT EXISTS (SELECT 1 FROM sec.Permissions x WHERE x.PermissionCode = p.Code);

/* Reporting views */
IF OBJECT_ID('reporting.vw_DailySessions','V') IS NOT NULL DROP VIEW reporting.vw_DailySessions;
EXEC(N'
CREATE VIEW reporting.vw_DailySessions AS
SELECT ds.DialysisSessionID, ds.SessionNo, ds.SessionDate, ds.PlannedStartTime, ds.ActualStartTime, ds.ActualEndTime,
       p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName, p.CityName,
       doc.FullNameAr AS DoctorName, tg.GroupNameAr, sh.ShiftNameAr, st.StatusNameAr AS SessionStatus,
       ast.StatusNameAr AS AttendanceStatus, it.InfectionNameAr, m.MachineCode,
       ds.InventoryCost, ds.LabCost, ds.MachineCost, ds.TotalSessionCost
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=ds.ResponsibleDoctorID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=ds.TreatmentGroupID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID=ds.ShiftTypeID
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
LEFT JOIN ref.PatientAttendanceStatuses ast ON ast.AttendanceStatusID=ds.AttendanceStatusID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID=ds.InfectionTypeID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=ds.MachineID;
');

IF OBJECT_ID('reporting.vw_ExecutiveMonthlyKpis','V') IS NOT NULL DROP VIEW reporting.vw_ExecutiveMonthlyKpis;
EXEC(N'
CREATE VIEW reporting.vw_ExecutiveMonthlyKpis AS
SELECT YEAR(GETDATE()) AS KpiYear, MONTH(GETDATE()) AS KpiMonth,
       (SELECT COUNT(*) FROM core.Patients WHERE PatientStatusID IN (1,5,6)) AS ActivePatients,
       (SELECT COUNT(*) FROM dialysis.DialysisSessions WHERE SessionDate >= DATEADD(day,-30,CONVERT(date,GETDATE()))) AS SessionsLast30Days,
       (SELECT COUNT(*) FROM lab.LabResults WHERE IsCritical=1 AND ResultDate >= DATEADD(day,-30,CONVERT(date,GETDATE()))) AS CriticalLabsLast30Days,
       (SELECT COUNT(*) FROM core.Patients WHERE CurrentInfectionTypeID<>1 AND PatientStatusID IN (1,5,6)) AS InfectionPatients,
       (SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE DeviceStatusID NOT IN (1,6)) AS StoppedMachines,
       (SELECT ISNULL(SUM(TotalCost),0) FROM costing.SessionCostBreakdown WHERE SessionDate >= DATEADD(day,-30,CONVERT(date,GETDATE()))) AS SessionCostLast30Days;
');

IF OBJECT_ID('reporting.vw_InventoryForecast','V') IS NOT NULL DROP VIEW reporting.vw_InventoryForecast;
EXEC(N'
CREATE VIEW reporting.vw_InventoryForecast AS
SELECT i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemTypeCode, c.CategoryNameAr,
       ISNULL(SUM(sm.QuantityIn-sm.QuantityOut),0) AS CurrentQty,
       i.MinStockQty, i.ReorderPointQty,
       CASE WHEN i.MinStockQty IS NOT NULL AND ISNULL(SUM(sm.QuantityIn-sm.QuantityOut),0) <= i.MinStockQty THEN 1 ELSE 0 END AS IsLowStock,
       MAX(b.ExpiryDate) AS LatestExpiryDate,
       MIN(CASE WHEN b.ExpiryDate >= CONVERT(date,GETDATE()) THEN b.ExpiryDate END) AS NearestExpiryDate
FROM inventory.InventoryItems i
LEFT JOIN ref.InventoryItemCategories c ON c.ItemCategoryID=i.ItemCategoryID
LEFT JOIN inventory.StockMovements sm ON sm.InventoryItemID=i.InventoryItemID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID=sm.InventoryBatchID
GROUP BY i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemTypeCode, c.CategoryNameAr, i.MinStockQty, i.ReorderPointQty;
');

/* Performance indexes: guarded */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_Patients_SearchCore' AND object_id=OBJECT_ID(N'core.Patients'))
    CREATE INDEX IX_Patients_SearchCore ON core.Patients(PatientStatusID, CurrentTreatmentGroupID, CurrentInfectionTypeID, CityID) INCLUDE(MedicalRecordNo, RegistrationNo, NationalNo, FullNameAr, MobileNo);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_DialysisSessions_DatePatientStatus' AND object_id=OBJECT_ID(N'dialysis.DialysisSessions'))
    CREATE INDEX IX_DialysisSessions_DatePatientStatus ON dialysis.DialysisSessions(SessionDate, PatientID, SessionStatusID, AttendanceStatusID) INCLUDE(SessionNo, MachineID, ResponsibleDoctorID, TreatmentGroupID);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_LabResults_PatientCritical' AND object_id=OBJECT_ID(N'lab.LabResults'))
    CREATE INDEX IX_LabResults_PatientCritical ON lab.LabResults(PatientID, IsCritical, ResultDate) INCLUDE(LabOrderID, LabTestID, TextValue, NumericValue, ResultStatus);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_StockMovements_ItemLocationBatch' AND object_id=OBJECT_ID(N'inventory.StockMovements'))
    CREATE INDEX IX_StockMovements_ItemLocationBatch ON inventory.StockMovements(InventoryItemID, InventoryLocationID, InventoryBatchID, MovementDate) INCLUDE(QuantityIn, QuantityOut, UnitCost);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_AuditLogs_Filters' AND object_id=OBJECT_ID(N'audit.AuditLogs'))
    CREATE INDEX IX_AuditLogs_Filters ON audit.AuditLogs(CreatedAt, UserID, PatientID, DialysisSessionID) INCLUDE(ActionName, EntityName, EntityID, VoucherNo, ScreenName, OperationType);

PRINT N'Enterprise production readiness foundation applied successfully.';
