@echo off
setlocal
if not "%~1"=="" set "QT_DIR=%~1"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-windows.ps1"
if errorlevel 1 exit /b 1
