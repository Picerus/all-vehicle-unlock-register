// AVURKeyless.asi 1.3.0: the parts of All Vehicle Unlock & Register that Lua can't do.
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
// Its register menu then asks _DOES_VEHICLE_HAVE_ANY_TAG about it a dozen times: the marshall has the tags it looks for
// ("Can't make this your vehicle"), the buffalo6 none. For that one vehicle, while the player is at the garage, both
// tag natives answer false. The vehicle is the last one the player drove there: in the menu the player is out of it.
//
// 3. Cars at dealers and shops. The game doesn't let the player pull their handle, and GET_CLOSEST_VEHICLE skips them,
// so the Lua mod can't find them. The game shows them as the player's interaction target ("belongs to ...") instead,
// a native that writes through a pointer, which Lua can't call. When the game doesn't show it so either (seen
// 2026-12-18 at Vice Auto Customs), a line of sight probe in front of the player finds it. On Page Down the plugin takes the steps the Lua mod
// takes: 1 a lock to break, 2 the door open, 3 the player in the seat. It also logs the car and writes its numbers to
// trace.txt, for ViceHook's "trace find".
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
constexpr uintptr_t kAnyTagRva = 0x4A80E20, kAllTagsRva = 0x4A80DB0;   // build 1.0.2.1 (VISE)
volatile uint64_t g_model;   // the model to make smaller, 0 for none: set by scriptMain, read by the hooks
volatile uint64_t g_carA, g_carB;   // the vehicle whose tags are hidden: the two cells of its entity, 0 for none
volatile LONG g_faked, g_untagged;
Handler g_anyTag, g_allTags;

bool isMosesCar(NativeContext* c) {
    return g_carB && c->argc >= 2 && c->args[0] == g_carA && c->args[1] == g_carB;
}
void anyTagHook(NativeContext* c) {
    if (!isMosesCar(c)) return g_anyTag(c);
    c->ret[0] = 0;
    InterlockedIncrement(&g_untagged);
}
void allTagsHook(NativeContext* c) {
    if (!isMosesCar(c)) return g_allTags(c);
    c->ret[0] = 0;
}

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

// Cars at dealers
volatile LONG g_pageDown;
Vehicle g_focus;          // the vehicle the game shows as the interaction target, script thread only
ULONGLONG g_focusAt;      // when it last was
Vehicle g_stepCar;
int g_step;
ULONGLONG g_stepAt;

void onKey(DWORD key, WORD, BYTE, BOOL, BOOL, BOOL wasDownBefore, BOOL isUpNow) {
    if (key == VK_NEXT && !isUpNow && !wasDownBefore) InterlockedExchange(&g_pageDown, 1);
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

std::wstring modFile(const wchar_t* name);

void writeText(const wchar_t* name, const char* text) {
    if (FILE* f = _wfopen(modFile(name).c_str(), L"w")) {
        fputs(text, f);
        fclose(f);
    }
}

Vehicle interactionTarget() {
    Entity e{};
    if (!PLAYER::GET_PLAYER_INTERACTION_TARGET_ENTITY(PLAYER::GET_PLAYER_INDEX(), reinterpret_cast<Any>(&e), FALSE, FALSE))
        return Entity{};
    return e.valid() && ENTITY::DOES_ENTITY_EXIST(e) && ENTITY::IS_ENTITY_A_VEHICLE(e) ? e : Entity{};
}

// A vehicle the Lua mod finds itself: it handles those.
bool luaSees(const Ped& me) {
    Vector3 at = ENTITY::GET_ENTITY_COORDS(me, TRUE);
    for (int flags : {70, 127, 0, 1023, 16383, 32767, 65535, 0x7FFFFFFF})
        if (VEHICLE::GET_CLOSEST_VEHICLE(at, 8.0f, 0, flags).valid()) return true;
    return false;
}

// The vehicle in front of the player, by line of sight.
Vehicle probeAhead(const Ped& me) {
    for (float side : {0.0f, -0.8f, 0.8f}) {
        Vector3 from = ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me, Vector3{side * 0.3f, 0.2f, 0.3f});
        Vector3 to = ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me, Vector3{side, 3.5f, 0.0f});
        int h = SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE(from, to, -1, me, 7);
        BOOL hit = FALSE;
        Vector3 end{}, normal{};
        Entity e{};
        SHAPETEST::GET_SHAPE_TEST_RESULT(h, reinterpret_cast<Any>(&hit), reinterpret_cast<Any>(&end),
                                         reinterpret_cast<Any>(&normal), reinterpret_cast<Any>(&e), FALSE);
        if (hit && e.valid() && ENTITY::DOES_ENTITY_EXIST(e) && ENTITY::IS_ENTITY_A_VEHICLE(e)) return e;
    }
    return Entity{};
}

