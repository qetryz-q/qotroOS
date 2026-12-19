@echo off
chcp 65001 >nul
title q'otroOS test
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Test-QotroOS.ps1" %*
echo.
echo Test finished. Send the QotroOS-Test-*.zip file from your Desktop.
pause
