@echo off
if not exist "%~dp0configurer.ps1" (
  echo Extrais d'abord tout le zip, puis relance Configurer.cmd.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0configurer.ps1" %*
pause
