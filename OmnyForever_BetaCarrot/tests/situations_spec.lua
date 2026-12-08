local H = require("harness")
local test, eq = H.test, H.eq

local POLE, SWORD, SHIELD, HAT, BOOTS, HELM = 6256, 2001, 2002, 19972, 19969, 2003
local GLOVES_MINING, GLOVES = 3001, 3002
local A, B = 1001, 1002

local function snap(o)
  return {
    paused = false, now = o.now or 100,
    settings = { assignments = o.assignments, order = o.order, situations = o.situations },
    world = o.world or {},
    equipped = o.equipped, bags = o.bags or {}, twoHanded = o.twoHanded or { [POLE] = true },
  }
end
local function evaluate(o, engine)
  engine = engine or H.loadCore().Engine.new()
  return engine:Evaluate(snap(o)), engine
end

print("Fishing")

test("a fishing pole in the Main Hand makes Fishing active and adds the fishing gear", function()
  local r = evaluate({
    world = { fishingPole = true },
    assignments = { Fishing = { [1] = HAT, [8] = BOOTS }, OpenWorld = { [1] = HELM, [16] = SWORD, [17] = SHIELD } },
    equipped = { [1] = HELM, [16] = POLE }, bags = { [HAT] = true, [BOOTS] = true, [SWORD] = true, [SHIELD] = true },
  })
  eq(r.active, { "Fishing", "OpenWorld" })
  eq(r.actions, { { kind = "equip", slot = 1, itemID = HAT }, { kind = "equip", slot = 8, itemID = BOOTS } })
end)

test("while Fishing the pole stays in hand and the Off Hand is left alone", function()
  local r = evaluate({
    world = { fishingPole = true },
    assignments = { Fishing = {}, OpenWorld = { [16] = SWORD, [17] = SHIELD } },
    equipped = { [16] = POLE }, bags = { [SWORD] = true, [SHIELD] = true },
  })
  eq(r.resolved, { [16] = POLE })
  eq(r.actions, {})
end)

test("any Situation with a Fishing Pole Condition keeps the pole in hand when it leaves the Main Hand Unchanged", function()
  local tanaris = { kind = "zone", mapID = 1446, names = { "Tanaris" } }
  local situations = {
    DesertFishing = { name = "Desert fishing", conditions = {
      FishingPole = { negated = false }, Place = { negated = false, values = { tanaris } } } },
    NoPole = { name = "No pole", conditions = { FishingPole = { negated = true } } },
  }
  local function resolved(world)
    return evaluate({
      world = world, situations = situations, order = { "DesertFishing", "NoPole", "OpenWorld" },
      assignments = { DesertFishing = { [1] = HAT }, NoPole = {}, OpenWorld = { [16] = SWORD, [17] = SHIELD } },
      equipped = { [16] = POLE }, bags = { [HAT] = true, [SWORD] = true, [SHIELD] = true },
    }).resolved
  end
  eq(resolved({ fishingPole = true, instanceType = "none", mapID = 1446 }), { [1] = HAT, [16] = POLE })
  eq(resolved({ fishingPole = true, instanceType = "none", mapID = 1429 }), { [16] = SWORD, [17] = SHIELD },
    "outside Tanaris only Open World is active: the sword comes back")
end)

test("taking the pole off ends Fishing and the Open World gear comes back", function()
  local r = evaluate({
    world = { fishingPole = false },
    assignments = { Fishing = { [1] = HAT }, OpenWorld = { [1] = HELM, [16] = SWORD, [17] = SHIELD } },
    equipped = { [1] = HAT, [16] = SWORD }, bags = { [HELM] = true, [SHIELD] = true },
  })
  eq(r.actions, { { kind = "equip", slot = 1, itemID = HELM }, { kind = "equip", slot = 17, itemID = SHIELD } })
end)

test("Main Hand and Off Hand trade one-handed weapons by exchanging the slots", function()
  local r = evaluate({
    assignments = { OpenWorld = { [16] = SWORD, [17] = 2004 } },
    equipped = { [16] = 2004, [17] = SWORD }, twoHanded = {},
  })
  eq(r.actions, { { kind = "swapSlots", slots = { 16, 17 } } })
end)

print("Gathering")

test("a gathering mouseover makes the Gathering Situation active for the Gathering Hold", function()
  local o = {
    assignments = { Mining = { [10] = GLOVES_MINING }, OpenWorld = { [10] = GLOVES } },
    equipped = { [10] = GLOVES }, bags = { [GLOVES_MINING] = true },
    world = { gathering = { kind = "Mining", at = 100 } },
  }
  o.now = 105
  local r = evaluate(o)
  eq(r.active, { "Mining", "OpenWorld" })
  eq(r.actions, { { kind = "equip", slot = 10, itemID = GLOVES_MINING } })
  o.now = 111
  eq(evaluate(o).active, { "OpenWorld" }, "Gathering Hold (10 s) is over")
end)

