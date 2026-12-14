@echo off
setlocal DisableDelayedExpansion
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Install.ps1" -Role Server
set "rc=%ERRORLEVEL%"
pause
exit /b %rc%
