local H = require("harness")
local test, eq = H.test, H.eq

print("Editor")

local function preset(core, key)
  return core.Situations.PRESETS[key]
end

test("the hint of a Preset says when it is active", function()
  local core = H.loadCore()
  local E = core.Editor
  eq({ E.Hint(preset(core, "Desert"), "Desert") },
    { "Active when mounted and in Durotar, The Barrens, Thousand Needles +6.", false })
end)

test("every building block reads as a phrase, negated ones with not", function()
  local core = H.loadCore()
  local E = core.Editor
  local function hint(key) return (E.Hint(preset(core, key), key)) end
  eq(hint("Fishing"), "Active when holding a fishing pole.")
  eq(hint("Mining"), "Active when hovering ore veins.")
  eq(hint("Battleground"), "Active when in a battleground.")
  eq(hint("UndeadArea"), "Active when in Stratholme, Scholomance, Naxxramas.")
  local tanaris = core.ZoneList.Get("zone", 1446)
  eq(E.Hint({ conditions = {
    Mounted = { negated = false },
    InstanceType = { negated = true, values = { "Dungeon", "Raid" } },
    Place = { negated = true, values = { tanaris, { kind = "name", text = "Booty Bay" }, { kind = "id", id = 9001 },
      { kind = "current", mapID = 9002, name = "Forever Isle" } } },
    FishingPole = { negated = true },
    Gathering = { negated = false, values = { "Herbalism", "Skinning" } },
  } }, "Custom1"),
    "Active when mounted and not in a dungeon or a raid and not in Tanaris, \"Booty Bay\", 9001, Forever Isle"
      .. " and not holding a fishing pole and hovering herbs or skinnable corpses.")
  eq(hint("Raid"), "Active when in a raid.")
  eq(E.Hint({ conditions = { InstanceType = { negated = false, values = { "OpenWorld" } } } }, "Custom1"),
    "Active when in the open world.")
end)

test("a Situation that can never be active says so", function()
  local E = H.loadCore().Editor
  eq({ E.Hint({ conditions = {} }, "Custom1") }, { "No Conditions yet: never active.", true })
  eq({ E.Hint({ conditions = { Mounted = { negated = false }, Place = { negated = false, values = {} } } }, "Custom1") },
    { "Never active until Place has a value.", true })
  eq({ E.Hint({ conditions = { InstanceType = { negated = true, values = {} }, Gathering = { negated = false } } },
    "Custom1") }, { "Never active until Instance Type and Gathering have values.", true })
end)

test("Open World is always active", function()
  eq({ H.loadCore().Editor.Hint(nil, "OpenWorld") },
    { "Always active; base equipment, adopts items you put on by hand.", false })
end)

test("a chip shows the entry, typed and current entries with a NAME / ID / HERE tag and a tooltip", function()
  local core = H.loadCore()
  local E, Z = core.Editor, core.ZoneList
  local tanaris, zf = Z.Get("zone", 1446), Z.Get("instance", 209)
  local name, id = { kind = "name", text = "Booty Bay" }, { kind = "id", id = 9001 }
  local here = { kind = "current", mapID = 9002, name = "Forever Isle" }
  local hereInside = { kind = "current", mapID = 9003, instanceID = 777, name = "Forever Crypt" }
  eq({ E.EntryLabel(tanaris), E.EntryTag(tanaris) }, { "Tanaris" })
  eq({ E.EntryLabel(name), E.EntryTag(name) }, { "\"Booty Bay\"", "NAME" })
  eq({ E.EntryLabel(id), E.EntryTag(id) }, { "9001", "ID" })
  eq({ E.EntryLabel(here), E.EntryTag(here) }, { "Forever Isle", "HERE" })
  eq(E.EntryDetail(tanaris), { "Tanaris / Tanaris", "Zone, map ID 1446" })
  eq(E.EntryDetail(zf), { "Zul'Farrak / Zul'Farrak", "Instance, instance ID 209" })
  eq(E.EntryDetail(Z.Get("zone", 1441)), { "Thousand Needles / Tausend Nadeln", "Zone, map ID 1441" })
  eq(E.EntryDetail(here), { "Forever Isle", "Taken from where you stood: map ID 9002 (a zone)" })
  eq(E.EntryDetail(hereInside), { "Forever Crypt", "Taken from where you stood: instance ID 777 (an instance)" })
  eq(E.EntryDetail(id), { "Number 9001", "Matches the map ID outside instances, the instance ID inside." })
  eq(E.EntryDetail(name), { "Name \"Booty Bay\"",
    "Matches the zone or subzone name outside instances, the instance name inside; any case." })
end)

