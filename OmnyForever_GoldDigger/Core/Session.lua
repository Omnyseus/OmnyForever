-- GoldDigger: one Session (pure). A plain table, kept in GoldDiggerDB as it
-- is: its state ("running", "paused", "stopped"), its character and zone,
-- the money looted (copper) and the items looted. Its running time, Haul and
-- Rate are computed from it. Every time is seconds since 1970 (the wall clock), so that a
-- Session survives a reload and a logout.
local _, ns = ...

local ItemValue = ns.ItemValue

local Session = {}
ns.Session = Session

-- A running Session started at `now` by info.character in info.zone.
function Session.Start(now, info)
  return {
    state = "running", character = info and info.character, zone = info and info.zone,
    startedAt = now,
    banked = 0, -- running time before the current stretch
    resumedAt = now, -- start of the current stretch (while running)
    money = 0,
    -- The looted items, one entry per item ID and price source, in the order
    -- first looted: { id, link, count, value (copper), source ("vendor" or "auction") }.
    -- An entry without value and source waits for the item's prices.
    items = {},
    -- The lines of the last Loot Burst, in the order first looted
    -- (Session.Recent), and when its last Haul event came (recentAt).
    recent = {},
  }
end

-- Seconds the Session ran until `now`, paused time left out. While the
-- character is away (Session.Leave) the clock stands at the leaving.
function Session.RunningTime(s, now)
  if s.state ~= "running" then return s.banked end
  return s.banked + math.max(0, (s.leftAt or now) - s.resumedAt)
end

-- Ends the current stretch at `now` and moves to `state`.
local function halt(s, now, state)
  s.banked = Session.RunningTime(s, now)
  s.state, s.resumedAt, s.leftAt = state, nil, nil
end

-- Each of these returns whether it changed the Session.

function Session.Pause(s, now)
  if s.state ~= "running" then return false end
  halt(s, now, "paused")
  return true
end

function Session.Resume(s, now)
  if s.state ~= "paused" then return false end
  s.state, s.resumedAt = "running", now
  return true
end

-- A saved Session does not keep its Loot Burst: only the window of a
-- current one shows it.
function Session.Stop(s, now)
  if s.state == "stopped" then return false end
  halt(s, now, "stopped")
  s.stoppedAt, s.recent, s.recentAt = now, nil, nil
  return true
end

-- How many lines of the Loot Burst the Session window shows (the rest are
-- summed up in one "+N more" line), and the most seconds between two Haul
-- events of one Loot Burst.
Session.RECENT = 3
Session.BURST_GAP = 5

-- The line of the Loot Burst `event` merges into: the money line for money,
-- the line of the same item for an item; nil when there is none.
local function lineOf(s, event)
  for _, line in ipairs(s.recent) do
    if (event.money and line.money) or (event.id and line.id == event.id) then return line end
  end
end

