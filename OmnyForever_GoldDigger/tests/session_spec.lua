-- A Session: its states, its running time (paused time left out), its Haul
-- and its Rate. Times are seconds since 1970, money is copper.
local H = require("harness")
local ns = H.loadCore()
local Session = ns.Session

io.write("Session\n")

local function started(now)
  return Session.Start(now or 1000, { character = "Omny Bonk", zone = "Felwood" })
end

H.test("a started Session is running and knows its character, zone and start", function()
  local s = started(1000)
  H.eq({ s.state, s.character, s.zone, s.startedAt }, { "running", "Omny Bonk", "Felwood", 1000 })
  H.eq({ Session.RunningTime(s, 1000), Session.Haul(s), Session.Rate(s, 1000) }, { 0, 0, 0 })
end)

H.test("the running time grows while the Session runs", function()
  H.eq(Session.RunningTime(started(1000), 1090), 90)
end)

H.test("paused time does not count towards the running time", function()
  local s = started(1000)
  H.eq(Session.Pause(s, 1060), true)
  H.eq({ s.state, Session.RunningTime(s, 1500) }, { "paused", 60 })
  H.eq(Session.Resume(s, 2000), true)
  H.eq({ s.state, Session.RunningTime(s, 2030) }, { "running", 90 })
end)

H.test("pausing a paused Session and resuming a running one change nothing", function()
  local s = started(1000)
  H.eq(Session.Resume(s, 1010), false)
  Session.Pause(s, 1060)
  H.eq(Session.Pause(s, 1200), false)
  H.eq(Session.RunningTime(s, 1300), 60)
end)

H.test("a stopped Session keeps its running time and its end, and cannot go on", function()
  local s = started(1000)
  H.eq(Session.Stop(s, 1120), true)
  H.eq({ s.state, s.stoppedAt, Session.RunningTime(s, 9999) }, { "stopped", 1120, 120 })
  H.eq({ Session.Resume(s, 1200), Session.Pause(s, 1200), Session.Stop(s, 1200) }, { false, false, false })
end)

H.test("a paused Session stops with the running time it had", function()
  local s = started(1000)
  Session.Pause(s, 1060)
  Session.Stop(s, 5000)
  H.eq({ s.state, Session.RunningTime(s, 9999) }, { "stopped", 60 })
end)

H.test("looted money counts in the Haul of a running Session only", function()
  local s = started(1000)
  H.eq(Session.AddMoney(s, 250), true)
  Session.Pause(s, 1060)
  H.eq(Session.AddMoney(s, 999), false)
  Session.Resume(s, 1100)
  Session.AddMoney(s, 50)
  Session.Stop(s, 1200)
  H.eq(Session.AddMoney(s, 999), false)
  H.eq({ s.money, Session.Haul(s) }, { 300, 300 })
end)

H.test("money that is not a positive number is not counted", function()
  local s = started(1000)
  H.eq({ Session.AddMoney(s, 0), Session.AddMoney(s, -5), Session.AddMoney(s, "12"), Session.AddMoney(s, nil) },
    { false, false, false, false })
  H.eq(Session.Haul(s), 0)
end)

H.test("the Rate is the Haul per hour of running time", function()
  local s = started(1000)
  Session.AddMoney(s, 1000)
  H.eq(Session.Rate(s, 1000 + 1800), 2000) -- 10s in half an hour
  Session.Pause(s, 1000 + 1800)
  H.eq(Session.Rate(s, 99999), 2000, "a pause does not lower the Rate")
end)

H.test("the Rate is 0 before any running time has passed", function()
  local s = started(1000)
  Session.AddMoney(s, 1000)
  H.eq(Session.Rate(s, 1000), 0)
end)

H.test("a clock that jumps back never gives a negative running time", function()
  H.eq(Session.RunningTime(started(1000), 900), 0)
end)

H.test("after a reload a running Session goes on, the reload counted", function()
  local s = started(1000)
  Session.Leave(s, 1060)
  H.eq(Session.RunningTime(s, 5000), 60, "nothing counts while the character is away")
  Session.Return(s, false)
  H.eq({ s.state, Session.RunningTime(s, 1070) }, { "running", 70 })
end)

