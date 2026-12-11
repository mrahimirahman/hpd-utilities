@echo off
cd /d "%~dp0"
call "%~dp0STOP-HPD.bat" nopause
call "%~dp0START-HPD.bat"
