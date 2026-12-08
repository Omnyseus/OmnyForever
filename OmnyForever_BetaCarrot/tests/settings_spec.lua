local H = require("harness")
local test, eq = H.test, H.eq

local CARROT, SEAL, ROSE, A, B = 11122, 13209, 274648, 1001, 1002

print("Settings")

test("a fresh character gets the Carrot for Mounted and its current trinkets as Open World", function()
  local db = H.loadCore().Settings.Load(nil, { [13] = A, [14] = B })
  eq(db.paused, false)
  eq(db.assignments.Mounted, { [13] = CARROT })
  eq(db.assignments.OpenWorld, { [13] = A, [14] = B })
  eq(db.assignments.UndeadArea, {})
end)

test("the Carrot is not taken over into the Open World Assignment", function()
  local db = H.loadCore().Settings.Load(nil, { [13] = CARROT, [14] = B })
  eq(db.assignments.OpenWorld, { [14] = B })
end)

test("saved settings are kept and missing fields are filled in", function()
  local saved = { version = 3, paused = true, assignments = { Raid = { [14] = SEAL } } }
  local db = H.loadCore().Settings.Load(saved, { [13] = A })
  eq(db.paused, true)
  eq(db.assignments.Raid, { [14] = SEAL })
  eq(db.assignments.Mounted, {}, "existing characters are not given new defaults")
end)

test("the Desert Rose is the Desert default, in the Trinket Slot the Carrot does not use", function()
  local S = H.loadCore().Settings
  eq(S.Load(nil, {}).assignments.Desert, { [14] = ROSE }, "fresh character: Carrot in Trinket 1")
  eq(S.Load({ version = 3, assignments = { Mounted = { [13] = CARROT } } }, {}).assignments.Desert, { [14] = ROSE },
    "existing character (Desert is a new Situation)")
  eq(S.Load({ version = 3, assignments = { Mounted = { [14] = CARROT } } }, {}).assignments.Desert, { [13] = ROSE },
    "Carrot in Trinket 2")
  eq(S.Load({ version = 3, assignments = { Desert = {} } }, {}).assignments.Desert, {},
    "a Desert Assignment the player has set to Unchanged stays so")
end)

test("fresh and old characters get an empty Battleground Assignment", function()
  local S = H.loadCore().Settings
  eq(S.Load(nil, { [13] = A, [14] = B }).assignments.Battleground, {}, "fresh character")
  local old = S.Load({ version = 3, assignments = { Mounted = { [13] = CARROT }, Desert = { [14] = ROSE } } }, {})
  eq(old.assignments.Battleground, {}, "character saved by 1.3.0")
  eq(old.assignments.Mounted, { [13] = CARROT })
  eq(old.assignments.Desert, { [14] = ROSE })
end)

test("choosing an item for one slot clears it from the other slot of the same Situation", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, { [13] = A, [14] = B })
  S.SetSlot(db, "OpenWorld", 14, A)
  eq(db.assignments.OpenWorld, { [14] = A })
  S.SetSlot(db, "OpenWorld", 14, nil) -- Unchanged
  eq(db.assignments.OpenWorld, {})
end)

test("settings from version 1 (Trinket Slot keys 1/2) are moved to slot IDs 13/14", function()
  local saved = { enabled = true, assignments = { Mounted = { [1] = CARROT }, OpenWorld = { [1] = A, [2] = B } } }
  local db = H.loadCore().Settings.Load(saved, {})
  eq(db.assignments.Mounted, { [13] = CARROT })
  eq(db.assignments.OpenWorld, { [13] = A, [14] = B })
  eq(db.version, 4)
  eq(H.loadCore().Settings.Load(db, {}).assignments.OpenWorld, { [13] = A, [14] = B }, "migrates only once")
end)

test("a fresh character's Open World takes over all managed Equipment Slots", function()
  local db = H.loadCore().Settings.Load(nil, { [1] = 501, [16] = 502, [13] = A, [5] = 999 })
  eq(db.assignments.OpenWorld, { [1] = 501, [16] = 502, [13] = A })
end)

