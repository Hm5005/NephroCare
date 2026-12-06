using Microsoft.Data.SqlClient;

namespace NephroCare.Api.Infrastructure;

public static class Numbering
{
    public static async Task<string> NextAsync(SqlConnection conn, string sequenceCode, SqlTransaction? tx = null)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
DECLARE @Year SMALLINT = DATEPART(year, GETDATE());
DECLARE @Prefix NVARCHAR(20);
DECLARE @Padding TINYINT;
DECLARE @Next BIGINT;

SELECT @Prefix = Prefix, @Padding = Padding
FROM app.NumberSequences
WHERE SequenceCode = @SequenceCode AND SequenceYear = @Year;

IF @Prefix IS NULL
BEGIN
    SET @Prefix = CASE @SequenceCode
        WHEN N'PATIENT_FILE' THEN N'PAT'
        WHEN N'PATIENT_REG' THEN N'REG'
        WHEN N'SESSION' THEN N'SES'
        WHEN N'LAB_ORDER' THEN N'LAB'
        WHEN N'ISSUE_VOUCHER' THEN N'ISS'
        WHEN N'RECEIPT' THEN N'RCV'
        WHEN N'SUPPLIER' THEN N'SUP'
        WHEN N'ITEM' THEN N'ITM'
        WHEN N'MED_BAG' THEN N'BAG'
        WHEN N'DOCUMENT' THEN N'DOC'
        WHEN N'INV_COUNT' THEN N'CNT'
        WHEN N'PHARMACY_RX' THEN N'RX'
        ELSE @SequenceCode
    END;
    SET @Padding = 6;
    INSERT INTO app.NumberSequences (SequenceCode, SequenceYear, Prefix, NextValue, Padding)
    VALUES (@SequenceCode, @Year, @Prefix, 0, @Padding);
END;

UPDATE app.NumberSequences
SET @Next = NextValue = NextValue + 1,
    UpdatedAt = SYSDATETIME()
WHERE SequenceCode = @SequenceCode AND SequenceYear = @Year;

DECLARE @Candidate NVARCHAR(80) =
    @Prefix + N'-' + CONVERT(NVARCHAR(4), @Year) + N'-' + RIGHT(REPLICATE(N'0', @Padding) + CONVERT(NVARCHAR(30), @Next), @Padding);

WHILE
    (@SequenceCode = N'PATIENT_FILE' AND EXISTS (SELECT 1 FROM core.Patients WHERE MedicalRecordNo = @Candidate))
 OR (@SequenceCode = N'PATIENT_REG' AND EXISTS (SELECT 1 FROM core.Patients WHERE RegistrationNo = @Candidate))
 OR (@SequenceCode = N'SESSION' AND EXISTS (SELECT 1 FROM dialysis.DialysisSessions WHERE SessionNo = @Candidate))
 OR (@SequenceCode = N'LAB_ORDER' AND EXISTS (SELECT 1 FROM lab.LabOrders WHERE LabOrderNo = @Candidate))
 OR (@SequenceCode = N'ISSUE_VOUCHER' AND EXISTS (SELECT 1 FROM inventory.IssueVouchers WHERE IssueVoucherNo = @Candidate))
 OR (@SequenceCode = N'RECEIPT' AND EXISTS (SELECT 1 FROM inventory.PurchaseReceipts WHERE ReceiptNo = @Candidate))
 OR (@SequenceCode = N'SUPPLIER' AND EXISTS (SELECT 1 FROM inventory.Suppliers WHERE SupplierCode = @Candidate))
 OR (@SequenceCode = N'ITEM' AND EXISTS (SELECT 1 FROM inventory.InventoryItems WHERE ItemCode = @Candidate))
 OR (@SequenceCode = N'MED_BAG' AND EXISTS (SELECT 1 FROM pharmacy.MonthlyMedicationBags WHERE BagNo = @Candidate))
 OR (@SequenceCode = N'DOCUMENT' AND EXISTS (SELECT 1 FROM core.PatientDocuments WHERE DocumentCode = @Candidate))
 OR (@SequenceCode = N'INV_COUNT' AND EXISTS (SELECT 1 FROM inventory.InventoryCounts WHERE CountNo = @Candidate))
 OR (@SequenceCode = N'RETURN' AND EXISTS (SELECT 1 FROM inventory.ReturnVouchers WHERE ReturnVoucherNo = @Candidate))
 OR (@SequenceCode = N'TRANSFER' AND EXISTS (SELECT 1 FROM inventory.TransferVouchers WHERE TransferVoucherNo = @Candidate))
 OR (@SequenceCode = N'ADJUSTMENT' AND EXISTS (SELECT 1 FROM inventory.StockAdjustmentVouchers WHERE AdjustmentVoucherNo = @Candidate))
 OR (@SequenceCode = N'DISPOSAL' AND EXISTS (SELECT 1 FROM inventory.DisposalVouchers WHERE DisposalVoucherNo = @Candidate))
 OR (@SequenceCode = N'PHARMACY_RX' AND EXISTS (SELECT 1 FROM pharmacy.Prescriptions WHERE PrescriptionNo = @Candidate))
BEGIN
    UPDATE app.NumberSequences
    SET @Next = NextValue = NextValue + 1,
        UpdatedAt = SYSDATETIME()
    WHERE SequenceCode = @SequenceCode AND SequenceYear = @Year;

    SET @Candidate =
        @Prefix + N'-' + CONVERT(NVARCHAR(4), @Year) + N'-' + RIGHT(REPLICATE(N'0', @Padding) + CONVERT(NVARCHAR(30), @Next), @Padding);
END;

SELECT @Candidate;";
        cmd.Parameters.AddWithValue("@SequenceCode", sequenceCode);
        return Convert.ToString(await cmd.ExecuteScalarAsync()) ?? $"{sequenceCode}-{DateTime.Today:yyyyMMddHHmmss}";
    }
}
