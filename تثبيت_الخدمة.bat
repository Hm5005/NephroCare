@echo off
chcp 65001 > nul
title NephroCare - تثبيت الخدمة
rem Installs or updates NephroCare as a Windows service. Windows asks for administrator rights (answer Yes).
rem To keep a second copy of every backup elsewhere, add for example:  -BackupCopyTo "E:\NephroCareBackups"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Code\deploy\install-service.ps1" -OpenFirewall
pause