test("choosing a weapon for the Off Hand clears it from the Main Hand of the same Situation", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, { [16] = 502 })
  S.SetSlot(db, "OpenWorld", 17, 502)
  eq(db.assignments.OpenWorld, { [17] = 502 })
end)

test("the angle of BetaCarrot's old minimap button is dropped (the Omny Minimap Button replaces it)", function()
  local S = H.loadCore().Settings
  eq(S.Load({ version = 2, enabled = true, minimap = { angle = 200 }, assignments = {} }, {}).minimap, nil)
  eq(S.Load(nil, {}).minimap, nil, "a fresh character gets none")
end)

test("the old on/off switch becomes Paused (version 2: enabled = false is Paused)", function()
  local S = H.loadCore().Settings
  local off = S.Load({ version = 2, enabled = false, assignments = {} }, {})
  eq({ off.paused, off.enabled }, { true }, "off is Paused, the old field is gone")
  eq(S.Load({ version = 2, enabled = true, assignments = {} }, {}).paused, false, "on is running")
end)

print("Priority order")

local DEFAULT = { "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Desert", "Mounted",
  "UndeadArea", "Raid", "Dungeon", "OpenWorld" }

test("a fresh character and a character saved before the order existed get the default Priority", function()
  local S = H.loadCore().Settings
  eq(S.Load(nil, {}).order, DEFAULT)
  eq(S.Load({ version = 3, assignments = {} }, {}).order, DEFAULT)
end)

test("a saved order is kept", function()
  local S = H.loadCore().Settings
  local order = { "Dungeon", "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Desert", "Mounted",
    "UndeadArea", "Raid", "OpenWorld" }
  eq(S.Load({ version = 3, order = order, assignments = {} }, {}).order, order)
end)

test("a Situation missing from the saved order is put above the one that follows it by default", function()
  local S = H.loadCore().Settings
  local saved = { "Fishing", "Mining", "Herbalism", "Skinning", "UndeadArea", "Raid", "Dungeon", "Mounted",
    "OpenWorld" } -- saved before Desert existed, Mounted moved down
  eq(S.Load({ version = 3, order = saved, assignments = {} }, {}).order,
    { "Fishing", "Mining", "Herbalism", "Skinning", "UndeadArea", "Raid", "Dungeon", "Battleground", "Desert",
      "Mounted", "OpenWorld" })
end)

test("a Priority saved before Battleground existed gets it directly above the higher of Desert and Mounted", function()
  local S = H.loadCore().Settings
  local saved = { "Dungeon", "Fishing", "Mining", "Herbalism", "Skinning", "Mounted", "Desert", "UndeadArea",
    "Raid", "OpenWorld" } -- saved by 1.3.0, Dungeon and Mounted moved by the player
  eq(S.Load({ version = 3, order = saved, assignments = {} }, {}).order,
    { "Dungeon", "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Mounted", "Desert", "UndeadArea",
      "Raid", "OpenWorld" })
end)

test("version 3 to 4 moves a Battleground that 1.4.0 put below Mounted up, once", function()
  local S = H.loadCore().Settings
  local saved = { "Fishing", "Mining", "Herbalism", "Skinning", "Mounted", "Battleground", "Desert", "UndeadArea",
    "Raid", "Dungeon", "OpenWorld" } -- 1.4.0: Mounted moved above Desert, Battleground landed between them
  local db = S.Load({ version = 3, order = saved, assignments = {} }, {})
  eq(db.order, { "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Mounted", "Desert", "UndeadArea",
    "Raid", "Dungeon", "OpenWorld" })
  S.MoveSituation(db, "Battleground", 1)
  S.MoveSituation(db, "Battleground", 1) -- the player puts it below Desert again
  local again = S.Load(db, {})
  eq(again.order, { "Fishing", "Mining", "Herbalism", "Skinning", "Mounted", "Desert", "Battleground", "UndeadArea",
    "Raid", "Dungeon", "OpenWorld" }, "after the migration the player's own order is kept")
  eq(S.Load({ version = 3, order = DEFAULT, assignments = {} }, {}).order, DEFAULT, "the default order is unchanged")
  local top = { "Battleground", "Fishing", "Mining", "Herbalism", "Skinning", "Mounted", "Desert", "UndeadArea",
    "Raid", "Dungeon", "OpenWorld" }
  eq(S.Load({ version = 3, order = top, assignments = {} }, {}).order, top, "already above both: kept")
end)

