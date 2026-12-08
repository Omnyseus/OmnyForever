-- Drop model: a game drop from the loot history (C_LootHistory) read into a
-- Drop with its Picks, Rolls, Winner or All Passed.
local H = require("harness")
local ns = H.loadCore()
local Drop = ns.Drop

-- Enum.EncounterLootDropRollState as the client reports it (retail values).
local S = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
local THUNDERFURY = "|cffff8000|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"

local function context(extra)
  local ctx = { states = S, isSecret = function() return false end }
  for k, v in pairs(extra or {}) do ctx[k] = v end
  return ctx
end

local function roller(name, class, state, roll)
  return { playerName = name, playerClass = class, state = state, roll = roll }
end

-- "pick: name roll*, name ..." per group, for compact expectations.
local function picks(drop)
  local lines = {}
  for _, group in ipairs(drop.groups) do
    local names = {}
    for _, p in ipairs(group.players) do
      names[#names + 1] = p.name .. (p.roll and (" " .. p.roll) or "") .. (p.isWinner and "*" or "")
    end
    lines[#lines + 1] = group.pick .. ": " .. table.concat(names, ", ")
  end
  return lines
end

io.write("Drop\n")

H.test("each player lands in the group of their Pick", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, rollInfos = {
    roller("Ann", "MAGE", S.Pass), roller("Bob", "WARRIOR", S.NeedMainSpec, 50),
    roller("Cid", "ROGUE", S.NoRoll), roller("Dee", "PRIEST", S.Greed, 20),
  } }, context())
  H.eq(picks(d), { "Need: Bob 50", "Greed: Dee 20", "Pass: Ann", "Waiting: Cid" })
end)

H.test("both Need states count as Need, Transmog as Greed", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, rollInfos = {
    roller("Ann", "MAGE", S.NeedOffSpec, 10), roller("Bob", "WARRIOR", S.NeedMainSpec, 50),
    roller("Cid", "ROGUE", S.Transmog, 30), roller("Dee", "PRIEST", S.Greed, 20),
  } }, context())
  H.eq(picks(d), { "Need: Bob 50, Ann 10", "Greed: Cid 30, Dee 20" })
end)

H.test("within a Pick the highest Roll comes first, players without a Roll last, then by name", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, rollInfos = {
    roller("Zed", "MAGE", S.Greed), roller("Bob", "WARRIOR", S.Greed, 12), roller("Ann", "ROGUE", S.Greed),
    roller("Cid", "PRIEST", S.Greed, 99), roller("Eve", "DRUID", S.NoRoll), roller("Dan", "DRUID", S.NoRoll),
  } }, context())
  H.eq(picks(d), { "Greed: Cid 99, Bob 12, Ann, Zed", "Waiting: Dan, Eve" })
end)

H.test("a Drop with Picks still Waiting is running: no Winner, not All Passed, not finished", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, rollInfos = {
    roller("Bob", "WARRIOR", S.NeedMainSpec, 50), roller("Cid", "ROGUE", S.NoRoll),
  } }, context())
  H.eq({ d.winner, d.allPassed, d.finished }, { nil, false, false })
end)

H.test("a Drop with a Winner is finished and marks the Winner among the Picks", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY,
    winner = { playerName = "Bob", playerClass = "WARRIOR", roll = 50, state = S.NeedMainSpec, isWinner = true },
    rollInfos = {
      roller("Ann", "MAGE", S.NeedOffSpec, 80), roller("Bob", "WARRIOR", S.NeedMainSpec, 50),
      roller("Dee", "PRIEST", S.Greed, 99),
    } }, context())
  H.eq({ d.winner, d.allPassed, d.finished }, { { name = "Bob", class = "WARRIOR" }, false, true })
  H.eq(picks(d), { "Need: Ann 80, Bob 50*", "Greed: Dee 99" })
end)

H.test("a Drop everyone passed on is All Passed and finished, with no Winner", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, allPassed = true, rollInfos = {
    roller("Ann", "MAGE", S.Pass), roller("Bob", "WARRIOR", S.Pass),
  } }, context())
  H.eq({ d.winner, d.allPassed, d.finished }, { nil, true, true })
  H.eq(picks(d), { "Pass: Ann, Bob" })
end)

H.test("a Drop carries its item link and itemID", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, rollInfos = {} }, context())
  H.eq({ d.itemLink, d.itemID }, { THUNDERFURY, 19019 })
end)

-- Secret values: the client hides some values from AddOns (issecretvalue).
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local function secretContext() return context({ isSecret = function(v) return v == SECRET end }) end

