@echo off
rem ---------------------------------------------------------------
rem File:     bootstrap.cmd
rem Purpose:  Double-click once to sign the setup scripts, trust the signing certificate
rem           for this machine, and open the setup menu. Asks for administrator rights (UAC).
rem Project:  windows-setup
rem ---------------------------------------------------------------

rem Not elevated yet: relaunch this file as administrator and stop here
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs"
    exit /b
)

cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\bootstrap.ps1" %*
if errorlevel 1 (
    echo.
    echo Bootstrap did not finish. Details are in logs\bootstrap.log
    pause
)
