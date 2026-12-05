using System.Text;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using NephroCare.Api.Endpoints;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

var builder = WebApplication.CreateBuilder(args);

// Secrets (database connection, JWT key) never live in appsettings.json.
// They come from appsettings.Local.json next to the app (not in Git), or from environment variables
// such as ConnectionStrings__NephroCare and Jwt__Key, which take precedence.
builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: false);
builder.Configuration.AddEnvironmentVariables();

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();
builder.Services.AddCors(options =>
{
    options.AddPolicy("Frontend", policy =>
    {
        var origins = builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>()
            ?? new[] { "http://localhost:5173", "http://127.0.0.1:5173" };

        policy.WithOrigins(origins)
            .AllowAnyHeader()
            .AllowAnyMethod();
    });
});

builder.Services.AddSingleton<Db>();
builder.Services.AddSingleton<JwtTokenService>();
builder.Services.AddScoped<DatabaseSeeder>();

var jwtKey = builder.Configuration["Jwt:Key"];
// The key that used to be in appsettings.json is public now: refuse it, and refuse short keys.
const string RetiredJwtKey = "NephroCare_Local_Network_Development_Key_Change_In_Production_2026_05";
if (string.IsNullOrWhiteSpace(jwtKey) || jwtKey.Length < 32 || jwtKey == RetiredJwtKey)
    throw new InvalidOperationException(
        "Jwt:Key is missing, shorter than 32 characters, or the retired default key. " +
        "Set a long random key in appsettings.Local.json (see appsettings.Local.example.json) or in the Jwt__Key environment variable.");
if (string.IsNullOrWhiteSpace(builder.Configuration.GetConnectionString("NephroCare")))
    throw new InvalidOperationException(
        "ConnectionStrings:NephroCare is missing. Set it in appsettings.Local.json or in the ConnectionStrings__NephroCare environment variable.");
var signingKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey));

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidIssuer = builder.Configuration["Jwt:Issuer"],
            ValidateAudience = true,
            ValidAudience = builder.Configuration["Jwt:Audience"],
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = signingKey,
            ValidateLifetime = true,
            ClockSkew = TimeSpan.FromMinutes(2)
        };
    });

builder.Services.AddAuthorization();

var app = builder.Build();

using (var scope = app.Services.CreateScope())
{
    await scope.ServiceProvider.GetRequiredService<DatabaseSeeder>().EnsureSeedDataAsync();
}

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseCors("Frontend");
app.UseAuthentication();
app.UseAuthorization();

app.MapGet("/api/health", () => Results.Ok(new { success = true, message = "NephroCare API is running" }));
app.MapAuthEndpoints();
app.MapDashboardEndpoints();
app.MapPatientEndpoints();
app.MapStaffEndpoints();
app.MapUserEndpoints();
app.MapSessionEndpoints();
app.MapLabEndpoints();
app.MapDoctorEndpoints();
app.MapOperationsEndpoints();
app.MapEnterpriseEndpoints();

app.Run();
