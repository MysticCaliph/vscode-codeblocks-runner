# VS Code Code::Blocks Runner (C / C++)

Get the classic **Code::Blocks `F9` Build & Run experience** right inside **VS Code** on Windows — with zero third-party runner extensions and no unsigned `.exe` downloads.

Press **`F9`** (or **`Ctrl+Shift+B`**) on any `.c` or `.cpp` file to:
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

- **Double-Click Guided Setup (`Setup.cmd`)** — No terminal commands required. Pick your coding folder, auto-install MinGW-w64 if missing, bind `F9`, optionally enable Learner Mode, and launch VS Code automatically.
- **Native Win32 Console Runner (`cb_console_runner.c`)** — Written in ~130 lines of C using `CreateProcess`, `QueryPerformanceCounter`, and `ReadConsoleInput` on `CONIN$`. Instant startup, accurate timing, handles `Ctrl+C` on infinite loops without closing the window, and never closes prematurely.
- **100% Source-Built & Transparent** — No precompiled `.exe` binaries shipped in the repo or release; `cb_console_runner.exe` is compiled locally from source (zero SmartScreen / antivirus false positives).
- **Auto-detects C & C++** — Uses `gcc -Wall -Wextra -g -std=c17 ... -lm` for `.c` files and `g++ -Wall -Wextra -g -std=c++20 ...` for `.cpp` / `.cc` / `.cxx` files.
- **Press `F9` to Build & Run** — Matches Code::Blocks muscle memory (scoped only to C/C++ files so `F9` keeps working normally everywhere else).
- **Press `F5` to Debug** — Preconfigured for `gdb.exe` with an external console.
- **Optional Learner Mode (`-NoSpoilers`)** — Disables inline AI ghost-text suggestions in your C/C++ practice folder without affecting other projects.

---

## Prerequisites

1. **Windows 10 / 11** with **VS Code** and the **Microsoft C/C++ extension** (`ms-vscode.cpptools`).
2. **MinGW-w64 (`gcc` / `g++` / `gdb`)** — If you don't have it yet, **`Setup.cmd` can install it automatically via `winget`**, or you can run:
   ```powershell
   winget install --id BrechtSanders.WinLibs.POSIX.UCRT --exact
   ```

---

## Installation

### Option 1: Double-Click Guided Setup (Easiest — Recommended)

1. Download **`vscode-codeblocks-runner-v1.0.0.zip`** from the **[Latest Release](https://github.com/MysticCaliph/vscode-codeblocks-runner/releases/latest)**.
2. Extract the zip file.
3. Double-click **`Setup.cmd`** and follow the 4 quick prompts:
   - Pick your C/C++ coding folder (opens Windows folder picker)
   - Install MinGW-w64 automatically if not already installed
   - Bind **`F9`** to Build & Run in VS Code
   - *(Optional)* Enable **Learner Mode** (disables inline AI spoilers in that folder)

### Option 2: 1-Line PowerShell Install (Fastest)

Open PowerShell **inside your C/C++ coding folder** and run:

```powershell
irm https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main/install.ps1 | iex
```

#### Optional PowerShell flags

```powershell
# Also install MinGW-w64 via winget if missing:
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main/install.ps1))) -InstallMinGW

# Turn off inline AI suggestions in this folder while learning:
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main/install.ps1))) -NoSpoilers

# Skip modifying your VS Code F9 keybinding:
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/MysticCaliph/vscode-codeblocks-runner/main/install.ps1))) -SkipF9
```

### Option 3: Manual Setup

1. Clone this repository and copy the `.vscode/` folder into your C/C++ workspace folder.
2. *(Optional, for `F9`)* Open VS Code's Keyboard Shortcuts JSON (`Ctrl+Shift+P` → **Preferences: Open Keyboard Shortcuts (JSON)**) and add the entry from [`keybindings.json`](./keybindings.json):
   ```json
   {
       "key": "f9",
       "command": "workbench.action.tasks.build",
       "when": "editorLangId == c || editorLangId == cpp"
   }
   ```
3. Open any `.c` or `.cpp` file (such as [`examples/hello.c`](./examples/hello.c)) and press **`F9`** (or **`Ctrl+Shift+B`**).

---

## Controls

| Shortcut | Action |
| :--- | :--- |
| **`F9`** or **`Ctrl+Shift+B`** | Auto-save, compile, and run in a Code::Blocks-style console window |
| **`F5`** | Compile with debug symbols (`-g`) and debug with GDB in an external console |
| **`Ctrl+C`** *(in console)* | Stops a running/infinite-loop program while keeping the console open to inspect exit status |

---

## Customizing Compiler Flags

Edit `.vscode/cb_run.ps1` to change the C/C++ standard or flags:

```powershell
'.c' {
    $compiler = 'gcc'
    $compileArgs = @('-Wall', '-Wextra', '-g', '-std=c17', $resolvedFile, '-o', $exePath, '-lm')
}
{ $_ -in '.cpp', '.cc', '.cxx' } {
    $compiler = 'g++'
    $compileArgs = @('-Wall', '-Wextra', '-g', '-std=c++20', $resolvedFile, '-o', $exePath)
}
```

---

## License

[MIT](./LICENSE)
