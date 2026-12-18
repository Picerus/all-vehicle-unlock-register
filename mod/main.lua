-- All Vehicle Unlock & Register 1.10.0, a Lua mod for ViceMenu (ViceHook 0.9.0 or newer). Offline story mode only.
--
-- Unlock:   cars the game refuses to let you steal become ordinary locked cars. Breaking in and hotwiring stay yours.
-- Register: gets any vehicle through the shutter of Moses' garage, where the game's own respray and registration
--           take over. Nothing is registered by the mod itself.

local FILE = "settings.txt"
local CHECK_EVERY = 250                       -- ms between looks at the car next to you
local AUTO_REACH, KEY_REACH = 4.0, 8.0        -- m
local NEXT_PRESS = 30000                      -- ms: another press on the same car goes one step further
local TOUCH = 30000                           -- ms: how long the car whose handle you pulled is remembered
local HOLD = 60000                            -- ms: the new lock state is kept, if the game puts its own back
local MOSES = {x = -6444.6, y = 3276.8, z = 4.5}   -- between the Moses marker and Watkins Auto Parts (build 1.0.2.1)
local MOSES_REACH = 45                        -- m
local ROLL = 1.5                              -- m/s: the garage wants a car that rolls in slowly

-- Lock states, as GTA V numbers them. 3 and 7 are confirmed in GTA VI (2026-12-17), the others are not, so every
-- change is logged with the state before it.
-- Seen in game (2026-12-17): 7 can be broken into; with 2 the player only pulls the handle; 9 opens like an unlocked
-- car. How a car in 7 is broken into and started depends on whether it is keyless: AVURKeyless.asi turns that off.
local OPEN, BREAKABLE = 1, 7
local ALSO = {marshall = true}                -- not refused, but keyless: meant to be picked too
local REFUSES = {[3] = true, [10] = true}     -- locked for the player; cannot be entered

-- ---- settings ----------------------------------------------------------------------------------------------

local LANGS = {"English", "Polski"}
local KEYS = {"PAGEUP", "PAGEDOWN", "DELETE", "F11", "F12", "NUMPAD7", "NUMPAD9"}
local cfg = {lang = 1, auto = true, push = 6, unlock_key = "PAGEDOWN", moses_key = "PAGEUP"}

local function indexOf(list, v) for i, x in ipairs(list) do if x == v then return i end end end
for line in (vh.read_file(FILE) or ""):gmatch("[^\r\n]+") do
  local k, v = line:match("^([%w_]+)=(.-)%s*$")
  if k == "lang" then cfg.lang = v == "pl" and 2 or 1
  elseif k == "auto" then cfg.auto = v == "1"
  elseif k == "push" then
    local n = math.tointeger(tonumber(v))
    if n and n >= 3 and n <= 14 then cfg.push = n end
  elseif (k == "unlock_key" or k == "moses_key") and indexOf(KEYS, v) then cfg[k] = v end
end
local function save()
  vh.write_file(FILE, string.format("lang=%s\nauto=%d\npush=%d\nunlock_key=%s\nmoses_key=%s\n",
    cfg.lang == 2 and "pl" or "en", cfg.auto and 1 or 0, cfg.push, cfg.unlock_key, cfg.moses_key))
end

