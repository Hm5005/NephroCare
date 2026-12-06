using Microsoft.Data.SqlClient;

namespace NephroCare.Api.Infrastructure;

/// <summary>A rule the user broke (not a server fault). The middleware in Program.cs turns it into a 400 with the Arabic message.</summary>
public class BusinessRuleException(string message) : InvalidOperationException(message);

/// <summary>One slice of a stock-out: how much leaves from which batch.</summary>
public sealed record BatchTake(long BatchId, decimal Quantity, decimal? UnitCost, string? BatchNo, string? LotNo, DateTime? ExpiryDate);

/// <summary>
/// The single place that decides where stock leaves from and keeps two users from spending the same stock.
/// Every path that takes stock out (issue approval, session issue, transfer, disposal, supplier return,
/// negative adjustment, medication bag) locks the item/location first, then allocates through here.
/// </summary>
public static class StockLedger
{
    /// <summary>
    /// Serializes stock-changing work on the given item/location pairs until the transaction ends.
    /// Pairs are locked in a fixed order so two vouchers touching the same items cannot deadlock.
    /// </summary>
    public static async Task LockAsync(SqlConnection conn, SqlTransaction tx, IEnumerable<(int ItemId, int LocationId)> pairs)
    {
        foreach (var (itemId, locationId) in pairs.Distinct().OrderBy(p => p.ItemId).ThenBy(p => p.LocationId))
        {
            await using var cmd = conn.CreateCommand();
            cmd.Transaction = tx;
            cmd.CommandText = @"
DECLARE @r INT;
EXEC @r = sp_getapplock @Resource = @Res, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 15000;
SELECT @r;";
            cmd.Parameters.AddWithValue("@Res", $"nephrocare-stock-{itemId}-{locationId}");
            var result = Convert.ToInt32(await cmd.ExecuteScalarAsync());
            if (result < 0) throw new BusinessRuleException("المخزون مشغول بعملية أخرى على نفس الصنف. أعد المحاولة بعد لحظات.");
        }
    }

    public static Task LockAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId) =>
        LockAsync(conn, tx, [(itemId, locationId)]);

    /// <summary>
    /// Reads a document's status and holds an update lock on its row, so a second approval of the same
    /// document waits and then sees the new status instead of posting the stock twice.
    /// </summary>
    public static async Task<string?> LockStatusAsync(SqlConnection conn, SqlTransaction tx, string table, string statusColumn, string idColumn, long id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        // Table and column names come from code constants only, never from the request.
        cmd.CommandText = $"SELECT {statusColumn} FROM {table} WITH (UPDLOCK, HOLDLOCK) WHERE {idColumn} = @ID;";
        cmd.Parameters.AddWithValue("@ID", id);
        var value = await cmd.ExecuteScalarAsync();
        return value is null or DBNull ? null : Convert.ToString(value);
    }

    /// <summary>Usable (non-expired) balance of an item in a location, or of one batch when given.</summary>
    public static async Task<decimal> AvailableAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, long? batchId = null)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0)
FROM inventory.StockMovements sm
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = sm.InventoryBatchID
WHERE sm.InventoryItemID = @ItemID AND sm.InventoryLocationID = @LocationID
  AND (@BatchID IS NULL OR sm.InventoryBatchID = @BatchID)
  AND (@BatchID IS NOT NULL OR b.ExpiryDate IS NULL OR b.ExpiryDate >= CONVERT(date, GETDATE()));";
        cmd.Parameters.AddWithValue("@ItemID", itemId);
        cmd.Parameters.AddWithValue("@LocationID", locationId);
        cmd.Parameters.AddWithValue("@BatchID", (object?)batchId ?? DBNull.Value);
        return Convert.ToDecimal(await cmd.ExecuteScalarAsync());
    }

    /// <summary>
    /// Splits a quantity across batches, earliest expiry first (FEFO), skipping expired batches.
    /// Throws a readable Arabic message when the usable balance is short. Call <see cref="LockAsync(SqlConnection, SqlTransaction, int, int)"/> first.
    /// </summary>
    /// <summary>
    /// Quantity held by prepared medication bags that are not delivered yet. Preparing a bag reserves its
    /// stock; nobody else may spend it until the bag is delivered or cancelled.
    /// </summary>
    public static async Task<decimal> ReservedAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, long? exceptBagId = null)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT ISNULL(SUM(bi.Quantity), 0)
