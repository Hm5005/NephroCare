SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;

IF COL_LENGTH(N'inventory.StockMovements', N'IssueVoucherID') IS NULL
    ALTER TABLE inventory.StockMovements ADD IssueVoucherID BIGINT NULL;

IF COL_LENGTH(N'inventory.StockMovements', N'IssueVoucherItemID') IS NULL
    ALTER TABLE inventory.StockMovements ADD IssueVoucherItemID BIGINT NULL;

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_StockMovements_IssueVoucher')
    ALTER TABLE inventory.StockMovements ADD CONSTRAINT FK_StockMovements_IssueVoucher FOREIGN KEY (IssueVoucherID) REFERENCES inventory.IssueVouchers(IssueVoucherID);

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_StockMovements_IssueVoucherItem')
    ALTER TABLE inventory.StockMovements ADD CONSTRAINT FK_StockMovements_IssueVoucherItem FOREIGN KEY (IssueVoucherItemID) REFERENCES inventory.IssueVoucherItems(IssueVoucherItemID);

COMMIT TRANSACTION;

PRINT 'Inventory issue voucher stock movement links are ready.';
