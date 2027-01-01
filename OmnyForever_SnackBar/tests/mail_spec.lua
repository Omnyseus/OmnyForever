-- Which stacks go into a mail.
local H = require("harness")
local ns = H.loadCore()
local Mail, Shopping = ns.Mail, ns.Shopping

print("Mail")

local function stack(slot, itemID, count) return { bag = 0, slot = slot, itemID = itemID, count = count } end
local function slots(plan)
  local list = {}
  for i, p in ipairs(plan.picks) do list[i] = p.stack.slot .. ":" .. p.amount .. (p.split and " split" or "") end
  return table.concat(list, ", ")
end

H.test("whole stacks go first, the rest comes off the smallest bigger one", function()
  local plan = Mail.Pick({ { itemID = 1, amount = 13 } }, { stack(1, 1, 5), stack(2, 1, 4), stack(3, 1, 5), stack(4, 1, 5), stack(5, 2, 5) }, 12)
  H.eq(slots(plan), "1:5, 3:5, 2:3 split")
  H.eq({ plan.items, plan.later, plan.short }, { 13, 0, 0 })
  H.eq(slots(Mail.Pick({ { itemID = 1, amount = 2 } }, { stack(1, 1, 20), stack(2, 1, 3) }, 12)), "2:2 split")
end)

