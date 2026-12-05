<#
  Creates (or updates) the SQL login the NephroCare API uses, so the API no longer connects as "sa",
  and writes the connection string into NephroCare.Api\appsettings.Local.json.

  The login only gets what the API needs:
    read + write data (db_datareader, db_datawriter), run procedures (EXECUTE), back up the database (db_backupoperator).

  Run it once per installation, in PowerShell, on a machine that can reach the SQL Server:
      powershell -ExecutionPolicy Bypass -File ".\setup-app-login.ps1" -Server "HIESHAM0\SQL_SERVER2014"

  You are asked for:
    1. An administrator account for SQL Server (or use -WindowsAuth), only to create the login.
    2. The new password for the API login. It is typed by you, never shown, and saved only in appsettings.Local.json.
#>
param(
    [Parameter(Mandatory = $true)] [string] $Server,
    [string] $Database = "NephroCareSys",
    [string] $LoginName = "nephrocare_app",
    [switch] $WindowsAuth,
    [string] $ApiFolder
)

$ErrorActionPreference = "Stop"
# Windows PowerShell 5.1 leaves $PSScriptRoot empty in parameter defaults when run with -File,
# so the script's own folder is resolved here instead.
$scriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $ApiFolder) { $ApiFolder = Join-Path $scriptFolder "..\NephroCare.Api" }

function Read-Plain([string] $prompt) {
    $secure = Read-Host -AsSecureString $prompt
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

# --- administrator connection (only used to create the login) ---
if ($WindowsAuth) {
    $adminConnection = "Server=$Server;Database=master;Integrated Security=True;TrustServerCertificate=True;Encrypt=False"
} else {
    $adminUser = Read-Host "SQL administrator login (e.g. sa)"
    $adminPassword = Read-Plain "Password for $adminUser"
    $adminConnection = "Server=$Server;Database=master;User Id=$adminUser;Password=$adminPassword;TrustServerCertificate=True;Encrypt=False"
}

# --- new password for the API login, typed twice ---
$appPassword = Read-Plain "New password for the API login '$LoginName' (12+ characters)"
$confirm = Read-Plain "Repeat the password"
if ($appPassword -ne $confirm) { throw "The two passwords do not match." }
if ($appPassword.Length -lt 12) { throw "Use at least 12 characters." }

# --- create / update the login and the database user with least privileges ---
$sql = @"
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = @Login)
BEGIN
    DECLARE @create nvarchar(max) = N'CREATE LOGIN ' + QUOTENAME(@Login) + N' WITH PASSWORD = ' + QUOTENAME(@Password, '''') + N', CHECK_POLICY = ON, DEFAULT_DATABASE = ' + QUOTENAME(@Db);
    EXEC (@create);
END
ELSE
BEGIN
    DECLARE @alter nvarchar(max) = N'ALTER LOGIN ' + QUOTENAME(@Login) + N' WITH PASSWORD = ' + QUOTENAME(@Password, '''');
    EXEC (@alter);
END;

DECLARE @inDb nvarchar(max) = N'USE ' + QUOTENAME(@Db) + N';
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = ' + QUOTENAME(@Login, '''') + N')
    CREATE USER ' + QUOTENAME(@Login) + N' FOR LOGIN ' + QUOTENAME(@Login) + N';
ALTER ROLE db_datareader ADD MEMBER ' + QUOTENAME(@Login) + N';
ALTER ROLE db_datawriter ADD MEMBER ' + QUOTENAME(@Login) + N';
ALTER ROLE db_backupoperator ADD MEMBER ' + QUOTENAME(@Login) + N';
GRANT EXECUTE TO ' + QUOTENAME(@Login) + N';';
EXEC (@inDb);
"@

Add-Type -AssemblyName System.Data
$conn = New-Object System.Data.SqlClient.SqlConnection $adminConnection
$conn.Open()
try {
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = $sql
    [void]$cmd.Parameters.AddWithValue("@Login", $LoginName)
    [void]$cmd.Parameters.AddWithValue("@Password", $appPassword)
    [void]$cmd.Parameters.AddWithValue("@Db", $Database)
    [void]$cmd.ExecuteNonQuery()
} finally {
    $conn.Close()
}

# --- check the new login can actually connect and read ---
$appConnection = "Server=$Server;Database=$Database;User Id=$LoginName;Password=$appPassword;TrustServerCertificate=True;Encrypt=False"
$test = New-Object System.Data.SqlClient.SqlConnection $appConnection
$test.Open()
$check = $test.CreateCommand()
$check.CommandText = "SELECT COUNT(*) FROM sec.Users"
[void]$check.ExecuteScalar()
$test.Close()

# --- save the connection string for the API (keeps the JWT key that is already there) ---
$localFile = Join-Path (Resolve-Path $ApiFolder) "appsettings.Local.json"
if (Test-Path $localFile) {
    $settings = Get-Content $localFile -Raw -Encoding UTF8 | ConvertFrom-Json
} else {
    $settings = [pscustomobject]@{}
}
if (-not $settings.PSObject.Properties["ConnectionStrings"]) { $settings | Add-Member -NotePropertyName ConnectionStrings -NotePropertyValue ([pscustomobject]@{}) }
if (-not $settings.ConnectionStrings.PSObject.Properties["NephroCare"]) { $settings.ConnectionStrings | Add-Member -NotePropertyName NephroCare -NotePropertyValue "" }
$settings.ConnectionStrings.NephroCare = $appConnection
if (-not $settings.PSObject.Properties["Jwt"]) {
    $bytes = New-Object byte[] 64
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $settings | Add-Member -NotePropertyName Jwt -NotePropertyValue ([pscustomobject]@{ Key = [Convert]::ToBase64String($bytes) })
}
$json = $settings | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText($localFile, $json, (New-Object Text.UTF8Encoding $false))

Write-Host ""
Write-Host "Done. The API now connects as '$LoginName' (settings saved in $localFile)." -ForegroundColor Green
Write-Host "Restart the API for the change to take effect."
