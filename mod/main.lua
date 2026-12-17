-- All Vehicle Unlock & Register 1.5.0, a Lua mod for ViceMenu (ViceHook 0.9.0 or newer). Offline story mode only.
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
-- State 7 looks like "smash the window, then clone the key" (the marshall has it from the start, 2026-12-17). Which
-- state offers the slim jim and the wires is found in game: the lock test steps through STATES on one car.
local OPEN = 1
local STATES = {5, 20, 2, 8, 9, 6, 4, 7}
local ALSO = {marshall = {[7] = true}}        -- keyless from the start, but meant to be picked too
local REFUSES = {[3] = true, [10] = true}     -- locked for the player; cannot be entered

-- ---- settings ----------------------------------------------------------------------------------------------

local LANGS = {"English", "Polski"}
local KEYS = {"PAGEUP", "PAGEDOWN", "DELETE", "F11", "F12", "NUMPAD7", "NUMPAD9"}
local cfg = {lang = 1, auto = true, state = 5, test = false, push = 6, unlock_key = "PAGEDOWN", moses_key = "PAGEUP"}

local function indexOf(list, v) for i, x in ipairs(list) do if x == v then return i end end end
for line in (vh.read_file(FILE) or ""):gmatch("[^\r\n]+") do
  local k, v = line:match("^([%w_]+)=(.-)%s*$")
  if k == "lang" then cfg.lang = v == "pl" and 2 or 1
  elseif k == "auto" then cfg.auto = v == "1"
  elseif k == "test" then cfg.test = v == "1"
  elseif k == "state" then
    local n = math.tointeger(tonumber(v))
    if n and indexOf(STATES, n) then cfg.state = n end
  elseif k == "push" then
    local n = math.tointeger(tonumber(v))
    if n and n >= 3 and n <= 14 then cfg.push = n end
  elseif (k == "unlock_key" or k == "moses_key") and indexOf(KEYS, v) then cfg[k] = v end
end
local function save()
  vh.write_file(FILE, string.format("lang=%s\nauto=%d\ntest=%d\nstate=%d\npush=%d\nunlock_key=%s\nmoses_key=%s\n",
    cfg.lang == 2 and "pl" or "en", cfg.auto and 1 or 0, cfg.test and 1 or 0, cfg.state, cfg.push, cfg.unlock_key, cfg.moses_key))
end

local TEXT = {
  unlock = {"Unlock the car next to me", "Odblokuj auto obok mnie"},
  push = {"Push my vehicle into Moses' garage", "Wepchnij mój pojazd do garażu Mosesa"},
  mark = {"Mark my vehicle as stolen", "Oznacz mój pojazd jako kradziony"},
  marked = {"Marked as stolen", "Oznaczono jako kradziony"},
  undo = {"Undo the last push", "Cofnij ostatnie wepchnięcie"},
  auto = {"Unlock unstealable cars by itself", "Samo odblokowuj auta nie do ukradzenia"},
  test = {"Lock test: the unlock key tries the next lock", "Test zamka: klawisz odblokowania próbuje kolejny zamek"},
  trying = {"Lock %d. Pull the handle: is there a slim jim? If so, stop here. If not, press again",
    "Zamek nr %d. Złap za klamkę: jest wytrych? Jeśli tak, zostaw. Jeśli nie, naciśnij jeszcze raz"},
  dist = {"Push distance", "Odległość wepchnięcia"},
  ukey = {"Key: unlock", "Klawisz: odblokuj"},
  mkey = {"Key: Moses' garage", "Klawisz: garaż Mosesa"},
  lang = {"Language", "Język"},
  onfoot = {"Get out first", "Najpierw wysiądź"},
  nocar = {"No vehicle found. Pull its door handle first, then press again",
    "Nie widzę pojazdu. Najpierw złap za klamkę, potem naciśnij jeszcze raz"},
  breakable = {"1/3 Unblocked. Break in as usual. If it still refuses, press again",
    "1/3 Odblokowane. Włam się normalnie. Jeśli dalej nie puszcza, naciśnij jeszcze raz"},
  open = {"2/3 Door open, get in. If it still refuses, press again",
    "2/3 Drzwi otwarte, wsiadaj. Jeśli dalej nie puszcza, naciśnij jeszcze raz"},
  seated = {"3/3 You're in. Starting the engine is up to you", "3/3 Siedzisz w środku. Silnik odpalasz sam"},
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
local CAN_RESPRAY = "_UNNAMED::_0x83EC5DAEB55542D8"                          -- SET_CAN_RESPRAY_VEHICLE: scripts turn it off for some cars
local HAS_FLAG_19 = "_UNNAMED::_0xD7975CEE62DF45D9"
local function me() return N("PLAYER::PLAYER_PED_ID") end
local function using(p) return N("PED::GET_VEHICLE_PED_IS_USING", p, false) end
local function coords(e) return N("ENTITY::GET_ENTITY_COORDS", e, true) end
local function sitting(p) return N("PED::IS_PED_SITTING_IN_ANY_VEHICLE", p) end
local function exists(e) return e ~= nil and N("ENTITY::DOES_ENTITY_EXIST", e) end
local function near(p, v, reach)
  local a, b = coords(p), coords(v)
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

local freed = {}   -- cars this mod unblocked and the player hasn't driven yet
local function free(v)
  for _, o in ipairs(freed) do if o == v then return end end
  freed[#freed + 1] = v
end

local function setLock(v, state, why)
  local was = N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v)
  allowPlayer(v)
  cleanFlags(v)
  N("VEHICLE::SET_VEHICLE_DOORS_LOCKED", v, state)
  free(v)
  vh.log(string.format("%s: %s lock state %d -> %d (now %d), keys %s", why, nameOf(v), was, state,
    N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v), tostring(N(IS_KEY_LOCKED, v))))
  return was