local TEXT = {
  unlock = {"Unlock the car next to me", "Odblokuj auto obok mnie"},
  push = {"Push my vehicle into Moses' garage", "Wepchnij mój pojazd do garażu Mosesa"},
  mark = {"Make my vehicle ready for Moses", "Przygotuj mój pojazd dla Mosesa"},
  marked = {"Stolen, with no tracker: ready for Moses", "Kradziony i bez nadajnika: gotowy dla Mosesa"},
  undo = {"Undo the last push", "Cofnij ostatnie wepchnięcie"},
  auto = {"Unlock unstealable cars by itself", "Samo odblokowuj auta nie do ukradzenia"},
  dist = {"Push distance", "Odległość wepchnięcia"},
  ukey = {"Key: unlock", "Klawisz: odblokuj"},
  mkey = {"Key: Moses' garage", "Klawisz: garaż Mosesa"},
  lang = {"Language", "Język"},
  onfoot = {"Get out first", "Najpierw wysiądź"},
  nocar = {"No vehicle found. Pull its door handle first, then press again",
    "Nie widzę pojazdu. Najpierw złap za klamkę, potem naciśnij jeszcze raz"},
  breakable = {"1/3 Unblocked. Pull the handle and break in. If it refuses, press again",
    "1/3 Odblokowane. Złap za klamkę i włam się. Jeśli nie puszcza, naciśnij jeszcze raz"},
  open = {"2/3 Door open, get in. If it refuses, press again", "2/3 Drzwi otwarte, wsiadaj. Jeśli nie puszcza, naciśnij jeszcze raz"},
  seated = {"3/3 You're in", "3/3 Siedzisz w środku"},
  engine = {"Engine started without a key", "Silnik odpalony bez klucza"},
  taken = {"Someone is at the wheel", "Ktoś siedzi za kierownicą"},
  getin = {"Drive the vehicle first", "Najpierw siądź za kierownicą"},
  far = {"This only works at Moses' garage in Port Gellhorn", "To działa tylko pod garażem Mosesa w Port Gellhorn"},
  slow = {"Stop in front of the shutter, facing it", "Zatrzymaj się przodem do bramy"},
  pushed = {"Pushed %d m. Not inside yet? Press again", "Wepchnięto o %d m. Jeszcze nie w środku? Naciśnij ponownie"},
  noundo = {"Nothing to undo", "Nie ma czego cofać"},
  samekey = {"Both keys are the same: the Moses key is off", "Oba klawisze są takie same: klawisz Mosesa nie działa"},
}
local function T(k) return TEXT[k][cfg.lang] end

-- ---- the game ----------------------------------------------------------------------------------------------

local N = vh.native
-- Natives ViceHook 0.9.1 has no names for. What they do: the GTA VI notes of ragetools/vi-natives and letilav0/VISE.
local LOCKED_FOR_PED = "VEHICLE::_0x88EA2F09E464074E"
local NEEDS_HOTWIRE = "VEHICLE::_0xE0EF4FFB6A7C23C7"    -- powertrain flag 13
local FORCE_LOCKED = "VEHICLE::_0xEF7185CF3B34C7C6"     -- powertrain flag 12: refuses even the owner
local IS_KEY_LOCKED = "TASK::_0x4ED3FB8C7EAA94AF"       -- flag 12 or 13
local CURRENT_ITEM = "_UNNAMED::_0xDE8970004F3DF5DE"    -- the car's key in the item catalogue
local ITEM_IN_SLOT = "_UNNAMED::_0x5F92584040AFFA8B"     -- (car, slot): the part in it, 0 for none
local TRACKER = 0x8C570222 - 0x100000000                -- the slot of a car's tracker, as the signed int scripts pass
local CAN_RESPRAY = "_UNNAMED::_0x83EC5DAEB55542D8"                          -- SET_CAN_RESPRAY_VEHICLE: scripts turn it off for some cars
local KEYLESS = "_UNNAMED::_0xD7975CEE62DF45D9"
local function me() return N("PLAYER::PLAYER_PED_ID") end
local function using(p) return N("PED::GET_VEHICLE_PED_IS_USING", p, false) end
local function coords(e) return N("ENTITY::GET_ENTITY_COORDS", e, true) end
local function sitting(p) return N("PED::IS_PED_SITTING_IN_ANY_VEHICLE", p) end
local function exists(e) return e ~= nil and N("ENTITY::DOES_ENTITY_EXIST", e) end
local function near(p, v, reach)   -- V: an entity or a place
  local a, b = coords(p), type(v) == "table" and v.x and v or coords(v)
  return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2 <= reach * reach
end

