-- What a Setup is worth: the Gains of its Snacks and the Wipe Cost.
local H = require("harness")
local ns = H.loadCore()
local Gains, Overlap = ns.Gains, ns.Overlap

print("Gains")

local TITANS, SUPREME, MONGOOSE, GREATER_AGI, GIANTS, JUJU_POWER = 13510, 13512, 13452, 9187, 9206, 12451
local SQUID, FLANK, WIZARD_OIL, MANA_OIL, STONE, MANA_POTION, JUJU_MIGHT, FIREWATER = 13928, 250069, 20749, 20748, 12404, 13444, 12460, 12820

local function work(...)
  local rows = {}
  for i, r in ipairs({ ... }) do rows[i] = type(r) == "table" and r or { itemID = r } end
  return Gains.Work(rows)
end

local function parts(result)
  local list = {}
  for i, line in ipairs(result.lines) do list[i] = line.part end
  return list
end

H.test("a Buff's stats are named in a fixed order", function()
  H.eq(Gains.Of(MONGOOSE), { Agi = 25, crit = 2 })
  H.eq(Gains.Text(Gains.Of(MONGOOSE)), "+25 Agility, +2% crit")
  H.eq(Gains.Text({ sp = 150, Int = 4 }), "+4 Intellect, +150 spell damage")
  H.eq(Gains.Text({ sp = 150, Int = 4, crit = 2, mp5 = 12, armor = 450 }, true), "+4 Int, +2% crit, +150 SP, +12 MP5, +450 armor")
  H.eq({ Gains.Of(MANA_POTION), Gains.Text(nil) }, { nil, "" })
end)

H.test("the shipped amounts agree with the stacking list", function()
  for id, own in pairs(Overlap.STATS) do
    for _, stat in ipairs({ "Str", "Agi", "Sta", "Int", "Spi", "crit" }) do
      if type(own[stat]) == "number" then H.eq((Gains.Of(id) or {})[stat], own[stat], "item " .. id .. " " .. stat) end
    end
  end
end)

H.test("flasks stay through death, Well Fed and elixirs do not", function()
  H.eq({ Gains.Keeps(TITANS), Gains.Keeps(SQUID), Gains.Keeps(FLANK), Gains.Keeps(MONGOOSE), Gains.Keeps(JUJU_POWER), Gains.Keeps(1), Gains.Keeps(733) },
    { true, false, false, false, false, false, false })
end)

H.test("a wipe costs one of each Snack whose Buff ends with a death", function()
  local r = work({ itemID = TITANS, price = 900000 }, { itemID = MONGOOSE, price = 30000 }, { itemID = GIANTS, price = 12000 },
    { itemID = SQUID, price = 500 }, { itemID = MANA_POTION, price = 20000 }, { itemID = JUJU_POWER })
  H.eq(parts(r), { "kept", "wipe", "wipe", "wipe", "none", "wipe" })
  H.eq(r.wipe, { cost = 42500, count = 4, unpriced = 1 })
  H.eq(r.full, { cost = 942500, count = 5, unpriced = 1 })
end)

H.test("a Snack only known to give a Buff counts for the wipe, without stats", function()
  local r = work({ itemID = 999001, price = 100, buff = true }, { itemID = 999002, price = 100 })
  H.eq(parts(r), { "wipe", "none" })
  H.eq({ r.wipe.cost, r.full.count, next(r.stats) }, { 100, 1, nil })
end)

H.test("the Gains add up; of two elixirs of one stat the stronger counts", function()
  local r = work(MONGOOSE, GREATER_AGI, GIANTS, JUJU_POWER, TITANS, SQUID)
  H.eq(r.stats, { Agi = 25, Str = 30, crit = 3, hp = 1200 })
  H.eq(Gains.Text(r.stats), "+30 Strength, +25 Agility, +3% crit, +1200 health")
end)

H.test("only the first flask, Well Fed and oil of a Setup count", function()
  local r = work({ itemID = SUPREME, price = 100 }, { itemID = TITANS, price = 100 }, FLANK, SQUID, WIZARD_OIL, MANA_OIL)
  H.eq(parts(r), { "kept", "off", "wipe", "off", "kept", "off" })
  H.eq({ r.lines[2].why, r.lines[4].why, r.lines[6].why },
    { "one flask at a time", "one Well Fed at a time", "one oil or stone on a weapon" })
  H.eq(r.stats, { sp = 186, heal = 36, spcrit = 1, Agi = 20 })
  H.eq(r.full, { cost = 100, count = 3, unpriced = 2 })
end)

H.test("Snacks that don't stack whatever their stat count once", function()
  local r = work(JUJU_MIGHT, FIREWATER)
  H.eq({ parts(r), r.lines[2].why, r.stats }, { { "wipe", "off" }, "one attack power at a time", { ap = 40 } })
end)

H.test("an oil costs one charge, a stone the whole item; neither is lost to a wipe", function()
  local r = work({ itemID = WIZARD_OIL, price = 50000 }, { itemID = MONGOOSE, price = 30000 })
  H.eq({ r.lines[1].price, r.lines[1].part, r.wipe.cost, r.full.cost }, { 10000, "kept", 30000, 40000 })
  H.eq(work({ itemID = STONE, price = 800 }).lines[1], { itemID = STONE, part = "kept", price = 800, uses = 1, stats = { wdmg = 8 } })
end)

