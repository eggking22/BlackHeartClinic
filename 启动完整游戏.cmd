@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-Services.ps1"
if errorlevel 1 (pause & exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Start-Game.ps1"
