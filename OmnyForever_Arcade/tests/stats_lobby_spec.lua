local H = require("harness")
local ns = H.loadCore()
local Stats, Lobby = ns.Stats, ns.Lobby

print("Stats and Lobby")

H.test("Stats count wins, losses and draws, per class and per opponent", function()
  local db = {}
  local s = Stats.Open(db)
  s:Record({ result = "win", opponent = "Bob", myClass = "PALADIN", theirClass = "MAGE", rounds = 9, time = 1 })
  s:Record({ result = "loss", opponent = "Bob", myClass = "PALADIN", theirClass = "MAGE", rounds = 11, time = 2 })
  s:Record({ result = "win", opponent = "Cid", myClass = "ROGUE", theirClass = "WARRIOR", rounds = 7, time = 3 })
  H.eq(s:Record({ result = "aborted", opponent = "Bob" }), false)
  H.eq(s:Totals(), { w = 2, l = 1, d = 0, games = 3 })
  H.eq(s:Classes()[4], { class = "PALADIN", w = 1, l = 1, d = 0, games = 2 })
  H.eq(s:Opponents()[1].name, "Bob")
  H.eq(s:Recent()[1].opponent, "Cid")
  H.eq(s:Streak(), "W1")
  H.eq(Stats.Open(db):Totals().games, 3) -- kept in db
end)

H.test("Recent keeps the last 20", function()
  local s = Stats.Open({})
  for i = 1, 25 do s:Record({ result = "loss", opponent = "Bob", myClass = "MAGE", time = i }) end
  H.eq(#s:Recent(), Stats.RECENT)
  H.eq(s:Recent()[1].time, 25)
  H.eq(s:Streak(), "L20")
end)

H.test("broken saved Stats are repaired", function()
  local db = { stats = { w = "x", byClass = 5 } }
  H.eq(Stats.Open(db):Totals(), { w = 0, l = 0, d = 0, games = 0 })
end)

H.test("Lobby: asking, answers, other versions, forgetting", function()
  local l = Lobby.New()
  H.eq(l:Status("Bob", 100), "none")
  l:Asked(100)
  H.eq(l:Status("Bob", 101), "asking")
  H.eq(l:Status("Bob", 100 + Lobby.ANSWER_TIME), "none")
  l:Heard("Bob", "ready", "1", 101)
  l:Heard("Cid", "dnd", "1", 101)
  l:Heard("Zed", "ready", "2", 101)
  H.eq({ l:Status("Bob", 110), l:Status("Cid", 110), l:Status("Zed", 110) }, { "ready", "dnd", "version" })
  H.eq(l:Status("Bob", 101 + Lobby.FORGET_AFTER + 1), "none")
end)