void describeFocus(const Vehicle& v) {
    const uint64_t model = vh::invoke<uint64_t>(0x6DEF2C9A2589560Cull, v);
    const uint32_t item = vh::invoke<uint32_t>(0xDE8970004F3DF5DEull, v);   // _GET_CURRENT_VEHICLE_ITEM
    log("AVURKeyless: target car 0x%016llX: lock %d, script-owned %d, keyless %d", static_cast<unsigned long long>(model),
        VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS(v), ENTITY::IS_ENTITY_A_MISSION_ENTITY(v) ? 1 : 0,
        vh::invoke<bool>(kIsKeyless, v) ? 1 : 0);
    char b[80];
    snprintf(b, sizeof(b), "0x%08X 0x%08X 0x%08X\n", static_cast<uint32_t>(v.b), static_cast<uint32_t>(model), item);
    writeText(L"trace.txt", b);
}

// Page Down at a car the Lua mod can't see.
void stepOn(const Vehicle& v) {
    Ped me = PLAYER::PLAYER_PED_ID();
    const ULONGLONG now = GetTickCount64();
    g_step = g_stepCar == v && now - g_stepAt < 30000 ? g_step + 1 : 1;
    g_stepCar = v, g_stepAt = now;
    const int was = VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS(v);
    VEHICLE::_0x88EA2F09E464074E(v, me, FALSE);   // not locked for the player
    VEHICLE::SET_DONT_ALLOW_PLAYER_TO_ENTER_VEHICLE_IF_LOCKED_FOR_PLAYER(v, FALSE);
    VEHICLE::SET_VEHICLE_UNDRIVEABLE(v, FALSE);
    if (g_step == 1) {
        VEHICLE::SET_VEHICLE_DOORS_LOCKED(v, 7);
        showNotification("1/3 Unblocked. Pull the handle and break in. If it refuses, press again");
    } else {
        VEHICLE::SET_VEHICLE_DOORS_LOCKED(v, 1);
        if (g_step == 2) {
            showNotification("2/3 Door open, get in. If it refuses, press again");
        } else {
            PED::SET_PED_INTO_VEHICLE(me, v, -1);
            showNotification("3/3 You're in");
            g_step = 0;
        }
    }
    log("AVURKeyless: target car step %d: lock %d -> %d", g_step ? g_step : 3, was, VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS(v));
}

std::wstring modFile(const wchar_t* name) {
    wchar_t p[MAX_PATH] = L"";
    GetModuleFileNameW(g_module, p, MAX_PATH);
    std::wstring s = p;
    return s.substr(0, s.find_last_of(L"\\/") + 1) + L"scripts\\all-vehicle-unlock-register\\" + name;
}
std::wstring requestFile() { return modFile(L"keyless.txt"); }

bool hookAt(uint8_t* target, void* detour, Handler* orig) {
    if (!isCode(target) || target[0] == 0xE9 || target[0] == 0xFF) return false;   // gone, or hooked by someone else
    return MH_CreateHook(target, detour, reinterpret_cast<void**>(orig)) == MH_OK && MH_EnableHook(target) == MH_OK;
}

bool hookMoses(uint8_t* base) {
    if (MH_Initialize() != MH_OK) return false;
    bool dims = hookAt(base + kDimsRva, reinterpret_cast<void*>(&dimsHook), &g_dims);
    bool tags = hookAt(base + kAnyTagRva, reinterpret_cast<void*>(&anyTagHook), &g_anyTag) &&
                hookAt(base + kAllTagsRva, reinterpret_cast<void*>(&allTagsHook), &g_allTags);
    if (!tags) log("AVURKeyless: the tag natives can't be hooked");
    return dims || tags;
}

