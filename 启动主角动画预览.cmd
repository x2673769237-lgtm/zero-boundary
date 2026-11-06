@echo off
chcp 65001 >nul
if "%~1"=="" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\preview-player-animations.ps1"
) else (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\preview-player-animations.ps1" -GodotPath "%~1"
)
if errorlevel 1 (
    echo 主角动画预览未能启动，请检查上方引擎路径或日志。
    pause
    exit /b 1
)