end

-- Moses only resprays and registers a car the game counts as stolen. A car that refused the player isn't always
-- counted so once it is taken. Set once and never held: registering clears it, and that must stay cleared.
local function markStolen(v, why)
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
  vh.log(string.format("car %s (0x%X) found by %s: lock %d, doors %s, driver %d, script-owned %d, driveable %d, refused %d, keys %d, flag19 %d",
    nameOf(v), vh.model_key(v), how, N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v), table.concat(doors, "/"),
    b(N("VEHICLE::GET_DRIVER_OF_VEHICLE", v)), b(N("ENTITY::IS_ENTITY_A_MISSION_ENTITY", v)),
    b(N("VEHICLE::IS_VEHICLE_DRIVEABLE", v, false, false)), b(N("PED::IS_PED_TRYING_TO_ENTER_A_LOCKED_VEHICLE", p)),
    b(N(IS_KEY_LOCKED, v)), b(N(HAS_FLAG_19, v))))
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

-- The lock test: each press on the same car gives it the next state. The last one tried is the one the mod uses.
local function tryNext(v, how, now)
  if last == v and now - lastAt < 5 * NEXT_PRESS then
    cfg.state = STATES[(indexOf(STATES, cfg.state) or 0) % #STATES + 1]
    save()
  end
  last, lastAt = v, now
  describe(v, how)
  setLock(v, cfg.state, "lock test")
  kept = nil   -- what the game itself does with this state is part of the answer
  vh.notify(string.format(T"trying", cfg.state))
end

local function unlock()
  local p = me()
  if not p then return end
  if sitting(p) then return startEngine(p) end
  local v, how = closest(p, KEY_REACH)
  if not v then return vh.notify(T"nocar") end
  local now = vh.ticks()
  if cfg.test then return tryNext(v, how, now) end
  step = last ~= nil and last == v and now - lastAt < NEXT_PRESS and step + 1 or 1
  last, lastAt = v, now
  describe(v, how)
  if step == 1 then
    local was = setLock(v, cfg.state, "press 1")
    if was > OPEN then keep(v, cfg.state, was) end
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
  cleanFlags(kept.v)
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
  vh.log(string.format("seen: %s lock %d, keys %s, flag19 %s", nameOf(v), state, tostring(N(IS_KEY_LOCKED, v)),
    tostring(N(HAS_FLAG_19, v))))
end
local function refuses(v, state)
  local also = ALSO[nameOf(v)]
  return REFUSES[state] or (also ~= nil and also[state] and cfg.state ~= state)
end

-- By itself: only cars in a state that refuses the player. An ordinary locked or open car is never touched.
local nextCheck = 0
vh.on_frame(function()
  local p = me()
  if not p then return end
  local now = vh.ticks()
  if sitting(p) then
    touched = nil
    return drove(p, now)
  end
  seatedAt = nil
  if watchHandle(p, now) then describe(touched, "handle") end   -- every frame: pulling a handle is short
  if now < nextCheck then return end
  nextCheck = now + CHECK_EVERY
  holdState(now)
  local v = closest(p, AUTO_REACH, 2)
  if not v then return end
  local state = N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v)
  survey(v, state)
  if cfg.auto and refuses(v, state) and not (cfg.test and last == v) then
    local was = setLock(v, cfg.state, "by itself")
    if not (kept and kept.v == v) then keep(v, cfg.state, was) end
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
  page:toggle(T"test", cfg.test, function(on) cfg.test, last = on, nil save() end)
  page:choice(T"dist", DIST, cfg.push - 2, function(i) cfg.push = i + 2 save() end)
  page:choice(T"ukey", KEYS, indexOf(KEYS, cfg.unlock_key), function(i) cfg.unlock_key = KEYS[i] save() bind() end)
  page:choice(T"mkey", KEYS, indexOf(KEYS, cfg.moses_key), function(i) cfg.moses_key = KEYS[i] save() bind() end)
  page:choice(T"lang", LANGS, cfg.lang, function(i) cfg.lang = i save() build() end)
end
build()
bind()