test("unknown and doubled Situations are dropped and Open World stays last", function()
  local S = H.loadCore().Settings
  local saved = { "OpenWorld", "Swimming", "Fishing", "Fishing", "Mining", "Herbalism", "Skinning", "Battleground",
    "Desert", "Mounted", "UndeadArea", "Raid", "Dungeon" }
  eq(S.Load({ version = 3, order = saved, assignments = {} }, {}).order, DEFAULT)
end)

test("moving a Situation up or down exchanges it with its neighbour", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  eq(S.MoveSituation(db, "Dungeon", -1), true)
  eq(db.order[9], "Dungeon"); eq(db.order[10], "Raid")
  eq(S.MoveSituation(db, "Fishing", 1), true)
  eq(db.order[1], "Mining"); eq(db.order[2], "Fishing")
end)

test("nothing moves above the top, below Open World, or Open World itself", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  eq(S.MoveSituation(db, "Fishing", -1), false)
  eq(S.MoveSituation(db, "Dungeon", 1), false)
  eq(S.MoveSituation(db, "OpenWorld", -1), false)
  eq(db.order, DEFAULT)
end)

test("the order can be reset to the default Priority", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  S.MoveSituation(db, "Dungeon", -1)
  S.ResetOrder(db)
  eq(db.order, DEFAULT)
end)

print("Migration to version 4 (Situations from Conditions)")

local PRESET_KEYS = { "Battleground", "Desert", "Dungeon", "Fishing", "Herbalism", "Mining", "Mounted", "Raid",
  "Skinning", "UndeadArea" }
