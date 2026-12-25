@echo off
cd /d "%~dp0"
rem Usage: build-windows.cmd [QtDir] [-QtModules a,b] [-DepsOnly]
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-windows.ps1" %*
set "RESULT=%errorlevel%"
if not "%RESULT%"=="0" goto failed

set "EXE=%~dp0dist\windows\bin\FastEditor.exe"
if not exist "%EXE%" goto done
powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'FastEditor.lnk')); $s.TargetPath=$env:EXE; $s.Save()"
if errorlevel 1 goto failed

:done
exit /b 0

:failed
echo Build failed, see the messages above.
pause
exit /b 1
