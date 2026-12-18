// AVURKeyless.asi 1.1.0: the parts of All Vehicle Unlock & Register that Lua can't do.
//
// 1. Keyless cars.
// Whether a car is keyless is bit 19 of its powertrain component's flags. There is a native that reads the bit and none
// that writes it. The Lua mod names the cars it unblocked in keyless.txt ("<a> <b>" per line, the two cells of the
// entity in hex); this plugin clears the bit on them, so that they offer the slim jim and the wires.
//
// Nothing is written unless everything fits: the game build is the known one, and the flags found agree with what the
// game's own two natives say about that car. Afterwards the native is asked again.
//
// 2. Moses' garage. Its gate script asks GET_MODEL_DIMENSIONS for the player's vehicle and gives up on one too big
// (traced 2026-12-18: the marshall stops there, the buffalo6 goes on). Near the garage, for the model of the vehicle
// the player is in, the hook gives the buffalo6's box in place of a larger one. Everything else gets the real answer.
#include <windows.h>

#include <cstdio>
#include <cstring>
#include <string>

#include "minhook/include/MinHook.h"
#include "sdk/natives.h"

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

// Moses' garage
constexpr uintptr_t kDimsRva = 0x3E867B0;                   // GET_MODEL_DIMENSIONS's handler, build 1.0.2.1 (VISE)
constexpr uint64_t kBuffalo6 = 0x006FB8715D528CAEull;       // a model the gate lets in (traced)
constexpr float kMosesX = -6444.6f, kMosesY = 3276.8f, kMosesReach = 45.0f;
struct NativeContext { uint64_t* args; uint64_t* ret; int32_t argc; int32_t retc; };   // ViceHook's src/core.h
using Handler = void (*)(NativeContext*);
Handler g_dims;
volatile uint64_t g_model;   // the model to make smaller, 0 for none: set by scriptMain, read by the hook
volatile LONG g_faked;

void dimsHook(NativeContext* c) {
    const uint64_t want = g_model;
    if (!want || c->argc < 3 || c->args[0] != want || !c->args[1] || !c->args[2]) return g_dims(c);
    float* lo = reinterpret_cast<float*>(c->args[1]);
    float* hi = reinterpret_cast<float*>(c->args[2]);
    g_dims(c);
    float real[6] = {lo[0], lo[1], lo[2], hi[0], hi[1], hi[2]};
    c->args[0] = kBuffalo6;
    g_dims(c);
    c->args[0] = want;
    bool bigger = false;
    for (int i = 0; i < 3; i++) bigger = bigger || real[3 + i] - real[i] > hi[i] - lo[i] + 0.01f;
    if (!bigger) {
        for (int i = 0; i < 3; i++) lo[i] = real[i], hi[i] = real[3 + i];
        return;
    }
    InterlockedIncrement(&g_faked);   // the buffalo6's box stays in place
}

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

bool hookDims(uint8_t* base) {
    uint8_t* target = base + kDimsRva;
    if (!isCode(target) || target[0] == 0xE9 || target[0] == 0xFF) return false;   // gone, or hooked by someone else
    if (MH_Initialize() != MH_OK) return false;
    return MH_CreateHook(target, reinterpret_cast<void*>(&dimsHook), reinterpret_cast<void**>(&g_dims)) == MH_OK &&
           MH_EnableHook(target) == MH_OK;
}

// The model of the vehicle the player is in, when it is near Moses' garage; else 0.
uint64_t modelAtMoses() {
    Ped me = PLAYER::PLAYER_PED_ID();
    if (!me.valid()) return 0;
    Vehicle v = PED::GET_VEHICLE_PED_IS_USING(me, FALSE);
    if (!v.valid()) return 0;
    Vector3 at = ENTITY::GET_ENTITY_COORDS(v, TRUE);
    float dx = at.x - kMosesX, dy = at.y - kMosesY;
    if (dx * dx + dy * dy > kMosesReach * kMosesReach) return 0;
    return vh::invoke<uint64_t>(0x6DEF2C9A2589560Cull, v);   // GET_ENTITY_MODEL: the whole 64-bit key
}

void scriptMain() {
    uint8_t* base = static_cast<uint8_t*>(getGameBase());
    bool ok = base && getGameVersion() == kBuild && nativeExists(kIsKeyless) && nativeExists(kIsKeyLocked);
    for (uintptr_t f : {kLockFn, kUnlockFn, kLookup, kPowertrain}) ok = ok && isCode(base + f);
    const std::wstring path = requestFile();
    FILETIME last{};
    WIN32_FILE_ATTRIBUTE_DATA d;
    if (GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &d)) last = d.ftLastWriteTime;  // an earlier run's
    const bool moses = ok && hookDims(base);
    log(ok ? "AVURKeyless 1.1.0 ready, Moses' garage %s" : "AVURKeyless 1.1.0: not the game build it knows: off%s",
        ok ? (moses ? "on" : "off (GET_MODEL_DIMENSIONS can't be hooked)") : "");
    LONG faked = 0;
    for (;;) {
        WAIT(50);
        if (moses) {
            g_model = modelAtMoses();
            if (g_faked != faked) {
                faked = g_faked;
                log("AVURKeyless: Moses' garage: vehicle 0x%016llX given a smaller size", static_cast<unsigned long long>(g_model));
            }
        }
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
