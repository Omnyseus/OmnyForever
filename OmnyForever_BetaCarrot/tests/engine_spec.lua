local H = require("harness")
local test, eq = H.test, H.eq

local CARROT, SEAL, RUNE, MARK = 11122, 13209, 19812, 23206
local A, B = 1001, 1002 -- base trinkets

-- Builds a snapshot with sensible defaults; `o` overrides fields.
local function snap(o)
  o = o or {}
  return {
    paused = o.paused or false,
    now = o.now or 0,
    settings = {
      order = o.order,
      assignments = o.assignments or {
        Mounted = { [13] = CARROT },
        OpenWorld = { [13] = A, [14] = B },
      },
    },
    world = o.world or {},
    equipped = o.equipped or { [13] = A, [14] = B },
    bags = o.bags or { [CARROT] = true, [SEAL] = true },
  }
end

local function evaluate(o, engine)
  engine = engine or H.loadCore().Engine.new()
  return engine:Evaluate(snap(o)), engine
end

print("Engine")

test("mounting equips the Carrot on a Stick into Trinket Slot 1", function()
  local r = evaluate({ world = { mounted = true } })
  eq(r.active, { "Mounted", "OpenWorld" })
  eq(r.actions, { { kind = "equip", slot = 13, itemID = CARROT } })
end)

test("a flight path does not count as Mounted", function()
  local r = evaluate({ world = { mounted = true, onTaxi = true } })
  eq(r.active, { "OpenWorld" })
  eq(r.actions, {})
end)

test("Stratholme, Scholomance and Naxxramas are an Undead Area (by instance ID)", function()
  eq(evaluate({ world = { instanceType = "party", instanceID = 329 } }).active, { "UndeadArea", "Dungeon", "OpenWorld" })
  eq(evaluate({ world = { instanceType = "party", instanceID = 289 } }).active, { "UndeadArea", "Dungeon", "OpenWorld" })
  eq(evaluate({ world = { instanceType = "raid", instanceID = 533 } }).active, { "UndeadArea", "Raid", "OpenWorld" })
end)

test("Undead Area falls back to the zone name when no instance ID is known", function()
  eq(evaluate({ world = { instanceType = "party", zoneText = "Scholomance" } }).active, { "UndeadArea", "Dungeon", "OpenWorld" })
end)

test("other instances are only Raid or Dungeon", function()
  eq(evaluate({ world = { instanceType = "raid", instanceID = 409 } }).active, { "Raid", "OpenWorld" })
  eq(evaluate({ world = { instanceType = "party", instanceID = 230 } }).active, { "Dungeon", "OpenWorld" })
end)

test("each Trinket Slot is decided by the highest active Situation that is not Unchanged", function()
  local assignments = {
    Mounted = { [13] = CARROT },             -- slot 2 Unchanged
    UndeadArea = { [13] = SEAL, [14] = RUNE },
    OpenWorld = { [13] = A, [14] = B },
  }
  local r = evaluate({
    world = { mounted = true, instanceType = "party", instanceID = 329 },
    assignments = assignments, bags = { [CARROT] = true, [SEAL] = true, [RUNE] = true },
  })
  eq(r.resolved, { [13] = CARROT, [14] = RUNE })
end)

test("dismounting goes back to the Open World Assignment", function()
  local r = evaluate({ world = {}, equipped = { [13] = CARROT, [14] = B }, bags = { [A] = true } })
  eq(r.actions, { { kind = "equip", slot = 13, itemID = A } })
end)

test("Unchanged everywhere leaves the Trinket Slot alone", function()
  local r = evaluate({ assignments = { Mounted = { [13] = CARROT } }, world = {} })
  eq(r.resolved, {})
  eq(r.actions, {})
end)

test("an item already in the other Trinket Slot is moved by exchanging the slots", function()
  -- Carrot sits in slot 2, Mounted wants it in slot 1.
  local r = evaluate({ world = { mounted = true }, equipped = { [13] = A, [14] = CARROT }, bags = {} })
  eq(r.actions, { { kind = "swapSlots", slots = { 13, 14 } } })
end)

test("both Trinket Slots trade places with a single exchange", function()
  local r = evaluate({ equipped = { [13] = B, [14] = A }, bags = {} })
  eq(r.actions, { { kind = "swapSlots", slots = { 13, 14 } } })
end)

