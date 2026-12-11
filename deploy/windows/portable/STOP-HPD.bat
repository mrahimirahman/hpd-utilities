@echo off
setlocal
title HPD Utilities - STOP
cd /d "%~dp0"

echo.
echo Stop HPD Utilities...

if exist "%CD%\nginx\nginx.exe" (
    pushd "%CD%\nginx"
    nginx.exe -s quit >nul 2>&1
    popd
    timeout /t 2 /nobreak >nul
)

rem Bunuh apa-apa proses yang masih pegang port 8081 (nginx) dan 8080 (backend)
for /f "tokens=5" %%P in ('netstat -ano ^| findstr /r /c:":8081 .*LISTENING"') do taskkill /f /pid %%P >nul 2>&1
for /f "tokens=5" %%P in ('netstat -ano ^| findstr /r /c:":8080 .*LISTENING"') do taskkill /f /pid %%P >nul 2>&1

timeout /t 1 /nobreak >nul
netstat -ano | findstr /r /c:":808[01] .*LISTENING" >nul
if errorlevel 1 (
    echo [OK] Sistem dah berhenti.
) else (
    echo [AMARAN] Masih ada proses pada port 8080/8081:
    netstat -ano | findstr /r /c:":808[01] .*LISTENING"
)

if /i not "%~1"=="nopause" pause
