-- DustBuster: tells a Disenchant from the client's events. The cast of
-- Disenchant starts on an item (the one the client locked in the bags), the
-- cast succeeds, and the loot window holds its Materials: after the success
-- within Watch.WINDOW seconds, or already while the cast ends (the client may
-- open it before it says the cast succeeded). A failed or interrupted cast
-- is forgotten. Times are the game clock's (C_Timer's order is not reliable
-- on WoW Forever).
local _, ns = ...

local Watch = {}
ns.Watch = Watch
Watch.__index = Watch

-- Seconds after the cast's success within which its loot window must open.
Watch.WINDOW = 5

function Watch.New()
  return setmetatable({}, Watch)
end

-- Back to waiting for the next cast.
function Watch:Reset()
  self.item, self.started, self.succeeded, self.early = nil, nil, nil, nil
end

-- The cast started at `now` on `item` (nil: not known).
function Watch:Start(now, item)
  self:Reset()
  self.item, self.started = item, now
end

-- The cast succeeded at `now`. Returns { item, materials } when its loot
-- window already opened, else nil (the loot comes next).
function Watch:Succeeded(now)
  if not self.started then return nil end
  self.succeeded = now
  if self.early and self.item then
    local done = { item = self.item, materials = self.early }
    self:Reset()
    return done
  end
end

-- The cast failed or was interrupted.
function Watch:Failed()
  self:Reset()
end

-- A loot window opened at `now` with `materials` ({ { id, count }, ... }).
-- Returns { item, materials } when it ends a Disenchant; else nil and why
-- (for /dust debug). An empty window keeps waiting (auto loot may open it
-- twice).
function Watch:Loot(now, materials)
  if not self.started then return nil, "no cast" end
  if #materials == 0 then return nil, "empty loot window" end
  if not self.succeeded then
    self.early = materials
    return nil, "waiting for the cast's success"
  end
  if not self.item then
    self:Reset()
    return nil, "no item found at the cast's start"
  end
  if now - self.succeeded > Watch.WINDOW then
    self:Reset()
    return nil, "loot too late"
  end
  local done = { item = self.item, materials = materials }
  self:Reset()
  return done
end

-- "idle", "casting" or "waiting for loot", for /dust debug.
function Watch:State()
  if self.succeeded then return "waiting for loot" end
  if self.started then return "casting" end
  return "idle"
end
