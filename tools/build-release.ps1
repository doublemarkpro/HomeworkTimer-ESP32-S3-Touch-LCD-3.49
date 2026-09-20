[CmdletBinding()]
param(
    [string]$Version = "",
    [string]$Port = "",
    [switch]$Flash,
    [switch]$Clean
)

$ErrorActionPreference = "Stop"
$scriptDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectDirectory = Split-Path -Parent $scriptDirectory
$buildDirectory = Join-Path $projectDirectory "build"
$distDirectory = Join-Path $projectDirectory "dist"
$weatherPrivateFile = Join-Path $projectDirectory "main\weather_private.h"

function Assert-LastCommandSucceeded {
    param([string]$Description)

    if ($LASTEXITCODE -ne 0) {
        throw "$Description failed with exit code $LASTEXITCODE."
    }
}

function Get-Sha256Hex {
    param([string]$Path)

    $stream = [System.IO.File]::OpenRead($Path)
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha256.ComputeHash($stream)
        return ([System.BitConverter]::ToString($bytes)).Replace("-", "").ToLowerInvariant()
    }
    finally {
        $sha256.Dispose()
        $stream.Dispose()
    }
}

function Find-EspIdfPath {
    if ($env:IDF_PATH -and (Test-Path (Join-Path $env:IDF_PATH "tools\idf.py"))) {
        return $env:IDF_PATH
    }

    $cmakeCache = Join-Path $buildDirectory "CMakeCache.txt"
    if (Test-Path $cmakeCache) {
        $toolchainLine = Select-String -Path $cmakeCache -Pattern '^CMAKE_TOOLCHAIN_FILE:FILEPATH=(.+)[\\/]tools[\\/]cmake[\\/]toolchain-esp32s3\.cmake$' | Select-Object -First 1
        if ($toolchainLine) {
            $candidate = $toolchainLine.Matches[0].Groups[1].Value -replace '/', '\'
            if (Test-Path (Join-Path $candidate "tools\idf.py")) {
                return $candidate
            }
        }
    }

    $knownPaths = @(
        "D:\esp\v6.0.2\esp-idf",
        "D:\esp\v5.4\esp-idf",
        "C:\esp\v6.0.2\esp-idf",
        "C:\esp\v5.4\esp-idf"
    )

    foreach ($candidate in $knownPaths) {
        if (Test-Path (Join-Path $candidate "tools\idf.py")) {
            return $candidate
        }
    }

    $discoveryRoots = @(
        (Join-Path $env:USERPROFILE "esp"),
        "C:\Espressif\frameworks",
        "D:\esp"
    )

    foreach ($root in $discoveryRoots) {
        if (-not (Test-Path $root)) {
            continue
        }

        foreach ($directory in (Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)) {
            $candidates = @($directory.FullName, (Join-Path $directory.FullName "esp-idf"))
            foreach ($candidate in $candidates) {
                if (Test-Path (Join-Path $candidate "tools\idf.py")) {
                    return $candidate
                }
            }
        }
    }

    return $null
}

function Set-EspIdfEnvironmentHints {
    $cmakeCache = Join-Path $buildDirectory "CMakeCache.txt"
    if (-not (Test-Path $cmakeCache)) {
        return
    }

    $pythonLine = Select-String -Path $cmakeCache -Pattern '^PYTHON:UNINITIALIZED=(.+[\\/]Scripts[\\/]python\.exe)$' | Select-Object -First 1
    if (-not $pythonLine) {
        return
    }

    $pythonExecutable = $pythonLine.Matches[0].Groups[1].Value -replace '/', '\'
    $pythonEnvironment = Split-Path -Parent (Split-Path -Parent $pythonExecutable)
    if (-not $env:IDF_PYTHON_ENV_PATH -and (Test-Path $pythonExecutable)) {
        $env:IDF_PYTHON_ENV_PATH = $pythonEnvironment
    }

    if (-not $env:IDF_TOOLS_PATH) {
        $toolsMarker = "\tools\python\"
        $markerIndex = $pythonExecutable.ToLowerInvariant().IndexOf($toolsMarker)
        if ($markerIndex -gt 0) {
            $env:IDF_TOOLS_PATH = $pythonExecutable.Substring(0, $markerIndex)
        }
    }
}

