# VS Code Code::Blocks Runner (C / C++)

[![Visual Studio Marketplace](https://img.shields.io/visual-studio-marketplace/v/mysticcaliph.codeblocks-runner?label=VS%20Code%20Marketplace&logo=visual-studio-code)](https://marketplace.visualstudio.com/items?itemName=mysticcaliph.codeblocks-runner)
[![GitHub Release](https://img.shields.io/github/v/release/MysticCaliph/vscode-codeblocks-runner)](https://github.com/MysticCaliph/vscode-codeblocks-runner/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

Get the classic **Code::Blocks `F9` Build & Run experience** right inside **VS Code** on Windows — available on the **[VS Code Marketplace](https://marketplace.visualstudio.com/items?itemName=mysticcaliph.codeblocks-runner)** or as a **per-workspace setup (`Setup.cmd` / PowerShell)**.

Press **`F9`** on any `.c` or `.cpp` file to:
1. Auto-save your file.
2. Compile with MinGW-w64 (`gcc` for C17, `g++` for C++20) and show any errors inline in VS Code's Problems panel.
3. Pop open a **dedicated external console window** for clean `scanf` / `cin` / `printf` / `cout` interaction.
4. Display the exact return code and execution time, then wait until you press any key:

```text
Enter your name: Hasan
Hello, Hasan! Welcome to VS Code with the Code::Blocks runner.

Process returned 0 (0x0)   execution time : 2.184 s
Press any key to continue.
```

---

## Features

- **VS Code Extension (`extension/`)** — Install once and press **`F9`** (Build & Run), **`Ctrl+F9`** (Build Only), or **`Ctrl+F10`** (Run Only) in **any** folder — no `.vscode/` files needed per project.
- **Native Win32 Console Runner (`cb_console_runner.c`)** — Written in ~130 lines of C using `CreateProcess`, `QueryPerformanceCounter`, and `ReadConsoleInput` on `CONIN$`. Instant startup, accurate timing, handles `Ctrl+C` on infinite loops without closing the window, and never closes prematurely.
- **100% Source-Built & Transparent** — No unsigned precompiled `.exe` binaries shipped; `cb_console_runner.exe` is compiled locally from source on first run (zero SmartScreen / antivirus false positives).
- **Auto-detects C & C++** — Uses `gcc -Wall -Wextra -g -std=c17 ... -lm` for `.c` files and `g++ -Wall -Wextra -g -std=c++20 ...` for `.cpp` / `.cc` / `.cxx` files.
- **Built-in MinGW-w64 Helper** — If `gcc` isn't installed yet, installs WinLibs MinGW-w64 via `winget` in one click.

---

## Installation

### Option 1: Install the VS Code Extension (`.vsix`) — Recommended (Works Globally)

1. Download **`codeblocks-runner-1.0.0.vsix`** from the **[Latest Release](https://github.com/MysticCaliph/vscode-codeblocks-runner/releases/latest)**.
2. In VS Code, open **Extensions** (`Ctrl+Shift+X`) → click **`...`** (top right) → **Install from VSIX...** → select `codeblocks-runner-1.0.0.vsix`.
   - *Or via terminal:*
     ```powershell
     code --install-extension codeblocks-runner-1.0.0.vsix
     ```
3. Open any `.c` or `.cpp` file anywhere on your PC and press **`F9`**!

### Option 2: Double-Click Per-Folder Setup (`Setup.cmd`)

Prefer `.vscode/` task & GDB debug configs inside a specific folder instead of an extension?
1. Download **`vscode-codeblocks-runner-v1.1.0.zip`** from the **[Latest Release](https://github.com/MysticCaliph/vscode-codeblocks-runner/releases/latest)**.
2. Extract it and double-click **`Setup.cmd`**.

### Option 3: 1-Line PowerShell Per-Folder Install

Open PowerShell inside your C/C++ coding folder and run:

```powershell
irm https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main/install.ps1 | iex
```

---

## Prerequisites

- **Windows 10 / 11** with **VS Code**
- **MinGW-w64 (`gcc` / `g++`)** on your `PATH`. Don't have it yet? Run:
  ```powershell
  winget install --id BrechtSanders.WinLibs.POSIX.UCRT --exact
  ```
  *(Or run **Code::Blocks: Install MinGW-w64 via winget** from VS Code's Command Palette after installing the extension.)*

---

## Controls

| Shortcut | Action |
| :--- | :--- |
| **`F9`** | Build & Run active `.c` / `.cpp` file in a Code::Blocks-style external console |
| **`Ctrl+F9`** | Build Only (Extension) — shows compiler diagnostics inline in VS Code |
| **`Ctrl+F10`** | Run Only (Extension) — runs the compiled `.exe` without recompiling |
| **`F5`** | Debug with GDB in an external console (Per-folder `.vscode/` setup) |
| **`Ctrl+C`** *(in console)* | Stops a running/infinite-loop program while keeping the console open to inspect exit status |

---

## Building / Publishing the Extension Yourself

```powershell
cd extension
npx @vscode/vsce package --no-dependencies
# Publish to VS Code Marketplace (requires publisher PAT):
npx @vscode/vsce publish --no-dependencies
```

---

## License

[MIT](./LICENSE)
