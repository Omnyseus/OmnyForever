-- The Sessions of the account as kept in GoldDiggerDB: one current Session
-- per character, the stopped ones saved.
local H = require("harness")
local ns = H.loadCore()
local Sessions, Session = ns.Sessions, ns.Session

io.write("Sessions\n")

H.test("a character has no Session until one is started", function()
  local sessions = Sessions.Open({})
  H.eq(sessions:Current("Omny Bonk"), nil)
  local s = sessions:Start("Omny Bonk", "Felwood", 1000)
  H.eq({ s.state, s.character, s.zone }, { "running", "Omny Bonk", "Felwood" })
  H.eq(sessions:Current("Omny Bonk") == s, true)
end)

H.test("a character has one Session at a time", function()
  local sessions = Sessions.Open({})
  local first = sessions:Start("Omny Bonk", "Felwood", 1000)
  H.eq(sessions:Start("Omny Bonk", "Winterspring", 1100), nil)
  H.eq(sessions:Current("Omny Bonk") == first, true)
end)

H.test("each character has its own Session", function()
  local sessions = Sessions.Open({})
  sessions:Start("Omny Bonk", "Felwood", 1000)
  local other = sessions:Start("Hunty Bonk", "Tanaris", 1100)
  sessions:AddMoney("Hunty Bonk", 70)
  H.eq({ other.zone, other.money, sessions:Current("Omny Bonk").money }, { "Tanaris", 70, 0 })
end)

H.test("the current Session is still there after a reload", function()
  local db = {}
  local sessions = Sessions.Open(db)
  sessions:Start("Omny Bonk", "Felwood", 1000)
  sessions:AddMoney("Omny Bonk", 250)
  sessions:Leave("Omny Bonk", 1060)
  local again = Sessions.Open(db)
  again:Return("Omny Bonk", false)
  local s = again:Current("Omny Bonk")
  H.eq({ s.state, s.money, Session.RunningTime(s, 1090) }, { "running", 250, 90 })
end)

H.test("a logout pauses the current Session until that character is back", function()
  local db = {}
  local sessions = Sessions.Open(db)
  sessions:Start("Omny Bonk", "Felwood", 1000)
  sessions:Leave("Omny Bonk", 1060)
  local again = Sessions.Open(db)
  again:Return("Hunty Bonk", true) -- another character logs in: nothing of its own
  H.eq(again:Current("Hunty Bonk"), nil)
  local s = again:Current("Omny Bonk")
  H.eq({ s.state, Session.RunningTime(s, 50000) }, { "paused", 60 }, "paused whoever logs in next")
  again:Leave("Hunty Bonk", 60000)
  local back = Sessions.Open(db)
  back:Return("Omny Bonk", true)
  H.eq({ s.state, Session.RunningTime(s, 70000) }, { "paused", 60 })
end)

H.test("pause, resume and money go to the character's current Session", function()
  local sessions = Sessions.Open({})
  H.eq({ sessions:Pause("Omny Bonk", 1000), sessions:Resume("Omny Bonk", 1000), sessions:AddMoney("Omny Bonk", 5),
    sessions:Stop("Omny Bonk", 1000) }, { false, false, false, nil }, "nothing without a Session")
  local s = sessions:Start("Omny Bonk", "Felwood", 1000)
  H.eq({ sessions:Pause("Omny Bonk", 1060), s.state }, { true, "paused" })
  H.eq({ sessions:AddMoney("Omny Bonk", 5), s.money }, { false, 0 })
  H.eq({ sessions:Resume("Omny Bonk", 1100), sessions:AddMoney("Omny Bonk", 5), s.money }, { true, true, 5 })
end)

