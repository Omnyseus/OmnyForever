local H = require("harness")
local test, eq = H.test, H.eq

-- The fixed rules of BetaCarrot 1.4.1 (before Conditions), copied verbatim as
-- the oracle: the Presets must give the same active Situations for the same
-- `world`.
local OLD = {}
do
  local ORDER = { "Fishing", "Mining", "Herbalism", "Skinning",
    "Battleground", "Desert", "Mounted", "UndeadArea", "Raid", "Dungeon", "OpenWorld" }
  local UNDEAD_INSTANCE_IDS = { [329] = true, [289] = true, [533] = true }
  local PLAGUELANDS_MAP_IDS = { [1422] = true, [1423] = true }
  local UNDEAD_INSTANCE_NAMES = { ["Stratholme"] = true, ["Scholomance"] = true, ["Naxxramas"] = true }
  local PLAGUELANDS_NAMES = { ["Western Plaguelands"] = true, ["Eastern Plaguelands"] = true,
    ["Westliche Pestländer"] = true, ["Östliche Pestländer"] = true }
  local DESERT_MAP_IDS = { [1411] = true, [1413] = true, [1418] = true, [1419] = true, [1441] = true,
    [1443] = true, [1446] = true, [1451] = true }
  local DESERT_INSTANCE_IDS = { [209] = true }
  local DESERT_NAMES = { ["Durotar"] = true, ["The Barrens"] = true, ["Brachland"] = true,
    ["Das Brachland"] = true, ["Badlands"] = true, ["Ödland"] = true, ["Blasted Lands"] = true,
    ["Verwüstete Lande"] = true, ["Thousand Needles"] = true, ["Tausend Nadeln"] = true, ["Desolace"] = true,
    ["Tanaris"] = true, ["Silithus"] = true, ["Zul'Farrak"] = true }
  local function isDesertArea(world)
    if DESERT_INSTANCE_IDS[world.instanceID] or world.zoneText == "Zul'Farrak" then return true end
    if world.instanceType == "party" or world.instanceType == "raid" then return false end
    return DESERT_MAP_IDS[world.mapID] or DESERT_NAMES[world.zoneText] or false
  end
  local function isUndeadArea(world, settings)
    if UNDEAD_INSTANCE_IDS[world.instanceID] or UNDEAD_INSTANCE_NAMES[world.zoneText] then return true end
    if settings.plaguelands then
      return PLAGUELANDS_MAP_IDS[world.mapID] or PLAGUELANDS_NAMES[world.zoneText] or false
    end
    return false
  end
  function OLD.Detect(world, settings, now)
    local gathering = world.gathering
    local gatheringKind = gathering and (now or 0) - gathering.at < 10 and gathering.kind
    local mounted = world.mounted and not world.onTaxi or false
    local isActive = {
      Fishing = world.fishingPole,
      Mining = gatheringKind == "Mining",
      Herbalism = gatheringKind == "Herbalism",
      Skinning = gatheringKind == "Skinning",
      Battleground = world.instanceType == "pvp",
      Desert = mounted and isDesertArea(world),
      Mounted = mounted,
      UndeadArea = isUndeadArea(world, settings),
      Raid = world.instanceType == "raid",
      Dungeon = world.instanceType == "party",
      OpenWorld = true,
    }
    local active = {}
    for _, key in ipairs(settings.order or ORDER) do
      if isActive[key] then active[#active + 1] = key end
    end
    return active
  end
end

-- Realistic worlds as the adapter fills them: inside an instance the game
-- reports the instance type and (usually) the instance ID; outside "none".
local function open(mapID, zone, extra)
  local w = { instanceType = "none", mapID = mapID, zoneText = zone }
  for k, v in pairs(extra or {}) do w[k] = v end
  return w
end
local function inside(kind, instanceID, zone, extra)
  local w = { instanceType = kind, instanceID = instanceID, zoneText = zone }
  for k, v in pairs(extra or {}) do w[k] = v end
  return w
end
local MOUNTED = { mounted = true }
local WORLDS = {
  { "Elwynn on foot", open(1429, "Elwynn Forest", { subZoneText = "Goldshire" }) },
  { "Elwynn mounted", open(1429, "Elwynn Forest", MOUNTED) },
  { "Tanaris mounted", open(1446, "Tanaris", { mounted = true, subZoneText = "Gadgetzan" }) },
  { "Tanaris on foot", open(1446, "Tanaris") },
  { "Tanaris on a flight path", open(1446, "Tanaris", { mounted = true, onTaxi = true }) },
  { "Thousand Needles (deDE, no map ID)", open(nil, "Tausend Nadeln", MOUNTED) },
  { "The Barrens (deDE 'Das Brachland', no map ID)", open(nil, "Das Brachland", MOUNTED) },
  { "Badlands mounted", open(1418, "Badlands", MOUNTED) },
  { "Blasted Lands mounted", open(1419, "Blasted Lands", MOUNTED) },
  { "Silithus mounted", open(1451, "Silithus", MOUNTED) },
  { "Stranglethorn mounted", open(1434, "Stranglethorn Vale", MOUNTED) },
  { "Uldaman mounted", inside("party", 70, "Uldaman", MOUNTED) },
  { "Zul'Farrak mounted", inside("party", 209, "Zul'Farrak", MOUNTED) },
  { "Zul'Farrak mounted, no instance ID", inside("party", nil, "Zul'Farrak", MOUNTED) },
  { "Zul'Farrak on foot", inside("party", 209, "Zul'Farrak") },
  { "Stratholme", inside("party", 329, "Stratholme") },
  { "Stratholme mounted", inside("party", 329, "Stratholme", MOUNTED) },
  { "Stratholme, no instance ID", inside("party", nil, "Stratholme") },
  { "Scholomance", inside("party", 289, "Scholomance") },
  { "Naxxramas", inside("raid", 533, "Naxxramas") },
  { "Molten Core", inside("raid", 409, "Molten Core") },
  { "The Deadmines", inside("party", 36, "The Deadmines") },
  { "Western Plaguelands", open(1422, "Western Plaguelands") },
  { "Eastern Plaguelands mounted", open(1423, "Eastern Plaguelands", MOUNTED) },
  { "Eastern Plaguelands (deDE, no map ID)", open(nil, "Östliche Pestländer") },
  { "Warsong Gulch mounted", inside("pvp", 489, "Warsong Gulch", MOUNTED) },
  { "Warsong Gulch on foot", inside("pvp", 489, "Warsong Gulch") },
  { "an arena", inside("arena", 559, "Nagrand Arena") },
  { "fishing in Tanaris, mounted", open(1446, "Tanaris", { mounted = true, fishingPole = true }) },
  { "fishing in Stratholme", inside("party", 329, "Stratholme", { fishingPole = true }) },
  { "mining in Tanaris (inside the Gathering Hold)", open(1446, "Tanaris", { gathering = { kind = "Mining", at = 95 } }) },
  { "mining in Tanaris (Hold over)", open(1446, "Tanaris", { gathering = { kind = "Mining", at = 80 } }) },
  { "skinning mounted in the Barrens", open(1413, "The Barrens", { mounted = true, gathering = { kind = "Skinning", at = 99 } }) },
  { "herbalism in Naxxramas", inside("raid", 533, "Naxxramas", { gathering = { kind = "Herbalism", at = 99 } }) },
}
-- A Priority the player changed in 1.4.x (Dungeon on top, Undead Area above Desert).
local CUSTOM_ORDER = { "Dungeon", "Fishing", "Mining", "Herbalism", "Skinning", "UndeadArea", "Battleground",
  "Desert", "Mounted", "Raid", "OpenWorld" }

print("Conditions: Presets reproduce the old fixed rules")

test("for every world, the migrated Presets give the same active Situations as 1.4.1", function()
  local NOW = 100
  for _, plaguelands in ipairs({ false, true }) do
    for _, order in ipairs({ false, CUSTOM_ORDER }) do
      local saved = { version = 3, plaguelands = plaguelands, order = order or nil, assignments = {} }
      local db = H.loadCore().Settings.Load(saved, {})
      local Situations = H.loadCore().Situations
      for _, case in ipairs(WORLDS) do
        local name, world = case[1], case[2]
        local expected = OLD.Detect(world, { plaguelands = plaguelands, order = order or nil }, NOW)
        eq(Situations.Detect(world, db, NOW), expected,
          name .. (plaguelands and " (Plaguelands on)" or "") .. (order and " (custom order)" or ""))
      end
    end
  end
end)

print("Conditions: building blocks, AND / OR / not")

local TANARIS = { kind = "zone", mapID = 1446, names = { "Tanaris" } }
local DUROTAR = { kind = "zone", mapID = 1411, names = { "Durotar" } }

-- Detect with only the given own Situations (plus Open World), in the given order.
local function activeWith(situations, world, now)
  local order = {}
  for _, s in ipairs(situations) do order[#order + 1] = s.key end
  order[#order + 1] = "OpenWorld"
  local defs = {}
  for _, s in ipairs(situations) do defs[s.key] = { name = s.key, conditions = s.conditions } end
  return H.loadCore().Situations.Detect(world, { order = order, situations = defs }, now or 100)
end

test("all Conditions must hold (AND): mounted and not in Tanaris", function()
  local riding = { key = "Riding", conditions = {
    Mounted = { negated = false },
    Place = { negated = true, values = { TANARIS } },
  } }
  eq(activeWith({ riding }, open(1429, "Elwynn Forest", MOUNTED)), { "Riding", "OpenWorld" })
  eq(activeWith({ riding }, open(1446, "Tanaris", MOUNTED)), { "OpenWorld" }, "in Tanaris")
  eq(activeWith({ riding }, open(1429, "Elwynn Forest")), { "OpenWorld" }, "on foot")
end)

local function only(conditions) return { { key = "X", conditions = conditions } } end
local function isActive(conditions, world, now)
  return activeWith(only(conditions), world, now)[1] == "X"
end
local function is(values) return { negated = false, values = values } end
local function isNot(values) return { negated = true, values = values } end

test("several values: one of them is enough (OR)", function()
  local place = { Place = is({ TANARIS, DUROTAR }) }
  eq(isActive(place, open(1446, "Tanaris")), true)
  eq(isActive(place, open(1411, "Durotar")), true)
  eq(isActive(place, open(1429, "Elwynn Forest")), false)
end)

test("Instance Type: Open World, Dungeon, Raid, Battleground; an arena is none of them", function()
  local function types(world)
    local found = {}
    for _, value in ipairs({ "OpenWorld", "Dungeon", "Raid", "Battleground" }) do
      if isActive({ InstanceType = is({ value }) }, world) then found[#found + 1] = value end
    end
    return found
  end
  eq(types(open(1429, "Elwynn Forest")), { "OpenWorld" })
  eq(types({}), { "OpenWorld" }, "no instance info: the open world")
  eq(types(inside("party", 36, "The Deadmines")), { "Dungeon" })
  eq(types(inside("raid", 409, "Molten Core")), { "Raid" })
  eq(types(inside("pvp", 489, "Warsong Gulch")), { "Battleground" })
  eq(types(inside("arena", 559, "Nagrand Arena")), {})
  eq(isActive({ InstanceType = isNot({ "Dungeon", "Raid" }) }, inside("party", 36, "The Deadmines")), false)
  eq(isActive({ InstanceType = isNot({ "Dungeon", "Raid" }) }, open(1429, "Elwynn Forest")), true)
end)

test("Gathering: the mouseover kind, held for the Gathering Hold", function()
  local herbsOrOre = { Gathering = is({ "Mining", "Herbalism" }) }
  eq(isActive(herbsOrOre, { gathering = { kind = "Herbalism", at = 95 } }, 100), true)
  eq(isActive(herbsOrOre, { gathering = { kind = "Herbalism", at = 90 } }, 100), false, "Hold over (10 s)")
  eq(isActive(herbsOrOre, { gathering = { kind = "Skinning", at = 99 } }, 100), false)
  eq(isActive(herbsOrOre, {}, 100), false)
end)

test("Mounted and Fishing Pole, and their negation", function()
  eq(isActive({ Mounted = { negated = false } }, { mounted = true, onTaxi = true }), false, "a flight path")
  eq(isActive({ Mounted = { negated = true } }, {}), true, "not mounted, on foot")
  eq(isActive({ FishingPole = { negated = false } }, { fishingPole = true }), true)
  eq(isActive({ FishingPole = { negated = true }, Mounted = { negated = false } }, { mounted = true }), true)
end)

test("a Condition without values never holds, not even negated; no Conditions: never active", function()
  local world = open(1446, "Tanaris", MOUNTED)
  eq(isActive({ Place = is({}) }, world), false)
  eq(isActive({ Place = isNot({}) }, world), false)
  eq(isActive({ Gathering = isNot({}) }, world), false)
  eq(isActive({ InstanceType = is({}), Mounted = { negated = false } }, world), false)
  eq(isActive({}, world), false)
end)

print("Conditions: the Place rule")

local BADLANDS = { kind = "zone", mapID = 1418, names = { "Badlands", "Ödland" } }
local WPL = { kind = "zone", mapID = 1422, names = { "Western Plaguelands", "Westliche Pestländer" } }
local STRAT = { kind = "instance", instanceID = 329, names = { "Stratholme" } }

test("inside an instance only instance entries match, outside only zone entries", function()
  eq(isActive({ Place = is({ BADLANDS }) }, inside("party", 70, "Uldaman", { mapID = 1418 })), false,
    "Uldaman is not the Badlands")
  eq(isActive({ Place = is({ BADLANDS }) }, open(1418, "Badlands")), true)
  eq(isActive({ Place = is({ WPL }) }, inside("party", 329, "Stratholme", { mapID = 1422 })), false,
    "Stratholme is not the Plaguelands")
  eq(isActive({ Place = is({ STRAT }) }, inside("party", 329, "Stratholme")), true)
  eq(isActive({ Place = is({ STRAT }) }, open(1423, "Stratholme")), false, "a zone named like the instance")
end)

test("zone and instance names are the fallback, in any case and either language", function()
  eq(isActive({ Place = is({ BADLANDS }) }, open(nil, "ödland")), true)
  eq(isActive({ Place = is({ BADLANDS }) }, open(nil, "ÖDLAND")), true)
  eq(isActive({ Place = is({ STRAT }) }, inside("party", nil, "stratholme")), true)
end)

test("a typed name matches the zone or the subzone outside, the instance name inside", function()
  local bootyBay = { Place = is({ { kind = "name", text = "booty bay" } }) }
  eq(isActive(bootyBay, open(1434, "Stranglethorn Vale", { subZoneText = "Booty Bay" })), true)
  eq(isActive(bootyBay, open(1434, "Stranglethorn Vale", { subZoneText = "Grom'gol Base Camp" })), false)
  eq(isActive({ Place = is({ { kind = "name", text = "Schlingendorntal" } }) },
    open(1434, "Schlingendorntal", { subZoneText = "Beutebucht" })), true, "a zone name in deDE")
  local strat = { Place = is({ { kind = "name", text = "Stratholme" } }) }
  eq(isActive(strat, inside("party", 329, "Stratholme")), true)
  eq(isActive(strat, open(1423, "Eastern Plaguelands", { subZoneText = "Stratholme" })), true,
    "outside, the subzone in front of the gate")
  eq(isActive({ Place = is({ { kind = "name", text = "Booty Bay" } }) },
    inside("party", 36, "The Deadmines", { subZoneText = "Booty Bay" })), false, "inside, subzones do not count")
end)

test("a typed number is a map ID outside and an instance ID inside", function()
  local n1446 = { Place = is({ { kind = "id", id = 1446 } }) }
  eq(isActive(n1446, open(1446, "Tanaris")), true)
  eq(isActive(n1446, inside("party", 1446, "Somewhere")), true)
  eq(isActive({ Place = is({ { kind = "id", id = 209 } }) }, inside("party", 209, "Zul'Farrak", { mapID = 1446 })), true)
  eq(isActive({ Place = is({ { kind = "id", id = 1446 } }) }, inside("party", 209, "Zul'Farrak", { mapID = 1446 })),
    false, "inside Zul'Farrak, Tanaris' map ID does not count")
end)

test("a current-zone entry is a zone entry, or an instance entry when taken inside one", function()
  local isle = { kind = "current", mapID = 9001, name = "Forever Isle" }
  local cave = { kind = "current", mapID = 9002, instanceID = 9100, name = "Forever Cave" }
  eq(isActive({ Place = is({ isle }) }, open(9001, "Forever Isle")), true)
  eq(isActive({ Place = is({ isle }) }, inside("party", 9100, "Forever Cave", { mapID = 9001 })), false)
  eq(isActive({ Place = is({ cave }) }, inside("party", 9100, "Forever Cave")), true)
  eq(isActive({ Place = is({ cave }) }, open(9002, "Forever Isle")), false)
end)

print("Conditions: Place entries from typed text and from where the player stands")

local NEEDLES = { kind = "zone", mapID = 1441, names = { "Thousand Needles", "Tausend Nadeln" } }
local ZF = { kind = "instance", instanceID = 209, names = { "Zul'Farrak" } }
local LIST = { TANARIS, NEEDLES, ZF }

test("a typed name or number in the Zone List becomes that list entry", function()
  local C = H.loadCore().Conditions
  eq(C.EntryFromText("Tanaris", LIST), TANARIS)
  eq(C.EntryFromText("  tausend nadeln ", LIST), NEEDLES, "deDE, any case, trimmed")
  eq(C.EntryFromText("1446", LIST), TANARIS)
  eq(C.EntryFromText("209", LIST), ZF)
end)

test("otherwise a typed number is an ID entry and a typed name a name entry; empty gives nothing", function()
  local C = H.loadCore().Conditions
  eq(C.EntryFromText("9001", LIST), { kind = "id", id = 9001 })
  eq(C.EntryFromText(" Booty Bay ", LIST), { kind = "name", text = "Booty Bay" })
  eq(C.EntryFromText("   ", LIST), nil)
  eq(C.EntryFromText("Gadgetzan", nil), { kind = "name", text = "Gadgetzan" }, "no Zone List")
end)

test("the current zone ticks its list entry, or becomes a current entry without the subzone", function()
  local C = H.loadCore().Conditions
  eq(C.EntryFromWorld(open(1446, "Tanaris", { subZoneText = "Gadgetzan" }), LIST), TANARIS)
  eq(C.EntryFromWorld(inside("party", 209, "Zul'Farrak", { mapID = 1446 }), LIST), ZF,
    "inside Zul'Farrak it is the instance, not Tanaris")
  eq(C.EntryFromWorld(open(9001, "Forever Isle", { subZoneText = "Cove" }), LIST),
    { kind = "current", mapID = 9001, name = "Forever Isle" })
  eq(C.EntryFromWorld(inside("party", 9100, "Forever Cave", { mapID = 9002 }), LIST),
    { kind = "current", mapID = 9002, instanceID = 9100, name = "Forever Cave" })
  eq(C.EntryFromWorld(open(nil, "Tausend Nadeln"), LIST), NEEDLES, "by name when the map ID is unknown")
end)
