-- BetaCarrot: decision core (pure Lua, no WoW API).
--
-- Interface:
--   local engine = ns.Engine.new()
--   local result = engine:Evaluate(snapshot)
--
-- snapshot (built by the WoW adapter; Equipment Slot keys are inventory slot IDs, see Slots):
--   paused      true while BetaCarrot is Paused: Situations are still
--               detected and resolved, but nothing is swapped
--   now         time in seconds (GetTime())
--   settings    { order?, situations?, assignments = { [Situation] = { [slot] = itemID? } } }
--               (see Situations.Detect; the Presets when situations is missing)
--               a missing entry means Unchanged
--   world       see Situations.Detect, plus inCombat
--   equipped    { [slot] = itemID? }
--   bags        { [itemID] = true } for every item in the bags
--   twoHanded   { [itemID] = true } for two-handed weapons among equipped/bag items
--   busy        true while the cursor holds an item or an Equipment Slot is locked
--
-- result:
--   active      active Situation keys, highest Priority first
--   resolved    { [slot] = itemID } resolved Assignment (nil = Unchanged)
--   actions     ordered list for the adapter to carry out right now:
--                 { kind = "swapSlots", slots = { a, b } }  exchange two partner slots
--                 { kind = "equip", slot = n, itemID = id } equip from the bags
--   pending     nil, or { stillEquipped = {ids}, wanted = {ids} } while a
--               Pending Swap waits for combat to end
--   adopted     { [slot] = itemID } items to take over into the Open World
--               Assignment (Adopting); the caller stores them
--   handOverrides { [slot] = itemID } items kept by hand (Hand Override);
--               resolved holds them too
--   notices     things to tell the player exactly once:
--                 { kind = "missing", itemID }          item not in the bags
--                 { kind = "pending", stillEquipped, wanted }
--                 { kind = "pendingDone" }
--                 { kind = "handOverride", slot, itemID, situation }
--
-- engine:ClearHandOverrides() drops every Hand Override (the configured items
-- come back on the next evaluation).
--
-- The engine remembers what it already reported, which actions it issued and
-- what was equipped last time, so the adapter can call Evaluate on every
-- event without spamming, repeating an equipment change that is still in
-- flight, or mistaking its own changes for the player's.
local _, ns = ...

local Slots = ns.Slots

local Engine = {}
Engine.__index = Engine
ns.Engine = Engine

-- Seconds to wait for the server to confirm an issued equipment change before
-- the same actions are issued again.
Engine.IN_FLIGHT_SECONDS = 2

function Engine.new()
  return setmetatable({
    reportedMissing = {}, -- [itemID] = true while the "missing" notice was shown
    pendingKey = nil,     -- identity of the current Pending Swap
    issuedKey = nil,      -- identity of the last issued actions (+ equipment)
    issuedAt = nil,       -- snapshot.now when they were issued
    expected = {},        -- [slot] = { [itemID] = true } items our issued actions put there (any step)
    lastEquipped = nil,   -- equipment seen by the previous evaluation
    handOverrides = {},   -- [slot] = { itemID, situation, wanted } (Hand Override)
  }, Engine)
end

function Engine:ClearHandOverrides()
  self.handOverrides = {}
end

local function copySlots(t)
  local c = {}
  for _, slot in ipairs(Slots.ORDER) do c[slot] = t[slot] end
  return c
end

