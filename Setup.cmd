@echo off
if not exist "%~dp0setup.ps1" (
  echo Extract the whole zip first, then run Setup.cmd again.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1" %*
pause
