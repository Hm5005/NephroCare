<#
  Generates database\install\001_full_schema.sql from a reference database:
  the complete structure (schemas, tables, keys, indexes, views, triggers) plus the setup data a new
  installation needs (lookup tables, roles and permissions, alert rules, report catalog, tools paths).
  No patients, sessions, users or other operational data are included; the API creates the first
  admin account (who must change the default password) on its first start.

  Re-run after every migration so new installations match upgraded ones:
      powershell -ExecutionPolicy Bypass -File generate-install-script.ps1 -Server "HIESHAM0\SQL_SERVER2014" -Database NephroCareSys -User sa
  (you are asked for the password; or use -WindowsAuth)
#>
param(
    [Parameter(Mandatory = $true)] [string] $Server,
    [string] $Database = "NephroCareSys",
    [string] $User,
    [string] $Password,
    [switch] $WindowsAuth,
    [string] $SchemaVersion = "040",
    [string] $OutFile
)

$ErrorActionPreference = "Stop"
# Windows PowerShell 5.1 leaves $PSScriptRoot empty in parameter defaults when run with -File.
$scriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutFile) { $OutFile = Join-Path $scriptFolder "..\install\001_full_schema.sql" }
[void][Reflection.Assembly]::LoadWithPartialName("Microsoft.SqlServer.Smo")
[void][Reflection.Assembly]::LoadWithPartialName("Microsoft.SqlServer.ConnectionInfo")

$connection = New-Object Microsoft.SqlServer.Management.Common.ServerConnection $Server
if ($WindowsAuth) {
    $connection.LoginSecure = $true
} else {
    if (-not $User) { $User = Read-Host "SQL login" }
    if (-not $Password) {
        $secure = Read-Host -AsSecureString "Password for $User"
        $Password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
    }
    $connection.LoginSecure = $false
    $connection.Login = $User
    $connection.Password = $Password
}
$smoServer = New-Object Microsoft.SqlServer.Management.Smo.Server $connection
$db = $smoServer.Databases[$Database]
if (-not $db) { throw "Database $Database not found on $Server." }

