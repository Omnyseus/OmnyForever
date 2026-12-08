-- NeedyGreedy: the Board timing. Pure Lua, no WoW API: which Drops the Board
-- shows and when it opens and closes.
--   * A new Drop the player may roll on (an "own Drop", known by the game's
--     rollID) opens the Board; other Drops never do.
--   * It shows every running Drop and those that finished while it was open,
--     newest on top, and stays open while any Drop runs.
--   * Once the last one finished it closes after the close delay; the mouse on
--     it holds it open, leaving starts the delay again.
--   * The X closes it at once, until the next new own Drop.
--   * Preview opens it with made-up sample Drops, which hold it open until the
--     X; a real Drop on the Board replaces them.
local _, ns = ...

local BoardTiming = {}
ns.BoardTiming = BoardTiming

-- Seconds the Board stays open after the last Drop ended, unless the player
-- chose otherwise (NeedyGreedyDB.closeDelay, read by ns.App.CloseDelay), and
-- the most they may choose.
BoardTiming.CLOSE_DELAY = 10
BoardTiming.MAX_CLOSE_DELAY = 60

-- The close delay a saved setting v stands for: whole seconds from 0 to
-- MAX_CLOSE_DELAY, CLOSE_DELAY when v is not set or not a number.
function BoardTiming.CloseDelay(v)
  if type(v) ~= "number" or v ~= v then return BoardTiming.CLOSE_DELAY end
  return math.max(0, math.min(BoardTiming.MAX_CLOSE_DELAY, math.floor(v + 0.5)))
end

-- Seconds after which a Drop the loot history still reports as running no
-- longer counts as running (nor shows): the game may never send the end of a
-- Drop (the player left the group, reloaded mid-roll), and such a Drop must
-- not hold the Board open for good. Well above the game's time to pick.
BoardTiming.STALE_AFTER = 300

local Timing = {}
Timing.__index = Timing

-- closeDelay(): the seconds the Board stays open after the last Drop ended,
-- read each time (a changed setting applies at once).
function BoardTiming.New(closeDelay)
  return setmetatable({
    closeDelay = closeDelay, seq = 0,
    shown = false,
    hovered = false,
    idleSince = nil, -- since when nothing runs (nil while something does)
    leftAt = nil,    -- when the mouse last left the Board
    drops = {},      -- the Drops of the last Read, in the game's order
    ownDrops = {},   -- the own Drops of the last Read: rollID -> { itemLink, timeLeft }
    -- Per Drop key: { seq (newer = higher), firstSeen, finished, lingers
    -- (finished while the Board was open: stays on it until it closes),
    -- endsAt (when the time to pick runs out, known from the own Drop it is) }.
    dropStates = {},
    ownStates = {},  -- rollID -> { seq, endsAt } of each own Drop
    keyOfOwn = {},   -- rollID -> the key of the Drop in the loot history it is
    preview = nil,   -- the sample cards of Preview: { { key, drop, startedAt, timeLeft } }, nil when none
  }, Timing)
end

-- Whether Drop d (with its state s) still runs at time now.
local function runs(d, s, now)
  return not d.finished and now < s.firstSeen + BoardTiming.STALE_AFTER
end

-- Finds each own Drop that has no Drop in the loot history yet the first
-- running one of its item that no other own Drop is; that Drop gets its end time.
function Timing:matchOwnDrops(now)
  local taken = {}
  for rollID, key in pairs(self.keyOfOwn) do
    if self.ownDrops[rollID] then taken[key] = true else self.keyOfOwn[rollID] = nil end
  end
  for rollID, own in pairs(self.ownDrops) do
    local itemID = not self.keyOfOwn[rollID] and ns.Drop.ItemID(own.itemLink)
    for _, d in ipairs(itemID and self.drops or {}) do
      local s = self.dropStates[d.key]
      if d.itemID == itemID and runs(d, s, now) and not taken[d.key] then
        taken[d.key], self.keyOfOwn[rollID] = true, d.key
        s.endsAt = self.ownStates[rollID].endsAt
        break
      end
    end
  end
end

