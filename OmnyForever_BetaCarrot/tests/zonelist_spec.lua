local H = require("harness")
local test, eq = H.test, H.eq

print("Zone List")

local function ids(entry) return entry.mapID or entry.instanceID end

test("every entry is a zone or an instance with an ID, an enUS and a deDE name and a group", function()
  local core = H.loadCore()
  local Z = core.ZoneList
  local groups = {}
  for _, group in ipairs(Z.GROUPS) do groups[group.key] = true end
  assert(#Z.ENTRIES > 0, "the list is empty")
  for _, entry in ipairs(Z.ENTRIES) do
    local what = tostring(entry.names and entry.names[1])
    assert(entry.kind == "zone" or entry.kind == "instance", what .. ": kind " .. tostring(entry.kind))
    if entry.kind == "zone" then
      assert(type(entry.mapID) == "number" and entry.instanceID == nil, what .. ": a zone has a map ID only")
    else
      assert(type(entry.instanceID) == "number" and entry.mapID == nil, what .. ": an instance has an instance ID only")
    end
    assert(type(entry.names[1]) == "string" and entry.names[1] ~= "", what .. ": enUS name")
    assert(type(entry.names[2]) == "string" and entry.names[2] ~= "", what .. ": deDE name")
    assert(groups[Z.GroupOf(entry)], what .. ": group " .. tostring(Z.GroupOf(entry)))
  end
end)

test("no two entries share an ID or a name, so a typed number or name is never ambiguous", function()
  local core = H.loadCore()
  local Z = core.ZoneList
  local seenID, seenName = {}, {}
  for _, entry in ipairs(Z.ENTRIES) do
    local id = ids(entry)
    assert(not seenID[id], "ID " .. id .. " twice: " .. tostring(seenID[id]) .. ", " .. entry.names[1])
    seenID[id] = entry.names[1]
    for _, name in ipairs(entry.names) do
      local key = core.Conditions.Fold(name)
      assert(not seenName[key] or seenName[key] == entry, "name " .. name .. " twice")
      seenName[key] = entry
    end
  end
end)

test("the groups hold every Classic Era zone, dungeon, raid and battleground, in picker order", function()
  local Z = H.loadCore().ZoneList
  local keys, counts = {}, {}
  for _, group in ipairs(Z.GROUPS) do keys[#keys + 1] = group.key end
  eq(keys, { "EasternKingdoms", "Kalimdor", "Dungeons", "Raids", "Battlegrounds" })
  for _, entry in ipairs(Z.ENTRIES) do
    local group = Z.GroupOf(entry)
    counts[group] = (counts[group] or 0) + 1
  end
  -- 22 + 3 capitals, 18 + 3 capitals, 19 dungeons (Blackrock Spire once), 7 raids, 3 battlegrounds
  eq(counts, { EasternKingdoms = 25, Kalimdor = 21, Dungeons = 19, Raids = 7, Battlegrounds = 3 })
  eq(Z.Get("zone", 1446), { kind = "zone", mapID = 1446, names = { "Tanaris", "Tanaris" } })
  eq(Z.Get("zone", 1453).names[2], "Sturmwind")
  eq(Z.Get("instance", 329).names[1], "Stratholme")
  eq(Z.GroupOf(Z.Get("instance", 533)), "Raids")
  eq(Z.GroupOf({ kind = "instance", instanceID = 489 }), "Battlegrounds", "a saved copy has its group too")
  eq(Z.Get("zone", 489), nil, "489 is an instance ID")
end)

local function found(groups)
  local names = {}
  for _, group in ipairs(groups) do
    for _, entry in ipairs(group.entries) do names[#names + 1] = group.key .. ":" .. entry.names[1] end
  end
  return names
end

test("search: substring of the enUS or deDE name or the ID, any case, grouped in picker order", function()
  local Z = H.loadCore().ZoneList
  eq(found(Z.Search("plague")), { "EasternKingdoms:Eastern Plaguelands", "EasternKingdoms:Western Plaguelands" })
  eq(found(Z.Search("PESTL")), { "EasternKingdoms:Eastern Plaguelands", "EasternKingdoms:Western Plaguelands" },
    "deDE, any case")
  eq(found(Z.Search("öd")), { "EasternKingdoms:Badlands" }, "umlaut in lower case")
  eq(found(Z.Search("ÖD")), { "EasternKingdoms:Badlands" }, "umlaut in upper case")
  eq(found(Z.Search("zul'")), { "Dungeons:Zul'Farrak", "Raids:Zul'Gurub" })
  eq(found(Z.Search("1446")), { "Kalimdor:Tanaris" }, "a map ID")
  eq(found(Z.Search("489")), { "Battlegrounds:Warsong Gulch" }, "an instance ID")
  eq(found(Z.Search("a.b")), {}, "dots are not patterns")
  eq(found(Z.Search("nothing like it")), {})
end)

test("search: an empty or blank text gives every group with every entry", function()
  local Z = H.loadCore().ZoneList
  for _, text in ipairs({ "", "   ", false }) do
    local groups = Z.Search(text or nil)
    eq(#groups, 5)
    eq(groups[1].name, "Eastern Kingdoms")
    eq(#found(groups), #Z.ENTRIES)
  end
end)

test("the Presets' Places and the Plaguelands are Zone List entries (same kind, ID and names)", function()
  local core = H.loadCore()
  local Z, S = core.ZoneList, core.Situations
  local function listed(entry, what)
    local id = entry.mapID or entry.instanceID
    eq(entry, Z.Get(entry.kind, id), what .. " " .. tostring(id))
  end
  local checked = 0
  for key, preset in pairs(S.PRESETS) do
    local place = preset.conditions.Place
    for _, entry in ipairs(place and place.values or {}) do listed(entry, key); checked = checked + 1 end
  end
  for _, entry in ipairs(S.PLAGUELANDS) do listed(entry, "Plaguelands"); checked = checked + 1 end
  eq(checked, 9 + 3 + 2, "Desert, Undead Area, Plaguelands")
end)

local function open(mapID, zone, sub)
  return { instanceType = "none", mapID = mapID, zoneText = zone, subZoneText = sub }
end
local function inside(kind, instanceID, zone, mapID)
  return { instanceType = kind, instanceID = instanceID, zoneText = zone, mapID = mapID }
end

test("a typed name or number in the Zone List ticks that entry (enUS, deDE, any case, either ID)", function()
  local core = H.loadCore()
  local C, Z = core.Conditions, core.ZoneList
  local list = Z.ENTRIES
  eq(C.EntryFromText("Tanaris", list), Z.Get("zone", 1446))
  eq(C.EntryFromText("tausend nadeln", list), Z.Get("zone", 1441))
  eq(C.EntryFromText("ÖSTLICHE PESTLÄNDER", list), Z.Get("zone", 1423))
  eq(C.EntryFromText("Das Brachland", list), Z.Get("zone", 1413))
  eq(C.EntryFromText("1446", list), Z.Get("zone", 1446))
  eq(C.EntryFromText("Kriegshymnenschlucht", list), Z.Get("instance", 489))
  eq(C.EntryFromText("329", list), Z.Get("instance", 329))
  eq(C.EntryFromText("Booty Bay", list), { kind = "name", text = "Booty Bay" }, "a subzone is no list entry")
  eq(C.EntryFromText("9001", list), { kind = "id", id = 9001 })
end)

test("Add current zone ticks the list entry where the player stands, otherwise a current entry", function()
  local core = H.loadCore()
  local C, Z = core.Conditions, core.ZoneList
  local list = Z.ENTRIES
  eq(C.EntryFromWorld(open(1446, "Tanaris", "Gadgetzan"), list), Z.Get("zone", 1446))
  eq(C.EntryFromWorld(open(nil, "Sturmwind"), list), Z.Get("zone", 1453), "by the deDE name without a map ID")
  eq(C.EntryFromWorld(inside("party", 70, "Uldaman", 1418), list), Z.Get("instance", 70), "Uldaman, not the Badlands")
  eq(C.EntryFromWorld(inside("pvp", 489, "Warsong Gulch"), list), Z.Get("instance", 489))
  eq(C.EntryFromWorld(inside("raid", nil, "Naxxramas"), list), Z.Get("instance", 533), "by name inside")
  eq(C.EntryFromWorld(open(9001, "Forever Isle", "Cove"), list),
    { kind = "current", mapID = 9001, name = "Forever Isle" })
end)

test("the debug line says whether the Zone List knows the place by its ID or only by its name", function()
  local Z = H.loadCore().ZoneList
  eq(Z.Describe(open(1446, "Tanaris", "Gadgetzan")), "Zone List: Tanaris, map ID 1446 matches")
  eq(Z.Describe(open(71, "Tanaris")), "Zone List: Tanaris by name only (list map ID 1446, game 71)")
  eq(Z.Describe(open(nil, "Tausend Nadeln")), "Zone List: Thousand Needles by name only (list map ID 1441, game nil)")
  eq(Z.Describe(inside("party", 329, "Stratholme", 2017)), "Zone List: Stratholme, instance ID 329 matches")
  eq(Z.Describe(inside("pvp", 2107, "Arathi Basin")),
    "Zone List: Arathi Basin by name only (list instance ID 529, game 2107)")
  eq(Z.Describe(open(9001, "Forever Isle")), "Zone List: not listed")
end)

test("Add current zone and the debug line prefer the entry whose ID matches over an earlier one matching by name", function()
  local core = H.loadCore()
  local C, Z = core.Conditions, core.ZoneList
  -- Durotar comes before Tanaris in the list; the game reports Tanaris's map ID.
  eq(C.EntryFromWorld(open(1446, "Durotar"), Z.ENTRIES), Z.Get("zone", 1446))
  eq(Z.Describe(open(1446, "Durotar")), "Zone List: Tanaris, map ID 1446 matches")
  eq(C.EntryFromWorld(inside("party", 329, "Scholomance"), Z.ENTRIES), Z.Get("instance", 329))
end)
