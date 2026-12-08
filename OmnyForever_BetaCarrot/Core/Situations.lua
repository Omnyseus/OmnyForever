-- BetaCarrot: Situations and their detection (pure Lua, no WoW API).
--
-- A Situation is data: settings.situations[key] = { name, preset?, conditions }
-- (see Conditions). `preset` names the Preset it came from (nil for an own
-- Situation). Open World is fixed: not in settings.situations, always active,
-- always last.
--
-- Detect(world, settings, now) -> list of active Situation keys, highest Priority first
--   (settings.order, the player's Priority; ORDER when there is none; the
--   Presets when settings.situations is missing).
-- Definition(settings, key) -> { name, preset?, conditions } | nil
-- KeepsFishingPole(settings, key) -> true when the Situation has a (not
--   negated) Fishing Pole Condition: the Main Hand stays on the pole there.
-- Labels(keys, settings) -> display names
-- GatheringKind(tooltipLines) -> "Mining" | "Herbalism" | "Skinning" | nil
-- `world` is a plain table filled by the WoW adapter:
--   fishingPole           a fishing pole is in the Main Hand
--   gathering             { kind = Gathering Situation, at = time of the last mouseover } or nil
--   mounted, onTaxi       booleans
--   instanceType          "none" | "party" | "raid" | "pvp" | "arena" | nil
--   instanceID            8th return of GetInstanceInfo() (nil if unknown)
--   mapID                 C_Map.GetBestMapForUnit("player") (nil if unknown)
--   zoneText              GetRealZoneText() (inside an instance: its name)
--   subZoneText           GetSubZoneText()
local _, ns = ...

local Conditions = ns.Conditions

local Situations = {}
ns.Situations = Situations

Situations.OPEN_WORLD = "OpenWorld"
Situations.OPEN_WORLD_NAME = "Open World"

-- Default Priority, highest first. The player can reorder it (Settings.MoveSituation);
-- Open World always stays last.
Situations.ORDER = {
  "Fishing", "Mining", "Herbalism", "Skinning",
  "Battleground", "Desert", "Mounted", "UndeadArea", "Raid", "Dungeon", "OpenWorld",
}

-- Seconds a Gathering Situation stays active after the last mouseover.
Situations.GATHERING_HOLD = Conditions.GATHERING_HOLD

local ZoneList = ns.ZoneList

-- Place entries of the Zone List (shared tables: Settings copies them into a
-- character's Situations).
local function zone(mapID)
  return (assert(ZoneList.Get("zone", mapID), "Zone List has no zone " .. mapID))
end
local function instance(instanceID)
  return (assert(ZoneList.Get("instance", instanceID), "Zone List has no instance " .. instanceID))
end
local function is(values) return { negated = false, values = values } end

-- The Plaguelands: Places a player can add to Undead Area (the former
-- Plaguelands switch).
Situations.PLAGUELANDS = { zone(1422), zone(1423) }

-- The Presets: today's Situations with their Conditions. Desert: list from
-- the user (2026-12-05); the Places come from the Zone List.
Situations.PRESETS = {
  Fishing = { name = "Fishing", conditions = { FishingPole = { negated = false } } },
  Mining = { name = "Mining", conditions = { Gathering = is({ "Mining" }) } },
  Herbalism = { name = "Herbalism", conditions = { Gathering = is({ "Herbalism" }) } },
  Skinning = { name = "Skinning", conditions = { Gathering = is({ "Skinning" }) } },
  Battleground = { name = "Battleground", conditions = { InstanceType = is({ "Battleground" }) } },
  Desert = { name = "Desert", conditions = {
    Mounted = { negated = false },
    Place = is({
      zone(1411), -- Durotar
      zone(1413), -- The Barrens
      zone(1441), -- Thousand Needles
      zone(1443), -- Desolace
      zone(1446), -- Tanaris
      zone(1451), -- Silithus
      zone(1418), -- Badlands
      zone(1419), -- Blasted Lands
      instance(209), -- Zul'Farrak
    }),
  } },
  Mounted = { name = "Mounted", conditions = { Mounted = { negated = false } } },
  UndeadArea = { name = "Undead Area", conditions = {
    Place = is({ instance(329), instance(289), instance(533) }), -- Stratholme, Scholomance, Naxxramas
  } },
  Raid = { name = "Raid", conditions = { InstanceType = is({ "Raid" }) } },
  Dungeon = { name = "Dungeon", conditions = { InstanceType = is({ "Dungeon" }) } },
}

function Situations.Definition(settings, key)
  local situations = settings.situations or Situations.PRESETS
  return situations[key]
end

function Situations.KeepsFishingPole(settings, key)
  local definition = Situations.Definition(settings, key)
  local condition = definition and definition.conditions and definition.conditions.FishingPole
  return condition ~= nil and not condition.negated
end

-- Display names for a list of Situation keys.
function Situations.Labels(keys, settings)
  local labels = {}
  for _, key in ipairs(keys) do
    local definition = Situations.Definition(settings or {}, key)
    labels[#labels + 1] = key == Situations.OPEN_WORLD and Situations.OPEN_WORLD_NAME
      or (definition and definition.name) or key
  end
  return labels
end

-- Tooltip keywords (enUS / deDE) below the name line that mark something
-- gatherable: ore veins, herbs, skinnable (or minable/herbable) corpses.
local GATHERING_KEYWORDS = {
  { kind = "Mining", words = { "Mining", "Bergbau" } },
  { kind = "Herbalism", words = { "Herbalism", "Kräuterkunde" } },
  { kind = "Skinning", words = { "Skinnable", "Skinning", "Kürschnerbar", "Kürschnerei", "Kürschnern" } },
}

function Situations.GatheringKind(lines)
  for i = 2, #lines do
    for _, entry in ipairs(GATHERING_KEYWORDS) do
      for _, word in ipairs(entry.words) do
        if lines[i]:find(word, 1, true) then return entry.kind end
      end
    end
  end
  return nil
end

function Situations.Detect(world, settings, now)
  local active = {}
  for _, key in ipairs(settings.order or Situations.ORDER) do
    local definition = Situations.Definition(settings, key)
    if key == Situations.OPEN_WORLD or (definition and Conditions.Active(definition.conditions, world, now or 0)) then
      active[#active + 1] = key
    end
  end
  return active
end
