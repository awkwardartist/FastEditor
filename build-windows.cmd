@echo off
cd /d "%~dp0"
rem Usage: build-windows.cmd [QtDir] [-QtModules a,b] [-DepsOnly]
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-windows.ps1" %*

set "EXE=%~dp0dist\windows\bin\FastEditor.exe"
set "LNK=%USERPROFILE%\Desktop\FastEditor.lnk"
if exist "%EXE%" (
    powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut($env:LNK); $s.TargetPath=$env:EXE; $s.Save()"
) else (
    echo Build failed, EXE not found
    :exeLoop
    timeout /t 1 /nobreak >nul
    goto exeLoop
)
if errorlevel 1 (
    :errLoop
    timeout /t 1 /nobreak >nul
    goto errLoop
    exit /b 1
)