-- Notes a Haul event at `now`: it joins the current Loot Burst when it came
-- at most Session.BURST_GAP seconds after the last one, otherwise it starts
-- a new one. Money merges into one line, the same item into one line (its
-- count and value summed; no value while any part of it has none).
local function remember(s, event, now)
  local joins = type(now) == "number" and type(s.recentAt) == "number" and now - s.recentAt <= Session.BURST_GAP
    and now >= s.recentAt and type(s.recent) == "table"
  if not joins then s.recent = {} end
  s.recentAt = type(now) == "number" and now or nil
  local line = lineOf(s, event)
  if not line then
    s.recent[#s.recent + 1] = event
  elseif event.money then
    line.money = line.money + event.money
  else
    line.count = line.count + event.count
    line.value = line.value and event.value and line.value + event.value or nil
  end
end

-- Looted money (copper) counts while the Session runs; `now` (seconds since
-- 1970) places it in a Loot Burst.
function Session.AddMoney(s, copper, now)
  if s.state ~= "running" or type(copper) ~= "number" or copper <= 0 then return false end
  s.money = s.money + copper
  remember(s, { money = copper }, now)
  return true
end

-- The entry of item `id` valued at price source `source` (nil: the one
-- waiting for its prices), nil when there is none.
local function entry(s, id, source)
  for _, e in ipairs(s.items) do
    if e.id == id and e.source == source then return e end
  end
end

-- Adds `count` of an item, worth `value` at price source `source` (both nil:
-- its prices are not known yet), to its entry or as a new one.
local function hold(s, id, link, count, value, source)
  local e = entry(s, id, source)
  if not e then
    s.items[#s.items + 1] = { id = id, link = link, count = count, value = value, source = source }
    return
  end
  e.count = e.count + count
  if value then e.value = e.value + value end
end

-- A looted item ({ id, link, count }) counts while the Session runs, with
-- the Item Value its `prices` give (Core/ItemValue.lua), fixed here. `prices`
-- nil: the client does not know the item yet; it is held without a value
-- until Session.Value gives one. `now` places it in a Loot Burst.
function Session.AddItem(s, item, prices, now)
  if s.state ~= "running" or type(item) ~= "table" or type(item.id) ~= "number"
    or type(item.count) ~= "number" or item.count <= 0 then return false end
  local value, source
  if prices then value, source = ItemValue.Of(prices, item.count) end
  hold(s, item.id, item.link, item.count, value, source)
  remember(s, { id = item.id, link = item.link, count = item.count, value = value }, now)
  return true
end

-- The prices of item `id` are known now: what the Session holds of it
-- without a value gets its Item Value, whatever the Session's state (the
-- item was looted while it ran). Returns whether anything waited for it.
function Session.Value(s, id, prices)
  local waiting = prices and entry(s, id, nil)
  if not waiting then return false end
  -- Its line of the Loot Burst too, with the Item Value of the line's count.
  for _, line in ipairs(type(s.recent) == "table" and s.recent or {}) do
    if line.id == id and line.value == nil then line.value = ItemValue.Of(prices, line.count) end
  end
  local value, source = ItemValue.Of(prices, waiting.count)
  local valued = entry(s, id, source)
  if not valued then
    waiting.value, waiting.source = value, source -- in place: the list keeps the order first looted
    return true
  end
  valued.count, valued.value = valued.count + waiting.count, valued.value + value
  for i, e in ipairs(s.items) do
    if e == waiting then table.remove(s.items, i); break end
  end
  return true
end

-- The IDs of the items held without a value, as { [id] = true }.
function Session.Pending(s)
  local ids = {}
  for _, e in ipairs(s.items) do
    if e.source == nil then ids[e.id] = true end
  end
  return ids
end

-- The Item Value of every looted item together, in copper.
function Session.ItemsValue(s)
  local total = 0
  for _, e in ipairs(s.items) do total = total + (e.value or 0) end
  return total
end

-- How many items were looted, all of them together (a stack of 3 counts 3),
-- those still waiting for their prices too: the tab's "Items".
function Session.ItemCount(s)
  local total = 0
  for _, e in ipairs(s.items) do total = total + e.count end
  return total
end

-- The Haul in copper: the looted money plus the Item Value of every looted item.
function Session.Haul(s)
  return s.money + Session.ItemsValue(s)
end

-- The Rate: the Haul per hour of running time, in copper; 0 before any time has passed.
function Session.Rate(s, now)
  local seconds = Session.RunningTime(s, now)
  if seconds <= 0 then return 0 end
  return Session.Haul(s) * 3600 / seconds
end

-- The character leaves the world at `now` (a reload or a logout; which of
-- the two only shows when it comes back).
function Session.Leave(s, now)
  if s.state == "running" then s.leftAt = now end
end

-- The character is back. After a logout a running Session is paused as of
-- the leaving; after a reload it goes on, the reload counted. A running
-- Session that never saw the leaving (the client crashed) is paused with
-- what it had when it last resumed.
function Session.Return(s, afterLogout)
  if s.state ~= "running" then return end
  if afterLogout then
    halt(s, s.leftAt or s.resumedAt, "paused")
  else
    s.leftAt = nil
  end
end

-- What a line of the Loot Burst is worth: its money or its value; nil
-- while the item is not valued.
local function worth(line)
  return line.money or line.value
end

-- The lines of the last Loot Burst, the most valuable first: copies, the
-- burst's money as { money (copper) }, each item as { id, link, count,
-- value (its Item Value; nil while any of it is not valued) }. Lines of
-- equal worth keep the order first looted; lines without a value come last.
function Session.Recent(s)
  local rows, order = {}, {}
  for i, line in ipairs(type(s.recent) == "table" and s.recent or {}) do
    local row = {}
    for k, v in pairs(line) do row[k] = v end
    rows[i], order[row] = row, i
  end
  table.sort(rows, function(a, b)
    local wa, wb = worth(a) or -1, worth(b) or -1
    if wa ~= wb then return wa > wb end
    return order[a] < order[b]
  end)
  return rows
end

-- The Session window's ticker: the first Session.RECENT lines of
-- Session.Recent, and `more` = { lines, value (copper; the valued ones),
-- unvalued (some line has no value) } for the rest, nil when there is none.
function Session.Ticker(s)
  local rows, shown, more = Session.Recent(s), {}, nil
  for i, row in ipairs(rows) do
    if i <= Session.RECENT then
      shown[i] = row
    else
      more = more or { lines = 0, value = 0, unvalued = false }
      more.lines = more.lines + 1
      if worth(row) then more.value = more.value + worth(row) else more.unvalued = true end
    end
  end
  return shown, more
end

-- The Haul in its parts, in copper: { money, vendor (the Item Value of the
-- items valued at their vendor price), auction (of those valued at their
-- auction house price) }. An item waiting for its prices is in neither.
function Session.Split(s)
  local split = { money = s.money, vendor = 0, auction = 0 }
  for _, e in ipairs(s.items) do
    if e.source == "vendor" or e.source == "auction" then split[e.source] = split[e.source] + e.value end
  end
  return split
end

-- The looted items as rows for a list, the most valuable first: copies of
-- the entries ({ id, link, count, value, source }). Rows of equal value keep
-- the order first looted; an item waiting for its prices (no value) comes last.
function Session.ItemRows(s)
  local rows, order = {}, {}
  for i, e in ipairs(s.items) do
    local row = { id = e.id, link = e.link, count = e.count, value = e.value, source = e.source }
    rows[i], order[row] = row, i
  end
  table.sort(rows, function(a, b)
    local va, vb = a.value or -1, b.value or -1
    if va ~= vb then return va > vb end
    return order[a] < order[b]
  end)
  return rows
end
