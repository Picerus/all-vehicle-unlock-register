-- Offline tests against ViceHook 0.9.1's stand-in game. Run from the repo's root: lua tests/test_main.lua
local fake = dofile("tools/fake-game.lua")
local P, pass = "All Vehicle Unlock & Register", 0
local function check(w, ok) if not ok then error("FAIL " .. w, 2) end pass = pass + 1 print("ok  " .. w) end
local world, n = {}, fake.natives
n["VEHICLE::GET_CLOSEST_VEHICLE"] = function(at, r) for _, v in ipairs(world) do
  if (at.x-v.pos.x)^2 + (at.y-v.pos.y)^2 <= r*r then return v end end end
n["VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS"] = function(v) return v.lock end
n["VEHICLE::SET_VEHICLE_DOORS_LOCKED"] = function(v, s) v.lock = s end
n["VEHICLE::GET_DRIVER_OF_VEHICLE"] = function(v) return fake.player_vehicle == v and fake.player or nil end
n["ENTITY::GET_ENTITY_SPEED"] = function(v) return v.speed or 0.0 end
n["PED::IS_PED_SITTING_IN_ANY_VEHICLE"] = function() return fake.player_vehicle ~= nil end
n["VEHICLE::IS_VEHICLE_STOLEN"] = function(v) return v.stolen == true end
n["VEHICLE::SET_VEHICLE_IS_STOLEN"] = function(v, on) v.stolen = on end
fake.version = "0.9.1"
fake.load("mod")
local v = fake.vehicle(5, {x = 2, y = 0, z = 0}); world[1] = v
for _, s in ipairs({0, 1, 2, 5, 7}) do v.lock = s fake.frame(40) check("lock state " .. s .. " is left alone", v.lock == s) end
for _, s in ipairs({3, 10}) do v.lock = s fake.frame(40) check("state " .. s .. " becomes breakable", v.lock == 7) end
fake.select(P, "Unlock unstealable cars by itself"); v.lock = 10; fake.frame(40); check("automatic off", v.lock == 10)
v.lock = 3; fake.press("PAGEDOWN"); check("first press: breakable, not open", v.lock == 7)
fake.frame(40); check("the game's old state is not put back", v.lock == 7)
v.lock = 3; fake.frame(40); check("a script that locks it again loses", v.lock == 7)
v.lock = 1; fake.frame(40); check("a break-in is left open", v.lock == 1)
fake.press("PAGEDOWN"); check("second press: open", v.lock == 1)
check("not seated by two presses", #fake.called("PED::SET_PED_INTO_VEHICLE") == 0)
fake.models[77] = {name = "marshall", kind = "vehicle"}
local KEYLESS = "_UNNAMED::_0xD7975CEE62DF45D9"
n[KEYLESS] = function(v) return v.keyless == true end
local ES = getmetatable(v); local plain = ES.__tostring
ES.__tostring = function(e) return string.format("entity 7B358E407B9D40AA:%016X", 0x2016B24291D + e.id) end
local mt = fake.vehicle(77, {x = 1, y = 0, z = 0}); mt.lock, mt.keyless = 7, true; world = {mt}
fake.select(P, "Unlock unstealable cars by itself"); fake.frame(40)
check("a keyless marshall: the plugin is asked for an ordinary key", fake.files["keyless.txt"]:find("^7B358E407B9D40AA %x+\n$"))
local asked = #fake.called("VEHICLE::SET_VEHICLE_DOORS_LOCKED"); fake.frame(200)
check("once, also without the plugin", #fake.called("VEHICLE::SET_VEHICLE_DOORS_LOCKED") == asked)
fake.files["keyless.txt"] = nil
local plainCar = fake.vehicle(5, {x = 1, y = 0, z = 0}); plainCar.lock = 3; world = {plainCar}; fake.frame(40)
check("a car with a real key: unblocked, nothing to ask", plainCar.lock == 7 and not fake.files["keyless.txt"])
fake.select(P, "Unlock unstealable cars by itself"); world = {v}
-- a track car: the search doesn't see it, the door handle does
world = {}; local t = fake.vehicle(9, {x = -2, y = 0, z = 0}); t.lock = 10
fake.press("PAGEDOWN"); check("unseen car: told to pull the handle", fake.last_note():find("handle"))
n["PED::GET_VEHICLE_PED_IS_ENTERING"] = function() return t end
fake.frame(1); n["PED::GET_VEHICLE_PED_IS_ENTERING"] = nil
fake.select(P, "Unlock unstealable cars by itself"); fake.frame(40); check("handle pulled: unblocked by itself", t.lock == 7)
for _ = 1, 2 do fake.press("PAGEDOWN") end check("its door opens", t.lock == 1 and fake.player_vehicle == nil)
check("its parts are listed", fake.files["parts.txt"])
fake.press("PAGEDOWN"); check("third press: seated", fake.player_vehicle == t)
check("not stolen before it is driven", not t.stolen)
fake.frame(150); check("an unblocked car counts as stolen once driven", t.stolen)
t.stolen = false; fake.enter(nil); fake.frame(20); fake.enter(t); fake.frame(200)
check("registered since: never marked again", not t.stolen)
local own = fake.vehicle(11); fake.enter(own); fake.frame(200); check("your other cars are not marked", not own.stolen)
fake.select(P, "Make my vehicle ready for Moses"); check("marked from the menu", own.stolen)
fake.enter(nil); fake.select(P, "Unlock unstealable cars by itself"); world = {v}
check("never hotwires for you", #fake.called("VEHICLE::SET_VEHICLE_ENGINE_ON") == 0)
fake.press("PAGEUP"); check("on foot: no push", fake.last_note():find("Drive"))
fake.enter(v); fake.press("PAGEDOWN"); check("in a car: starts the engine, only when asked", #fake.called("VEHICLE::SET_VEHICLE_ENGINE_ON") == 1)
fake.press("PAGEUP"); check("far from Moses: no push", fake.last_note():find("only works") and v.pos.x == 2)
v.pos = {x = -6438, y = 3280, z = 4.5}; v.speed = 9.0; fake.press("PAGEUP"); check("moving: no push", v.pos.x == -6438)
fake.frame(40); check("near Moses: the values to trace", fake.files["trace.txt"]:find("^0x%x+ 0x%x+ 0x%x+\n$"))
v.parts = {1, 0x3A402C7E}; n["_UNNAMED::_0x5F92584040AFFA8B"] = function(e, slot) if slot == -1940454878 and e.parts[2] then return 0x3A402C7E - 0 end return 0 end
v.stolen = false; v.speed = 0.0; v.heading = math.pi / 2; fake.press("PAGEUP")
check("pushed 6 m the way it faces", math.abs(v.pos.x + 6444) < 0.01 and math.abs(v.pos.y - 3280) < 0.01)
check("the tracker is taken off", #v.parts == 1 and v.parts[1] == 1)
check("marked for Moses", v.stolen)
local paint = fake.called("_UNNAMED::_0x83EC5DAEB55542D8"); check("may be painted", paint[#paint].args[2] == true)
check("rolls in slowly", fake.called("VEHICLE::SET_VEHICLE_FORWARD_SPEED")[1].args[2] == 1.5)
fake.press("PAGEUP"); check("a big one: pushed further by a second press", math.abs(v.pos.x + 6450) < 0.01)
fake.select(P, "Undo the last push"); check("undo, back to the start", v.pos.x == -6438)
fake.select(P, "Push distance"); fake.press("PAGEUP"); check("distance setting", math.abs(v.pos.x + 6445) < 0.01)
check("English while the game is in English", fake.item(P, "Unlock the car next to me") and fake.files["notify.txt"]:find("^1/3 Unblocked"))
n["LOCALIZATION::GET_CURRENT_LANGUAGE"] = function() return 2 end
fake.frame(400); check("follows the game: German", fake.item(P, "Fahrzeug neben mir entsperren") and fake.files["notify.txt"]:find("^1/3 Entsperrt"))
n["LOCALIZATION::GET_CURRENT_LANGUAGE"] = function() return 10 end
fake.reload(); check("starts in the game's language: Japanese", fake.item(P, "隣の車両のロックを解除"))
n["LOCALIZATION::GET_CURRENT_LANGUAGE"] = nil
for _ = 1, 8 do fake.select(P, fake.page(P).items[#fake.page(P).items].label) end
check("Polish menu, chosen by hand", fake.item(P, "Odblokuj auto obok mnie") and fake.files["settings.txt"]:find("lang=pl"))
fake.reload(); check("settings kept", fake.item(P, "Samo odblokowuj auta nie do ukradzenia").on == false)
fake.select(P, "Klawisz: garaż Mosesa"); check("same key: said so, unlock still works", fake.last_note():find("takie same"))
print("PASS " .. pass)
