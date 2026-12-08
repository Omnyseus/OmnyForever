-- Stats: the numbers about players' Picks, Rolls and Wins, worked out from
-- the History's stored Drops (format version 1, oldest first).
local H = require("harness")
local ns = H.loadCore()
local Stats = ns.Stats

-- A stored Drop with its players { name, class, pick, roll, isWinner }.
local function drop(players, fields)
  local d = { key = "k", character = "Omny-DieAldor", players = players }
  for k, v in pairs(fields or {}) do d[k] = v end
  return d
end
local function p(name, pick, roll, isWinner, class)
  return { name = name, class = class or "MAGE", pick = pick, roll = roll, isWinner = isWinner or nil }
end

-- The stats of one player, by name.
local function of(drops, name)
  for _, s in ipairs(Stats.Players(drops)) do if s.name == name then return s end end
end

io.write("Stats\n")

H.test("a player's Drops are the Drops they picked Need, Greed or Pass on; Waiting and hidden Picks do not count", function()
  local drops = {
    drop({ p("Ann", "Need", 50, true), p("Bob", "Greed", 20) }),
    drop({ p("Ann", "Pass"), p("Bob", "Waiting") }),
    drop({ p("Ann", nil), p("Bob", "Pass") }), -- Ann's Pick hidden
  }
  H.eq({ of(drops, "Ann").drops, of(drops, "Bob").drops }, { 2, 2 })
end)

H.test("a player's Wins are the Drops they became the Winner of, whatever their Pick", function()
  local drops = {
    drop({ p("Ann", "Need", 50, true), p("Bob", "Greed", 20) }),
    drop({ p("Ann", "Pass"), p("Bob", "Greed", 3, true) }),
    drop({ p("Ann", "Greed", 90, true), p("Bob", "Pass") }),
  }
  H.eq({ of(drops, "Ann").wins, of(drops, "Bob").wins }, { 2, 1 })
end)

H.test("Need, Greed and Pass Rate are the share of those Picks among a player's Drops", function()
  local drops = {
    drop({ p("Ann", "Need", 50) }), drop({ p("Ann", "Need", 40) }), drop({ p("Ann", "Greed", 7) }),
    drop({ p("Ann", "Pass") }), drop({ p("Ann", "Waiting") }),
  }
  local ann = of(drops, "Ann")
  H.eq({ ann.needRate, ann.greedRate, ann.passRate }, { 0.5, 0.25, 0.25 })
end)

H.test("a player without Drops (only Waiting or hidden Picks) has no Rates", function()
  local bob = of({ drop({ p("Bob", "Waiting") }), drop({ p("Bob", nil) }) }, "Bob")
  H.eq({ bob.drops, bob.needRate, bob.greedRate, bob.passRate }, { 0 })
end)

H.test("Need Win Rate is a player's Wins after a Need Pick out of all their Need Picks", function()
  local drops = {
    drop({ p("Ann", "Need", 90, true) }), drop({ p("Ann", "Need", 10) }), drop({ p("Ann", "Need", 20) }),
    drop({ p("Ann", "Need", 95, true) }), drop({ p("Ann", "Greed", 80, true) }), -- a Greed Win does not count
  }
  local ann = of(drops, "Ann")
  H.eq({ ann.needWins, ann.needWinRate }, { 2, 0.5 })
  H.eq(of({ drop({ p("Bob", "Greed", 9, true) }) }, "Bob").needWinRate, nil, "no Need Picks: no Need Win Rate")
end)

H.test("Average Roll is the mean of the Rolls a player actually made, Need or Greed", function()
  local drops = {
    drop({ p("Ann", "Need", 90) }), drop({ p("Ann", "Greed", 15) }), drop({ p("Ann", "Greed") }), -- a Greed without a Roll
    drop({ p("Ann", "Pass") }),
  }
  local ann = of(drops, "Ann")
  H.eq({ ann.rolls, ann.averageRoll }, { 2, 52.5 })
end)