H.test("after a logout a running Session is paused as of the logout", function()
  local s = started(1000)
  Session.Leave(s, 1060)
  Session.Return(s, true)
  H.eq({ s.state, Session.RunningTime(s, 90000) }, { "paused", 60 })
  Session.Resume(s, 90000)
  H.eq(Session.RunningTime(s, 90010), 70)
end)

H.test("a paused Session stays paused across a reload and a logout", function()
  local s = started(1000)
  Session.Pause(s, 1060)
  Session.Leave(s, 1100)
  Session.Return(s, false)
  H.eq({ s.state, Session.RunningTime(s, 2000) }, { "paused", 60 })
  Session.Leave(s, 2100)
  Session.Return(s, true)
  H.eq({ s.state, Session.RunningTime(s, 9000) }, { "paused", 60 })
end)

H.test("a running Session found after a logout it never saw (a crash) is paused without the time away", function()
  local s = started(1000)
  Session.Return(s, true)
  H.eq({ s.state, Session.RunningTime(s, 90000) }, { "paused", 0 })
end)

-- Looted items --------------------------------------------------------------------

local CLOTH = { id = 14047, link = "[Runecloth]", count = 3 }
local CLAW = { id = 7074, link = "[Chipped Claw]", count = 1 }

H.test("a looted item is held with its ID, link, count, Item Value and price source", function()
  local s = started(1000)
  H.eq(Session.AddItem(s, CLOTH, { vendor = 400 }), true)
  H.eq(s.items, { { id = 14047, link = "[Runecloth]", count = 3, value = 1200, source = "vendor" } })
end)

H.test("the Haul is the looted money plus the Item Value of every looted item", function()
  local s = started(1000)
  Session.AddMoney(s, 250)
  Session.AddItem(s, CLOTH, { vendor = 400 })
  Session.AddItem(s, CLAW, { vendor = 7 })
  H.eq({ Session.ItemsValue(s), Session.Haul(s) }, { 1207, 1457 })
  H.eq(Session.Rate(s, 1000 + 1800), 2914)
end)

H.test("the same item looted again adds to its count and value", function()
  local s = started(1000)
  Session.AddItem(s, CLOTH, { vendor = 400 })
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 2 }, { vendor = 400 })
  Session.AddItem(s, CLAW, { vendor = 7 })
  H.eq(s.items, { { id = 14047, link = "[Runecloth]", count = 5, value = 2000, source = "vendor" },
    { id = 7074, link = "[Chipped Claw]", count = 1, value = 7, source = "vendor" } })
end)

H.test("an item without a vendor price is held with the value 0", function()
  local s = started(1000)
  H.eq(Session.AddItem(s, CLAW, {}), true)
  H.eq({ s.items[1].value, s.items[1].source, Session.Haul(s) }, { 0, "vendor", 0 })
end)

