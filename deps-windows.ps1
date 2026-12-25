# Makes sure everything needed to build FastEditor is available.
# Anything missing is downloaded into .\.deps, except the MSVC build tools,
# which have to be installed system-wide (this triggers a UAC prompt).
# Sets $env:QT_DIR and the MSVC/CMake/Ninja environment for the calling script.
param(
	[string]$QtDir = $env:QT_DIR,
	[string]$QtVersion = "6.8.3",
	[string[]]$QtModules = @()
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue" # the progress bar makes downloads very slow on PS 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$CMakeVersion = "3.31.6"
$NinjaVersion = "1.12.1"
$AqtVersion = "3.3.0"
$QtArch = "win64_msvc2022_64"

$DepsDir = Join-Path $PSScriptRoot ".deps"
New-Item -ItemType Directory -Force $DepsDir | Out-Null

function Get-File($Url, $OutFile) {
	Write-Host "Downloading $Url"
	$partial = "$OutFile.part"
	Invoke-WebRequest -Uri $Url -OutFile $partial -UseBasicParsing
	Move-Item -Force $partial $OutFile
}

function Expand-Download($Url, $Destination) {
	$zip = Join-Path $DepsDir "download.zip"
	$temp = "$Destination.tmp"
	Get-File $Url $zip
	if (Test-Path $temp) { Remove-Item -Recurse -Force $temp }
	Expand-Archive -Path $zip -DestinationPath $temp
	if (Test-Path $Destination) { Remove-Item -Recurse -Force $Destination }
	Move-Item $temp $Destination
	Remove-Item -Force $zip
}

# --- MSVC build tools --------------------------------------------------------

$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"

function Find-VisualStudio {
	if (-not (Test-Path $vswhere)) { return $null }
	& $vswhere -latest -products * -version "[17.0,)" -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
}

$vsPath = Find-VisualStudio
if (-not $vsPath) {
	Write-Host "Installing Visual Studio 2022 Build Tools (several GB, this takes a while)..."
	$installer = Join-Path $DepsDir "vs_BuildTools.exe"
	Get-File "https://aka.ms/vs/17/release/vs_BuildTools.exe" $installer
	$installArgs = @(
		"--quiet", "--wait", "--norestart", "--nocache",
		"--add", "Microsoft.VisualStudio.Workload.VCTools",
		"--includeRecommended"
	)
	$process = Start-Process -FilePath $installer -ArgumentList $installArgs -Verb RunAs -Wait -PassThru
	if ($process.ExitCode -eq 3010) {
		throw "Build Tools installed, but Windows needs a reboot. Reboot, then run the build again."
	}
	if ($process.ExitCode -ne 0) { throw "Build Tools installer failed with exit code $($process.ExitCode)" }
	$vsPath = Find-VisualStudio
	if (-not $vsPath) { throw "MSVC still not found after installing Build Tools" }
}

# Load the x64 compiler environment into this process.
$vcvars = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
$envLines = cmd.exe /s /c "`"$vcvars`" >nul && set"
if ($LASTEXITCODE -ne 0) { throw "Failed to run $vcvars" }
foreach ($line in $envLines) {
	if ($line -match '^([^=]+)=(.*)$') {
		Set-Item -Path "env:$($Matches[1])" -Value $Matches[2]
	}
}
if (-not (Get-Command rc.exe -ErrorAction SilentlyContinue)) {
	throw "No Windows SDK found. Add one through the Visual Studio Installer, then run the build again."
}

# --- CMake -------------------------------------------------------------------

$haveCMake = $false
if (Get-Command cmake -ErrorAction SilentlyContinue) {
	if ((cmake --version | Select-Object -First 1) -match '(\d+\.\d+\.\d+)') {
		$haveCMake = [version]$Matches[1] -ge [version]"3.21.0"
	}
}
if (-not $haveCMake) {
	$cmakeRoot = Join-Path $DepsDir "cmake-$CMakeVersion"
	$cmakeBin = Join-Path $cmakeRoot "cmake-$CMakeVersion-windows-x86_64\bin"
	if (-not (Test-Path (Join-Path $cmakeBin "cmake.exe"))) {
		Expand-Download "https://github.com/Kitware/CMake/releases/download/v$CMakeVersion/cmake-$CMakeVersion-windows-x86_64.zip" $cmakeRoot
	}
	$env:Path = "$cmakeBin;$env:Path"
}

# --- Ninja -------------------------------------------------------------------

if (-not (Get-Command ninja -ErrorAction SilentlyContinue)) {
	$ninjaDir = Join-Path $DepsDir "ninja-$NinjaVersion"
	if (-not (Test-Path (Join-Path $ninjaDir "ninja.exe"))) {
		Expand-Download "https://github.com/ninja-build/ninja/releases/download/v$NinjaVersion/ninja-win.zip" $ninjaDir
	}
	$env:Path = "$ninjaDir;$env:Path"
}

# --- Qt ----------------------------------------------------------------------

if ($QtDir) {
	# An explicitly chosen Qt is used as is.
	if (-not (Test-Path $QtDir)) { throw "Qt directory does not exist: $QtDir" }
} else {
	$qtRoot = Join-Path $DepsDir "Qt"
	$QtDir = Join-Path $qtRoot "$QtVersion\msvc2022_64"

	# -File passes "a,b" as one string, so split it here.
	$modules = @($QtModules | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | Sort-Object)
	$wanted = "modules: $($modules -join ' ')"
	$stamp = Join-Path $QtDir ".installed"

	if (-not (Test-Path $stamp) -or (Get-Content $stamp) -ne $wanted) {
		$aqt = Join-Path $DepsDir "aqt-$AqtVersion.exe"
		if (-not (Test-Path $aqt)) {
			Get-File "https://github.com/miurahr/aqtinstall/releases/download/v$AqtVersion/aqt_x64.exe" $aqt
		}
		$aqtArgs = @("install-qt", "windows", "desktop", $QtVersion, $QtArch, "--outputdir", $qtRoot)
		if ($modules) { $aqtArgs += @("-m") + $modules }

		Write-Host "Installing Qt $QtVersion..."
		Push-Location $DepsDir # aqt writes its log to the current directory
		try {
			& $aqt @aqtArgs
			if ($LASTEXITCODE -ne 0) { throw "Qt installation failed" }
		} finally {
			Pop-Location
		}
		Set-Content -Path $stamp -Value $wanted
	}
}

$env:QT_DIR = (Resolve-Path $QtDir).Path
Write-Host "Using Qt: $env:QT_DIR"