// The vehicle the player drove to Moses' garage, kept while the player is there.
Vehicle g_mosesCar;
void watchMoses() {
    Ped me = PLAYER::PLAYER_PED_ID();
    Vector3 at = me.valid() ? ENTITY::GET_ENTITY_COORDS(me, TRUE) : Vector3{};
    float dx = at.x - kMosesX, dy = at.y - kMosesY;
    const bool there = me.valid() && dx * dx + dy * dy <= kMosesReach * kMosesReach;
    Vehicle v = there ? PED::GET_VEHICLE_PED_IS_USING(me, FALSE) : Entity{};
    if (v.valid()) g_mosesCar = v;
    if (!there || (g_mosesCar.valid() && !ENTITY::DOES_ENTITY_EXIST(g_mosesCar))) g_mosesCar = Entity{};
    g_carA = g_mosesCar.a, g_carB = g_mosesCar.b;
    g_model = g_mosesCar.valid() ? vh::invoke<uint64_t>(0x6DEF2C9A2589560Cull, g_mosesCar) : 0;   // the whole 64-bit key
}

void scriptMain() {
    uint8_t* base = static_cast<uint8_t*>(getGameBase());
    bool ok = base && getGameVersion() == kBuild && nativeExists(kIsKeyless) && nativeExists(kIsKeyLocked);
    for (uintptr_t f : {kLockFn, kUnlockFn, kLookup, kPowertrain}) ok = ok && isCode(base + f);
    const std::wstring path = requestFile();
    FILETIME last{};
    WIN32_FILE_ATTRIBUTE_DATA d;
    if (GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &d)) last = d.ftLastWriteTime;  // an earlier run's
    const bool moses = ok && hookMoses(base);
    log(ok ? "AVURKeyless 1.3.0 ready, Moses' garage %s" : "AVURKeyless 1.3.0: not the game build it knows: off%s",
        ok ? (moses ? "on" : "off (GET_MODEL_DIMENSIONS can't be hooked)") : "");
    LONG faked = 0;
    uint64_t told = 0;
    LONG untagged = 0;
    bool focusOn = false;
    ULONGLONG nextProbe = 0;
    for (;;) {
        WAIT(50);
        if (moses) {
            watchMoses();
            if (!g_model) told = 0;
            if (g_untagged != untagged) {
                if (untagged == 0) log("AVURKeyless: Moses' garage: tags of vehicle 0x%016llX hidden", static_cast<unsigned long long>(g_model));
                untagged = g_untagged;
            }
            if (g_faked != faked && g_model != told) {
                told = g_model;
                log("AVURKeyless: Moses' garage: vehicle 0x%016llX given a smaller size", static_cast<unsigned long long>(g_model));
            }
            faked = g_faked;
        }
        if (ok) {
            Ped me = PLAYER::PLAYER_PED_ID();
            const bool seated = me.valid() && PED::IS_PED_SITTING_IN_ANY_VEHICLE(me);
            Vehicle v = seated ? Entity{} : interactionTarget();
            const ULONGLONG now = GetTickCount64();
            if (!seated && !v.valid() && now >= nextProbe) {
                nextProbe = now + 250;
                if (!luaSees(me)) v = probeAhead(me);
            }
            if (v.valid()) {
                if (v != g_focus) describeFocus(v);
                g_focus = v, g_focusAt = now;
            }
            const bool on = g_focus.valid() && now - g_focusAt < 3000 && ENTITY::DOES_ENTITY_EXIST(g_focus);
            if (on != focusOn) {   // tells the Lua mod not to answer Page Down with "no vehicle"
                focusOn = on;
                writeText(L"focus.txt", on ? "1\n" : "0\n");
            }
            if (InterlockedExchange(&g_pageDown, 0) && on && !seated) stepOn(g_focus);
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
        keyboardHandlerRegister(onKey);
    } else if (reason == DLL_PROCESS_DETACH) {
        keyboardHandlerUnregister(onKey);
        scriptUnregister(module);
    }
    return TRUE;
}
