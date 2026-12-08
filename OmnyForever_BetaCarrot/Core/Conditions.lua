-- BetaCarrot: Conditions (pure Lua, no WoW API).
--
-- A Situation's `conditions` hold at most one Condition per building block:
--   conditions = { [block] = { negated = bool, values = list? } }
-- Building blocks (BLOCKS, in display order):
--   Mounted       on a mount, flight paths do not count          (no values)
--   InstanceType  values "OpenWorld" | "Dungeon" | "Raid" | "Battleground"
--   Place         values: Place entries (see below)
--   FishingPole   a fishing pole in the Main Hand                (no values)
--   Gathering     values "Mining" | "Herbalism" | "Skinning" (mouseover, Gathering Hold)
-- A Situation is active when all its Conditions hold (AND); a Condition with
-- several values holds when one of them matches (OR); `negated` turns it into
-- "not". A Condition of a block with values but an empty list never holds
-- (negated or not), and a Situation without Conditions is never active.
--
-- Place entries (the Place rule: inside an instance only instance entries
-- match, outside only zone entries):
--   { kind = "zone", mapID, names }          a zone (uiMapID, enUS / deDE names)
--   { kind = "instance", instanceID, names } an instance (instance ID, names)
--   { kind = "current", mapID, instanceID, name }  "Add current zone" for a zone
--       the Zone List does not know: an instance entry when taken inside an
--       instance (instanceID set), a zone entry otherwise
--   { kind = "name", text }    typed: zone or subzone name outside, the instance
--                              name inside; any case, any language
--   { kind = "id", id }        typed: uiMapID outside, instance ID inside
-- IDs match first; names (the zone text, case-insensitive) are the fallback.
--
-- Conditions.Active(conditions, world, now) -> bool
-- Conditions.EntryFromText(text, places) -> entry | nil
-- Conditions.EntryFromWorld(world, places) -> entry | nil
--   `places` is a list of zone / instance entries (the Zone List): a typed name
--   or number, or the zone the player stands in, that is in it becomes that
--   entry (EntryFromWorld: an entry whose ID matches before one matching by
--   name); otherwise a "name" / "id" / "current" entry.
-- Conditions.SameValue(a, b) -> bool   the same value / Place entry (kind and ID)
-- Conditions.Fold(text) -> text for case-insensitive comparison (umlauts too)
local _, ns = ...

local Conditions = {}
ns.Conditions = Conditions

Conditions.BLOCKS = { "Mounted", "InstanceType", "Place", "FishingPole", "Gathering" }

-- Blocks whose Condition needs at least one value.
Conditions.HAS_VALUES = { InstanceType = true, Place = true, Gathering = true }

-- Seconds a Gathering Condition holds after the last mouseover.
Conditions.GATHERING_HOLD = 10

-- instanceType of GetInstanceInfo() -> Instance Type value.
local INSTANCE_TYPE = { party = "Dungeon", raid = "Raid", pvp = "Battleground" }

local function inInstance(world)
  return world.instanceType ~= nil and world.instanceType ~= "none"
end

-- Case-insensitive comparison key; also folds the German umlauts, which
-- string.lower leaves alone.
local UPPER_UMLAUT = { ["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü" }
function Conditions.Fold(text)
  return (text:lower():gsub("\195[\132\150\156]", UPPER_UMLAUT))
end
local fold = Conditions.Fold

local function sameName(a, b)
  return a ~= nil and b ~= nil and fold(a) == fold(b)
end

local function anyName(names, text)
  for _, name in ipairs(names or {}) do
    if sameName(name, text) then return true end
  end
  return false
end

local function contains(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

local function placeMatches(entry, world)
  local inside = inInstance(world)
  local kind = entry.kind
  if kind == "current" then
    kind = entry.instanceID and "instance" or "zone"
    entry = { mapID = entry.mapID, instanceID = entry.instanceID, names = { entry.name } }
  end
  if kind == "zone" then
    return not inside and ((entry.mapID ~= nil and entry.mapID == world.mapID) or anyName(entry.names, world.zoneText))
  elseif kind == "instance" then
    return inside
      and ((entry.instanceID ~= nil and entry.instanceID == world.instanceID) or anyName(entry.names, world.zoneText))
  elseif kind == "id" then
    if inside then return entry.id == world.instanceID end
    return entry.id == world.mapID
  elseif kind == "name" then
    if inside then return sameName(entry.text, world.zoneText) end
    return sameName(entry.text, world.zoneText) or sameName(entry.text, world.subZoneText)
  end
  return false
end

local HOLDS = {
  Mounted = function(_, world) return world.mounted and not world.onTaxi or false end,
  FishingPole = function(_, world) return world.fishingPole or false end,
  InstanceType = function(values, world)
    local current = "OpenWorld"
    if inInstance(world) then current = INSTANCE_TYPE[world.instanceType] end -- an arena is none of them
    return current ~= nil and contains(values, current)
  end,
  Place = function(values, world)
    for _, entry in ipairs(values) do
      if placeMatches(entry, world) then return true end
    end
    return false
  end,
  Gathering = function(values, world, now)
    local gathering = world.gathering
    if not gathering or (now or 0) - gathering.at >= Conditions.GATHERING_HOLD then return false end
    return contains(values, gathering.kind)
  end,
}

local function holds(block, condition, world, now)
  local values = condition.values or {}
  if Conditions.HAS_VALUES[block] and #values == 0 then return false end
  local result = HOLDS[block](values, world, now)
  if condition.negated then return not result end
  return result
end

-- Two values of a Condition are the same: equal Instance Type / Gathering
-- values; Place entries of the same kind and ID (typed names: any case),
-- whatever names they carry.
function Conditions.SameValue(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  if a.kind ~= b.kind then return false end
  if a.kind == "name" then return sameName(a.text, b.text) end
  return a.mapID == b.mapID and a.instanceID == b.instanceID and a.id == b.id
end

function Conditions.EntryFromText(text, places)
  text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return nil end
  local number = text:match("^%d+$") and tonumber(text)
  for _, place in ipairs(places or {}) do
    if number then
      if place.mapID == number or place.instanceID == number then return place end
    elseif anyName(place.names, text) then
      return place
    end
  end
  if number then return { kind = "id", id = number } end
  return { kind = "name", text = text }
end

-- A zone / instance entry whose ID is the one the game reports (Place rule:
-- zones outside, instances inside).
local function sameID(place, world)
  if inInstance(world) then
    return place.kind == "instance" and place.instanceID ~= nil and place.instanceID == world.instanceID
  end
  return place.kind == "zone" and place.mapID ~= nil and place.mapID == world.mapID
end

function Conditions.EntryFromWorld(world, places)
  -- IDs first: an entry matching only by name must not win over a later one
  -- whose ID matches.
  for _, place in ipairs(places or {}) do
    if sameID(place, world) then return place end
  end
  for _, place in ipairs(places or {}) do
    if placeMatches(place, world) then return place end
  end
  return {
    kind = "current", mapID = world.mapID, name = world.zoneText,
    instanceID = inInstance(world) and world.instanceID or nil,
  }
end

function Conditions.Active(conditions, world, now)
  local any = false
  for _, block in ipairs(Conditions.BLOCKS) do
    local condition = conditions and conditions[block]
    if condition then
      if not holds(block, condition, world, now) then return false end
      any = true
    end
  end
  return any
end
