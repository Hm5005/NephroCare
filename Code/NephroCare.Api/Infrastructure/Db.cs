using Microsoft.Data.SqlClient;

namespace NephroCare.Api.Infrastructure;

public sealed class Db(IConfiguration configuration)
{
    private readonly string _connectionString = configuration.GetConnectionString("NephroCare")
        ?? throw new InvalidOperationException("ConnectionStrings:NephroCare is missing.");

    public SqlConnection CreateConnection() => new(_connectionString);
}