H.test("a player who never rolled has no Average Roll", function()
  H.eq(of({ drop({ p("Ann", "Pass") }), drop({ p("Ann", "Greed") }) }, "Ann").averageRoll, nil)
end)

H.test("Dry Streak: Need Picks in a row without a Win; Greed and Pass do not break it, a Win ends it", function()
  local drops = {
    drop({ p("Ann", "Need", 10) }), drop({ p("Ann", "Need", 20) }), drop({ p("Ann", "Pass") }),
    drop({ p("Ann", "Need", 30) }), drop({ p("Ann", "Greed", 40) }), -- 3 Needs without a Win
    drop({ p("Ann", "Greed", 99, true) }), -- a Win (even after Greed) ends it
    drop({ p("Ann", "Need", 5) }), drop({ p("Ann", "Need", 6) }), -- 2 so far
  }
  local ann = of(drops, "Ann")
  H.eq({ ann.dryStreak, ann.longestDryStreak }, { 2, 3 })
end)

H.test("a Need Win ends the Dry Streak: it is 0 right after it", function()
  local ann = of({ drop({ p("Ann", "Need", 10) }), drop({ p("Ann", "Need", 90, true) }) }, "Ann")
  H.eq({ ann.dryStreak, ann.longestDryStreak }, { 0, 1 })
end)

H.test("the Dry Streak follows the time the Drops were stored at, not the list order", function()
  local drops = {
    drop({ p("Ann", "Need", 10) }, { time = 300 }),
    drop({ p("Ann", "Need", 90, true) }, { time = 100 }),
    drop({ p("Ann", "Need", 20) }, { time = 200 }),
  }
  H.eq(of(drops, "Ann").dryStreak, 2)
end)

H.test("You are the player named like the logged-in character (\"Name-Realm\"), matched by the name part", function()
  local players = Stats.Players({
    drop({ p("Omny Bonk", "Need", 50, true), p("Omny", "Greed", 20), p("Ann", "Pass") }),
  })
  H.eq(Stats.You(players, "Omny Bonk-DieAldor").name, "Omny Bonk")
  H.eq(Stats.You(players, "Omny-DieAldor").name, "Omny")
  H.eq(Stats.You(players, "Omny"), players[2], "a character without a realm")
  H.eq(Stats.You(players, "Cid-DieAldor"), nil, "a character without Drops")
  H.eq(Stats.You(players, nil), nil, "no character name")
end)

