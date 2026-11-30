@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\start.ps1" -Session COLLECTOR
if errorlevel 1 goto :failed
exit /b 0
:failed
echo The session could not start. Log: "%TEMP%\cgn-lab-start.log"
echo If scripts are disabled or blocked, extract the kit to C:\CGN-Lab and try again.
pause
exit /b 1
