@echo off
rem Double-click to install the newest Tradewise zip from Downloads.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-tradewise.ps1" %*
echo.
pause
