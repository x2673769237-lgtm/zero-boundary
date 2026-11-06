@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -File "%~dp0tools\preview-m04.ps1"
if errorlevel 1 pause
