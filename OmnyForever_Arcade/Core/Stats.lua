-- Arcade: the Stats of finished Duels against real players (per account, in
-- OmnyArcadeDB.stats). Practice and called-off Duels are not recorded. Pure.
local _, ns = ...

local Rules = ns.Rules

local Stats = {}
Stats.__index = Stats
ns.Stats = Stats

Stats.RECENT = 20 -- Duels kept in Recent

local function record() return { w = 0, l = 0, d = 0 } end

-- The Stats kept in db (db.stats is created or repaired).
function Stats.Open(db)
  local s = type(db.stats) == "table" and db.stats or {}
  s.w, s.l, s.d = tonumber(s.w) or 0, tonumber(s.l) or 0, tonumber(s.d) or 0
  if type(s.byClass) ~= "table" then s.byClass = {} end
  if type(s.byOpponent) ~= "table" then s.byOpponent = {} end
  if type(s.recent) ~= "table" then s.recent = {} end
  db.stats = s
  return setmetatable({ data = s }, Stats)
end

local KEY = { win = "w", loss = "l", draw = "d" }

-- Adds a finished Duel: { result = "win"/"loss"/"draw", opponent, myClass,
-- theirClass, rounds, time }. Any other result is ignored.
function Stats:Record(duel)
  local key = KEY[duel.result]
  if not key then return false end
  local s = self.data
  s[key] = s[key] + 1
  if duel.myClass then
    s.byClass[duel.myClass] = s.byClass[duel.myClass] or record()
    s.byClass[duel.myClass][key] = s.byClass[duel.myClass][key] + 1
  end
  if duel.opponent then
    local o = s.byOpponent[duel.opponent] or record()
    o[key], o.last = o[key] + 1, duel.time
    s.byOpponent[duel.opponent] = o
  end
  table.insert(s.recent, 1, { result = duel.result, opponent = duel.opponent, myClass = duel.myClass,
    theirClass = duel.theirClass, rounds = duel.rounds, time = duel.time })
  while #s.recent > Stats.RECENT do table.remove(s.recent) end
  return true
end

function Stats:Totals()
  local s = self.data
  return { w = s.w, l = s.l, d = s.d, games = s.w + s.l + s.d }
end

-- The winning streak ("W3") or losing streak ("L2") of the most recent
-- Duels, nil when there are none (a draw ends a streak: "D1").
function Stats:Streak()
  local recent = self.data.recent
  if #recent == 0 then return nil end
  local first, n = recent[1].result, 0
  for _, r in ipairs(recent) do
    if r.result ~= first then break end
    n = n + 1
  end
  return (KEY[first] or "?"):upper() .. n
end

-- Every class of the rules in their order: { class, w, l, d, games }.
function Stats:Classes()
  local list = {}
  for _, class in ipairs(Rules.CLASS_ORDER) do
    local r = self.data.byClass[class] or record()
    list[#list + 1] = { class = class, w = r.w, l = r.l, d = r.d, games = r.w + r.l + r.d }
  end
  return list
end

-- The opponents, most Duels first (then by name): { name, w, l, d, games, last }.
function Stats:Opponents()
  local list = {}
  for name, r in pairs(self.data.byOpponent) do
    list[#list + 1] = { name = name, w = r.w, l = r.l, d = r.d, games = r.w + r.l + r.d, last = r.last }
  end
  table.sort(list, function(a, b)
    if a.games ~= b.games then return a.games > b.games end
    return a.name < b.name
  end)
  return list
end

-- The last Duels, newest first.
function Stats:Recent() return self.data.recent end