FROM pharmacy.MonthlyMedicationBagItems bi
INNER JOIN pharmacy.MonthlyMedicationBags b ON b.MedicationBagID = bi.MedicationBagID
INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID = b.MedicationBagStatusID
WHERE bi.InventoryItemID = @ItemID AND bi.InventoryLocationID = @LocationID
  AND bi.IsPrepared = 1 AND bi.StockMovementID IS NULL
  AND s.StatusCode IN (N'PREPARED', N'READY')
  AND (@Except IS NULL OR b.MedicationBagID <> @Except);";
        cmd.Parameters.AddWithValue("@ItemID", itemId);
        cmd.Parameters.AddWithValue("@LocationID", locationId);
        cmd.Parameters.AddWithValue("@Except", (object?)exceptBagId ?? DBNull.Value);
        return Convert.ToDecimal(await cmd.ExecuteScalarAsync());
    }

    private static async Task EnsureNotReservedAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, decimal usable, decimal quantity, long? exceptBagId)
    {
        var reserved = await ReservedAsync(conn, tx, itemId, locationId, exceptBagId);
        if (reserved > 0 && usable - reserved < quantity)
        {
            var name = await ItemNameAsync(conn, tx, itemId);
            throw new BusinessRuleException($"الرصيد الحر غير كاف للصنف «{name}». الصالح {usable:0.###} منه {reserved:0.###} محجوز لشنط دواء مجهزة، والمطلوب {quantity:0.###}.");
        }
    }

    public static async Task<List<BatchTake>> AllocateAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, decimal quantity, long? exceptBagId = null)
    {
        if (quantity <= 0) throw new BusinessRuleException("الكمية يجب أن تكون أكبر من صفر.");
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
;WITH Stock AS
(
    SELECT sm.InventoryBatchID, SUM(sm.QuantityIn - sm.QuantityOut) AS Qty
    FROM inventory.StockMovements sm
    WHERE sm.InventoryItemID = @ItemID AND sm.InventoryLocationID = @LocationID AND sm.InventoryBatchID IS NOT NULL
    GROUP BY sm.InventoryBatchID
)
SELECT b.InventoryBatchID, s.Qty, b.UnitCost, b.BatchNo, b.LotNo, b.ExpiryDate
FROM Stock s
INNER JOIN inventory.InventoryBatches b ON b.InventoryBatchID = s.InventoryBatchID
WHERE s.Qty > 0
  AND (b.ExpiryDate IS NULL OR b.ExpiryDate >= CONVERT(date, GETDATE()))
ORDER BY CASE WHEN b.ExpiryDate IS NULL THEN 1 ELSE 0 END, b.ExpiryDate, b.InventoryBatchID;";
        cmd.Parameters.AddWithValue("@ItemID", itemId);
        cmd.Parameters.AddWithValue("@LocationID", locationId);

        var takes = new List<BatchTake>();
        var remaining = quantity;
        decimal total = 0;
        await using (var reader = await cmd.ExecuteReaderAsync())
        {
            while (await reader.ReadAsync())
            {
                var available = reader.GetDecimal(1);
                total += available;
                if (remaining <= 0) continue;
                var take = Math.Min(available, remaining);
                takes.Add(new BatchTake(
                    reader.GetInt64(0),
                    take,
                    reader.IsDBNull(2) ? null : reader.GetDecimal(2),
                    reader.IsDBNull(3) ? null : reader.GetString(3),
                    reader.IsDBNull(4) ? null : reader.GetString(4),
                    reader.IsDBNull(5) ? null : reader.GetDateTime(5)));
                remaining -= take;
            }
        }

        if (remaining > 0)
        {
            var name = await ItemNameAsync(conn, tx, itemId);
            throw new BusinessRuleException($"الرصيد الصالح غير كاف للصنف «{name}». المتاح {total:0.###} والمطلوب {quantity:0.###}.");
        }
        await EnsureNotReservedAsync(conn, tx, itemId, locationId, total, quantity, exceptBagId);
        return takes;
    }

    /// <summary>Checks one chosen batch: not expired and enough balance. Returns its cost.</summary>
    public static async Task<BatchTake> TakeFromBatchAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, long batchId, decimal quantity, long? exceptBagId = null)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT UnitCost, BatchNo, LotNo, ExpiryDate FROM inventory.InventoryBatches WHERE InventoryBatchID = @BatchID AND InventoryItemID = @ItemID;";
        cmd.Parameters.AddWithValue("@BatchID", batchId);
        cmd.Parameters.AddWithValue("@ItemID", itemId);
        decimal? cost; string? batchNo; string? lotNo; DateTime? expiry;
        await using (var reader = await cmd.ExecuteReaderAsync())
        {
            if (!await reader.ReadAsync()) throw new BusinessRuleException("التشغيلة المختارة لا تخص هذا الصنف.");
            cost = reader.IsDBNull(0) ? null : reader.GetDecimal(0);
            batchNo = reader.IsDBNull(1) ? null : reader.GetString(1);
            lotNo = reader.IsDBNull(2) ? null : reader.GetString(2);
            expiry = reader.IsDBNull(3) ? null : reader.GetDateTime(3);
        }
        if (expiry.HasValue && expiry.Value.Date < DateTime.Today)
            throw new BusinessRuleException($"لا يسمح بإخراج صنف منتهي الصلاحية: «{await ItemNameAsync(conn, tx, itemId)}» تشغيلة {batchNo}.");
        var available = await AvailableAsync(conn, tx, itemId, locationId, batchId);
        if (available < quantity)
            throw new BusinessRuleException($"رصيد التشغيلة {batchNo} غير كاف للصنف «{await ItemNameAsync(conn, tx, itemId)}». المتاح {available:0.###} والمطلوب {quantity:0.###}.");
        await EnsureNotReservedAsync(conn, tx, itemId, locationId, await AvailableAsync(conn, tx, itemId, locationId), quantity, exceptBagId);
        return new BatchTake(batchId, quantity, cost, batchNo, lotNo, expiry);
    }

    /// <summary>Allocation for one voucher line: the chosen batch if any, otherwise FEFO across batches.</summary>
    public static async Task<List<BatchTake>> TakeAsync(SqlConnection conn, SqlTransaction tx, int itemId, int locationId, long? batchId, decimal quantity, long? exceptBagId = null) =>
        batchId is long b
            ? [await TakeFromBatchAsync(conn, tx, itemId, locationId, b, quantity, exceptBagId)]
            : await AllocateAsync(conn, tx, itemId, locationId, quantity, exceptBagId);

    /// <summary>The pharmacy location: medication bags are prepared and dispensed from here only.</summary>
    public static async Task<int> PharmacyLocationAsync(SqlConnection conn, SqlTransaction? tx)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT TOP 1 InventoryLocationID FROM inventory.InventoryLocations WHERE IsActive = 1 AND IsPharmacy = 1 ORDER BY InventoryLocationID;";
        var v = await cmd.ExecuteScalarAsync();
        if (v is null or DBNull) throw new BusinessRuleException("لا توجد صيدلية فعالة معرفة في المواقع.");
        return Convert.ToInt32(v);
    }

    /// <summary>The main store: the only place that receives from suppliers and loads the pharmacy.</summary>
    public static async Task<int> MainStoreAsync(SqlConnection conn, SqlTransaction? tx)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT TOP 1 InventoryLocationID FROM inventory.InventoryLocations WHERE IsActive = 1 AND IsMainStore = 1 ORDER BY InventoryLocationID;";
        var v = await cmd.ExecuteScalarAsync();
        if (v is null or DBNull) throw new BusinessRuleException("لا يوجد مخزن رئيسي فعال معرف في المواقع.");
        return Convert.ToInt32(v);
    }

    /// <summary>
    /// Where a dialysis session takes its consumables from: the department store if there is one,
    /// otherwise the main store. Never the pharmacy.
    /// </summary>
    public static async Task<int> SessionStoreAsync(SqlConnection conn, SqlTransaction? tx)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT TOP 1 InventoryLocationID FROM inventory.InventoryLocations
