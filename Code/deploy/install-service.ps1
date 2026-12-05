<#
.SYNOPSIS
    Builds NephroCare for production and installs (or updates) it as the Windows service "NephroCare".

.DESCRIPTION
    Run from an elevated PowerShell (Run as administrator). Safe to run again: each run rebuilds the
    web screens and the API, replaces the installed files and restarts the service (this is how updates
    are installed).

    What it does:
      1. builds the web screens (npm run build) and the API (dotnet publish, Release);
      2. copies them to -InstallDir (the web screens go to wwwroot: one address serves both);
      3. writes appsettings.Production.json there (address/port and backup settings);
      4. creates the "NephroCare" service: starts automatically with Windows (after SQL Server),
         restarts itself if it stops unexpectedly, runs as LocalSystem;
      5. lets SQL Server write to the backup folder(s);
      6. optionally opens the port in Windows Firewall so other computers in the center can connect;
      7. starts the service and waits until it answers.

    The database connection and JWT key come from Code\NephroCare.Api\appsettings.Local.json, copied
    next to the installed app.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File install-service.ps1
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File install-service.ps1 -OpenFirewall -BackupCopyTo "E:\NephroCareBackups"
#>
param(
    [string]$InstallDir = "",
    [int]$Port = 5080,
    [string]$BackupFolder = "",
    [string]$BackupCopyTo = "",
    [string]$BackupDailyAt = "22:00",
    [int]$BackupLogEveryMinutes = 60,
    [int]$BackupKeepDays = 30,
    [switch]$OpenFirewall,
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$ServiceName = 'NephroCare'

# Under Windows PowerShell 5.1 $PSScriptRoot is empty while parameter defaults are evaluated.
$scriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$codeDir = Split-Path -Parent $scriptFolder
$rootDir = Split-Path -Parent $codeDir
$apiDir = Join-Path $codeDir 'NephroCare.Api'
$webDir = Join-Path $codeDir 'frontend'
if (-not $InstallDir) { $InstallDir = Join-Path $rootDir 'Production' }
if (-not $BackupFolder) { $BackupFolder = Join-Path $rootDir 'DM\Backups' }

function Write-Step($text) { Write-Host ""; Write-Host "==> $text" -ForegroundColor Cyan }

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    # Ask Windows for administrator rights (the usual Yes/No prompt) and run again in a window that stays open.
    $argList = @('-NoExit', '-ExecutionPolicy', 'Bypass', '-File', "`"$($MyInvocation.MyCommand.Path)`"")
    foreach ($entry in $PSBoundParameters.GetEnumerator()) {
        if ($entry.Value -is [System.Management.Automation.SwitchParameter]) {
            if ($entry.Value.IsPresent) { $argList += "-$($entry.Key)" }
        } else {
            $argList += "-$($entry.Key)"
            $argList += "`"$($entry.Value)`""
        }
    }
    Write-Host 'Administrator rights are needed: answer "Yes" in the Windows prompt. The installation continues in a new window.'
    try {
        Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs
    } catch {
        throw 'Administrator rights were refused. Run this script from PowerShell opened with "Run as administrator".'
    }
    return
}

$localSettings = Join-Path $apiDir 'appsettings.Local.json'
if (-not (Test-Path $localSettings)) {
    throw "Missing $localSettings (database connection and JWT key). Create it from appsettings.Local.example.json first."
}

$staging = Join-Path $env:TEMP "NephroCare-publish-$(Get-Date -Format yyyyMMddHHmmss)"

if (-not $SkipBuild) {
    Write-Step 'Building the web screens (npm run build)'
    Push-Location $webDir
    try {
        if (-not (Test-Path (Join-Path $webDir 'node_modules'))) { & npm ci; if ($LASTEXITCODE -ne 0) { throw 'npm ci failed' } }
        & npm run build
        if ($LASTEXITCODE -ne 0) { throw 'npm run build failed' }
    } finally { Pop-Location }
}

Write-Step 'Publishing the API (Release)'
& dotnet publish (Join-Path $apiDir 'NephroCare.Api.csproj') -c Release -o $staging --nologo
if ($LASTEXITCODE -ne 0) { throw 'dotnet publish failed' }

$dist = Join-Path $webDir 'dist'
if (-not (Test-Path (Join-Path $dist 'index.html'))) { throw "No web build found in $dist (run without -SkipBuild)." }
Copy-Item -Path $dist -Destination (Join-Path $staging 'wwwroot') -Recurse -Force
Copy-Item -Path $localSettings -Destination $staging -Force

# Production settings: listen on every network card so the center's other computers can connect.
$production = [ordered]@{
    Urls   = "http://0.0.0.0:$Port"
    Backup = [ordered]@{
        Enabled         = $true
        Folder          = $BackupFolder
        CopyTo          = $BackupCopyTo
        DailyAt         = $BackupDailyAt
        LogEveryMinutes = $BackupLogEveryMinutes
        KeepDays        = $BackupKeepDays
    }
}
$json = $production | ConvertTo-Json -Depth 4
[IO.File]::WriteAllText((Join-Path $staging 'appsettings.Production.json'), $json, (New-Object Text.UTF8Encoding($false)))