H.test("never more than the mail holds or than asked for", function()
  local stacks = {}
  for i = 1, 14 do stacks[i] = stack(i, 1, 5) end
  local plan = Mail.Pick({ { itemID = 1, amount = 80 } }, stacks, 12)
  H.eq({ #plan.picks, plan.items, plan.later, plan.short }, { 12, 60, 10, 10 })
  local more = Mail.Pick({ { itemID = 1, amount = 12 } }, stacks, 9, { [1] = 10 })
  H.eq({ slots(more), more.items }, { "14:2 split", 2 })
  H.eq(#Mail.Pick({ { itemID = 1, amount = 12 } }, stacks, 9, { [1] = 12 }).picks, 0)
end)

H.test("the receivers are those with something to send, in order", function()
  local row = Shopping.WorkAll({ itemID = 1, parts = { { name = "Me", want = 0, owned = 9, me = true },
    { name = "A", want = 0, owned = 0 }, { name = "B", want = 5, owned = 0 }, { name = "C", want = 9, owned = 0 } } })
  H.eq(Mail.Receivers({ row }), { { name = "B", needs = { { itemID = 1, amount = 5 } } }, { name = "C", needs = { { itemID = 1, amount = 4 } } } })
  H.eq(Mail.Receivers({ { itemID = 1, send = 3 }, { itemID = 2, send = 0 } }, "B"), { { name = "B", needs = { { itemID = 1, amount = 3 } } } })
end)

H.test("what is at hand is counted for one receiver only", function()
  local receivers = { { name = "A", needs = { { itemID = 1, name = "Potion", amount = 10 } } },
    { name = "B", needs = { { itemID = 1, name = "Potion", amount = 10 }, { itemID = 2, amount = 3 } } } }
  local function has(...)
    local list = Mail.Cover(receivers, ...)
    return { list[1].inBags, list[2].inBags }
  end
  H.eq(has({ [1] = 12 }), { 10, 2 })
  H.eq(has({ [1] = 2 }, { [1] = 10 }, "a"), { 10, 2 })
  H.eq(has({ [1] = 2 }, { [1] = 8 }, "B"), { 2, 8 })
  H.eq(has({}, { [1] = 10 }, "Someone Else"), { 0, 0 })
  local b = Mail.Cover(receivers, { [1] = 12, [2] = 9 })[2]
  H.eq({ b.amount, b.items[1], b.items[2] }, { 13, { itemID = 1, name = "Potion", amount = 10, inBags = 2 }, { itemID = 2, name = "item 2", amount = 3, inBags = 3 } })
end)

H.test("one Setup takes only its Snacks; one of two Setups counts in both", function()
  local receivers = { { name = "A", needs = { { itemID = 1, name = "Potion", amount = 10 }, { itemID = 2, name = "Food", amount = 3 }, { itemID = 3, name = "Oil", amount = 1 } } } }
  local entry = Mail.Cover(receivers, { [1] = 4, [2] = 9 })[1]
  local parts = Mail.BySetup(entry, { { name = "Raid", missing = { [1] = 10, [2] = 9, [7] = 1 } }, { name = "World", missing = { [1] = 2 } }, { name = "Default", missing = { [1] = 0 } } })
  local got = {}
  for i, p in ipairs(parts) do got[i] = { p.name, p.inBags, p.amount, #p.items } end
  H.eq(got, { { "Raid", 7, 13, 2 }, { "World", 2, 2, 1 }, { "Default", 0, 0, 0 } })
  H.eq(Mail.Only(receivers[1].needs, { [3] = 1, [1] = 99 }), { receivers[1].needs[1], receivers[1].needs[3] })
end)

H.test("what is missing to send: still in the bank, and to buy, for each character", function()
  local potion = Shopping.WorkAll({ itemID = 1, name = "Potion", parts = { { name = "Me", want = 2, owned = 10, me = true },
    { name = "A", want = 5, owned = 0 }, { name = "B", want = 9, owned = 2 }, { name = "Far", want = 4, owned = 0, far = true } } })
  local food = Shopping.WorkAll({ itemID = 2, parts = { { name = "Me", want = 0, owned = 0, me = true }, { name = "B", want = 4, owned = 0 } } })
  local bound = Shopping.WorkAll({ itemID = 3, name = "Stone", bindType = 1, parts = { { name = "Me", want = 0, owned = 5, me = true }, { name = "A", want = 2, owned = 0 } } })
  local full = Shopping.WorkAll({ itemID = 4, name = "Oil", parts = { { name = "Me", want = 0, owned = 5, me = true }, { name = "C", want = 2, owned = 0 } } })
  local rows = { potion, food, bound, full }
  -- 8 potions to spare: A gets 5, B 3 of the 7 it misses. 6 of them are in the bags, as are the 2 oils.
  local missing = Mail.Missing(rows, Mail.Cover(Mail.Receivers(rows), { [1] = 6, [4] = 5 }))
  H.eq(missing, {
    { name = "B", bank = 2, buy = 8, items = { { itemID = 1, name = "Potion", bank = 2, buy = 4 }, { itemID = 2, name = "item 2", bank = 0, buy = 4 } } },
  })
  H.eq({ Mail.MissingTotal(missing) }, { 2, 8 })
  -- With nothing in the bags all that is to send is in the bank; nothing is covered at all without the mailbox's numbers.
  missing = Mail.Missing(rows, Mail.Cover(Mail.Receivers(rows), {}))
  H.eq({ missing[1].name, missing[1].bank, missing[1].buy, missing[2].name, missing[2].bank, missing[3].name, missing[3].items }, { "A", 5, 0, "B", 3, "C", { { itemID = 4, name = "Oil", bank = 2, buy = 0 } } })
  H.eq({ Mail.MissingTotal(Mail.Missing(rows)) }, { 0, 8 })
end)

H.test("what is sent of a Snack and its Twins is shared out over the foods you own", function()
  -- 12 to send to Mate, 4 to Alt; you own 10 Steak, 5 Flank and 3 Stew.
  local row = { itemID = 1, name = "Flank", key = 1, mail = { { itemID = 1, name = "Flank", owned = 5 },
    { itemID = 2, name = "Steak", owned = 10 }, { itemID = 3, name = "Stew", owned = 3 } },
    parts = { { name = "Me", send = 0 }, { name = "Mate", send = 12 }, { name = "Alt", send = 4 } } }
  local list = Mail.Receivers({ row })
  H.eq(list[1], { name = "Mate", needs = { { itemID = 2, name = "Steak", amount = 10, snack = 1 }, { itemID = 1, name = "Flank", amount = 2, snack = 1 } } })
  H.eq(list[2], { name = "Alt", needs = { { itemID = 1, name = "Flank", amount = 3, snack = 1 }, { itemID = 3, name = "Stew", amount = 1, snack = 1 } } })
  -- For one character, by the row's send.
  row.send = 6
  H.eq(Mail.Receivers({ row }, "Mate")[1].needs, { { itemID = 2, name = "Steak", amount = 6, snack = 1 } })
  -- A row without Twins is as ever (its key is its item).
  H.eq(Mail.Receivers({ { itemID = 7, name = "Potion", key = 7, send = 2 } }, "Mate")[1].needs, { { itemID = 7, name = "Potion", amount = 2, snack = 7 } })
end)

H.test("one Setup takes of a Snack's Twins together only what it misses", function()
  local items = { { itemID = 2, name = "Steak", amount = 10, inBags = 10, snack = 1 }, { itemID = 1, name = "Flank", amount = 2, inBags = 0, snack = 1 },
    { itemID = 7, name = "Potion", amount = 5, inBags = 5 } }
  H.eq(Mail.Only(items, { [1] = 11, [7] = 2 }), { { itemID = 2, name = "Steak", amount = 10, inBags = 10, snack = 1 },
    { itemID = 1, name = "Flank", amount = 1, inBags = 0, snack = 1 }, { itemID = 7, name = "Potion", amount = 2, inBags = 2 } })
  H.eq(Mail.Only(items, { [1] = 4 }), { { itemID = 2, name = "Steak", amount = 4, inBags = 4, snack = 1 } })
end)
