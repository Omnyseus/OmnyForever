-- LootBoss: the Reminder state. Pure: time comes in as `now` (seconds),
-- the combat state as a flag; nothing is saved but the switch.
--   * A kill of a Boss with Real Status yes or unknown that has not Paid
--     Today, in a dungeon, while the Reminder switch is on, becomes pending.
--   * Its Hint comes as soon as the player is out of combat after the kill
--     (at once when out of combat already) and stays until the Boss joins
--     the Alert; dismissing the Hint silences the hinted kills (as Close).
--   * ALERT_AFTER seconds after its Hint it joins the Alert, once the player
--     is out of combat (an Alert due in combat or during a loading screen
--     waits), and leaves it by itself ALERT_FOR seconds after it joined (as
--     on Close: no further reminder for that kill).
--   * A Boss leaves Hint and Alert when its Real arrives or on "No Real from
--     this boss"; Close silences the Bosses in the Alert (kills not in it yet
--     still get their Hint and Alert).
-- Pending kills live only in memory: they do not survive a reload.
local _, ns = ...

local Reminder = {}
ns.Reminder = Reminder

Reminder.ALERT_AFTER = 30
Reminder.ALERT_FOR = 90

local State = {}
State.__index = State

-- The Reminder with its switch kept in db (LootBossDB.reminder; nil = on).
function Reminder.Open(db)
  -- pending: the pending kills in kill order, { boss, hintAt (nil until the
  -- Hint), alertedAt (nil until it joined the Alert) }.
  return setmetatable({ db = db, pending = {} }, State)
end

-- Whether the Reminder is switched on (on on a fresh install).
function State:IsOn() return self.db.reminder ~= false end

-- Switches the Reminder on or off; off drops every pending kill.
function State:SetOn(on)
  self.db.reminder = on == true
  if not on then self.pending = {} end
end

local function find(self, id)
  for _, p in ipairs(self.pending) do
    if p.boss.id == id then return p end
  end
end

local function drop(self, id)
  for i = #self.pending, 1, -1 do
    if self.pending[i].boss.id == id then table.remove(self.pending, i) end
  end
end

-- The player is out of combat at time now: the Hint for every pending kill
-- that has not had one. Returns those Bosses (in kill order).
function State:OutOfCombat(now)
  local hinted = {}
  for _, p in ipairs(self.pending) do
    if not p.hintAt then
      p.hintAt = now
      hinted[#hinted + 1] = p.boss
    end
  end
  return hinted
end

-- A kill at time now of boss = { id, name, dungeon (nil outside a dungeon),
-- status ("yes" | "unknown" | "no"), paid (Paid Today) }, the player in
-- combat or not. Returns the Bosses whose Hint is due now (none in combat).
-- A Boss already pending stays as it is.
function State:Kill(boss, now, inCombat)
  if not self:IsOn() or boss.status == "no" or boss.paid or not boss.dungeon or find(self, boss.id) then return {} end
  self.pending[#self.pending + 1] = { boss = boss }
  if inCombat then return {} end
  return self:OutOfCombat(now)
end

local function inAlert(p, now)
  return p.alertedAt ~= nil and now < p.alertedAt + Reminder.ALERT_FOR
end

-- Time passes (the player in combat or not): drops the Bosses ALERT_FOR
-- seconds after they joined the Alert and returns those that join it now
-- (each once; a sound for them): due ALERT_AFTER seconds after their Hint,
-- they wait while the player is in combat.
function State:Tick(now, inCombat)
  for i = #self.pending, 1, -1 do
    local p = self.pending[i]
    if p.alertedAt and not inAlert(p, now) then table.remove(self.pending, i) end
  end
  local added = {}
  if inCombat then return added end
  for _, p in ipairs(self.pending) do
    if p.hintAt and not p.alertedAt and now >= p.hintAt + Reminder.ALERT_AFTER then
      p.alertedAt = now
      added[#added + 1] = p.boss
    end
  end
  return added
end

-- The Bosses in the Alert at time now, in kill order (empty: no Alert).
function State:Alert(now)
  local rows = {}
  for _, p in ipairs(self.pending) do
    if inAlert(p, now) then rows[#rows + 1] = p.boss end
  end
  return rows
end

-- The Real of Boss id arrived: it leaves Hint and Alert.
function State:Real(id) drop(self, id) end

-- "No Real from this boss" (or the Boss marked ✗ elsewhere): it leaves Hint and Alert.
function State:NoReal(id) drop(self, id) end

-- The Bosses whose Hint shows (hinted, not yet in the Alert), in
-- kill order (empty: no Hint).
function State:Hinted()
  local rows = {}
  for _, p in ipairs(self.pending) do
    if p.hintAt and not p.alertedAt then rows[#rows + 1] = p.boss end
  end
  return rows
end

-- The Hint of Boss id dismissed (of every hinted Boss without an id): it is
-- dropped while hinted and not yet in the Alert (no Alert for that kill);
-- kills without a Hint yet and the Alert stay.
function State:Dismiss(id)
  for i = #self.pending, 1, -1 do
    local p = self.pending[i]
    if p.hintAt and not p.alertedAt and (id == nil or p.boss.id == id) then table.remove(self.pending, i) end
  end
end

-- Close: the Bosses in the Alert are dropped (no further reminder for those
-- kills); kills not in it yet stay pending.
function State:Close()
  for i = #self.pending, 1, -1 do
    if self.pending[i].alertedAt then table.remove(self.pending, i) end
  end
end

-- Whether no kill is pending (nothing to hint, nothing in the Alert).
function State:IsIdle() return #self.pending == 0 end

-- The Hint's words for the Bosses named (a list) and the Real as written
-- (a chat link, or a word in colour): "A, B killed - <real> not looted yet."
function Reminder.HintText(names, real)
  return table.concat(names, ", ") .. " killed - " .. real .. " not looted yet."
end