$existing = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
if ($existing -and $existing.Status -ne 'Stopped') {
    Write-Step 'Stopping the running service'
    Stop-Service -Name $ServiceName -Force
    (Get-Service $ServiceName).WaitForStatus('Stopped', [TimeSpan]::FromSeconds(60))
}

Write-Step "Installing files to $InstallDir"
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
# /MIR makes the folder an exact copy of the new build; robocopy exit codes below 8 mean success.
& robocopy $staging $InstallDir /MIR /NFL /NDL /NJH /NJS /NP /R:3 /W:2 | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Copying files failed (robocopy exit code $LASTEXITCODE)" }
Remove-Item -Recurse -Force $staging

$exe = Join-Path $InstallDir 'NephroCare.Api.exe'
if (-not $existing) {
    Write-Step 'Creating the Windows service'
    New-Service -Name $ServiceName -BinaryPathName "`"$exe`"" -DisplayName 'NephroCare (Miras dialysis system)' `
        -Description 'NephroCare / Miras dialysis center system: web screens, API and automatic database backups.' `
        -StartupType Automatic | Out-Null
}
# Start after Windows has settled and after SQL Server; restart on failure (5s, 5s, then 30s).
& sc.exe config $ServiceName start= delayed-auto | Out-Null
$sqlServices = @(Get-Service -Name 'MSSQL$*', 'MSSQLSERVER' -ErrorAction SilentlyContinue)
# Wait for the SQL Server instance named in the connection string (this computer may run several).
$sqlDependency = $null
$connection = (Get-Content $localSettings -Raw | ConvertFrom-Json).ConnectionStrings.NephroCare
if ($connection -match '(?i)(?:Server|Data Source)\s*=\s*(?:tcp:)?([^;,]+)') {
    $serverPart = $Matches[1].Trim()
    $hostPart = ($serverPart -split '\\')[0]
    $isLocal = $hostPart -in @('.', 'localhost', '(local)', '127.0.0.1', $env:COMPUTERNAME)
    if ($isLocal) {
        $instance = if ($serverPart -match '\\(.+)$') { 'MSSQL$' + $Matches[1] } else { 'MSSQLSERVER' }
        $sqlDependency = $sqlServices | Where-Object { $_.Name -eq $instance } | Select-Object -First 1
    }
}
if (-not $sqlDependency -and $sqlServices.Count -eq 1) { $sqlDependency = $sqlServices[0] }
if ($sqlDependency) { & sc.exe config $ServiceName depend= $sqlDependency.Name | Out-Null; Write-Host "   starts after $($sqlDependency.Name)" }
& sc.exe failure $ServiceName reset= 86400 actions= restart/5000/restart/5000/restart/30000 | Out-Null

Write-Step "Preparing the backup folder(s)"
foreach ($folder in @($BackupFolder, $BackupCopyTo) | Where-Object { $_ }) {
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    foreach ($sql in $sqlServices) {
        # BACKUP writes the file as the SQL Server service account.
        & icacls $folder /grant "NT SERVICE\$($sql.Name):(OI)(CI)M" | Out-Null
    }
    Write-Host "   $folder"
}

if ($OpenFirewall) {
    Write-Step "Opening TCP port $Port in Windows Firewall (private and domain networks)"
    Get-NetFirewallRule -DisplayName 'NephroCare' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    New-NetFirewallRule -DisplayName 'NephroCare' -Direction Inbound -Protocol TCP -LocalPort $Port -Action Allow -Profile Private, Domain | Out-Null
}

Write-Step 'Starting the service'
Start-Service -Name $ServiceName
$healthy = $false
for ($i = 0; $i -lt 45; $i++) {
    Start-Sleep -Seconds 2
    try {
        $r = Invoke-WebRequest "http://localhost:$Port/api/health" -UseBasicParsing -TimeoutSec 5
        if ($r.StatusCode -eq 200) { $healthy = $true; break }
    } catch { }
}
if (-not $healthy) {
    throw "The service did not answer on port $Port. See Windows Event Viewer > Windows Logs > Application (source: NephroCare)."
}

$addresses = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { $_.IPAddress })
Write-Host ""
Write-Host "NephroCare is installed and running." -ForegroundColor Green
Write-Host "  On this computer:      http://localhost:$Port"
foreach ($ip in $addresses) { Write-Host "  From other computers:  http://${ip}:$Port" }
if (-not $OpenFirewall) { Write-Host "  (Other computers need the firewall port open: run again with -OpenFirewall.)" }
Write-Host "  Backups:               $BackupFolder$(if ($BackupCopyTo) { " + copy in $BackupCopyTo" })"
