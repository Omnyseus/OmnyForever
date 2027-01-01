-- The store: each character's Snacks, the Learned Buffs, the settings, the position.
local H = require("harness")
local ns = H.loadCore()
local Snacks = ns.Snacks

print("Snacks")

local ME, ALT = "Omny Bonk", "Twink Bonk"

H.test("an empty SnackBarDB opens with its format version and the default settings", function()
  local db = {}
  local store = Snacks.Open(db)
  H.eq(db.version, 1)
  H.eq(store:Settings(), Snacks.DEFAULTS)
  H.eq(store:List(ME), {})
end)

H.test("broken settings read as their defaults", function()
  local store = Snacks.Open({ settings = { layout = "zigzag", size = "big", locked = "yes", gap = 7 } })
  local s = store:Settings()
  H.eq({ s.layout, s.size, s.locked, s.gap }, { "one", 36, false, 7 })
end)

H.test("Set keeps a valid choice and refuses an unknown one", function()
  local store = Snacks.Open({})
  H.eq(store:Set("layout", "stacked"), true)
  H.eq(store:Set("layout", "zigzag"), false)
  H.eq(store:Set("nonsense", 1), false)
  H.eq(store:Set("locked", "yes"), false)
  H.eq(store:Set("locked", true), true)
  H.eq({ store:Settings().layout, store:Settings().locked }, { "stacked", true })
end)

H.test("numbers are fitted into their range and step", function()
  local store = Snacks.Open({})
  store:Set("size", 99)
  H.eq(store:Settings().size, 56)
  store:Set("size", 31)
  H.eq(store:Settings().size, 32)
  store:Set("scale", 10)
  H.eq(store:Settings().scale, 50)
end)

H.test("Step moves a number one step and stops at its ends", function()
  local store = Snacks.Open({})
  store:Step("size", 1)
  H.eq(store:Settings().size, 38)
  for _ = 1, 20 do store:Step("size", 1) end
  H.eq(store:Settings().size, 56)
  H.eq(store:Step("layout", 1), false)
end)

H.test("Snacks are kept per character, in the order added", function()
  local store = Snacks.Open({})
  H.eq(store:Add(ME, 13510), true)
  H.eq(store:Add(ME, 13452), true)
  H.eq(store:Add(ALT, 929), true)
  H.eq(store:List(ME), { 13510, 13452 })
  H.eq(store:List(ALT), { 929 })
end)

