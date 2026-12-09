-- GoldDigger: one Session (pure). A plain table, kept in GoldDiggerDB as it
-- is: its state ("running", "paused", "stopped"), its character and zone,
-- and the money looted (copper). Its running time, Haul and Rate are computed
-- from it. Every time is seconds since 1970 (the wall clock), so that a
-- Session survives a reload and a logout.
local _, ns = ...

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

function Session.Stop(s, now)
  if s.state == "stopped" then return false end
  halt(s, now, "stopped")
  s.stoppedAt = now
  return true
end

-- Looted money (copper) counts while the Session runs.
function Session.AddMoney(s, copper)
  if s.state ~= "running" or type(copper) ~= "number" or copper <= 0 then return false end
  s.money = s.money + copper
  return true
end

-- The Haul in copper (this far: the looted money).
function Session.Haul(s)
  return s.money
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
