-- BetaCarrot: saved settings (pure Lua, no WoW API).
--
-- Settings.Load(saved, equipped) -> db
--   Returns the per-character settings table (BetaCarrotDB), creating it on
--   first use and migrating older versions. db.paused is true while
--   BetaCarrot is Paused. db.situations holds the Situations as data (see
--   Situations); version 4 turned the fixed Situations of version 3 into their
--   Presets (the Plaguelands switch, when on, into two Places of Undead Area).
--   A fresh character gets the Carrot on a Stick for Mounted and its currently
--   equipped items (managed Equipment Slots only) as the Open World
--   Assignment. A Desert without an Assignment (Desert came later) gets The
--   Desert Rose in the Trinket Slot the Carrot does not use for Mounted. The
--   caller leaves out items that must not become base equipment (e.g. a
--   fishing pole in hand).
--   db.order is the player's Priority (Situation keys, highest first); see
--   normalizeOrder for how older or damaged orders are repaired.
-- Settings.MoveSituation(db, situation, -1 | 1) -> moved
--   Moves a Situation one place up (-1) or down (1) in the Priority. Open World
--   stays last; nothing moves past the top or below Open World.
-- Settings.ResetOrder(db)
--   Own Situations stay on top; the Presets go back to the Default Priority.
-- Settings.SetSlot(db, situation, slot, itemID | nil)
--   Sets one entry of an Assignment (nil = Unchanged). The same item is never
--   kept in two partner slots (Trinket 1/2, Main Hand/Off Hand) of one Situation.
-- Situations (all return false and change nothing for Open World or an unknown key):
--   CreateSituation(db) -> key        RenameSituation(db, key, name) -> ok (empty, taken, > NAME_MAX: false)
--   DeleteSituation(db, key) -> ok    SetCondition(db, key, block, condition | nil) -> ok
--   DeletedPresets(db) -> keys        AddPreset(db, presetKey) -> ok
--   IsPresetChanged(db, key) -> bool  ResetConditions(db, key) -> ok
--   IsDefaultOrder(db) -> bool (Reset would change nothing)
-- The Conditions editor: SetBlockState(db, key, block, "ignore" | "is" | "isnot") -> ok,
--   ToggleValue(db, key, block, value) -> ticked | nil, AddPlace(db, key, entry) -> added | nil
local _, ns = ...

local Settings = {}
ns.Settings = Settings

Settings.CARROT_ON_A_STICK = 11122
Settings.DESERT_ROSE = 274648
Settings.VERSION = 4

-- Version 1 stored only the Trinket Slots, as keys 1 and 2.
local function migrateFromVersion1(db)
  for _, assignment in pairs(db.assignments) do
    local upper, lower = assignment[1], assignment[2]
    assignment[1], assignment[2] = nil, nil
    assignment[ns.Slots.TRINKET_1], assignment[ns.Slots.TRINKET_2] = upper, lower
  end
end

local function copy(value)
  if type(value) ~= "table" then return value end
  local c = {}
  for k, v in pairs(value) do c[k] = copy(v) end
  return c
end

-- A Situation from its Preset (a copy, so editing it leaves the Preset alone).
local function fromPreset(key)
  local preset = ns.Situations.PRESETS[key]
  return { name = preset.name, preset = key, conditions = copy(preset.conditions) }
end

