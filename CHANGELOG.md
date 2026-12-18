# Changelog

## 1.13.0 (2026-12-18)

- All 13 languages of the game: English, French, German, Italian, Spanish (Spain and Mexico), Portuguese (Brazil), Polish, Russian, Korean, Japanese, Traditional and Simplified Chinese.
- By default the mod uses the game's language (Automatic) and follows it when it changes. A language picked in the menu is kept.
- `AVURKeyless.asi` 1.6.0: its Page Down messages come in the same language (`notify.txt`, written by the Lua mod).

## 1.12.0 (2026-12-18)

- `AVURKeyless.asi` 1.5.2: a lower registration price at Moses' garage. Of a price above 5,000 $, only half of the part above 5,000 $ is paid (monster truck: 32,150 -> 18,575 $). Rules in `pricecap.txt` (`scale`, `max`, `dump`), read every second.
- README: what the mod does, and an installation guide in English and Polish.

## 1.11.0 (2026-12-18)

- `AVURKeyless.asi` 1.3.0: at Moses' garage the vehicle you drove in shows no tags, so that a special vehicle such as the monster truck can be registered ("Can't make this your vehicle").
- Cars at dealers are also found by a line of sight probe in front of the player.

## 1.10.0 (2026-12-18)

- `AVURKeyless.asi` 1.2.0: Page Down also works on cars at dealers and shops, which the game shows as "belongs to ..." and the Lua mod can't see. Logs them and writes their numbers to `trace.txt`.
- The Moses log line comes once per visit.

## 1.9.0 (2026-12-18)

- `trace.txt` also holds the car whose door handle you last pulled, anywhere.
- `AVURKeyless.asi` 1.1.0: at Moses' garage, a vehicle too big for the gate script (the monster truck) is given the size of a buffalo6, so that the gate opens. Only for the vehicle the player is in, near the garage.

## 1.8.0 (2026-12-17)

- Takes the tracker off unblocked cars and cars pushed into Moses' garage: he asks for it first, and the monster truck has one.

## 1.7.0 (2026-12-17)

- Back to lock 7 for unblocked cars: with 2 the handle only rattled.
- `AVURKeyless.asi`: unblocked keyless cars become ordinary ones, so that they offer the slim jim and the wires.
- `trace.txt`, near Moses: the car's numbers for ViceHook's `trace find`.

## 1.6.0 (2026-12-17)

- Unblocked cars get the lock an ordinary parked car had (2), not an open one. Page Down has four steps.
- The lock test is gone.

## 1.5.0 (2026-12-17)

- Vehicles the game's scripts don't let you paint can be painted once pushed into Moses' garage, or marked as stolen.
- A second press pushes a long vehicle further in; undo goes back to where it first stood.

## 1.4.0 (2026-12-17)

- Lock test: step through the lock states on one car to find the one with the slim jim and the wires. The mod keeps it.
- The marshall gets that lock too.
- Logs the lock states of cars you walk past.

## 1.3.0 (2026-12-17)

- Unblocked cars are set to be hotwired, with no key cloner.
- Page Down at the wheel starts the engine, for a car that still asks for a cloner.
- `parts.txt`: the parts of the cars you tried, for bug reports.

## 1.2.0 (2026-12-17)

- Unblocked cars, and cars pushed into Moses' garage, count as stolen, so that he can register them.
- "Mark my vehicle as stolen" in the menu.

## 1.1.0 (2026-12-17)

- Finds cars the game's nearest-vehicle search skips, such as the track cars: by the door handle you pull.
- Page Down has three steps: unblock, open the door, sit in it.
- Keeps the new lock state when the game puts its own back, and logs more about a car that refuses.

## 1.0.0 (2026-12-17)

First version: unlock for cars that cannot be stolen, and the push into Moses' garage.
