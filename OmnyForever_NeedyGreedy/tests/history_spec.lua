-- History store: every finished Drop kept once in NeedyGreedyDB, across
-- reloads. Driven like the game drives it: the loot history read again
-- (Drops as ns.Drop.ReadEncounter gives them) at a time, by a character.
local H = require("harness")
local ns = H.loadCore()
local History = ns.History

-- Enum.EncounterLootDropRollState as the client reports it (retail values).
local S = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
local BINDINGS = "|cffff8000|Hitem:18563::::::::60:::::|h[Bindings of the Windseeker]|h|r"
local SECRET = setmetatable({}, { __tostring = function() error("attempt to read a secret value") end })

local function roller(name, class, state, roll, isWinner)
  return { playerName = name, playerClass = class, state = state, roll = roll, isWinner = isWinner }
end

-- The loot history as the game reports it, read into Drops the way the
-- Module reads it: { { encounter, drops = { game drop, ... } }, ... }, where
-- the player is in zone.
local function lootHistory(encounters, zone)
  local ctx = { states = S, isSecret = function(v) return rawequal(v, SECRET) end, zone = zone or "Molten Core" }
  local all = {}
  for _, e in ipairs(encounters) do
    for _, d in ipairs(ns.Drop.ReadEncounter(e.encounter, e.drops, ctx)) do all[#all + 1] = d end
  end
  return all
end
local GARR = { encounterID = 672, encounterName = "Garr" }

-- Bindings from Garr: Bonk won it with a Need 87 over Ann's Greed 99, Cid passed.
local function wonBindings(listID)
  return { lootListID = listID or 1, itemHyperlink = BINDINGS, allPassed = false,
    winner = roller("Bonk", "WARRIOR", S.NeedMainSpec, 87, true),
    rollInfos = { roller("Ann", "MAGE", S.Greed, 99), roller("Bonk", "WARRIOR", S.NeedMainSpec, 87, true),
      roller("Cid", "ROGUE", S.Pass) } }
end
local function runningBindings(listID)
  return { lootListID = listID or 1, itemHyperlink = BINDINGS, allPassed = false,
    rollInfos = { roller("Ann", "MAGE", S.Greed, 99), roller("Cid", "ROGUE", S.NoRoll) } }
end

local function read(h, drops, now, character)
  return h:Read(drops, { now = now or 1764964440, character = character or "Omny-Bonk" })
end

io.write("History\n")

H.test("a new NeedyGreedyDB gets an empty History with the format version", function()
  local db = {}
  local h = History.Open(db)
  H.eq(h:Drops(), {})
  H.eq(db.version, History.VERSION)
  H.eq(History.VERSION, 1)
end)

H.test("a finished Drop is stored with its item, time, zone, boss, character, players and Winner", function()
  local h = History.Open({})
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings() } } }), 1764964440, "Omny-Bonk")
  H.eq(h:Drops(), { {
    key = "672:1:18563", itemLink = BINDINGS, itemID = 18563, time = 1764964440,
    zone = "Molten Core", boss = "Garr", encounterID = 672, character = "Omny-Bonk",
    players = {
      { name = "Bonk", class = "WARRIOR", pick = "Need", roll = 87, isWinner = true },
      { name = "Ann", class = "MAGE", pick = "Greed", roll = 99 },
      { name = "Cid", class = "ROGUE", pick = "Pass" },
    },
    winner = { name = "Bonk", class = "WARRIOR" },
  } })
end)

H.test("a running Drop is not stored", function()
  local h = History.Open({})
  read(h, lootHistory({ { encounter = GARR, drops = { runningBindings() } } }))
  H.eq(h:Drops(), {})
end)

H.test("an All Passed Drop is stored as All Passed, without a Winner", function()
  local h = History.Open({})
  read(h, lootHistory({ { encounter = GARR, drops = { { lootListID = 1, itemHyperlink = BINDINGS, allPassed = true,
    rollInfos = { roller("Ann", "MAGE", S.Pass), roller("Cid", "ROGUE", S.Pass) } } } } }))
  local d = h:Drops()[1]
  H.eq({ d.allPassed, d.winner, #d.players }, { true, nil, 2 })
end)

-- The keys of the stored Drops, oldest first.
local function keys(h)
  local list = {}
  for _, d in ipairs(h:Drops()) do list[#list + 1] = d.key end
  return list
end

H.test("the same Drop read again (every Pick and update re-reads the loot history) is stored once", function()
  local h = History.Open({})
  local drops = lootHistory({ { encounter = GARR, drops = { wonBindings() } } })
  read(h, drops, 100)
  read(h, drops, 101)
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings() } } }), 102)
  H.eq(keys(h), { "672:1:18563" })