if (-not (Get-Command idf.py -ErrorAction SilentlyContinue)) {
    $idfPath = Find-EspIdfPath
    if (-not $idfPath) {
        throw "ESP-IDF was not found. Install ESP-IDF 5.4 or newer, or run this script from an ESP-IDF PowerShell window."
    }

    $exportScript = Join-Path $idfPath "export.ps1"
    Set-EspIdfEnvironmentHints
    Write-Host "Loading ESP-IDF from $idfPath" -ForegroundColor Cyan
    . $exportScript
}

if (-not $Version) {
    Push-Location $projectDirectory
    try {
        $Version = (& git describe --tags --always --dirty 2>$null).Trim()
        if ($LASTEXITCODE -ne 0 -or -not $Version) {
            $Version = Get-Date -Format "yyyyMMdd-HHmm"
        }
    }
    finally {
        Pop-Location
    }
}

$safeVersion = $Version -replace '[^0-9A-Za-z._-]', '-'
$releaseName = "HomeworkTimer-$safeVersion"
$stageDirectory = Join-Path $distDirectory $releaseName
$mergedBinary = Join-Path $stageDirectory "$releaseName-full.bin"

if (Test-Path $stageDirectory) {
    Remove-Item -LiteralPath $stageDirectory -Recurse -Force
}
New-Item -ItemType Directory -Path $stageDirectory -Force | Out-Null

if (Test-Path $weatherPrivateFile) {
    Write-Warning "This build includes main/weather_private.h. The binary may expose its QWeather credentials; share it privately only."
}
else {
    Write-Warning "No private weather configuration was found. The firmware will build, but weather will remain unconfigured."
}

Push-Location $projectDirectory
try {
    if ($Clean) {
        Write-Host "Cleaning the previous build..." -ForegroundColor Cyan
        & idf.py fullclean
        Assert-LastCommandSucceeded "ESP-IDF clean"
    }

    Write-Host "Building HomeworkTimer..." -ForegroundColor Cyan
    & idf.py build
    Assert-LastCommandSucceeded "ESP-IDF build"

    Write-Host "Creating a single flashable binary..." -ForegroundColor Cyan
    & idf.py merge-bin -o $mergedBinary
    Assert-LastCommandSucceeded "Merged binary creation"

    $releaseFiles = @{
        "bootloader.bin" = Join-Path $buildDirectory "bootloader\bootloader.bin"
        "partition-table.bin" = Join-Path $buildDirectory "partition_table\partition-table.bin"
        "homework_timer.bin" = Join-Path $buildDirectory "homework_timer.bin"
    }

    foreach ($name in $releaseFiles.Keys) {
        Copy-Item -LiteralPath $releaseFiles[$name] -Destination (Join-Path $stageDirectory $name) -Force
    }

    @"
HomeworkTimer $Version
Board: Waveshare ESP32-S3-Touch-LCD-3.49B

Recommended browser flashing:
  File: $releaseName-full.bin
  Address: 0x0
  Tool: https://espressif.github.io/esp-launchpad/

Individual image map:
  0x0     bootloader.bin
  0x8000  partition-table.bin
  0x10000 homework_timer.bin
"@ | Set-Content -LiteralPath (Join-Path $stageDirectory "FLASHING.txt") -Encoding UTF8

    $hashLines = Get-ChildItem -LiteralPath $stageDirectory -Filter "*.bin" |
        Sort-Object Name |
        ForEach-Object {
            $hash = Get-Sha256Hex -Path $_.FullName
            "$hash  $($_.Name)"
        }
    $hashLines | Set-Content -LiteralPath (Join-Path $stageDirectory "SHA256SUMS.txt") -Encoding ASCII

    $zipPath = Join-Path $distDirectory "$releaseName.zip"
    if (Test-Path $zipPath) {
        Remove-Item -LiteralPath $zipPath -Force
    }
    Compress-Archive -Path (Join-Path $stageDirectory "*") -DestinationPath $zipPath -CompressionLevel Optimal

    if ($Flash) {
        if (-not $Port) {
            throw "Use -Port COM16 (or the actual port) together with -Flash."
        }
        Write-Host "Flashing $Port..." -ForegroundColor Cyan
        & idf.py -p $Port flash
        Assert-LastCommandSucceeded "ESP-IDF flash"
    }

    Write-Host "" 
    Write-Host "Release package created:" -ForegroundColor Green
    Write-Host "  $zipPath"
    Write-Host "Browser firmware:" -ForegroundColor Green
    Write-Host "  $mergedBinary"
    Write-Host "  Flash address: 0x0"
}
finally {
    Pop-Location
}
