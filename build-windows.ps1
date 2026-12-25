# Builds FastEditor for Windows and bundles Qt DLLs, plugins, and QML modules.
param(
    [string]$QtDir = $env:QT_DIR,
    [string]$BuildType = "Release"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $Root

if (-not $QtDir) {
    throw "Qt directory not set. Pass -QtDir C:\Qt\6.x\msvc2022_64 or set the QT_DIR environment variable."
}
if (-not (Test-Path $QtDir)) {
    throw "Qt directory does not exist: $QtDir"
}

$BuildDir = Join-Path $Root "build\windows-release"
$DistDir = Join-Path $Root "dist\windows"
$StageDir = Join-Path $DistDir "bin"

$configureArgs = @("-S", $Root, "-B", $BuildDir, "-DCMAKE_PREFIX_PATH=$QtDir", "-DCMAKE_BUILD_TYPE=$BuildType")
if (Get-Command ninja -ErrorAction SilentlyContinue) {
    $configureArgs += @("-G", "Ninja")
}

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
if (Test-Path $windeployqt) {
    & $windeployqt --release --qmldir (Join-Path $Root "src") --compiler-runtime $exe.FullName
    if ($LASTEXITCODE -ne 0) { throw "windeployqt failed" }
}

$zip = Join-Path $Root "dist\FastEditor-windows-x64.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
Compress-Archive -Path (Join-Path $exe.DirectoryName "*") -DestinationPath $zip -Force

Write-Host ""
Write-Host "Built:"
Write-Host "  $($exe.FullName)"
Write-Host "  $zip"
