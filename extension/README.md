# Code::Blocks Runner (C/C++)

Bring the classic **Code::Blocks `F9` Build & Run workflow** to VS Code on Windows — works globally across every C/C++ folder with zero per-project `.vscode` configuration.

## Features

- **`F9` — Build & Run:** Auto-saves, compiles `.c` (C17) or `.cpp` (C++20) with MinGW-w64 (`gcc`/`g++`), and opens a dedicated external console window.
- **`Ctrl+F9` — Build Only:** Compiles and reports any warnings/errors inline in VS Code's Problems panel.
- **`Ctrl+F10` — Run Only:** Re-runs the compiled executable without recompiling.
- **Native Win32 Console Runner:** Built locally from C source on first run — shows return code + execution time (`Process returned 0 (0x0)   execution time : 0.012 s`), handles `Ctrl+C` on infinite loops, and waits at `Press any key to continue.`
- **Editor Play Button & Status Bar:** One-click **▶ Build & Run (F9)** button whenever a C or C++ file is active.
- **Built-in MinGW-w64 Installer Command:** If `gcc` is missing, click **Install MinGW-w64 (winget)** straight from the notification.

## Requirements

- Windows 10 / 11
- MinGW-w64 (`gcc` / `g++`) on `PATH` (or install via the extension's **Code::Blocks: Install MinGW-w64 via winget** command)

## Extension Settings

- `codeblocksRunner.cCompiler`: C compiler executable (default: `gcc`)
- `codeblocksRunner.cppCompiler`: C++ compiler executable (default: `g++`)
- `codeblocksRunner.cFlags`: C compiler flags (default: `["-Wall", "-Wextra", "-g", "-std=c17"]`)
- `codeblocksRunner.cLinkFlags`: C linker flags (default: `["-lm"]`)
- `codeblocksRunner.cppFlags`: C++ compiler flags (default: `["-Wall", "-Wextra", "-g", "-std=c++20"]`)
- `codeblocksRunner.cppLinkFlags`: C++ linker flags (default: `[]`)
- `codeblocksRunner.saveBeforeBuild`: Auto-save before building (default: `true`)
- `codeblocksRunner.clearOutputBeforeBuild`: Clear build output before each build (default: `true`)

## License

MIT
