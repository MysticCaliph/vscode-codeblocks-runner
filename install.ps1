<#
.SYNOPSIS
    Installs the Code::Blocks-style Build & Run setup into a VS Code C/C++ workspace.

.DESCRIPTION
    Sets up .vscode/ configs, builds the native Win32 cb_console_runner.exe, and
    optionally binds F9 to Build & Run in VS Code.

.EXAMPLE
    # Run inside your C/C++ folder after cloning:
    .\install.ps1

.EXAMPLE
    # One-line remote install into the current folder:
    irm https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main/install.ps1 | iex

.EXAMPLE
    # Install with learner mode (disables inline AI suggestions in this folder):
    .\install.ps1 -NoSpoilers
#>
param(
    [string]$TargetDir = (Get-Location).Path,
    [switch]$SkipF9,
    [switch]$NoSpoilers,
    [switch]$InstallMinGW
)

$ErrorActionPreference = 'Stop'
$RepoRawBase = 'https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main'

function Refresh-SessionPath {
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machinePath;$userPath"
}

Write-Host "`n=== VS Code Code::Blocks Runner Setup ===" -ForegroundColor Cyan

# 1. Ensure target .vscode directory exists
if (-not (Test-Path -LiteralPath $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
}
$resolvedTarget = (Resolve-Path -LiteralPath $TargetDir).Path
$vscodeDir = Join-Path $resolvedTarget '.vscode'
New-Item -ItemType Directory -Path $vscodeDir -Force | Out-Null

# 2. Copy from local clone or download from GitHub
$files = @(
    'cb_console_runner.c',
    'cb_run.ps1',
    'tasks.json',
    'launch.json',
    'c_cpp_properties.json',
    'settings.json'
)

$localSourceDir = if ($PSScriptRoot) { Join-Path $PSScriptRoot '.vscode' } else { '' }
$useLocal = $localSourceDir -and (Test-Path -LiteralPath (Join-Path $localSourceDir 'cb_run.ps1'))

foreach ($f in $files) {
    $dest = Join-Path $vscodeDir $f
    if ($useLocal) {
        $src = Join-Path $localSourceDir $f
        if ($src -ne $dest) {
            Copy-Item -LiteralPath $src -Destination $dest -Force
        }
    } else {
        $url = "$RepoRawBase/.vscode/$f"
        Write-Host "Downloading .vscode/$f..." -ForegroundColor DarkGray
        Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing
    }
}
Write-Host "[OK] Installed workspace configs in $vscodeDir" -ForegroundColor Green

# 3. Check for MinGW-w64 (gcc / gdb)
Refresh-SessionPath
$gccCmd = Get-Command gcc -ErrorAction SilentlyContinue
if (-not $gccCmd -and $InstallMinGW) {
    Write-Host "Installing MinGW-w64 (WinLibs POSIX UCRT) via winget..." -ForegroundColor Cyan
    winget install --id BrechtSanders.WinLibs.POSIX.UCRT --exact --accept-package-agreements --accept-source-agreements
    Refresh-SessionPath
    $gccCmd = Get-Command gcc -ErrorAction SilentlyContinue
}

$gdbCmd = Get-Command gdb -ErrorAction SilentlyContinue

# 4. Update settings.json / launch.json / c_cpp_properties.json with detected paths + optional NoSpoilers
$settingsPath = Join-Path $vscodeDir 'settings.json'
$settingsObj = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json

if ($gccCmd) {
    $gccForward = $gccCmd.Source -replace '\\', '/'
    $settingsObj | Add-Member -NotePropertyName 'C_Cpp.default.compilerPath' -NotePropertyValue $gccForward -Force

    $cppPropsPath = Join-Path $vscodeDir 'c_cpp_properties.json'
    $cppProps = Get-Content -LiteralPath $cppPropsPath -Raw | ConvertFrom-Json
    $cppProps.configurations[0].compilerPath = $gccForward
    $cppProps | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $cppPropsPath -Encoding UTF8
}

if ($gdbCmd) {
    $launchPath = Join-Path $vscodeDir 'launch.json'
    $launchObj = Get-Content -LiteralPath $launchPath -Raw | ConvertFrom-Json
    $launchObj.configurations[0].miDebuggerPath = $gdbCmd.Source
    $launchObj | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $launchPath -Encoding UTF8
}

if ($NoSpoilers) {
    $settingsObj | Add-Member -NotePropertyName 'editor.inlineSuggest.enabled' -NotePropertyValue $false -Force
    $settingsObj | Add-Member -NotePropertyName 'github.copilot.enable' -NotePropertyValue ([PSCustomObject]@{ '*' = $false }) -Force
    Write-Host "[OK] Disabled inline AI suggestions for this folder (-NoSpoilers)" -ForegroundColor Green
}

$settingsObj | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $settingsPath -Encoding UTF8

# 5. Pre-compile native cb_console_runner.exe
if ($gccCmd) {
    $runnerSrc = Join-Path $vscodeDir 'cb_console_runner.c'
    $runnerExe = Join-Path $vscodeDir 'cb_console_runner.exe'
    Write-Host "Compiling native console runner (cb_console_runner.exe)..." -ForegroundColor Cyan
    & $gccCmd.Source -O2 -Wall -Wextra -static $runnerSrc -o $runnerExe
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] Built $runnerExe" -ForegroundColor Green
    } else {
        Write-Warning "Could not pre-compile cb_console_runner.exe (it will retry on first run)."
    }
} else {
    Write-Warning "gcc was not found on PATH yet."
    Write-Host "    Install MinGW-w64 with:" -ForegroundColor Yellow
    Write-Host "    winget install --id BrechtSanders.WinLibs.POSIX.UCRT --exact" -ForegroundColor White
    Write-Host "    Then restart VS Code and press F9 — cb_console_runner.exe will auto-build on first run." -ForegroundColor Yellow
}

