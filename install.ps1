<#
.SYNOPSIS
    Installs the Code::Blocks-style Build & Run setup into a VS Code C/C++ workspace.

.DESCRIPTION
    Sets up .vscode/ configs, builds the native Win32 cb_console_runner.exe, and
    optionally binds F9 to Build & Run in VS Code.

.EXAMPLE
    # Interactive guided setup (also used by Setup.cmd):
    .\install.ps1 -Interactive

.EXAMPLE
    # One-line remote install into the current folder:
    irm https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main/install.ps1 | iex

.EXAMPLE
    # Install with learner mode (disables inline AI suggestions in this folder):
    .\install.ps1 -NoSpoilers
#>
param(
    [string]$TargetDir = (Get-Location).Path,
    [switch]$Interactive,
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

function Select-FolderDialog {
    param([string]$InitialDir)
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Select your C/C++ coding folder for VS Code'
        $dlg.ShowNewFolderButton = $true
        if ($InitialDir -and (Test-Path -LiteralPath $InitialDir)) {
            $dlg.SelectedPath = $InitialDir
        }
        $result = $dlg.ShowDialog()
        if ($result -eq [System.Windows.Forms.DialogResult]::OK -and $dlg.SelectedPath) {
            return $dlg.SelectedPath
        }
    } catch {
        Write-Warning "Folder picker unavailable in this terminal."
    }
    return $null
}

Write-Host "`n=============================================" -ForegroundColor Cyan
Write-Host "  VS Code Code::Blocks Runner (C/C++) Setup" -ForegroundColor Cyan
Write-Host "=============================================`n" -ForegroundColor Cyan

Refresh-SessionPath

# Interactive wizard mode (triggered by double-clicking Setup.cmd)
if ($Interactive) {
    $defaultDir = (Get-Location).Path
    Write-Host "Where do you keep your C/C++ coding files?" -ForegroundColor White
    Write-Host "  [1] Browse with Windows folder picker (Recommended)"
    Write-Host "  [2] Use current folder: $defaultDir"
    Write-Host "  [3] Type or paste a folder path"
    $choice = (Read-Host "`nChoose [1/2/3] (default 1)").Trim()
    if (-not $choice) { $choice = '1' }

    switch ($choice) {
        '1' {
            $picked = Select-FolderDialog -InitialDir $defaultDir
            if ($picked) {
                $TargetDir = $picked
            } else {
                Write-Host "No folder selected — using current folder: $defaultDir" -ForegroundColor Yellow
                $TargetDir = $defaultDir
            }
        }
        '2' {
            $TargetDir = $defaultDir
        }
        '3' {
            $typed = (Read-Host "Enter folder path").Trim().Trim('"')
            if ($typed) {
                $TargetDir = $typed
            } else {
                $TargetDir = $defaultDir
            }
        }
        default {
            $TargetDir = $defaultDir
        }
    }

    Write-Host "Selected folder: $TargetDir`n" -ForegroundColor Green

    if (-not (Get-Command gcc -ErrorAction SilentlyContinue)) {
        $ansMinGW = (Read-Host "MinGW-w64 (gcc) was not found. Install it now via winget? [Y/n]").Trim()
        if (-not $ansMinGW -or $ansMinGW -match '^[Yy]') {
            $InstallMinGW = $true
        }
    }

    $ansF9 = (Read-Host "Bind F9 to Build & Run in VS Code (like Code::Blocks)? [Y/n]").Trim()
    if ($ansF9 -match '^[Nn]') {
        $SkipF9 = $true
    }

    $ansSpoilers = (Read-Host "Learner Mode: Turn off inline AI suggestions in this folder? [y/N]").Trim()
    if ($ansSpoilers -match '^[Yy]') {
        $NoSpoilers = $true
    }

    Write-Host ""
}

# 1. Ensure target .vscode directory exists
if (-not (Test-Path -LiteralPath $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
}
$resolvedTarget = (Resolve-Path -LiteralPath $TargetDir).Path
$vscodeDir = Join-Path $resolvedTarget '.vscode'
New-Item -ItemType Directory -Path $vscodeDir -Force | Out-Null

# 2. Copy from local clone/release or download from GitHub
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

# 3. Check / optionally install MinGW-w64 (gcc / gdb)
Refresh-SessionPath
$gccCmd = Get-Command gcc -ErrorAction SilentlyContinue
if (-not $gccCmd -and $InstallMinGW) {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Write-Host "Installing MinGW-w64 (WinLibs POSIX UCRT) via winget..." -ForegroundColor Cyan
        winget install --id BrechtSanders.WinLibs.POSIX.UCRT --exact --accept-package-agreements --accept-source-agreements
        Refresh-SessionPath
        $gccCmd = Get-Command gcc -ErrorAction SilentlyContinue
    } else {
        Write-Warning "winget is not available. Please install MinGW-w64 manually from https://winlibs.com/"
    }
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
    Write-Host "[OK] Detected gcc at $($gccCmd.Source)" -ForegroundColor Green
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
    Write-Host "[OK] Disabled inline AI suggestions for this folder (Learner Mode)" -ForegroundColor Green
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

# 6. Optionally drop a starter hello.c if the folder has no C/C++ files yet (interactive mode)
if ($Interactive) {
    $existingSrc = Get-ChildItem -LiteralPath $resolvedTarget -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.c', '.cpp', '.cc', '.cxx' }
    if (-not $existingSrc) {
        $helloDest = Join-Path $resolvedTarget 'hello.c'
        $localExample = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'examples\hello.c' } else { '' }
        if ($localExample -and (Test-Path -LiteralPath $localExample)) {
            Copy-Item -LiteralPath $localExample -Destination $helloDest -Force
        } else {
            @'
#include <stdio.h>

int main(void) {
    printf("Hello from C! Code::Blocks-style runner is ready.\n");
    return 0;
}
'@ | Set-Content -LiteralPath $helloDest -Encoding UTF8
        }
        Write-Host "[OK] Created starter file: $helloDest" -ForegroundColor Green
    }
}

# 7. Bind F9 in VS Code (and Antigravity IDE if present)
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

Write-Host "`nAll set! Open any .c or .cpp file in VS Code and press F9 (or Ctrl+Shift+B)." -ForegroundColor Cyan

if ($Interactive -and (Get-Command code -ErrorAction SilentlyContinue)) {
    $openNow = (Read-Host "`nOpen this folder in VS Code now? [Y/n]").Trim()
    if (-not $openNow -or $openNow -match '^[Yy]') {
        Start-Process -FilePath 'code' -ArgumentList "`"$resolvedTarget`""
    }
}