-- Version 4: the Situations are data. Up to version 3 they were fixed rules:
-- every one becomes its Preset; the Plaguelands switch, when on, becomes two
-- Places of Undead Area.
local function migrateToVersion4(db)
  db.situations = {}
  for key in pairs(ns.Situations.PRESETS) do db.situations[key] = fromPreset(key) end
  if db.plaguelands then
    local places = db.situations.UndeadArea.conditions.Place.values
    for _, entry in ipairs(ns.Situations.PLAGUELANDS) do places[#places + 1] = copy(entry) end
  end
  db.plaguelands = nil
end

local OPEN_WORLD = "OpenWorld"

local function indexOf(list, value)
  for i, v in ipairs(list) do if v == value then return i end end
  return nil
end

-- Battleground goes directly above the higher of these (spec Q21), so Mounted
-- never wins in a battleground.
local PLACE_ABOVE = { Battleground = { "Desert", "Mounted" } }

-- Puts a Preset into `order` at its Default Priority place: directly above the
-- next Situation of the Default Priority that is in the order (Battleground:
-- see PLACE_ABOVE), Open World included.
local function insertAtDefaultPlace(order, key)
  local at
  for _, anchor in ipairs(PLACE_ABOVE[key] or {}) do
    local pos = indexOf(order, anchor)
    if pos and (not at or pos < at) then at = pos end
  end
  local ORDER = ns.Situations.ORDER
  for j = (indexOf(ORDER, key) or #ORDER) + 1, #ORDER do
    if at then break end
    at = indexOf(order, ORDER[j])
  end
  table.insert(order, at or #order + 1, key)
end

-- Keeps the saved order of the existing Situations (unknown and doubled keys
-- are dropped), puts a missing Preset (e.g. one added in a later version) at
-- its Default Priority place, a missing own Situation on top, and Open World
-- last.
local function normalizeOrder(saved, situations)
  local order, seen = {}, {}
  for _, key in ipairs(type(saved) == "table" and saved or {}) do
    if situations[key] and not seen[key] then
      order[#order + 1], seen[key] = key, true
    end
  end
  local own = {}
  for key in pairs(situations) do
    if not seen[key] and not ns.Situations.PRESETS[key] then own[#own + 1] = key end
  end
  local function number(key) return tonumber(key:match("%d+$")) or 0 end
  table.sort(own, function(a, b)
    if number(a) ~= number(b) then return number(a) < number(b) end
    return a < b
  end)
  for i, key in ipairs(own) do table.insert(order, i, key); seen[key] = true end
  order[#order + 1] = OPEN_WORLD
  local ORDER = ns.Situations.ORDER
  for i = #ORDER, 1, -1 do
    local key = ORDER[i]
    if situations[key] and not seen[key] then
      insertAtDefaultPlace(order, key)
      seen[key] = true
    end
  end
  return order
end

-- Once, in the migration to version 4: 1.4.0 put Battleground above Desert
-- even where the player had moved Mounted above Desert.
local function placeBattleground(order)
  local at = indexOf(order, "Battleground")
  if not at then return end
  for _, anchor in ipairs(PLACE_ABOVE.Battleground) do
    local pos = indexOf(order, anchor)
    if pos and pos < at then
      table.remove(order, at)
      insertAtDefaultPlace(order, "Battleground")
      return
    end
  end
end

function Settings.MoveSituation(db, situation, delta)
  local order = db.order
  for i, key in ipairs(order) do
    if key == situation then
      local j = i + delta
      if key == OPEN_WORLD or j < 1 or j >= #order then return false end
      order[i], order[j] = order[j], order[i]
      return true
    end
  end
  return false
end

-- The order Reset gives: own Situations on top in their order, the Presets
-- in the Default Priority below them, Open World last.
local function defaultOrder(db)
  local order = {}
  for _, key in ipairs(db.order) do
    if db.situations[key] and not db.situations[key].preset then order[#order + 1] = key end
  end
  for _, key in ipairs(ns.Situations.ORDER) do
    if db.situations[key] and db.situations[key].preset then order[#order + 1] = key end
  end
  order[#order + 1] = OPEN_WORLD
  return order
end

function Settings.ResetOrder(db)
  db.order = defaultOrder(db)
end

-- True while Reset would change nothing (the tab hides Reset then).
function Settings.IsDefaultOrder(db)
  local order = defaultOrder(db)
  if #order ~= #db.order then return false end
  for i, key in ipairs(order) do
    if db.order[i] ~= key then return false end
  end
  return true
end

-- Situations ------------------------------------------------------------------

Settings.NAME_MAX = 28 -- characters of a Situation's name
Settings.NEW_NAME = "New Situation"

local function isEditable(db, key)
  return key ~= OPEN_WORLD and db.situations[key] ~= nil
end

local function nameTaken(db, name, except)
  local fold = ns.Conditions.Fold
  if fold(name) == fold(ns.Situations.OPEN_WORLD_NAME) then return true end
  for key, situation in pairs(db.situations) do
    if key ~= except and fold(situation.name) == fold(name) then return true end
  end
  return false
end

-- `name`, or "<name> 2", "<name> 3", ... when it is taken.
local function freeName(db, name)
  local free, n = name, 1
  while nameTaken(db, free) do
    n = n + 1
    free = name .. " " .. n
  end
  return free
end

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Characters in `text` (UTF-8: a multi-byte character counts once).
local function length(text)
  return select(2, text:gsub("[^\128-\191]", ""))
end

-- A new own Situation: "New Situation" (numbered when taken), on top of the
-- Priority, no Conditions (never active until it has one), an empty
-- Assignment. Returns its key ("Custom<n>").
function Settings.CreateSituation(db)
  local highest = 0
  for key in pairs(db.situations) do
    local n = tonumber(key:match("^Custom(%d+)$"))
    if n and n > highest then highest = n end
  end
  local key = "Custom" .. (highest + 1)
  db.situations[key] = { name = freeName(db, Settings.NEW_NAME), conditions = {} }
  db.assignments[key] = {}
  table.insert(db.order, 1, key)
  return key
end

-- Returns false (and keeps the old name) for Open World and for an empty,
-- taken (any case) or too long (over NAME_MAX characters) name.
function Settings.RenameSituation(db, key, name)
  if not isEditable(db, key) then return false end
  name = trim(name or "")
  if name == "" or length(name) > Settings.NAME_MAX or nameTaken(db, name, key) then return false end
  db.situations[key].name = name
  return true
end

-- The Situation, its Assignment and its place in the Priority. A deleted
-- Preset can come back with Settings.AddPreset.
function Settings.DeleteSituation(db, key)
  if not isEditable(db, key) then return false end
  db.situations[key], db.assignments[key] = nil, nil
  local at = indexOf(db.order, key)
  if at then table.remove(db.order, at) end
  return true
end

-- The deleted Presets, in the Default Priority.
function Settings.DeletedPresets(db)
  local keys = {}
  for _, key in ipairs(ns.Situations.ORDER) do
    if ns.Situations.PRESETS[key] and not db.situations[key] then keys[#keys + 1] = key end
  end
  return keys
end

-- A deleted Preset comes back with its Preset Conditions, an empty Assignment,
-- at its Default Priority place; numbered when an own Situation took its name.
function Settings.AddPreset(db, key)
  if not ns.Situations.PRESETS[key] or db.situations[key] then return false end
  local situation = fromPreset(key)
  situation.name = freeName(db, situation.name)
  db.situations[key] = situation
  db.assignments[key] = {}
  insertAtDefaultPlace(db.order, key)
  return true
end

-- The same values in any order (each value of b matches one value of a).
local function sameValues(a, b)
  a, b = a or {}, b or {}
  if #a ~= #b then return false end
  local used = {}
  for _, value in ipairs(a) do
    local found = false
    for j, other in ipairs(b) do
      if not used[j] and ns.Conditions.SameValue(value, other) then used[j], found = true, true; break end
    end
    if not found then return false end
  end
  return true
end

-- The values without doubles, in their order.
local function distinct(values)
  local list = {}
  for _, value in ipairs(values) do
    local double = false
    for _, kept in ipairs(list) do
      if ns.Conditions.SameValue(value, kept) then double = true; break end
    end
    if not double then list[#list + 1] = copy(value) end
  end
  return list
end

-- Sets (condition = { negated, values? }) or clears (nil) the Condition of one
-- building block; a Situation has at most one per block.
function Settings.SetCondition(db, key, block, condition)
  if not isEditable(db, key) or not indexOf(ns.Conditions.BLOCKS, block) then return false end
  local conditions = db.situations[key].conditions
  if condition == nil then
    conditions[block] = nil
  else
    conditions[block] = {
      negated = condition.negated and true or false,
      values = ns.Conditions.HAS_VALUES[block] and distinct(condition.values or {}) or nil,
    }
  end
  return true
end

-- True while a Preset's Conditions differ from the Preset's (the order of
-- values does not count). Own Situations: false.
function Settings.IsPresetChanged(db, key)
  local situation = db.situations[key]
  local preset = situation and situation.preset and ns.Situations.PRESETS[situation.preset]
  if not preset then return false end
  for _, block in ipairs(ns.Conditions.BLOCKS) do
    local mine, theirs = situation.conditions[block], preset.conditions[block]
    if (mine == nil) ~= (theirs == nil) then return true end
    if mine and (mine.negated ~= theirs.negated or not sameValues(mine.values, theirs.values)) then return true end
  end
  return false
end

-- Reset to Preset: the Preset's Conditions; name and Assignment stay.
function Settings.ResetConditions(db, key)
  local situation = db.situations[key]
  if not situation or not situation.preset then return false end
  situation.conditions = copy(ns.Situations.PRESETS[situation.preset].conditions)
  return true
end

-- The Conditions editor ------------------------------------------------------

-- Ignore / Is / Is not of one building block ("ignore" | "is" | "isnot").
-- Switching between Is and Is not keeps the values; a new Condition of a
-- block with values starts without any (never holds until one is picked).
function Settings.SetBlockState(db, key, block, state)
  if not isEditable(db, key) then return false end
  if state == "ignore" then return Settings.SetCondition(db, key, block, nil) end
  if state ~= "is" and state ~= "isnot" then return false end
  local current = db.situations[key].conditions[block]
  return Settings.SetCondition(db, key, block, { negated = state == "isnot", values = current and current.values })
end

local function valuesOf(db, key, block)
  if not isEditable(db, key) or not ns.Conditions.HAS_VALUES[block] then return nil end
  local condition = db.situations[key].conditions[block]
  return condition and condition.values
end

local function find(values, value)
  for i, v in ipairs(values) do
    if ns.Conditions.SameValue(v, value) then return i end
  end
  return nil
end

-- Ticks a value of the block's Condition, or unticks it when it is there
-- (Place entries by kind and ID). Returns whether it is ticked now; nil when
-- the Situation has no such Condition. A Condition left without values stays.
function Settings.ToggleValue(db, key, block, value)
  local values = valuesOf(db, key, block)
  if not values then return nil end
  local at = find(values, value)
  if at then table.remove(values, at); return false end
  values[#values + 1] = copy(value)
  return true
end

-- Adds a Place entry (typed or "Add current zone") unless it is there.
-- Returns whether it was added; nil when there is no Place Condition.
function Settings.AddPlace(db, key, entry)
  local values = valuesOf(db, key, "Place")
  if not values then return nil end
  if find(values, entry) then return false end
  values[#values + 1] = copy(entry)
  return true
end

function Settings.Load(saved, equipped)
  local fresh = saved == nil
  local db = saved or {}
  -- Up to version 2 Paused was an on/off switch: enabled = false.
  if db.enabled ~= nil then db.paused, db.enabled = db.enabled == false, nil end
  if db.paused == nil then db.paused = false end
  db.assignments = db.assignments or {}
  db.minimap = nil -- BetaCarrot's own minimap button is gone (Omny Forever's replaces it)
  if not fresh and (db.version or 1) < 2 then migrateFromVersion1(db) end
  -- An older version run in between writes version 3 back but leaves the
  -- Situations alone: they are kept (only a missing table is migrated).
  local toVersion4 = type(db.situations) ~= "table"
  if toVersion4 then migrateToVersion4(db) end
  db.plaguelands = nil
  db.version = Settings.VERSION
  db.order = normalizeOrder(db.order, db.situations)
  if toVersion4 and not fresh then placeBattleground(db.order) end
  for key in pairs(db.assignments) do
    if key ~= OPEN_WORLD and not db.situations[key] then db.assignments[key] = nil end
  end
  local newDesert = db.situations.Desert ~= nil and db.assignments.Desert == nil
  for _, key in ipairs(db.order) do
    db.assignments[key] = db.assignments[key] or {}
  end
  if fresh then
    db.assignments.Mounted[ns.Slots.TRINKET_1] = Settings.CARROT_ON_A_STICK
    for _, slot in ipairs(ns.Slots.ORDER) do
      local itemID = equipped[slot]
      if itemID ~= Settings.CARROT_ON_A_STICK then db.assignments.OpenWorld[slot] = itemID end
    end
  end
  if newDesert then
    local mounted, Slots = db.assignments.Mounted or {}, ns.Slots
    local roseSlot = (mounted[Slots.TRINKET_2] and not mounted[Slots.TRINKET_1]) and Slots.TRINKET_1 or Slots.TRINKET_2
    db.assignments.Desert[roseSlot] = Settings.DESERT_ROSE
  end
  return db
end

function Settings.SetSlot(db, situation, slot, itemID)
  local assignment = db.assignments[situation]
  local partner = ns.Slots.PARTNER[slot]
  if itemID and partner and assignment[partner] == itemID then assignment[partner] = nil end
  assignment[slot] = itemID
end