-- A picker row in short: "+Group 2" / "-Group" (open / collapsed, ticked count), "[x] Name 1446", "own Name NAME".
local function short(rows)
  local out = {}
  for _, row in ipairs(rows) do
    if row.kind == "group" then
      out[#out + 1] = (row.open and "-" or "+") .. row.name .. (row.count > 0 and (" " .. row.count) or "")
    elseif row.kind == "entry" then
      out[#out + 1] = (row.ticked and "[x] " or "[ ] ") .. row.entry.names[1] .. (row.other and (" (" .. row.other .. ")") or "")
        .. " " .. row.id
    elseif row.kind == "own" then
      out[#out + 1] = "own " .. row.label .. " " .. row.tag
    else
      out[#out + 1] = row.kind
    end
  end
  return out
end

test("the zone picker lists the groups with their ticked count, your entries on top", function()
  local core = H.loadCore()
  local E, Z = core.Editor, core.ZoneList
  local values = { Z.Get("zone", 1446), Z.Get("instance", 209), { kind = "name", text = "Booty Bay" },
    { kind = "current", mapID = 9002, name = "Forever Isle" } }
  local rows = E.PickerRows(values, "", { EasternKingdoms = true, Dungeons = true, Raids = true, Battlegrounds = true })
  local expected = { "-Your entries 2", "own \"Booty Bay\" NAME", "own Forever Isle HERE", "+Eastern Kingdoms",
    "-Kalimdor 1" }
  for _, entry in ipairs(Z.ENTRIES) do
    if Z.GroupOf(entry) == "Kalimdor" then
      expected[#expected + 1] = (entry.mapID == 1446 and "[x] " or "[ ] ") .. entry.names[1] .. " " .. entry.mapID
    end
  end
  for _, line in ipairs({ "+Dungeons 1", "+Raids", "+Battlegrounds" }) do expected[#expected + 1] = line end
  eq(short(rows), expected)
end)

test("searching opens every group with a hit and shows the deDE name next to the enUS one", function()
  local core = H.loadCore()
  local E, Z = core.Editor, core.ZoneList
  local rows = E.PickerRows({ Z.Get("zone", 1422) }, "pest", { EasternKingdoms = true })
  eq(short(rows), { "-Eastern Kingdoms 1", "[ ] Eastern Plaguelands (Östliche Pestländer) 1423",
    "[x] Western Plaguelands (Westliche Pestländer) 1422" })
  eq(short(E.PickerRows({}, "209", {})), { "-Dungeons", "[ ] Zul'Farrak i209" })
  eq(short(E.PickerRows({}, "Forever Isle", {})), { "none" })
  eq(short(E.PickerRows({ { kind = "id", id = 9001 } }, "Forever Isle", {})), { "-Your entries 1", "own 9001 ID", "none" })
end)

test("the picker's one-line message says what a typed entry or Add current zone did", function()
  local core = H.loadCore()
  local E, Z = core.Editor, core.ZoneList
  local needles = Z.Get("zone", 1441)
  eq(E.AddedMessage("tausend nadeln", needles, true), "\"tausend nadeln\" is Thousand Needles in the Zone List: ticked there.")
  eq(E.AddedMessage("1441", needles, false), "\"1441\" is Thousand Needles in the Zone List: already ticked.")
  eq(E.AddedMessage("9001", { kind = "id", id = 9001 }, true), "Added the number 9001 (map ID or instance ID).")
  eq(E.AddedMessage("Booty Bay", { kind = "name", text = "Booty Bay" }, true),
    "Added the name \"Booty Bay\" (zone or subzone, any case).")
  eq(E.AddedMessage("booty bay", { kind = "name", text = "booty bay" }, false), "\"booty bay\" is already picked.")
  eq(E.AddedMessage(nil, needles, true), "Thousand Needles is in the Zone List: ticked there.")
  eq(E.AddedMessage(nil, needles, false), "Thousand Needles is in the Zone List: already ticked.")
  eq(E.AddedMessage(nil, { kind = "current", mapID = 9002, name = "Forever Isle" }, true),
    "Added Forever Isle (map ID 9002) from where you stand.")
  eq(E.AddedMessage(nil, { kind = "current", mapID = 9003, instanceID = 777, name = "Forever Crypt" }, true),
    "Added Forever Crypt (instance ID 777) from where you stand.")
  eq(E.AddedMessage(nil, { kind = "current", mapID = 9002, name = "Forever Isle" }, false), "Forever Isle is already picked.")
end)

test("the Delete question names the Situation, the gear it forgets and whether it can come back", function()
  local E = H.loadCore().Editor
  eq({ E.DeleteQuestion({ name = "Desert", preset = "Desert" }, 1) },
    { "Delete Desert?", "Its gear (1 item) is forgotten. You can add the Preset again with + Preset (with empty gear)." })
  eq({ E.DeleteQuestion({ name = "Riding" }, 3) }, { "Delete Riding?", "Its gear (3 items) is forgotten. This cannot be undone." })
  eq({ E.DeleteQuestion({ name = "Raid", preset = "Raid" }, 0) },
    { "Delete Raid?", "You can add the Preset again with + Preset (with empty gear)." })
end)

test("+ Preset counts the deleted Presets; without any it is plain (and greyed out in the tab)", function()
  local E = H.loadCore().Editor
  eq({ E.PresetButtonLabel(0), E.PresetButtonLabel(2) }, { "+ Preset", "+ Preset (2)" })
end)