-- GET_CLOSEST_VEHICLE skips some vehicles the game's scripts placed (seen with the track cars, 2026-12-17). So the
-- first choice is always the car whose handle the player pulls: the game names that one itself.
local touched, touchedAt
local function watchHandle(p, now)
  local v = N("PED::GET_VEHICLE_PED_IS_ENTERING", p, false) or N("PED::GET_VEHICLE_PED_IS_ENTERING", p, true) or using(p)
  if not v then return end
  local new = touched ~= v
  touched, touchedAt = v, now
  return new
end
local FLAGS = {70, 127, 0, 1023, 16383, 32767, 65535, 0x7FFFFFFF}
local function closest(p, reach, flags)
  if touched and vh.ticks() - touchedAt < TOUCH and exists(touched) and near(p, touched, reach + 2) then
    return touched, "handle"
  end
  local at = coords(p)
  for i = 1, flags or #FLAGS do
    local v = N("VEHICLE::GET_CLOSEST_VEHICLE", at, reach, 0, FLAGS[i])
    if v then return v, "flags " .. FLAGS[i] end
  end
end
local function nameOf(v) return vh.model_name(vh.model_key(v)) or "unknown model" end

-- The player's own lock on a car, apart from its lock state.
local function allowPlayer(v)
  N(LOCKED_FOR_PED, v, me(), false)
  N("VEHICLE::SET_DONT_ALLOW_PLAYER_TO_ENTER_VEHICLE_IF_LOCKED_FOR_PLAYER", v, false)
end

-- The flags an earlier lock state left behind, cleared: the next SET_VEHICLE_DOORS_LOCKED sets what its state needs.
local function cleanFlags(v)
  N(FORCE_LOCKED, v, false)
  N(NEEDS_HOTWIRE, v, false)
end

-- Asks AVURKeyless.asi to make a keyless car an ordinary one: it reads the entity's two cells from the file.
local function ordinaryKey(v)
  if not N(KEYLESS, v) then return end
  local a, b = tostring(v):match("(%x+):(%x+)")
  if a then vh.write_file("keyless.txt", a .. " " .. b .. "\n") end
end

local freed = {}   -- cars this mod unblocked and the player hasn't driven yet
local function isFreed(v)
  for _, o in ipairs(freed) do if o == v then return true end end
  return false
end
local function free(v)
  if not isFreed(v) then freed[#freed + 1] = v end
end

local function setLock(v, state, why)
  local was = N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v)
  allowPlayer(v)
  if state == OPEN then cleanFlags(v) end
  N("VEHICLE::SET_VEHICLE_DOORS_LOCKED", v, state)
  if state == BREAKABLE then ordinaryKey(v) end
  free(v)
  vh.log(string.format("%s: %s lock state %d -> %d (now %d), keys %s", why, nameOf(v), was, state,
    N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v), tostring(N(IS_KEY_LOCKED, v))))
  return was
end

-- Moses only resprays and registers a car the game counts as stolen. A car that refused the player isn't always
-- counted so once it is taken. Set once and never held: registering clears it, and that must stay cleared.
-- A tracker is a part in a slot, and Moses' garage asks for it before anything else (traced with the marshall).
local function dropTracker(v)
  local item = N(ITEM_IN_SLOT, v, TRACKER)
  if item == 0 then return end
  item = item & 0xFFFFFFFF
  vh.remove_part(v, item)
  vh.log(string.format("%s: tracker %08X taken off", nameOf(v), item))
end

local function markStolen(v, why)
  dropTracker(v)
  local was = N("VEHICLE::IS_VEHICLE_STOLEN", v)
  N("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER", v, false)
  local paint = N("VEHICLE::IS_VEHICLE_SPRAYABLE", v)
  N("VEHICLE::SET_VEHICLE_IS_STOLEN", v, true)
  N(CAN_RESPRAY, v, true)
  vh.log(string.format("%s: %s stolen %s -> %s, can be painted %s -> %s", why, nameOf(v), tostring(was),
    tostring(N("VEHICLE::IS_VEHICLE_STOLEN", v)), tostring(paint), tostring(N("VEHICLE::IS_VEHICLE_SPRAYABLE", v))))