# Tables whose rows are part of a new installation (setup data, not operational data).
$dataTables = @()
$dataTables += $db.Tables | Where-Object { $_.Schema -eq "ref" }
$dataTables += $db.Tables | Where-Object { ($_.Schema -eq "sec" -and $_.Name -in @("Roles", "Permissions", "RolePermissions", "PasswordPolicies")) }
$dataTables += $db.Tables | Where-Object { ($_.Schema -eq "alert" -and $_.Name -eq "AlertRules") }
$dataTables += $db.Tables | Where-Object { ($_.Schema -eq "reporting" -and $_.Name -eq "ReportCatalog") }
$dataTables += $db.Tables | Where-Object { ($_.Schema -eq "dbo" -and $_.Name -eq "Tools") }

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("/*")
[void]$sb.AppendLine("  NephroCare - full database for a NEW installation (schema version $SchemaVersion).")
[void]$sb.AppendLine("  Generated $(Get-Date -Format 'yyyy-MM-dd HH:mm') from [$Database] by database\tools\generate-install-script.ps1. Do not edit by hand.")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("  How to use:")
[void]$sb.AppendLine("    1. Create an EMPTY database with the same collation, then run this script inside it:")
[void]$sb.AppendLine("         CREATE DATABASE NephroCareSys COLLATE $($db.Collation);")
[void]$sb.AppendLine("       ($($db.Collation) makes Arabic search ignore diacritics/hamza forms, as the system expects.)")
[void]$sb.AppendLine("    2. Edit dbo.Tools (archive / photo / backup paths) for this machine.")
[void]$sb.AppendLine("    3. Run database\setup-app-login.ps1 to create the API login and its settings.")
[void]$sb.AppendLine("    4. Start the API: it creates the 'admin' user, who must change the default password at first login.")
[void]$sb.AppendLine("  Existing installations are upgraded with database\migrations instead; do not run this on them.")
[void]$sb.AppendLine("*/")
[void]$sb.AppendLine("SET NOCOUNT ON;")
[void]$sb.AppendLine("GO")
# Stop before creating anything if the target database is not empty or has the wrong collation.
[void]$sb.AppendLine(@"
IF CONVERT(NVARCHAR(128), DATABASEPROPERTYEX(DB_NAME(), 'Collation')) <> N'$($db.Collation)'
BEGIN
    RAISERROR(N'Wrong database collation. Create the database with: CREATE DATABASE <name> COLLATE $($db.Collation);', 16, 1);
    SET NOEXEC ON;
END
ELSE IF EXISTS (SELECT 1 FROM sys.tables WHERE is_ms_shipped = 0)
BEGIN
    RAISERROR(N'This database is not empty. The install script is only for a new, empty database (use the migrations to upgrade).', 16, 1);
    SET NOEXEC ON;
END
"@)
[void]$sb.AppendLine("GO")

function Add-Scripts($lines) {
    foreach ($line in $lines) {
        [void]$sb.AppendLine($line)
        [void]$sb.AppendLine("GO")
    }
}

# 1. Schemas (except built-in ones)
$builtIn = @("dbo", "guest", "INFORMATION_SCHEMA", "sys", "db_owner", "db_accessadmin", "db_securityadmin", "db_ddladmin", "db_backupoperator", "db_datareader", "db_datawriter", "db_denydatareader", "db_denydatawriter")
foreach ($schema in $db.Schemas | Where-Object { $builtIn -notcontains $_.Name }) {
    [void]$sb.AppendLine("CREATE SCHEMA [$($schema.Name)] AUTHORIZATION [dbo];")
    [void]$sb.AppendLine("GO")
}

# 2. Tables, keys, indexes, defaults, checks, triggers, views - in dependency order
$scripter = New-Object Microsoft.SqlServer.Management.Smo.Scripter $smoServer
$o = $scripter.Options
$o.ScriptSchema = $true
$o.ScriptData = $false
# Every constraint type except foreign keys (those are added after all tables exist).
$o.DriAll = $false
$o.DriPrimaryKey = $true
$o.DriUniqueKeys = $true
$o.DriChecks = $true
$o.DriDefaults = $true
$o.DriIndexes = $true
$o.DriClustered = $true
$o.DriNonClustered = $true
$o.Indexes = $true
$o.Triggers = $true
$o.SchemaQualify = $true
$o.IncludeHeaders = $false
$o.WithDependencies = $false
$o.NoCollation = $true
$o.AnsiPadding = $false
$o.ScriptBatchTerminator = $false
$o.TargetServerVersion = [Microsoft.SqlServer.Management.Smo.SqlServerVersion]::Version120

$tables = @($db.Tables | Where-Object { -not $_.IsSystemObject })
$views = @($db.Views | Where-Object { -not $_.IsSystemObject })

# Tables without foreign keys first, then their constraints, so creation order never matters.
$o.DriForeignKeys = $false
$o.Triggers = $false
foreach ($t in $tables) { Add-Scripts ($scripter.Script($t)) }

$fkOptions = New-Object Microsoft.SqlServer.Management.Smo.ScriptingOptions
$fkOptions.SchemaQualify = $true
$fkOptions.DriForeignKeys = $true
foreach ($t in $tables) { foreach ($fk in $t.ForeignKeys) { Add-Scripts ($fk.Script($fkOptions)) } }

# Views (a view may use another view: let SMO order them)
if ($views.Count -gt 0) {
    $viewScripter = New-Object Microsoft.SqlServer.Management.Smo.Scripter $smoServer
    $viewScripter.Options.SchemaQualify = $true
    $viewScripter.Options.WithDependencies = $false
    $tree = $viewScripter.DiscoverDependencies([Microsoft.SqlServer.Management.Smo.SqlSmoObject[]]$views, $true)
    $ordered = $viewScripter.WalkDependencies($tree) | Where-Object { $_.Urn.Type -eq "View" }
    foreach ($node in $ordered) {
        $v = $smoServer.GetSmoObject($node.Urn)
        Add-Scripts ($v.Script($viewScripter.Options))
    }
}

# 3. Setup data (identity values kept, so lookups keep the ids the code relies on)
$dataScripter = New-Object Microsoft.SqlServer.Management.Smo.Scripter $smoServer
$dataScripter.Options.ScriptSchema = $false
$dataScripter.Options.ScriptData = $true
$dataScripter.Options.SchemaQualify = $true
[void]$sb.AppendLine("-- ===== Setup data =====")
[void]$sb.AppendLine("EXEC sp_MSforeachtable 'ALTER TABLE ? NOCHECK CONSTRAINT ALL';")
[void]$sb.AppendLine("GO")
foreach ($t in $dataTables) {
    $lines = @($dataScripter.EnumScript([Microsoft.SqlServer.Management.Sdk.Sfc.Urn[]]@($t.Urn)))
    if ($lines.Count -gt 0) { Add-Scripts $lines }
}
[void]$sb.AppendLine("EXEC sp_MSforeachtable 'ALTER TABLE ? WITH CHECK CHECK CONSTRAINT ALL';")
[void]$sb.AppendLine("GO")

# 4. Triggers last (after the data, so loading setup data does not fire them)
$triggerOptions = New-Object Microsoft.SqlServer.Management.Smo.ScriptingOptions
$triggerOptions.SchemaQualify = $true
foreach ($t in $tables) { foreach ($tr in $t.Triggers) { Add-Scripts ($tr.Script($triggerOptions)) } }

# 5. Defaults kept in operational tables (UTF-8 file next to this script; read explicitly as UTF-8)
$defaultsFile = Join-Path $scriptFolder "install-defaults.sql"
if (Test-Path $defaultsFile) { [void]$sb.AppendLine([IO.File]::ReadAllText($defaultsFile, [Text.Encoding]::UTF8)) }

# 6. Record the schema version
[void]$sb.AppendLine(@"
IF OBJECT_ID(N'app.SchemaVersion', N'U') IS NULL
    CREATE TABLE app.SchemaVersion (Version NVARCHAR(20) NOT NULL, AppliedAt DATETIME2 NOT NULL CONSTRAINT DF_SchemaVersion_AppliedAt DEFAULT (SYSDATETIME()), Note NVARCHAR(200) NULL);
INSERT INTO app.SchemaVersion (Version, Note) VALUES (N'$SchemaVersion', N'New installation from 001_full_schema.sql');
"@)
[void]$sb.AppendLine("GO")

$outDir = Split-Path $OutFile
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
[IO.File]::WriteAllText($OutFile, $sb.ToString(), (New-Object Text.UTF8Encoding $true))
Write-Host "Written $OutFile  (tables: $($tables.Count), views: $($views.Count), data tables: $($dataTables.Count))"
