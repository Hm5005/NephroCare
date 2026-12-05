<#
.SYNOPSIS
    Stops and removes the "NephroCare" Windows service and its firewall rule.
    The installed files, the database and the backups are left in place.
    Run from PowerShell opened with "Run as administrator".
#>
$ErrorActionPreference = 'Stop'
$ServiceName = 'NephroCare'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script from PowerShell opened with "Run as administrator".'
}

$service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
if ($service) {
    if ($service.Status -ne 'Stopped') { Stop-Service -Name $ServiceName -Force }
    & sc.exe delete $ServiceName | Out-Null
    Write-Host 'The NephroCare service was removed.'
} else {
    Write-Host 'The NephroCare service is not installed.'
}
Get-NetFirewallRule -DisplayName 'NephroCare' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
