# All Vehicle Unlock & Register

A mod for GTA VI story mode (offline), running on [ViceHook](https://github.com/0x000NULL/vicehook) 0.9.0 or newer. It has two parts:

- **Unlock:** it lets you steal vehicles the game normally won't let you touch.
- **Register:** Moses accepts and registers any vehicle you bring him, for a lower price on expensive cars.

The mod doesn't open cars for you. You still break in (smash the window or use the slim jim) and hotwire the engine with the wires minigame. It only makes those cars possible to steal.

> **Status, version 1.13.0 (2026-12-18).** Tested in game on VODKA with ViceHook 0.9.1 and game build 1.0.2.1:
> - stealing the track cars, the monster truck (Vapid Marshall), the Bandito, an off-roader and cars parked at dealers;
> - driving the monster truck into Moses' garage, and its repair, respray and Register screen;
> - the registration price of the monster truck going from 32,150 to 18,575 $;
> - registering a dealer car.
>
> Not every vehicle in the game has been tried, and the payment at the reduced price hasn't been made yet: the story still capped the account at that point. **Back up your saves first.**

## What it does

### 1. Unlock vehicles the game won't let you steal

Track cars, the monster truck, cars parked at dealerships and showrooms, the Bandito and other "unstealable" vehicles normally give you no prompt at all. The mod turns them into ordinary locked cars:

- **Automatically.** When you walk up to a car in a "refuses the player" lock state, the mod turns it into a car you can break into. Ordinary cars are left alone. You can turn this off in the menu.
- **Page Down, on foot next to a car.** Each press on the same car within 30 seconds goes one step further:
  1. Unblocked: pull the handle and break in.
  2. Door open: get in. Use this if step 1 isn't enough.
  3. You're placed in the driver's seat. Use this only if nothing else works.
- **Page Down at the wheel** starts the engine, for a car that still asks for a key.
- **Cars the game hides from the mod**, such as cars at dealers marked "belongs to…" or script-placed track cars: pull the door handle (F) first, or just look at the car. The mod remembers that car for 30 seconds.
- **Keyless cars** would only offer the key cloner. `AVURKeyless.asi` makes them ordinary cars, so you get the slim jim and the wires minigame.
- When you first drive an unlocked car, it is **marked as stolen** and its **tracker is taken off**, so that Moses takes it.

### 2. Register any vehicle at Moses' garage (Port Gellhorn)

- **The gate opens for any vehicle.** Vehicles that are too big, such as the monster truck, are let in.
- **Page Up**, stopped in front of the shutter and facing it, pushes your vehicle a few metres into the garage. A long vehicle may need a second press. It also allows the vehicle to be resprayed. **Undo the last push** in the menu moves it back.
- **"Can't make this your vehicle"** for special vehicles, such as the monster truck, is gone. Repair, respray and **Register** work as for any car.
- **"The vehicle has no heat"**: use **Make my vehicle ready for Moses** in the menu. It marks the car as stolen and removes its tracker. Don't use it on a car you already registered.
- **Lower registration price for expensive cars.** The price in the game's price list stays as it is up to 5,000 $. Above that, you pay only half of the part above 5,000 $. The game then adds its tax. For example, the monster truck goes from 32,150 to 18,575 $, and a 10,000 $ car costs 7,500 $.

The price change works only at Moses' garage and only on dollar prices. It would also lower any other price there above 5,000 $. Repair and respray normally cost much less, so they keep their prices.

## Installation

Requirements: GTA VI PC (for example VODKA), game build **1.0.2.1**, and [ViceHook](https://github.com/0x000NULL/vicehook) 0.9.0 or newer with ViceMenu installed. Your `mods` folder must already contain `ViceHook.dll` and `ViceMenu.asi`.

1. **Back up your saves.**
2. Download `all-vehicle-unlock-register-1.13.0.zip` from [Releases](https://github.com/Picerus/all-vehicle-unlock-register/releases).
3. Open the zip. It contains a `mods` folder. Extract it into your game folder, the one that already has `mods` (for example `E:\GAMES\Vodka\`), and let it merge. You should end up with:
   ```
   mods\
     AVURKeyless.asi                                  <- beside ViceMenu.asi
     scripts\all-vehicle-unlock-register\
       main.lua
       manifest.ini
       pricecap.txt
       README.md, CHANGELOG.md, LICENSE
   ```
4. Start the game. `AVURKeyless.asi` loads only at game start, so restart the game after every install or update.
5. Check `mods\ViceHook.log`. It should contain `AVURKeyless 1.6.0 ready, Moses' garage on`. In game, ViceMenu (F4) > Lua mods should list **All Vehicle Unlock & Register**.

**Updating:** overwrite the files as above. Your `settings.txt` (language, keys) stays. `pricecap.txt` is overwritten, so copy it aside first if you changed it.

**Uninstalling:** delete `mods\AVURKeyless.asi` and the folder `mods\scripts\all-vehicle-unlock-register`.

**Without `AVURKeyless.asi`**, the Lua part still unblocks refused cars and pushes vehicles into the garage, but:
- keyless cars ask for the key cloner;
- the monster truck can't pass the gate or be registered;
- dealer cars aren't found;
- prices don't change.

On another game build the plugin turns itself off.

## Languages

The mod speaks all 13 languages the game has: English, French, German, Italian, Spanish (Spain), Spanish (Mexico), Portuguese (Brazil), Polish, Russian, Korean, Japanese, Traditional Chinese and Simplified Chinese.

By default the mod uses the game's language, and follows it if you change it in the game's settings. You can pick another one in the mod's menu (Language).

## Settings

ViceMenu (F4) > Lua mods > All Vehicle Unlock & Register:

| Option | Default |
|---|---|
| Language | Automatic: the game's language |
| Unlock unstealable cars by itself | on |
| Push distance (3 to 14 m) | 6 m |
| Key: unlock | Page Down |
| Key: Moses' garage | Page Up |
| Unlock the car next to me, Push my vehicle into Moses' garage, Make my vehicle ready for Moses, Undo the last push | actions |

**Registration price:** edit `mods\scripts\all-vehicle-unlock-register\pricecap.txt`. The game reads it every second, so there's no need to restart. Each line is one rule:

```
scale * 50 5000     # of a price above 5000 $, only the part above 5000 $ is cut to 50 %
max * 10000         # (optional) no price above 10000 $
```

Delete both lines to get the game's own prices back.

## Limits and known issues

- Registration has to be unlocked in the story. The game's limit of registered cars per character (1/1) still applies. The mod doesn't change it yet.
- Some mission cars are locked on purpose. If a mission misbehaves, turn the automatic unlock off.
- Not every vehicle has been tried. If one refuses, attach `mods\ViceHook.log` and `parts.txt` from the mod's folder to a bug report on [Issues](https://github.com/Picerus/all-vehicle-unlock-register/issues).
- The plugin only knows game build 1.0.2.1. On another build it turns itself off.

## Develop

- `lua tests/test_main.lua` (Lua 5.4) runs the tests.
- `sh plugin/build.sh` builds the plugin (`pip install ziglang`).
- `tools/package.ps1` makes the Lua part's zip.

MIT licence. Credits for ViceHook, vi-natives, VISE and MinHook are in `NOTICE.md`.
