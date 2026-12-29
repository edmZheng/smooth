@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows-custom\Setup.ps1"
if errorlevel 1 echo Setup failed.
pause
