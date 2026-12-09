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

-- The Sessions kept in `db` (GoldDiggerDB); what is missing or broken there
-- is made new, a stored value that is no Session is dropped.
function Sessions.Open(db)
  db.version = VERSION
  if type(db.current) ~= "table" then db.current = {} end
  for character, s in pairs(db.current) do
    if not isSession(s) then db.current[character] = nil end
  end
  local saved = {}
  for _, s in ipairs(type(db.saved) == "table" and db.saved or {}) do
    if isSession(s) then saved[#saved + 1] = s end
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

-- Whether the character's Session was paused / resumed / given the money.
function Sessions:Pause(character, now)
  local s = self:Current(character)
  return s ~= nil and Session.Pause(s, now)
end

function Sessions:Resume(character, now)
  local s = self:Current(character)
  return s ~= nil and Session.Resume(s, now)
end

function Sessions:AddMoney(character, copper)
  local s = self:Current(character)
  return s ~= nil and Session.AddMoney(s, copper)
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

-- The stopped Sessions, oldest first.
function Sessions:Saved()
  return self.db.saved
end