H.test("the same name is the same player, with or without a realm (\"Omny-DieAldor\" is \"Omny\")", function()
  local players = Stats.Players({ drop({ p("Omny-DieAldor", "Need", 50, true) }), drop({ p("Omny", "Greed", 20) }) })
  H.eq({ #players, players[1].name, players[1].drops, players[1].wins }, { 1, "Omny", 2, 1 })
  H.eq(Stats.You(players, "Omny-DieAldor"), players[1])
end)

H.test("Stats.NamePart: a name without its realm", function()
  H.eq({ Stats.NamePart("Omny Bonk-DieAldor"), Stats.NamePart("Ann"), Stats.NamePart(nil) }, { "Omny Bonk", "Ann" })
end)

H.test("a player whose name the game hid is in no one's Stats", function()
  H.eq(#Stats.Players({ drop({ p(nil, "Need", 50, true), p("Ann", "Pass") }) }), 1)
end)

H.test("a Rate reads as a whole percent, an Average Roll with one decimal; none reads as \"–\"", function()
  H.eq({ Stats.PercentText(0.5), Stats.PercentText(2 / 3), Stats.PercentText(0), Stats.PercentText(nil) },
    { "50%", "67%", "0%", "–" })
  H.eq({ Stats.RollText(52.5), Stats.RollText(48), Stats.RollText(100 / 3), Stats.RollText(nil) },
    { "52.5", "48.0", "33.3", "–" })
end)

-- The player table ------------------------------------------------------------------

-- A player of the table with only what sorting reads.
local function row(name, fields)
  local s = { name = name, drops = 0, wins = 0 }
  for k, v in pairs(fields or {}) do s[k] = v end
  return s
end
local function names(list)
  local out = {}
  for i, s in ipairs(list) do out[i] = s.name end
  return out
end

H.test("the table is sorted by Wins by default, most first; ties by name", function()
  local players = { row("Cid", { wins = 1 }), row("Bob", { wins = 3 }), row("Ann", { wins = 1 }), row("Dee") }
  H.eq(names(Stats.Sort(players, Stats.DEFAULT_SORT)), { "Bob", "Ann", "Cid", "Dee" })
  H.eq(names(players), { "Cid", "Bob", "Ann", "Dee" }, "the list given stays as it was")
end)

H.test("the table sorts by any column either way; a player without a value (\"–\") stays last both ways", function()
  local players = { row("Cid", { averageRoll = 40 }), row("Ann"), row("Bob", { averageRoll = 70 }), row("Dee", { averageRoll = 40 }) }
  H.eq(names(Stats.Sort(players, { column = "averageRoll", descending = true })), { "Bob", "Cid", "Dee", "Ann" })
  H.eq(names(Stats.Sort(players, { column = "averageRoll", descending = false })), { "Cid", "Dee", "Bob", "Ann" })
  H.eq(names(Stats.Sort(players, { column = "name", descending = true })), { "Dee", "Cid", "Bob", "Ann" })
end)

H.test("a click on a column header sorts by it (numbers most first, the Player A to Z); a second click reverses", function()
  local sort = Stats.SortBy(Stats.DEFAULT_SORT, "needRate")
  H.eq(sort, { column = "needRate", descending = true })
  H.eq(Stats.SortBy(sort, "needRate"), { column = "needRate", descending = false })
  H.eq(Stats.SortBy(Stats.SortBy(sort, "needRate"), "needRate"), { column = "needRate", descending = true })
  H.eq(Stats.SortBy(sort, "name"), { column = "name", descending = false })
  H.eq(Stats.SortBy(Stats.DEFAULT_SORT, "wins"), { column = "wins", descending = false })
end)

H.test("a player with fewer than 5 Drops is a small sample (their percentages shown grey)", function()
  H.eq({ Stats.IsSmallSample(row("Ann", { drops = 4 })), Stats.IsSmallSample(row("Bob", { drops = 5 })),
    Stats.IsSmallSample(row("Cid")) }, { true, false, true })
end)

-- Pinned Players in the table -----------------------------------------------------------

H.test("Pinned Players stand on top, the sort applies within the pinned block and within the rest", function()
  local players = { row("Ann", { wins = 5 }), row("Bob", { wins = 1 }), row("Cid", { wins = 3 }), row("Dee", { wins = 4 }) }
  local pinned = { Bob = true, Cid = true }
  local function isPinned(s) return pinned[s.name] == true end
  local rows, pinnedCount = Stats.Table(players, Stats.DEFAULT_SORT, isPinned, false)
  H.eq({ names(rows), pinnedCount }, { { "Cid", "Bob", "Ann", "Dee" }, 2 })
  rows = Stats.Table(players, { column = "wins", descending = false }, isPinned, false)
  H.eq(names(rows), { "Bob", "Cid", "Dee", "Ann" })
end)

H.test("\"Pinned only\" leaves out everybody who is not pinned", function()
  local players = { row("Ann", { wins = 5 }), row("Bob", { wins = 1 }), row("Cid", { wins = 3 }) }
  local rows, pinnedCount = Stats.Table(players, Stats.DEFAULT_SORT, function(s) return s.name ~= "Ann" end, true)
  H.eq({ names(rows), pinnedCount }, { { "Cid", "Bob" }, 2 })
end)
