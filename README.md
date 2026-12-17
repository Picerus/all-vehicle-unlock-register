# All Vehicle Unlock & Register

A Lua mod for GTA VI story mode (offline), running on [ViceHook](https://github.com/0x000NULL/vicehook) 0.9.0 or newer.

- **Unlock.** Some cars can't be stolen at all: no break-in, no prompt. The mod turns them into ordinary locked cars. You still break in and hotwire them yourself.
- **Register.** Moses only opens his shutter for some vehicles. The mod pushes any vehicle through it, without the tyre glitch. Respray and register it there as usual.

> Version 1.5.0: the unlock and the engine start work in game (VODKA, ViceHook 0.9.1, 2026-12-17). The push into Moses' garage has not been tried in game yet. Which lock offers the slim jim and the wires is still being tested. Back up your saves first.

## Install

Download this repository (Code > Download ZIP). Copy the two files from its `mod` folder to `scripts\all-vehicle-unlock-register\` in your `mods` folder, next to `ViceMenu.asi`.
Start the game, or use ViceMenu (F4) > Lua mods > Reload Lua mods.

## Use

| Key | What it does |
|---|---|
| Page Down | On foot, next to a car. First press: unblocks it, so you can break in. Second: the door opens. Third: you sit in it. You start the engine yourself. Each press within 30 seconds of the last. |
| Page Up | In a vehicle, stopped in front of Moses' shutter and facing it: pushes it 6 m forward, into the garage. A long vehicle may need a second press. It also allows the vehicle to be painted. |

If the mod says it finds no vehicle, pull the door handle first (F), then press Page Down: the mod remembers that car for 30 seconds.

How a car is locked decides how you break in and how you start it: the slim jim goes with the wires, a smashed window alone goes with the key cloner. To choose the lock unblocked cars get, turn on "Lock test" in the menu and press Page Down next to a car until pulling its handle offers the slim jim. The last lock you tried is kept.

If a car still asks for a cloner, press Page Down at the wheel: the engine starts.

Cars in a lock state that refuses the player are also unblocked by themselves when you walk up to them. Ordinary cars are left alone.
Keys, push distance (3 to 14 m), the automatic unlock and the language (English, Polish) are in ViceMenu > Lua mods.

If the vehicle ends up in the wrong place, use "Undo the last push" and change the distance.

If Moses says the vehicle has no heat, the game doesn't count it as stolen. The mod marks a car as stolen when you first drive it after unblocking it, and when you press Page Up. For any other car use "Mark my vehicle as stolen". Don't use it on a car you have already registered. ViceMenu's never wanted and police ignore options may also keep a car from getting heat.

## Limits

- Registration has to be unlocked in the story, and you still need a free garage space. The game may still refuse some vehicles.
- Some mission cars are locked on purpose. Turn the automatic unlock off if a mission misbehaves.
- Lock states 3 (refuses the player) and 7 (can be broken into) are confirmed in game. The others are GTA V's numbers. `ViceHook.log` gets a line for every change, and `parts.txt` in the mod's folder lists the parts of cars whose handle you pulled: include both in a bug report.

## Po polsku

Mod do trybu fabularnego offline. Wymaga ViceHook 0.9.0 lub nowszego. Przed pierwszym użyciem zrób kopię zapisów.

- **Page Down** (pieszo, obok auta): 1. naciśnięcie odblokowuje auto do włamania, 2. otwiera drzwi, 3. sadza cię w środku. Silnik odpalasz sam, na kable. Jeśli gra dalej chce klonowania klucza, naciśnij Page Down za kierownicą. Jeśli mod nie widzi auta, najpierw złap za klamkę (F).
- **Page Up** (w pojeździe, na postoju przodem do bramy Mosesa): wpycha pojazd 6 m do przodu, do garażu. Potem przemaluj i zarejestruj normalnie.

Jeśli Moses pisze, że pojazd nie ma „heat”, wybierz w menu „Oznacz mój pojazd jako kradziony”. Nie używaj tego na już zarejestrowanym aucie.

Język, klawisze i odległość zmienisz w ViceMenu (F4) > Lua mods.

## Develop

`lua tests/test_main.lua` (Lua 5.4) runs the tests. `tools/package.ps1` makes the zip.

MIT licence. `tools/` comes from ViceHook, see `NOTICE.md`.
