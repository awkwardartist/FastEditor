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

# Per-user installer and uninstaller that ship at the root of the zip.
$installer = @'
@echo off
setlocal
set "SRC=%~dp0"
set "DEST=%LOCALAPPDATA%\Programs\FastEditor"
set "EXE=%DEST%\__EXE__"
if not exist "%SRC%__EXE__" goto extract
if not exist "%SRC%bundle-files.txt" goto extract
if /i "%SRC%"=="%DEST%\" goto shortcuts
if not exist "%DEST%" mkdir "%DEST%"
rem Record first, so a partial install can be uninstalled. Reinstalls add to the record.
type "%SRC%bundle-files.txt" >> "%DEST%\installed-files.txt"
type "%SRC%bundle-dirs.txt" >> "%DEST%\installed-dirs.txt"
for /f "usebackq delims=" %%D in ("%SRC%bundle-dirs.txt") do if not exist "%DEST%\%%D" mkdir "%DEST%\%%D"
for /f "usebackq delims=" %%F in ("%SRC%bundle-files.txt") do (
	copy /y "%SRC%%%F" "%DEST%\%%F" >nul || goto failed
)

:shortcuts
powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; $shell = New-Object -ComObject WScript.Shell; foreach ($folder in 'Programs', 'Desktop') { $s = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath($folder)) 'FastEditor.lnk')); $s.TargetPath = $env:EXE; $s.WorkingDirectory = Split-Path $env:EXE; $s.Save() }"
if errorlevel 1 goto failed
echo Installed to "%DEST%"
pause
exit /b 0

:extract
echo Extract the whole zip first, then run install.cmd.
:failed
echo Installation failed.
pause
exit /b 1
'@

$uninstaller = @'
@echo off
setlocal
if not defined LOCALAPPDATA exit /b 1
set "DEST=%LOCALAPPDATA%\Programs\FastEditor"
set "EXE=%DEST%\__EXE__"
set "LEFT="
cd /d "%TEMP%"
if not exist "%DEST%\installed-files.txt" (
	echo Nothing to uninstall: no install record found.
	pause
	exit /b 1
)
rem One block, so cmd has read all of it before this file is deleted.
(
	for /f "usebackq delims=" %%F in ("%DEST%\installed-files.txt") do (
		if /i not "%%F"=="uninstall.cmd" if exist "%DEST%\%%F" if not exist "%DEST%\%%F\" del /f /q "%DEST%\%%F"
	)
	for /f "usebackq delims=" %%F in ("%DEST%\installed-files.txt") do (
		if /i not "%%F"=="uninstall.cmd" if exist "%DEST%\%%F" set "LEFT=1"
	)
	if defined LEFT (
		echo Some files could not be removed. Close FastEditor and run this again.
		pause
		exit /b 1
	)
	powershell -NoProfile -Command "$shell = New-Object -ComObject WScript.Shell; foreach ($folder in 'Programs', 'Desktop') { $lnk = Join-Path ([Environment]::GetFolderPath($folder)) 'FastEditor.lnk'; if ((Test-Path -LiteralPath $lnk) -and $shell.CreateShortcut($lnk).TargetPath -eq $env:EXE) { Remove-Item -LiteralPath $lnk } }"
	rem rmdir without /s only removes empty folders.
	for /f "delims=" %%D in ('%SystemRoot%\System32\sort.exe /r "%DEST%\installed-dirs.txt"') do rmdir "%DEST%\%%D" 2>nul
	del /f /q "%DEST%\installed-files.txt" "%DEST%\installed-dirs.txt" "%DEST%\uninstall.cmd"
	rmdir "%DEST%" 2>nul
	echo FastEditor uninstalled.
	pause
	exit /b 0
)
'@

$exeRelative = $exe.FullName.Substring($DistDir.Length + 1)
foreach ($item in @{ "install.cmd" = $installer; "uninstall.cmd" = $uninstaller }.GetEnumerator()) {
	$item.Value.Replace("__EXE__", $exeRelative) -split "`r?`n" |
		Set-Content -Path (Join-Path $DistDir $item.Key) -Encoding Ascii
}

# The exact contents of this release; install.cmd copies nothing else.
$filesList = Join-Path $DistDir "bundle-files.txt"
$dirsList = Join-Path $DistDir "bundle-dirs.txt"
New-Item -ItemType File -Force $filesList, $dirsList | Out-Null
Get-ChildItem $DistDir -Recurse -File | ForEach-Object { $_.FullName.Substring($DistDir.Length + 1) } |
	Set-Content -Path $filesList -Encoding Ascii
Get-ChildItem $DistDir -Recurse -Directory | ForEach-Object { $_.FullName.Substring($DistDir.Length + 1) } |
	Set-Content -Path $dirsList -Encoding Ascii

$zip = Join-Path $Root "dist\FastEditor-windows-x64.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
# Zip the whole install tree: bin\qt.conf can point to qml and plugins folders outside bin.
Compress-Archive -Path (Join-Path $DistDir "*") -DestinationPath $zip -Force

Write-Host ""
Write-Host "Built:"
Write-Host "  $($exe.FullName)"
Write-Host "  $zip"
