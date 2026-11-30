@echo off
powershell.exe -NoProfile -File "%~dp0Start-Windows-Gui-Test.ps1"
if errorlevel 1 (
  echo GUI test launcher stopped. If system policy denied the script, keep that restriction and report it to the Agent.
  pause
  exit /b 1
)
pause
