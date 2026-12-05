<#
.SYNOPSIS
    Restores the latest NephroCare backup chain (last full backup + the log backups after it).

.DESCRIPTION
    By default the backup is restored as a NEW database (NephroCareSys_Restored) next to the live one, so it
    can be checked without touching anything. Use it:
      * monthly, to prove the backups really restore (then drop the restored copy);
      * after a disaster, with -ReplaceExisting to put the data back into NephroCareSys
        (stop the NephroCare service first).
    -StopAt restores the data as it was at a given moment (for example just before a wrong deletion).

    Runs with your Windows login, which must be a SQL Server administrator.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File restore-backup.ps1
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File restore-backup.ps1 -StopAt "2026-12-05 14:30"
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File restore-backup.ps1 -TargetDatabase NephroCareSys -ReplaceExisting
#>
param(
    [string]$BackupFolder = "",
    [string]$SourceDatabase = "NephroCareSys",
    [string]$TargetDatabase = "NephroCareSys_Restored",
    [string]$Server = "",
    [Nullable[datetime]]$StopAt = $null,
    [switch]$ReplaceExisting
)

$ErrorActionPreference = 'Stop'
$scriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$codeDir = Split-Path -Parent $scriptFolder
$rootDir = Split-Path -Parent $codeDir
if (-not $BackupFolder) { $BackupFolder = Join-Path $rootDir 'DM\Backups' }

if (-not $Server) {
    # The server named in the application's own connection string.
    $local = Join-Path $codeDir 'NephroCare.Api\appsettings.Local.json'
    if (Test-Path $local) {
        $cs = (Get-Content $local -Raw | ConvertFrom-Json).ConnectionStrings.NephroCare
        if ($cs -match '(?i)(Server|Data Source)\s*=\s*([^;]+)') { $Server = $Matches[2].Trim() }
    }
    if (-not $Server) { throw 'Pass -Server (for example -Server "PC\SQLEXPRESS").' }
}

$conn = New-Object System.Data.SqlClient.SqlConnection("Server=$Server;Database=master;Integrated Security=True;TrustServerCertificate=True")
$conn.Open()
function Invoke-Sql([string]$sql, [hashtable]$params = @{}, [int]$timeout = 3600) {
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = $sql
    $cmd.CommandTimeout = $timeout
    foreach ($k in $params.Keys) { [void]$cmd.Parameters.AddWithValue($k, $params[$k]) }
    $table = New-Object System.Data.DataTable
    $reader = $cmd.ExecuteReader()
    $table.Load($reader)
    $reader.Close()
    return ,$table
}

# Files written by the application: <db>-FULL-yyyyMMdd-HHmmss.bak and <db>-LOG-yyyyMMdd-HHmmss.trn
function Get-Stamp($file) {
    [datetime]::ParseExact(($file.BaseName -split '-', 3)[2], 'yyyyMMdd-HHmmss', $null)
}
$fulls = @(Get-ChildItem $BackupFolder -Filter "$SourceDatabase-FULL-*.bak" | Sort-Object { Get-Stamp $_ })
if ($StopAt) { $fulls = @($fulls | Where-Object { (Get-Stamp $_) -le $StopAt }) }
if ($fulls.Count -eq 0) { throw "No full backup of $SourceDatabase found in $BackupFolder$(if ($StopAt) { " before $StopAt" })." }
$full = $fulls[-1]
$logs = @(Get-ChildItem $BackupFolder -Filter "$SourceDatabase-LOG-*.trn" |
    Where-Object { (Get-Stamp $_) -gt (Get-Stamp $full) } | Sort-Object { Get-Stamp $_ })
if ($StopAt) {
    # Logs up to and including the first one that ends after StopAt.
    $keep = @()
    foreach ($log in $logs) { $keep += $log; if ((Get-Stamp $log) -ge $StopAt) { break } }
    $logs = $keep
}