H.test("a Bar takes at most MAX: a copy for fewer Bars gets more, in place of one too full", function()
  local store = Snacks.Open({})
  local other = store:NewSetup(ME) -- one Bar, no Snacks
  H.eq(other, 1)
  store:AddBar(ME)
  for id = 1, 30 do store:Add(ME, id) end
  H.eq(store:BarCounts(ME), { 24, 6 })
  H.eq(store:NewSetup(ME, 2, 1), 1) -- the Snacks of the Default, the Bars of the one with one
  H.eq({ store:Bars(ME, 1), #store:List(ME, 1), store:BarCounts(ME, 1) }, { 2, 30, { 24, 6 } })
  H.eq({ store:SetBarOf(ME, 30, 1) }, { false, "full" })
  store:AddBar(ME)
  H.eq({ store:RemoveBar(ME, 1) }, { 1, 24 })
  H.eq(store:BarCounts(ME), { 24, 6 })
  store:Undo(ME)
  H.eq(store:BarCounts(ME), { 24, 6, 0 })
end)

H.test("an item is tracked once, at most MAX, and only a real item ID", function()
  local store = Snacks.Open({})
  store:Add(ME, 1)
  H.eq({ store:Add(ME, 1) }, { false, "tracked" })
  for id = 2, Snacks.MAX do store:Add(ME, id) end
  H.eq({ store:Add(ME, 999) }, { false, "full" })
  H.eq({ store:Add(ME, "x") }, { false, "invalid" })
  H.eq({ store:Add(nil, 5) }, { false, "invalid" })
end)

H.test("Remove and Move change the order on the Bar", function()
  local store = Snacks.Open({})
  for _, id in ipairs({ 1, 2, 3 }) do store:Add(ME, id) end
  H.eq(store:Move(ME, 3, -1), true)
  H.eq(store:List(ME), { 1, 3, 2 })
  H.eq(store:Move(ME, 1, -1), false)
  H.eq(store:Move(ME, 2, 1), false)
  H.eq(store:Remove(ME, 3), true)
  H.eq(store:Remove(ME, 3), false)
  H.eq(store:List(ME), { 1, 2 })
end)

H.test("a broken list keeps its valid item IDs once", function()
  local store = Snacks.Open({ characters = { [ME] = { snacks = { 5, "x", 5, -1, 7 } } } })
  H.eq(store:List(ME), { 5, 7 })
end)

H.test("a Learned Buff is kept per item with the full time of its Buff", function()
  local store = Snacks.Open({})
  H.eq(store:Learned(8932), nil)
  store:Learn(8932, 24799, "Well Fed")
  store:SetDuration(8932, 900)
  H.eq(store:Learned(8932), { duration = 900, spells = { [24799] = "Well Fed" } })
  H.eq(store:Learned(13510), { duration = 7200, known = true, spells = {} }, "the shipped time of the flask")
  store:SetDuration(13510, 7000)
  H.eq(store:Learned(13510), { duration = 7000, known = true, spells = {} }, "the time seen wins")
  store:SetDuration(8766, 30)
  H.eq(store:Learned(8766), { duration = 30, spells = {} }, "no shipped time: what was seen")
  H.eq(store:Forget(8932), true)
  H.eq(store:Learned(8932), nil)
  H.eq(store:Forget(8932), false)
end)

H.test("eating again does not shorten the full time kept of a food's Buff", function()
  local store = Snacks.Open({})
  store:SetDuration(8932, 900)
  store:SetDuration(8932, 30) -- eating, before Well Fed comes back
  H.eq(store:Learned(8932).duration, 900)
  store:SetDuration(8932, 1800)
  H.eq(store:Learned(8932).duration, 1800)
  store:SetDuration(8766, 30) -- water: its drinking time is all there is
  H.eq(store:Learned(8766).duration, 30)
  store:SetDuration(8766, 24)
  H.eq(store:Learned(8766).duration, 24)
end)

H.test("the position is kept and can be cleared", function()
  local store = Snacks.Open({})
  H.eq(store:Position(ME), nil)
  store:SetPosition(ME, "TOP", "CENTER", 10, -20)
  H.eq(store:Position(ME), { point = "TOP", relPoint = "CENTER", x = 10, y = -20 })
  store:SetPosition(ME, nil)
  H.eq(store:Position(ME), nil)
end)

H.test("the Replace popup's position is kept apart from the Bar's and can be cleared", function()
  local db = {}
  local store = Snacks.Open(db)
  H.eq(store:ReplacePosition(), nil)
  store:SetReplacePosition("TOP", nil, 5, -80)
  H.eq(store:ReplacePosition(), { point = "TOP", relPoint = "TOP", x = 5, y = -80 })
  H.eq(store:Position(ME), nil)
  db.replacePosition.x = "broken"
  H.eq(Snacks.Open(db):ReplacePosition(), { point = "TOP", relPoint = "TOP", x = 0, y = -80 })
  store:SetReplacePosition(nil)
  H.eq(store:ReplacePosition(), nil)
end)

H.test("Others lists the Snacks of the other characters, each once", function()
  local store = Snacks.Open({})
  store:Add(ME, 1)
  store:Add(ALT, 9)
  store:Add(ALT, 3)
  store:Add("Third Bonk", 3)
  H.eq(store:Others(ME), { 3, 9 })
end)

H.test("a character starts with the Default Setup; an old list becomes its Snacks", function()
  local store = Snacks.Open({ characters = { [ME] = { snacks = { 5, 7 } } } })
  local setups = store:Setups(ME)
  H.eq(#setups, 1)
  H.eq({ setups[1].name, setups[1].default, setups[1].snacks }, { "Default", true, { 5, 7 } })
end)

H.test("a new Setup goes on top with the Snacks of the one it starts from", function()
  local store = Snacks.Open({})
  store:Add(ME, 5)
  H.eq(store:NewSetup(ME, store:DefaultIndex(ME)), 1)
  H.eq(store:NewSetup(ME, 2), 1)
  local setups = store:Setups(ME)
  H.eq({ setups[1].name, setups[2].name, setups[3].name }, { "Setup 3", "Setup 2", "Default" })
  H.eq(setups[1].snacks, { 5 })
  store:Add(ME, 9, 1)
  H.eq({ store:List(ME, 1), store:List(ME) }, { { 5, 9 }, { 5 } })
end)

H.test("MoveTo puts a Snack where it was dragged to", function()
  local store = Snacks.Open({})
  for _, id in ipairs({ 1, 2, 3, 4 }) do store:Add(ME, id) end
  H.eq(store:MoveTo(ME, 4, 0), true) -- to the start
  H.eq(store:List(ME), { 4, 1, 2, 3 })
  H.eq(store:MoveTo(ME, 4, 3), true) -- below the third: two places down
  H.eq(store:List(ME), { 1, 2, 4, 3 })
  H.eq(store:MoveTo(ME, 4, 2), false) -- right above itself
  H.eq(store:MoveTo(ME, 4, 3), false) -- right below itself
  H.eq(store:MoveTo(ME, 1, 99), true) -- past the end: last
  H.eq(store:List(ME), { 2, 4, 3, 1 })
  H.eq(store:MoveTo(ME, 9, 0), false)
  H.eq(store:MoveTo(ME, 2, nil), false)
end)

H.test("MoveSetupTo puts a Setup where it was dragged to; the Default stays last", function()
  local store = Snacks.Open({})
  for _ = 1, 3 do store:NewSetup(ME) end
  local function names()
    local out = {}
    for i, s in ipairs(store:Setups(ME)) do out[i] = s.name end
    return table.concat(out, ",")
  end
  H.eq(names(), "Setup 4,Setup 3,Setup 2,Default")
  H.eq(store:MoveSetupTo(ME, 1, 3), true) -- to just above the Default
  H.eq(names(), "Setup 3,Setup 2,Setup 4,Default")
  H.eq(store:MoveSetupTo(ME, 2, 99), true) -- below the Default: still above it
  H.eq(names(), "Setup 3,Setup 4,Setup 2,Default")
  H.eq(store:MoveSetupTo(ME, 3, 0), true)
  H.eq(names(), "Setup 2,Setup 3,Setup 4,Default")
  H.eq(store:MoveSetupTo(ME, 4, 0), false) -- the Default does not move
  H.eq(store:MoveSetupTo(ME, 2, 1), false)
  H.eq(store:MoveSetupTo(ME, 2, 2), false)
end)

H.test("rename, move and delete Setups; the Default stays last and cannot go", function()
  local store = Snacks.Open({})
  store:NewSetup(ME)
  store:NewSetup(ME)
  H.eq(store:RenameSetup(ME, 1, " Raid "), true)
  H.eq(store:RenameSetup(ME, 2, "raid"), false)
  H.eq(store:RenameSetup(ME, 2, ""), false)
  H.eq(store:RenameSetup(ME, 2, string.rep("x", 25)), false)
  H.eq(store:MoveSetup(ME, 1, 1), true)
  H.eq(store:MoveSetup(ME, 2, 1), false)
  H.eq(store:Setups(ME)[2].name, "Raid")
  H.eq(store:DeleteSetup(ME, 3), false)
  H.eq(store:DeleteSetup(ME, 2), true)
  H.eq(#store:Setups(ME), 2)
end)

H.test("at most MAX_SETUPS Setups", function()
  local store = Snacks.Open({})
  for _ = 1, Snacks.MAX_SETUPS - 1 do H.eq(store:NewSetup(ME), 1) end
  H.eq(store:NewSetup(ME), nil)
end)

H.test("Conditions: Ignore, Is, Is not and their values; none for the Default", function()
  local store = Snacks.Open({})
  store:NewSetup(ME)
  H.eq(store:SetBlock(ME, 1, "InstanceType", "is"), true)
  store:ToggleValue(ME, 1, "InstanceType", "Raid")
  store:ToggleValue(ME, 1, "InstanceType", "Dungeon")
  store:ToggleValue(ME, 1, "InstanceType", "Raid")
  H.eq(store:Setups(ME)[1].conditions, { InstanceType = { negated = false, values = { "Dungeon" } } })
  store:SetBlock(ME, 1, "InstanceType", "isnot")
  H.eq(store:Setups(ME)[1].conditions.InstanceType, { negated = true, values = { "Dungeon" } })
  store:SetBlock(ME, 1, "InstanceType", "ignore")
  H.eq(store:Setups(ME)[1].conditions, {})
  H.eq(store:SetBlock(ME, 2, "Resting", "is"), false)
  H.eq(store:ToggleValue(ME, 1, "Place", "Booty Bay"), false)
end)

H.test("the Layout is the account's: a Layout an older build kept per Setup is dropped", function()
  local store = Snacks.Open({ settings = { layout = "one" }, characters = { [ME] = { setups = {
    { name = "Raid", snacks = { 1 }, conditions = {}, layout = "stacked", orientation = "vertical" },
    { name = "Default", default = true, snacks = {}, conditions = {} } } } } })
  store:NewSetup(ME, 1)
  local raid = store:Setups(ME)[2]
  H.eq({ raid.name, raid.layout, raid.orientation, store:Settings().layout }, { "Raid", nil, nil, "one" })
  H.eq({ store.db.characters[ME].setups[2].layout, store.db.characters[ME].setups[1].layout }, { nil, nil })
end)

H.test("pinning a Setup by name follows a rename and ends with a delete", function()
  local store = Snacks.Open({})
  store:NewSetup(ME)
  H.eq(store:SetPinned(ME, "Nope"), false)
  H.eq(store:SetPinned(ME, "Setup 2"), true)
  store:RenameSetup(ME, 1, "Raid")
  H.eq(store:Pinned(ME), "Raid")
  store:DeleteSetup(ME, 1)
  H.eq(store:Pinned(ME), nil)
end)

H.test("a Known Buff stands in until the account learns its own, and comes back after Forget", function()
  ns.Known.BUFFS[99001] = { spells = { [24799] = "Well Fed" }, duration = 900 }
  local store = Snacks.Open({})
  H.eq(store:Learned(99001), { duration = 900, known = true, spells = { [24799] = "Well Fed" } })
  store:Learned(99001).spells[1] = "changed"
  H.eq(ns.Known.BUFFS[99001].spells[1], nil, "the shipped list is never changed")
  store:SetDuration(99001, 1800)
  H.eq(store:Learned(99001), { duration = 1800, known = true, spells = { [24799] = "Well Fed" } })
  store:Learn(99001, 18192, "Increased Agility")
  H.eq(store:Learned(99001), { duration = 1800, spells = { [18192] = "Increased Agility" } })
  H.eq(store:Forget(99001), true)
  H.eq(store:Learned(99001), { duration = 900, known = true, spells = { [24799] = "Well Fed" } })
  ns.Known.BUFFS[99001] = nil
end)

H.test("a shipped time stands in until the account has seen the Buff (an elixir fresh from the mail)", function()
  local store = Snacks.Open({})
  H.eq(store:Learned(9206), { duration = 3600, known = true, spells = {} }, "Elixir of Greater Strength: 1 h from the client data")
  store:SetDuration(9206, 3700)
  H.eq(store:Learned(9206), { duration = 3700, known = true, spells = {} })
  H.eq(store:CanForget(9206), false, "nothing learned: nothing to forget")
  -- a Buff learned without its time yet gets the shipped time
  store:Learn(12217, 15852, "Dragonbreath Chili")
  H.eq(store:Learned(12217), { duration = 600, spells = { [15852] = "Dragonbreath Chili" } })
  store:SetDuration(12217, 650)
  H.eq(store:Learned(12217), { duration = 650, spells = { [15852] = "Dragonbreath Chili" } })
  H.eq(store:Learned(8932), nil, "no shipped time, nothing learned")
end)

H.test("the shipped times are clean: each item a Buff longer than a minute, as a copy", function()
  local n = 0
  for id, t in pairs(ns.Known.TIMES) do
    n = n + 1
    H.eq(type(id) == "number" and type(t) == "number" and t > 60, true, "item " .. tostring(id))
  end
  H.eq(n > 100, true)
  H.eq(ns.Known.Time(9206), 3600)
  -- Listed Snacks that are not consumables in the client data (quest items, a trade good)
  H.eq({ ns.Known.Time(12451), ns.Known.Time(12460), ns.Known.Time(22682), ns.Known.Time(12450) },
    { 1800, 600, 3600, nil }, "Juju Power, Juju Might, Frozen Rune; Juju Flurry is under a minute")
  H.eq(ns.Known.Time(99999), nil)
  H.eq(ns.Known.Of(9206), { duration = 3600, known = true, spells = {} })
  H.eq(ns.Known.Of(2681), { known = true, spells = { [1248422] = "Well Fed" } }, "a Known Buff without a time")
  H.eq(ns.Known.Of(99999), nil)
end)

H.test("Clean drops a totem learned by a potion, or by a food when Well Fed's name is known", function()
  local db = { buffs = {
    [5634] = { duration = 25, spells = { [10612] = "Windfury Totem" } }, -- Free Action Potion
    [13724] = { duration = 30, spells = { [10405] = "Stoneskin", [10612] = "Windfury Totem", [77] = true } }, -- Enriched Manna Biscuit
    [1082] = { duration = 900, spells = { [1248421] = "Wohlgen\195\164hrt" } }, -- Redridge Goulash, German client
    [12218] = { spells = { [15852] = "Dragonbreath Chili" } },
    [3387] = { spells = { [3169] = "Invulnerability" } }, -- Limited Invulnerability Potion: no name loaded
    [9999] = { spells = { [1] = "Something" } }, -- the client can't say what it is
  } }
  local food = { [5634] = false, [13724] = true, [1082] = true, [12218] = true, [3387] = false }
  local names = { [5634] = "Free Action Potion", [13724] = "Enriched Manna Biscuit", [1082] = "Redridge Goulash",
    [12218] = "Dragonbreath Chili", [9999] = "Thing" }
  local store = Snacks.Open(db)
  H.eq(store:Clean(function() return false end, function(id) return names[id] end, function(id) return food[id] end, nil), 1,
    "without Well Fed's name only the potion's totem goes")
  H.eq(db.buffs[5634].spells, {})
  H.eq(db.buffs[13724].spells, { [10405] = "Stoneskin", [10612] = "Windfury Totem", [77] = true })
  H.eq(store:Clean(function() return false end, function(id) return names[id] end, function(id) return food[id] end,
    "Wohlgen\195\164hrt"), 2, "with it the food's totems go too")
  H.eq(db.buffs[13724].spells, { [77] = true }, "a Buff stored without its name stays")
  H.eq(db.buffs[1082].spells, { [1248421] = "Wohlgen\195\164hrt" })
  H.eq(db.buffs[12218].spells, { [15852] = "Dragonbreath Chili" })
  H.eq(db.buffs[3387].spells, { [3169] = "Invulnerability" }, "kept while the item's name is not loaded")
  H.eq(db.buffs[9999].spells, { [1] = "Something" }, "kept while the client can't say whether it is food")
end)

H.test("the shipped Known Buffs are clean: each a long Buff, none of Food, Drink or a class spell", function()
  for id, k in pairs(ns.Known.BUFFS) do
    H.eq(type(id), "number")
    for spellID, name in pairs(k.spells) do
      H.eq(type(spellID) == "number" and type(name) == "string", true)
      H.eq(name ~= "Food" and name ~= "Drink", true, "item " .. id .. " has " .. name)
    end
    H.eq(k.duration == nil or k.duration > 60, true)
  end
end)

H.test("Clean drops the time of a wrong Buff with it: a potion is not missing a totem's 2 minutes for good", function()
  local db = { buffs = {
    [5634] = { duration = 120, spells = { [10612] = "Windfury Totem" } }, -- Free Action Potion
    [9206] = { duration = 120, spells = { [10612] = "Windfury Totem" } }, -- Elixir of Greater Strength
    [13724] = { duration = 900, spells = { [10612] = "Windfury Totem", [1248421] = "Well Fed" } },
    [13510] = { duration = 7000, spells = {} }, -- nothing learned, its own time seen
  } }
  local store = Snacks.Open(db)
  store:Clean(function() return false end, function() return "Some Item" end, function(id) return id == 13724 end, "Well Fed")
  H.eq(store:Learned(5634), { spells = {} }, "no time left: not known to give a Buff")
  store:SetDuration(5634, 30)
  H.eq(store:Learned(5634).duration, 30, "its own short Buff is kept again")
  H.eq(store:Learned(9206).duration, 3600, "back to the shipped time")
  H.eq(store:Learned(13724), { duration = 900, spells = { [1248421] = "Well Fed" } }, "a good Buff keeps its time")
  H.eq(store:Learned(13510).duration, 7000, "nothing dropped: the time stays")
end)

H.test("Clean knows Forever's Well Fed by its spell, whatever language it was learned in", function()
  local db = { buffs = { [1082] = { duration = 900, spells = { [1248421] = "Wohlgen\195\164hrt", [10612] = "Totem" } } } }
  local store = Snacks.Open(db)
  H.eq(store:Clean(function() return false end, function() return "Redridge Goulash" end, function() return true end, "Well Fed"), 1)
  H.eq(store:Learned(1082), { duration = 900, spells = { [1248421] = "Wohlgen\195\164hrt" } })
end)

H.test("Clean drops what older builds learned by mistake and keeps the real Buffs", function()
  local db = { buffs = {
    [13928] = { duration = 900, spells = { [1249523] = "Well Fed", [22734] = "Drink", [1238640] = "Ghost Wolf", [1131] = "Food" } },
    [21151] = { duration = 900, spells = { [10432] = "Lightning Shield" } },
    [12217] = { duration = 600, spells = {} },
    [12218] = { spells = { [15852] = "Dragonbreath Chili" } },
  } }
  local store = Snacks.Open(db)
  local n = store:Clean(function(id) return id == 10432 end, function(id)
    return ({ [12218] = "Dragonbreath Chili", [13928] = "Grilled Squid" })[id]
  end)
  H.eq(n, 4)
  H.eq(db.buffs[13928].spells, { [1249523] = "Well Fed" })
  H.eq(db.buffs[21151].spells, {})
  H.eq(db.buffs[12217].duration, 600)
  H.eq(db.buffs[12218].spells, { [15852] = "Dragonbreath Chili" })
  H.eq(store:Clean(function() return false end), 0, "a second Clean finds nothing")
end)

H.test("Clean keeps an item's other Buffs while its name is not loaded (one may be named after it)", function()
  local db = { buffs = {
    [12218] = { spells = { [1248406] = "Well Fed", [15852] = "Dragonbreath Chili", [1131] = "Food" } },
  } }
  local store = Snacks.Open(db)
  H.eq(store:Clean(function() return false end, function() return nil end), 1, "only Food is dropped")
  H.eq(db.buffs[12218].spells, { [1248406] = "Well Fed", [15852] = "Dragonbreath Chili" })
end)

H.test("CanForget: only what the account learned itself, not a Known Buff", function()
  ns.Known.BUFFS[99002] = { spells = { [24799] = "Well Fed" } }
  local store = Snacks.Open({})
  H.eq(store:CanForget(99002), false, "a Known Buff alone has nothing to forget")
  store:SetDuration(99002, 1800)
  H.eq(store:CanForget(99002), false, "nor a duration without a learned spell")
  store:Learn(99002, 24799, "Well Fed")
  H.eq(store:CanForget(99002), true)
  store:Forget(99002)
  H.eq(store:CanForget(99002), false)
  ns.Known.BUFFS[99002] = nil
end)

H.test("Everything in my bags is a setting of the whole Bar, off by default; Setups are not touched by it", function()
  local db = {}
  local store = ns.Snacks.Open(db)
  store:Add("Omny", 13510)
  H.eq({ store:Settings().bags, store:BagMode() }, { false, false })
  H.eq(store:Set("bags", true), true)
  store = ns.Snacks.Open(db) -- a reload
  H.eq({ store:Settings().bags, store:BagMode(), store:List("Omny", 1) }, { true, true, { 13510 } })
  H.eq(store:Set("bags", "yes"), false)
end)

H.test("an item is crossed out for good and brought back by the same call", function()
  local db = {}
  local store = ns.Snacks.Open(db)
  H.eq(store:IsCrossedOut(13446), false)
  H.eq(store:ToggleCrossedOut(13446), true)
  store:ToggleCrossedOut(15869)
  store = ns.Snacks.Open(db) -- a reload
  H.eq({ store:IsCrossedOut(13446), store:CrossedOut() }, { true, { 13446, 15869 } })
  H.eq(store:ToggleCrossedOut(13446), false)
  H.eq({ store:IsCrossedOut(13446), store:CrossedOut() }, { false, { 15869 } })
end)

H.test("broken crossed out items are dropped", function()
  local store = ns.Snacks.Open({ crossedOut = { [13446] = true, [15869] = "x", name = true, [-3] = true } })
  H.eq(store:CrossedOut(), { 13446 })
  H.eq(ns.Snacks.Open({ crossedOut = 7 }):CrossedOut(), {})
end)

H.test("a switch kept in a Setup (the first 0.2.0) becomes the setting, on any character", function()
  local db = { characters = { Omny = { setups = { { name = "Default", default = true, snacks = { 13510 } } } },
    Twink = { setups = { { name = "Raid", bags = true, snacks = { 13444 }, conditions = {} }, { name = "Default", default = true } } },
    Broken = 3 } }
  local store = ns.Snacks.Open(db)
  H.eq(store:BagMode(), true)
  H.eq(db.characters.Twink.setups[1], { name = "Raid", snacks = { 13444 }, conditions = {} })
  -- Switched off later it stays off.
  store:Set("bags", false)
  H.eq(ns.Snacks.Open(db):BagMode(), false)
  -- A Setup that had it off does not switch it on.
  H.eq(ns.Snacks.Open({ characters = { Omny = { setups = { { name = "Default", default = true, bags = false } } } } }):BagMode(), false)
end)

H.test("Sort puts one Setup in order by rank, then name; alike ones keep their order", function()
  local store = ns.Snacks.Open({})
  for _, id in ipairs({ 5, 4, 3, 2, 1 }) do store:Add("Omny", id) end
  local keys = { [1] = { 1, "b" }, [2] = { 2, "x" }, [3] = { 1, "A" }, [4] = { 2, "x" }, [5] = { 3, "a" } }
  local function key(id) return keys[id][1], keys[id][2] end
  H.eq(store:Sort("Omny", 1, key), true)
  H.eq(store:List("Omny"), { 3, 1, 4, 2, 5 })
  H.eq(store:Sort("Omny", 1, key), false)
  H.eq(store:Sort("Omny", 7, key), false)
end)

H.test("Swap puts a Twin in a Snack's place, with its Want", function()
  local store = ns.Snacks.Open({})
  for _, id in ipairs({ 1, 2, 3 }) do store:Add("Omny", id) end
  local raid = store:NewSetupWith("Omny", "Raid", { 2, 9 })
  store:SetWant("Omny", 2, 20)
  H.eq(store:Swap("Omny", 2, 7), true)
  H.eq({ store:List("Omny"), store:List("Omny", raid) }, { { 1, 7, 3 }, { 7, 9 } })
  H.eq({ store:Want("Omny", 7), store:Want("Omny", 2) }, { 20, 0 })
  H.eq({ store:Swap("Omny", 2, 7), store:Swap("Omny", 7, 7), store:Swap("Nobody", 7, 2) }, { false, false, false })

  -- In one Setup alone: the others keep the Snack and its Want.
  H.eq(store:Swap("Omny", 7, 2, "Raid"), true)
  H.eq({ store:List("Omny"), store:List("Omny", raid) }, { { 1, 7, 3 }, { 2, 9 } })
  H.eq({ store:Want("Omny", 2, "Raid"), store:Want("Omny", 7, "Default"), store:Want("Omny", 7) }, { 20, 20, 20 })
  H.eq(store:Swap("Omny", 7, 2, "Nowhere"), false)

  -- Where the Twin already is, the Snack just leaves and the higher Want counts.
  store:Add("Omny", 2)
  store:SetWant("Omny", 2, 5, "Default")
  H.eq(store:Swap("Omny", 7, 2), true)
  H.eq({ store:List("Omny"), store:Want("Omny", 2, "Default"), store:Want("Omny", 2, "Raid"), store:Want("Omny", 7) }, { { 1, 3, 2 }, 20, 20, 0 })

  -- A Setup's own Want goes along as its own.
  store:SetWant("Omny", 3, 4)
  store:SetWant("Omny", 3, 12, "Default")
  store:Swap("Omny", 3, 8)
  H.eq({ store:Want("Omny", 8, "Default"), store:SetupWants("Omny", 8)[1].own, store:Want("Omny", 3) }, { 12, true, 0 })
end)

-- Several Bars -----------------------------------------------------------------------------

H.test("a SnackBarDB from before has one Bar with every Snack on it", function()
  local db = { characters = { [ME] = { setups = { { name = "Default", default = true, snacks = { 1, 2 } } } } },
    position = { point = "TOP", relPoint = "TOP", x = 3, y = -4 } }
  local store = Snacks.Open(db)
  H.eq(store:Bars(ME), 1)
  H.eq({ store:BarOf(ME, 1), store:BarOf(ME, 2) }, { 1, 1 })
  H.eq(store:Position(ME), { point = "TOP", relPoint = "TOP", x = 3, y = -4 })
  H.eq(store:Position(ME, 1), store:Position(ME))
  H.eq({ db.bars, db.positions, db.characters[ME].setups[1].bars }, {})
end)

H.test("Bars are added by hand, up to MAX_BARS, and start without Snacks", function()
  local store = Snacks.Open({})
  store:Add(ME, 1)
  H.eq(store:AddBar(ME), 2)
  H.eq({ store:Bars(ME), store:BarOf(ME, 1) }, { 2, 1 })
  H.eq({ store:AddBar(ME), store:AddBar(ME), store:AddBar(ME) }, { 3, 4 })
  H.eq(store:Bars(ME), Snacks.MAX_BARS)
end)

H.test("a Snack is put on a Bar per Setup; the Setup's list and order stay", function()
  local db = {}
  local store = Snacks.Open(db)
  store:Add(ME, 1); store:Add(ME, 2); store:Add(ME, 3)
  store:AddBar(ME)
  H.eq(store:SetBarOf(ME, 2, 2), true)
  H.eq(store:SetBarOf(ME, 2, 2), false) -- there already
  H.eq(store:SetBarOf(ME, 9, 2), false) -- not in the Setup
  H.eq(store:SetBarOf(ME, 1, 3), false) -- no such Bar
  H.eq(store:SetBarOf(ME, 1, 1.5), false)
  H.eq({ store:BarOf(ME, 1), store:BarOf(ME, 2), store:BarOf(ME, 3) }, { 1, 2, 1 })
  H.eq(store:List(ME), { 1, 2, 3 })
  -- Another Setup holds the same Snack on its own Bar.
  local i = store:NewSetup(ME)
  H.eq(store:BarOf(ME, 2, i), 2) -- a copy keeps the Bars
  H.eq(store:SetBarOf(ME, 2, 1, i), true)
  H.eq({ store:BarOf(ME, 2, i), store:BarOf(ME, 2) }, { 1, 2 })
  H.eq(db.characters[ME].setups[1].bars, nil) -- all on Bar 1: nothing kept
end)

H.test("a Snack that leaves its Setup leaves its Bar; a swapped one takes its place", function()
  local store = Snacks.Open({})
  store:Add(ME, 1); store:Add(ME, 2)
  store:AddBar(ME)
  store:SetBarOf(ME, 1, 2)
  store:Remove(ME, 1)
  store:Add(ME, 1)
  H.eq(store:BarOf(ME, 1), 1)
  store:SetBarOf(ME, 2, 2)
  store:Swap(ME, 2, 7)
  H.eq({ store:List(ME), store:BarOf(ME, 7) }, { { 7, 1 }, 2 })
end)

H.test("removing the last Bar puts its Snacks on Bar 1 and forgets its place", function()
  local db = {}
  local store = Snacks.Open(db)
  store:Add(ME, 1); store:Add(ME, 2); store:Add(ALT, 1)
  store:AddBar(ME); store:AddBar(ME)
  store:SetBarOf(ME, 1, 3); store:SetBarOf(ME, 2, 2); store:SetBarOf(ALT, 1, 3)
  store:SetPosition(ME, "LEFT", "LEFT", 5, 6, 3)
  H.eq(store:Position(ME, 3), { point = "LEFT", relPoint = "LEFT", x = 5, y = 6 })
  H.eq(store:Position(ME), nil) -- the first Bar's place is its own
  H.eq({ store:RemoveBar(ME) }, { 3, 1 })
  H.eq({ store:Bars(ME), store:BarOf(ME, 1), store:BarOf(ME, 2) }, { 2, 1, 2 })
  H.eq({ store:Position(ME, 3), db.positions }, {})
  H.eq({ store:RemoveBar(ME) }, { 2, 1 })
  H.eq({ store:Bars(ME), db.bars, store:RemoveBar(ME) }, { 1 }) -- the first Bar stays
  store:AddBar(ME); store:AddBar(ME)
  H.eq(store:BarOf(ME, 1), 1) -- a Bar added again starts empty
end)

H.test("removing a Bar in between or the first: those after it move up with Snacks and places", function()
  local db = {}
  local store = Snacks.Open(db)
  for id = 1, 4 do store:Add(ME, id) end
  for _ = 1, 3 do store:AddBar(ME) end
  for id = 2, 4 do store:SetBarOf(ME, id, id) end
  for n = 2, 4 do store:SetPosition(ME, "LEFT", "LEFT", n, n, n) end
  H.eq({ store:RemoveBar(ME, 2) }, { 2, 1 })
  H.eq({ store:Bars(ME), store:BarOf(ME, 2), store:BarOf(ME, 3), store:BarOf(ME, 4) }, { 3, 1, 2, 3 })
  H.eq({ store:Position(ME, 2).x, store:Position(ME, 3).x, store:Position(ME, 4) }, { 3, 4 })
  store:RemoveBar(ME, 1)
  H.eq({ store:Bars(ME), store:BarOf(ME, 1), store:BarOf(ME, 3), store:BarOf(ME, 4) }, { 2, 1, 1, 2 })
  H.eq({ store:Position(ME).x, store:Position(ME, 2).x, store:Position(ME, 3) }, { 3, 4 })
  H.eq({ store:RemoveBar(ME, 3) }, {}) -- no such Bar
end)

H.test("each character has its own Bars, starting with a copy of those they shared", function()
  local db = { bars = 3, position = { point = "TOP", relPoint = "TOP", x = 1, y = 2 }, positions = { [3] = { point = "LEFT", x = 5, y = 6 } },
    characters = { [ALT] = { setups = { { name = "Default", default = true, snacks = { 1 }, bars = { [1] = 3 } } } } } }
  local store = Snacks.Open(db)
  H.eq({ store:Bars(ME), store:Bars(ALT), store:BarOf(ALT, 1) }, { 3, 3, 3 })
  store:Add(ME, 1); store:SetBarOf(ME, 1, 3)
  store:NameBar(ME, 3, "Raid")
  store:SetPosition(ME, "TOP", "TOP", 50, 60)
  store:RemoveBar(ME, 2)
  H.eq({ store:Bars(ME), store:BarOf(ME, 1), store:BarName(ME, 2), store:Position(ME, 2).x, store:Position(ME).x }, { 2, 2, "Raid", 5, 50 })
  store = Snacks.Open(db) -- the other one logs in later
  H.eq({ store:Bars(ALT), store:BarOf(ALT, 1), store:BarName(ALT, 3) or "none", store:Position(ALT, 3).x, store:Position(ALT).x }, { 3, 3, "none", 5, 1 })
  store:AddBar(ALT)
  H.eq({ store:Bars(ALT), store:Bars(ME), store:Bars("New Bonk"), store:Bars(nil), db.bars }, { 4, 2, 3, 3, 3 })
end)

H.test("each Bar has its own direction, at first that of the old setting", function()
  local db = { bars = 2, settings = { orientation = "vertical" } }
  local store = Snacks.Open(db)
  H.eq({ store:BarSetting(ME, 1, "orientation"), store:BarSetting(ME, 2, "orientation") }, { "vertical", "vertical" })
  store:SetBarSetting(ME, 2, "orientation", "horizontal")
  H.eq({ store:BarSetting(ME, 1, "orientation"), store:BarSetting(ME, 2, "orientation"), store:BarSetting(ALT, 2, "orientation") }, { "vertical", "horizontal", "vertical" })
  store:AddBar(ME)
  H.eq(store:BarSetting(ME, 3, "orientation"), "horizontal") -- as the one before it
  store:RemoveBar(ME, 1)
  H.eq({ store:BarSetting(ME, 1, "orientation"), store:BarSetting(ME, 2, "orientation"), store:SetBarSetting(ME, 1, "orientation", "round") }, { "horizontal", "horizontal", false })
end)

H.test("a Bar's place remembers how it was laid out there", function()
  local store = Snacks.Open({ settings = { grow = "after" } })
  store:SetPosition(ME, "TOP", "TOP", 1, 2)
  store:SetBarSetting(ME, 1, "grow", "before")
  store:SetBarSetting(ME, 1, "orientation", "vertical")
  H.eq({ store:PlacedLook(ME, 1).grow, store:PlacedLook(ME, 1).orientation, store:BarSetting(ME, 1, "grow") }, { "after", "horizontal", "before" })
end)

H.test("a Bar's own settings win over the common ones, switched off too, and are repaired", function()
  local db = { settings = { size = 40, clickToUse = true } }
  local store = Snacks.Open(db)
  store:AddBar(ME)
  H.eq({ store:SetBarSetting(ME, 2, "size", 51), store:SetBarSetting(ME, 2, "clickToUse", false), store:SetBarSetting(ME, 2, "twins", false),
    store:SetBarSetting(ME, 2, "shown", 1) }, { true, true, false, false })
  local settings, own = store:BarSettings(ME, 2)
  H.eq({ settings.size, settings.clickToUse, settings.twins, own }, { 52, false, true, { size = true, clickToUse = true, orientation = true, anchor = true, grow = true } }) -- as the Bar before it runs
  H.eq(select(2, store:BarSettings(ME, 1)), {})
  store:Set("size", 30)
  H.eq({ store:BarSetting(ME, 1, "size"), store:BarSetting(ME, 2, "size") }, { 30, 52 })
  store:NewSetup(ME)
  store:SetBarSetting(ME, 2, "size", nil, 2)
  H.eq({ store:BarSetting(ME, 2, "size", 1), store:BarSetting(ME, 2, "size", 2) }, { 52, 30 })
  local looks = db.characters[ME].setups[1].ownBars.looks
  looks[2] = { size = "big", clickToUse = "no" }
  H.eq({ store:BarSetting(ME, 2, "size", 1), store:BarSetting(ME, 2, "clickToUse", 1) }, { 30, true })
  looks[2] = 5
  H.eq({ store:BarSetting(ME, 2, "size", 1), store:SetBarSetting(ME, 2, "gap", 3, 1), store:BarSetting(ME, 2, "gap", 1) }, { 30, true, 3 })
end)

H.test("Undo brings back Snacks and Bars, the last first, and keeps what changed since", function()
  local store = Snacks.Open({})
  for id = 1, 5 do store:Add(ME, id) end
  store:AddBar(ME)
  store:AddBar(ME)
  store:SetBarOf(ME, 3, 2)
  store:SetBarOf(ME, 4, 3)
  store:NameBar(ME, 2, "Food")
  store:SetPosition(ME, "TOP", "TOP", 7, 8, 2)
  store:SetBarSetting(ME, 2, "anchor", "end")
  store:SetWant(ME, 3, 20)
  store:Remove(ME, 3)
  store:RemoveBar(ME, 2)
  H.eq({ store:Bars(ME), store:BarOf(ME, 4) }, { 2, 2 })
  store:Move(ME, 5, -1) -- 1 2 5 4
  store:NameBar(ME, 2, "Later")
  H.eq(select(2, store:Undo(ME)), 2)
  H.eq({ store:Bars(ME), store:BarName(ME, 2), store:Position(ME, 2).x, store:BarSetting(ME, 2, "anchor"), store:BarSetting(ME, 3, "anchor"),
    store:BarName(ME, 3), store:BarOf(ME, 4) }, { 3, "Food", 7, "end", "center", "Later", 3 })
  store:Undo(ME)
  H.eq({ store:List(ME), store:BarOf(ME, 3), store:Want(ME, 3) }, { { 1, 2, 3, 5, 4 }, 2, 20 })
  H.eq({ store:Undo(ME) }, { nil, "nothing" })
  -- Added again by hand: nothing to bring back. Full: it waits.
  store:Remove(ME, 1)
  store:Add(ME, 1)
  H.eq(store:Removed(ME), nil)
  store:Remove(ME, 1)
  for id = 10, 40 do store:Add(ME, id) end
  H.eq(select(2, store:Undo(ME)), "full")
  store:RemoveBar(ME, 3)
  while store:AddBar(ME) do end
  H.eq(select(2, store:Undo(ME)), "full")
end)

H.test("a new Setup takes its Snacks from one Setup and its Bars from another", function()
  local store = Snacks.Open({})
  for id = 1, 3 do store:Add(ME, id) end
  store:AddBar(ME)
  store:SetBarOf(ME, 3, 2)
  store:NewSetup(ME)
  store:RemoveBar(ME, 2, 1)
  store:NameBar(ME, 1, "One", 1)
  H.eq(store:NewSetup(ME, 2, 1, "Mix"), 1)
  local s = store:Setups(ME)[1]
  H.eq({ s.name, s.snacks, store:Bars(ME, 1), store:BarName(ME, 1, 1), store:BarOf(ME, 3, 1) }, { "Mix", { 1, 2, 3 }, 1, "One", 1 })
  store:AddBar(ME, 1)
  H.eq(store:BarOf(ME, 3, 1), 1)
  H.eq({ store:NewSetup(ME, 0, 3), #store:List(ME, 1), store:Bars(ME, 1) }, { 1, 0, 2 })
end)

H.test("a place saved in another Scale is turned into the one now", function()
  local db = { position = { point = "TOP", relPoint = "TOP", x = 10, y = -20 } }
  local store = Snacks.Open(db)
  store:SetPosition(ALT, "TOP", "TOP", 30, -40)
  store:Set("scale", 200)
  H.eq({ store:Position(ME).x, store:Position(ALT).y }, { 5, -20 })
end)

H.test("a Bar's name: trimmed, up to 16 letters, empty takes it away", function()
  local store = Snacks.Open({})
  H.eq(store:BarName(ME, 1), nil)
  H.eq({ store:NameBar(ME, 1, "  Kräuter |cff "), store:BarName(ME, 1) }, { true, "Kräuter cff" })
  H.eq({ store:NameBar(ME, 1, ("ü"):rep(16)), store:NameBar(ME, 1, ("ü"):rep(17)), store:NameBar(ME, 2, "x") }, { true, false, false })
  store:NameBar(ME, 1, " ")
  H.eq(store:BarName(ME, 1), nil)
  store:NameBar(ME, 1, "Bar 1")
  H.eq(store:BarName(ME, 1), nil)
end)

H.test("broken Bars read as Bar 1", function()
  local db = { bars = "many", characters = { [ME] = { setups = {
    { name = "Default", default = true, snacks = { 1, 2, 3 }, bars = { [1] = 9, [2] = "x", [3] = 2, [8] = 2 } } } } } }
  local store = Snacks.Open(db)
  H.eq({ store:Bars(ME), store:BarOf(ME, 3) }, { 1, 1 }) -- Bar 2 is not there (yet)
  db.bars = 99
  H.eq(store:Bars(ME), Snacks.MAX_BARS)
  H.eq({ store:BarOf(ME, 1), store:BarOf(ME, 2), store:BarOf(ME, 3) }, { 1, 1, 2 })
  H.eq(db.characters[ME].setups[1].bars, { [3] = 2 }) -- one that is no Snack of the Setup is dropped
end)

-- Two Setups: 1 "Raid" and the Default (2).
local function two()
  local store = Snacks.Open({})
  store:NewSetup(ME)
  return store
end

H.test("a Bar is copied to another Setup: onto an empty Bar, else as a new one", function()
  local store = two()
  store:AddBar(ME, 1)
  for _, id in ipairs({ 1, 2 }) do store:Add(ME, id, 1, 1) end
  for _, id in ipairs({ 3, 4, 5 }) do store:Add(ME, id, 1, 2) end
  store:NameBar(ME, 2, "Totems", 1)
  store:SetBarSetting(ME, 2, "orientation", "vertical", 1)
  store:SetBarSetting(ME, 2, "size", 50, 1)
  H.eq({ store:CopyBar(ME, 2, 1, 2) }, { 1, 0, false }) -- the Default's only Bar is empty
  H.eq({ store:List(ME, 2), store:Bars(ME, 2), store:BarName(ME, 1, 2) }, { { 3, 4, 5 }, 1, "Totems" })
  H.eq({ store:BarSetting(ME, 1, "orientation", 2), store:BarSetting(ME, 1, "size", 2) }, { "vertical", 50 })
  store:SetBarSetting(ME, 1, "size", 30, 2)
  H.eq(store:BarSetting(ME, 2, "size", 1), 50) -- each has its own
  H.eq({ store:CopyBar(ME, 1, 1, 2) }, { 2, 0, true })
  H.eq({ store:BarCounts(ME, 2), store:BarOf(ME, 1, 2), store:BarSetting(ME, 2, "orientation", 2) }, { { 3, 2 }, 2, "horizontal" })
  H.eq({ store:CopyBar(ME, 1, 1, 2) }, { nil, "there" })
  store:Add(ME, 9, 1, 1)
  H.eq({ store:CopyBar(ME, 1, 1, 2) }, { 3, 2, true }) -- two stay on the other Bar
  H.eq(store:BarCounts(ME, 2), { 3, 2, 1 })
  H.eq(store:List(ME, 1), { 1, 2, 3, 4, 5, 9 })
  for _ = 1, 3 do store:Undo(ME, 2) end
  H.eq({ store:List(ME, 2), store:Bars(ME, 2), store:BarName(ME, 1, 2), store:BarSetting(ME, 1, "orientation", 2) }, { {}, 1, nil, "horizontal" })
  H.eq({ store:CopyBar(ME, 1, 1, 1) }, { nil, "same" })
  H.eq({ store:CopyBar(ME, 1, 1, 0) }, { nil, "same" })
end)

H.test("a copy in place of a Bar: its Snacks go and Undo brings them back, from either Setup", function()
  local store = two()
  for _, id in ipairs({ 1, 2, 3 }) do store:Add(ME, id, 1) end
  for _ = 1, 3 do store:AddBar(ME, 2) end
  for n = 1, 4 do for k = 1, 2 do store:Add(ME, n * 10 + k, 2, n) end end
  store:Move(ME, 22, -1, 2)
  store:Add(ME, 3, 2, 2)
  store:SetPosition(ME, "LEFT", "LEFT", 7, 8, 2, 2)
  local before = store:List(ME, 2)
  H.eq({ store:CopyBar(ME, 1, 1, 2) }, { nil, "full" })
  H.eq({ store:CopyBar(ME, 1, 1, 2, 2) }, { 2, 0, false })
  H.eq({ store:BarCounts(ME, 2), store:BarOf(ME, 3, 2), store:Position(ME, 2, 2).x }, { { 2, 3, 2, 2 }, 2, 7 })
  store:Add(ME, 50, 2, 1) -- what came since stays
  local entry, _, at = store:Removed(ME, 1)
  H.eq({ entry.copiedBar, at }, { 2, 2 })
  H.eq(store:Undo(ME, 1) ~= nil, true)
  before[#before + 1] = 50
  H.eq({ store:List(ME, 2), store:BarCounts(ME, 2), store:Position(ME, 2, 2).x }, { before, { 3, 3, 2, 2 }, 7 })
  H.eq({ store:Undo(ME, 1) }, { nil, "nothing" })
end)

H.test("a copy is undone from its source only while nothing later waits in the target", function()
  local store = two()
  store:Add(ME, 1, 1)
  store:Add(ME, 7, 2)
  store:CopyBar(ME, 1, 1, 2)
  store:Remove(ME, 7, 2)
  H.eq(store:Removed(ME, 1), nil)
  store:Undo(ME, 2)
  H.eq(store:Removed(ME, 1) ~= nil, true)
  store:Add(ME, 8, 2, 2) -- put on the copied Bar since
  store:Undo(ME, 1)
  H.eq({ store:List(ME, 2), store:Bars(ME, 2) }, { { 7, 8 }, 1 })
end)

H.test("the Reagent Bar is copied: what it shows and its look, not its place", function()
  local store = two()
  store:SetBarSetting(ME, Snacks.REAGENT_BAR, "size", 44, 1)
  store:ReagentsOn(ME, 2, true)[5] = false
  store:SetReagentsDocked(ME, false, 1)
  H.eq(store:CopyReagents(ME, 1, 2, { [5] = true, [6] = false }), true)
  H.eq({ store:ReagentsOn(ME, 2), store:ReagentSettings(ME, 2).size, store:ReagentsDocked(ME, 2) }, { { [5] = true, [6] = false }, 44, true })
  store:Undo(ME, 1)
  H.eq(store:ReagentsOn(ME, 2), { [5] = false })
  H.eq(select(2, store:ReagentSettings(ME, 2)).size, nil)
end)
