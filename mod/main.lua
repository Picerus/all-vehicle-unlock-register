-- All Vehicle Unlock & Register 1.0.0, a Lua mod for ViceMenu (ViceHook 0.9.0 or newer). Offline story mode only.
--
-- Unlock:   cars the game refuses to let you steal become ordinary locked cars. Breaking in and hotwiring stay yours.
-- Register: gets any vehicle through the shutter of Moses' garage, where the game's own respray and registration
--           take over. Nothing is registered by the mod itself.

local FILE = "settings.txt"
local CHECK_EVERY = 250                       -- ms between looks at the car next to you
local AUTO_REACH, KEY_REACH = 4.0, 8.0        -- m
local SECOND_PRESS = 20000                    -- ms: a second press on the same car opens its door
local MOSES = {x = -6444.6, y = 3276.8, z = 4.5}   -- between the Moses marker and Watkins Auto Parts (build 1.0.2.1)
local MOSES_REACH = 45                        -- m
local ROLL = 1.5                              -- m/s: the garage wants a car that rolls in slowly

-- Lock states, as GTA V numbers them. Not confirmed for GTA VI, so every change is logged with the state before it.
local OPEN, BREAKABLE = 1, 7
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
  undo = {"Undo the last push", "Cofnij ostatnie wepchnięcie"},
  auto = {"Unlock unstealable cars by itself", "Samo odblokowuj auta nie do ukradzenia"},
  dist = {"Push distance", "Odległość wepchnięcia"},
  ukey = {"Key: unlock", "Klawisz: odblokuj"},
  mkey = {"Key: Moses' garage", "Klawisz: garaż Mosesa"},
  lang = {"Language", "Język"},
  onfoot = {"Get out first", "Najpierw wysiądź"},
  nocar = {"No vehicle next to you", "Nie ma pojazdu obok ciebie"},
  breakable = {"Unblocked. Break in as usual. If it still refuses, press again",
    "Odblokowane. Włam się normalnie. Jeśli dalej nie puszcza, naciśnij jeszcze raz"},
  open = {"Door open. Hotwire it as usual", "Drzwi otwarte. Odpal normalnie na kable"},
  getin = {"Drive the vehicle first", "Najpierw siądź za kierownicą"},
  far = {"This only works at Moses' garage in Port Gellhorn", "To działa tylko pod garażem Mosesa w Port Gellhorn"},
  slow = {"Stop in front of the shutter, facing it", "Zatrzymaj się przodem do bramy"},
  pushed = {"Pushed %d m. Respray, then register", "Wepchnięto o %d m. Przemaluj, potem zarejestruj"},
  noundo = {"Nothing to undo", "Nie ma czego cofać"},
  samekey = {"Both keys are the same: the Moses key is off", "Oba klawisze są takie same: klawisz Mosesa nie działa"},
}
local function T(k) return TEXT[k][cfg.lang] end

-- ---- the game ----------------------------------------------------------------------------------------------

local N = vh.native
local function me() return N("PLAYER::PLAYER_PED_ID") end
local function using(p) return N("PED::GET_VEHICLE_PED_IS_USING", p, false) end
local function coords(e) return N("ENTITY::GET_ENTITY_COORDS", e, true) end
local function closest(p, reach)
  local at = coords(p)
  return N("VEHICLE::GET_CLOSEST_VEHICLE", at, reach, 0, 70) or N("VEHICLE::GET_CLOSEST_VEHICLE", at, reach, 0, 127)
end
local function nameOf(v) return vh.model_name(vh.model_key(v)) or "unknown model" end

-- The player's own lock on a car, apart from its lock state.
local function allowPlayer(v)
  N("VEHICLE::SET_VEHICLE_DOORS_LOCKED_FOR_ALL_PLAYERS", v, false)
  N("VEHICLE::SET_DONT_ALLOW_PLAYER_TO_ENTER_VEHICLE_IF_LOCKED_FOR_PLAYER", v, false)
end

local function setLock(v, state, why)
  local was = N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v)
  allowPlayer(v)
  N("VEHICLE::SET_VEHICLE_DOORS_LOCKED", v, state)
  vh.log(string.format("%s: %s lock state %d -> %d (now %d)", why, nameOf(v), was, state,
    N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v)))
end

-- ---- unlock ------------------------------------------------------------------------------------------------

local last, lastAt   -- the car of the last press, and when

local function unlock()
  local p = me()
  if not p then return end
  if using(p) then return vh.notify(T"onfoot") end
  local v = closest(p, KEY_REACH)
  if not v then return vh.notify(T"nocar") end
  if last == v and vh.ticks() - lastAt < SECOND_PRESS then
    N("VEHICLE::SET_VEHICLE_EXCLUSIVE_DRIVER", v, nil, 0)
    N("VEHICLE::SET_VEHICLE_UNDRIVEABLE", v, false)
    setLock(v, OPEN, "second press")
    last = nil
    return vh.notify(T"open")
  end
  setLock(v, BREAKABLE, "first press")
  last, lastAt = v, vh.ticks()
  vh.notify(T"breakable")
end

-- By itself: only cars in a state that refuses the player. An ordinary locked or open car is never touched.
local nextCheck = 0
vh.on_frame(function()
  if not cfg.auto then return end
  local now = vh.ticks()
  if now < nextCheck then return end
  nextCheck = now + CHECK_EVERY
  local p = me()
  if not p or using(p) then return end
  local v = closest(p, AUTO_REACH)
  if v and REFUSES[N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", v)] then setLock(v, BREAKABLE, "by itself") end
end)

-- ---- Moses' garage -----------------------------------------------------------------------------------------

local before   -- {v, at, heading} of the last push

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
  before = {v = v, at = at, heading = heading}
  moveTo(v, N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", v, {x = 0, y = cfg.push, z = 0.1}), heading)
  N("VEHICLE::SET_VEHICLE_FORWARD_SPEED", v, ROLL, false)
  vh.log(string.format("pushed %s %d m from %.2f %.2f %.2f, heading %.3f", nameOf(v), cfg.push, at.x, at.y, at.z, heading))
  vh.notify(string.format(T"pushed", cfg.push))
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
  page:action(T"undo", undo)
  page:toggle(T"auto", cfg.auto, function(on) cfg.auto = on save() end)
  page:choice(T"dist", DIST, cfg.push - 2, function(i) cfg.push = i + 2 save() end)
  page:choice(T"ukey", KEYS, indexOf(KEYS, cfg.unlock_key), function(i) cfg.unlock_key = KEYS[i] save() bind() end)
  page:choice(T"mkey", KEYS, indexOf(KEYS, cfg.moses_key), function(i) cfg.moses_key = KEYS[i] save() bind() end)
  page:choice(T"lang", LANGS, cfg.lang, function(i) cfg.lang = i save() build() end)
end
build()
bind()
