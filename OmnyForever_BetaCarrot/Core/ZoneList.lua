-- BetaCarrot: the Zone List (pure Lua data, no WoW API).
--
-- Every Classic Era zone (Eastern Kingdoms, Kalimdor, the capitals included),
-- dungeon, raid and battleground as a Place entry (see Conditions):
--   { kind = "zone", mapID, names }          uiMapID, Classic Era numbering (14xx)
--   { kind = "instance", instanceID, names } instance ID (8th return of GetInstanceInfo())
-- names = { enUS, deDE, other spellings... }; the names are the fallback when
-- the game reports no ID, and what a typed name and the search match.
-- No two entries share an ID (map IDs and instance IDs together) or a name.
--
-- ZoneList.GROUPS   { { key, name }, ... } in picker order
-- ZoneList.ENTRIES  every entry, by group, then by enUS name
-- ZoneList.Get(kind, id) -> the entry | nil
-- ZoneList.GroupOf(entry) -> group key | nil (by kind and ID, so a saved copy works too)
--
-- IDs are Classic Era's and unverified on Forever. Entries marked UNSURE below
-- have a name (or ID) we are not sure of; see docs/SPEC.md.
local _, ns = ...

local ZoneList = {}
ns.ZoneList = ZoneList

ZoneList.GROUPS = {
  { key = "EasternKingdoms", name = "Eastern Kingdoms" },
  { key = "Kalimdor", name = "Kalimdor" },
  { key = "Dungeons", name = "Dungeons" },
  { key = "Raids", name = "Raids" },
  { key = "Battlegrounds", name = "Battlegrounds" },
}