H.test("secret names, Picks and Rolls read as \"?\", a secret class as none", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, rollInfos = {
    roller(SECRET, "MAGE", S.Greed, 40), roller("Bob", SECRET, S.Greed, SECRET), roller("Cid", "ROGUE", SECRET),
  } }, secretContext())
  H.eq(picks(d), { "Greed: ? 40, Bob ?", "?: Cid" })
  H.eq(d.groups[1].players[2].class, nil)
end)

H.test("a secret item link reads as \"?\" without an itemID", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = SECRET, rollInfos = {} }, secretContext())
  H.eq({ d.itemLink, d.itemID }, { "?", nil })
end)

H.test("a secret Winner name still marks the Winner the game flags; a secret allPassed is not All Passed", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, allPassed = SECRET,
    winner = { playerName = SECRET, playerClass = "WARRIOR" },
    rollInfos = { { playerName = "Bob", playerClass = "WARRIOR", state = S.NeedMainSpec, roll = 50, isWinner = true } },
  }, secretContext())
  H.eq({ d.winner, d.allPassed, d.finished }, { { name = "?", class = "WARRIOR" }, false, true })
  H.eq(picks(d), { "Need: Bob 50*" })
end)

H.test("a Pick state the Module does not know reads as \"?\", the player is kept", function()
  local d = Drop.Read({ lootListID = 1, itemHyperlink = THUNDERFURY, rollInfos = { roller("Ann", "MAGE", 42) } },
    context())
  H.eq(picks(d), { "?: Ann" })
end)

-- An encounter of the loot history and its drops.
local BINDINGS = "|cffff8000|Hitem:18563::::::::60:::::|h[Bindings of the Windseeker]|h|r"
local function gameDrop(listID, link, extra)
  local d = { lootListID = listID, itemHyperlink = link, rollInfos = {} }
  for k, v in pairs(extra or {}) do d[k] = v end
  return d
end
local function keys(drops)
  local out = {}
  for i, d in ipairs(drops) do out[i] = d.key end
  return out
end

H.test("each Drop of an encounter gets a key of encounter, loot list entry and item", function()
  local drops = Drop.ReadEncounter({ encounterID = 672, encounterName = "Garr" },
    { gameDrop(1, THUNDERFURY), gameDrop(2, BINDINGS) }, context())
  H.eq(keys(drops), { "672:1:19019", "672:2:18563" })
end)

H.test("two copies of one item under one loot list entry stay two Drops with their own keys", function()
  local drops = Drop.ReadEncounter({ encounterID = 672 },
    { gameDrop(3, BINDINGS), gameDrop(3, THUNDERFURY), gameDrop(3, BINDINGS) }, context())
  H.eq(keys(drops), { "672:3:18563", "672:3:19019", "672:3:18563#2" })
end)

H.test("WoW Forever's lootListKey counts as the loot list entry", function()
  local drops = Drop.ReadEncounter({ encounterID = 672 }, { { lootListKey = 4, itemHyperlink = BINDINGS } }, context())
  H.eq(keys(drops), { "672:4:18563" })
end)

H.test("a Drop knows its boss (the encounter's name) and zone when the game names them", function()
  local drops = Drop.ReadEncounter({ encounterID = 672, encounterName = "Garr" }, { gameDrop(1, BINDINGS) },
    context({ zone = "Molten Core" }))
  H.eq({ drops[1].boss, drops[1].zone }, { "Garr", "Molten Core" })
  drops = Drop.ReadEncounter({ encounterID = 9, encounterName = "" }, { gameDrop(1, BINDINGS) }, context())
  H.eq({ drops[1].boss, drops[1].zone }, { nil, nil })
end)

H.test("a Drop knows its boss kill: the encounter's ID and start time when the game gives them", function()
  local drops = Drop.ReadEncounter({ encounterID = 672, startTime = 1764964380 }, { gameDrop(1, BINDINGS) }, context())
  H.eq({ drops[1].encounterID, drops[1].encounterStart }, { 672, 1764964380 })
  drops = Drop.ReadEncounter({ encounterID = SECRET, startTime = SECRET }, { gameDrop(1, BINDINGS) }, secretContext())
  H.eq({ drops[1].encounterID, drops[1].encounterStart }, { nil, nil })
end)

H.test("secret or missing encounter and loot list values read as \"?\" in the key, a secret boss as none", function()
  local drops = Drop.ReadEncounter({ encounterID = SECRET, encounterName = SECRET },
    { gameDrop(SECRET, BINDINGS), { rollInfos = {} } }, secretContext())
  H.eq(keys(drops), { "?:?:18563", "?:?:?" })
  H.eq(drops[1].boss, nil)
end)

H.test("an encounter without a drop list has no Drops", function()
  H.eq(Drop.ReadEncounter({ encounterID = 672 }, nil, context()), {})
end)
