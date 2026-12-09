-- The Ledger: the gold each character held on each day, the account's total
-- and its change over today, 7 days and 30 days.
local H = require("harness")
local ns = H.loadCore()
local Ledger = ns.Ledger

io.write("Ledger\n")

-- 2026-12-09, the day the examples call today.
local TODAY = Ledger.Day(2026, 12, 9)

H.test("a character's gold is the last value recorded for it", function()
  local ledger = Ledger.Open({})
  H.eq(ledger:Gold("Omny Bonk"), nil)
  ledger:Record("Omny Bonk", TODAY - 1, 50000)
  ledger:Record("Omny Bonk", TODAY, 70000)
  ledger:Record("Omny Bonk", TODAY, 65000)
  H.eq(ledger:Gold("Omny Bonk"), 65000, "the last value of a day wins")
end)

H.test("a day is the number of days from 1970-01-01 to the calendar date", function()
  H.eq({ Ledger.Day(1970, 1, 1), Ledger.Day(2000, 3, 1), Ledger.Day(2024, 2, 29), Ledger.Day(2025, 12, 9),
    Ledger.Day(2026, 1, 1) - Ledger.Day(2025, 12, 31) }, { 0, 11017, 19782, 20431, 1 })
end)

H.test("the characters are listed by gold, the richest first, and add up to the total", function()
  local ledger = Ledger.Open({})
  H.eq({ ledger:Total(), #ledger:Characters() }, { 0, 0 }, "nothing recorded yet")
  ledger:Record("Omny Bonk", TODAY - 3, 50000)
  ledger:Record("Hunty Bonk", TODAY, 1200000)
  ledger:Record("Cid Bonk", TODAY - 20, 50000)
  ledger:Record("Omny Bonk", TODAY, 300)
  H.eq(ledger:Characters(), {
    { character = "Hunty Bonk", gold = 1200000 },
    { character = "Cid Bonk", gold = 50000 },
    { character = "Omny Bonk", gold = 300 },
  })
  H.eq(ledger:Total(), 1250300)
end)

H.test("characters with the same gold are listed by name", function()
  local ledger = Ledger.Open({})
  ledger:Record("Omny Bonk", TODAY, 500)
  ledger:Record("Cid Bonk", TODAY, 500)
  ledger:Record("Hunty Bonk", TODAY, 500)
  local names = {}
  for i, c in ipairs(ledger:Characters()) do names[i] = c.character end
  H.eq(names, { "Cid Bonk", "Hunty Bonk", "Omny Bonk" })
end)

-- Omny: 100g forty days ago, 120g ten days ago, 150g three days ago, 155g today.
-- Hunty: first seen five days ago with 20g, 22g at the end of that day, 30g today.
-- Cid: first seen three days ago with 9g, 5g at the end of that day, not played since.
local function threeCharacters()
  local ledger = Ledger.Open({})
  ledger:Record("Omny Bonk", TODAY - 40, 1000000)
  ledger:Record("Omny Bonk", TODAY - 10, 1200000)
  ledger:Record("Omny Bonk", TODAY - 3, 1500000)
  ledger:Record("Omny Bonk", TODAY, 1550000)
  ledger:Record("Hunty Bonk", TODAY - 5, 200000)
  ledger:Record("Hunty Bonk", TODAY - 5, 220000)
  ledger:Record("Hunty Bonk", TODAY, 300000)
  ledger:Record("Cid Bonk", TODAY - 3, 90000)
  ledger:Record("Cid Bonk", TODAY - 3, 50000)
  return ledger
end

H.test("the change over today is counted against the last value before today", function()
  -- Omny 155g - 150g, Hunty 30g - 22g, Cid unchanged.
  H.eq(threeCharacters():Change(TODAY, 1), 130000)
end)

H.test("the change over 7 and 30 days is counted against the last value before that span", function()
  local ledger = threeCharacters()
  -- Omny 155g - 120g (ten days ago: no login on the day itself); Hunty and
  -- Cid were first seen inside the span and count from their first value:
  -- 30g - 20g and 5g - 9g.
  H.eq(ledger:Change(TODAY, 7), 350000 + 100000 - 40000)
  -- Omny 155g - 100g.
  H.eq(ledger:Change(TODAY, 30), 550000 + 100000 - 40000)
end)

H.test("a character first seen today counts from its first value", function()
  local ledger = Ledger.Open({})
  ledger:Record("Omny Bonk", TODAY, 1000000)
  H.eq({ ledger:Change(TODAY, 1), ledger:Change(TODAY, 30) }, { 0, 0 }, "the gold it came with is no change")
  ledger:Record("Omny Bonk", TODAY, 1070000)
  H.eq({ ledger:Change(TODAY, 1), ledger:Change(TODAY, 7), ledger:Total() }, { 70000, 70000, 1070000 })
end)

H.test("a value recorded exactly as many days ago as the span is long is what the change starts from", function()
  local ledger = Ledger.Open({})
  ledger:Record("Omny Bonk", TODAY - 8, 100)
  ledger:Record("Omny Bonk", TODAY - 7, 400)
  ledger:Record("Omny Bonk", TODAY - 6, 1000)
  ledger:Record("Omny Bonk", TODAY, 1500)
  H.eq(ledger:Change(TODAY, 7), 1100)
end)

H.test("the Ledger is still there after a reload and carries a format version", function()
  local db = {}
  local ledger = Ledger.Open(db)
  ledger:Record("Omny Bonk", TODAY - 1, 100)
  ledger:Record("Omny Bonk", TODAY, 900)
  local again = Ledger.Open(db)
  H.eq({ again:Gold("Omny Bonk"), again:Total(), again:Change(TODAY, 1), db.ledger.version }, { 900, 900, 800, 1 })
end)

H.test("only a named character's whole, non-negative gold on a whole day is recorded", function()
  local ledger = Ledger.Open({})
  H.eq({ ledger:Record("Omny Bonk", TODAY, 100), ledger:Record(nil, TODAY, 5), ledger:Record("", TODAY, 5),
    ledger:Record("Omny Bonk", nil, 5), ledger:Record("Omny Bonk", TODAY + 0.5, 5), ledger:Record("Omny Bonk", TODAY, nil),
    ledger:Record("Omny Bonk", TODAY, -1), ledger:Record("Omny Bonk", TODAY, "7") },
    { true, false, false, false, false, false, false, false })
  H.eq({ ledger:Gold("Omny Bonk"), #ledger:Characters() }, { 100, 1 })
end)

H.test("broken saved variables are replaced, a stored value that is no gold is dropped", function()
  local ledger = Ledger.Open({ ledger = "x" })
  H.eq({ ledger:Total(), ledger:Record("Omny Bonk", TODAY, 100) }, { 0, true })
  local db = { ledger = { version = 1, characters = {
    ["Omny Bonk"] = { first = 100, days = { [TODAY - 1] = 100, [TODAY] = "much", today = 7, [TODAY - 2.5] = 9 } },
    ["Hunty Bonk"] = 5,
    ["Cid Bonk"] = { days = { [TODAY - 2] = 300, [TODAY] = 700 } }, -- its first value is lost
    ["Nobody Bonk"] = { first = 5, days = "none" },
  } } }
  ledger = Ledger.Open(db)
  H.eq(ledger:Characters(), {
    { character = "Cid Bonk", gold = 700 },
    { character = "Omny Bonk", gold = 100 },
  })
  H.eq(ledger:Change(TODAY, 30), 400, "a lost first value is the earliest day's")
end)

H.test("a character recorded under its first name alone is carried over to its full name", function()
  local ledger = Ledger.Open({})
  ledger:Record("Omny", TODAY - 1, 50000)
  ledger:Record("Omny", TODAY, 70000)
  ledger:Rename("Omny", "Omny Bonk")
  H.eq(ledger:Characters(), { { character = "Omny Bonk", gold = 70000 } })
  H.eq(ledger:Change(TODAY, 1), 20000, "its days came along")
end)

H.test("carrying over keeps what the full name already recorded", function()
  local ledger = Ledger.Open({})
  ledger:Record("Omny", TODAY - 2, 100)
  ledger:Record("Omny", TODAY, 300)
  ledger:Record("Omny Bonk", TODAY, 900)
  ledger:Rename("Omny", "Omny Bonk")
  H.eq(ledger:Characters(), { { character = "Omny Bonk", gold = 900 } })
  H.eq(ledger:Change(TODAY, 1), 800, "the older day of the first name counts as its past")
  ledger:Rename("Nobody", "Omny Bonk")
  H.eq(ledger:Total(), 900, "a name never recorded changes nothing")
end)
