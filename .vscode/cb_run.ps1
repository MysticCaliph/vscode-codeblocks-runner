param(
    [Parameter(Mandatory = $true)]
    [string]$File,

    [switch]$BuildOnly
)

$ErrorActionPreference = 'Stop'

# Refresh PATH from Machine + User environment if gcc isn't visible yet
if (-not (Get-Command gcc -ErrorAction SilentlyContinue)) {
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machinePath;$userPath"
}

if (-not (Get-Command gcc -ErrorAction SilentlyContinue)) {
    Write-Host "Error: 'gcc' was not found on PATH." -ForegroundColor Red
    Write-Host "Install MinGW-w64 first (e.g., winget install BrechtSanders.WinLibs.POSIX.UCRT) and restart VS Code." -ForegroundColor Yellow
    exit 1
}

if (-not (Test-Path -LiteralPath $File)) {
    Write-Error "Source file not found: $File"
    exit 1
}

$resolvedFile = (Resolve-Path -LiteralPath $File).Path
$ext = [System.IO.Path]::GetExtension($resolvedFile).ToLowerInvariant()
$workDir = [System.IO.Path]::GetDirectoryName($resolvedFile)
$baseName = [System.IO.Path]::GetFileNameWithoutExtension($resolvedFile)
$exePath = Join-Path $workDir "$baseName.exe"

switch ($ext) {
    '.c' {
        $compiler = 'gcc'
        $compileArgs = @('-Wall', '-Wextra', '-g', '-std=c17', $resolvedFile, '-o', $exePath, '-lm')
    }
    { $_ -in '.cpp', '.cc', '.cxx' } {
        $compiler = 'g++'
        $compileArgs = @('-Wall', '-Wextra', '-g', '-std=c++20', $resolvedFile, '-o', $exePath)
    }
    default {
        Write-Host "Unsupported file type '$ext'. Open a .c or .cpp file to build and run." -ForegroundColor Red
        exit 1
    }
}

Write-Host "Compiling $(Split-Path -Leaf $resolvedFile) with $compiler..." -ForegroundColor Cyan
& $compiler @compileArgs
$buildExit = $LASTEXITCODE

if ($buildExit -ne 0) {
    Write-Host "Build failed (exit code $buildExit)." -ForegroundColor Red
    exit $buildExit
}

Write-Host "Build succeeded: $exePath" -ForegroundColor Green

if ($BuildOnly) {
    exit 0
}

$runnerExe = Join-Path $PSScriptRoot 'cb_console_runner.exe'
if (-not (Test-Path -LiteralPath $runnerExe)) {
    $runnerSrc = Join-Path $PSScriptRoot 'cb_console_runner.c'
    Write-Host "Building native console runner (one-time setup)..." -ForegroundColor Cyan
    & gcc -O2 -Wall -Wextra -static $runnerSrc -o $runnerExe
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to build cb_console_runner.exe"
        exit 1
    }
}

Start-Process -FilePath $runnerExe -WorkingDirectory $workDir -ArgumentList "`"$exePath`"" -Wait
exit 0
