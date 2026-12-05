@echo off
chcp 65001 > nul
title NephroCare System Runner
setlocal
set "ROOT=D:\MySystems\NephroCare System\Code"

echo ========================================================
echo        تشغيل منظومة الغسيل الكلوي NephroCare System
echo ========================================================
echo.

rem --- Installed as a Windows service (Code\deploy\install-service.ps1): just open it ---
sc query NephroCare 2>nul | findstr /C:"RUNNING" > nul
if not errorlevel 1 (
    echo المنظومة تعمل كخدمة في Windows على الرابط http://localhost:5080
    start "" http://localhost:5080
    goto end
)
sc query NephroCare 2>nul | findstr /C:"STOPPED" > nul
if not errorlevel 1 (
    echo خدمة المنظومة متوقفة. شغّلها من "الخدمات" ^(services.msc^) باسم NephroCare، أو أعد تشغيل الجهاز.
    goto end
)

rem --- Development mode (no service installed) ---
rem --- API (5088): start only if it is not already running ---
netstat -ano | findstr /R /C:":5088 .*LISTENING" > nul
if errorlevel 1 (
    echo [1/2] جاري تشغيل خادم الـ API على المنفذ 5088...
    start "NephroCare API (5088)" /D "%ROOT%\NephroCare.Api" cmd /k dotnet run --urls http://localhost:5088
) else (
    echo [1/2] خادم الـ API يعمل مسبقا على المنفذ 5088.
)

rem --- Web (5173): start only if it is not already running ---
netstat -ano | findstr /R /C:":5173 .*LISTENING" > nul
if errorlevel 1 (
    echo [2/2] جاري تشغيل الواجهة على المنفذ 5173...
    start "NephroCare Web (5173)" /D "%ROOT%\frontend" cmd /k npm run dev
) else (
    echo [2/2] الواجهة تعمل مسبقا على المنفذ 5173.
)

rem --- Wait until the web page answers (up to 60 seconds), then open the browser ---
echo.
echo جاري انتظار جاهزية النظام...
set /a TRIES=0
:wait_web
netstat -ano | findstr /R /C:":5173 .*LISTENING" > nul
if not errorlevel 1 goto web_ready
set /a TRIES+=1
if %TRIES% GEQ 60 goto web_failed
timeout /t 1 /nobreak > nul
goto wait_web

:web_ready
echo.
echo ========================================================
echo   تم تشغيل النظام بنجاح!
echo   افتح المتصفح على الرابط: http://localhost:5173
echo ========================================================
echo.
start "" http://localhost:5173
goto end

:web_failed
echo.
echo تعذر تشغيل الواجهة خلال 60 ثانية. راجع نافذة "NephroCare Web (5173)" لمعرفة الخطأ.

:end
pause