test("after an exchange the remaining slot is filled from the bags", function()
  local r = evaluate({
    assignments = { OpenWorld = { [13] = A, [14] = SEAL } },
    equipped = { [13] = B, [14] = A }, bags = { [SEAL] = true },
  })
  eq(r.actions, { { kind = "swapSlots", slots = { 13, 14 } }, { kind = "equip", slot = 14, itemID = SEAL } })
end)

test("the same item is never requested for both Trinket Slots (higher Priority wins)", function()
  -- Mounted wants the Carrot in slot 2, Open World wants it in slot 1.
  local r = evaluate({
    world = { mounted = true },
    assignments = { Mounted = { [14] = CARROT }, OpenWorld = { [13] = CARROT, [14] = B } },
    equipped = { [13] = A, [14] = B },
  })
  eq(r.resolved, { [14] = CARROT })
  eq(r.actions, { { kind = "equip", slot = 14, itemID = CARROT } })
end)

test("the same item set for both slots by one Situation goes to slot 1", function()
  local r = evaluate({ assignments = { OpenWorld = { [13] = SEAL, [14] = SEAL } }, equipped = { [13] = A, [14] = B } })
  eq(r.resolved, { [13] = SEAL })
end)

test("a trinket that is not in the bags leaves the slot unchanged and is reported once", function()
  local engine = H.loadCore().Engine.new()
  local r1 = evaluate({ world = { mounted = true }, bags = {} }, engine)
  eq(r1.actions, {})
  eq(r1.notices, { { kind = "missing", itemID = CARROT } })
  local r2 = evaluate({ world = { mounted = true }, bags = {} }, engine)
  eq(r2.notices, {}, "no spam on the next evaluation")
end)

test("a missing trinket is reported again after it has been found in between", function()
  local engine = H.loadCore().Engine.new()
  evaluate({ world = { mounted = true }, bags = {} }, engine)
  evaluate({ world = { mounted = true }, bags = { [CARROT] = true } }, engine)
  local r = evaluate({ world = { mounted = true }, bags = {} }, engine)
  eq(r.notices, { { kind = "missing", itemID = CARROT } })
end)

test("in combat a required swap becomes a Pending Swap with one notice", function()
  local engine = H.loadCore().Engine.new()
  local r1 = evaluate({ world = { inCombat = true }, equipped = { [13] = CARROT, [14] = B }, bags = { [A] = true } }, engine)
  eq(r1.actions, {})
  eq(r1.pending, { stillEquipped = { CARROT }, wanted = { A } })
  eq(r1.notices, { { kind = "pending", stillEquipped = { CARROT }, wanted = { A } } })
  local r2 = evaluate({ world = { inCombat = true }, equipped = { [13] = CARROT, [14] = B }, bags = { [A] = true } }, engine)
  eq(r2.pending, { stillEquipped = { CARROT }, wanted = { A } })
  eq(r2.notices, {}, "same Pending Swap is not announced twice")
end)

test("the Pending Swap is carried out when combat ends", function()
  local engine = H.loadCore().Engine.new()
  evaluate({ world = { inCombat = true }, equipped = { [13] = CARROT, [14] = B }, bags = { [A] = true } }, engine)
  local r = evaluate({ world = {}, equipped = { [13] = CARROT, [14] = B }, bags = { [A] = true } }, engine)
  eq(r.actions, { { kind = "equip", slot = 13, itemID = A } })
  eq(r.pending, nil)
  eq(r.notices, { { kind = "pendingDone" } })
end)

test("a Pending Swap that is no longer needed is dropped silently", function()
  local engine = H.loadCore().Engine.new()
  evaluate({ world = { inCombat = true, mounted = true } }, engine)
  local r = evaluate({ world = { inCombat = true } }, engine)
  eq(r.pending, nil)
  eq(r.notices, {})
end)

test("while Paused nothing is swapped", function()
  local r = evaluate({ paused = true, world = { mounted = true } })
  eq(r.actions, {})
  eq(r.pending, nil)
  eq(r.active, { "Mounted", "OpenWorld" }, "Situations are still reported for the tooltip")
end)

test("a Pending Swap does not promise trinkets that are missing", function()
  local r = evaluate({
    world = { inCombat = true, mounted = true },
    assignments = { Mounted = { [13] = CARROT, [14] = SEAL } },
    equipped = { [13] = A, [14] = B }, bags = { [SEAL] = true },
  })
  eq(r.pending, { stillEquipped = { B }, wanted = { SEAL } })
end)