-- The loot history read again at time now. drops: ns.Drop.ReadEncounter's
-- Drops; ownDrops: { [rollID] = { itemLink, timeLeft (seconds or nil) } } of
-- the Drops the player may roll on right now.
function Timing:Read(drops, ownDrops, now)
  self.drops = drops
  for _, d in ipairs(drops) do
    local s = self.dropStates[d.key]
    if not s then
      self.seq = self.seq + 1
      s = { seq = self.seq, firstSeen = now }
      self.dropStates[d.key] = s
    end
    if d.finished and not s.finished and self.shown then s.lingers = true end
    s.finished = d.finished
  end
  for rollID, own in pairs(ownDrops) do
    if not self.ownStates[rollID] then
      self.seq = self.seq + 1
      self.ownStates[rollID] = { seq = self.seq, endsAt = type(own.timeLeft) == "number" and now + own.timeLeft or nil }
      self.shown = true
    end
  end
  for rollID in pairs(self.ownStates) do
    if not ownDrops[rollID] then self.ownStates[rollID] = nil end
  end
  self.ownDrops = ownDrops
  self:matchOwnDrops(now)
  -- A real Drop on the Board replaces the samples of Preview.
  if self.preview and #self:realCards(now) > 0 then self.preview = nil end
  self:Tick(now)
end

-- Whether anything runs: a Drop, an own Drop the loot history does not report
-- yet, or the samples of Preview (they hold the Board open until the X).
function Timing:anyRunning(now)
  if self.preview then return true end
  for _, d in ipairs(self.drops) do
    if runs(d, self.dropStates[d.key], now) then return true end
  end
  for rollID in pairs(self.ownDrops) do
    if not self.keyOfOwn[rollID] then return true end
  end
  return false
end

-- The mouse entered (true) or left (false) the Board at time now.
function Timing:SetHovered(hovered, now)
  self.hovered = hovered
  if not hovered then self.leftAt = now end
  self:Tick(now)
end

-- Notes when the last Drop ended and closes the Board once nothing runs, the
-- mouse is off it and the delay has passed since the last Drop ended or the
-- mouse left, whichever was later.
function Timing:Tick(now)
  if self:anyRunning(now) then self.idleSince = nil
  elseif not self.idleSince then self.idleSince = now end
  if not self.shown or self.hovered or not self.idleSince then return end
  local since = math.max(self.idleSince, self.leftAt or self.idleSince)
  if now >= since + self.closeDelay() then self:Close() end
end

-- Preview: opens the Board at time now with made-up sample Drops instead of
-- the real ones; samples: { { key, drop, timeLeft (seconds or nil) } }. A
-- running sample's time left starts again once it ran out. Samples never mix
-- with real Drops: while one runs (or lingers on the Board) the Board opens
-- with the real ones only.
function Timing:Preview(samples, now)
  self.shown = true
  if #self:realCards(now) > 0 then return end
  self.preview = {}
  for _, sample in ipairs(samples) do
    self.preview[#self.preview + 1] = { key = sample.key, drop = sample.drop, startedAt = now, timeLeft = sample.timeLeft }
  end
  self:Tick(now)
end

-- The X: closes the Board at once; the next new own Drop opens it again.
function Timing:Close()
  self.shown, self.hovered, self.preview = false, false, nil
  for _, s in pairs(self.dropStates) do s.lingers = nil end
end

function Timing:IsShown() return self.shown end

local function secondsLeft(endsAt, now)
  return endsAt and math.max(0, math.ceil(endsAt - now)) or nil
end

-- The cards of the real Drops the Board shows, newest on top (see Cards).
function Timing:realCards(now)
  local cards = {}
  for _, d in ipairs(self.drops) do
    local s = self.dropStates[d.key]
    if runs(d, s, now) or s.lingers then
      cards[#cards + 1] = { key = d.key, drop = d, seq = s.seq,
        timeLeft = not d.finished and secondsLeft(s.endsAt, now) or nil }
    end
  end
  -- An own Drop the loot history does not report yet: a card of its item, no Picks.
  for rollID, own in pairs(self.ownDrops) do
    if not self.keyOfOwn[rollID] then
      local s = self.ownStates[rollID]
      cards[#cards + 1] = { key = "own:" .. tostring(rollID), seq = s.seq, timeLeft = secondsLeft(s.endsAt, now),
        drop = { itemLink = own.itemLink, itemID = ns.Drop.ItemID(own.itemLink), groups = {}, finished = false } }
    end
  end
  table.sort(cards, function(a, b) return a.seq > b.seq end)
  return cards
end

-- The cards the Board shows, newest on top: { key, drop, timeLeft } with the
-- seconds left to pick (nil when finished or unknown); the samples of Preview
-- while it shows them.
function Timing:Cards(now)
  if not self.preview then return self:realCards(now) end
  local cards = {}
  for _, sample in ipairs(self.preview) do
    local t = sample.timeLeft
    cards[#cards + 1] = { key = sample.key, drop = sample.drop,
      timeLeft = t and not sample.drop.finished and math.ceil(t - (now - sample.startedAt) % t) or nil }
  end
  return cards
end