end
local seatedAt   -- when the player sat down in the car they are in
local function drove(p, now)
  seatedAt = seatedAt or now
  if #freed == 0 or now - seatedAt < 1500 then return end   -- after the game's own bookkeeping
  local v = using(p)
  if not v or N("VEHICLE::GET_DRIVER_OF_VEHICLE", v) ~= p then return end
  for i = #freed, 1, -1 do
    if freed[i] == v then markStolen(v, "driven") table.remove(freed, i)
    elseif not exists(freed[i]) then table.remove(freed, i) end
  end
end

-- parts.txt: every part of the cars whose handle was pulled, one line per model, for finding what makes a car keyless.
local listed, partLines = {}, {}
local function listParts(v)
  local key = vh.model_key(v)
  if listed[key] or #partLines >= 60 then return end
  listed[key] = true
  local ids = vh.vehicle_parts(v)
  for i, id in ipairs(ids) do ids[i] = string.format("%08X", id & 0xFFFFFFFF) end
  partLines[#partLines + 1] = string.format("%s lock=%d %s", nameOf(v), N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v),
    table.concat(ids, ","))
  vh.write_file("parts.txt", table.concat(partLines, "\n") .. "\n")
end

-- Everything that might say why a car refuses the player, in one line for a bug report.
local function describe(v, how)
  local p = me()
  local doors = {}
  for d = 0, 3 do doors[#doors + 1] = N("VEHICLE::GET_VEHICLE_INDIVIDUAL_DOOR_LOCK_STATUS", v, d) end
  local b = function(x) return x and 1 or 0 end
  vh.log(string.format("car %s (0x%X) found by %s: lock %d, doors %s, driver %d, script-owned %d, driveable %d, refused %d, keys %d, keyless %d",
    nameOf(v), vh.model_key(v), how, N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v), table.concat(doors, "/"),
    b(N("VEHICLE::GET_DRIVER_OF_VEHICLE", v)), b(N("ENTITY::IS_ENTITY_A_MISSION_ENTITY", v)),
    b(N("VEHICLE::IS_VEHICLE_DRIVEABLE", v, false, false)), b(N("PED::IS_PED_TRYING_TO_ENTER_A_LOCKED_VEHICLE", p)),
    b(N(IS_KEY_LOCKED, v)), b(N(KEYLESS, v))))
  listParts(v)
end

-- ---- unlock ------------------------------------------------------------------------------------------------

local last, lastAt, step   -- the car of the last press, when, and how far it got
local kept                 -- {v, state, till, times}: a state the game may try to take back

local function keep(v, state, was) kept = {v = v, state = state, was = was, till = vh.ticks() + HOLD, times = 0} end

-- The way out of a car that still asks for a key cloner: only when the player presses the key inside it.
local function startEngine(p)
  local v = using(p)
  if not v or N("VEHICLE::GET_DRIVER_OF_VEHICLE", v) ~= p then return vh.notify(T"onfoot") end
  vh.log("engine started by key: " .. nameOf(v) .. ", keys " .. tostring(N(IS_KEY_LOCKED, v)))
  N(FORCE_LOCKED, v, false)
  N(NEEDS_HOTWIRE, v, false)
  N("VEHICLE::SET_VEHICLE_UNDRIVEABLE", v, false)
  N("VEHICLE::SET_VEHICLE_ENGINE_ON", v, true, true, false)
  vh.notify(T"engine")
end