test("issued actions are not repeated while the equipment change is still in flight", function()
  local engine = H.loadCore().Engine.new()
  local r1 = evaluate({ world = { mounted = true }, now = 10 }, engine)
  eq(#r1.actions, 1)
  local r2 = evaluate({ world = { mounted = true }, now = 10.5 }, engine)
  eq(r2.actions, {}, "same state shortly after: wait for the server")
  local r3 = evaluate({ world = { mounted = true }, now = 13 }, engine)
  eq(r3.actions, { { kind = "equip", slot = 13, itemID = CARROT } }, "retry after the grace period")
end)

test("a changed situation is acted on immediately even while a change is in flight", function()
  local engine = H.loadCore().Engine.new()
  evaluate({ world = { mounted = true }, now = 10 }, engine)
  local r = evaluate({ world = {}, equipped = { [13] = CARROT, [14] = B }, bags = { [A] = true }, now = 10.2 }, engine)
  eq(r.actions, { { kind = "equip", slot = 13, itemID = A } })
end)

test("a missing trinket is not reported again just because it was not requested in between", function()
  local engine = H.loadCore().Engine.new()
  evaluate({ world = { mounted = true }, bags = {} }, engine) -- reported
  evaluate({ world = {}, bags = {} }, engine)                  -- dismounted
  local r = evaluate({ world = { mounted = true }, bags = {} }, engine)
  eq(r.notices, {})
end)

test("while the equipment is busy nothing is issued and the swap follows right after", function()
  local engine = H.loadCore().Engine.new()
  local s = snap({ world = { mounted = true }, now = 10 })
  s.busy = true
  eq(engine:Evaluate(s).actions, {})
  local r = evaluate({ world = { mounted = true }, now = 10.5 }, engine)
  eq(r.actions, { { kind = "equip", slot = 13, itemID = CARROT } })
end)

print("Priority")

test("with Dungeon moved above Mounted, mounting in a dungeon keeps the Dungeon trinkets", function()
  local order = { "Fishing", "Mining", "Herbalism", "Skinning", "Dungeon", "Desert", "Mounted",
    "UndeadArea", "Raid", "OpenWorld" }
  local r = evaluate({
    order = order,
    world = { mounted = true, instanceType = "party" },
    assignments = { Mounted = { [13] = CARROT }, Dungeon = { [13] = A, [14] = B }, OpenWorld = { [13] = A, [14] = B } },
  })
  eq(r.active, { "Dungeon", "Mounted", "OpenWorld" })
  eq(r.resolved, { [13] = A, [14] = B })
  eq(r.actions, {})
end)

test("a Situation moved above Mounted still leaves its Unchanged slots to Mounted", function()
  local order = { "Fishing", "Mining", "Herbalism", "Skinning", "Dungeon", "Desert", "Mounted",
    "UndeadArea", "Raid", "OpenWorld" }
  local r = evaluate({
    order = order,
    world = { mounted = true, instanceType = "party" },
    assignments = { Mounted = { [13] = CARROT }, Dungeon = {}, OpenWorld = { [13] = A, [14] = B } },
  })
  eq(r.resolved, { [13] = CARROT, [14] = B })
end)

-- Hand Override -----------------------------------------------------------------

local SCHOLO = { instanceType = "party", instanceID = 289 }
local UNDEAD = {
  UndeadArea = { [13] = SEAL },
  OpenWorld = { [13] = A, [14] = B },
}

-- An engine that has already seen the Undead Area equipment (SEAL in slot 1).
local function inScholo()
  local engine = H.loadCore().Engine.new()
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = { [13] = SEAL, [14] = B } }, engine)
  return engine
end

test("an item put on by hand in a slot another Situation decides is kept (Hand Override)", function()
  local engine = inScholo()
  local r = evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = { [13] = MARK, [14] = B }, bags = { [SEAL] = true } }, engine)
  eq(r.actions, {})
  eq(r.resolved[13], MARK)
  eq(r.handOverrides, { [13] = MARK })
  eq(r.notices, { { kind = "handOverride", slot = 13, itemID = MARK, situation = "UndeadArea" } })
  eq(r.adopted, {}, "the Assignment is not changed")
end)