test("Priority: Fishing > Mining > Herbalism > Skinning > Mounted", function()
  local r = evaluate({
    assignments = {}, equipped = {},
    world = { fishingPole = true, mounted = true, gathering = { kind = "Skinning", at = 100 } },
  })
  eq(r.active, { "Fishing", "Skinning", "Mounted", "OpenWorld" })
  eq(H.loadCore().Situations.ORDER, { "Fishing", "Mining", "Herbalism", "Skinning", "Battleground", "Desert",
    "Mounted", "UndeadArea", "Raid", "Dungeon", "OpenWorld" })
end)

test("tooltip text tells which Gathering Situation a mouseover is", function()
  local S = H.loadCore().Situations
  eq(S.GatheringKind({ "Copper Vein", "Mining" }), "Mining")
  eq(S.GatheringKind({ "Kupferader", "Bergbau" }), "Mining")
  eq(S.GatheringKind({ "Peacebloom", "Herbalism" }), "Herbalism")
  eq(S.GatheringKind({ "Friedensblume", "Kräuterkunde" }), "Herbalism")
  eq(S.GatheringKind({ "Plainstrider", "Level 3 Beast", "Skinnable" }), "Skinning")
  eq(S.GatheringKind({ "Ebenenschreiter", "Kürschnerbar" }), "Skinning")
  eq(S.GatheringKind({ "Rock Elemental", "Requires Mining" }), "Mining")
  eq(S.GatheringKind({ "Mining Pick" }), nil, "the name line alone does not count")
  eq(S.GatheringKind({ "Hogger", "Level 11 Elite" }), nil)
end)

print("Desert")

local CARROT, ROSE = 11122, 274648

test("riding in any Desert area makes Desert active, directly above Mounted", function()
  local function desertBy(world)
    world.mounted = true
    return evaluate({ assignments = {}, equipped = {}, world = world }).active[1] == "Desert"
  end
  for _, mapID in ipairs({ 1411, 1413, 1418, 1419, 1441, 1443, 1446, 1451 }) do
    eq(desertBy({ mapID = mapID }), true, "map ID " .. mapID)
  end
  for _, name in ipairs({ "Durotar", "The Barrens", "Brachland", "Badlands", "Ödland", "Blasted Lands",
    "Verwüstete Lande", "Thousand Needles", "Tausend Nadeln", "Desolace", "Tanaris", "Silithus" }) do
    eq(desertBy({ zoneText = name }), true, name)
  end
  eq(desertBy({ instanceType = "party", instanceID = 209 }), true, "Zul'Farrak by instance ID")
  eq(desertBy({ instanceType = "party", zoneText = "Zul'Farrak" }), true, "Zul'Farrak by name, inside the instance")
  eq(evaluate({ assignments = {}, equipped = {}, world = { mounted = true, mapID = 1446 } }).active,
    { "Desert", "Mounted", "OpenWorld" })
end)

test("Desert needs a mount: on foot, on a flight path or outside the desert it is not active", function()
  eq(evaluate({ assignments = {}, equipped = {}, world = { mapID = 1446 } }).active, { "OpenWorld" })
  eq(evaluate({ assignments = {}, equipped = {}, world = { mounted = true, onTaxi = true, mapID = 1446 } }).active,
    { "OpenWorld" })
  eq(evaluate({ assignments = {}, equipped = {}, world = { mounted = true, mapID = 1434 } }).active,
    { "Mounted", "OpenWorld" }, "Stranglethorn Vale is no desert")
  eq(evaluate({ assignments = {}, equipped = {}, world = { mounted = true, instanceType = "party", instanceID = 70,
    mapID = 1418 } }).active, { "Mounted", "Dungeon", "OpenWorld" }, "Uldaman lies in the Badlands but is no desert")
end)

test("in the desert the Desert Rose joins the Carrot that Mounted keeps in the other Trinket Slot", function()
  local r = evaluate({
    world = { mounted = true, mapID = 1446 },
    assignments = { Desert = { [14] = ROSE }, Mounted = { [13] = CARROT }, OpenWorld = { [13] = A, [14] = B } },
    equipped = { [13] = CARROT, [14] = B }, bags = { [ROSE] = true, [A] = true },
  })
  eq(r.resolved, { [13] = CARROT, [14] = ROSE })
  eq(r.actions, { { kind = "equip", slot = 14, itemID = ROSE } })
end)

print("Battleground")

test("inside a battleground Battleground is active, nowhere else", function()
  local function active(world) return evaluate({ assignments = {}, equipped = {}, world = world }).active end
  eq(active({ instanceType = "pvp" }), { "Battleground", "OpenWorld" })
  eq(active({ instanceType = "arena" }), { "OpenWorld" }, "an arena is no battleground")
  eq(active({ instanceType = "none" }), { "OpenWorld" })
  eq(active({ instanceType = "party" }), { "Dungeon", "OpenWorld" })
  eq(active({ instanceType = "raid" }), { "Raid", "OpenWorld" })
end)

