-- NeedyGreedy: the Stats. Pure Lua, no WoW API: numbers about players'
-- Picks, Rolls and Wins, always worked out from the History's stored Drops
-- (format version 1), never stored themselves.
local _, ns = ...

local Stats = {}
ns.Stats = Stats

-- part / whole, nil without a whole.
local function share(part, whole)
  if whole > 0 then return part / whole end
end

-- The stored Drops in the order of their time, the list order where it ties
-- (a Drop without a time takes the one before it).
local function inTimeOrder(drops)
  local order, last = {}, 0
  for i, d in ipairs(drops) do
    last = type(d.time) == "number" and d.time or last
    order[i] = { d = d, i = i, t = last }
  end
  table.sort(order, function(a, b)
    if a.t ~= b.t then return a.t < b.t end
    return a.i < b.i
  end)
  for i, o in ipairs(order) do order[i] = o.d end
  return order
end

-- A player's or character's name without its realm ("Omny Bonk-DieAldor" ->
-- "Omny Bonk"); nil for anything but a name.
function Stats.NamePart(name)
  return type(name) == "string" and name:match("^[^-]+") or nil
end

-- Every player of the stored Drops (oldest first, as History's Drops), one
-- per name (the name part: the same name with or without a realm is the same
-- player), each { name, class, drops, wins, picks = { Need, Greed, Pass }, needRate,
-- greedRate, passRate, needWins, needWinRate } (no Rates without Drops, no
-- Need Win Rate without a Need Pick), rolls (how many) and averageRoll (their
-- mean, none without a Roll), dryStreak (the Dry Streak now) and
-- longestDryStreak, counted in the order of the Drops' time.
function Stats.Players(drops)
  local list, byName = {}, {}
  for _, d in ipairs(inTimeOrder(drops)) do
    for _, sp in ipairs(d.players or {}) do
      local name = Stats.NamePart(sp.name)
      if name then
        local s = byName[name]
        if not s then
          s = { name = name, drops = 0, wins = 0, needWins = 0, rolls = 0, rollSum = 0, dryStreak = 0, longestDryStreak = 0,
            picks = { Need = 0, Greed = 0, Pass = 0 } }
          byName[name] = s
          list[#list + 1] = s
        end
        s.class = sp.class or s.class
        if s.picks[sp.pick] then -- Need, Greed or Pass: Waiting and hidden Picks do not count
          s.drops = s.drops + 1
          s.picks[sp.pick] = s.picks[sp.pick] + 1
        end
        if sp.pick == "Need" and not sp.isWinner then
          s.dryStreak = s.dryStreak + 1
          s.longestDryStreak = math.max(s.longestDryStreak, s.dryStreak)
        end
        if type(sp.roll) == "number" then
          s.rolls, s.rollSum = s.rolls + 1, s.rollSum + sp.roll
        end
        if sp.isWinner then
          s.dryStreak = 0
          s.wins = s.wins + 1
          if sp.pick == "Need" then s.needWins = s.needWins + 1 end
        end
      end
    end
  end
  for _, s in ipairs(list) do
    s.needRate, s.greedRate, s.passRate =
      share(s.picks.Need, s.drops), share(s.picks.Greed, s.drops), share(s.picks.Pass, s.drops)
    s.needWinRate = share(s.needWins, s.picks.Need)
    s.averageRoll = share(s.rollSum, s.rolls)
  end
  return list
end

-- You: the player of Stats.Players' list named like the logged-in character
-- ("Name-Realm", as the History keeps it), matched by the name part; nil when
-- that character has no Drops yet.
function Stats.You(players, character)
  local name = Stats.NamePart(character)
  if not name then return nil end
  for _, s in ipairs(players) do
    if s.name == name then return s end
  end
end

-- What a missing number reads as (a player without Drops or without a Roll).
Stats.NONE = "–"

-- A Rate (0 to 1) as "67%", Stats.NONE without one.
function Stats.PercentText(rate)
  if type(rate) ~= "number" then return Stats.NONE end
  return string.format("%d%%", math.floor(rate * 100 + 0.5))
end

-- An Average Roll as "52.5", Stats.NONE without one.
function Stats.RollText(average)
  if type(average) ~= "number" then return Stats.NONE end
  return string.format("%.1f", average)
end

-- The player table ------------------------------------------------------------------

-- How the table is sorted until the player clicks a column header: most Wins first.
Stats.DEFAULT_SORT = { column = "wins", descending = true }

-- A copy of players sorted by sort { column (a field of Stats.Players'), descending };
-- a player without a value there last either way, ties by name.
function Stats.Sort(players, sort)
  local list = {}
  for i, s in ipairs(players) do list[i] = s end
  local column, descending = sort.column, sort.descending
  table.sort(list, function(a, b)
    local x, y = a[column], b[column]
    if x ~= y then
      if x == nil or y == nil then return y == nil end -- no value: last both ways
      if descending then return x > y end
      return x < y
    end
    return a.name < b.name
  end)
  return list
end

-- The sort after a click on column's header, from sort: that column the other
-- way round when it is sorted by it already, else that column in its own
-- direction (the Player A to Z, numbers most first).
function Stats.SortBy(sort, column)
  if sort.column == column then return { column = column, descending = not sort.descending } end
  return { column = column, descending = column ~= "name" }
end

-- Fewer Drops than this, and a player's percentages say little (the table greys them).
Stats.SMALL_SAMPLE = 5

function Stats.IsSmallSample(s)
  return s.drops < Stats.SMALL_SAMPLE
end

-- The table's rows: the Pinned Players (isPinned(player) true) on top, then
-- the rest, each block sorted by sort; pinnedOnly leaves the rest out.
-- Returns the rows and how many of them, from the top, are pinned.
function Stats.Table(players, sort, isPinned, pinnedOnly)
  local pinned, rest = {}, {}
  for _, s in ipairs(players) do
    if isPinned(s) then pinned[#pinned + 1] = s elseif not pinnedOnly then rest[#rest + 1] = s end
  end
  local rows = Stats.Sort(pinned, sort)
  for _, s in ipairs(Stats.Sort(rest, sort)) do rows[#rows + 1] = s end
  return rows, #pinned
end