WHERE IsActive = 1 AND IsPharmacy = 0
ORDER BY IsMainStore, InventoryLocationID;";
        var v = await cmd.ExecuteScalarAsync();
        return v is null or DBNull ? 0 : Convert.ToInt32(v);
    }

    public static async Task<string> ItemNameAsync(SqlConnection conn, SqlTransaction tx, int itemId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT ItemNameAr FROM inventory.InventoryItems WHERE InventoryItemID = @ID;";
        cmd.Parameters.AddWithValue("@ID", itemId);
        return Convert.ToString(await cmd.ExecuteScalarAsync()) is { Length: > 0 } name ? name : $"رقم {itemId}";
    }

    /// <summary>
    /// When FEFO splits one voucher line over several batches, each extra batch becomes its own copy of the
    /// line (same voucher, item, notes) so every line still points at exactly one batch and one movement.
    /// Returns the new line id. Table and column names are code constants.
    /// </summary>
    public static async Task<long> CopyLineAsync(SqlConnection conn, SqlTransaction tx, string table, string idColumn, long lineId, string quantityColumn, decimal quantity, long batchId)
    {
        await using var cols = conn.CreateCommand();
        cols.Transaction = tx;
        cols.CommandText = "SELECT name FROM sys.columns WHERE object_id = OBJECT_ID(@T) AND is_identity = 0 AND is_computed = 0 ORDER BY column_id;";
        cols.Parameters.AddWithValue("@T", table);
        var names = new List<string>();
        await using (var reader = await cols.ExecuteReaderAsync())
            while (await reader.ReadAsync()) names.Add(reader.GetString(0));

        static bool IsMovementLink(string n) => n.EndsWith("StockMovementID", StringComparison.OrdinalIgnoreCase) || n.EndsWith("Snapshot", StringComparison.OrdinalIgnoreCase);
        var select = names.Select(n =>
            n.Equals(quantityColumn, StringComparison.OrdinalIgnoreCase) ? "@Qty" :
            n.Equals("InventoryBatchID", StringComparison.OrdinalIgnoreCase) ? "@BatchID" :
            IsMovementLink(n) ? "NULL" : $"[{n}]");

        await using var insert = conn.CreateCommand();
        insert.Transaction = tx;
        insert.CommandText = $@"
DECLARE @New TABLE (ID BIGINT);
INSERT INTO {table} ({string.Join(", ", names.Select(n => $"[{n}]"))})
OUTPUT INSERTED.{idColumn} INTO @New
SELECT {string.Join(", ", select)} FROM {table} WHERE {idColumn} = @LineID;
SELECT TOP 1 ID FROM @New;";
        insert.Parameters.AddWithValue("@Qty", quantity);
        insert.Parameters.AddWithValue("@BatchID", batchId);
        insert.Parameters.AddWithValue("@LineID", lineId);
        return Convert.ToInt64(await insert.ExecuteScalarAsync());
    }
}