H.test("items count in a running Session only", function()
  local s = started(1000)
  Session.Pause(s, 1060)
  H.eq(Session.AddItem(s, CLOTH, { vendor = 400 }), false)
  Session.Stop(s, 1100)
  H.eq(Session.AddItem(s, CLOTH, { vendor = 400 }), false)
  H.eq({ #s.items, Session.Haul(s) }, { 0, 0 })
end)

H.test("what is no item (no ID, no positive count) is not counted", function()
  local s = started(1000)
  H.eq({ Session.AddItem(s, { link = "[Runecloth]", count = 2 }, { vendor = 400 }),
    Session.AddItem(s, { id = 14047, count = 0 }, { vendor = 400 }), Session.AddItem(s, nil, { vendor = 400 }) },
    { false, false, false })
  H.eq(#s.items, 0)
end)

H.test("an item whose prices are not known yet is held without a value and valued once they are", function()
  local s = started(1000)
  H.eq(Session.AddItem(s, CLOTH, nil), true)
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 2 }, nil)
  H.eq(s.items, { { id = 14047, link = "[Runecloth]", count = 5 } })
  H.eq({ Session.Haul(s), Session.Pending(s) }, { 0, { [14047] = true } })
  H.eq(Session.Value(s, 7074, { vendor = 7 }), false, "another item's prices change nothing")
  H.eq(Session.Value(s, 14047, { vendor = 400 }), true)
  H.eq(s.items, { { id = 14047, link = "[Runecloth]", count = 5, value = 2000, source = "vendor" } })
  H.eq({ Session.Haul(s), Session.Pending(s) }, { 2000, {} })
  H.eq(Session.Value(s, 14047, { vendor = 999 }), false, "an Item Value is fixed once it is known")
  H.eq(Session.Haul(s), 2000)
end)

H.test("an item valued later keeps its place among the items, in the order first looted", function()
  local s = started(1000)
  Session.AddItem(s, CLOTH, nil)
  Session.AddItem(s, CLAW, { vendor = 7 })
  Session.Value(s, 14047, { vendor = 400 })
  H.eq({ s.items[1].id, s.items[1].value, s.items[2].id }, { 14047, 1200, 7074 })
end)

H.test("an item valued later joins what was already valued of it", function()
  local s = started(1000)
  Session.AddItem(s, CLOTH, nil)
  Session.AddItem(s, CLOTH, { vendor = 400 })
  H.eq(#s.items, 2)
  Session.Pause(s, 1060)
  H.eq(Session.Value(s, 14047, { vendor = 400 }), true, "also while the Session is paused: the item was looted while it ran")
  H.eq(s.items, { { id = 14047, link = "[Runecloth]", count = 6, value = 2400, source = "vendor" } })
end)

H.test("the same item looted at the auction price and at the vendor price is held once per price source", function()
  local s = Session.Start(1000, { character = "Omny Bonk" })
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 3 }, { vendor = 400, auction = 1500, bind = 0 })
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 2 }, { vendor = 400, bind = 0 })
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 1 }, { vendor = 400, auction = 1600, bind = 0 })
  H.eq(s.items, { { id = 14047, link = "[Runecloth]", count = 4, value = 6100, source = "auction" },
    { id = 14047, link = "[Runecloth]", count = 2, value = 800, source = "vendor" } })
  H.eq(Session.Haul(s), 6900)
end)

H.test("the Haul splits into money, vendor-valued items and auction-valued items", function()
  local s = Session.Start(1000)
  H.eq(Session.Split(s), { money = 0, vendor = 0, auction = 0 })
  Session.AddMoney(s, 250)
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 3 }, { vendor = 400, auction = 1500, bind = 0 })
  Session.AddItem(s, { id = 7074, link = "[Chipped Claw]", count = 2 }, { vendor = 7 })
  Session.AddItem(s, { id = 16802, link = "[Arcanist Belt]", count = 1 }, { vendor = 2500, auction = 90000, bind = 1 })
  Session.AddItem(s, { id = 8846, link = "[Gromsblood]", count = 5 }, nil) -- waits for its prices: in no part yet
  H.eq(Session.Split(s), { money = 250, vendor = 2514, auction = 4500 })
  H.eq(Session.Haul(s), 250 + 2514 + 4500, "the parts add up to the Haul")
end)

H.test("the item rows list the looted items, the most valuable first", function()
  local s = Session.Start(1000)
  H.eq(Session.ItemRows(s), {})
  Session.AddItem(s, { id = 7074, link = "[Chipped Claw]", count = 2 }, { vendor = 7 })
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 3 }, { vendor = 400, auction = 1500, bind = 0 })
  Session.AddItem(s, { id = 16802, link = "[Arcanist Belt]", count = 1 }, { vendor = 2500 })
  H.eq(Session.ItemRows(s), {
    { id = 14047, link = "[Runecloth]", count = 3, value = 4500, source = "auction" },
    { id = 16802, link = "[Arcanist Belt]", count = 1, value = 2500, source = "vendor" },
    { id = 7074, link = "[Chipped Claw]", count = 2, value = 14, source = "vendor" },
  })
  H.eq(s.items[1].id, 7074, "the Session keeps the order first looted")
end)

