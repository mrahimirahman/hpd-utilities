@echo off
setlocal
title HPD Utilities - STATUS
cd /d "%~dp0"

echo.
echo =========================================
echo   HPD Utilities - STATUS
echo =========================================

netstat -ano | findstr /r /c:":8080 .*LISTENING" >nul
if errorlevel 1 ( echo   Backend    : TIDAK BERJALAN ) else ( echo   Backend    : OK )

netstat -ano | findstr /r /c:":8081 .*LISTENING" >nul
if errorlevel 1 ( echo   Web server : TIDAK BERJALAN ) else ( echo   Web server : OK )

echo.
echo   IP PC ini (URL: http://IP:8081):
ipconfig | findstr /c:"IPv4"

echo.
echo ---- 20 baris terakhir logs\backend.log ----
if exist "%CD%\logs\backend.log" (
    powershell -NoProfile -Command "Get-Content '%CD%\logs\backend.log' -Tail 20"
) else (
    echo   - tiada log -
)
echo.
pause