# 6. Bind F9 in VS Code (and Antigravity IDE if present)
function Add-F9Keybinding {
    param([string]$UserDir, [string]$AppName)
    if (-not (Test-Path -LiteralPath $UserDir)) {
        return
    }
    $kbPath = Join-Path $UserDir 'keybindings.json'
    $newBinding = [PSCustomObject]@{
        key     = 'f9'
        command = 'workbench.action.tasks.build'
        when    = 'editorLangId == c || editorLangId == cpp'
    }

    try {
        $bindings = @()
        if (Test-Path -LiteralPath $kbPath) {
            $raw = Get-Content -LiteralPath $kbPath -Raw
            $stripped = $raw -replace '(?m)^\s*//.*$', ''
            if ($stripped.Trim()) {
                $parsed = $stripped | ConvertFrom-Json
                if ($parsed -is [System.Array]) {
                    $bindings = @($parsed)
                } elseif ($null -ne $parsed) {
                    $bindings = @($parsed)
                }
            }
        }

        $exists = $bindings | Where-Object {
            $_.key -eq 'f9' -and $_.command -eq 'workbench.action.tasks.build'
        }
        if ($exists) {
            Write-Host "[OK] F9 keybinding already present in $AppName" -ForegroundColor Green
            return
        }

        $bindings += $newBinding
        $jsonOut = ConvertTo-Json -InputObject @($bindings) -Depth 10
        Set-Content -LiteralPath $kbPath -Value $jsonOut -Encoding UTF8
        Write-Host "[OK] Bound F9 -> Build & Run in $AppName ($kbPath)" -ForegroundColor Green
    } catch {
        Write-Warning "Could not auto-update $kbPath (custom JSONC comments). Add this manually:"
        Write-Host '  { "key": "f9", "command": "workbench.action.tasks.build", "when": "editorLangId == c || editorLangId == cpp" }' -ForegroundColor Yellow
    }
}

if (-not $SkipF9) {
    Add-F9Keybinding -UserDir (Join-Path $env:APPDATA 'Code\User') -AppName 'VS Code'
    Add-F9Keybinding -UserDir (Join-Path $env:APPDATA 'Antigravity IDE\User') -AppName 'Antigravity IDE'
}

Write-Host "`nAll set! Open this folder in VS Code, open any .c or .cpp file, and press F9 (or Ctrl+Shift+B)." -ForegroundColor Cyan
