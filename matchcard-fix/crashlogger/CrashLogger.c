/* CrashLogger.asi - standalone crash catcher for WWE 2K26 (any ASI loader).
   Writes plugins\CrashLogger\CrashLogger.log (every session) and, on a crash,
   crash-<date>-<time>.txt + .dmp. Does not change any game code. */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <tlhelp32.h>
#include <stdio.h>
#include <stdarg.h>

static char g_dir[MAX_PATH], g_log[MAX_PATH];
static HMODULE g_self;
static LPTOP_LEVEL_EXCEPTION_FILTER g_prev;
static volatile LONG g_inCrash, g_firstChance, g_dumped;
static DWORD g_start;
static CRITICAL_SECTION g_cs;

static void out(HANDLE h, const char *fmt, ...) {
    char b[2048]; va_list a; va_start(a, fmt); int n = _vsnprintf(b, sizeof b - 1, fmt, a); va_end(a);
    b[sizeof b - 1] = 0;
    if (n < 0) n = (int)strlen(b);
    DWORD w; WriteFile(h, b, (DWORD)n, &w, NULL);
}
static HANDLE openLog(const char *path, BOOL append) {
    HANDLE h = CreateFileA(path, append ? FILE_APPEND_DATA : GENERIC_WRITE, FILE_SHARE_READ, NULL,
                           append ? OPEN_ALWAYS : CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    return h;
}
static void stamp(char *b, size_t n, BOOL forFile) {
    SYSTEMTIME t; GetLocalTime(&t);
    if (forFile) _snprintf(b, n, "%04d%02d%02d-%02d%02d%02d", t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond);
    else _snprintf(b, n, "%04d-%02d-%02d %02d:%02d:%02d", t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond);
}
static void logline(const char *fmt, ...) {
    char b[2048], ts[32]; va_list a; va_start(a, fmt); _vsnprintf(b, sizeof b - 1, fmt, a); b[sizeof b - 1] = 0; va_end(a);
    stamp(ts, sizeof ts, FALSE);
    EnterCriticalSection(&g_cs);
    HANDLE h = openLog(g_log, TRUE);
    if (h != INVALID_HANDLE_VALUE) { out(h, "[%s] %s\r\n", ts, b); CloseHandle(h); }
    LeaveCriticalSection(&g_cs);
}

/* ---- module lookup (no allocation, safe in a crash) ---- */
/* The module list is refreshed by the background thread into two buffers; a crash only READS the
   current one, so the crash path never allocates memory or takes a lock. */
typedef struct { BYTE *base; DWORD size; char name[64]; char path[MAX_PATH]; } Mod;
static Mod g_modbuf[2][512]; static int g_nmodbuf[2]; static volatile LONG g_cur;
#define g_mods (g_modbuf[g_cur])
#define g_nmods (g_nmodbuf[g_cur])
static void snapMods(void) {   /* background thread only */
    int nx = 1 - g_cur, n = 0;
    HANDLE s = CreateToolhelp32Snapshot(TH32CS_SNAPMODULE, GetCurrentProcessId());
    if (s == INVALID_HANDLE_VALUE) return;
    MODULEENTRY32 me; me.dwSize = sizeof me;
    if (Module32First(s, &me)) do {
        if (n >= 512) break;
        Mod *m = &g_modbuf[nx][n++]; m->base = me.modBaseAddr; m->size = me.modBaseSize;
        lstrcpynA(m->name, me.szModule, sizeof m->name); lstrcpynA(m->path, me.szExePath, sizeof m->path);
    } while (Module32Next(s, &me));
    CloseHandle(s);
    g_nmodbuf[nx] = n; InterlockedExchange(&g_cur, nx);
}
static const Mod *findMod(DWORD64 a) {
    int c = g_cur;
    for (int i = 0; i < g_nmodbuf[c]; i++) if (a >= (DWORD64)g_modbuf[c][i].base && a < (DWORD64)g_modbuf[c][i].base + g_modbuf[c][i].size) return &g_modbuf[c][i];
    return NULL;
}
static void where(char *b, size_t n, DWORD64 a) {
    const Mod *m = findMod(a);
    if (m) _snprintf(b, n, "%s+0x%llX", m->name, (unsigned long long)(a - (DWORD64)m->base));
    else _snprintf(b, n, "0x%llX", (unsigned long long)a);
}
/* readable without raising an exception (the Windows "IsBad...Ptr" calls raise one internally) */
static BOOL readable(const void *a, SIZE_T n) {
    MEMORY_BASIC_INFORMATION mi;
    if (!VirtualQuery(a, &mi, sizeof mi) || mi.State != MEM_COMMIT) return FALSE;
    if (mi.Protect & (PAGE_NOACCESS | PAGE_GUARD)) return FALSE;
    return (const BYTE *)a + n <= (const BYTE *)mi.BaseAddress + mi.RegionSize;
}
static BOOL isCode(DWORD64 a) {
    const Mod *m = findMod(a); if (!m) return FALSE;
    MEMORY_BASIC_INFORMATION mi;
    if (!VirtualQuery((void *)a, &mi, sizeof mi)) return FALSE;
    return (mi.Protect & (PAGE_EXECUTE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY)) != 0;
}
static const char *codeName(DWORD c) {
    switch (c) {
    case EXCEPTION_ACCESS_VIOLATION: return "access violation";
    case EXCEPTION_ILLEGAL_INSTRUCTION: return "illegal instruction";
    case EXCEPTION_PRIV_INSTRUCTION: return "privileged instruction";
    case EXCEPTION_INT_DIVIDE_BY_ZERO: return "integer divide by zero";
    case EXCEPTION_STACK_OVERFLOW: return "stack overflow";
    case EXCEPTION_IN_PAGE_ERROR: return "in-page error (file/disk read failed)";
    case EXCEPTION_ARRAY_BOUNDS_EXCEEDED: return "array bounds exceeded";
    case 0xC0000409: return "stack buffer overrun / fast fail";
    case 0xC0000374: return "heap corruption";
    case 0xE06D7363: return "C++ exception";
    case EXCEPTION_BREAKPOINT: return "breakpoint";
    default: return "exception";
    }
}


/* hex + text around an address, and readable names (5+ chars) within +-64 KB of it */
static void memAround(HANDLE h, const char *label, DWORD64 a) {
    if (!a || findMod(a)) return;                       /* code/global addresses are not interesting */
    BYTE *p = (BYTE *)(a & ~(DWORD64)15);
    BYTE *from = p - 128, *to = p + 256;
    if (!readable(from, 1)) from = p;
    if (!readable(p, 1)) { out(h, "  %s %016llX: not readable\r\n", label, (unsigned long long)a); return; }
    out(h, "  %s %016llX:\r\n", label, (unsigned long long)a);
    for (BYTE *q = from; q < to; q += 16) {
        if (!readable(q, 16)) break;
        char line[100]; int n = _snprintf(line, sizeof line, "    %c%016llX ", q == p ? '>' : ' ', (unsigned long long)(DWORD64)q);
        for (int i = 0; i < 16; i++) n += _snprintf(line + n, sizeof line - n, "%02X%s", q[i], i == 7 ? "  " : " ");
        line[n++] = ' ';
        for (int i = 0; i < 16; i++) line[n++] = (q[i] >= 32 && q[i] < 127) ? q[i] : '.';
        line[n] = 0; out(h, "%s\r\n", line);
    }
    /* readable text nearby: asset / file / material names (checked one 4 KB page at a time) */
    BYTE *lo = (BYTE *)(((DWORD64)p - 65536) & ~(DWORD64)4095), *hi = p + 65536; int found = 0;
    out(h, "    text within 64 KB:");
    for (BYTE *pg = lo; pg < hi && found < 40; pg += 4096) {
        if (!readable(pg, 4096)) continue;
        BYTE *end = pg + 4096;
        for (BYTE *q = pg; q < end && found < 40; ) {
            int len = 0;
            while (q + len < end && len < 120 && q[len] >= 32 && q[len] < 127) len++;
            if (len >= 6 && (q + len >= end || q[len] == 0)) {
                int letters = 0; for (int i = 0; i < len; i++) if ((q[i] | 32) >= 'a' && (q[i] | 32) <= 'z') letters++;
                if (letters * 2 >= len) { out(h, "\r\n      %+6lld  %.*s", (long long)(q - p), len, (const char *)q); found++; }
            }
            q += len ? len : 1;
        }
    }
    out(h, "\r\n");
}
static void report(HANDLE h, EXCEPTION_POINTERS *ep, const char *kind) {
    EXCEPTION_RECORD *er = ep->ExceptionRecord; CONTEXT *c = ep->ContextRecord;
    char w[160], ts[32]; stamp(ts, sizeof ts, FALSE);
    out(h, "==== %s  %s  (%.1f s after the game started, thread %lu) ====\r\n", kind, ts,
        (GetTickCount() - g_start) / 1000.0, GetCurrentThreadId());
    where(w, sizeof w, (DWORD64)er->ExceptionAddress);
    out(h, "%s (0x%08lX) at %s\r\n", codeName(er->ExceptionCode), er->ExceptionCode, w);
    if ((er->ExceptionCode == EXCEPTION_ACCESS_VIOLATION || er->ExceptionCode == EXCEPTION_IN_PAGE_ERROR) && er->NumberParameters >= 2) {
        const char *op = er->ExceptionInformation[0] == 0 ? "read" : er->ExceptionInformation[0] == 1 ? "write" : "execute";
        where(w, sizeof w, er->ExceptionInformation[1]);
        out(h, "tried to %s address %s\r\n", op, w);
    }
    out(h, "\r\nregisters:\r\n");
    struct { const char *n; DWORD64 v; } r[] = {
        {"RAX", c->Rax}, {"RBX", c->Rbx}, {"RCX", c->Rcx}, {"RDX", c->Rdx}, {"RSI", c->Rsi}, {"RDI", c->Rdi},
        {"RBP", c->Rbp}, {"RSP", c->Rsp}, {"R8 ", c->R8}, {"R9 ", c->R9}, {"R10", c->R10}, {"R11", c->R11},
        {"R12", c->R12}, {"R13", c->R13}, {"R14", c->R14}, {"R15", c->R15}, {"RIP", c->Rip} };
    for (unsigned i = 0; i < sizeof r / sizeof r[0]; i++) {
        const Mod *m = findMod(r[i].v);
        if (m) { where(w, sizeof w, r[i].v); out(h, "  %s %016llX  (%s)\r\n", r[i].n, (unsigned long long)r[i].v, w); }
        else out(h, "  %s %016llX\r\n", r[i].n, (unsigned long long)r[i].v);
    }
    /* proper unwind */
    out(h, "\r\ncall stack:\r\n");
    CONTEXT ctx = *c; int frame;
    for (frame = 0; frame < 48; frame++) {
        where(w, sizeof w, ctx.Rip);
        out(h, "  %2d  %s\r\n", frame, w);
        DWORD64 imageBase; PRUNTIME_FUNCTION fn = RtlLookupFunctionEntry(ctx.Rip, &imageBase, NULL);
        if (!fn) { /* leaf function: return address at [rsp] */
            if (!readable((void *)ctx.Rsp, 8)) break;
            ctx.Rip = *(DWORD64 *)ctx.Rsp; ctx.Rsp += 8;
        } else {
            if (!readable((void *)ctx.Rsp, 256)) break;
            void *hd; DWORD64 est;
            RtlVirtualUnwind(UNW_FLAG_NHANDLER, imageBase, ctx.Rip, fn, &ctx, &hd, &est, NULL);
        }
        if (!ctx.Rip) break;
    }
    /* raw scan: return addresses lying on the stack (helps when the unwind stops early) */
    out(h, "\r\ncode addresses found on the stack:\r\n");
    DWORD64 *sp = (DWORD64 *)c->Rsp; int shown = 0;
    for (int i = 0; i < 2048 && shown < 40; i++) {
        if (!readable(sp + i, 8)) break;
        DWORD64 v = sp[i];
        if (isCode(v)) { where(w, sizeof w, v); out(h, "  rsp+%04X  %s\r\n", i * 8, w); shown++; }
    }
    out(h, "\r\nmemory the crashing code was using:\r\n");
    if ((er->ExceptionCode == EXCEPTION_ACCESS_VIOLATION) && er->NumberParameters >= 2) memAround(h, "bad address", er->ExceptionInformation[1]);
    memAround(h, "RSI", c->Rsi); memAround(h, "RDX", c->Rdx); memAround(h, "RBX", c->Rbx);
    memAround(h, "RCX", c->Rcx); memAround(h, "RDI", c->Rdi); memAround(h, "R14", c->R14);
    out(h, "\r\nloaded modules (not Windows):\r\n");
    for (int i = 0; i < g_nmods; i++) {
        { char low[MAX_PATH]; lstrcpynA(low, g_mods[i].path, sizeof low); CharLowerA(low);
          if (strstr(low, "\\windows\\")) continue; }
        out(h, "  %016llX %8lX  %s\r\n", (unsigned long long)(DWORD64)g_mods[i].base, g_mods[i].size, g_mods[i].path);
    }
    out(h, "\r\n");
}

typedef BOOL (WINAPI *MiniDumpWriteDump_t)(HANDLE, DWORD, HANDLE, int, void *, void *, void *);
typedef struct { DWORD ThreadId; EXCEPTION_POINTERS *ExceptionPointers; BOOL ClientPointers; } MDEI;
static EXCEPTION_POINTERS *g_dumpEp; static DWORD g_dumpTid; static char g_dumpPath[MAX_PATH];
static DWORD WINAPI dumpThread(LPVOID p) {
    (void)p;
    HMODULE dh = LoadLibraryA("dbghelp.dll"); if (!dh) return 1;
    MiniDumpWriteDump_t f = (MiniDumpWriteDump_t)GetProcAddress(dh, "MiniDumpWriteDump"); if (!f) return 1;
    HANDLE h = CreateFileA(g_dumpPath, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (h == INVALID_HANDLE_VALUE) return 1;
    MDEI ei = { g_dumpTid, g_dumpEp, FALSE };
    /* MiniDumpWithIndirectlyReferencedMemory | MiniDumpWithThreadInfo | MiniDumpWithUnloadedModules */
    f(GetCurrentProcess(), GetCurrentProcessId(), h, 0x40 | 0x1000 | 0x20, &ei, NULL, NULL);
    CloseHandle(h); return 0;
}

static LONG WINAPI onCrash(EXCEPTION_POINTERS *ep) {
    if (InterlockedExchange(&g_inCrash, 1)) return EXCEPTION_CONTINUE_SEARCH;
    char st[32], txt[MAX_PATH]; stamp(st, sizeof st, TRUE);
    _snprintf(txt, sizeof txt, "%s\\crash-%s.txt", g_dir, st);
    _snprintf(g_dumpPath, sizeof g_dumpPath, "%s\\crash-%s.dmp", g_dir, st);
    HANDLE h = openLog(txt, FALSE);
    if (h != INVALID_HANDLE_VALUE) { report(h, ep, "GAME CRASHED"); CloseHandle(h); }
    h = openLog(g_log, TRUE);
    if (h != INVALID_HANDLE_VALUE) { report(h, ep, "GAME CRASHED"); out(h, "full report: %s\r\ndump: %s\r\n\r\n", txt, g_dumpPath); CloseHandle(h); }
    if (!InterlockedExchange(&g_dumped, 1)) {
        g_dumpEp = ep; g_dumpTid = GetCurrentThreadId();
        HANDLE t = CreateThread(NULL, 0, dumpThread, NULL, 0, NULL);
        if (t) { WaitForSingleObject(t, 20000); CloseHandle(t); }
    }
    LONG r = EXCEPTION_CONTINUE_SEARCH;
    if (g_prev && g_prev != onCrash) r = g_prev(ep);
    InterlockedExchange(&g_inCrash, 0);
    return r;
}

/* First-chance fatal exceptions: the game may catch these itself and close without an
   "unhandled" crash, so the first few are written to the log too. */
static LONG CALLBACK onFirstChance(EXCEPTION_POINTERS *ep) {
    DWORD c = ep->ExceptionRecord->ExceptionCode;
    if (c != EXCEPTION_ACCESS_VIOLATION && c != EXCEPTION_ILLEGAL_INSTRUCTION && c != EXCEPTION_PRIV_INSTRUCTION &&
        c != EXCEPTION_INT_DIVIDE_BY_ZERO && c != EXCEPTION_IN_PAGE_ERROR &&
        c != 0xC0000374) return EXCEPTION_CONTINUE_SEARCH;
    if (g_inCrash) return EXCEPTION_CONTINUE_SEARCH;
    static volatile DWORD vehTid;
    DWORD me = GetCurrentThreadId();
    if (vehTid == me) return EXCEPTION_CONTINUE_SEARCH;   /* never re-enter on the same thread */
    static DWORD64 seen[24]; static volatile LONG nseen;
    DWORD64 at = (DWORD64)ep->ExceptionRecord->ExceptionAddress;
    for (LONG i = 0; i < nseen && i < 24; i++) if (seen[i] == at) return EXCEPTION_CONTINUE_SEARCH;
    LONG n = InterlockedIncrement(&g_firstChance);
    if (n > 20) return EXCEPTION_CONTINUE_SEARCH;
    if (n <= 24) { seen[n - 1] = at; nseen = n; }
    EnterCriticalSection(&g_cs);
    vehTid = me;
    HANDLE h = openLog(g_log, TRUE);
    if (h != INVALID_HANDLE_VALUE) {
        report(h, ep, "ERROR CAUGHT (the game may handle this itself; if it closed right after, THIS is the crash)");
        CloseHandle(h);
    }
    vehTid = 0;
    LeaveCriticalSection(&g_cs);
    return EXCEPTION_CONTINUE_SEARCH;
}

static DWORD WINAPI keeper(LPVOID p) {
    (void)p; int secs = 0, reattached = 0;
    for (;;) {
        if (secs % 5 == 0) snapMods();
        Sleep(1000); secs++;
        LPTOP_LEVEL_EXCEPTION_FILTER cur = SetUnhandledExceptionFilter(onCrash);
        if (cur != onCrash) { if (cur) g_prev = cur; if (reattached++ < 3) logline("crash filter re-attached (another plugin had replaced it; that plugin's handler still runs after ours)"); }
        if (secs == 60) logline("running fine after 60 s; %d modules loaded", g_nmods);
    }
    return 0;
}

BOOL WINAPI DllMain(HINSTANCE inst, DWORD why, LPVOID r) {
    (void)r;
    if (why == DLL_PROCESS_ATTACH) {
        g_self = inst; g_start = GetTickCount(); InitializeCriticalSection(&g_cs);
        char me[MAX_PATH]; GetModuleFileNameA(inst, me, MAX_PATH);
        char *s = strrchr(me, '\\'); if (s) *s = 0;
        _snprintf(g_dir, sizeof g_dir, "%s\\CrashLogger", me); CreateDirectoryA(g_dir, NULL);
        _snprintf(g_log, sizeof g_log, "%s\\CrashLogger.log", g_dir);
        { char prev[MAX_PATH]; _snprintf(prev, sizeof prev, "%s\\CrashLogger.previous.log", g_dir);
          MoveFileExA(g_log, prev, MOVEFILE_REPLACE_EXISTING); }   /* keep last session's log */
        HANDLE h = openLog(g_log, FALSE); if (h != INVALID_HANDLE_VALUE) CloseHandle(h);  /* new log each session */
        char exe[MAX_PATH]; GetModuleFileNameA(NULL, exe, MAX_PATH);
        BYTE *b = (BYTE *)GetModuleHandleA(NULL); IMAGE_NT_HEADERS *nt = (IMAGE_NT_HEADERS *)(b + ((IMAGE_DOS_HEADER *)b)->e_lfanew);
        logline("CrashLogger 1.2 loaded in %s (game build %08lX)", exe, nt->FileHeader.TimeDateStamp);
        logline("crash reports and dumps go to %s", g_dir);
        g_prev = SetUnhandledExceptionFilter(onCrash);
        AddVectoredExceptionHandler(1, onFirstChance);
        DisableThreadLibraryCalls(inst);
        CloseHandle(CreateThread(NULL, 0, keeper, NULL, 0, NULL));
    } else if (why == DLL_PROCESS_DETACH) {
        if (r && TryEnterCriticalSection(&g_cs)) {   /* never wait at exit */
            HANDLE h = openLog(g_log, TRUE); char ts[32]; stamp(ts, sizeof ts, FALSE);
            if (h != INVALID_HANDLE_VALUE) { out(h, "[%s] game closed normally (no crash)\r\n", ts); CloseHandle(h); }
            LeaveCriticalSection(&g_cs);
        }
    }
    return TRUE;
}
