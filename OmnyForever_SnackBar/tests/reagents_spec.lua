-- Reagents: the shipped list, what a character saved, and which ones show.
local H = require("harness")
local ns = H.loadCore()
local Reagents, Snacks = ns.Reagents, ns.Snacks

print("Reagents")

local ANKH, KINGS, DIVINITY, POWDER, RUNE_T, RUNE_P, FEATHER, SHARD = 17030, 21177, 17033, 17020, 17031, 17032, 17056, 6265
local HOLY, SACRED, MAPLE, IRONWOOD, FLASH, VIAL = 17028, 17029, 17034, 17038, 5140, 8925

local function ids(rows)
  local list = {}
  for i, r in ipairs(rows) do list[i] = r.id end
  return list
end

local function known(...)
  local set = {}
  for _, id in ipairs({ ... }) do set[id] = true end
  return function(id) return set[id] == true end
end

local function row(rows, id)
  for _, r in ipairs(rows) do
    if r.id == id then return r end
  end
end

H.test("each class has its Reagents, a warrior none", function()
  H.eq(ids(Reagents.For("SHAMAN")), { ANKH, 17057, 17058 })
  H.eq(ids(Reagents.For("PALADIN")), { DIVINITY, KINGS })
  H.eq(ids(Reagents.For("MAGE")), { POWDER, RUNE_T, RUNE_P, FEATHER })
  H.eq({ #Reagents.For("WARRIOR"), #Reagents.For("HUNTER"), #Reagents.For(nil) }, { 0, 0, 0 })
  H.eq(Reagents.Entry("WARLOCK", SHARD).stack, 1)
  H.eq(Reagents.Entry("WARLOCK", ANKH), nil)
end)

H.test("every shipped entry is whole", function()
  for class, list in pairs(Reagents.LIST) do
    local seen = {}
    for _, e in ipairs(list) do
      H.eq({ type(e.id), type(e.stack), e.stack >= 1, #e.uses >= 1, seen[e.id] }, { "number", "number", true, true, nil }, class .. " " .. tostring(e.id))
      seen[e.id] = true
      for _, use in ipairs(e.uses) do
        H.eq({ type(use[1]), type(use[2]), use[3] >= 1, use[4] >= 1 }, { "number", "string", true, true }, class .. " " .. e.id)
      end
    end
  end
end)

H.test("Show at starts at a fifth of a stack, at least 1", function()
  H.eq(Reagents.DefaultShowAt(Reagents.Entry("PALADIN", KINGS)), 20)
  H.eq(Reagents.DefaultShowAt(Reagents.Entry("SHAMAN", ANKH)), 1)
  H.eq(Reagents.DefaultShowAt(Reagents.Entry("PRIEST", SACRED)), 4)
  H.eq(Reagents.DefaultShowAt(Reagents.Entry("WARLOCK", SHARD)), 2)
end)

H.test("on by default: the Reagents of the highest rank the character knows", function()
  -- Rebirth rank 1 (20484) and rank 5 (20748) known: only the Ironwood Seed.
  H.eq(Reagents.DefaultOn("DRUID", known(20484, 20748)), { [IRONWOOD] = true })
  H.eq(Reagents.DefaultOn("DRUID", known(20484)), { [MAPLE] = true })
  -- Prayer of Fortitude rank 1 only: the Holy Candle; with rank 2 the Sacred one.
  H.eq(Reagents.DefaultOn("PRIEST", known(21562)), { [HOLY] = true })
  H.eq(Reagents.DefaultOn("PRIEST", known(21562, 21564)), { [SACRED] = true })
  H.eq(Reagents.DefaultOn("PRIEST", known()), {})
end)

H.test("poison materials and utility Reagents start off", function()
  local all = function() return true end
  local rogue = Reagents.DefaultOn("ROGUE", all)
  H.eq({ rogue[FLASH], rogue[5530], rogue[VIAL] }, { true, true, nil })
  H.eq(Reagents.DefaultOn("MAGE", all)[FEATHER], nil)
  H.eq(Reagents.DefaultOn("SHAMAN", all), { [ANKH] = true })
end)

H.test("a Reagent is low at or below Show at, also at 0", function()
  local on = { [KINGS] = true }
  local function low(count) return row(Reagents.Rows("PALADIN", {}, { [KINGS] = count }, on), KINGS).low end
  H.eq({ low(21), low(20), low(19), low(0), low(nil) }, { false, true, true, true, true })
end)

H.test("the player's switch and numbers win over the shipped ones", function()
  local saved = {}
  H.eq({ Reagents.SetOn(saved, DIVINITY, true), Reagents.SetOn(saved, KINGS, false), Reagents.SetOn(saved, KINGS, "no") }, { true, true, false })
  H.eq({ Reagents.SetShowAt(saved, KINGS, 40), Reagents.SetWant(saved, KINGS, "100"), Reagents.SetShowAt(saved, DIVINITY, 0) }, { true, true, true })
  local rows = Reagents.Rows("PALADIN", saved, { [KINGS] = 30, [DIVINITY] = 1 }, { [KINGS] = true })
  local k, d = row(rows, KINGS), row(rows, DIVINITY)
  H.eq({ k.on, k.showAt, k.shipped, k.want, k.low, k.count }, { false, 40, 20, 100, true, 30 })
  H.eq({ d.on, d.showAt, d.low, d.want }, { true, 0, false, nil })
  -- clearing goes back to the shipped number
  H.eq({ Reagents.SetShowAt(saved, KINGS, ""), Reagents.SetWant(saved, KINGS, 0) }, { true, true })
  k = row(Reagents.Rows("PALADIN", saved, {}, {}), KINGS)
  H.eq({ k.showAt, k.want }, { 20, nil })
end)

H.test("numbers out of range are refused or fitted", function()
  local saved = {}
  H.eq({ Reagents.SetShowAt(saved, ANKH, -1), Reagents.SetShowAt(saved, ANKH, "x"), Reagents.SetWant(saved, ANKH, -3) }, { false, false, false })
  H.eq({ Reagents.SetShowAt(saved, ANKH, 2.9), Reagents.SetWant(saved, ANKH, 123456) }, { true, true })
  H.eq(saved[ANKH], { showAt = 2, want = Reagents.MAX })
end)

H.test("Soul Shards take no Want", function()
  local saved = {}
  H.eq(Reagents.SetWant(saved, SHARD, 10), false)
  local r = row(Reagents.Rows("WARLOCK", saved, { [SHARD] = 2 }, { [SHARD] = true }), SHARD)
  H.eq({ r.canWant, r.want, r.low, r.showAt }, { false, nil, true, 2 })
end)

H.test("broken saved values are repaired", function()
  local saved = { [ANKH] = { on = "yes", showAt = -2, want = "5" }, [KINGS] = "x", bad = { on = true }, [SHARD] = { want = 9, on = true }, [FLASH] = {} }
  H.eq(Reagents.Clean(saved), { [ANKH] = { want = 5 }, [SHARD] = { on = true } })
  H.eq(Reagents.Clean(nil), {})
end)

H.test("the Strip shows what is on, low and not Dismissed", function()
  local rows = Reagents.Rows("MAGE", {}, { [POWDER] = 2, [RUNE_T] = 9, [RUNE_P] = 0, [FEATHER] = 0 }, { [POWDER] = true, [RUNE_T] = true, [RUNE_P] = true })
  H.eq(ids(Reagents.Shown(rows)), { POWDER, RUNE_P })
  H.eq(ids(Reagents.Shown(rows, { [POWDER] = true })), { RUNE_P })
  H.eq(ids(Reagents.Shown(rows, {})), { POWDER, RUNE_P })
end)

H.test("a Reagent names the spells that use it, each once", function()
  H.eq(Reagents.SpellNames(row(Reagents.Rows("PRIEST"), SACRED)), { "Prayer of Fortitude", "Prayer of Shadow Protection", "Prayer of Spirit" })
  H.eq(Reagents.SpellNames(row(Reagents.Rows("SHAMAN"), ANKH)), { "Reincarnation" })
end)

H.test("the store keeps a character's Reagents apart from its Setups", function()
  local store = Snacks.Open({})
  H.eq(store:Reagents("Ann Bee"), nil)
  local saved = store:Reagents("Ann Bee", true)
  Reagents.SetOn(saved, ANKH, true)
  H.eq(store:Reagents("Ann Bee"), { [ANKH] = { on = true } })
  H.eq(#store:Setups("Ann Bee"), 1)
  H.eq(store:Reagents("Someone Else"), nil)
end)

H.test("the Strip's own place is kept and repaired, and it starts beside the Bar", function()
  local db = {}
  local store = Snacks.Open(db)
  local ME = "Ann Bee"
  H.eq({ store:ReagentsDocked(ME), store:StripPosition(ME) }, { true })
  db.reagentsPosition = { point = "TOP", x = 1, y = 2 } -- an older build's, for every Setup
  store:NewSetup(ME)
  H.eq(store:StripPosition(ME, 1), { point = "TOP", relPoint = "TOP", x = 1, y = 2 })
  store:SetStripPosition(ME, { point = "LEFT", x = 5 }, 1)
  H.eq(store:StripPosition(ME, 1), { point = "LEFT", relPoint = "LEFT", x = 5, y = 0 })
  H.eq(store:StripPosition(ME, 2).point, "TOP")
  store:SetStripPosition(ME, nil, 1) -- the default place, not the older one
  H.eq({ store:StripPosition(ME, 1), db.reagentsPosition.point }, { nil, "TOP" })
  db.reagentsPosition = { point = 3 }
  H.eq(store:StripPosition(ME, 2), nil)
  store:SetReagentsDocked(ME, false, 0)
  H.eq({ store:ReagentsDocked(ME, 0), store:ReagentsDocked(ME, 1), store:ReagentsDocked(ME, 2) }, { false, true, true })
end)

H.test("each Setup shows its own Reagents, starting with what the character had", function()
  local store, ME = Snacks.Open({}), "Ann Bee"
  store:Reagents(ME, true)[ANKH] = { on = true, want = 5 }
  local function on(i) return row(Reagents.Rows("SHAMAN", store:Reagents(ME), {}, {}, nil, store:ReagentsOn(ME, i)), ANKH).on end
  H.eq({ on(nil), on(0) }, { true, true })
  store:RemoveReagent(ME, ANKH, 1)
  H.eq({ on(1), on(0) }, { false, true })
  store:NewSetup(ME) -- copies the Bars, and the Reagents with them
  H.eq({ on(1), on(2) }, { false, false })
  store:ReagentsOn(ME, 1, true)[ANKH] = true
  H.eq({ on(1), on(2) }, { true, false })
  H.eq({ store:Removed(ME, 1), store:Removed(ME, 2).reagent }, { nil, ANKH })
  store:Undo(ME, 2)
  H.eq({ on(2), store:ReagentsOn(ME, 2)[ANKH], store:Removed(ME, 2) }, { true })
  H.eq(store:Reagents(ME)[ANKH], { on = true, want = 5 })
end)

H.test("a Reagent of which no spell is learned is marked and kept off the Strip", function()
  local function row(id, uses, more)
    local r = { id = id, itemID = id, uses = uses, on = true, low = true }
    for k, v in pairs(more or {}) do r[k] = v end
    return r
  end
  local two = { { 21564, "Prayer of Fortitude", 2 }, { 27683, "Prayer of Shadow Protection", 1 } }
  local levels = { [21564] = 60, [27683] = 56 }
  local known = {}
  local function isKnown(id) return known[id] or false end
  local rows = { row(1, two), row(2, {}, { ammo = 1 }), row(3, two, { make = true }) }
  Reagents.MarkUnlearned(rows, isKnown, function(id) return levels[id] end)
  H.eq({ rows[1].unlearned, rows[2].unlearned, rows[3].unlearned }, { { name = "Prayer of Shadow Protection", level = 56 } })
  H.eq(Reagents.UseText(rows[1]), "Not learned yet: Prayer of Shadow Protection, level 56")
  H.eq(#Reagents.Shown(rows), 2)
  known[21564] = true -- one of them is enough
  Reagents.MarkUnlearned(rows, isKnown, function() end)
  H.eq({ rows[1].unlearned, #Reagents.Shown(rows) }, { nil, 3 })
  Reagents.MarkUnlearned(rows, function() return nil end, function() end) -- the client does not tell
  H.eq(rows[1].unlearned, nil)
end)

H.test("ammunition: a row for each kind, the one in the slot followed by a hunter", function()
  local ROUGH, SHARP = 2512, 2515
  local function rows(class, saved, ammo, counts)
    ammo.list = { SHARP, ROUGH }
    return Reagents.Rows(class, saved, counts or {}, {}, ammo)
  end
  local r = rows("HUNTER", nil, { slot = ROUGH }, { [ROUGH] = 200, [SHARP] = 900 })
  H.eq({ r[1].id, r[1].on, r[2].id, r[2].on, r[2].low, r[2].showAt, r[2].slotted, r[2].count }, { SHARP, false, ROUGH, true, true, 200, true, 200 })
  r = rows("HUNTER", nil, { slot = ROUGH, loose = SHARP }, { [ROUGH] = 100, [SHARP] = 900 })
  H.eq({ r[1].on, r[1].low, r[1].loose, r[2].on }, { true, true, true, false }) -- the one to equip, however many
  r = rows("ROGUE", nil, { slot = ROUGH })
  H.eq({ r[1].on, r[2].on }, { false, false })
  H.eq(#Reagents.Rows("HUNTER", nil, {}, {}), 0)
  r = rows("HUNTER", { [ROUGH] = { on = true, want = 50 }, [SHARP] = { on = true, showAt = 7 } }, { slot = SHARP })
  H.eq({ r[1].showAt, r[1].want, r[2].on, r[2].want }, { 7, nil, true, 50 })
  H.eq({ Reagents.UseText(r[1]), Reagents.UseText(r[2]) }, { "In your ammo slot", "+1.5 damage per second" })
end)

H.test("the numbers of the one ammunition row of older builds go to the kind in the slot", function()
  local saved = { [0] = { on = true, showAt = 200, want = 400, fill = true } }
  Reagents.MoveAmmo(saved, nil)
  H.eq(saved[0].want, 400)
  Reagents.MoveAmmo(saved, 2515)
  H.eq(saved, { [0] = { fill = true }, [2515] = { on = true, showAt = 200, want = 400 } })
  saved = { [0] = { want = 400 }, [2515] = { want = 5 } }
  Reagents.MoveAmmo(saved, 2515)
  H.eq(saved, { [2515] = { want = 5 } })
end)

-- Auto-buy: a vendor row, a wanted Reagent and bags with `n` empty slots.
local function sold(index, id, price, bundle, stack, more)
  local v = { index = index, itemID = id, price = price, bundle = bundle, stack = stack }
  for k, x in pairs(more or {}) do v[k] = x end
  return v
end
local function wanted(id, want, count) return { id = id, itemID = id, buy = true, canWant = true, want = want, count = count } end
local function empty(n) local s = {} for i = 1, n do s[i] = {} end return s end
local function calls(plan)
  local list = {}
  for i, b in ipairs(plan.buys) do list[i] = b.index .. "x" .. b.n .. "=" .. b.cost end
  return table.concat(list, " ")
end
local function left(plan)
  local list = {}
  for i, m in ipairs(plan.missing) do list[i] = m.n .. " " .. m.why end
  return table.concat(list, " ")
end
local SYMBOL = 21177

H.test("Auto-buy fills up to exactly the Want, part of a bundle too, one full stack a call", function()
  local vendor = { sold(1, ANKH, 1000, 1, 5), sold(2, SYMBOL, 300, 20, 100) }
  local plan = Reagents.BuyPlan(vendor, { wanted(ANKH, 12, 3), wanted(SYMBOL, 200, 55) }, 1e6, { normal = empty(10) })
  H.eq(calls(plan), "1x5=5000 1x4=4000 2x100=1500 2x45=675")
  H.eq(left(plan), "")
end)

H.test("Auto-buy buys nothing without a Want, when not ticked, or with enough", function()
  local vendor, bags = { sold(1, ANKH, 1000, 1, 5) }, { normal = empty(10) }
  local off = wanted(ANKH, 10, 0)
  off.buy = false
  for _, r in ipairs({ wanted(ANKH, nil, 0), wanted(ANKH, 5, 5), wanted(ANKH, 5, 9), wanted(SYMBOL, 9, 0), off }) do
    local plan = Reagents.BuyPlan(vendor, { r }, 1e6, bags)
    H.eq({ #plan.buys, #plan.missing }, { 0, 0 })
  end
end)

H.test("Auto-buy keeps within money, bag space and stock, and says what is left out", function()
  local function plan(money, slots, more, r)
    return Reagents.BuyPlan({ sold(1, ANKH, 1000, 1, 5, more) }, { r or wanted(ANKH, 10, 0) }, money, { normal = slots })
  end
  local p = plan(3500, empty(10))
  H.eq({ calls(p), left(p) }, { "1x3=3000", "7 money" })
  p = plan(1e6, { {}, { itemID = ANKH, count = 3 }, { itemID = SYMBOL, count = 1 } }, nil, wanted(ANKH, 13, 3))
  H.eq({ calls(p), left(p) }, { "1x2=2000 1x5=5000", "3 space" })
  p = plan(1e6, empty(10), { stock = 2 })
  H.eq({ calls(p), left(p) }, { "1x2=2000", "8 stock" })
  p = plan(1e6, empty(10), { other = true })
  H.eq({ calls(p), left(p) }, { "", "10 other" })
  p = plan(1e6, empty(10), { barred = true })
  H.eq({ calls(p), left(p) }, { "", "10 barred" })
  -- Money and slots spent on the first are gone for the second.
  p = Reagents.BuyPlan({ sold(1, ANKH, 1000, 1, 5), sold(2, SYMBOL, 300, 20, 100) },
    { wanted(ANKH, 5, 0), wanted(SYMBOL, 100, 0) }, 1e6, { normal = empty(1) })
  H.eq({ calls(p), left(p) }, { "1x5=5000", "100 space" })
end)

H.test("Fill ammo bag buys what the ammo bag takes, other ammunition counting as taken", function()
  local ARROW = 2512
  local quiver = { { itemID = ARROW, count = 150 }, { itemID = 2515, count = 10 }, {}, {} }
  H.eq(Reagents.AmmoBagRoom(quiver, ARROW, 200), 450)
  H.eq(Reagents.AmmoBagRoom({}, ARROW, 200), 0)
  local r = { id = 0, itemID = ARROW, ammo = true, buy = true, canWant = true, want = 5000, count = 150, fill = true }
  local plan = Reagents.BuyPlan({ sold(3, ARROW, 10, 200, 200) }, { r }, 1e6, { normal = empty(10), arrows = quiver })
  H.eq({ calls(plan), left(plan) }, { "3x50=3 3x200=10 3x200=10", "" })
  -- By number they go to the other bags too once the quiver is full.
  r.fill, r.want = false, 950
  plan = Reagents.BuyPlan({ sold(3, ARROW, 10, 200, 200) }, { r }, 1e6, { normal = empty(1), arrows = quiver })
  H.eq({ calls(plan), left(plan) }, { "3x50=3 3x200=10 3x200=10 3x200=10", "150 space" })
  -- Bullets find no room in a quiver.
  local BULLET = 2516
  local b = { id = 0, itemID = BULLET, ammo = true, buy = true, canWant = true, want = 900, count = 0 }
  plan = Reagents.BuyPlan({ sold(4, BULLET, 10, 200, 200) }, { b }, 1e6, { normal = empty(1), arrows = empty(6) })
  H.eq({ calls(plan), left(plan) }, { "4x200=10", "700 space" })
  b.fill = true
  plan = Reagents.BuyPlan({ sold(4, BULLET, 10, 200, 200) }, { b }, 1e6, { normal = empty(9), arrows = empty(6), bullets = empty(1) })
  H.eq({ calls(plan), left(plan) }, { "4x200=10", "" })
end)

H.test("Fill ammo bag is kept for ammunition only and offered with an ammo bag on", function()
  local saved = { [ANKH] = { fill = true }, [0] = { fill = "x" } }
  H.eq(Reagents.Clean(saved), {})
  H.eq({ Reagents.SetFill(saved, true), Reagents.SetFill(saved, 1) }, { true, false })
  local function first(bag) return Reagents.Rows("HUNTER", saved, {}, {}, { list = { 2512 }, slot = 2512, bag = bag })[1] end
  H.eq({ first(true).canFill, first(true).fill, first(false).canFill, first(false).fill }, { true, true, false, false })
end)

H.test("the chat line of Auto-buy goes by what the bags got", function()
  local plan = { buys = { { index = 1, itemID = ANKH, n = 5, cost = 5000 }, { index = 1, itemID = ANKH, n = 5, cost = 5000 } }, missing = {} }
  local function text(bought) return Reagents.BuyText(plan, bought, function() return "Ankh" end, tostring) end
  H.eq(text({ [ANKH] = 10 }), "Bought 10 Ankh for 10000.")
  H.eq(text({ [ANKH] = 5 }), "Bought 5 Ankh for 5000. Not bought: 5 Ankh (the game did not sell it).")
  H.eq(text({ closed = true }), "Not bought: 10 Ankh (the vendor closed).")
  H.eq(Reagents.BuyText({ buys = {}, missing = {} }, {}, tostring, tostring), nil)
end)

H.test("Fill ammo bag goes to the strongest ticked kind sold, and says when the bag is full of others", function()
  local ROUGH, SHARP, RAZOR = 2512, 2515, 3030
  local function row(id, count) return { id = id, itemID = id, ammo = 1, buy = true, canWant = true, want = 900, count = count, fill = true } end
  local vendor = { sold(1, ROUGH, 10, 200, 200), sold(2, SHARP, 50, 200, 200) }
  local rows = { row(RAZOR, 0), row(SHARP, 0), row(ROUGH, 0) }
  local plan = Reagents.BuyPlan(vendor, rows, 1e6, { normal = empty(5), arrows = empty(2) })
  H.eq({ calls(plan), left(plan) }, { "2x200=50 2x200=50", "" })
  plan = Reagents.BuyPlan(vendor, rows, 1e6, { normal = empty(5), arrows = { { itemID = ROUGH, count = 200 } } })
  H.eq({ calls(plan), left(plan) }, { "", "0 full" })
  H.eq(Reagents.BuyText(plan, {}, function() return "Sharp Arrow" end, tostring), "Not bought: Sharp Arrow (your ammo bag is full).")
end)

H.test("Always upgrade: stronger ammunition sold takes over from the strongest one bought", function()
  local ROUGH, SHARP, RAZOR = 2512, 2515, 3030
  local function rows(saved, counts, bag)
    return Reagents.Rows("ROGUE", saved, counts or {}, {}, { list = { RAZOR, SHARP, ROUGH }, slot = ROUGH, bag = bag })
  end
  local vendor = { sold(1, ROUGH, 10, 200, 200), sold(2, SHARP, 50, 200, 200), sold(3, RAZOR, 90, 200, 200) }
  local saved = { [ROUGH] = { buy = true, showAt = 50, want = 400 } }
  local up = Reagents.Upgrade(rows(saved), vendor, 24)
  H.eq({ up.from, up.to, up.showAt, up.want }, { ROUGH, SHARP, 50, 400 }) -- Razor needs level 25
  H.eq(Reagents.Upgrade(rows(saved), vendor, 25).to, RAZOR)
  H.eq(Reagents.Upgrade(rows(saved), vendor, 9), nil)
  H.eq(Reagents.Upgrade(rows(saved), { vendor[1] }, 60), nil)
  H.eq(Reagents.Upgrade(rows({ [ROUGH] = { buy = true } }), vendor, 60), nil) -- no Want: nothing is bought
  H.eq(Reagents.Upgrade(rows({ [ROUGH] = { want = 400 } }), vendor, 60), nil) -- not ticked
  H.eq(Reagents.Upgrade(rows({ [RAZOR] = { buy = true, want = 1 }, [ROUGH] = { buy = true, want = 400 } }), vendor, 60), nil)
  H.eq(Reagents.Upgrade(rows({ [0] = { fill = true }, [ROUGH] = { buy = true } }, {}, true), vendor, 10).to, SHARP)
  saved[SHARP] = { buy = false, want = 1000 }
  H.eq(Reagents.Upgrade(rows(saved), vendor, 10).want, 1000) -- its own number holds
  saved[SHARP] = nil
  -- Bought: the numbers go over, the old kind keeps its own.
  local plan = Reagents.BuyPlan(vendor, up.rows, 1e6, { normal = empty(5) })
  H.eq({ calls(plan), Reagents.UpgradeResult(plan, up) }, { "2x200=50 2x200=50", "buys" })
  Reagents.ApplyUpgrade(saved, up)
  H.eq(saved, { [ROUGH] = { buy = false, showAt = 50, want = 400 }, [SHARP] = { buy = true, want = 400 } })
  -- Shown as well: Show and Show at go over too.
  saved = { [ROUGH] = { on = true, buy = true, showAt = 50, want = 400 } }
  Reagents.ApplyUpgrade(saved, Reagents.Upgrade(rows(saved), vendor, 24))
  H.eq(saved, { [ROUGH] = { on = false, buy = false, showAt = 50, want = 400 }, [SHARP] = { on = true, buy = true, showAt = 50, want = 400 } })
  -- In every Setup that shows the old one, and only there.
  saved = { [ROUGH] = { buy = true, showAt = 50, want = 400 } }
  local setups = { { [ROUGH] = true }, {}, { [ROUGH] = false } }
  Reagents.ApplyUpgrade(saved, Reagents.Upgrade(rows(saved), vendor, 24), setups)
  H.eq(setups, { { [ROUGH] = false, [SHARP] = true }, {}, { [ROUGH] = false } })
  H.eq(saved[SHARP], { buy = true, showAt = 50, want = 400 })
  saved = { [ROUGH] = { on = true, buy = true, want = 400 } }
  setups = { { [ROUGH] = true }, {}, { [ROUGH] = false } }
  Reagents.ApplyUpgrade(saved, Reagents.Upgrade(rows(saved), vendor, 24), setups)
  H.eq(setups, { { [ROUGH] = false, [SHARP] = true }, { [ROUGH] = false, [SHARP] = true }, { [ROUGH] = false, [SHARP] = false } })
  -- No money or room: not now. Enough of it already: at once.
  H.eq(Reagents.UpgradeResult(Reagents.BuyPlan(vendor, up.rows, 0, { normal = empty(5) }), up), nil)
  H.eq(Reagents.UpgradeResult(Reagents.BuyPlan(vendor, up.rows, 1e6, { normal = {} }), up), nil)
  up = Reagents.Upgrade(rows({ [ROUGH] = { buy = true, want = 400 } }, { [SHARP] = 500 }), vendor, 10)
  H.eq(Reagents.UpgradeResult(Reagents.BuyPlan(vendor, up.rows, 0, { normal = {} }), up), "has")
end)

H.test("ammunition no vendor sells says so, has no Auto-buy, and is looked up at the auction house", function()
  local SHARP, FEATHERED, DOOMSHOT = 2515, 3464, 12654
  local function rows(saved, slot) return Reagents.Rows("ROGUE", saved, {}, {}, { list = { DOOMSHOT, FEATHERED, SHARP, 999 }, slot = slot }) end
  local r = rows({}, FEATHERED)
  H.eq({ r[1].unsold, r[2].unsold, r[3].unsold, r[4].unsold }, { true, true, false, false })
  H.eq({ r[1].canBuy, r[2].canBuy, r[3].canBuy, r[4].canBuy, r[2].canWant, r[3].buy }, { false, false, true, true, true, false })
  H.eq({ Reagents.UseText(r[1]), Reagents.UseText(r[2]), Reagents.UseText(r[3]) },
    { "+20 damage per second, not sold", "In your ammo slot, from the auction house", "+3.5 damage per second" })
  local list = {}
  for _, row in ipairs(Reagents.ForAuction(rows({ [FEATHERED] = { on = false, want = 5 }, [DOOMSHOT] = { want = 5 }, [SHARP] = { want = 5 } }))) do list[#list + 1] = row.id end
  H.eq(list, { FEATHERED }) -- shown or not
  H.eq(#Reagents.ForAuction(rows({ [FEATHERED] = { on = true } })), 0)
  -- A vendor that sells it all the same: an upgrade buys it, and its box is there from then on.
  local saved = { [SHARP] = { buy = true, want = 200 } }
  local vendor = { sold(1, FEATHERED, 10, 200, 200) }
  Reagents.ApplyUpgrade(saved, Reagents.Upgrade(rows(saved), vendor, 1))
  r = rows(saved)
  H.eq({ r[2].buy, r[2].canBuy, r[2].want, calls(Reagents.BuyPlan(vendor, r, 1e6, { normal = empty(5) })) }, { true, true, 200, "1x200=10" })
end)

H.test("Auto-buy is ticked for each Reagent; Soul Shards take none", function()
  local saved = {}
  H.eq({ Reagents.SetBuy(saved, ANKH, true), Reagents.SetBuy(saved, ANKH, "x"), Reagents.SetBuy(saved, Reagents.SOUL_SHARD, true) }, { true, false, false })
  H.eq(saved, { [ANKH] = { buy = true } })
  saved[ANKH].buy = 1
  H.eq(Reagents.Clean(saved), {})
end)

H.test("what the one Auto-buy switch of older builds bought keeps being bought, nothing else", function()
  local ROUGH, SHARP, FEATHERED = 2512, 2515, 3464
  local function move(saved, defaultOn, slot, bag)
    Reagents.MoveAutoBuy(saved, Reagents.Rows("SHAMAN", saved, {}, defaultOn, { list = { FEATHERED, SHARP, ROUGH }, slot = slot, bag = bag }))
    return saved
  end
  H.eq(move({ [ANKH] = { want = 5 } }, { [ANKH] = true }), { [ANKH] = { want = 5, buy = true } }) -- shown from the start
  H.eq(move({ [ANKH] = { want = 5, on = false }, [SHARP] = { on = true } }, {}), { [ANKH] = { want = 5, on = false }, [SHARP] = { on = true } })
  H.eq(move({ [SHARP] = { on = true, want = 9 }, [FEATHERED] = { on = true, want = 9 }, [2519] = { on = true, want = 9 } }, {}),
    { [SHARP] = { on = true, want = 9, buy = true }, [FEATHERED] = { on = true, want = 9 }, [2519] = { on = true, want = 9, buy = true } }) -- 2519: with the gun not worn
  H.eq(move({ [0] = { fill = true }, [ROUGH] = { on = true } }, {}, nil, true), { [0] = { fill = true }, [ROUGH] = { on = true, buy = true } })
  H.eq(move({ [ROUGH] = { on = true, want = 9, buy = false } }, {}), { [ROUGH] = { on = true, want = 9, buy = false } })
end)

H.test("the store moves the old switch once for each character that has Reagents from then", function()
  local db = { settings = { autoBuy = true }, characters = { Old = { reagents = {} } } }
  local store = ns.Snacks.Open(db)
  H.eq({ store:AutoBuyToMove("Old"), store:AutoBuyToMove("New") }, { true, false })
  store:Reagents("New", true)
  store:SetAutoBuyMoved("Old")
  H.eq({ store:AutoBuyToMove("Old"), store:AutoBuyToMove("New") }, { false, false })
  store = ns.Snacks.Open({ characters = { Old = { reagents = {} } } })
  H.eq(store:AutoBuyToMove("Old"), false)
end)

H.test("the ammunition listed, to equip and to swap to", function()
  local ROUGH, SHARP, RAZOR, FEATHERED = 2512, 2515, 3030, 3464
  local bags = { [ROUGH] = 10, [SHARP] = 5, [RAZOR] = 1, [2519] = 50 }
  local function count(id) return bags[id] or 0 end
  H.eq(Reagents.AmmoList(false, 10, count, nil), { FEATHERED, RAZOR, SHARP, ROUGH }) -- the Razor Arrow only as it is carried
  H.eq(Reagents.AmmoList(false, 9, function() return 0 end, 999), { FEATHERED, ROUGH, 999 })
  local all = Reagents.AmmoList(false, 60, function() return 0 end)
  H.eq({ #all, all[1] }, { 10, 274387 })
  for _, id in ipairs(all) do H.eq(id ~= 10579, true) end
  local list = Reagents.CarriedAmmo(false, 10, Reagents.AmmoList(false, 10, count), count)
  H.eq(list, { SHARP, ROUGH })
  H.eq(Reagents.BetterAmmo(false, list, ROUGH, 10), SHARP)
  H.eq(Reagents.BetterAmmo(false, list, SHARP, 5), nil)
  H.eq(Reagents.BetterAmmo(false, { ROUGH }, SHARP, 5), nil)
  H.eq(Reagents.BetterAmmo(false, { ROUGH }, SHARP, 0), ROUGH)
  H.eq(Reagents.BetterAmmo(false, { ROUGH }, nil, 0), ROUGH)
  H.eq(Reagents.BetterAmmo(false, { ROUGH }, 999, 5), nil) -- one the list does not know is left as it is
  H.eq(Reagents.BetterAmmo(false, {}, SHARP, 0), nil)
  H.eq(Reagents.NextAmmo({ RAZOR, SHARP, ROUGH }, SHARP), ROUGH)
  H.eq(Reagents.NextAmmo({ RAZOR, SHARP, ROUGH }, ROUGH), RAZOR)
  H.eq(Reagents.NextAmmo({ ROUGH }, SHARP), ROUGH)
  H.eq(Reagents.NextAmmo({ ROUGH }, ROUGH), nil)
  H.eq(Reagents.NextAmmo({}, nil), nil)
end)

H.test("what another addon buys too clashes, and is held back", function()
  local rows = {
    { id = ANKH, itemID = ANKH, buy = true, want = 6 },
    { id = 17057, itemID = 17057, buy = true }, -- no Want: Auto-buy buys none
    { id = 17058, itemID = 17058, buy = false, want = 5 },
  }
  local goods = { { key = ANKH, keep = 5 }, { key = 17057, keep = 10 }, { key = 17058, keep = 10 } }
  local clashes = Reagents.Clashes(rows, goods)
  H.eq(clashes, { { itemID = ANKH, want = 6, key = ANKH, keep = 5 } })
  H.eq(Reagents.Clashes(rows, {}), {})
  local held = Reagents.HoldClashes(rows, clashes)
  H.eq({ held[1].buy, held[1].want, rows[1].buy, held[2] == rows[2] }, { false, 6, true, true })
end)

H.test("its ammunition is any kind of arrow or bullet", function()
  local rows = {
    { id = 2515, itemID = 2515, ammo = 3, buy = true, want = 400 },
    { id = 2512, itemID = 2512, ammo = 1, buy = true, fill = true, want = 200 },
    { id = ANKH, itemID = ANKH, buy = true, want = 6 },
  }
  H.eq(Reagents.Clashes(rows, { { key = Reagents.AMMO, keep = 1000 } }), {
    { itemID = 2515, want = 400, key = Reagents.AMMO, keep = 1000 }, { itemID = 2512, key = Reagents.AMMO, keep = 1000 } })
end)

H.test("what a Reagent costs: what is to buy, else the price of one; ammunition of 200", function()
  local function money(copper) return copper .. "c" end
  local function text(r, price) return { Reagents.CostText(r, price, money) } end
  local ankh = { itemID = ANKH, canWant = true, want = 5, count = 2, bank = 9 }
  H.eq(text(ankh, 2000), { "6000c", true })
  ankh.count = 5
  H.eq(text(ankh, 2000), { "2000c each", false })
  H.eq(text({ itemID = 17057, unsold = true, canWant = true, count = 0, bank = 0 }, nil), { "no price", false })
  H.eq(text({ itemID = 2512, ammo = 1.5, canWant = true, want = 100, count = 100, bank = 0 }, 10 / 200), { "10c per 200", false })
  H.eq(text({ itemID = 2512, ammo = 1.5, canWant = true, want = 300, count = 0, bank = 0 }, 10 / 200), { "15c", true })
  H.eq(text({ itemID = SHARD, count = 3, bank = 0 }, nil), { "-", false })
  -- Every one a vendor sells has a price from the client's data.
  for _, list in pairs(Reagents.LIST) do
    for _, e in ipairs(list) do
      H.eq(Reagents.VENDOR_PRICE[e.id] ~= nil, not Reagents.IsUnsold(e.id) and e.id ~= SHARD)
    end
  end
  for id in pairs(Reagents.SOLD_AMMO) do H.eq(Reagents.VENDOR_PRICE[id] ~= nil, true) end
end)

H.test("what no vendor sells has no Auto-buy and goes to the auction house", function()
  local SCALES, OIL = 17057, 17058
  local saved = { [SCALES] = { buy = true, want = 20 }, [ANKH] = { buy = true, want = 6 } }
  local rows = Reagents.Rows("SHAMAN", saved, {}, {})
  local scales, ankh = row(rows, SCALES), row(rows, ANKH)
  H.eq({ scales.unsold, scales.canBuy, scales.buy, scales.canWant, scales.want }, { true, false, false, true, 20 })
  H.eq({ ankh.unsold, ankh.canBuy, ankh.buy }, { false, true, true })
  H.eq(ids(Reagents.ForAuction(rows)), { SCALES }) -- Fish Oil has no Want
  H.eq({ Reagents.UseText(scales), Reagents.UseText(ankh) }, { "Water Breathing. Auction house", "Reincarnation" })
  H.eq({ Reagents.IsUnsold(OIL), Reagents.IsUnsold(3464), Reagents.IsUnsold(2512), Reagents.IsUnsold(SHARD) }, { true, true, false, false })
  saved = { [SCALES] = { on = true, want = 20 }, [ANKH] = { on = true, want = 6 } }
  Reagents.MoveAutoBuy(saved, {})
  H.eq({ saved[SCALES].buy, saved[ANKH].buy }, { nil, true })
end)
