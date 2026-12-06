/*
  035 - Inventory count freeze and returns linked to the issue they come from.

  What this script does (safe to run more than once):
    1. A count in progress freezes its store: inventory.StockMovements refuses any movement for a location
       that has a count with status IN_PROGRESS. Approving the count first closes it, then writes the
       adjustment movements, so the count's own adjustment is not blocked.
    2. Only one count in progress per store (filtered unique index).
    3. inventory.ReturnVouchers.SourceIssueVoucherID and ReturnVoucherItems.SourceIssueVoucherItemID:
       a return created from an approved issue keeps the link, so the returned quantity can never exceed
       what was issued on that line (checked when the return is created and again when it is approved).
    4. inventory.InventoryCounts.StockAdjustmentVoucherID (the adjustment the approved count produced) and CancelReason.
*/
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ---------- 1. Freeze movements during a count ---------- */
IF OBJECT_ID(N'inventory.trg_StockMovements_CountFreeze', N'TR') IS NOT NULL
    DROP TRIGGER inventory.trg_StockMovements_CountFreeze;
GO
CREATE TRIGGER inventory.trg_StockMovements_CountFreeze ON inventory.StockMovements AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Msg NVARCHAR(400);
    SELECT TOP 1 @Msg = N'المخزن «' + l.LocationNameAr + N'» تحت الجرد (' + c.CountNo + N'): الحركة موقوفة حتى اعتماد الجرد أو إلغائه.'
    FROM inserted i
    INNER JOIN inventory.InventoryCounts c ON c.InventoryLocationID = i.InventoryLocationID AND c.CountStatus = N'IN_PROGRESS'
    INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = i.InventoryLocationID;
    IF @Msg IS NOT NULL
    BEGIN
        RAISERROR(@Msg, 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

/* ---------- 2. One count in progress per store ---------- */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_InventoryCounts_OneInProgress' AND object_id = OBJECT_ID(N'inventory.InventoryCounts'))
    CREATE UNIQUE INDEX UX_InventoryCounts_OneInProgress ON inventory.InventoryCounts (InventoryLocationID) WHERE CountStatus = N'IN_PROGRESS';
GO

/* ---------- 3. Returns linked to their issue ---------- */
IF COL_LENGTH(N'inventory.ReturnVouchers', N'SourceIssueVoucherID') IS NULL
    ALTER TABLE inventory.ReturnVouchers ADD SourceIssueVoucherID BIGINT NULL
        CONSTRAINT FK_ReturnVouchers_SourceIssue REFERENCES inventory.IssueVouchers (IssueVoucherID);
GO
IF COL_LENGTH(N'inventory.ReturnVoucherItems', N'SourceIssueVoucherItemID') IS NULL
    ALTER TABLE inventory.ReturnVoucherItems ADD SourceIssueVoucherItemID BIGINT NULL
        CONSTRAINT FK_ReturnVoucherItems_SourceIssueItem REFERENCES inventory.IssueVoucherItems (IssueVoucherItemID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReturnVoucherItems_SourceIssueItem' AND object_id = OBJECT_ID(N'inventory.ReturnVoucherItems'))
    CREATE INDEX IX_ReturnVoucherItems_SourceIssueItem ON inventory.ReturnVoucherItems (SourceIssueVoucherItemID) WHERE SourceIssueVoucherItemID IS NOT NULL;
GO

/* ---------- 4. The adjustment voucher a count produced ---------- */
IF COL_LENGTH(N'inventory.InventoryCounts', N'StockAdjustmentVoucherID') IS NULL
    ALTER TABLE inventory.InventoryCounts ADD StockAdjustmentVoucherID BIGINT NULL
        CONSTRAINT FK_InventoryCounts_Adjustment REFERENCES inventory.StockAdjustmentVouchers (StockAdjustmentVoucherID);
GO
IF COL_LENGTH(N'inventory.InventoryCounts', N'CancelReason') IS NULL
    ALTER TABLE inventory.InventoryCounts ADD CancelReason NVARCHAR(300) NULL;
GO