-- { group, kind, ID, enUS, deDE, other spellings... }
local DATA = {
  { "EasternKingdoms", "zone", 1416, "Alterac Mountains", "Alteracgebirge" },
  { "EasternKingdoms", "zone", 1417, "Arathi Highlands", "Arathihochland" },
  { "EasternKingdoms", "zone", 1418, "Badlands", "Ödland" },
  { "EasternKingdoms", "zone", 1419, "Blasted Lands", "Verwüstete Lande" },
  { "EasternKingdoms", "zone", 1428, "Burning Steppes", "Brennende Steppe" },
  { "EasternKingdoms", "zone", 1430, "Deadwind Pass", "Gebirgspass der Totenwinde" },
  { "EasternKingdoms", "zone", 1426, "Dun Morogh", "Dun Morogh" },
  { "EasternKingdoms", "zone", 1431, "Duskwood", "Dämmerwald" },
  { "EasternKingdoms", "zone", 1423, "Eastern Plaguelands", "Östliche Pestländer" },
  { "EasternKingdoms", "zone", 1429, "Elwynn Forest", "Wald von Elwynn" },
  { "EasternKingdoms", "zone", 1424, "Hillsbrad Foothills", "Vorgebirge des Hügellands" },
  { "EasternKingdoms", "zone", 1455, "Ironforge", "Eisenschmiede" },
  { "EasternKingdoms", "zone", 1432, "Loch Modan", "Loch Modan" },
  { "EasternKingdoms", "zone", 1433, "Redridge Mountains", "Rotkammgebirge" },
  { "EasternKingdoms", "zone", 1427, "Searing Gorge", "Sengende Schlucht" },
  { "EasternKingdoms", "zone", 1421, "Silverpine Forest", "Silberwald" },
  { "EasternKingdoms", "zone", 1453, "Stormwind City", "Sturmwind" },
  { "EasternKingdoms", "zone", 1434, "Stranglethorn Vale", "Schlingendorntal" },
  { "EasternKingdoms", "zone", 1435, "Swamp of Sorrows", "Sümpfe des Elends" },
  -- UNSURE: deDE with or without the article.
  { "EasternKingdoms", "zone", 1425, "The Hinterlands", "Das Hinterland", "Hinterland" },
  { "EasternKingdoms", "zone", 1420, "Tirisfal Glades", "Tirisfal" },
  { "EasternKingdoms", "zone", 1458, "Undercity", "Unterstadt" },
  { "EasternKingdoms", "zone", 1422, "Western Plaguelands", "Westliche Pestländer" },
  { "EasternKingdoms", "zone", 1436, "Westfall", "Westfall" },
  { "EasternKingdoms", "zone", 1437, "Wetlands", "Sumpfland" },

  { "Kalimdor", "zone", 1440, "Ashenvale", "Eschental" },
  { "Kalimdor", "zone", 1447, "Azshara", "Azshara" },
  { "Kalimdor", "zone", 1439, "Darkshore", "Dunkelküste" },
  { "Kalimdor", "zone", 1457, "Darnassus", "Darnassus" },
  { "Kalimdor", "zone", 1443, "Desolace", "Desolace" },
  { "Kalimdor", "zone", 1411, "Durotar", "Durotar" },
  { "Kalimdor", "zone", 1445, "Dustwallow Marsh", "Düstermarschen" },
  { "Kalimdor", "zone", 1448, "Felwood", "Teufelswald" },
  { "Kalimdor", "zone", 1444, "Feralas", "Feralas" },
  { "Kalimdor", "zone", 1450, "Moonglade", "Mondlichtung" },
  { "Kalimdor", "zone", 1412, "Mulgore", "Mulgore" },
  { "Kalimdor", "zone", 1454, "Orgrimmar", "Orgrimmar" },
  { "Kalimdor", "zone", 1451, "Silithus", "Silithus" },
  { "Kalimdor", "zone", 1442, "Stonetalon Mountains", "Steinkrallengebirge" },
  { "Kalimdor", "zone", 1446, "Tanaris", "Tanaris" },
  { "Kalimdor", "zone", 1438, "Teldrassil", "Teldrassil" },
  -- "Das Brachland" is the spelling of BetaCarrot's Desert list since 1.3.0.
  { "Kalimdor", "zone", 1413, "The Barrens", "Brachland", "Das Brachland" },
  { "Kalimdor", "zone", 1441, "Thousand Needles", "Tausend Nadeln" },
  { "Kalimdor", "zone", 1456, "Thunder Bluff", "Donnerfels" },
  { "Kalimdor", "zone", 1449, "Un'Goro Crater", "Krater von Un'Goro" },
  { "Kalimdor", "zone", 1452, "Winterspring", "Winterquell" },

  { "Dungeons", "instance", 48, "Blackfathom Deeps", "Tiefschwarze Grotte" },
  { "Dungeons", "instance", 230, "Blackrock Depths", "Schwarzfelstiefen" },
  -- Lower and Upper Blackrock Spire share the instance ID.
  { "Dungeons", "instance", 229, "Blackrock Spire", "Schwarzfelsspitze" },
  { "Dungeons", "instance", 429, "Dire Maul", "Düsterbruch" },
  { "Dungeons", "instance", 90, "Gnomeregan", "Gnomeregan" },
  { "Dungeons", "instance", 349, "Maraudon", "Maraudon" },
  -- UNSURE: deDE with or without the article.
  { "Dungeons", "instance", 389, "Ragefire Chasm", "Flammenschlund", "Der Flammenschlund" },
  { "Dungeons", "instance", 129, "Razorfen Downs", "Hügel der Klingenhauer" },
  { "Dungeons", "instance", 47, "Razorfen Kraul", "Kral der Klingenhauer" },
  -- UNSURE: deDE "Das Scharlachrote Kloster" or "Scharlachrotes Kloster".
  { "Dungeons", "instance", 189, "Scarlet Monastery", "Das Scharlachrote Kloster", "Scharlachrotes Kloster" },
  { "Dungeons", "instance", 289, "Scholomance", "Scholomance" },
  { "Dungeons", "instance", 33, "Shadowfang Keep", "Burg Schattenfang" },
  { "Dungeons", "instance", 329, "Stratholme", "Stratholme" },
  -- UNSURE: the zone text inside may be "The Temple of Atal'Hakkar" (deDE "Der
  -- Tempel von Atal'Hakkar") rather than the dungeon's name.
  { "Dungeons", "instance", 109, "Sunken Temple", "Der Tempel von Atal'Hakkar", "The Temple of Atal'Hakkar",
    "Versunkener Tempel" },
  { "Dungeons", "instance", 36, "The Deadmines", "Die Todesminen" },
  { "Dungeons", "instance", 34, "The Stockade", "Das Verlies", "Stormwind Stockade" },
  { "Dungeons", "instance", 70, "Uldaman", "Uldaman" },
  { "Dungeons", "instance", 43, "Wailing Caverns", "Die Höhlen des Wehklagens" },
  { "Dungeons", "instance", 209, "Zul'Farrak", "Zul'Farrak" },

  { "Raids", "instance", 469, "Blackwing Lair", "Pechschwingenhort" },
  { "Raids", "instance", 409, "Molten Core", "Geschmolzener Kern" },
  { "Raids", "instance", 533, "Naxxramas", "Naxxramas" },
  { "Raids", "instance", 249, "Onyxia's Lair", "Onyxias Hort" },
  { "Raids", "instance", 509, "Ruins of Ahn'Qiraj", "Ruinen von Ahn'Qiraj" },
  -- UNSURE: the zone text inside may be "Ahn'Qiraj Temple" / "Ahn'Qiraj".
  { "Raids", "instance", 531, "Temple of Ahn'Qiraj", "Tempel von Ahn'Qiraj", "Ahn'Qiraj Temple" },
  { "Raids", "instance", 309, "Zul'Gurub", "Zul'Gurub" },

  { "Battlegrounds", "instance", 30, "Alterac Valley", "Alteractal" },
  { "Battlegrounds", "instance", 529, "Arathi Basin", "Arathibecken" },
  { "Battlegrounds", "instance", 489, "Warsong Gulch", "Kriegshymnenschlucht" },
}

ZoneList.ENTRIES = {}
local byKey, groupByKey = {}, {}

local function keyOf(kind, id) return kind .. ":" .. tostring(id) end

for _, row in ipairs(DATA) do
  local group, kind, id = row[1], row[2], row[3]
  local entry = { kind = kind, names = { select(4, unpack(row)) } }
  if kind == "zone" then entry.mapID = id else entry.instanceID = id end
  ZoneList.ENTRIES[#ZoneList.ENTRIES + 1] = entry
  byKey[keyOf(kind, id)] = entry
  groupByKey[keyOf(kind, id)] = group
end

function ZoneList.Get(kind, id)
  return byKey[keyOf(kind, id)]
end

function ZoneList.GroupOf(entry)
  if type(entry) ~= "table" then return nil end
  return groupByKey[keyOf(entry.kind, entry.mapID or entry.instanceID)]
end

local function matches(entry, query)
  if tostring(entry.mapID or entry.instanceID):find(query, 1, true) then return true end
  for _, name in ipairs(entry.names) do
    if ns.Conditions.Fold(name):find(query, 1, true) then return true end
  end
  return false
end

-- ZoneList.Search(text) -> { { key, name, entries }, ... }: the groups with
-- an entry whose ID or a name (enUS, deDE, any case) contains `text`, in
-- picker order; a blank text gives every entry.
function ZoneList.Search(text)
  local trimmed = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local query = ns.Conditions.Fold(trimmed)
  local result = {}
  for _, group in ipairs(ZoneList.GROUPS) do
    local hits = {}
    for _, entry in ipairs(ZoneList.ENTRIES) do
      if ZoneList.GroupOf(entry) == group.key and (query == "" or matches(entry, query)) then
        hits[#hits + 1] = entry
      end
    end
    if #hits > 0 then result[#result + 1] = { key = group.key, name = group.name, entries = hits } end
  end
  return result
end

-- ZoneList.Describe(world) -> one line for /carrot debug: the list entry where
-- the player stands and whether its ID matches what the game reports (the IDs
-- are unverified on Forever) or only its name.
function ZoneList.Describe(world)
  local entry = ns.Conditions.EntryFromWorld(world, ZoneList.ENTRIES)
  if entry.kind == "current" then return "Zone List: not listed" end
  local label, listed, reported = "map ID", entry.mapID, world.mapID
  if entry.kind == "instance" then label, listed, reported = "instance ID", entry.instanceID, world.instanceID end
  if listed == reported then
    return string.format("Zone List: %s, %s %d matches", entry.names[1], label, listed)
  end
  return string.format("Zone List: %s by name only (list %s %d, game %s)", entry.names[1], label, listed,
    tostring(reported))
end
