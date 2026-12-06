/*
    038 - Electronic single prescriptions: the doctor writes, the pharmacy dispenses.

    1. pharmacy.Prescriptions / pharmacy.PrescriptionItems. Status: PENDING (waiting at the pharmacy),
       DISPENSED (all as written), PARTIAL (dispensed with less than written, closed), CANCELLED.
       Dispensing creates a PHARMACY_DIRECT issue voucher (037) linked by IssueVoucherID.
    2. Permission PHARMACY.PRESCRIBE for the doctor role and ADMIN.
    Apply with: sqlcmd -f 65001 -i 038_electronic_prescriptions.sql
*/
SET NOCOUNT ON;
GO

IF OBJECT_ID(N'pharmacy.Prescriptions', N'U') IS NULL
CREATE TABLE pharmacy.Prescriptions
(
    PrescriptionID      BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Prescriptions PRIMARY KEY,
    PrescriptionNo      NVARCHAR(50)   NOT NULL CONSTRAINT UQ_Prescriptions_No UNIQUE,
    PatientID           INT            NOT NULL CONSTRAINT FK_Prescriptions_Patient REFERENCES core.Patients (PatientID),
    DoctorStaffID       INT            NOT NULL CONSTRAINT FK_Prescriptions_Doctor REFERENCES core.Staff (StaffID),
    PrescriptionDate    DATETIME2(0)   NOT NULL CONSTRAINT DF_Prescriptions_Date DEFAULT (SYSDATETIME()),
    PrescriptionStatus  NVARCHAR(20)   NOT NULL CONSTRAINT DF_Prescriptions_Status DEFAULT (N'PENDING')
                        CONSTRAINT CK_Prescriptions_Status CHECK (PrescriptionStatus IN (N'PENDING', N'DISPENSED', N'PARTIAL', N'CANCELLED')),
    Notes               NVARCHAR(1000) NULL,
    CreatedByUserID     INT            NULL,
    IssueVoucherID      BIGINT         NULL CONSTRAINT FK_Prescriptions_Issue REFERENCES inventory.IssueVouchers (IssueVoucherID),
    DispensedAt         DATETIME2(0)   NULL,
    DispensedByUserID   INT            NULL,
    CancelledAt         DATETIME2(0)   NULL,
    CancelledByUserID   INT            NULL,
    CancelReason        NVARCHAR(500)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Prescriptions_Status' AND object_id = OBJECT_ID(N'pharmacy.Prescriptions'))
    CREATE INDEX IX_Prescriptions_Status ON pharmacy.Prescriptions (PrescriptionStatus, PrescriptionDate);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Prescriptions_Patient' AND object_id = OBJECT_ID(N'pharmacy.Prescriptions'))
    CREATE INDEX IX_Prescriptions_Patient ON pharmacy.Prescriptions (PatientID, PrescriptionDate);
GO

IF OBJECT_ID(N'pharmacy.PrescriptionItems', N'U') IS NULL
CREATE TABLE pharmacy.PrescriptionItems
(
    PrescriptionItemID  BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PrescriptionItems PRIMARY KEY,
    PrescriptionID      BIGINT         NOT NULL CONSTRAINT FK_PrescriptionItems_Rx REFERENCES pharmacy.Prescriptions (PrescriptionID),
    InventoryItemID     INT            NOT NULL CONSTRAINT FK_PrescriptionItems_Item REFERENCES inventory.InventoryItems (InventoryItemID),
    Quantity            DECIMAL(18,3)  NOT NULL CONSTRAINT CK_PrescriptionItems_Qty CHECK (Quantity > 0),
    DoseText            NVARCHAR(300)  NULL,
    Notes               NVARCHAR(500)  NULL,
    DispensedQty        DECIMAL(18,3)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PrescriptionItems_Rx' AND object_id = OBJECT_ID(N'pharmacy.PrescriptionItems'))
    CREATE INDEX IX_PrescriptionItems_Rx ON pharmacy.PrescriptionItems (PrescriptionID);
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'PHARMACY.PRESCRIBE')
    INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, IsActive, RequiresAudit, SortOrder)
    VALUES (N'PHARMACY.PRESCRIBE', N'كتابة وصفة إلكترونية للصيدلية', N'Write an electronic prescription', N'PHARMACY', N'CREATE', 1, 1, 966);
GO

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode IN (N'DOCTOR', N'ADMIN')
  AND p.PermissionCode = N'PHARMACY.PRESCRIBE'
  AND NOT EXISTS (SELECT 1 FROM sec.RolePermissions rp WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID);
GO
