-- The Want of a Snack and what to put on the Shopping List.
local H = require("harness")
local ns = H.loadCore()
local Shopping, Snacks = ns.Shopping, ns.Snacks

print("Shopping")

local function row(t)
  t.want, t.bags, t.bank = t.want or 0, t.bags or 0, t.bank or 0
  return Shopping.Work(t)
end

H.test("only what is missing up to the Want is bought, in order", function()
  local plan = Shopping.Plan({ row({ itemID = 1, name = "Flask", want = 5, bags = 1 }),
    row({ itemID = 2, name = "Potion", want = 20, bags = 1, bank = 2 }), row({ itemID = 3, name = "Squid", want = 10, bags = 12 }),
    row({ itemID = 4, name = "Bread" }) })
  H.eq(plan.buy, { { itemID = 1, name = "Flask", amount = 4 }, { itemID = 2, name = "Potion", amount = 17 } })
  H.eq({ plan.unnamed, plan.notSold }, { 0, 0 })
end)

H.test("soulbound items and items without a name stay off the list", function()
  local plan = Shopping.Plan({ row({ itemID = 1, name = "Bound", bindType = 1, want = 5, spare = 9 }), row({ itemID = 2, want = 5 }),
    row({ itemID = 3, name = "On equip", bindType = 2, want = 5 }) })
  H.eq({ plan.notSold, plan.unnamed, #plan.buy, plan.buy[1].itemID }, { 1, 1, 1, 3 })
end)

H.test("what is spare here is mailed first, the rest is bought", function()
  local some = row({ itemID = 1, name = "Potion", want = 30, bags = 4, bank = 6, spare = 8, price = 100 })
  H.eq({ some.missing, some.send, some.buy, some.cost }, { 20, 8, 12, 1200 })
  local all = row({ itemID = 2, name = "Flask", want = 5, spare = 38, price = 100 })
  H.eq({ all.send, all.buy, tostring(all.cost) }, { 5, 0, "nil" })
  H.eq(Shopping.Plan({ some, all }).buy, { { itemID = 1, name = "Potion", amount = 12 } })
  H.eq(Shopping.Total({ some, all }), { wanted = 2, buy = 1, items = 12, send = 13, cost = 1200, unpriced = 0 })
end)

H.test("for all characters what is spare is shared out once", function()
  local potion = Shopping.WorkAll({ itemID = 1, name = "Potion", price = 100, parts = {
    { name = "Me", want = 10, owned = 22, me = true }, { name = "A", want = 20, owned = 13 },
    { name = "B", want = 20, owned = 50 }, { name = "C", want = 20, owned = 0 } } })
  H.eq({ potion.want, potion.missing, potion.send, potion.buy, potion.cost }, { 70, 27, 12, 15, 1500 })
  H.eq({ potion.parts[1].spare, potion.parts[2].send, potion.parts[3].send, potion.parts[4].send }, { 12, 7, 0, 5 })
  local short = Shopping.WorkAll({ itemID = 2, name = "Flask", parts = {
    { name = "Me", want = 5, owned = 1, me = true }, { name = "C", want = 2, owned = 0 } } })
  H.eq({ short.missing, short.send, short.buy }, { 6, 0, 6 })
  local bound = Shopping.WorkAll({ itemID = 3, name = "Bound", bindType = 1, parts = {
    { name = "Me", want = 0, owned = 9, me = true }, { name = "C", want = 2, owned = 0 } } })
  H.eq({ bound.missing, bound.send, bound.buy, bound.parts[2].send }, { 2, 0, 0, 0 })
  H.eq(Shopping.Plan({ potion, short, bound }).buy, { { itemID = 1, name = "Potion", amount = 15 }, { itemID = 2, name = "Flask", amount = 6 } })
end)

H.test("nothing is to send to a character mail does not reach", function()
  local potion = Shopping.WorkAll({ itemID = 1, name = "Potion", parts = {
    { name = "Me", want = 0, owned = 8, me = true }, { name = "A", want = 10, owned = 0, far = true },
    { name = "B", want = 5, owned = 0 } } })
  H.eq({ potion.missing, potion.send, potion.buy, potion.parts[2].send, potion.parts[3].send }, { 15, 5, 10, 0, 5 })
end)

H.test("the total counts what can be bought and what has no price", function()
  H.eq(Shopping.Total({ row({ want = 5, bags = 3, price = 150 }), row({ want = 5, bags = 4 }), row({ want = 5, bags = 5 }), row({}),
    row({ want = 3, bindType = 1 }) }), { wanted = 4, buy = 2, items = 3, send = 0, cost = 300, unpriced = 1 })
  H.eq({ Shopping.Money(23050), Shopping.Money(20000), Shopping.Money(4599), Shopping.Money(80), Shopping.Money(6 * 193796) },
    { "2g 30s 50c", "2g", "45s 99c", "80c", "116g 27s 76c" })
end)

H.test("the other characters are those with a Snack in a Setup", function()
  local store = Snacks.Open({})
  store:Add("Omny", 1)
  store:Add("Zed", 1)
  store:Add("Bonk", 1)
  store:SetWant("Empty", 1, 5)
  H.eq(store:OtherCharacters("Omny"), { "Bonk", "Zed" })
end)

H.test("the Want is kept per character, whole and within its range", function()
  local db = {}
  local store = Snacks.Open(db)
  H.eq(store:Want("Omny", 7), 0)
  H.eq(store:SetWant("Omny", 7, "20"), true)
  store:SetWant("Omny", 8, 5000)
  store:SetWant("Omny", 9, 3.7)
  H.eq({ store:Want("Omny", 7), store:Want("Omny", 8), store:Want("Omny", 9), store:Want("Bonk", 7) }, { 20, 999, 3, 0 })
  store:SetWant("Omny", 7, 0)
  H.eq(db.characters.Omny.want[7], nil)
  H.eq({ store:SetWant(nil, 7, 1), store:SetWant("Omny", 7, "x") }, { false, false })
  db.characters.Omny.want = "broken"
  H.eq(store:Want("Omny", 8), 0)
end)

H.test("a Setup can have its own Want; for all Setups the highest counts", function()
  local store = ns.Snacks.Open({})
  store:Add("Omny", 7)
  store:NewSetupWith("Omny", "Raid", { 7, 8 })
  store:SetWant("Omny", 7, 5)
  H.eq({ store:Want("Omny", 7), store:Want("Omny", 7, "Raid"), store:Want("Omny", 7, "Default") }, { 5, 5, 5 })
  H.eq(store:SetWant("Omny", 7, 20, "Raid"), true)
  H.eq({ store:Want("Omny", 7), store:Want("Omny", 7, "Raid"), store:Want("Omny", 7, "Default") }, { 20, 20, 5 })
  H.eq(store:SetupWants("Omny", 7), { { setup = "Raid", want = 20, own = true }, { setup = "Default", want = 5, own = false } })
  store:SetWant("Omny", 7, 0, "Raid")
  H.eq({ store:Want("Omny", 7), store:Want("Omny", 7, "Raid") }, { 5, 0 })
  store:SetWant("Omny", 7, nil, "Raid")
  H.eq(store:Want("Omny", 7, "Raid"), 5)
  H.eq(store:SetWant("Omny", 7, 1, "Gone"), false)
end)

H.test("a Setup's own Want is renamed, copied and deleted with it, and replaced by one for all", function()
  local store = ns.Snacks.Open({})
  store:Add("Omny", 7)
  store:NewSetupWith("Omny", "Raid", { 7 })
  store:SetWant("Omny", 7, 20, "Raid")
  store:RenameSetup("Omny", 1, "Big Raid")
  H.eq(store:Want("Omny", 7, "Big Raid"), 20)
  store:NewSetup("Omny", 1)
  local copy = store:Setups("Omny")[1].name
  store:SetWant("Omny", 7, 30, copy)
  H.eq({ store:Want("Omny", 7, copy), store:Want("Omny", 7, "Big Raid") }, { 30, 20 })
  store:DeleteSetup("Omny", 1)
  H.eq(store:Want("Omny", 7), 20)
  store:SetWant("Omny", 7, 8)
  H.eq({ store:Want("Omny", 7), store:Want("Omny", 7, "Big Raid"), store:Want("Omny", 7, "Default") }, { 8, 8, 8 })
end)

H.test("the cheapest Twin that costs less is named, with how much less", function()
  local twins = { { itemID = 2, name = "Bat", price = 600 }, { itemID = 3, name = "Raptor", price = 450 },
    { itemID = 4, name = "Stew" }, { itemID = 5, name = "Bound", price = 1, notSold = true } }
  H.eq(Shopping.Cheaper(1000, twins), { itemID = 3, name = "Raptor", price = 450, percent = 55 })
  H.eq(Shopping.Cheaper(450, twins), nil)
  H.eq(Shopping.Cheaper(1000, { { itemID = 2, name = "Bat", price = 996 } }), nil) -- less than 1%
  H.eq({ Shopping.Cheaper(1000, {}), Shopping.Cheaper(1000, nil) }, {})
  -- A Snack without a price: a Twin that has one is at least on sale.
  H.eq(Shopping.Cheaper(nil, twins), { itemID = 3, name = "Raptor", price = 450 })
  H.eq(Shopping.Cheaper(nil, { { itemID = 4, name = "Stew" } }), nil)
end)

H.test("of a Snack and its Twins the cheapest one sold is bought", function()
  local function m(id, price, notSold) return { itemID = id, name = "item" .. id, price = price, notSold = notSold } end
  H.eq(Shopping.Cheapest(1, { m(1, 1000), m(2, 400), m(3, 700) }).itemID, 2)
  H.eq(Shopping.Cheapest(1, { m(1, 400), m(2, 400) }).itemID, 1, "of two alike the Snack picked")
  H.eq(Shopping.Cheapest(3, { m(1, 400), m(2, 400), m(3, 400) }).itemID, 3)
  H.eq(Shopping.Cheapest(9, { m(2, 400), m(1, 400) }).itemID, 1, "else the lower item ID")
  H.eq(Shopping.Cheapest(1, { m(1, nil), m(2, 400) }).itemID, 2, "one without a price is not it")
  H.eq(Shopping.Cheapest(1, { m(1, 1000), m(2, 100, true) }).itemID, 1, "nor one that is never sold")
  H.eq(Shopping.Cheapest(1, { m(1, nil), m(2, nil) }), nil)
  -- The row then looks that food up, by its name.
  local row = Shopping.Work({ itemID = 1, name = "Flank", want = 20, bags = 5, bank = 0, price = 400, buys = { itemID = 2, name = "Steak" } })
  H.eq(Shopping.Plan({ row }).buy, { { itemID = 2, name = "Steak", amount = 15 } })
  row.buys = { itemID = 2 } -- its name not loaded yet
  H.eq({ #Shopping.Plan({ row }).buy, Shopping.Plan({ row }).unnamed }, { 0, 1 })
end)