local function unlock()
  local p = me()
  if not p then return end
  if sitting(p) then return startEngine(p) end
  local v, how = closest(p, KEY_REACH)
  if not v then
    if (vh.read_file("focus.txt") or ""):sub(1, 1) == "1" then return end   -- AVURKeyless.asi takes this one
    return vh.notify(T"nocar")
  end
  local now = vh.ticks()
  step = last ~= nil and last == v and now - lastAt < NEXT_PRESS and step + 1 or 1
  last, lastAt = v, now
  describe(v, how)
  if step == 1 then
    local was = setLock(v, BREAKABLE, "press 1")
    if was > OPEN then keep(v, BREAKABLE, was) end
    return vh.notify(T"breakable")
  end
  N("VEHICLE::SET_VEHICLE_EXCLUSIVE_DRIVER", v, nil, 0)
  N("VEHICLE::SET_VEHICLE_UNDRIVEABLE", v, false)
  for d = 0, 3 do N("VEHICLE::SET_VEHICLE_INDIVIDUAL_DOORS_LOCKED", v, d, OPEN) end
  keep(v, OPEN, setLock(v, OPEN, "press " .. step))
  if step == 2 then return vh.notify(T"open") end
  last = nil
  if N("VEHICLE::GET_DRIVER_OF_VEHICLE", v) then return vh.notify(T"taken") end
  N("PED::SET_PED_INTO_VEHICLE", p, v, -1)   -- the engine is left alone
  vh.notify(T"seated")
end

local function holdState(now)
  if not kept then return end
  if now > kept.till or not exists(kept.v) then kept = nil return end
  local is = N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", kept.v)
  -- Breaking in opens the car: only a state that refuses the player again is put right.
  if is == kept.state or not (REFUSES[is] or is == kept.was) then return end
  kept.times = kept.times + 1
  if kept.times == 1 then vh.log("the game took the lock back to " .. is .. ": holding it at " .. kept.state) end
  allowPlayer(kept.v)
  N("VEHICLE::SET_VEHICLE_DOORS_LOCKED", kept.v, kept.state)
end

-- Lock states of the cars the player walks past, once per model and state: what ordinary cars have.
local seen, seenCount = {}, 0
local function survey(v, state)
  local key = nameOf(v) .. " " .. state
  if seen[key] or seenCount >= 80 then return end
  seen[key], seenCount = true, seenCount + 1
  vh.log(string.format("seen: %s lock %d, keys %s, keyless %s", nameOf(v), state, tostring(N(IS_KEY_LOCKED, v)),
    tostring(N(KEYLESS, v))))
end
local function refuses(v, state)
  return REFUSES[state] or (state == BREAKABLE and ALSO[nameOf(v)] and not isFreed(v) and N(KEYLESS, v))
end

-- trace.txt: the car's numbers, for ViceHook's "trace find @scripts\\all-vehicle-unlock-register\\trace.txt". It logs
-- every question the game's scripts ask about this car.
local traced
local function listForTrace(v)
  if traced == v then return end
  traced = v
  local b = tostring(v):match("%x+:(%x+)")
  if not b then return end
  local low = function(n) return string.format("0x%08X", n & 0xFFFFFFFF) end
  vh.write_file("trace.txt", table.concat({"0x" .. b:sub(-8), low(vh.model_key(v)), low(N(CURRENT_ITEM, v))}, " ") .. "\n")
  vh.log("trace.txt is for " .. nameOf(v))
end

-- By itself: only cars in a state that refuses the player. An ordinary locked or open car is never touched.
local nextCheck = 0
vh.on_frame(function()
  local p = me()
  if not p then return end
  local now = vh.ticks()
  if sitting(p) then
    touched = nil
    if now >= nextCheck then
      nextCheck = now + CHECK_EVERY
      local v = using(p)
      if v and near(v, MOSES, MOSES_REACH) then listForTrace(v) end
    end
    return drove(p, now)
  end
  seatedAt = nil
  if watchHandle(p, now) then          -- every frame: pulling a handle is short
    describe(touched, "handle")
    listForTrace(touched)               -- the car whose handle was pulled is the one to trace
  end
  if now < nextCheck then return end
  nextCheck = now + CHECK_EVERY
  holdState(now)
  local v = closest(p, AUTO_REACH, 2)
  if not v then return end
  local state = N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v)
  survey(v, state)
  if cfg.auto and refuses(v, state) and not (last == v and now - lastAt < NEXT_PRESS) then
    local was = setLock(v, BREAKABLE, "by itself")
    if not (kept and kept.v == v) then keep(v, BREAKABLE, was) end
  end
