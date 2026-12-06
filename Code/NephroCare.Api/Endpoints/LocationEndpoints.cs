using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public sealed record LocationInput(string? LocationCode, string? LocationNameAr, bool IsPharmacy, bool IsMainStore, bool IsActive);

/// <summary>Stock locations (main store, pharmacy, department stores), managed from the additions screen.</summary>
public static class LocationEndpoints
{
    public static IEndpointRouteBuilder MapLocationEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/inventory/locations").RequireAuthorization().WithTags("Inventory");
        group.MapGet("", ListAsync);
        group.MapPost("", (HttpContext ctx, Db db, LocationInput input) => SaveAsync(ctx, db, null, input));
        group.MapPut("/{id:int}", (HttpContext ctx, Db db, int id, LocationInput input) => SaveAsync(ctx, db, id, input));
        return app;
    }

    private static async Task<IResult> ListAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("INVENTORY.VIEW") && !ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT l.InventoryLocationID, l.LocationCode, l.LocationNameAr, l.IsPharmacy, l.IsMainStore, l.IsActive,
       ISNULL((SELECT SUM(sm.QuantityIn - sm.QuantityOut) FROM inventory.StockMovements sm WHERE sm.InventoryLocationID = l.InventoryLocationID), 0) AS TotalQty
FROM inventory.InventoryLocations l
ORDER BY l.IsMainStore DESC, l.IsPharmacy DESC, l.LocationNameAr;";
        var rows = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>();
            for (var i = 0; i < reader.FieldCount; i++)
            {
                var name = reader.GetName(i);
                row[char.ToLowerInvariant(name[0]) + name[1..]] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            }
            rows.Add(row);
        }
        return Results.Ok(new { success = true, data = rows });
    }

    private static async Task<IResult> SaveAsync(HttpContext ctx, Db db, int? id, LocationInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        var code = input.LocationCode?.Trim().ToUpperInvariant();
        var name = input.LocationNameAr?.Trim();
        var errors = new List<string>();
        if (string.IsNullOrWhiteSpace(code)) errors.Add("كود الموقع مطلوب.");
        if (string.IsNullOrWhiteSpace(name)) errors.Add("اسم الموقع مطلوب.");
        if (input.IsPharmacy && input.IsMainStore) errors.Add("الموقع لا يكون صيدلية ومخزنا رئيسيا معا.");
        if (errors.Count > 0) return Results.BadRequest(new { success = false, message = string.Join(Environment.NewLine, errors) });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            async Task<int> Count(string sql)
            {
                await using var c = conn.CreateCommand();
                c.Transaction = tx;
                c.CommandText = sql;
                c.Parameters.AddWithValue("@ID", (object?)id ?? DBNull.Value);
                c.Parameters.AddWithValue("@Code", code!);
                return Convert.ToInt32(await c.ExecuteScalarAsync());
            }
            if (id.HasValue && await Count("SELECT COUNT(*) FROM inventory.InventoryLocations WHERE InventoryLocationID=@ID") == 0)
                return Results.NotFound(new { success = false, message = "الموقع غير موجود" });
            if (await Count("SELECT COUNT(*) FROM inventory.InventoryLocations WHERE LocationCode=@Code AND (@ID IS NULL OR InventoryLocationID<>@ID)") > 0)
                errors.Add("كود الموقع مستخدم لموقع آخر.");
            if (input.IsMainStore && input.IsActive && await Count("SELECT COUNT(*) FROM inventory.InventoryLocations WHERE IsMainStore=1 AND IsActive=1 AND (@ID IS NULL OR InventoryLocationID<>@ID)") > 0)
                errors.Add("يوجد مخزن رئيسي فعال آخر. المركز يعمل بمخزن رئيسي واحد.");
            if (input.IsPharmacy && input.IsActive && await Count("SELECT COUNT(*) FROM inventory.InventoryLocations WHERE IsPharmacy=1 AND IsActive=1 AND (@ID IS NULL OR InventoryLocationID<>@ID)") > 0)
                errors.Add("توجد صيدلية فعالة أخرى. المركز يعمل بصيدلية واحدة.");
            if (id.HasValue && !input.IsActive && await Count("SELECT ISNULL(SUM(QuantityIn-QuantityOut),0) FROM inventory.StockMovements WHERE InventoryLocationID=@ID") != 0)
                errors.Add("لا يمكن إيقاف موقع عليه رصيد. حوّل رصيده أولا.");
            if (id.HasValue && (!input.IsMainStore || !input.IsActive) && await Count("SELECT COUNT(*) FROM inventory.InventoryLocations WHERE InventoryLocationID=@ID AND IsMainStore=1") > 0
                && await Count("SELECT COUNT(*) FROM inventory.InventoryLocations WHERE IsMainStore=1 AND IsActive=1 AND InventoryLocationID<>@ID") == 0)
                errors.Add("لا يمكن إلغاء المخزن الرئيسي الوحيد. حدد مخزنا رئيسيا آخر أولا.");
            if (errors.Count > 0)
            {
                await tx.RollbackAsync();
                return Results.BadRequest(new { success = false, message = string.Join(Environment.NewLine, errors) });
            }

            await using var cmd = conn.CreateCommand();
            cmd.Transaction = tx;
            cmd.CommandText = id.HasValue
                ? "UPDATE inventory.InventoryLocations SET LocationCode=@Code, LocationNameAr=@Name, IsPharmacy=@Ph, IsMainStore=@Main, IsActive=@Active WHERE InventoryLocationID=@ID; SELECT @ID;"
                : "INSERT INTO inventory.InventoryLocations (LocationCode, LocationNameAr, IsPharmacy, IsMainStore, IsActive) OUTPUT INSERTED.InventoryLocationID VALUES (@Code, @Name, @Ph, @Main, @Active);";
            cmd.Parameters.AddWithValue("@ID", (object?)id ?? DBNull.Value);
            cmd.Parameters.AddWithValue("@Code", code!);
            cmd.Parameters.AddWithValue("@Name", name!);
            cmd.Parameters.AddWithValue("@Ph", input.IsPharmacy);
            cmd.Parameters.AddWithValue("@Main", input.IsMainStore);
            cmd.Parameters.AddWithValue("@Active", input.IsActive);
            var newId = Convert.ToInt32(await cmd.ExecuteScalarAsync());
            await AuditWriter.WriteAsync(conn, ctx, id.HasValue ? "UPDATE_LOCATION" : "CREATE_LOCATION", "inventory.InventoryLocations", newId.ToString(), null, $"{code} {name}", tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = id.HasValue ? "تم تعديل الموقع" : "تمت إضافة الموقع", data = new { inventoryLocationId = newId } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }
}
