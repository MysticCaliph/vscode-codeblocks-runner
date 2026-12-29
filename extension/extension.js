'use strict';

const vscode = require('vscode');
const { execFile, spawn } = require('child_process');
const fs = require('fs');
const path = require('path');

const RUNNER_EXE_NAME = 'cb_console_runner_v1.exe';
const C_EXTENSIONS = new Set(['.c']);
const CPP_EXTENSIONS = new Set(['.cpp', '.cc', '.cxx', '.c++']);

let outputChannel;
let diagnosticCollection;
let statusBarItem;
let isBuilding = false;

/**
 * Queries Windows Machine + User PATH from the registry so newly installed
 * MinGW-w64 toolchains work even before VS Code is restarted.
 */
function getRefreshedEnv() {
    return new Promise((resolve) => {
        if (process.platform !== 'win32') {
            resolve({ ...process.env });
            return;
        }
        execFile(
            'powershell.exe',
            [
                '-NoProfile',
                '-Command',
                "[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')"
            ],
            { windowsHide: true, timeout: 5000 },
            (err, stdout) => {
                if (err || !stdout || !stdout.trim()) {
                    resolve({ ...process.env });
                    return;
                }
                const mergedPath = `${stdout.trim()};${process.env.PATH || process.env.Path || ''}`;
                resolve({
                    ...process.env,
                    Path: mergedPath,
                    PATH: mergedPath
                });
            }
        );
    });
}

function execFileAsync(cmd, args, options) {
    return new Promise((resolve) => {
        execFile(cmd, args, { windowsHide: true, ...options }, (error, stdout, stderr) => {
            let exitCode = 0;
            if (error) {
                exitCode = typeof error.code === 'number' ? error.code : 1;
            }
            resolve({
                error,
                exitCode,
                stdout: stdout || '',
                stderr: stderr || ''
            });
        });
    });
}

async function resolveCompilerEnv(compilerCmd) {
    // Try current environment first (fast path)
    let env = { ...process.env };
    let probe = await execFileAsync(compilerCmd, ['--version'], { env });
    if (!probe.error) {
        return { found: true, env };
    }

    // Refresh PATH from registry if not yet picked up by VS Code
    if (process.platform === 'win32') {
        env = await getRefreshedEnv();
        probe = await execFileAsync(compilerCmd, ['--version'], { env });
        if (!probe.error) {
            return { found: true, env };
        }
    }

    return { found: false, env };
}

function getSourceInfo(editor) {
    if (!editor || !editor.document) {
        vscode.window.showWarningMessage('Open a .c or .cpp file first.');
        return null;
    }

    const doc = editor.document;
    if (doc.isUntitled) {
        vscode.window.showWarningMessage('Please save this file with a .c or .cpp extension first.');
        return null;
    }

    const filePath = doc.uri.fsPath;
    const ext = path.extname(filePath).toLowerCase();
    const workDir = path.dirname(filePath);
    const baseName = path.basename(filePath, ext);
    const exePath = path.join(workDir, process.platform === 'win32' ? `${baseName}.exe` : baseName);

    let kind = null;
    if (C_EXTENSIONS.has(ext)) {
        kind = 'c';
    } else if (CPP_EXTENSIONS.has(ext)) {
        kind = 'cpp';
    } else {
        vscode.window.showWarningMessage(`Unsupported file type "${ext || '(none)'}". Open a .c or .cpp file.`);
        return null;
    }

    return { doc, filePath, ext, workDir, baseName, exePath, kind };
}

function parseGccDiagnostics(stderrText, fallbackFilePath) {
    const map = new Map();
    const regex = /^(.+?):(\d+):(\d+):\s+(fatal error|error|warning|note):\s+(.*)$/gm;
    let match;

    while ((match = regex.exec(stderrText)) !== null) {
        const [, rawFile, lineStr, colStr, level, message] = match;
        const resolvedFile = path.isAbsolute(rawFile)
            ? path.normalize(rawFile)
            : path.resolve(path.dirname(fallbackFilePath), rawFile);

        const line = Math.max(0, parseInt(lineStr, 10) - 1);
        const col = Math.max(0, parseInt(colStr, 10) - 1);
        const range = new vscode.Range(line, col, line, col + 1);

        let severity = vscode.DiagnosticSeverity.Error;
        if (level === 'warning') {
            severity = vscode.DiagnosticSeverity.Warning;
        } else if (level === 'note') {
            severity = vscode.DiagnosticSeverity.Information;
        }

        const diag = new vscode.Diagnostic(range, message.trim(), severity);
        diag.source = 'gcc';

        const key = resolvedFile.toLowerCase();
        if (!map.has(key)) {
            map.set(key, { uri: vscode.Uri.file(resolvedFile), diags: [] });
        }
        map.get(key).diags.push(diag);
    }

    diagnosticCollection.clear();
    for (const entry of map.values()) {
        diagnosticCollection.set(entry.uri, entry.diags);
    }
}