end)

H.test("two copies of one item are two Drops, each stored once it is finished", function()
  local h = History.Open({})
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings(), runningBindings() } } }), 100)
  H.eq(keys(h), { "672:1:18563" })
  local second = wonBindings()
  second.winner = roller("Ann", "MAGE", S.Greed, 99, true)
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings(), second } } }), 110)
  H.eq(keys(h), { "672:1:18563", "672:1:18563#2" })
  H.eq(h:Drops()[2].winner.name, "Ann")
end)

H.test("after a reload the loot history read again adds exactly the Drop that finished during it", function()
  local db = {}
  local h = History.Open(db)
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings(1), runningBindings(2) } } }), 100)
  -- /reload: NeedyGreedyDB comes back as saved; the second Drop ended meanwhile.
  h = History.Open(db)
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings(1), wonBindings(2) } } }), 130)
  H.eq(keys(h), { "672:1:18563", "672:2:18563" })
  H.eq(h:Drops()[2].time, 130)
end)

local LUCIFRON = { encounterID = 663, encounterName = "Lucifron" }
local function wonBindingsIn(encounter, listID) return { encounter = encounter, drops = { wonBindings(listID) } } end

-- Clients that give the encounter's start time: a boss kill has a lasting name.
local GARR_MONDAY = { encounterID = 672, encounterName = "Garr", startTime = 1764964380 }
local GARR_TUESDAY = { encounterID = 672, encounterName = "Garr", startTime = 1765050780 }
local LUCIFRON_MONDAY = { encounterID = 663, encounterName = "Lucifron", startTime = 1764963000 }

H.test("a stored Drop knows its boss kill: the encounter's ID and start time", function()
  local h = History.Open({})
  read(h, lootHistory({ wonBindingsIn(GARR_MONDAY) }))
  H.eq({ h:Drops()[1].encounterID, h:Drops()[1].encounterStart }, { 672, 1764964380 })
end)

H.test("with the encounter's start time a later kill with the same key is a new Drop, whatever came between", function()
  local h = History.Open({})
  read(h, lootHistory({ wonBindingsIn(GARR_MONDAY) }), 100)
  read(h, {}, 200) -- e.g. the loot history emptied on leaving the group
  read(h, lootHistory({ wonBindingsIn(GARR_TUESDAY) }), 300)
  H.eq(keys(h), { "672:1:18563", "672:1:18563" })
end)

H.test("with the encounter's start time a Drop missing from one read (a partial loot history) is not stored again", function()
  local h = History.Open({})
  read(h, lootHistory({ wonBindingsIn(LUCIFRON_MONDAY, 2), wonBindingsIn(GARR_MONDAY) }), 100)
  read(h, lootHistory({ wonBindingsIn(GARR_MONDAY) }), 110)
  read(h, lootHistory({ wonBindingsIn(LUCIFRON_MONDAY, 2), wonBindingsIn(GARR_MONDAY) }), 120)
  H.eq(keys(h), { "663:2:18563", "672:1:18563" })
end)

H.test("with the encounter's start time a fresh login before the loot history arrives stores nothing twice", function()
  -- e.g. a disconnect: the game sends the loot history again a moment after login.
  local db = {}
  read(History.Open(db), lootHistory({ wonBindingsIn(GARR_MONDAY) }), 100)
  local h = History.Open(db)
  h:FreshLogin({})
  read(h, lootHistory({ wonBindingsIn(GARR_MONDAY) }), 200)
  H.eq(keys(h), { "672:1:18563" })
end)

H.test("two Drops the same read names alike (the game hides their encounters) are two Drops, each stored once", function()
  local h = History.Open({})
  local function both()
    return lootHistory({ wonBindingsIn({ encounterID = SECRET }), wonBindingsIn({ encounterID = SECRET }) })
  end
  read(h, both(), 100)
  read(h, both(), 110)
  H.eq(keys(h), { "?:1:18563", "?:1:18563" })
end)