H.test("item rows of equal value keep the order first looted; an item waiting for its prices comes last", function()
  local s = Session.Start(1000)
  Session.AddItem(s, { id = 8846, link = "[Gromsblood]", count = 5 }, nil)
  Session.AddItem(s, { id = 11078, link = "[Relic Coffer Key]", count = 1 }, { vendor = 0, bind = 4 })
  Session.AddItem(s, { id = 1, link = "[A]", count = 1 }, { vendor = 50 })
  Session.AddItem(s, { id = 2, link = "[B]", count = 1 }, { vendor = 50 })
  Session.AddItem(s, { id = 3, link = "[C]", count = 1 }, { vendor = 50 })
  local ids = {}
  for i, row in ipairs(Session.ItemRows(s)) do ids[i] = row.id end
  H.eq(ids, { 1, 2, 3, 11078, 8846 })
  H.eq(Session.ItemRows(s)[5], { id = 8846, link = "[Gromsblood]", count = 5 }, "no value and no price source yet")
end)

H.test("the same item held at both price sources gives two rows", function()
  local s = Session.Start(1000)
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 1 }, { vendor = 400 })
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 2 }, { vendor = 400, auction = 1500, bind = 0 })
  H.eq(Session.ItemRows(s), {
    { id = 14047, link = "[Runecloth]", count = 2, value = 3000, source = "auction" },
    { id = 14047, link = "[Runecloth]", count = 1, value = 400, source = "vendor" },
  })
end)

H.test("the item count is every looted item together, valued or still waiting for its prices", function()
  local s = Session.Start(1000)
  H.eq(Session.ItemCount(s), 0)
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 3 }, { vendor = 400 })
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 2 }, { vendor = 400, auction = 1500, bind = 0 })
  Session.AddItem(s, { id = 8846, link = "[Gromsblood]", count = 4 }, nil)
  Session.AddItem(s, { id = 7074, link = "[Chipped Claw]", count = 1 }, { vendor = 7 })
  H.eq(Session.ItemCount(s), 10)
end)

-- The last Haul events (the Session window's loot ticker) ---------------------------

H.test("the Session keeps its last 3 Haul events, the newest first", function()
  local s = Session.Start(1000)
  H.eq(Session.Recent(s), {})
  Session.AddMoney(s, 1403)
  Session.AddItem(s, { id = 14047, link = "[Runecloth]", count = 2 }, { vendor = 400 })
  H.eq(Session.Recent(s), { { id = 14047, link = "[Runecloth]", count = 2, value = 800 }, { money = 1403 } })
  Session.AddItem(s, { id = 7074, link = "[Chipped Claw]", count = 1 }, { vendor = 7 })
  Session.AddMoney(s, 50)
  H.eq(Session.Recent(s), { { money = 50 }, { id = 7074, link = "[Chipped Claw]", count = 1, value = 7 },
    { id = 14047, link = "[Runecloth]", count = 2, value = 800 } }, "the oldest falls out")
end)

H.test("an item looted before the client knew it is a Haul event without value until it is valued", function()
  local s = Session.Start(1000)
  Session.AddItem(s, { id = 8846, link = "[Gromsblood]", count = 2 }, nil)
  Session.AddMoney(s, 300)
  Session.AddItem(s, { id = 8846, link = "[Gromsblood]", count = 1 }, nil)
  H.eq(Session.Recent(s)[3], { id = 8846, link = "[Gromsblood]", count = 2 })
  Session.Value(s, 8846, { vendor = 250 })
  H.eq(Session.Recent(s), { { id = 8846, link = "[Gromsblood]", count = 1, value = 250 }, { money = 300 },
    { id = 8846, link = "[Gromsblood]", count = 2, value = 500 } }, "each with the Item Value of its own count")
end)

H.test("a stopped Session no longer keeps its Haul events; pausing keeps them", function()
  local s = Session.Start(1000)
  Session.AddMoney(s, 300)
  Session.Pause(s, 1060)
  H.eq(Session.Recent(s), { { money = 300 } })
  Session.Stop(s, 1100)
  H.eq({ s.recent, Session.Recent(s) }, { nil, {} })
end)