async function ensureConsoleRunner(context, env) {
    const storageDir = context.globalStorageUri.fsPath;
    fs.mkdirSync(storageDir, { recursive: true });

    const runnerExe = path.join(storageDir, RUNNER_EXE_NAME);
    if (fs.existsSync(runnerExe)) {
        return runnerExe;
    }

    const runnerSrc = path.join(context.extensionPath, 'native', 'cb_console_runner.c');
    outputChannel.appendLine('[Code::Blocks] One-time setup: compiling native console runner...');

    const config = vscode.workspace.getConfiguration('codeblocksRunner');
    const cCompiler = config.get('cCompiler', 'gcc');

    const res = await execFileAsync(
        cCompiler,
        ['-O2', '-Wall', '-Wextra', '-static', runnerSrc, '-o', runnerExe],
        { env }
    );

    if (res.exitCode !== 0 || !fs.existsSync(runnerExe)) {
        outputChannel.appendLine(res.stderr || res.stdout || 'Failed to build cb_console_runner.exe.');
        outputChannel.show(true);
        throw new Error('Failed to build native console runner. Check Output -> Code::Blocks Runner.');
    }

    outputChannel.appendLine(`[Code::Blocks] Built native console runner: ${runnerExe}`);
    return runnerExe;
}

function launchExternalConsole(runnerExe, exePath, workDir, env) {
    const safeWorkDir = workDir.length > 3 && workDir.endsWith('\\')
        ? workDir.slice(0, -1)
        : workDir;

    // Launch in a fresh native console window (respects Windows Terminal / ConHost)
    const startCmd = `"start "" /D "${safeWorkDir}" "${runnerExe}" "${exePath}""`;
    const child = spawn('cmd.exe', ['/d', '/s', '/c', startCmd], {
        cwd: safeWorkDir,
        env,
        detached: true,
        stdio: 'ignore',
        windowsHide: true,
        windowsVerbatimArguments: true
    });
    child.unref();
}

async function buildActiveFile(info) {
    const config = vscode.workspace.getConfiguration('codeblocksRunner');
    const saveBeforeBuild = config.get('saveBeforeBuild', true);
    const clearOutput = config.get('clearOutputBeforeBuild', true);

    if (saveBeforeBuild && info.doc.isDirty) {
        const saved = await info.doc.save();
        if (!saved) {
            vscode.window.showErrorMessage('Could not save file before building.');
            return { ok: false };
        }
    }

    const compiler = info.kind === 'c'
        ? config.get('cCompiler', 'gcc')
        : config.get('cppCompiler', 'g++');

    const flags = info.kind === 'c'
        ? config.get('cFlags', ['-Wall', '-Wextra', '-g', '-std=c17'])
        : config.get('cppFlags', ['-Wall', '-Wextra', '-g', '-std=c++20']);

    const linkFlags = info.kind === 'c'
        ? config.get('cLinkFlags', ['-lm'])
        : config.get('cppLinkFlags', []);

    const { found, env } = await resolveCompilerEnv(compiler);
    if (!found) {
        const choice = await vscode.window.showErrorMessage(
            `Compiler "${compiler}" was not found on PATH. Install MinGW-w64 to compile C/C++ files.`,
            'Install MinGW-w64 (winget)'
        );
        if (choice === 'Install MinGW-w64 (winget)') {
            vscode.commands.executeCommand('codeblocksRunner.installMinGW');
        }
        return { ok: false };
    }

    if (clearOutput) {
        outputChannel.clear();
    }

    const args = [...flags, info.filePath, '-o', info.exePath, ...linkFlags];
    outputChannel.appendLine(`> ${compiler} ${args.join(' ')}`);

    const t0 = Date.now();
    const res = await execFileAsync(compiler, args, { cwd: info.workDir, env });
    const elapsedSec = ((Date.now() - t0) / 1000).toFixed(2);

    if (res.stdout) {
        outputChannel.appendLine(res.stdout.trimEnd());
    }
    if (res.stderr) {
        outputChannel.appendLine(res.stderr.trimEnd());
    }

    parseGccDiagnostics(res.stderr, info.filePath);

    if (res.exitCode !== 0) {
        outputChannel.appendLine(`Build failed (exit code ${res.exitCode}) in ${elapsedSec} s.`);
        outputChannel.show(true);
        vscode.window.setStatusBarMessage('$(error) Build failed', 4000);
        return { ok: false, env };
    }

    outputChannel.appendLine(`Build succeeded (${info.exePath}) in ${elapsedSec} s.`);
    vscode.window.setStatusBarMessage(`$(check) Built ${path.basename(info.exePath)} (${elapsedSec}s)`, 3000);
    return { ok: true, env };
}

