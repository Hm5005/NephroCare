using Microsoft.Data.SqlClient;

namespace NephroCare.Api.Infrastructure;

public static class AuditWriter
{
    public static async Task WriteAsync(SqlConnection conn, HttpContext ctx, string action, string entity, string? entityId, string? oldValue, string? newValue, SqlTransaction? tx = null)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
INSERT INTO audit.AuditLogs (UserID, ActionName, EntityName, EntityID, OldValue, NewValue, IPAddress, UserAgent)
VALUES (@UserID, @ActionName, @EntityName, @EntityID, @OldValue, @NewValue, @IPAddress, @UserAgent);";
        cmd.Parameters.AddWithValue("@UserID", GetUserId(ctx));
        cmd.Parameters.AddWithValue("@ActionName", action);
        cmd.Parameters.AddWithValue("@EntityName", entity);
        cmd.Parameters.AddWithValue("@EntityID", string.IsNullOrWhiteSpace(entityId) ? DBNull.Value : entityId);
        cmd.Parameters.AddWithValue("@OldValue", string.IsNullOrWhiteSpace(oldValue) ? DBNull.Value : oldValue);
        cmd.Parameters.AddWithValue("@NewValue", string.IsNullOrWhiteSpace(newValue) ? DBNull.Value : newValue);
        cmd.Parameters.AddWithValue("@IPAddress", ctx.Connection.RemoteIpAddress?.ToString() ?? "");
        cmd.Parameters.AddWithValue("@UserAgent", ctx.Request.Headers.UserAgent.ToString());
        await cmd.ExecuteNonQueryAsync();
    }

    private static int GetUserId(HttpContext ctx)
    {
        return int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");
    }
}