end)

-- ---- Moses' garage -----------------------------------------------------------------------------------------

local before   -- {v, at, heading, when}: where the car stood before the first of a row of pushes

local function moveTo(v, at, heading)
  N("ENTITY::SET_ENTITY_COORDS", v, at, false, false, false, false, -1.0)
  N("ENTITY::SET_ENTITY_HEADING", v, heading)
end

local function pushIn()
  local p = me()
  local v = p and using(p)
  if not v or N("VEHICLE::GET_DRIVER_OF_VEHICLE", v) ~= p then return vh.notify(T"getin") end
  local at = coords(v)
  local dx, dy = at.x - MOSES.x, at.y - MOSES.y
  if dx * dx + dy * dy > MOSES_REACH * MOSES_REACH then return vh.notify(T"far") end
  if N("ENTITY::GET_ENTITY_SPEED", v) > 2.0 then return vh.notify(T"slow") end
  local heading = N("ENTITY::GET_ENTITY_HEADING", v)
  local now = vh.ticks()
  if before and before.v == v and now - before.when < NEXT_PRESS then before.when = now
  else before = {v = v, at = at, heading = heading, when = now} end
  markStolen(v, "Moses")
  moveTo(v, N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", v, {x = 0, y = cfg.push, z = 0.1}), heading)
  N("VEHICLE::SET_VEHICLE_FORWARD_SPEED", v, ROLL, false)
  vh.log(string.format("pushed %s %d m from %.2f %.2f %.2f, heading %.3f", nameOf(v), cfg.push, at.x, at.y, at.z, heading))
  vh.notify(string.format(T"pushed", cfg.push))
end

local function markMine()
  local p = me()
  local v = p and using(p)
  if not v or N("VEHICLE::GET_DRIVER_OF_VEHICLE", v) ~= p then return vh.notify(T"getin") end
  markStolen(v, "menu")
  vh.notify(T"marked")
end

local function undo()
  if not before or not N("ENTITY::DOES_ENTITY_EXIST", before.v) then return vh.notify(T"noundo") end
  moveTo(before.v, before.at, before.heading)
  before = nil
end

-- ---- menu and keys -----------------------------------------------------------------------------------------

local bound = {}
local function bind()
  for _, k in ipairs(bound) do vh.hotkey(k, nil) end
  bound = {cfg.unlock_key}
  vh.hotkey(cfg.unlock_key, unlock)
  if cfg.moses_key == cfg.unlock_key then return vh.notify(T"samekey") end
  bound[2] = cfg.moses_key
  vh.hotkey(cfg.moses_key, pushIn)
end

local page = vh.page(vh.mod.name)
local DIST = {}
for m = 3, 14 do DIST[#DIST + 1] = m .. " m" end
local function build()
  page:clear()
  page:action(T"unlock", unlock)
  page:action(T"push", pushIn)
  page:action(T"mark", markMine)
  page:action(T"undo", undo)
  page:toggle(T"auto", cfg.auto, function(on) cfg.auto, kept = on, nil save() end)
  page:choice(T"dist", DIST, cfg.push - 2, function(i) cfg.push = i + 2 save() end)
  page:choice(T"ukey", KEYS, indexOf(KEYS, cfg.unlock_key), function(i) cfg.unlock_key = KEYS[i] save() bind() end)
  page:choice(T"mkey", KEYS, indexOf(KEYS, cfg.moses_key), function(i) cfg.moses_key = KEYS[i] save() bind() end)
  page:choice(T"lang", LANGS, cfg.lang, function(i) cfg.lang = i save() build() end)
end
build()
bind()
