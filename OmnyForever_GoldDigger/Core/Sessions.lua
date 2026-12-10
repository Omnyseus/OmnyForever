-- GoldDigger: the Sessions of the account (pure), kept in GoldDiggerDB:
--   version   the format's version
--   current   { [character] = Session }: the one Session a character has
--             (running or paused)
--   saved     the stopped Sessions, oldest first
local _, ns = ...

local Session = ns.Session

local Sessions = {}
Sessions.__index = Sessions
ns.Sessions = Sessions

local VERSION = 1

-- Whether a stored value can be read as a Session.
local function isSession(s)
  return type(s) == "table" and type(s.state) == "string" and type(s.banked) == "number"
    and type(s.money) == "number" and (s.state ~= "running" or type(s.resumedAt) == "number")
end

-- Whether a stored value can be read as a looted item of a Session: valued
-- (value and price source) or waiting for its prices (neither).
local function isItem(e)
  return type(e) == "table" and type(e.id) == "number" and type(e.count) == "number" and e.count > 0
    and ((e.value == nil and e.source == nil) or (type(e.value) == "number" and type(e.source) == "string"))
end

-- Keeps of a stored Session's items those that are items; a Session stored
-- before items were counted gets an empty list.
local function mendItems(s)
  local items = {}
  for _, e in ipairs(type(s.items) == "table" and s.items or {}) do
    if isItem(e) then items[#items + 1] = e end
  end
  s.items = items
end

-- Whether a stored value can be read as a Haul event (Session.Recent):
-- looted money, or a looted item with or without its Item Value.
local function isEvent(e)
  if type(e) ~= "table" then return false end
  if e.id == nil then return type(e.money) == "number" and e.money > 0 end
  return type(e.id) == "number" and type(e.count) == "number" and e.count > 0
    and (e.value == nil or type(e.value) == "number")
end

-- Keeps of a current Session's Loot Burst the lines that are lines; a
-- Session stored before 0.9.0 gets an empty list, a time that is none is
-- dropped (the next Haul event then starts a new Loot Burst).
local function mendRecent(s)
  local recent = {}
  for _, e in ipairs(type(s.recent) == "table" and s.recent or {}) do
    if isEvent(e) then recent[#recent + 1] = e end
  end
  s.recent = recent
  if type(s.recentAt) ~= "number" then s.recentAt = nil end
end

-- The Sessions kept in `db` (GoldDiggerDB); what is missing or broken there
-- is made new, a stored value that is no Session is dropped.
function Sessions.Open(db)
  db.version = VERSION
  if type(db.current) ~= "table" then db.current = {} end
  for character, s in pairs(db.current) do
    if isSession(s) then
      mendItems(s)
      mendRecent(s)
    else
      db.current[character] = nil
    end
  end
  local saved = {}
  for _, s in ipairs(type(db.saved) == "table" and db.saved or {}) do
    if isSession(s) then
      mendItems(s)
      saved[#saved + 1] = s
    end
  end
  db.saved = saved
  return setmetatable({ db = db }, Sessions)
end

-- The character's Session (running or paused), nil when it has none.
function Sessions:Current(character)
  return self.db.current[character]
end

-- Starts the character's Session in `zone`; nil when it already has one.
function Sessions:Start(character, zone, now)
  if self:Current(character) then return nil end
  local s = Session.Start(now, { character = character, zone = zone })
  self.db.current[character] = s
  return s
end

-- Whether the character's Session was paused / resumed / given the money or the item.
function Sessions:Pause(character, now)
  local s = self:Current(character)
  return s ~= nil and Session.Pause(s, now)
end

function Sessions:Resume(character, now)
  local s = self:Current(character)
  return s ~= nil and Session.Resume(s, now)
end

function Sessions:AddMoney(character, copper, now)
  local s = self:Current(character)
  return s ~= nil and Session.AddMoney(s, copper, now)
end

function Sessions:AddItem(character, item, prices, now)
  local s = self:Current(character)
  return s ~= nil and Session.AddItem(s, item, prices, now)
end

-- Calls fn with every Session of the account, current and saved.
local function each(self, fn)
  for _, s in pairs(self.db.current) do fn(s) end
  for _, s in ipairs(self.db.saved) do fn(s) end
end

-- The prices of item `id` are known now (Session.Value), for every Session
-- of the account, a stopped one too: it held the item at 0 only because the
-- client did not know it. Returns whether any waited for them.
function Sessions:Value(id, prices)
  local changed = false
  each(self, function(s)
    if Session.Value(s, id, prices) then changed = true end
  end)
  return changed
end

-- The IDs of the items some Session holds without a value, as { [id] = true }.
function Sessions:Pending()
  local ids = {}
  each(self, function(s)
    for id in pairs(Session.Pending(s)) do ids[id] = true end
  end)
  return ids
end

-- Stops the character's Session and saves it; returns it, nil when there was none.
function Sessions:Stop(character, now)
  local s = self:Current(character)
  if not s then return nil end
  Session.Stop(s, now)
  self.db.current[character] = nil
  self.db.saved[#self.db.saved + 1] = s
  return s
end

-- The character leaves the world at `now` (a reload or a logout, Session.Leave).
function Sessions:Leave(character, now)
  local s = self:Current(character)
  if s then Session.Leave(s, now) end
end

-- `character` is back. After a logout no Session of the account can still
-- be running, whichever character logs in: each is paused as of its leaving.
function Sessions:Return(character, afterLogout)
  if afterLogout then
    for _, s in pairs(self.db.current) do Session.Return(s, true) end
    return
  end
  local s = self:Current(character)
  if s then Session.Return(s, false) end
end

-- The Sessions kept under the name `old` belong to `new` (a character once
-- kept under its first name alone): the saved ones and the current one, the
-- latter only when `new` has none.
function Sessions:Rename(old, new)
  if old == new then return end
  for _, s in ipairs(self.db.saved) do
    if s.character == old then s.character = new end
  end
  local s = self.db.current[old]
  if s and not self.db.current[new] then
    s.character = new
    self.db.current[new], self.db.current[old] = s, nil
  end
end

-- The stopped Sessions, oldest first.
function Sessions:Saved()
  return self.db.saved
end

-- The stopped Sessions, newest first (the one stopped last on top), as a new list.
function Sessions:Newest()
  local list, saved = {}, self.db.saved
  for i = #saved, 1, -1 do list[#list + 1] = saved[i] end
  return list
end

-- Deletes the saved Session `session` (the table itself, as Saved and Newest
-- give it); returns whether it was one.
function Sessions:Delete(session)
  for i, s in ipairs(self.db.saved) do
    if s == session then
      table.remove(self.db.saved, i)
      return true
    end
  end
  return false
end

-- The best saved Session of the account: the one with the highest Rate (of
-- equal Rates the newer), and that Rate in copper per hour. Nothing when
-- none is saved or none has a Rate above 0 (no running time or no Haul):
-- such a Session is nothing to beat. The tab's "Best Rate so far".
function Sessions:Best()
  local best, bestRate
  for _, s in ipairs(self.db.saved) do -- oldest first: ">=" lets the newer win a tie
    local rate = Session.Rate(s, s.stoppedAt or 0) -- a stopped Session's running time no longer grows
    if rate > 0 and (not bestRate or rate >= bestRate) then best, bestRate = s, rate end
  end
  return best, bestRate
end

-- How the saved Sessions are sorted: by "date" (when they started), "haul"
-- or "rate", and whether that order is reversed. Kept in GoldDiggerDB.sort.
local SORT_KEYS = {
  date = function(s) return s.startedAt or s.stoppedAt or 0 end,
  haul = function(s) return Session.Haul(s) end,
  rate = function(s) return Session.Rate(s, s.stoppedAt or 0) end, -- a stopped Session's running time no longer grows
}

-- The order of the saved Sessions: what they are sorted by and whether it is
-- reversed. At first by date, not reversed (the latest on top).
function Sessions:Sort()
  local sort = self.db.sort
  if type(sort) == "table" and SORT_KEYS[sort.by] then return sort.by, sort.reversed == true end
  return "date", false
end

-- The saved Sessions in the order of Sort, as a new list: the highest first
-- (the latest date, the biggest Haul or Rate); of equal ones the one saved
-- later. Reversed, the whole list turned round.
function Sessions:Sorted()
  local by, reversed = self:Sort()
  local key = SORT_KEYS[by]
  local rows = {}
  for i, s in ipairs(self.db.saved) do rows[i] = { s = s, key = key(s), i = i } end
  table.sort(rows, function(a, b)
    if a.key ~= b.key then return a.key > b.key end
    return a.i > b.i
  end)
  local list = {}
  for n, row in ipairs(rows) do list[reversed and #rows - n + 1 or n] = row.s end
  return list
end

-- A click on the header `by` ("date", "haul" or "rate"): sorts by it, the
-- highest first; when already sorted by it, the order is reversed.
function Sessions:SortBy(by)
  if not SORT_KEYS[by] then return end
  local current, reversed = self:Sort()
  self.db.sort = { by = by, reversed = current == by and not reversed }
end

-- The Hauls of the saved Sessions added up, in copper (the tab's heading).
function Sessions:TotalHaul()
  local total = 0
  for _, s in ipairs(self.db.saved) do total = total + Session.Haul(s) end
  return total
end