local function keys(t)
  local list = {}
  for k in pairs(t) do list[#list + 1] = k end
  table.sort(list)
  return list
end
local function placeIDs(situation)
  local ids = {}
  for _, entry in ipairs(situation.conditions.Place.values) do ids[#ids + 1] = entry.mapID or entry.instanceID end
  return ids
end

test("version 3 becomes version 4: every Situation is its Preset, Assignments and order are kept", function()
  local S = H.loadCore().Settings
  local order = { "Dungeon", "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Desert", "Mounted",
    "UndeadArea", "Raid", "OpenWorld" }
  local db = S.Load({ version = 3, plaguelands = false, order = order,
    assignments = { Mounted = { [13] = CARROT }, Desert = { [14] = ROSE }, Raid = { [14] = SEAL } } }, {})
  eq(db.version, 4)
  eq(db.plaguelands, nil, "the Plaguelands switch is gone")
  eq(keys(db.situations), PRESET_KEYS)
  eq({ db.situations.Desert.name, db.situations.Desert.preset }, { "Desert", "Desert" })
  eq(db.situations.Raid.conditions, { InstanceType = { negated = false, values = { "Raid" } } })
  eq(placeIDs(db.situations.UndeadArea), { 329, 289, 533 })
  eq(db.order, order)
  eq(db.assignments.Mounted, { [13] = CARROT })
  eq(db.assignments.Desert, { [14] = ROSE })
  eq(db.assignments.Raid, { [14] = SEAL })
end)

test("the Plaguelands switch on: Undead Area gets the Western and Eastern Plaguelands as Places", function()
  local db = H.loadCore().Settings.Load({ version = 3, plaguelands = true, assignments = {} }, {})
  eq(placeIDs(db.situations.UndeadArea), { 329, 289, 533, 1422, 1423 })
  eq(db.plaguelands, nil)
end)

test("a fresh character gets every Preset and version 4", function()
  local db = H.loadCore().Settings.Load(nil, {})
  eq(db.version, 4)
  eq(keys(db.situations), PRESET_KEYS)
  eq(placeIDs(db.situations.UndeadArea), { 329, 289, 533 })
end)

test("the Presets are copies: changing a character's Conditions leaves the Preset alone", function()
  local core = H.loadCore()
  local db = core.Settings.Load(nil, {})
  table.insert(db.situations.UndeadArea.conditions.Place.values, { kind = "id", id = 1 })
  eq(#core.Situations.PRESETS.UndeadArea.conditions.Place.values, 3)
end)

print("Situations: create, rename, delete, Presets")

local TANARIS = { kind = "zone", mapID = 1446, names = { "Tanaris" } }

test("a new Situation is 'New Situation' (numbered when taken), on top, without Conditions or gear", function()
  local core = H.loadCore()
  local S = core.Settings
  local db = S.Load(nil, {})
  local first = S.CreateSituation(db)
  eq(db.situations[first], { name = "New Situation", conditions = {} })
  eq(db.assignments[first], {})
  eq(db.order[1], first)
  local second = S.CreateSituation(db)
  eq(db.situations[second].name, "New Situation 2")
  eq({ db.order[1], db.order[2] }, { second, first })
  S.RenameSituation(db, first, "Old")
  eq(db.situations[S.CreateSituation(db)].name, "New Situation", "the plain name is free again")
  eq(core.Situations.Detect({ mounted = true }, db, 0), { "Mounted", "OpenWorld" }, "never active without Conditions")
end)

test("Situation keys stay unique and stable after deleting", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local a, b = S.CreateSituation(db), S.CreateSituation(db)
  S.DeleteSituation(db, a)
  local c = S.CreateSituation(db)
  eq(c ~= b and db.situations[b] ~= nil, true)
end)

test("a Condition per building block: set, replace and clear it", function()
  local core = H.loadCore()
  local S = core.Settings
  local db = S.Load(nil, {})
  local key = S.CreateSituation(db)
  S.SetCondition(db, key, "Mounted", { negated = false })
  S.SetCondition(db, key, "Place", { negated = false, values = { TANARIS } })
  S.SetCondition(db, key, "Place", { negated = true, values = { TANARIS } })
  eq(db.situations[key].conditions, { Mounted = { negated = false }, Place = { negated = true, values = { TANARIS } } })
  eq(core.Situations.Detect({ mounted = true, instanceType = "none", mapID = 1429 }, db, 0)[1], key)
  S.SetCondition(db, key, "Place", nil)
  eq(db.situations[key].conditions, { Mounted = { negated = false } })
  eq(S.SetCondition(db, "OpenWorld", "Mounted", { negated = false }), false, "Open World has no Conditions")
  eq(S.SetCondition(db, key, "Swimming", { negated = false }), false, "no such building block")
end)

test("rename: trimmed; an empty, taken or too long (over 28 characters) name keeps the old one", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local key = S.CreateSituation(db)
  eq(S.RenameSituation(db, key, "  Riding, not Tanaris  "), true)
  eq(db.situations[key].name, "Riding, not Tanaris")
  eq(S.RenameSituation(db, key, "   "), false)
  eq(S.RenameSituation(db, key, "mounted"), false, "taken by Mounted, any case")
  eq(S.RenameSituation(db, key, "open world"), false, "taken by Open World")
  eq(db.situations[key].name, "Riding, not Tanaris")
  eq(S.RenameSituation(db, key, "Östliche Pestländer und Westliche"), false, "29 characters are too many")
  eq(db.situations[key].name, "Riding, not Tanaris")
  eq(S.RenameSituation(db, key, "Östliche Pestländer und West"), true, "28 characters (umlauts count once)")
  eq(db.situations[key].name, "Östliche Pestländer und West")
  eq(S.RenameSituation(db, key, "   Östliche Pestländer und Wes   "), true, "spaces around do not count")
  eq(S.RenameSituation(db, "Desert", "Wüste"), true, "Presets can be renamed")
  eq(S.RenameSituation(db, "OpenWorld", "Base"), false)
end)

test("delete: the Situation, its Assignment and its place in the Priority are gone; not Open World", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  eq(S.DeleteSituation(db, "Mounted"), true)
  eq({ db.situations.Mounted, db.assignments.Mounted }, {})
  eq(db.order, { "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Desert", "UndeadArea", "Raid",
    "Dungeon", "OpenWorld" })
  eq(S.DeleteSituation(db, "OpenWorld"), false)
  eq(S.DeleteSituation(db, "Swimming"), false)
  local again = S.Load(db, {})
  eq(again.situations.Mounted, nil, "a deleted Preset stays deleted after a reload")
  eq(again.order[7], "UndeadArea")
end)

test("deleted Presets come back with their Preset Conditions, empty gear, at their default place", function()
  local core = H.loadCore()
  local S = core.Settings
  local db = S.Load(nil, {})
  S.DeleteSituation(db, "Desert")
  S.DeleteSituation(db, "Fishing")
  eq(S.DeletedPresets(db), { "Fishing", "Desert" }, "in the Default Priority")
  S.MoveSituation(db, "Dungeon", -1)
  eq(S.AddPreset(db, "Desert"), true)
  eq(db.situations.Desert, { name = "Desert", preset = "Desert", conditions = core.Situations.PRESETS.Desert.conditions })
  eq(db.assignments.Desert, {}, "no Desert Rose this time")
  eq(db.order, { "Mining", "Herbalism", "Skinning", "Battleground", "Desert", "Mounted", "UndeadArea", "Dungeon",
    "Raid", "OpenWorld" })
  eq(S.AddPreset(db, "Desert"), false, "not deleted")
  eq(S.AddPreset(db, "Swimming"), false)
  eq(S.DeletedPresets(db), { "Fishing" })
  eq(S.Load(db, {}).assignments.Desert, {}, "the reload does not give the Rose either")
end)

test("a re-added Preset whose name an own Situation took in between is numbered", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  S.DeleteSituation(db, "Desert")
  S.RenameSituation(db, S.CreateSituation(db), "desert")
  eq(S.AddPreset(db, "Desert"), true)
  eq(db.situations.Desert.name, "Desert 2")
end)

test("a re-added Battleground lands directly above the higher of Desert and Mounted", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  S.MoveSituation(db, "Mounted", -1) -- Mounted above Desert
  S.DeleteSituation(db, "Battleground")
  S.AddPreset(db, "Battleground")
  eq({ db.order[5], db.order[6], db.order[7] }, { "Battleground", "Mounted", "Desert" })
end)

test("Reset to Preset puts back the Preset's Conditions only; name and gear stay", function()
  local core = H.loadCore()
  local S = core.Settings
  local db = S.Load(nil, {})
  eq(S.IsPresetChanged(db, "UndeadArea"), false)
  S.RenameSituation(db, "UndeadArea", "Scourge")
  S.SetSlot(db, "UndeadArea", 13, SEAL)
  local place = db.situations.UndeadArea.conditions.Place
  place.values[#place.values + 1] = { kind = "id", id = 1422 }
  eq(S.IsPresetChanged(db, "UndeadArea"), true)
  eq(S.ResetConditions(db, "UndeadArea"), true)
  eq(S.IsPresetChanged(db, "UndeadArea"), false)
  eq(db.situations.UndeadArea.conditions, core.Situations.PRESETS.UndeadArea.conditions)
  eq({ db.situations.UndeadArea.name, db.assignments.UndeadArea }, { "Scourge", { [13] = SEAL } })
  local own = S.CreateSituation(db)
  eq({ S.ResetConditions(db, own), S.IsPresetChanged(db, own) }, { false, false }, "an own Situation has no Preset")
end)

test("the order of values does not make a Preset 'changed'", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local values = db.situations.UndeadArea.conditions.Place.values
  values[1], values[3] = values[3], values[1]
  eq(S.IsPresetChanged(db, "UndeadArea"), false)
end)

test("Priority Reset keeps own Situations on top in their order, the Presets in the default order below", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local a = S.CreateSituation(db)
  local b = S.CreateSituation(db) -- b above a
  S.MoveSituation(db, "Dungeon", -1)
  S.MoveSituation(db, a, 1)
  S.MoveSituation(db, a, 1) -- a below Fishing
  S.DeleteSituation(db, "Raid")
  S.ResetOrder(db)
  eq(db.order, { b, a, "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Desert", "Mounted",
    "UndeadArea", "Dungeon", "OpenWorld" })
end)

test("own Situations survive a reload; one missing from the order goes on top", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local key = S.CreateSituation(db)
  S.RenameSituation(db, key, "Riding")
  S.SetCondition(db, key, "Mounted", { negated = false })
  S.MoveSituation(db, key, 1)
  local again = S.Load(db, {})
  eq(again.situations[key], { name = "Riding", conditions = { Mounted = { negated = false } } })
  eq(again.order[2], key)
  table.remove(again.order, 2)
  eq(S.Load(again, {}).order[1], key)
end)

print("Review fixes")

test("an older BetaCarrot run in between (version written back to 3) keeps the Situations and their Conditions", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local own = S.CreateSituation(db)
  S.SetCondition(db, own, "Mounted", { negated = false })
  S.SetSlot(db, own, 1, A)
  S.SetCondition(db, "Desert", "Place", { negated = false, values = { TANARIS } })
  S.DeleteSituation(db, "Raid")
  -- What 1.4.1 does to it: version 3, unknown keys dropped from the order, Raid back with an Assignment.
  db.version, db.plaguelands = 3, false
  db.order = { "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Desert", "Mounted", "UndeadArea",
    "Raid", "Dungeon", "OpenWorld" }
  db.assignments.Raid = {}
  local again = S.Load(db, {})
  eq(again.situations[own].conditions, { Mounted = { negated = false } })
  eq(again.assignments[own], { [1] = A })
  eq(again.situations.Desert.conditions.Place.values, { TANARIS })
  eq({ again.situations.Raid, again.assignments.Raid, again.plaguelands }, {}, "Raid stays deleted, nothing left over")
  eq(again.order[1], own)
end)

test("Assignments of Situations that no longer exist are dropped at load", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  db.assignments.Custom7 = { [13] = A }
  eq(S.Load(db, {}).assignments.Custom7, nil)
end)

test("a duplicate value does not hide a change from the Preset", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  S.SetCondition(db, "Mining", "Gathering", { negated = false, values = { "Mining", "Mining" } })
  eq(db.situations.Mining.conditions.Gathering.values, { "Mining" }, "SetCondition drops doubles")
  local places = db.situations.Desert.conditions.Place.values
  places[#places] = places[1] -- Zul'Farrak replaced by a second Durotar: same length, every entry a Preset one
  eq(S.IsPresetChanged(db, "Desert"), true)
end)

test("a Place entry counts as the same zone by its kind and ID, whatever names it carries", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local values = db.situations.Desert.conditions.Place.values
  values[2] = { kind = "zone", mapID = 1413, names = { "The Barrens", "Brachland" }, group = "Kalimdor" }
  eq(S.IsPresetChanged(db, "Desert"), false)
  values[2] = { kind = "zone", mapID = 1434, names = { "The Barrens" } }
  eq(S.IsPresetChanged(db, "Desert"), true)
end)

test("deleting a Situation missing from the order leaves Open World last", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  local own = S.CreateSituation(db)
  table.remove(db.order, 1)
  eq(S.DeleteSituation(db, own), true)
  eq(db.order[#db.order], "OpenWorld")
  eq(#db.order, 11)
end)

test("own Situations missing from the order come back oldest first (Custom2 before Custom10)", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  db.situations.Custom10 = { name = "Ten", conditions = {} }
  db.situations.Custom2 = { name = "Two", conditions = {} }
  local order = S.Load(db, {}).order
  eq({ order[1], order[2] }, { "Custom2", "Custom10" })
end)

-- The Conditions editor (ticket 06) ---------------------------------------------

test("Ignore / Is / Is not of a building block: values are kept when switching between Is and Is not", function()
  local core = H.loadCore()
  local S = core.Settings
  local db = S.Load(nil, {})
  local conditions = db.situations.Desert.conditions
  eq(S.SetBlockState(db, "Desert", "Place", "isnot"), true)
  eq(conditions.Place.negated, true)
  eq(#conditions.Place.values, 9, "Is not keeps the Places")
  S.SetBlockState(db, "Desert", "Place", "is")
  eq({ conditions.Place.negated, #conditions.Place.values }, { false, 9 })
  S.SetBlockState(db, "Desert", "Mounted", "ignore")
  eq(conditions.Mounted, nil, "Ignore = no Condition of that block")
  S.SetBlockState(db, "Desert", "Gathering", "isnot")
  eq(conditions.Gathering, { negated = true, values = {} }, "a new value block Condition starts without values")
  S.SetBlockState(db, "Desert", "FishingPole", "is")
  eq(conditions.FishingPole, { negated = false })
  eq(S.SetBlockState(db, "OpenWorld", "Mounted", "is"), false, "Open World has no Conditions")
  eq(S.SetBlockState(db, "Desert", "Mounted", "maybe"), false)
end)

test("a click on a value ticks it, a second click unticks it; a Condition left empty stays", function()
  local core = H.loadCore()
  local S, Z = core.Settings, core.ZoneList
  local db = S.Load(nil, {})
  eq(S.ToggleValue(db, "Raid", "InstanceType", "Dungeon"), true)
  eq(db.situations.Raid.conditions.InstanceType.values, { "Raid", "Dungeon" })
  eq(S.ToggleValue(db, "Raid", "InstanceType", "Raid"), false)
  S.ToggleValue(db, "Raid", "InstanceType", "Dungeon")
  eq(db.situations.Raid.conditions.InstanceType, { negated = false, values = {} }, "an empty Condition is kept (shown in red)")
  local stratholme = { kind = "instance", instanceID = 329, names = { "Old name" } }
  eq(S.ToggleValue(db, "UndeadArea", "Place", stratholme), false, "a Place entry is compared by kind and ID")
  eq(#db.situations.UndeadArea.conditions.Place.values, 2)
  eq(S.ToggleValue(db, "UndeadArea", "Place", Z.Get("zone", 1422)), true)
  eq(db.situations.UndeadArea.conditions.Place.values[3].mapID, 1422)
  assert(db.situations.UndeadArea.conditions.Place.values[3] ~= Z.Get("zone", 1422), "a copy, not the Zone List's table")
  eq(S.ToggleValue(db, "Mounted", "Gathering", "Mining"), nil, "no Gathering Condition to tick a value in")
  eq(S.ToggleValue(db, "OpenWorld", "Place", stratholme), nil)
end)

test("adding a Place does not untick it when it is already there", function()
  local core = H.loadCore()
  local S = core.Settings
  local db = S.Load(nil, {})
  local values = db.situations.Desert.conditions.Place.values
  eq(S.AddPlace(db, "Desert", { kind = "name", text = "Booty Bay" }), true)
  eq(S.AddPlace(db, "Desert", { kind = "name", text = "booty bay" }), false)
  eq(S.AddPlace(db, "Desert", core.ZoneList.Get("zone", 1446)), false, "Tanaris is already in Desert")
  eq(#values, 10)
  eq(S.AddPlace(db, "Mounted", { kind = "id", id = 1 }), nil, "Mounted has no Place Condition")
end)

test("the Priority is the default while own Situations are on top and the Presets in the default order", function()
  local S = H.loadCore().Settings
  local db = S.Load(nil, {})
  eq(S.IsDefaultOrder(db), true)
  local key = S.CreateSituation(db)
  eq(S.IsDefaultOrder(db), true, "an own Situation on top")
  S.MoveSituation(db, key, 1)
  eq(S.IsDefaultOrder(db), false, "an own Situation below a Preset")
  S.MoveSituation(db, key, -1)
  S.DeleteSituation(db, "Desert")
  eq(S.IsDefaultOrder(db), true, "a deleted Preset")
  S.MoveSituation(db, "Mounted", -1)
  eq(S.IsDefaultOrder(db), false)
end)
