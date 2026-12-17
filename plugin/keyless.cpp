// AVURKeyless.asi: the part of All Vehicle Unlock & Register that Lua can't do.
//
// Whether a car is keyless is bit 19 of its powertrain component's flags. There is a native that reads the bit and none
// that writes it. The Lua mod names the cars it unblocked in keyless.txt ("<a> <b>" per line, the two cells of the
// entity in hex); this plugin clears the bit on them, so that they offer the slim jim and the wires.
//
// Nothing is written unless everything fits: the game build is the known one, and the flags found agree with what the
// game's own two natives say about that car. Afterwards the native is asked again.
#include <windows.h>

#include <cstdio>
#include <cstring>
#include <string>

#include "sdk/main.h"
#include "sdk/nativecaller.h"

namespace {

constexpr uint32_t kBuild = 1794606036;  // Xbox Series 1.0.2.1
// Its addresses, as ViceHook's src/vehparts.cpp (MIT) and VISE's component notes give them.
constexpr uintptr_t kLock = 0xAAD44E0, kLockFn = 0x4B40, kUnlockFn = 0x4D9DAB0;
constexpr uintptr_t kLookup = 0xD35050;        // (const Entity*) -> the vehicle object
constexpr uintptr_t kPowertrain = 0x50572A0;   // (component id) -> the powertrain component
constexpr uint32_t kObjectId = 0x9C, kFlags = 0x10;
constexpr uint32_t kKeylessBit = 1u << 19, kKeyLocked = (1u << 12) | (1u << 13);
constexpr uint64_t kIsKeyless = 0xD7975CEE62DF45D9ull, kIsKeyLocked = 0x4ED3FB8C7EAA94AFull;

using LockFn = void (*)(void*);
using LookupFn = uint8_t* (*)(const Entity*);
using CompFn = uint8_t* (*)(uint32_t);

HMODULE g_module;

template <class... A>
void log(const char* fmt, A... a) {
    char b[300];
    snprintf(b, sizeof(b), fmt, a...);
    logLine(b);
}

bool readMem(const void* at, void* out, size_t n) {
    SIZE_T got = 0;
    return ReadProcessMemory(GetCurrentProcess(), at, out, n, &got) && got == n;
}

// A function starts here: inside the game's code, in memory that runs.
bool isCode(const uint8_t* p) {
    MEMORY_BASIC_INFORMATION m;
    return VirtualQuery(p, &m, sizeof(m)) && m.State == MEM_COMMIT &&
           (m.Protect & (PAGE_EXECUTE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY));
}

uint8_t* powertrainOf(uint8_t* base, const Entity& v) {
    reinterpret_cast<LockFn>(base + kLockFn)(base + kLock);
    uint8_t* comp = nullptr;
    uint8_t* obj = reinterpret_cast<LookupFn>(base + kLookup)(&v);
    uint32_t id = 0;
    if (obj && readMem(obj + kObjectId, &id, sizeof(id))) comp = reinterpret_cast<CompFn>(base + kPowertrain)(id);
    reinterpret_cast<LockFn>(base + kUnlockFn)(base + kLock);
    return comp;
}

void makeOrdinary(uint8_t* base, const Entity& v) {
    if (!vh::invoke<bool>(kIsKeyless, v)) return log("AVURKeyless: the car is not keyless: nothing to do");
    uint8_t* comp = powertrainOf(base, v);
    uint32_t flags = 0;
    if (!comp || !readMem(comp + kFlags, &flags, sizeof(flags))) return log("AVURKeyless: no powertrain found: left alone");
    const bool locked = vh::invoke<bool>(kIsKeyLocked, v);
    if (!(flags & kKeylessBit) || ((flags & kKeyLocked) != 0) != locked)
        return log("AVURKeyless: flags 0x%08X don't agree with the game's natives: left alone", flags);
    InterlockedAnd(reinterpret_cast<volatile LONG*>(comp + kFlags), static_cast<LONG>(~kKeylessBit));
    const bool still = vh::invoke<bool>(kIsKeyless, v);
    log("AVURKeyless: %s (flags were 0x%08X)", still ? "the game still says keyless" : "keyless -> ordinary", flags);
}

std::wstring requestFile() {
    wchar_t p[MAX_PATH] = L"";
    GetModuleFileNameW(g_module, p, MAX_PATH);
    std::wstring s = p;
    return s.substr(0, s.find_last_of(L"\\/") + 1) + L"scripts\\all-vehicle-unlock-register\\keyless.txt";
}

void scriptMain() {
    uint8_t* base = static_cast<uint8_t*>(getGameBase());
    bool ok = base && getGameVersion() == kBuild && nativeExists(kIsKeyless) && nativeExists(kIsKeyLocked);
    for (uintptr_t f : {kLockFn, kUnlockFn, kLookup, kPowertrain}) ok = ok && isCode(base + f);
    const std::wstring path = requestFile();
    FILETIME last{};
    WIN32_FILE_ATTRIBUTE_DATA d;
    if (GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &d)) last = d.ftLastWriteTime;  // an earlier run's
    log(ok ? "AVURKeyless 1.0.0 ready" : "AVURKeyless 1.0.0: not the game build it knows: off");
    for (;;) {
        WAIT(50);
        if (!ok || !GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &d)) continue;
        if (CompareFileTime(&d.ftLastWriteTime, &last) == 0) continue;
        FILE* f = _wfopen(path.c_str(), L"r");
        if (!f) continue;  // being written: next time
        last = d.ftLastWriteTime;
        Entity v;
        if (fscanf(f, "%llx %llx", reinterpret_cast<unsigned long long*>(&v.a), reinterpret_cast<unsigned long long*>(&v.b)) != 2) v = Entity{};
        fclose(f);
        if (v.valid()) makeOrdinary(base, v);
    }
}

}  // namespace

extern "C" BOOL WINAPI DllMain(HINSTANCE module, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        g_module = module;
        scriptRegister(module, scriptMain);
    } else if (reason == DLL_PROCESS_DETACH) {
        scriptUnregister(module);
    }
    return TRUE;
}
