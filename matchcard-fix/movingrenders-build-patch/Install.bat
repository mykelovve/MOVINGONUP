@echo off
rem Double-click me. Asks for administrator rights (the game is under Program Files), then runs Install_Patch.ps1.
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install_Patch.ps1"
pause