H.test("weapon Snacks count one for each weapon held that takes them", function()
  local BOTH = { 16, 17 }
  local INSTANT, DEADLY, CRIPPLING = 8928, 8985, 3776
  local r = work({ itemID = INSTANT, price = 100, slots = BOTH }, { itemID = DEADLY, price = 60, slots = BOTH }, { itemID = CRIPPLING, slots = BOTH },
    { itemID = STONE, price = 10, slots = BOTH })
  H.eq({ parts(r), r.lines[3].why, r.full.cost, r.wipe.count }, { { "kept", "kept", "off", "kept" }, "one imbue on a weapon", 180, 0 })
  H.eq(parts(work({ itemID = INSTANT, slots = { 16 } }, { itemID = DEADLY, slots = { 16 } })), { "kept", "off" })
  H.eq(parts(work({ itemID = INSTANT, slots = {} }, DEADLY)), { "kept", "off" })
end)

H.test("the one stone of a Setup goes on both weapons and is paid twice", function()
  local ELEMENTAL, WEIGHTSTONE = 18262, 12643
  local r = work({ itemID = ELEMENTAL, price = 100, slots = { 16, 17 } })
  H.eq({ r.lines[1].uses, r.full.cost, r.full.count, r.stats }, { 2, 200, 1, { crit = 4 } })
  H.eq(work({ itemID = STONE, slots = { 16, 17 } }).stats, { wdmg = 8 }) -- on each weapon, not 16
  -- A sword and a mace: each its own stone, whichever comes first in the Setup.
  H.eq(work({ itemID = STONE, price = 10, slots = { 16 } }, { itemID = WEIGHTSTONE, price = 20, slots = { 17 } }).full.cost, 30)
  H.eq(parts(work({ itemID = WIZARD_OIL, slots = { 16, 17 } }, { itemID = STONE, slots = { 16 } })), { "kept", "kept" })
end)

H.test("of a scroll and an elixir of one stat the stronger counts", function()
  H.eq(work(10308, 9179).stats, { Int = 25 }) -- Scroll of Intellect IV, Elixir of Greater Intellect
  H.eq(work(954, GIANTS).stats, { Str = 25 }) -- Scroll of Strength
end)

H.test("no Preset has a Snack another one of it takes the slot of", function()
  for _, p in ipairs(ns.Presets.LIST) do
    for _, list in ipairs({ p.raid, p.dungeon or {} }) do
      local rows = {}
      for i, id in ipairs(list) do rows[i] = { itemID = id, slots = { 16, 17 } } end
      for _, line in ipairs(Gains.Work(rows).lines) do H.eq(line.part ~= "off", true, p.class .. " " .. p.spec .. ": " .. line.itemID) end
    end
  end
end)

H.test("a potion with a Buff of a few minutes counts for neither", function()
  local STONESHIELD = 13455
  local r = work({ itemID = STONESHIELD, price = 500, buff = true }, { itemID = MONGOOSE, price = 300 })
  H.eq({ parts(r), r.wipe.cost, r.full.cost, r.stats }, { { "none", "wipe" }, 300, 300, { Agi = 25, crit = 2 } })
  H.eq(r.lines[1].stats, { armor = 2000 })
  for _, id in ipairs({ 6048, 6049, 6050, 6051, 6052, 13456, 13457, 13458, 13459, 13460, 13461, 9224, 250954, 250955 }) do
    H.eq(ns.Known.Time(id) ~= nil and work({ itemID = id, price = 1, buff = true }).lines[1].part, "none", "item " .. id)
  end
end)

H.test("an empty Setup is worth nothing", function()
  local r = work()
  H.eq({ r.wipe.count, r.full.count, Gains.Text(r.stats) }, { 0, 0, "" })
end)

H.test("Twins are the other foods of the very same Well Fed", function()
  local SWIFTSTRIKE, BAT, PAMPLONA, RAPTOR, WOLF_STEAK, NATURAL = 250072, 250067, 250066, 250075, 18045, nil
  H.eq(Gains.Twins(FLANK), { SWIFTSTRIKE })
  H.eq(Gains.Twins(SWIFTSTRIKE), { FLANK })
  H.eq(Gains.Twins(BAT), { PAMPLONA, RAPTOR })
  -- +15 Agility is no Twin of +20, nor is an elixir, a flask or an unknown item one of anything.
  for _, id in ipairs(Gains.Twins(WOLF_STEAK)) do H.eq(Gains.Of(id), { Agi = 15 }) end
  H.eq({ Gains.Twins(MONGOOSE), Gains.Twins(TITANS), Gains.Twins(1) }, { {}, {}, {} })
  for id, b in pairs(Gains.BUFFS) do
    if b.one ~= "food" then H.eq(Gains.Twins(id), {}, "item " .. id) end
    for _, twin in ipairs(Gains.Twins(id)) do H.eq(Gains.Of(twin), Gains.Of(id), "item " .. id) end
  end
end)

H.test("a food and its Twins are one group with one key", function()
  local SWIFTSTRIKE = 250072
  H.eq(Gains.Group(FLANK), { FLANK, SWIFTSTRIKE })
  H.eq(Gains.Group(SWIFTSTRIKE), Gains.Group(FLANK))
  H.eq({ Gains.Key(FLANK), Gains.Key(SWIFTSTRIKE) }, { FLANK, FLANK })
  -- No Twin, no group: an elixir, an unknown item.
  H.eq({ Gains.Group(MONGOOSE), Gains.Group(1) }, {})
  H.eq({ Gains.Key(MONGOOSE), Gains.Key(1) }, { MONGOOSE, 1 })
  for id in pairs(Gains.BUFFS) do
    local group = Gains.Group(id)
    H.eq(group ~= nil, #Gains.Twins(id) > 0, "item " .. id)
    if group then H.eq(Gains.Key(id), group[1], "item " .. id) end
  end
end)
