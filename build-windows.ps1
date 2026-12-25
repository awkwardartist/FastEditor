# Builds FastEditor for Windows and bundles Qt DLLs, plugins, and QML modules.
# Missing dependencies are fetched by deps-windows.ps1.
param(
	[string]$QtDir = $env:QT_DIR,
	[string]$BuildType = "Release",
	[string]$QtVersion = "6.8.3",
	[string[]]$QtModules = @(),
	[switch]$DepsOnly
)

$ErrorActionPreference = "Stop"
$Root = $PSScriptRoot
Set-Location $Root

& (Join-Path $Root "deps-windows.ps1") -QtDir $QtDir -QtVersion $QtVersion -QtModules $QtModules
if ($DepsOnly) { return }

$QtDir = $env:QT_DIR
$QtPrefix = $QtDir -replace '\\', '/'
$BuildDir = Join-Path $Root "build\windows-msvc-$($BuildType.ToLower())"
$DistDir = Join-Path $Root "dist\windows"

# A cache configured against a different Qt would keep using the old one.
$cache = Join-Path $BuildDir "CMakeCache.txt"
if ((Test-Path $cache) -and -not (Select-String -Path $cache -SimpleMatch $QtPrefix -Quiet)) {
	Remove-Item -Recurse -Force $BuildDir
}

$configureArgs = @(
	"-S", $Root,
	"-B", $BuildDir,
	"-G", "Ninja",
	"-DCMAKE_C_COMPILER=cl",
	"-DCMAKE_CXX_COMPILER=cl",
	"-DCMAKE_PREFIX_PATH=$QtPrefix",
	"-DCMAKE_BUILD_TYPE=$BuildType"
)

cmake @configureArgs
if ($LASTEXITCODE -ne 0) { throw "CMake configure failed" }

cmake --build $BuildDir --config $BuildType --parallel
if ($LASTEXITCODE -ne 0) { throw "CMake build failed" }

if (Test-Path $DistDir) { Remove-Item -Recurse -Force $DistDir }
cmake --install $BuildDir --config $BuildType --prefix $DistDir
if ($LASTEXITCODE -ne 0) { throw "CMake install/deploy failed" }

$exe = Get-ChildItem -Path $DistDir -Recurse -Filter "FastEditor.exe" | Select-Object -First 1
if (-not $exe) { throw "FastEditor.exe not found in $DistDir" }

$windeployqt = Join-Path $QtDir "bin\windeployqt.exe"
if (-not (Test-Path $windeployqt)) { throw "windeployqt.exe not found in $QtDir\bin" }
$deployMode = if ($BuildType -eq "Debug") { "--debug" } else { "--release" }
& $windeployqt $deployMode --qmldir (Join-Path $Root "src") --no-compiler-runtime $exe.FullName
if ($LASTEXITCODE -ne 0) { throw "windeployqt failed" }

# Ship the Visual C++ runtime next to the exe, so the app runs on PCs without the redistributable.
if ($BuildType -ne "Debug") {
	$crt = Join-Path $env:VCToolsRedistDir "x64\Microsoft.VC*.CRT\*.dll"
	if (-not (Test-Path $crt)) { throw "Visual C++ runtime DLLs not found: $crt" }
	Copy-Item -Path $crt -Destination $exe.DirectoryName -Force
}

# Installer that ships at the root of the zip. Per-user, so no admin rights needed.
$installer = @'
@echo off
setlocal
set "DEST=%LOCALAPPDATA%\Programs\FastEditor"
set "EXE=%DEST%\__EXE__"
if not exist "%~dp0__EXE__" (
	echo Extract the whole zip first, then run install.cmd.
	goto failed
)
robocopy "%~dp0." "%DEST%" /E /R:2 /W:2 /NFL /NDL /NJH /NJS
if errorlevel 8 goto failed
powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; $shell = New-Object -ComObject WScript.Shell; foreach ($folder in 'Programs', 'Desktop') { $s = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath($folder)) 'FastEditor.lnk')); $s.TargetPath = $env:EXE; $s.WorkingDirectory = Split-Path $env:EXE; $s.Save() }"
if errorlevel 1 goto failed
echo Installed to %DEST%
pause
exit /b 0

:failed
echo Installation failed.
pause
exit /b 1
'@
$exeRelative = $exe.FullName.Substring($DistDir.Length + 1)
$installer.Replace("__EXE__", $exeRelative) -split "`r?`n" |
	Set-Content -Path (Join-Path $DistDir "install.cmd") -Encoding Ascii

$zip = Join-Path $Root "dist\FastEditor-windows-x64.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
# Zip the whole install tree: bin\qt.conf can point to qml and plugins folders outside bin.
Compress-Archive -Path (Join-Path $DistDir "*") -DestinationPath $zip -Force

Write-Host ""
Write-Host "Built:"
Write-Host "  $($exe.FullName)"
Write-Host "  $zip"