-- Clients without the encounter's start time: the key alone, forgotten when
-- the loot history shows the Drop is gone.
H.test("a later kill with the same key is a new Drop once the loot history no longer reports the old one", function()
  -- The encounterID may be the boss's (the same every week) and the loot list
  -- entry starts at 1 again: only the game still reporting a Drop makes it the same.
  local h = History.Open({})
  read(h, lootHistory({ wonBindingsIn(GARR) }), 100)
  read(h, lootHistory({ wonBindingsIn(LUCIFRON, 2) }), 200) -- the game's loot history started over
  read(h, lootHistory({ wonBindingsIn(LUCIFRON, 2), wonBindingsIn(GARR) }), 300)
  H.eq(keys(h), { "672:1:18563", "663:2:18563", "672:1:18563" })
end)

H.test("an empty loot history (not loaded yet right after a reload) forgets nothing", function()
  local db = {}
  read(History.Open(db), lootHistory({ wonBindingsIn(GARR) }), 100)
  local h = History.Open(db)
  read(h, {}, 110)
  read(h, lootHistory({ wonBindingsIn(GARR) }), 120)
  H.eq(keys(h), { "672:1:18563" })
end)

H.test("after a fresh login with an empty loot history (the game started it over) the same key is a new Drop", function()
  -- e.g. the next week the same boss drops the same item first, before the
  -- loot history reports anything else that would show the old Drop is gone.
  local db = {}
  read(History.Open(db), lootHistory({ wonBindingsIn(GARR) }), 100)
  local h = History.Open(db)
  h:FreshLogin({})
  read(h, {}, 900000)
  read(h, lootHistory({ wonBindingsIn(GARR) }), 900100)
  H.eq(keys(h), { "672:1:18563", "672:1:18563" })
end)

H.test("after a fresh login with the loot history still there (the game kept it) its Drops are not stored again", function()
  local db = {}
  read(History.Open(db), lootHistory({ wonBindingsIn(GARR) }), 100)
  local h = History.Open(db)
  local drops = lootHistory({ wonBindingsIn(GARR) })
  h:FreshLogin(drops)
  read(h, drops, 200)
  H.eq(keys(h), { "672:1:18563" })
end)

H.test("a pause without any loot event does not make a Drop new again", function()
  local h = History.Open({})
  read(h, lootHistory({ wonBindingsIn(GARR) }), 100)
  read(h, lootHistory({ wonBindingsIn(GARR) }), 100 + 3 * 3600)
  H.eq(keys(h), { "672:1:18563" })
end)

H.test("values the game hides are not stored", function()
  local h = History.Open({})
  read(h, lootHistory({ { encounter = GARR, drops = { { lootListID = 1, itemHyperlink = SECRET, allPassed = false,
    winner = roller(SECRET, "MAGE", S.Greed, SECRET, true),
    rollInfos = { roller(SECRET, "MAGE", S.Greed, SECRET, true), roller("Cid", SECRET, SECRET, 5) } } } } }))
  local d = h:Drops()[1]
  H.eq({ d.key, d.itemLink, d.itemID }, { "672:1:?" })
  H.eq(d.players, { { class = "MAGE", pick = "Greed", isWinner = true }, { name = "Cid", roll = 5 } })
  H.eq(d.winner, { class = "MAGE" })
end)

H.test("Clear empties the History; Drops the loot history still reports do not come back, new ones are stored", function()
  local db = {}
  local h = History.Open(db)
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings(1), runningBindings(2) } } }), 100)
  h:Clear()
  H.eq(h:Drops(), {})
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings(1), wonBindings(2) } } }), 110)
  H.eq(keys(h), { "672:2:18563" })
  H.eq(History.Open(db):Drops(), h:Drops(), "cleared for good (after a reload too)")
end)

H.test("a Drop read elsewhere takes the zone of a stored Drop of the same boss kill; without one, where it is read", function()
  local db = {}
  read(History.Open(db), lootHistory({ { encounter = GARR, drops = { wonBindings(1), runningBindings(2) } } },
    "Molten Core"), 100)
  -- /reload, and the player is in Orgrimmar now (e.g. hearthed while the Drop ran).
  local h = History.Open(db)
  read(h, lootHistory({ { encounter = GARR, drops = { wonBindings(1), wonBindings(2) } }, wonBindingsIn(LUCIFRON, 3) },
    "Orgrimmar"), 130)
  local zones = {}
  for _, d in ipairs(h:Drops()) do zones[#zones + 1] = d.key .. " " .. d.zone end
  H.eq(zones, { "672:1:18563 Molten Core", "672:2:18563 Molten Core", "663:3:18563 Orgrimmar" })
end)
