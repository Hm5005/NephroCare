using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public sealed record CountStartInput(int InventoryLocationId, string? Notes);
public sealed record CountLineInput(long InventoryCountItemId, decimal CountedQty, string? Notes);
public sealed record CountSaveInput(CountLineInput[]? Lines, string? Notes);
public sealed record CountCancelInput(string? Reason);
public sealed record IssueReturnLine(long IssueVoucherItemId, decimal Quantity, string? Notes);
public sealed record IssueReturnInput(string? Notes, IssueReturnLine[]? Items);

/// <summary>
/// Stock control:
///  - Alerts computed per section (stores / pharmacy), not per batch row: usable (unexpired) stock against the
///    item's minimum and reorder point, plus expired and soon-expiring batches.
///  - Counts: starting a count snapshots the book balance of every batch in the store and freezes the store
///    (a database trigger refuses movements while the count is IN_PROGRESS). Approving closes the count and
///    writes one approved adjustment voucher with the differences. Cancelling lifts the freeze.
///  - Return from an approved issue: a DRAFT return linked line by line to the issue; the quantity returned
///    can never exceed what was issued.
/// </summary>
public static class StockControlEndpoints
{
    public static IEndpointRouteBuilder MapStockControlEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/inventory").RequireAuthorization().WithTags("Stock control");
        group.MapGet("/stock-alerts", GetStockAlertsAsync);
        group.MapGet("/expiring", GetExpiringAsync);
        group.MapGet("/counts", GetCountsAsync);
        group.MapGet("/counts/{id:long}", GetCountAsync);
        group.MapPost("/counts/start", StartCountAsync);
        group.MapPut("/counts/{id:long}", SaveCountAsync);
        group.MapPost("/counts/{id:long}/approve", ApproveCountAsync);
        group.MapPost("/counts/{id:long}/cancel", CancelCountAsync);
        group.MapGet("/issues/{id:long}/returnable", GetReturnableAsync);
        group.MapPost("/issues/{id:long}/return", CreateReturnFromIssueAsync);
        return app;
    }

    private static bool CanStores(HttpContext ctx) =>
        ctx.User.HasPermission("INVENTORY.VIEW") || ctx.User.HasPermission("INVENTORY.STOCK") || ctx.User.HasPermission("INVENTORY.MANAGE");

    private static bool CanPharmacy(HttpContext ctx) =>
        ctx.User.HasPermission("PHARMACY.VIEW") || ctx.User.HasPermission("PHARMACY.MANAGE");

    // ---------------------------------------------------------------- alerts

    private static async Task<IResult> GetStockAlertsAsync(HttpContext ctx, Db db, string? scope)
    {
        var wantStores = scope is null or "" or "all" or "stores";
        var wantPharmacy = scope is null or "" or "all" or "pharmacy";
        wantStores &= CanStores(ctx);
        wantPharmacy &= CanPharmacy(ctx);
        if (!wantStores && !wantPharmacy) return PermissionExtensions.ForbiddenArabic();

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
;WITH Bal AS
(
    SELECT sm.InventoryItemID, sm.InventoryBatchID, sm.InventoryLocationID, SUM(sm.QuantityIn - sm.QuantityOut) AS Qty
    FROM inventory.StockMovements sm
    GROUP BY sm.InventoryItemID, sm.InventoryBatchID, sm.InventoryLocationID
    HAVING SUM(sm.QuantityIn - sm.QuantityOut) > 0
),
Sec AS
(
    SELECT b.*, CASE WHEN l.IsPharmacy = 1 THEN N'pharmacy' ELSE N'stores' END AS Section, l.LocationNameAr, bt.BatchNo, bt.ExpiryDate
    FROM Bal b
    INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = b.InventoryLocationID
    LEFT JOIN inventory.InventoryBatches bt ON bt.InventoryBatchID = b.InventoryBatchID
),
Sections AS (SELECT N'stores' AS Section WHERE @Stores = 1 UNION ALL SELECT N'pharmacy' WHERE @Pharmacy = 1),
Levels AS
(
    SELECT s.Section, i.InventoryItemID, i.ItemCode, i.ItemNameAr, u.UnitNameAr, i.MinStockQty, i.ReorderPointQty, i.MaxStockQty,
           ISNULL((SELECT SUM(x.Qty) FROM Sec x WHERE x.Section = s.Section AND x.InventoryItemID = i.InventoryItemID
                   AND (x.ExpiryDate IS NULL OR x.ExpiryDate >= CONVERT(date, GETDATE()))), 0) AS UsableQty
    FROM inventory.InventoryItems i
    CROSS JOIN Sections s
    LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
    WHERE i.IsActive = 1 AND (ISNULL(i.MinStockQty, 0) > 0 OR ISNULL(i.ReorderPointQty, 0) > 0)
)
SELECT Section,
       CASE WHEN UsableQty <= 0 THEN N'OUT_OF_STOCK' WHEN UsableQty <= ISNULL(MinStockQty, 0) THEN N'BELOW_MIN' ELSE N'REORDER' END AS Kind,
       CASE WHEN UsableQty <= ISNULL(MinStockQty, 0) THEN N'high' ELSE N'medium' END AS Severity,
       InventoryItemID, ItemCode, ItemNameAr, UnitNameAr, CAST(NULL AS NVARCHAR(150)) AS LocationNameAr, CAST(NULL AS BIGINT) AS InventoryBatchID,
       CAST(NULL AS NVARCHAR(100)) AS BatchNo, CAST(NULL AS DATE) AS ExpiryDate, CAST(NULL AS INT) AS DaysLeft,
       UsableQty AS Qty, MinStockQty, ReorderPointQty,
       CASE WHEN MaxStockQty > UsableQty THEN MaxStockQty - UsableQty WHEN ReorderPointQty > UsableQty THEN ReorderPointQty * 2 - UsableQty END AS SuggestedQty
FROM Levels
WHERE UsableQty <= ISNULL(MinStockQty, 0) OR UsableQty <= ISNULL(ReorderPointQty, 0)
UNION ALL
SELECT x.Section,
       CASE WHEN x.ExpiryDate < CONVERT(date, GETDATE()) THEN N'EXPIRED' ELSE N'EXPIRING' END,
       CASE WHEN x.ExpiryDate <= DATEADD(day, 30, CONVERT(date, GETDATE())) THEN N'high' ELSE N'medium' END,
       i.InventoryItemID, i.ItemCode, i.ItemNameAr, u.UnitNameAr, x.LocationNameAr, x.InventoryBatchID, x.BatchNo, x.ExpiryDate,
       DATEDIFF(day, CONVERT(date, GETDATE()), x.ExpiryDate), x.Qty, i.MinStockQty, i.ReorderPointQty, NULL
FROM Sec x
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = x.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
WHERE x.ExpiryDate IS NOT NULL AND x.ExpiryDate <= DATEADD(day, 90, CONVERT(date, GETDATE()))
  AND ((x.Section = N'stores' AND @Stores = 1) OR (x.Section = N'pharmacy' AND @Pharmacy = 1))
ORDER BY 3, 2, 6;";
        cmd.Parameters.AddWithValue("@Stores", wantStores ? 1 : 0);
        cmd.Parameters.AddWithValue("@Pharmacy", wantPharmacy ? 1 : 0);
        var items = await ReadAsync(cmd);
        var summary = items.GroupBy(r => Convert.ToString(r["kind"])!).ToDictionary(g => g.Key, g => g.Count());
        return Results.Ok(new { success = true, data = new { items, summary, total = items.Count, high = items.Count(r => Convert.ToString(r["severity"]) == "high") } });
    }

    // ---------------------------------------------------------------- near expiry

    /// <summary>
    /// Batches with stock that expire within the chosen number of days (and, when asked, those already expired),
    /// per location, earliest first, with their value, so the store can issue them first or return/dispose them in time.
    /// </summary>
    private static async Task<IResult> GetExpiringAsync(HttpContext ctx, Db db, string? scope, int? days, bool? includeExpired, int? locationId, string? search)
    {
        var pharmacy = string.Equals(scope, "pharmacy", StringComparison.OrdinalIgnoreCase);
        if (pharmacy ? !CanPharmacy(ctx) : !CanStores(ctx)) return PermissionExtensions.ForbiddenArabic();
        var window = Math.Clamp(days ?? 90, 1, 730);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
;WITH Bal AS
(
    SELECT sm.InventoryItemID, sm.InventoryBatchID, sm.InventoryLocationID, SUM(sm.QuantityIn - sm.QuantityOut) AS Qty
    FROM inventory.StockMovements sm
    WHERE sm.InventoryBatchID IS NOT NULL
    GROUP BY sm.InventoryItemID, sm.InventoryBatchID, sm.InventoryLocationID
    HAVING SUM(sm.QuantityIn - sm.QuantityOut) > 0
)
SELECT i.InventoryItemID, i.ItemCode, i.ItemNameAr, u.UnitNameAr, l.InventoryLocationID, l.LocationNameAr,
       bt.InventoryBatchID, bt.BatchNo, bt.LotNo, bt.ExpiryDate, DATEDIFF(day, CONVERT(date, GETDATE()), bt.ExpiryDate) AS DaysLeft,
       b.Qty, bt.UnitCost, b.Qty * ISNULL(bt.UnitCost, 0) AS StockValue
FROM Bal b
INNER JOIN inventory.InventoryBatches bt ON bt.InventoryBatchID = b.InventoryBatchID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = b.InventoryItemID
INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = b.InventoryLocationID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
WHERE bt.ExpiryDate IS NOT NULL
  AND l.IsPharmacy = @Pharmacy
  AND bt.ExpiryDate <= DATEADD(day, @Days, CONVERT(date, GETDATE()))
  AND (@IncludeExpired = 1 OR bt.ExpiryDate >= CONVERT(date, GETDATE()))
  AND (@Loc IS NULL OR l.InventoryLocationID = @Loc)
  AND (@Search IS NULL OR i.ItemNameAr LIKE N'%' + @Search + N'%' OR i.ItemCode LIKE N'%' + @Search + N'%' OR bt.BatchNo LIKE N'%' + @Search + N'%')
ORDER BY bt.ExpiryDate, i.ItemNameAr;";
        cmd.Parameters.AddWithValue("@Pharmacy", pharmacy ? 1 : 0);
        cmd.Parameters.AddWithValue("@Days", window);
        cmd.Parameters.AddWithValue("@IncludeExpired", includeExpired == true ? 1 : 0);
        cmd.Parameters.AddWithValue("@Loc", (object?)locationId ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Search", string.IsNullOrWhiteSpace(search) ? DBNull.Value : search.Trim());
        var items = await ReadAsync(cmd);
        decimal Sum(Func<Dictionary<string, object?>, bool> f) => items.Where(f).Sum(r => Convert.ToDecimal(r["stockValue"] ?? 0m));
        int Days(Dictionary<string, object?> r) => Convert.ToInt32(r["daysLeft"]);
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                items,
                days = window,
                summary = new
                {
                    expired = items.Count(r => Days(r) < 0),
                    within30 = items.Count(r => Days(r) is >= 0 and <= 30),
                    later = items.Count(r => Days(r) > 30),
                    expiredValue = Sum(r => Days(r) < 0),
                    expiringValue = Sum(r => Days(r) >= 0),
                }
            }
        });
    }

    // ---------------------------------------------------------------- counts

    /// <summary>Counting the pharmacy is the pharmacist's job; every other store needs INVENTORY.COUNT.</summary>
    private static async Task<bool> CanCountAsync(HttpContext ctx, SqlConnection conn, SqlTransaction? tx, int locationId, bool approve)
    {
        if (ctx.User.HasPermission("INVENTORY.MANAGE")) return true;
        if (ctx.User.HasPermission(approve ? "INVENTORY.ADJUST" : "INVENTORY.COUNT")) return true;
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT ISNULL(MAX(CAST(IsPharmacy AS INT)), 0) FROM inventory.InventoryLocations WHERE InventoryLocationID=@ID";
        cmd.Parameters.AddWithValue("@ID", locationId);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync()) == 1 && ctx.User.HasPermission("PHARMACY.MANAGE");
    }

    private static async Task<IResult> GetCountsAsync(HttpContext ctx, Db db)
    {
        if (!CanStores(ctx) && !CanPharmacy(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200 c.InventoryCountID, c.CountNo, c.CountDate, c.CountStatus, c.Notes, c.ApprovedAt, c.CancelReason,
       l.InventoryLocationID, l.LocationNameAr, l.IsPharmacy, su.DisplayName AS StartedBy, au.DisplayName AS ApprovedBy,
       a.AdjustmentVoucherNo,
       (SELECT COUNT(*) FROM inventory.InventoryCountItems ci WHERE ci.InventoryCountID = c.InventoryCountID) AS LinesCount,
       (SELECT COUNT(*) FROM inventory.InventoryCountItems ci WHERE ci.InventoryCountID = c.InventoryCountID AND ci.CountedQty <> ci.BookQty) AS DiffLines
FROM inventory.InventoryCounts c
INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = c.InventoryLocationID
LEFT JOIN sec.Users su ON su.UserID = c.StartedByUserID
LEFT JOIN sec.Users au ON au.UserID = c.ApprovedByUserID
LEFT JOIN inventory.StockAdjustmentVouchers a ON a.StockAdjustmentVoucherID = c.StockAdjustmentVoucherID
WHERE (@Stores = 1 AND l.IsPharmacy = 0) OR (@Pharmacy = 1 AND l.IsPharmacy = 1)
ORDER BY CASE c.CountStatus WHEN N'IN_PROGRESS' THEN 0 ELSE 1 END, c.CountDate DESC;";
        cmd.Parameters.AddWithValue("@Stores", CanStores(ctx) ? 1 : 0);
        cmd.Parameters.AddWithValue("@Pharmacy", CanPharmacy(ctx) ? 1 : 0);
        return Results.Ok(new { success = true, data = await ReadAsync(cmd) });
    }

    private static async Task<IResult> GetCountAsync(HttpContext ctx, Db db, long id)
    {
        if (!CanStores(ctx) && !CanPharmacy(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var head = conn.CreateCommand();
        head.CommandText = @"
SELECT c.InventoryCountID, c.CountNo, c.CountDate, c.CountStatus, c.Notes, c.ApprovedAt, c.CancelReason,
       l.InventoryLocationID, l.LocationNameAr, l.IsPharmacy, a.AdjustmentVoucherNo, su.DisplayName AS StartedBy, au.DisplayName AS ApprovedBy
FROM inventory.InventoryCounts c
INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = c.InventoryLocationID
LEFT JOIN sec.Users su ON su.UserID = c.StartedByUserID
LEFT JOIN sec.Users au ON au.UserID = c.ApprovedByUserID
LEFT JOIN inventory.StockAdjustmentVouchers a ON a.StockAdjustmentVoucherID = c.StockAdjustmentVoucherID
WHERE c.InventoryCountID = @ID;";
        head.Parameters.AddWithValue("@ID", id);
        var header = (await ReadAsync(head)).FirstOrDefault();
        if (header is null) return Results.NotFound(new { success = false, message = "الجرد غير موجود" });
        var isPharmacy = Convert.ToBoolean(header["isPharmacy"]);
        if (isPharmacy ? !CanPharmacy(ctx) : !CanStores(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var lines = conn.CreateCommand();
        lines.CommandText = @"
SELECT ci.InventoryCountItemID, ci.InventoryItemID, i.ItemCode, i.ItemNameAr, u.UnitNameAr, ci.InventoryBatchID, b.BatchNo, b.ExpiryDate,
       ci.BookQty, ci.CountedQty, ci.CountedQty - ci.BookQty AS DifferenceQty, ci.UnitCost, ci.Notes
FROM inventory.InventoryCountItems ci
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = ci.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = ci.InventoryBatchID
WHERE ci.InventoryCountID = @ID
ORDER BY i.ItemNameAr, b.ExpiryDate;";
        lines.Parameters.AddWithValue("@ID", id);
        return Results.Ok(new { success = true, data = new { header, items = await ReadAsync(lines) } });
    }

    private static async Task<IResult> StartCountAsync(HttpContext ctx, Db db, CountStartInput input)
    {
        if (input.InventoryLocationId <= 0) return Bad("اختر المخزن المراد جرده.");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            if (!await CanCountAsync(ctx, conn, tx, input.InventoryLocationId, approve: false)) return PermissionExtensions.ForbiddenArabic();
            await using (var open = conn.CreateCommand())
            {
                open.Transaction = tx;
                open.CommandText = "SELECT TOP 1 CountNo FROM inventory.InventoryCounts WITH (UPDLOCK, HOLDLOCK) WHERE InventoryLocationID=@Loc AND CountStatus=N'IN_PROGRESS'";
                open.Parameters.AddWithValue("@Loc", input.InventoryLocationId);
                if (await open.ExecuteScalarAsync() is string existing) return Bad($"يوجد جرد مفتوح لهذا المخزن ({existing}). اعتمده أو ألغه أولًا.");
            }
            var countNo = await Numbering.NextAsync(conn, "INV_COUNT", tx);
            await using var head = conn.CreateCommand();
            head.Transaction = tx;
            head.CommandText = @"
INSERT INTO inventory.InventoryCounts (CountNo, InventoryLocationID, CountType, CountDate, CountStatus, StartedByUserID, Notes)
OUTPUT INSERTED.InventoryCountID
VALUES (@No, @Loc, N'PERIODIC', SYSDATETIME(), N'IN_PROGRESS', @UserID, @Notes);";
            head.Parameters.AddWithValue("@No", countNo);
            head.Parameters.AddWithValue("@Loc", input.InventoryLocationId);
            head.Parameters.AddWithValue("@UserID", UserId(ctx));
            head.Parameters.AddWithValue("@Notes", (object?)input.Notes?.Trim() ?? DBNull.Value);
            var countId = Convert.ToInt64(await head.ExecuteScalarAsync());

            // Book balance of every batch in the store; HOLDLOCK keeps movements out until the count row is visible.
            await using var snap = conn.CreateCommand();
            snap.Transaction = tx;
            snap.CommandText = @"
INSERT INTO inventory.InventoryCountItems (InventoryCountID, InventoryItemID, InventoryBatchID, BookQty, CountedQty, UnitCost)
SELECT @CountID, sm.InventoryItemID, sm.InventoryBatchID, SUM(sm.QuantityIn - sm.QuantityOut), SUM(sm.QuantityIn - sm.QuantityOut),
       MAX(COALESCE(b.UnitCost, i.LastPurchasePrice))
FROM inventory.StockMovements sm WITH (HOLDLOCK)
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = sm.InventoryItemID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = sm.InventoryBatchID
WHERE sm.InventoryLocationID = @Loc
GROUP BY sm.InventoryItemID, sm.InventoryBatchID
HAVING SUM(sm.QuantityIn - sm.QuantityOut) <> 0;";
            snap.Parameters.AddWithValue("@CountID", countId);
            snap.Parameters.AddWithValue("@Loc", input.InventoryLocationId);
            var lines = await snap.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "INVENTORY_COUNT_START", "inventory.InventoryCounts", countId.ToString(), null, $"{countNo} lines={lines}", tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = $"بدأ الجرد {countNo}. حركة هذا المخزن موقوفة حتى اعتماد الجرد أو إلغائه.", data = new { inventoryCountId = countId, countNo, lines } });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<(IResult? Error, int LocationId, string CountNo)> LockOpenCountAsync(HttpContext ctx, SqlConnection conn, SqlTransaction tx, long id, bool approve)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = "SELECT CountStatus, InventoryLocationID, CountNo FROM inventory.InventoryCounts WITH (UPDLOCK, HOLDLOCK) WHERE InventoryCountID=@ID";
        cmd.Parameters.AddWithValue("@ID", id);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return (Results.NotFound(new { success = false, message = "الجرد غير موجود" }), 0, "");
        var status = reader.GetString(0);
        var loc = reader.GetInt32(1);
        var no = reader.GetString(2);
        await reader.DisposeAsync();
        if (!await CanCountAsync(ctx, conn, tx, loc, approve)) return (PermissionExtensions.ForbiddenArabic(), loc, no);
        if (status != "IN_PROGRESS") return (Bad(status == "APPROVED" ? "الجرد معتمد مسبقًا." : "الجرد ليس مفتوحًا."), loc, no);
        return (null, loc, no);
    }

    private static async Task<IResult> SaveCountAsync(HttpContext ctx, Db db, long id, CountSaveInput input)
    {
        var lines = input.Lines ?? [];
        if (lines.Any(l => l.CountedQty < 0)) return Bad("الكمية المعدودة لا تكون سالبة.");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var (error, _, _) = await LockOpenCountAsync(ctx, conn, tx, id, approve: false);
            if (error is not null) return error;
            foreach (var line in lines)
            {
                await using var cmd = conn.CreateCommand();
                cmd.Transaction = tx;
                cmd.CommandText = "UPDATE inventory.InventoryCountItems SET CountedQty=@Qty, Notes=@Notes WHERE InventoryCountItemID=@LineID AND InventoryCountID=@ID";
                cmd.Parameters.AddWithValue("@Qty", line.CountedQty);
                cmd.Parameters.AddWithValue("@Notes", string.IsNullOrWhiteSpace(line.Notes) ? DBNull.Value : line.Notes.Trim());
                cmd.Parameters.AddWithValue("@LineID", line.InventoryCountItemId);
                cmd.Parameters.AddWithValue("@ID", id);
                if (await cmd.ExecuteNonQueryAsync() == 0) throw new BusinessRuleException($"سطر الجرد {line.InventoryCountItemId} لا يتبع هذا الجرد.");
            }
            if (input.Notes is not null)
            {
                await using var n = conn.CreateCommand();
                n.Transaction = tx;
                n.CommandText = "UPDATE inventory.InventoryCounts SET Notes=@Notes WHERE InventoryCountID=@ID";
                n.Parameters.AddWithValue("@Notes", input.Notes.Trim());
                n.Parameters.AddWithValue("@ID", id);
                await n.ExecuteNonQueryAsync();
            }
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ الكميات المعدودة" });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<IResult> ApproveCountAsync(HttpContext ctx, Db db, long id)
    {
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var (error, locationId, countNo) = await LockOpenCountAsync(ctx, conn, tx, id, approve: true);
            if (error is not null) return error;

            // Close the count first: the freeze trigger then lets the adjustment movements through.
            await Exec(conn, tx, "UPDATE inventory.InventoryCounts SET CountStatus=N'APPROVED', ApprovedByUserID=@UserID, ApprovedAt=SYSDATETIME() WHERE InventoryCountID=@ID",
                ("@UserID", UserId(ctx)), ("@ID", id));
            // DifferenceQty is a computed column (CountedQty - BookQty).

            await using var read = conn.CreateCommand();
            read.Transaction = tx;
            read.CommandText = "SELECT InventoryCountItemID, InventoryItemID, InventoryBatchID, BookQty, CountedQty, DifferenceQty, UnitCost, Notes FROM inventory.InventoryCountItems WHERE InventoryCountID=@ID AND DifferenceQty <> 0";
            read.Parameters.AddWithValue("@ID", id);
            var diffs = await ReadAsync(read);

            string? adjustmentNo = null;
            if (diffs.Count > 0)
            {
                adjustmentNo = await Numbering.NextAsync(conn, "ADJUSTMENT", tx);
                var adjId = await Scalar<long>(conn, tx, @"
INSERT INTO inventory.StockAdjustmentVouchers (AdjustmentVoucherNo, InventoryLocationID, AdjustmentTypeCode, AdjustmentDate, AdjustmentStatus, ReasonText, CreatedByUserID, ApprovedByUserID, ApprovedAt)
OUTPUT INSERTED.StockAdjustmentVoucherID
VALUES (@No, @Loc, N'COUNT_DIFF', SYSDATETIME(), N'APPROVED', @Reason, @UserID, @UserID, SYSDATETIME());",
                    ("@No", adjustmentNo), ("@Loc", locationId), ("@Reason", $"فروقات الجرد {countNo}"), ("@UserID", UserId(ctx)));
                foreach (var d in diffs)
                {
                    var diff = Convert.ToDecimal(d["differenceQty"]);
                    var movementId = await Scalar<long>(conn, tx, @"
DECLARE @NewMovementIds TABLE (ID BIGINT);
INSERT INTO inventory.StockMovements (InventoryItemID, InventoryBatchID, InventoryLocationID, MovementDate, MovementType, QuantityIn, QuantityOut, UnitCost, ReferenceType, ReferenceID, Notes, CreatedByUserID)
OUTPUT INSERTED.StockMovementID INTO @NewMovementIds
VALUES (@Item, @Batch, @Loc, SYSDATETIME(), N'ADJUSTMENT', @In, @Out, @Cost, N'STOCK_ADJUSTMENT', @AdjID, @Notes, @UserID);
SELECT TOP 1 ID FROM @NewMovementIds;",
                        ("@Item", d["inventoryItemID"]), ("@Batch", d["inventoryBatchID"]), ("@Loc", locationId), ("@In", diff > 0 ? diff : 0m), ("@Out", diff < 0 ? -diff : 0m),
                        ("@Cost", d["unitCost"]), ("@AdjID", adjId), ("@Notes", $"جرد {countNo}"), ("@UserID", UserId(ctx)));
                    await Exec(conn, tx, @"
INSERT INTO inventory.StockAdjustmentVoucherItems (StockAdjustmentVoucherID, InventoryItemID, InventoryBatchID, SystemQty, PhysicalQty, UnitCost, StockMovementID, Notes)
VALUES (@AdjID, @Item, @Batch, @Book, @Counted, @Cost, @Mov, @Notes);",
                        ("@AdjID", adjId), ("@Item", d["inventoryItemID"]), ("@Batch", d["inventoryBatchID"]), ("@Book", d["bookQty"]), ("@Counted", d["countedQty"]),
                        ("@Cost", d["unitCost"]), ("@Mov", movementId), ("@Notes", d["notes"]));
                    await Exec(conn, tx, "UPDATE inventory.InventoryCountItems SET AdjustmentStockMovementID=@Mov WHERE InventoryCountItemID=@LineID",
                        ("@Mov", movementId), ("@LineID", d["inventoryCountItemID"]));
                }
                await Exec(conn, tx, "UPDATE inventory.InventoryCounts SET StockAdjustmentVoucherID=@AdjID WHERE InventoryCountID=@ID", ("@AdjID", adjId), ("@ID", id));
            }
            await AuditWriter.WriteAsync(conn, ctx, "INVENTORY_COUNT_APPROVE", "inventory.InventoryCounts", id.ToString(), null, $"{countNo} diffs={diffs.Count} adjustment={adjustmentNo ?? "-"}", tx);
            await tx.CommitAsync();
            var message = adjustmentNo is null
                ? $"تم اعتماد الجرد {countNo} بدون فروقات، وعادت حركة المخزن."
                : $"تم اعتماد الجرد {countNo} وإنشاء سند التسوية {adjustmentNo} بعدد {diffs.Count} فرق، وعادت حركة المخزن.";
            return Results.Ok(new { success = true, message, data = new { adjustmentNo, differences = diffs.Count } });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<IResult> CancelCountAsync(HttpContext ctx, Db db, long id, CountCancelInput input)
    {
        if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Trim().Length < 3) return Bad("اكتب سبب إلغاء الجرد.");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var (error, _, countNo) = await LockOpenCountAsync(ctx, conn, tx, id, approve: false);
            if (error is not null) return error;
            await Exec(conn, tx, "UPDATE inventory.InventoryCounts SET CountStatus=N'CANCELLED', CancelReason=@Reason WHERE InventoryCountID=@ID", ("@Reason", input.Reason.Trim()), ("@ID", id));
            await AuditWriter.WriteAsync(conn, ctx, "INVENTORY_COUNT_CANCEL", "inventory.InventoryCounts", id.ToString(), null, input.Reason.Trim(), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = $"تم إلغاء الجرد {countNo} وعادت حركة المخزن." });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    // ---------------------------------------------------------------- return from issue

    private const string ReturnableSql = @"
SELECT ii.IssueVoucherItemID, ii.InventoryItemID, i.ItemCode, i.ItemNameAr, u.UnitNameAr, ii.InventoryBatchID,
       COALESCE(ii.BatchNoSnapshot, b.BatchNo) AS BatchNo, COALESCE(ii.ExpiryDateSnapshot, b.ExpiryDate) AS ExpiryDate,
       ii.Quantity AS IssuedQty, ii.UnitCost,
       ISNULL((SELECT SUM(ri.Quantity) FROM inventory.ReturnVoucherItems ri
               INNER JOIN inventory.ReturnVouchers rv ON rv.ReturnVoucherID = ri.ReturnVoucherID
               WHERE ri.SourceIssueVoucherItemID = ii.IssueVoucherItemID AND rv.ReturnStatus IN (N'DRAFT', N'APPROVED')), 0) AS ReturnedQty
FROM inventory.IssueVoucherItems ii
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = ii.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = ii.InventoryBatchID
WHERE ii.IssueVoucherID = @ID
ORDER BY i.ItemNameAr;";

    private static async Task<IResult?> CanReturnAsync(HttpContext ctx, SqlConnection conn, SqlTransaction? tx, long issueId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"SELECT v.IssueStatus, l.IsPharmacy FROM inventory.IssueVouchers v INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID WHERE v.IssueVoucherID=@ID";
        cmd.Parameters.AddWithValue("@ID", issueId);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync()) return Results.NotFound(new { success = false, message = "فاتورة الصرف غير موجودة" });
        var status = reader.GetString(0);
        var pharmacy = reader.GetBoolean(1);
        var allowed = ctx.User.HasPermission("INVENTORY.RETURN") || ctx.User.HasPermission("INVENTORY.MANAGE") || (pharmacy && ctx.User.HasPermission("PHARMACY.MANAGE"));
        if (!allowed) return PermissionExtensions.ForbiddenArabic();
        if (status != "APPROVED") return Bad("المرتجع يُنشأ من فاتورة صرف معتمدة فقط.");
        return null;
    }

    private static async Task<IResult> GetReturnableAsync(HttpContext ctx, Db db, long id)
    {
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var blocked = await CanReturnAsync(ctx, conn, null, id);
        if (blocked is not null) return blocked;
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = ReturnableSql;
        cmd.Parameters.AddWithValue("@ID", id);
        var rows = await ReadAsync(cmd);
        foreach (var r in rows) r["remainingQty"] = Convert.ToDecimal(r["issuedQty"]) - Convert.ToDecimal(r["returnedQty"]);
        return Results.Ok(new { success = true, data = rows });
    }

    private static async Task<IResult> CreateReturnFromIssueAsync(HttpContext ctx, Db db, long id, IssueReturnInput input)
    {
        var lines = (input.Items ?? []).Where(l => l.Quantity != 0).ToArray();
        if (lines.Length == 0) return Bad("أدخل كمية مرتجعة لصنف واحد على الأقل.");
        if (lines.Any(l => l.Quantity < 0)) return Bad("الكمية المرتجعة لا تكون سالبة.");
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            // Lock the issue so two returns from it cannot both pass the remaining-quantity check.
            await Exec(conn, tx, "SELECT IssueVoucherID FROM inventory.IssueVouchers WITH (UPDLOCK, HOLDLOCK) WHERE IssueVoucherID=@ID", ("@ID", id));
            var blocked = await CanReturnAsync(ctx, conn, tx, id);
            if (blocked is not null) return blocked;
            await using var cmd = conn.CreateCommand();
            cmd.Transaction = tx;
            cmd.CommandText = ReturnableSql;
            cmd.Parameters.AddWithValue("@ID", id);
            var available = (await ReadAsync(cmd)).ToDictionary(r => Convert.ToInt64(r["issueVoucherItemID"]));
            var errors = new List<string>();
            foreach (var line in lines)
            {
                if (!available.TryGetValue(line.IssueVoucherItemId, out var row)) { errors.Add($"السطر {line.IssueVoucherItemId} لا يتبع هذه الفاتورة."); continue; }
                var remaining = Convert.ToDecimal(row["issuedQty"]) - Convert.ToDecimal(row["returnedQty"]);
                if (line.Quantity > remaining) errors.Add($"«{row["itemNameAr"]}»: المتبقي القابل للإرجاع {remaining:0.###} والمطلوب {line.Quantity:0.###}.");
            }
            if (errors.Count > 0) return Bad(string.Join(Environment.NewLine, errors));

            var no = await Numbering.NextAsync(conn, "RETURN", tx);
            var returnId = await Scalar<long>(conn, tx, @"
INSERT INTO inventory.ReturnVouchers (ReturnVoucherNo, ReturnTypeCode, PatientID, DialysisSessionID, InventoryLocationID, ReturnDate, ReturnStatus, Notes, CreatedByUserID, SourceIssueVoucherID)
OUTPUT INSERTED.ReturnVoucherID
SELECT @No, CASE WHEN v.PatientID IS NULL THEN N'DEPARTMENT' ELSE N'PATIENT' END, v.PatientID, v.DialysisSessionID, v.InventoryLocationID, SYSDATETIME(), N'DRAFT',
       CONCAT(N'مرتجع من فاتورة الصرف ', v.IssueVoucherNo, CASE WHEN @Notes IS NULL THEN N'' ELSE N' - ' + @Notes END), @UserID, v.IssueVoucherID
FROM inventory.IssueVouchers v WHERE v.IssueVoucherID = @ID;",
                ("@No", no), ("@Notes", string.IsNullOrWhiteSpace(input.Notes) ? null : input.Notes.Trim()), ("@UserID", UserId(ctx)), ("@ID", id));
            foreach (var line in lines)
            {
                var row = available[line.IssueVoucherItemId];
                await Exec(conn, tx, @"
INSERT INTO inventory.ReturnVoucherItems (ReturnVoucherID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, Notes, SourceIssueVoucherItemID)
VALUES (@RID, @Item, @Batch, @Qty, @Cost, @Notes, @Src);",
                    ("@RID", returnId), ("@Item", row["inventoryItemID"]), ("@Batch", row["inventoryBatchID"]), ("@Qty", line.Quantity), ("@Cost", row["unitCost"]),
                    ("@Notes", string.IsNullOrWhiteSpace(line.Notes) ? null : line.Notes.Trim()), ("@Src", line.IssueVoucherItemId));
            }
            await AuditWriter.WriteAsync(conn, ctx, "RETURN_FROM_ISSUE", "inventory.ReturnVouchers", returnId.ToString(), null, $"issue={id} lines={lines.Length}", tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = $"تم إنشاء المرتجع {no} كمسودة. يعود الرصيد إلى المخزن بعد اعتماده.", data = new { voucherId = returnId, voucherNo = no } });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    /// <summary>Approving a return linked to an issue: the total approved for each issue line must stay within what was issued.</summary>
    public static async Task EnsureReturnWithinIssueAsync(SqlConnection conn, SqlTransaction tx, long returnId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT TOP 1 i.ItemNameAr, ii.Quantity,
       (SELECT SUM(x.Quantity) FROM inventory.ReturnVoucherItems x INNER JOIN inventory.ReturnVouchers xv ON xv.ReturnVoucherID = x.ReturnVoucherID
        WHERE x.SourceIssueVoucherItemID = ii.IssueVoucherItemID AND (xv.ReturnStatus = N'APPROVED' OR xv.ReturnVoucherID = @RID)) AS Returned
FROM inventory.ReturnVoucherItems ri
INNER JOIN inventory.IssueVoucherItems ii WITH (UPDLOCK) ON ii.IssueVoucherItemID = ri.SourceIssueVoucherItemID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = ii.InventoryItemID
WHERE ri.ReturnVoucherID = @RID
  AND (SELECT SUM(x.Quantity) FROM inventory.ReturnVoucherItems x INNER JOIN inventory.ReturnVouchers xv ON xv.ReturnVoucherID = x.ReturnVoucherID
       WHERE x.SourceIssueVoucherItemID = ii.IssueVoucherItemID AND (xv.ReturnStatus = N'APPROVED' OR xv.ReturnVoucherID = @RID)) > ii.Quantity;";
        cmd.Parameters.AddWithValue("@RID", returnId);
        await using var reader = await cmd.ExecuteReaderAsync();
        if (await reader.ReadAsync())
            throw new BusinessRuleException($"المرتجع من الصنف «{reader.GetString(0)}» يتجاوز الكمية المصروفة في الفاتورة ({reader.GetDecimal(1):0.###}).");
    }

    // ---------------------------------------------------------------- helpers

    private static IResult Bad(string message) => Results.BadRequest(new { success = false, message });

    private static int UserId(HttpContext ctx) =>
        int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");

    private static async Task Exec(SqlConnection conn, SqlTransaction tx, string sql, params (string Name, object? Value)[] args)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var (n, v) in args) cmd.Parameters.AddWithValue(n, v ?? DBNull.Value);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<T> Scalar<T>(SqlConnection conn, SqlTransaction tx, string sql, params (string Name, object? Value)[] args)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var (n, v) in args) cmd.Parameters.AddWithValue(n, v ?? DBNull.Value);
        return (T)Convert.ChangeType(await cmd.ExecuteScalarAsync()!, typeof(T));
    }

    private static async Task<List<Dictionary<string, object?>>> ReadAsync(SqlCommand cmd)
    {
        var result = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
            for (var i = 0; i < reader.FieldCount; i++)
            {
                var name = reader.GetName(i);
                row[char.ToLowerInvariant(name[0]) + name[1..]] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            }
            result.Add(row);
        }
        return result;
    }
}