test("the Hand Override lasts across evaluations and combat without new notices", function()
  local engine = inScholo()
  local hand = { [13] = MARK, [14] = B }
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  local inCombat = { instanceType = "party", instanceID = 289, inCombat = true }
  local r1 = evaluate({ world = inCombat, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  eq(r1.pending, nil)
  local r2 = evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true }, now = 60 }, engine)
  eq(r2.actions, {})
  eq(r2.notices, {})
end)

test("the Hand Override ends when another Situation decides the slot", function()
  local engine = inScholo()
  local hand = { [13] = MARK, [14] = B }
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  local r = evaluate({ world = {}, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true, [A] = true } }, engine)
  eq(r.actions, { { kind = "equip", slot = 13, itemID = A } })
  eq(r.adopted, {}, "the hand item is not adopted into Open World on the way out")
  eq(r.handOverrides, {})
  -- Back in Scholomance the configured item comes back.
  local r2 = evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = { [13] = A, [14] = B },
    bags = { [SEAL] = true, [MARK] = true }, now = 10 }, engine)
  eq(r2.actions, { { kind = "equip", slot = 13, itemID = SEAL } })
end)

test("changing the deciding Assignment ends the Hand Override", function()
  local engine = inScholo()
  local hand = { [13] = MARK, [14] = B }
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  local changed = { UndeadArea = { [13] = RUNE }, OpenWorld = { [13] = A, [14] = B } }
  local r = evaluate({ world = SCHOLO, assignments = changed, equipped = hand, bags = { [SEAL] = true, [RUNE] = true } }, engine)
  eq(r.actions, { { kind = "equip", slot = 13, itemID = RUNE } })
end)

test("putting the configured item back by hand ends the Hand Override", function()
  local engine = inScholo()
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = { [13] = MARK, [14] = B }, bags = { [SEAL] = true } }, engine)
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = { [13] = SEAL, [14] = B }, bags = { [MARK] = true } }, engine)
  -- Same hand item again later: a fresh Hand Override with a fresh notice.
  local r = evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = { [13] = MARK, [14] = B }, bags = { [SEAL] = true } }, engine)
  eq(r.actions, {})
  eq(r.notices, { { kind = "handOverride", slot = 13, itemID = MARK, situation = "UndeadArea" } })
end)

test("our own swap into a Situation is not taken for a Hand Override", function()
  local engine = H.loadCore().Engine.new()
  evaluate({ world = {}, assignments = UNDEAD }, engine)
  local r1 = evaluate({ world = SCHOLO, assignments = UNDEAD, bags = { [SEAL] = true } }, engine)
  eq(r1.actions, { { kind = "equip", slot = 13, itemID = SEAL } })
  local r2 = evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = { [13] = SEAL, [14] = B }, bags = { [A] = true } }, engine)
  eq(r2.handOverrides, {})
  eq(r2.notices, {})
end)

test("the partner slot never takes the item kept by hand", function()
  local assignments = { UndeadArea = { [13] = SEAL, [14] = MARK }, OpenWorld = { [13] = A, [14] = B } }
  local engine = H.loadCore().Engine.new()
  evaluate({ world = SCHOLO, assignments = assignments, equipped = { [13] = SEAL, [14] = RUNE } }, engine)
  -- MARK put into slot 1 by hand; Undead Area wants MARK in slot 2.
  local r = evaluate({ world = SCHOLO, assignments = assignments, equipped = { [13] = MARK, [14] = RUNE }, bags = { [SEAL] = true } }, engine)
  eq(r.handOverrides[13], MARK)
  eq(r.actions, {})
end)

test("ClearHandOverrides brings the configured item back", function()
  local engine = inScholo()
  local hand = { [13] = MARK, [14] = B }
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  engine:ClearHandOverrides()
  local r = evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  eq(r.actions, { { kind = "equip", slot = 13, itemID = SEAL } })
  eq(r.notices, {}, "a cleared Hand Override is not detected again")
end)

test("pausing drops Hand Overrides", function()
  local engine = inScholo()
  local hand = { [13] = MARK, [14] = B }
  evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  evaluate({ paused = true, world = SCHOLO, assignments = UNDEAD, equipped = hand }, engine)
  local r = evaluate({ world = SCHOLO, assignments = UNDEAD, equipped = hand, bags = { [SEAL] = true } }, engine)
  eq(r.actions, { { kind = "equip", slot = 13, itemID = SEAL } })
end)