$exists = (Invoke-Sql 'SELECT COUNT(*) AS n FROM sys.databases WHERE name = @n' @{ '@n' = $TargetDatabase }).Rows[0].n -gt 0
if ($exists -and -not $ReplaceExisting) {
    throw "Database $TargetDatabase already exists. Drop it, choose another -TargetDatabase, or pass -ReplaceExisting."
}

Write-Host "Server:          $Server"
Write-Host "Full backup:     $($full.Name)"
Write-Host "Log backups:     $($logs.Count)$(if ($logs.Count) { " ($($logs[0].Name) ... $($logs[-1].Name))" })"
Write-Host "Restore into:    $TargetDatabase$(if ($exists) { ' (REPLACING the existing database)' })"
if ($StopAt) { Write-Host "As it was at:    $StopAt" }

# New database: put its files in the server's data folder under the new name.
$move = ''
if (-not $exists) {
    $dataDir = (Invoke-Sql "SELECT CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS nvarchar(400)) AS p").Rows[0].p
    $logDir = (Invoke-Sql "SELECT CAST(SERVERPROPERTY('InstanceDefaultLogPath') AS nvarchar(400)) AS p").Rows[0].p
    $files = Invoke-Sql 'RESTORE FILELISTONLY FROM DISK = @f' @{ '@f' = $full.FullName }
    $parts = foreach ($f in $files.Rows) {
        $dir = if ($f.Type -eq 'L') { $logDir } else { $dataDir }
        $ext = if ($f.Type -eq 'L') { '_log.ldf' } else { '.mdf' }
        "MOVE N'$($f.LogicalName.Replace("'", "''"))' TO N'$((Join-Path $dir "$TargetDatabase$ext").Replace("'", "''"))'"
    }
    $move = ', ' + ($parts -join ', ')
}

$target = "[" + $TargetDatabase.Replace(']', ']]') + "]"
if ($exists) {
    Invoke-Sql "ALTER DATABASE $target SET SINGLE_USER WITH ROLLBACK IMMEDIATE" | Out-Null
}
try {
    $last = $logs.Count -eq 0
    $recovery = if ($last) { 'RECOVERY' } else { 'NORECOVERY' }
    Invoke-Sql "RESTORE DATABASE $target FROM DISK = @f WITH CHECKSUM, $recovery$(if ($exists) { ', REPLACE' })$move" @{ '@f' = $full.FullName } | Out-Null
    Write-Host "  restored $($full.Name)"
    for ($i = 0; $i -lt $logs.Count; $i++) {
        $isLast = $i -eq $logs.Count - 1
        $opts = if ($isLast) { 'RECOVERY' } else { 'NORECOVERY' }
        $params = @{ '@f' = $logs[$i].FullName }
        if ($isLast -and $StopAt) { $opts += ', STOPAT = @stop'; $params['@stop'] = $StopAt }
        Invoke-Sql "RESTORE LOG $target FROM DISK = @f WITH CHECKSUM, $opts" $params | Out-Null
        Write-Host "  restored $($logs[$i].Name)"
    }
} finally {
    if ($exists) { Invoke-Sql "IF DB_ID(N'$($TargetDatabase.Replace("'", "''"))') IS NOT NULL ALTER DATABASE $target SET MULTI_USER" | Out-Null }
}

$check = Invoke-Sql "SELECT (SELECT COUNT(*) FROM $target.core.Patients) AS patients, (SELECT COUNT(*) FROM $target.dialysis.DialysisSessions) AS sessions, (SELECT MAX(CreatedAt) FROM $target.dialysis.DialysisSessions) AS lastSession"
$row = $check.Rows[0]
Write-Host ""
Write-Host "Restore finished: $($row.patients) patients, $($row.sessions) sessions, last session created $($row.lastSession)." -ForegroundColor Green
if (-not $exists) { Write-Host "When you are done checking it: DROP DATABASE $target" }
$conn.Close()