H.test("a stopped Session is saved and the character is free for a new one", function()
  local db = {}
  local sessions = Sessions.Open(db)
  sessions:Start("Omny Bonk", "Felwood", 1000)
  sessions:AddMoney("Omny Bonk", 300)
  local stopped = sessions:Stop("Omny Bonk", 1120)
  H.eq({ stopped.state, stopped.money, stopped.stoppedAt }, { "stopped", 300, 1120 })
  H.eq(sessions:Current("Omny Bonk"), nil)
  sessions:Start("Omny Bonk", "Winterspring", 2000)
  sessions:Stop("Omny Bonk", 2100)
  local saved = Sessions.Open(db):Saved()
  H.eq({ #saved, saved[1].zone, saved[2].zone }, { 2, "Felwood", "Winterspring" }, "oldest first, kept across a reload")
end)

H.test("the saved variables carry a format version", function()
  local db = {}
  Sessions.Open(db)
  H.eq(db.version, 1)
end)

H.test("broken saved variables are replaced, not read", function()
  local db = { current = "x", saved = 7 }
  local sessions = Sessions.Open(db)
  H.eq({ sessions:Current("Omny Bonk"), #sessions:Saved() }, { nil, 0 })
  H.eq(sessions:Start("Omny Bonk", "Felwood", 1000).state, "running")
end)

H.test("a stored Session that is not one is dropped", function()
  local good = Session.Start(1000, { character = "Omny Bonk", zone = "Felwood" })
  local db = { current = { ["Omny Bonk"] = { state = "running" }, ["Hunty Bonk"] = good, ["Cid Bonk"] = 5 },
    saved = { "x", good, { state = "stopped", banked = "long" } } }
  local sessions = Sessions.Open(db)
  H.eq({ sessions:Current("Omny Bonk"), sessions:Current("Cid Bonk"), sessions:Current("Hunty Bonk") == good },
    { nil, nil, true })
  H.eq({ #sessions:Saved(), sessions:Saved()[1] == good }, { 1, true })
end)

H.test("a looted item goes to the character's current Session", function()
  local sessions = Sessions.Open({})
  local cloth = { id = 14047, link = "[Runecloth]", count = 3 }
  H.eq(sessions:AddItem("Omny Bonk", cloth, { vendor = 400 }), false, "nothing without a Session")
  local s = sessions:Start("Omny Bonk", "Felwood", 1000)
  sessions:Start("Hunty Bonk", "Tanaris", 1000)
  H.eq({ sessions:AddItem("Omny Bonk", cloth, { vendor = 400 }), Session.Haul(s) }, { true, 1200 })
  H.eq(Session.Haul(sessions:Current("Hunty Bonk")), 0)
  sessions:Pause("Omny Bonk", 1060)
  H.eq({ sessions:AddItem("Omny Bonk", cloth, { vendor = 400 }), Session.Haul(s) }, { false, 1200 })
end)

H.test("an item's prices, once known, value it in every Session that waits for them, across a reload", function()
  local db = {}
  local sessions = Sessions.Open(db)
  local cloth = { id = 14047, link = "[Runecloth]", count = 3 }
  sessions:Start("Omny Bonk", "Felwood", 1000)
  sessions:AddItem("Omny Bonk", cloth, nil)
  local stopped = sessions:Stop("Omny Bonk", 1100)
  local s = sessions:Start("Omny Bonk", "Felwood", 2000)
  sessions:AddItem("Omny Bonk", cloth, nil)
  sessions:AddItem("Omny Bonk", { id = 7074, link = "[Chipped Claw]", count = 1 }, nil)
  local again = Sessions.Open(db)
  H.eq(again:Pending(), { [14047] = true, [7074] = true })
  H.eq(again:Value(14047, { vendor = 400 }), true)
  H.eq({ Session.Haul(stopped), Session.Haul(s), again:Pending() }, { 1200, 1200, { [7074] = true } })
  H.eq(again:Value(14047, { vendor = 400 }), false)
end)

H.test("stored items that are none are dropped, a Session stored before items were counted has none", function()
  local old = { state = "paused", banked = 60, money = 300 }
  local odd = Session.Start(1000, { character = "Hunty Bonk" })
  odd.items = { "x", { id = 14047, count = 2, value = 800, source = "vendor" }, { id = "14047", count = 2 }, { id = 14047, count = 0 },
    { id = 7074, count = 1, value = "much" }, { id = 7074, count = 1 } }
  local sessions = Sessions.Open({ current = { ["Omny Bonk"] = old, ["Hunty Bonk"] = odd } })
  H.eq(old.items, {})
  H.eq(odd.items, { { id = 14047, count = 2, value = 800, source = "vendor" }, { id = 7074, count = 1 } })
  H.eq(Session.Haul(odd), 800)
  odd.items = 5
  H.eq(Session.Haul(Sessions.Open(sessions.db):Current("Hunty Bonk")), 0)
end)

-- A stopped Session of `character` in `zone`, from `start` to `stop`.
local function stopped(sessions, character, zone, start, stop)
  sessions:Start(character, zone, start)
  return sessions:Stop(character, stop)
end

H.test("the saved Sessions are listed newest first, whichever character stopped them", function()
  local db = {}
  local sessions = Sessions.Open(db)
  local first = stopped(sessions, "Omny Bonk", "Felwood", 1000, 1100)
  sessions:Start("Omny Bonk", "Winterspring", 2000)
  local other = stopped(sessions, "Hunty Bonk", "Tanaris", 2500, 2600)
  local last = sessions:Stop("Omny Bonk", 3000)
  local newest = sessions:Newest()
  H.eq({ #newest, newest[1] == last, newest[2] == other, newest[3] == first }, { 3, true, true, true })
  H.eq({ newest[2].character, newest[2].zone }, { "Hunty Bonk", "Tanaris" })
  H.eq(sessions:Saved()[1] == first, true, "the stored order is untouched")
  H.eq(Sessions.Open({}):Newest(), {})
end)

H.test("a saved Session can be deleted; the others stay, across a reload", function()
  local db = {}
  local sessions = Sessions.Open(db)
  local first = stopped(sessions, "Omny Bonk", "Felwood", 1000, 1100)
  local second = stopped(sessions, "Hunty Bonk", "Tanaris", 2000, 2100)
  local third = stopped(sessions, "Omny Bonk", "Winterspring", 3000, 3100)
  H.eq(sessions:Delete(second), true)
  H.eq({ #sessions:Newest(), sessions:Newest()[1] == third, sessions:Newest()[2] == first }, { 2, true, true })
  H.eq(sessions:Delete(second), false, "it is gone")
  local again = Sessions.Open(db)
  H.eq({ #again:Saved(), again:Saved()[1].zone, again:Saved()[2].zone }, { 2, "Felwood", "Winterspring" })
end)

H.test("only a saved Session can be deleted, not a character's current one", function()
  local sessions = Sessions.Open({})
  local current = sessions:Start("Omny Bonk", "Felwood", 1000)
  H.eq({ sessions:Delete(current), sessions:Delete(nil), sessions:Current("Omny Bonk") == current }, { false, false, true })
end)

H.test("Sessions kept under a first name alone are carried over to the full name", function()
  local db = {}
  local sessions = Sessions.Open(db)
  sessions:Start("Omny", "Felwood", 1000)
  local saved = sessions:Stop("Omny", 1100)
  local current = sessions:Start("Omny", "Tanaris", 1200)
  sessions:Start("Hunty Bonk", "Felwood", 1300)
  sessions:Rename("Omny", "Omny Bonk")
  H.eq({ sessions:Current("Omny"), sessions:Current("Omny Bonk") == current, current.character, saved.character,
    sessions:Current("Hunty Bonk").character }, { nil, true, "Omny Bonk", "Omny Bonk", "Hunty Bonk" })
end)

H.test("carrying over leaves a Session the full name already has", function()
  local sessions = Sessions.Open({})
  local old = sessions:Start("Omny", "Felwood", 1000)
  local new = sessions:Start("Omny Bonk", "Tanaris", 1200)
  sessions:Rename("Omny", "Omny Bonk")
  H.eq({ sessions:Current("Omny Bonk") == new, sessions:Current("Omny") == old }, { true, true })
end)

-- A Session saved by Omny Bonk in `zone`: `seconds` of running time and `copper` looted.
local function savedOne(sessions, zone, seconds, copper)
  local s = sessions:Start("Omny Bonk", zone, 1000)
  sessions:AddMoney("Omny Bonk", copper)
  return sessions:Stop("Omny Bonk", 1000 + seconds)
end

H.test("the best saved Session is the one with the highest Rate, whatever its Haul", function()
  local sessions = Sessions.Open({})
  savedOne(sessions, "Felwood", 3600, 100000) -- 10g / h
  local best = savedOne(sessions, "Winterspring", 1800, 60000) -- 12g / h
  savedOne(sessions, "Tanaris", 7200, 150000) -- 7g 50s / h
  local s, rate = sessions:Best()
  H.eq({ s == best, s.zone, rate }, { true, "Winterspring", 120000 })
end)

H.test("of saved Sessions with the same Rate the newer is the best", function()
  local sessions = Sessions.Open({})
  savedOne(sessions, "Felwood", 3600, 100000)
  local newer = savedOne(sessions, "Winterspring", 1800, 50000)
  H.eq(sessions:Best() == newer, true)
end)

H.test("there is no best saved Session when none is saved or none earned anything", function()
  local sessions = Sessions.Open({})
  H.eq({ sessions:Best() }, {})
  savedOne(sessions, "Felwood", 0, 5000) -- stopped at once: no running time, no Rate
  savedOne(sessions, "Tanaris", 600, 0)
  H.eq({ sessions:Best() }, {})
end)

H.test("the character's current Session is no saved one and is never the best", function()
  local sessions = Sessions.Open({})
  local saved = savedOne(sessions, "Felwood", 3600, 10000)
  sessions:Start("Omny Bonk", "Winterspring", 5000)
  sessions:AddMoney("Omny Bonk", 999999)
  H.eq(sessions:Best() == saved, true)
end)

-- A Session saved by `character` in `zone`, started at `start`: `seconds` of
-- running time and `copper` looted.
local function savedAt(sessions, character, zone, start, seconds, copper)
  sessions:Start(character, zone, start)
  sessions:AddMoney(character, copper)
  return sessions:Stop(character, start + seconds)
end
local function zones(list)
  local names = {}
  for i, s in ipairs(list) do names[i] = s.zone end
  return names
end

H.test("the saved Sessions are sorted by their date at first, the latest started on top", function()
  local sessions = Sessions.Open({})
  sessions:Start("Hunty Bonk", "Tanaris", 500) -- started first, stopped last
  savedAt(sessions, "Omny Bonk", "Felwood", 1000, 600, 100)
  savedAt(sessions, "Omny Bonk", "Winterspring", 3000, 600, 100)
  sessions:Stop("Hunty Bonk", 9000)
  H.eq({ sessions:Sort() }, { "date", false })
  H.eq(zones(sessions:Sorted()), { "Winterspring", "Felwood", "Tanaris" })
end)

H.test("sorted by Haul or by Rate the highest is on top, of equal ones the newer", function()
  local sessions = Sessions.Open({})
  savedAt(sessions, "Omny Bonk", "Felwood", 1000, 3600, 100000) -- Haul 10g, 10g / h
  savedAt(sessions, "Omny Bonk", "Winterspring", 9000, 1800, 60000) -- Haul 6g, 12g / h
  savedAt(sessions, "Omny Bonk", "Tanaris", 20000, 7200, 150000) -- Haul 15g, 7g 50s / h
  savedAt(sessions, "Omny Bonk", "Azshara", 40000, 3600, 100000) -- Haul 10g, 10g / h
  sessions:SortBy("haul")
  H.eq({ sessions:Sort() }, { "haul", false })
  H.eq(zones(sessions:Sorted()), { "Tanaris", "Azshara", "Felwood", "Winterspring" })
  sessions:SortBy("rate")
  H.eq({ sessions:Sort() }, { "rate", false })
  H.eq(zones(sessions:Sorted()), { "Winterspring", "Azshara", "Felwood", "Tanaris" })
end)

H.test("a second click on the same header turns the order round, a third back", function()
  local sessions = Sessions.Open({})
  savedAt(sessions, "Omny Bonk", "Felwood", 1000, 3600, 100000)
  savedAt(sessions, "Omny Bonk", "Winterspring", 9000, 1800, 60000)
  savedAt(sessions, "Omny Bonk", "Tanaris", 20000, 7200, 150000)
  sessions:SortBy("date")
  H.eq({ sessions:Sort() }, { "date", true })
  H.eq(zones(sessions:Sorted()), { "Felwood", "Winterspring", "Tanaris" })
  sessions:SortBy("haul")
  H.eq({ sessions:Sort() }, { "haul", false }, "another header: its own order, the highest first")
  sessions:SortBy("haul")
  H.eq(zones(sessions:Sorted()), { "Winterspring", "Felwood", "Tanaris" })
  sessions:SortBy("haul")
  H.eq({ sessions:Sort() }, { "haul", false })
end)

H.test("the order is kept in GoldDiggerDB; an unknown or broken one is the date's", function()
  local db = {}
  local sessions = Sessions.Open(db)
  sessions:SortBy("rate")
  sessions:SortBy("rate")
  H.eq({ Sessions.Open(db):Sort() }, { "rate", true })
  sessions:SortBy("zone") -- no such order: nothing changes
  H.eq({ Sessions.Open(db):Sort() }, { "rate", true })
  H.eq({ Sessions.Open({ sort = { by = "gold", reversed = true } }):Sort() }, { "date", false })
  H.eq({ Sessions.Open({ sort = "rate" }):Sort() }, { "date", false })
  local opened = { sort = { by = "haul", reversed = "yes" } }
  H.eq({ Sessions.Open(opened):Sort() }, { "haul", false })
end)

H.test("the saved Sessions' Hauls add up to their total; the current Session is no part of it", function()
  local sessions = Sessions.Open({})
  H.eq(sessions:TotalHaul(), 0)
  savedAt(sessions, "Omny Bonk", "Felwood", 1000, 3600, 100000)
  sessions:Start("Omny Bonk", "Tanaris", 9000)
  sessions:AddMoney("Omny Bonk", 2551)
  sessions:AddItem("Omny Bonk", { id = 14047, link = "[Runenstoff]", count = 2 }, { vendor = 400 }) -- items count too
  sessions:Stop("Omny Bonk", 9600)
  sessions:Start("Omny Bonk", "Winterspring", 20000)
  sessions:AddMoney("Omny Bonk", 999999)
  H.eq(sessions:TotalHaul(), 103351)
end)

H.test("the current Session keeps its Loot Burst across a reload", function()
  local db = {}
  local sessions = Sessions.Open(db)
  sessions:Start("Omny Bonk", "Felwood", 1000)
  sessions:AddMoney("Omny Bonk", 250, 1050)
  sessions:AddItem("Omny Bonk", { id = 14047, link = "[Runecloth]", count = 2 }, { vendor = 400 }, 1051)
  sessions:Leave("Omny Bonk", 1060)
  local again = Sessions.Open(db)
  again:Return("Omny Bonk", false)
  local s = again:Current("Omny Bonk")
  H.eq({ Session.Recent(s), s.recentAt },
    { { { id = 14047, link = "[Runecloth]", count = 2, value = 800 }, { money = 250 } }, 1051 })
end)

H.test("stored Haul events that are none are dropped, a Session stored before they were kept has none", function()
  local old = { state = "paused", banked = 60, money = 300 }
  local odd = Session.Start(1000, { character = "Hunty Bonk" })
  odd.recent = { "x", { money = 50 }, { money = 0 }, { money = "5" }, { id = 14047, count = 0 },
    { id = 7074, link = "[Chipped Claw]", count = 1, value = "much" }, { id = 8846, count = 2 },
    { id = 7074, link = "[Chipped Claw]", count = 1, value = 7 }, { money = 9 } }
  Sessions.Open({ current = { ["Omny Bonk"] = old, ["Hunty Bonk"] = odd } })
  H.eq(Session.Recent(old), {})
  H.eq(Session.Recent(odd), { { money = 50 }, { money = 9 }, { id = 7074, link = "[Chipped Claw]", count = 1, value = 7 },
    { id = 8846, count = 2 } }, "every line that is one")
  H.eq(odd.recentAt, nil, "no time: the next Haul event starts a new Loot Burst")
  odd.recentAt = "soon"
  Sessions.Open({ current = { ["Hunty Bonk"] = odd } })
  H.eq(odd.recentAt, nil, "a time that is none is dropped")
  local broken = Session.Start(1000)
  broken.recent = 5
  Sessions.Open({ current = { ["Omny Bonk"] = broken } })
  H.eq(Session.Recent(broken), {})
end)
