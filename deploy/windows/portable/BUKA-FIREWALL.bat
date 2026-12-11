@echo off
rem Sekali sahaja: buka port 8081 supaya PC lain boleh akses. Perlu Administrator.
net session >nul 2>&1
if errorlevel 1 (
    echo Minta kebenaran Administrator...
    powershell -NoProfile -Command "Start-Process -Verb RunAs -FilePath '%~f0'"
    exit /b
)

netsh advfirewall firewall delete rule name="HPD Utilities 8081" >nul 2>&1
netsh advfirewall firewall add rule name="HPD Utilities 8081" dir=in action=allow protocol=TCP localport=8081
if errorlevel 1 ( echo [GAGAL] Tak dapat tambah firewall rule. ) else ( echo [OK] Port 8081 dibuka. )
pause
