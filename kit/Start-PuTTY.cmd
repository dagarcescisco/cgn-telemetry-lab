@echo off
rem Opens the portable PuTTY with the list of the training-lab sessions (double-click). The "connect" folder opens one device directly.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start.ps1"
if errorlevel 1 goto :failed
exit /b 0
:failed
echo.
echo The kit could not start. Read the message above and the log: "%TEMP%\cgn-lab-start.log"
echo If it says that scripts are disabled, or a security product blocks it, extract the kit to C:\CGN-Lab and try again.
pause
exit /b 1
