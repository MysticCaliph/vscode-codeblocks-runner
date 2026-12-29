#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static BOOL WINAPI ctrl_handler(DWORD ctrl_type) {
    if (ctrl_type == CTRL_C_EVENT || ctrl_type == CTRL_BREAK_EVENT) {
        return TRUE;
    }
    return FALSE;
}

static int is_modifier_key(WORD vk) {
    switch (vk) {
        case VK_SHIFT:
        case VK_LSHIFT:
        case VK_RSHIFT:
        case VK_CONTROL:
        case VK_LCONTROL:
        case VK_RCONTROL:
        case VK_MENU:
        case VK_LMENU:
        case VK_RMENU:
        case VK_CAPITAL:
        case VK_NUMLOCK:
        case VK_SCROLL:
        case VK_LWIN:
        case VK_RWIN:
            return 1;
        default:
            return 0;
    }
}

static void wait_for_any_key(void) {
    HANDLE hConIn = CreateFileA(
        "CONIN$",
        GENERIC_READ | GENERIC_WRITE,
        FILE_SHARE_READ | FILE_SHARE_WRITE,
        NULL,
        OPEN_EXISTING,
        0,
        NULL
    );

    if (hConIn == INVALID_HANDLE_VALUE) {
        getchar();
        return;
    }

    FlushConsoleInputBuffer(hConIn);

    INPUT_RECORD rec;
    DWORD read = 0;
    while (ReadConsoleInputA(hConIn, &rec, 1, &read)) {
        if (rec.EventType == KEY_EVENT &&
            rec.Event.KeyEvent.bKeyDown &&
            !is_modifier_key(rec.Event.KeyEvent.wVirtualKeyCode)) {
            break;
        }
    }

    CloseHandle(hConIn);
}

static void ensure_new_line(void) {
    HANDLE hConOut = GetStdHandle(STD_OUTPUT_HANDLE);
    CONSOLE_SCREEN_BUFFER_INFO csbi;
    if (hConOut != INVALID_HANDLE_VALUE && GetConsoleScreenBufferInfo(hConOut, &csbi)) {
        if (csbi.dwCursorPosition.X > 0) {
            putchar('\n');
        }
    }
}

int main(int argc, char *argv[]) {
    if (argc < 2) {
        fprintf(stderr, "Usage: cb_console_runner.exe <executable>\n");
        wait_for_any_key();
        return 1;
    }

    const char *exe_path = argv[1];
    SetConsoleTitleA(exe_path);
    SetConsoleCtrlHandler(ctrl_handler, TRUE);

    size_t len = strlen(exe_path);
    char *cmd_line = (char *)malloc(len + 3);
    if (!cmd_line) {
        fprintf(stderr, "Out of memory.\n");
        wait_for_any_key();
        return 1;
    }
    snprintf(cmd_line, len + 3, "\"%s\"", exe_path);

    STARTUPINFOA si;
    PROCESS_INFORMATION pi;
    ZeroMemory(&si, sizeof(si));
    ZeroMemory(&pi, sizeof(pi));
    si.cb = sizeof(si);

    LARGE_INTEGER freq, t_start, t_end;
    QueryPerformanceFrequency(&freq);
    QueryPerformanceCounter(&t_start);

    BOOL ok = CreateProcessA(
        exe_path,
        cmd_line,
        NULL,
        NULL,
        TRUE,
        0,
        NULL,
        NULL,
        &si,
        &pi
    );

    free(cmd_line);

    if (!ok) {
        DWORD err = GetLastError();
        fprintf(stderr, "Failed to start \"%s\" (Win32 error %lu).\n\n", exe_path, (unsigned long)err);
        printf("Press any key to continue.");
        fflush(stdout);
        wait_for_any_key();
        return 1;
    }

    WaitForSingleObject(pi.hProcess, INFINITE);
    QueryPerformanceCounter(&t_end);

    DWORD exit_code = 0;
    GetExitCodeProcess(pi.hProcess, &exit_code);
    CloseHandle(pi.hProcess);
    CloseHandle(pi.hThread);

    double elapsed = (double)(t_end.QuadPart - t_start.QuadPart) / (double)freq.QuadPart;

    ensure_new_line();
    printf("\nProcess returned %d (0x%lX)   execution time : %.3f s\n",
           (int)exit_code, (unsigned long)exit_code, elapsed);
    printf("Press any key to continue.");
    fflush(stdout);

    wait_for_any_key();
    return 0;
}
