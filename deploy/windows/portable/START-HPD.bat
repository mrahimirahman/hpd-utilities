@echo off
setlocal
title HPD Utilities - START
cd /d "%~dp0"
set "APP=%CD%"

echo.
echo =========================================
echo   HPD Utilities - START
echo =========================================
echo.

netstat -ano | findstr /r /c:":8081 .*LISTENING" >nul
if not errorlevel 1 (
    echo Sistem SUDAH berjalan. Tak perlu start lagi.
    goto :done
)

rem --- Semak fail ---------------------------------------------------------
if not exist "%APP%\app.jar"                   ( echo [GAGAL] app.jar tiada dalam %APP% & goto :fail )
if not exist "%APP%\hpd-utilities-backend.env" ( echo [GAGAL] hpd-utilities-backend.env tiada & goto :fail )
if not exist "%APP%\nginx\nginx.exe"           ( echo [GAGAL] nginx\nginx.exe tiada & goto :fail )
if not exist "%APP%\nginx\html\index.html"     ( echo [GAGAL] nginx\html\index.html tiada & goto :fail )

rem --- Cari Java 17: guna jre\ yang dibundle dulu, kalau tiada guna PATH ---
set "JAVA_EXE="
if exist "%APP%\jre\bin\java.exe" set "JAVA_EXE=%APP%\jre\bin\java.exe"
if not defined JAVA_EXE for /f "delims=" %%J in ('where java 2^>nul') do if not defined JAVA_EXE set "JAVA_EXE=%%J"
if not defined JAVA_EXE ( echo [GAGAL] Java tidak dijumpai. Perlu Java 17. & goto :fail )
"%JAVA_EXE%" -version 2>&1 | findstr /r /c:"version .1\.[0-9]" >nul
if not errorlevel 1 ( echo [GAGAL] Java terlalu lama: %JAVA_EXE%  Perlu Java 17. & goto :fail )
echo Java : %JAVA_EXE%

if not exist "%APP%\logs" mkdir "%APP%\logs"
if exist "%APP%\logs\backend.log" move /y "%APP%\logs\backend.log" "%APP%\logs\backend.prev.log" >nul

rem --- [1/2] Backend (hidden window, log ke logs\backend.log) -------------
echo.
echo [1/2] Start backend... (biasanya 30-60 saat)
powershell -NoProfile -Command "Start-Process -WindowStyle Hidden -FilePath '%APP%\bin\run-backend.bat'"

set /a N=0
:wait_backend
timeout /t 3 /nobreak >nul
netstat -ano | findstr /r /c:":8080 .*LISTENING" >nul
if not errorlevel 1 goto :backend_up
set /a N+=1
<nul set /p "=."
if %N% geq 60 goto :backend_fail
goto :wait_backend

:backend_up
echo.
echo       [OK] Backend berjalan

rem --- [2/2] nginx (frontend + proxy /api) --------------------------------
echo [2/2] Start web server (nginx)...
if not exist "%APP%\nginx\logs" mkdir "%APP%\nginx\logs"
if not exist "%APP%\nginx\temp" mkdir "%APP%\nginx\temp"
powershell -NoProfile -Command "Start-Process -WindowStyle Hidden -FilePath '%APP%\nginx\nginx.exe' -WorkingDirectory '%APP%\nginx'"
timeout /t 2 /nobreak >nul
netstat -ano | findstr /r /c:":8081 .*LISTENING" >nul
if errorlevel 1 (
    echo [GAGAL] nginx tak start. Semak %APP%\nginx\logs\error.log
    goto :fail
)
echo       [OK] Web server berjalan

:done
echo.
echo =========================================
echo   SISTEM SEDIA
echo =========================================
echo   PC ini      : http://localhost:8081
echo   PC lain     : http://^<IP PC ini^>:8081
echo.
echo   IP PC ini:
ipconfig | findstr /c:"IPv4"
echo.
echo   JANGAN log off / restart PC ini. Kalau PC restart, klik START-HPD.bat semula.
echo.
start "" http://localhost:8081
pause
exit /b 0

:backend_fail
echo.
echo [GAGAL] Backend tak start dalam 3 minit. 30 baris terakhir log:
echo -----------------------------------------
powershell -NoProfile -Command "Get-Content '%APP%\logs\backend.log' -Tail 30"
echo -----------------------------------------
call "%APP%\STOP-HPD.bat" nopause

:fail
echo.
echo Start GAGAL. Ambil screenshot skrin ini dan hantar kepada developer.
pause
exit /b 1
