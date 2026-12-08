-- History in the Module Tab: the stored Drops grouped by boss kill (newest
-- first), each kill's header line, and a stored Drop read back for its card.
local H = require("harness")
local ns = H.loadCore()
local History = ns.History

-- A stored Drop (format version 1) with only what the grouping reads.
local function stored(key, fields)
  local d = { key = key, character = "Omny-DieAldor", zone = "Molten Core", players = {} }
  for k, v in pairs(fields or {}) do d[k] = v end
  return d
end

-- The keys of each kill's Drops, newest kill first.
local function kills(drops)
  local list = {}
  for _, kill in ipairs(History.Kills(drops)) do
    local keys = {}
    for _, d in ipairs(kill.drops) do keys[#keys + 1] = d.key end
    list[#list + 1] = keys
  end
  return list
end

io.write("History kills\n")

H.test("Drops of one boss kill (encounter and start time) are one kill, newest kill and Drop first", function()
  local drops = {
    stored("a", { encounterID = 672, encounterStart = 100, boss = "Garr", time = 1000 }),
    stored("b", { encounterID = 672, encounterStart = 100, boss = "Garr", time = 1010 }),
    stored("c", { encounterID = 663, encounterStart = 900, boss = "Lucifron", time = 2000 }),
  }
  H.eq(kills(drops), { { "c" }, { "b", "a" } })
end)


H.test("without a start time, Drops of the same boss, zone and character close in time are one kill", function()
  local w = History.KILL_WINDOW
  local drops = {
    stored("garr1", { encounterID = 672, boss = "Garr", time = 1000 }),
    stored("garr2", { encounterID = 672, boss = "Garr", time = 1000 + w }),
    stored("chest", { time = 1000 + w + 10 }), -- no boss: by zone and time
    stored("chest2", { time = 1000 + w + 20 }),
    stored("garr3", { encounterID = 672, boss = "Garr", time = 1000 + 3 * w }), -- the next kill
    stored("bwl", { zone = "Blackwing Lair", time = 1000 + 3 * w + 5 }),
    stored("bwl2", { zone = "Blackwing Lair", character = "Bonk-DieAldor", time = 1000 + 3 * w + 6 }),
  }
  H.eq(kills(drops), { { "bwl2" }, { "bwl" }, { "garr3" }, { "chest2", "chest" }, { "garr2", "garr1" } })
end)

H.test("a boss kill with a start time is one kill even when other Drops were stored between its Drops", function()
  local drops = {
    stored("a", { encounterID = 672, encounterStart = 100, boss = "Garr", time = 1000 }),
    stored("trash", { time = 1005 }),
    stored("b", { encounterID = 672, encounterStart = 100, boss = "Garr", time = 1500 }), -- caught up after a reload
  }
  H.eq(kills(drops), { { "b", "a" }, { "trash" } })
end)

H.test("Drops without a time are never grouped by time", function()
  H.eq(kills({ stored("a"), stored("b") }), { { "b" }, { "a" } })
end)

-- The date text the Module Tab gives the header (Game.DateText in the game).
local function dateText(t) return "D" .. t end

H.test("a kill's header: boss, zone, the time of its first Drop and the character", function()
  local kill = History.Kills({
    stored("a", { encounterID = 700, encounterStart = 5, boss = "Ragnaros", time = 1000, character = "Omny-Bonk" }),
    stored("b", { encounterID = 700, encounterStart = 5, boss = "Ragnaros", time = 1030, character = "Omny-Bonk" }),
  })[1]
  H.eq(History.Header(kill, dateText), "Ragnaros · Molten Core · D1000 · Omny-Bonk")
end)

H.test("a header leaves out what the History does not know (no boss, a hidden zone, no time)", function()
  H.eq(History.Header(History.Kills({ stored("a", { time = 1000 }) })[1], dateText), "Molten Core · D1000 · Omny-DieAldor")
  local hidden = stored("a", { boss = "Garr" })
  hidden.zone = nil
  H.eq(History.Header(History.Kills({ hidden })[1], dateText), "Garr · Omny-DieAldor")
  H.eq(History.Header({ drops = {} }, dateText), "?")
end)

local BINDINGS = "|cffff8000|Hitem:18563::::::::60:::::|h[Bindings of the Windseeker]|h|r"

H.test("a stored Drop reads back as a Drop for the cards: players grouped by Pick in the Board's order, the Winner", function()
  local d = stored("672:1:18563", { itemLink = BINDINGS, itemID = 18563, winner = { name = "Bonk", class = "WARRIOR" },
    players = {
      { name = "Bonk", class = "WARRIOR", pick = "Need", roll = 87, isWinner = true },
      { name = "Dee", class = "PRIEST", pick = "Need", roll = 12 },
      { name = "Ann", class = "MAGE", pick = "Greed", roll = 99 },
      { name = "Cid", class = "ROGUE", pick = "Pass" },
    } })
  H.eq(History.AsDrop(d), {
    itemLink = BINDINGS, itemID = 18563, finished = true, allPassed = false,
    winner = { name = "Bonk", class = "WARRIOR" },
    groups = {
      { pick = "Need", players = { { name = "Bonk", class = "WARRIOR", roll = 87, isWinner = true },
        { name = "Dee", class = "PRIEST", roll = 12, isWinner = false } } },
      { pick = "Greed", players = { { name = "Ann", class = "MAGE", roll = 99, isWinner = false } } },
      { pick = "Pass", players = { { name = "Cid", class = "ROGUE", isWinner = false } } },
    },
  })
end)

H.test("what the game hid reads back as \"?\": the item, a name, a Pick (grouped last), the Winner's name", function()
  local d = stored("663:?:?", { allPassed = true, winner = nil, players = {
    { class = "ROGUE" }, { name = "Ann", class = "MAGE", pick = "Pass" } } })
  local card = History.AsDrop(d)
  H.eq({ card.itemLink, card.itemID, card.allPassed, card.winner }, { "?", nil, true, nil })
  H.eq(card.groups, {
    { pick = "Pass", players = { { name = "Ann", class = "MAGE", isWinner = false } } },
    { pick = "?", players = { { name = "?", class = "ROGUE", isWinner = false } } },
  })
  H.eq(History.AsDrop(stored("x", { winner = { class = "MAGE" } })).winner, { name = "?", class = "MAGE" })
end)
