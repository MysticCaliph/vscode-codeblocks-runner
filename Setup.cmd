@echo off
setlocal
title VS Code Code::Blocks Runner - Setup
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Interactive
echo.
pause
