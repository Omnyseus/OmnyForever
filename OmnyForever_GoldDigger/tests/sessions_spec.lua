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
