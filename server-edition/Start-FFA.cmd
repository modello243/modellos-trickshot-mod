@echo off
setlocal DisableDelayedExpansion
set "MS_ROOT=%~1"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Launch.ps1" -Mode FFA -Port 4977
set "rc=%ERRORLEVEL%"
pause
exit /b %rc%
