@echo off
rem Usage: build-windows.cmd [QtDir] [-QtModules a,b] [-DepsOnly]
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-windows.ps1" %*
if errorlevel 1 exit /b 1