test("riding in a battleground: Battleground is above Mounted, its Unchanged slots fall through to Mounted", function()
  local PVP = 5001
  local function resolved(battleground)
    local r = evaluate({
      world = { mounted = true, instanceType = "pvp" },
      assignments = { Battleground = battleground, Mounted = { [13] = CARROT }, OpenWorld = { [13] = A, [14] = B } },
      equipped = { [13] = A, [14] = B }, bags = { [CARROT] = true, [PVP] = true },
    })
    eq(r.active, { "Battleground", "Mounted", "OpenWorld" })
    return r.resolved
  end
  eq(resolved({}), { [13] = CARROT, [14] = B }, "empty Battleground Assignment: the Carrot still comes")
  eq(resolved({ [14] = PVP }), { [13] = CARROT, [14] = PVP }, "Trinket 1 Unchanged: the Carrot still comes")
  eq(resolved({ [13] = A, [14] = PVP }), { [13] = A, [14] = PVP }, "both Trinket Slots set: the Carrot never comes")
end)

print("Adopting")

test("an item the player puts on by hand is adopted into Open World instead of being pulled off", function()
  local engine = H.loadCore().Engine.new()
  local assignments = { OpenWorld = { [1] = HELM } }
  evaluate({ assignments = assignments, equipped = { [1] = HELM } }, engine)
  local r = evaluate({ assignments = assignments, equipped = { [1] = 2099 }, bags = { [HELM] = true } }, engine)
  eq(r.adopted, { [1] = 2099 })
  eq(r.actions, {})
end)

test("items another Situation assigns are never adopted", function()
  local engine = H.loadCore().Engine.new()
  local assignments = { Fishing = { [1] = HAT }, OpenWorld = { [1] = HELM } }
  evaluate({ assignments = assignments, equipped = { [1] = HELM } }, engine)
  local r = evaluate({ assignments = assignments, equipped = { [1] = HAT }, bags = { [HELM] = true } }, engine)
  eq(r.adopted, {})
  eq(r.actions, { { kind = "equip", slot = 1, itemID = HELM } })
end)

test("the AddOn's own changes are not adopted", function()
  local engine = H.loadCore().Engine.new()
  local assignments = { Mining = { [10] = GLOVES_MINING }, OpenWorld = { [10] = GLOVES } }
  local o = { assignments = assignments, equipped = { [10] = GLOVES }, bags = { [GLOVES_MINING] = true },
    world = { gathering = { kind = "Mining", at = 100 } }, now = 101 }
  evaluate(o, engine) -- issues the mining gloves
  -- Hold over, mining gloves on: they must go back, not be adopted.
  local r = evaluate({ assignments = assignments, equipped = { [10] = GLOVES_MINING }, bags = { [GLOVES] = true },
    world = {}, now = 120 }, engine)
  eq(r.adopted, {})
  eq(r.actions, { { kind = "equip", slot = 10, itemID = GLOVES } })
end)

test("nothing is adopted in slots a higher Situation decides (it is a Hand Override)", function()
  local engine = H.loadCore().Engine.new()
  local assignments = { Mounted = { [13] = 11122 }, OpenWorld = { [13] = A } }
  evaluate({ assignments = assignments, world = { mounted = true }, equipped = { [13] = 11122 } }, engine)
  local r = evaluate({ assignments = assignments, world = { mounted = true }, equipped = { [13] = B },
    bags = { [11122] = true } }, engine)
  eq(r.adopted, {})
  eq(r.handOverrides, { [13] = B })
  eq(r.actions, {})
end)

test("the state between a slot exchange and the following equip is not adopted", function()
  local engine = H.loadCore().Engine.new()
  local assignments = { Mounted = { [13] = 11122 }, OpenWorld = { [13] = A, [14] = B } }
  evaluate({ assignments = assignments, equipped = { [13] = A, [14] = B } }, engine)
  -- Player moved the Carrot to slot 14 by hand, then mounts: exchange + equip B.
  local r1 = evaluate({ assignments = assignments, world = { mounted = true },
    equipped = { [13] = A, [14] = 11122 }, bags = { [B] = true }, now = 200 }, engine)
  eq(r1.actions, { { kind = "swapSlots", slots = { 13, 14 } }, { kind = "equip", slot = 14, itemID = B } })
  -- Only the exchange has happened so far (the adapter stops after it).
  local r2 = evaluate({ assignments = assignments, world = { mounted = true },
    equipped = { [13] = 11122, [14] = A }, bags = { [B] = true }, now = 200.5 }, engine)
  eq(r2.adopted, {})
  eq(r2.actions, { { kind = "equip", slot = 14, itemID = B } })
end)

print("Priority order")

test("the player's order decides the order of the active Situations", function()
  local Situations = H.loadCore().Situations
  local order = { "Dungeon", "Fishing", "Mining", "Herbalism", "Skinning", "Desert", "Mounted",
    "UndeadArea", "Raid", "OpenWorld" }
  eq(Situations.Detect({ mounted = true, instanceType = "party" }, { order = order }, 0),
    { "Dungeon", "Mounted", "OpenWorld" })
  eq(Situations.Detect({ mounted = true, instanceType = "party" }, {}, 0),
    { "Mounted", "Dungeon", "OpenWorld" }, "without a saved order the default Priority applies")
end)
