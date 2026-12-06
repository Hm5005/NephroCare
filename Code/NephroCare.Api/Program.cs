using System.Text;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using NephroCare.Api.Endpoints;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

var builder = WebApplication.CreateBuilder(new WebApplicationOptions
{
    Args = args,
    // Installed as a Windows service the working folder is C:\Windows\System32: settings, wwwroot and
    // appsettings.Local.json are read from the application's own folder instead.
    ContentRootPath = AppContext.BaseDirectory
});

// Runs as a Windows service when started by the Service Control Manager, as a console app otherwise.
builder.Host.UseWindowsService(options => options.ServiceName = "NephroCare");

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
builder.Services.AddSingleton<AutoBackupService>();
builder.Services.AddHostedService(sp => sp.GetRequiredService<AutoBackupService>());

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

// Production: the built web screens (wwwroot) are served by this same app, on the same address as the API.
// (Development has no wwwroot: Vite serves the screens on its own port.)
if (Directory.Exists(Path.Combine(AppContext.BaseDirectory, "wwwroot")))
{
    app.UseDefaultFiles();
    app.UseStaticFiles();
}

app.UseCors("Frontend");
app.UseAuthentication();
app.UseAuthorization();

// A broken business rule (short stock, expired batch, document already approved...) is the user's to fix:
// answer 400 with the Arabic message instead of a server error. Transactions roll back on the way out.
app.Use(async (ctx, next) =>
{
    try { await next(); }
    catch (NephroCare.Api.Infrastructure.BusinessRuleException ex) when (!ctx.Response.HasStarted)
    {
        ctx.Response.StatusCode = StatusCodes.Status400BadRequest;
        await ctx.Response.WriteAsJsonAsync(new { success = false, message = ex.Message });
    }
    // Database rules (triggers raise Arabic messages with RAISERROR/THROW) and duplicate keys are also the
    // user's to fix: show the rule, never the raw SQL error.
    catch (Microsoft.Data.SqlClient.SqlException ex) when (!ctx.Response.HasStarted && (ex.Number >= 50000 || ex.Number is 2601 or 2627 or 547))
    {
        var message = ex.Number switch
        {
            2601 or 2627 => "القيمة مسجلة من قبل (رقم أو رمز مكرر).",
            547 => "لا يمكن تنفيذ العملية لأنها تخالف ارتباط البيانات (سجل مرتبط أو غير موجود).",
            _ => ex.Errors.Count > 0 ? ex.Errors[0].Message : ex.Message
        };
        ctx.Response.StatusCode = StatusCodes.Status400BadRequest;
        await ctx.Response.WriteAsJsonAsync(new { success = false, message });
    }
});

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
app.MapPharmacyEndpoints();
app.MapPrescriptionEndpoints();
app.MapLabCatalogEndpoints();
app.MapPatientRegistryEndpoints();
app.MapMaintenanceEndpoints();
app.MapScheduleEndpoints();
app.MapLocationEndpoints();
app.MapMedicalFileEndpoints();
app.MapStockControlEndpoints();
app.MapEnterpriseEndpoints();

// Any other non-API address opens the web app (the screens use #/ links, so this is mostly the bare address).
app.MapFallback(async context =>
{
    var index = Path.Combine(app.Environment.WebRootPath ?? Path.Combine(AppContext.BaseDirectory, "wwwroot"), "index.html");
    if (context.Request.Path.StartsWithSegments("/api") || !File.Exists(index))
    {
        context.Response.StatusCode = StatusCodes.Status404NotFound;
        return;
    }
    context.Response.ContentType = "text/html; charset=utf-8";
    await context.Response.SendFileAsync(index);
});

app.Run();