async function runCommand(context, mode) {
    if (process.platform !== 'win32') {
        vscode.window.showErrorMessage('Code::Blocks Runner currently supports Windows with MinGW-w64.');
        return;
    }

    if (isBuilding) {
        return;
    }

    const info = getSourceInfo(vscode.window.activeTextEditor);
    if (!info) {
        return;
    }

    isBuilding = true;
    try {
        let env;
        if (mode === 'build' || mode === 'buildAndRun') {
            const buildRes = await buildActiveFile(info);
            if (!buildRes.ok) {
                return;
            }
            env = buildRes.env;
        }

        if (mode === 'run' || mode === 'buildAndRun') {
            if (!fs.existsSync(info.exePath)) {
                vscode.window.showWarningMessage(`Executable not found (${path.basename(info.exePath)}). Build first with F9 or Ctrl+F9.`);
                return;
            }
            if (!env) {
                const config = vscode.workspace.getConfiguration('codeblocksRunner');
                const compiler = info.kind === 'c'
                    ? config.get('cCompiler', 'gcc')
                    : config.get('cppCompiler', 'g++');
                const resolved = await resolveCompilerEnv(compiler);
                env = resolved.env;
            }

            const runnerExe = await ensureConsoleRunner(context, env);
            launchExternalConsole(runnerExe, info.exePath, info.workDir, env);
        }
    } catch (err) {
        vscode.window.showErrorMessage(`Code::Blocks Runner error: ${err.message}`);
    } finally {
        isBuilding = false;
    }
}

function installMinGW() {
    const term = vscode.window.createTerminal('Install MinGW-w64');
    term.show();
    term.sendText('winget install --id BrechtSanders.WinLibs.POSIX.UCRT --exact --accept-package-agreements --accept-source-agreements');
}

function updateStatusBar(editor) {
    if (editor && (editor.document.languageId === 'c' || editor.document.languageId === 'cpp')) {
        statusBarItem.show();
    } else {
        statusBarItem.hide();
    }
}

function activate(context) {
    outputChannel = vscode.window.createOutputChannel('Code::Blocks Runner');
    diagnosticCollection = vscode.languages.createDiagnosticCollection('codeblocks-runner');

    statusBarItem = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 100);
    statusBarItem.text = '$(play) Build & Run (F9)';
    statusBarItem.tooltip = 'Code::Blocks: Build & Run active C/C++ file (F9)';
    statusBarItem.command = 'codeblocksRunner.buildAndRun';

    updateStatusBar(vscode.window.activeTextEditor);

    context.subscriptions.push(
        outputChannel,
        diagnosticCollection,
        statusBarItem,
        vscode.window.onDidChangeActiveTextEditor(updateStatusBar),
        vscode.commands.registerCommand('codeblocksRunner.buildAndRun', () => runCommand(context, 'buildAndRun')),
        vscode.commands.registerCommand('codeblocksRunner.buildOnly', () => runCommand(context, 'build')),
        vscode.commands.registerCommand('codeblocksRunner.runOnly', () => runCommand(context, 'run')),
        vscode.commands.registerCommand('codeblocksRunner.installMinGW', installMinGW)
    );
}

function deactivate() {}

module.exports = { activate, deactivate };