local function actionsKey(equipped, actions)
  local parts = {}
  for _, slot in ipairs(Slots.ORDER) do parts[#parts + 1] = tostring(equipped[slot]) end
  for _, a in ipairs(actions) do
    parts[#parts + 1] = a.kind .. ":" .. tostring(a.slot or (a.slots and a.slots[1])) .. ":" .. tostring(a.itemID)
  end
  return table.concat(parts, "|")
end

-- For each Equipment Slot, the highest active Situation that is not Unchanged
-- decides. Returns resolved items and, per slot, the deciding Situation.
--  * An active Situation with a Fishing Pole Condition that leaves the Main
--    Hand Unchanged keeps the Main Hand on the equipped fishing pole.
--  * The same item is never requested for two partner slots: the slot decided
--    by the higher Priority keeps it (ties go to the first slot of the pair).
--  * A two-handed Main Hand leaves the Off Hand Unchanged.
local function resolve(active, assignments, snapshot)
  local resolved, decidedBy, position = {}, {}, {}
  for _, slot in ipairs(Slots.ORDER) do
    for i, situation in ipairs(active) do
      local itemID = assignments[situation] and assignments[situation][slot]
      if not itemID and slot == Slots.MAIN_HAND and ns.Situations.KeepsFishingPole(snapshot.settings, situation) then
        itemID = snapshot.equipped[slot]
      end
      if itemID then
        resolved[slot], decidedBy[slot], position[slot] = itemID, situation, i
        break
      end
    end
  end
  for _, pair in ipairs(Slots.PAIRS) do
    local a, b = pair[1], pair[2]
    if resolved[a] and resolved[a] == resolved[b] then
      local loser = position[b] < position[a] and a or b
      resolved[loser], decidedBy[loser] = nil, nil
    end
  end
  local mainHand = resolved[Slots.MAIN_HAND] or snapshot.equipped[Slots.MAIN_HAND]
  if mainHand and snapshot.twoHanded and snapshot.twoHanded[mainHand] then
    resolved[Slots.OFF_HAND], decidedBy[Slots.OFF_HAND] = nil, nil
  end
  return resolved, decidedBy
end

-- Turns the resolved Assignment into equipment actions. An item that already
-- sits in the partner slot is moved by exchanging the slots, never by
-- equipping it a second time (Unique-Equipped).
local function plan(resolved, equipped, bags)
  local actions, missing = {}, {}
  local now = copySlots(equipped)
  for _, pair in ipairs(Slots.PAIRS) do
    local a, b = pair[1], pair[2]
    local wantsOther =
      (resolved[a] and resolved[a] ~= now[a] and resolved[a] == now[b]) or
      (resolved[b] and resolved[b] ~= now[b] and resolved[b] == now[a])
    if wantsOther then
      actions[#actions + 1] = { kind = "swapSlots", slots = { a, b } }
      now[a], now[b] = now[b], now[a]
    end
  end
  for _, slot in ipairs(Slots.ORDER) do
    local target = resolved[slot]
    if target and target ~= now[slot] then
      if bags[target] then
        actions[#actions + 1] = { kind = "equip", slot = slot, itemID = target }
      else
        missing[#missing + 1] = target
      end
    end
  end
  return actions, missing
end

-- The equipment after the actions have been carried out.
local function applyActions(equipped, actions)
  local final = copySlots(equipped)
  for _, action in ipairs(actions) do
    if action.kind == "swapSlots" then
      local a, b = action.slots[1], action.slots[2]
      final[a], final[b] = final[b], final[a]
    else
      final[action.slot] = action.itemID
    end
  end
  return final
end

-- Every item each slot holds at some step of the actions (the adapter may
-- carry them out across several evaluations).
local function expectedSteps(equipped, actions)
  local expected, now = {}, copySlots(equipped)
  local function note()
    for _, slot in ipairs(Slots.ORDER) do
      if now[slot] then
        expected[slot] = expected[slot] or {}
        expected[slot][now[slot]] = true
      end
    end
  end
  for _, action in ipairs(actions) do
    if action.kind == "swapSlots" then
      local a, b = action.slots[1], action.slots[2]
      now[a], now[b] = now[b], now[a]
    else
      now[action.slot] = action.itemID
    end
    note()
  end
  return expected
end

-- What a Pending Swap would change: equipped items that leave and items that come in.
local function describePending(equipped, actions)
  local final = applyActions(equipped, actions)
  local function notIn(from, to)
    local inTo = {}
    for _, slot in ipairs(Slots.ORDER) do if to[slot] then inTo[to[slot]] = true end end
    local list = {}
    for _, slot in ipairs(Slots.ORDER) do
      local itemID = from[slot]
      if itemID and not inTo[itemID] then list[#list + 1] = itemID end
    end
    return list
  end
  return { stillEquipped = notIn(equipped, final), wanted = notIn(final, equipped) }
end

local function pendingKey(pending)
  return table.concat(pending.stillEquipped, ",") .. ">" .. table.concat(pending.wanted, ",")
end

local function isEquipped(equipped, itemID)
  for _, slot in ipairs(Slots.ORDER) do if equipped[slot] == itemID then return true end end
  return false
end

-- Each missing item is reported once, until it has been seen again
-- (in the bags or equipped).
function Engine:missingNotices(missing, snapshot, notices)
  for itemID in pairs(self.reportedMissing) do
    if snapshot.bags[itemID] or isEquipped(snapshot.equipped, itemID) then
      self.reportedMissing[itemID] = nil
    end
  end
  for _, itemID in ipairs(missing) do
    if not self.reportedMissing[itemID] then
      self.reportedMissing[itemID] = true
      notices[#notices + 1] = { kind = "missing", itemID = itemID }
    end
  end
end

-- Did the player put this item on by hand since the last evaluation?
function Engine:changedByHand(snapshot, slot)
  local last = self.lastEquipped
  local itemID = snapshot.equipped[slot]
  return last and itemID and itemID ~= last[slot]
    and not (self.expected[slot] and self.expected[slot][itemID]) or false
end

-- Hand Override: an item put on by hand in a slot that a Situation other than
-- Open World decides stays there while that Situation decides the slot with
-- the same item. Must run before adopt (which moves lastEquipped on).
function Engine:updateHandOverrides(snapshot, resolved, decidedBy, notices)
  for slot, o in pairs(self.handOverrides) do
    if decidedBy[slot] ~= o.situation or resolved[slot] ~= o.wanted
      or snapshot.equipped[slot] ~= o.itemID then
      self.handOverrides[slot] = nil
    end
  end
  for _, slot in ipairs(Slots.ORDER) do
    local itemID, decider = snapshot.equipped[slot], decidedBy[slot]
    if decider and decider ~= "OpenWorld" and itemID ~= resolved[slot]
      and self:changedByHand(snapshot, slot) then
      self.handOverrides[slot] = { itemID = itemID, situation = decider, wanted = resolved[slot] }
      notices[#notices + 1] = { kind = "handOverride", slot = slot, itemID = itemID, situation = decider }
    end
  end
end

-- Puts the Hand Override items into the resolved Assignment; the partner slot
-- gives up an item that is kept by hand next door.
function Engine:applyHandOverrides(resolved)
  local kept = {}
  for slot, o in pairs(self.handOverrides) do
    resolved[slot], kept[slot] = o.itemID, o.itemID
  end
  for slot, itemID in pairs(kept) do
    local partner = Slots.PARTNER[slot]
    if partner and not kept[partner] and resolved[partner] == itemID then resolved[partner] = nil end
  end
  return kept
end

-- Adopting: items the player put on by hand in slots Open World decides.
function Engine:adopt(snapshot, decidedBy)
  local adopted = {}
  local last = self.lastEquipped
  self.lastEquipped = copySlots(snapshot.equipped)
  if not last then return adopted end
  local assigned = {} -- items some other Situation assigns
  for situation, assignment in pairs(snapshot.settings.assignments) do
    if situation ~= "OpenWorld" then
      for _, itemID in pairs(assignment) do assigned[itemID] = true end
    end
  end
  for _, slot in ipairs(Slots.ORDER) do
    local itemID = snapshot.equipped[slot]
    local decider = decidedBy[slot]
    local ours = self.expected[slot] and self.expected[slot][itemID]
    if itemID and itemID ~= last[slot] and not ours
      and not self.handOverrides[slot]
      and (decider == nil or decider == "OpenWorld") and not assigned[itemID]
      and itemID ~= snapshot.settings.assignments.OpenWorld[slot] then
      adopted[slot] = itemID
    end
  end
  return adopted
end

function Engine:Evaluate(snapshot)
  local active = ns.Situations.Detect(snapshot.world, snapshot.settings, snapshot.now or 0)
  local assignments = snapshot.settings.assignments
  local resolved, decidedBy = resolve(active, assignments, snapshot)
  local result = { active = active, resolved = resolved, actions = {}, notices = {}, adopted = {}, handOverrides = {} }
  if snapshot.paused then
    self.pendingKey, self.lastEquipped, self.handOverrides = nil, nil, {}
    return result
  end

  self:updateHandOverrides(snapshot, resolved, decidedBy, result.notices)
  local adopted = self:adopt(snapshot, decidedBy)
  if next(adopted) then
    -- Resolve again as if the Open World Assignment already held them.
    local openWorld = {}
    for slot, itemID in pairs(assignments.OpenWorld or {}) do openWorld[slot] = itemID end
    for slot, itemID in pairs(adopted) do
      openWorld[slot] = itemID
      local partner = Slots.PARTNER[slot]
      if partner and openWorld[partner] == itemID then openWorld[partner] = nil end
    end
    local withAdopted = {}
    for situation, assignment in pairs(assignments) do withAdopted[situation] = assignment end
    withAdopted.OpenWorld = openWorld
    resolved = resolve(active, withAdopted, snapshot)
    result.resolved, result.adopted = resolved, adopted
  end
  result.handOverrides = self:applyHandOverrides(resolved)

  local actions, missing = plan(resolved, snapshot.equipped, snapshot.bags)
  self:missingNotices(missing, snapshot, result.notices)

  if #actions == 0 then
    self.pendingKey = nil
    return result
  end

  if snapshot.world.inCombat then
    local pending = describePending(snapshot.equipped, actions)
    local key = pendingKey(pending)
    if key ~= self.pendingKey then
      result.notices[#result.notices + 1] =
        { kind = "pending", stillEquipped = pending.stillEquipped, wanted = pending.wanted }
      self.pendingKey = key
    end
    result.pending = pending
    return result
  end

  if self.pendingKey then
    result.notices[#result.notices + 1] = { kind = "pendingDone" }
    self.pendingKey = nil
  end
  if snapshot.busy then
    return result -- cursor or slots busy: nothing issued, so nothing is held back
  end
  local key = actionsKey(snapshot.equipped, actions)
  local now = snapshot.now or 0
  if key == self.issuedKey and now - self.issuedAt < Engine.IN_FLIGHT_SECONDS then
    return result -- still in flight; repeating a slot exchange would undo it
  end
  self.issuedKey, self.issuedAt = key, now
  self.expected = expectedSteps(snapshot.equipped, actions)
  result.actions = actions
  return result
end
