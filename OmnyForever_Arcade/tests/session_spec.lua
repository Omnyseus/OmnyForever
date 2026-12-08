local H = require("harness")
local ns = H.loadCore()
local R, S, P, Practice = ns.Rules, ns.Session, ns.Protocol, ns.Practice

print("Session (two clients on a fake whisper line)")

-- Two Sessions, "Ann" and "Bob", whose whispers wait in a queue until flush().
local function line(opts)
  opts = opts or {}
  local t = { clock = 1000, queue = {}, events = { Ann = {}, Bob = {} }, busy = {} }
  local rnd = H.rng(opts.seed or 3)
  local function make(name, class)
    return S.New({
      me = name, defaultClass = class, random = rnd,
      now = function() return t.clock end,
      send = function(to, text) t.queue[#t.queue + 1] = { from = name, to = to, text = text } end,
      busyReason = function() return t.busy[name] end,
      notify = function(kind, data) table.insert(t.events[name], { kind = kind, data = data }) end,
    })
  end
  t.Ann, t.Bob = make("Ann", opts.annClass or "PALADIN"), make("Bob", opts.bobClass or "MAGE")
  function t.flush()
    while #t.queue > 0 do
      local m = table.remove(t.queue, 1)
      local to = (m.to:lower() == "ann" and t.Ann) or (m.to:lower() == "bob" and t.Bob) or nil
      if to then to:Receive(m.from, m.text) end
    end
  end
  function t.tick(seconds)
    t.clock = t.clock + seconds
    t.Ann:Tick(); t.Bob:Tick(); t.flush()
  end
  function t.kinds(name)
    local kinds = {}
    for _, e in ipairs(t.events[name]) do if e.kind ~= "changed" then kinds[#kinds + 1] = e.kind end end
    return kinds
  end
  -- Ann challenges Bob, Bob accepts, both lock their default class.
  function t.start()
    assert(t.Ann:Challenge("Bob")); t.flush()
    assert(t.Bob:AcceptChallenge()); t.flush()
    t.Ann:LockClass(); t.Bob:LockClass(); t.flush()
  end
  -- Both pick, then the reveal runs out.
  function t.round(annCard, bobCard)
    assert(t.Ann:PickCard(annCard)); assert(t.Bob:PickCard(bobCard)); t.flush()
    t.tick(S.REVEAL_TIME)
  end
  return t
end

local function same(t) return R.Serialize(t.Ann.duel) == R.Serialize(t.Bob.duel) end

H.test("Challenge, accept, class pick: both start Round 1 of the same Duel, the challenger in seat 1", function()
  local t = line()
  t.start()
  H.eq({ t.Ann.phase, t.Bob.phase }, { "round", "round" })
  H.eq({ t.Ann.seat, t.Bob.seat }, { 1, 2 })
  H.eq({ t.Ann.duel.players[1].class, t.Ann.duel.players[2].class }, { "PALADIN", "MAGE" })
  H.ok(same(t))
  H.eq(t.kinds("Bob")[1], "challenged")
end)

H.test("a hidden Pick travels only as a Lock until both are in", function()
  local t = line()
  t.start()
  t.Ann:PickCard("hammer"); t.flush()
  H.eq(t.Bob.theirs.choice, nil)
  H.ok(t.Bob.theirs.lock ~= nil)
  for _, e in ipairs(t.events.Bob) do H.ok(not tostring(e.data and e.data.card):find("hammer")) end
  t.Bob:PickCard("manashield")
  H.eq(#t.queue, 2) -- Bob's Lock and Show; Ann shows once she has Bob's Lock
  t.flush()
  H.eq({ t.Ann.phase, t.Bob.phase }, { "reveal", "reveal" })
  H.eq(t.Ann.last.keyword, "GUARD BROKEN")
  H.ok(same(t))
end)

H.test("a played Round goes on after the reveal; the Duel ends with a winner on both sides", function()
  local t = line()
  t.start()
  t.round("holystrike", "frostbolt")
  H.eq({ t.Ann.phase, t.Bob.phase, t.Ann.round }, { "round", "round", 2 })
  t.Ann.duel.players[2].hp, t.Bob.duel.players[2].hp = 2, 2
  t.round("holystrike", "manashield") -- blocked
  t.round("holystrike", "evocation")
  H.eq({ t.Ann.phase, t.Bob.phase }, { "over", "over" })
  H.eq({ t.Ann.result, t.Bob.result }, { "win", "loss" })
  local ended = t.events.Ann[#t.events.Ann - 1]
  H.eq(ended.kind, "ended")
  H.eq({ ended.data.opponent, ended.data.myClass, ended.data.theirClass, ended.data.rounds }, { "Bob", "PALADIN", "MAGE", 3 })
end)

H.test("an open Pick: the stunned player picks first, the other sees it, then gets the timer", function()
  local t = line()
  t.start()
  t.round("hammer", "manashield") -- Bob is stunned
  H.eq(t.Bob:IAmOpen(), true)
  H.eq(t.Ann:CanPick(), false)
  H.eq(t.Ann.deadline, nil)
  H.eq(t.Bob:CanPick(), true)
  t.Bob:PickCard("frostbolt"); t.flush()
  H.eq(t.Ann.theirs.choice, "frostbolt")
  H.eq(t.Ann.deadline, t.clock + S.PICK_TIME)
  H.eq(t.kinds("Ann")[#t.kinds("Ann")], "openPick")
  t.Ann:PickCard("divprot"); t.flush()
  H.eq(t.Ann.last.keyword, "BLOCKED")
  H.ok(same(t))
end)

H.test("the timer plays the free Block; three in a row is giving up", function()
  local t = line()
  t.start()
  t.Bob:PickCard("frostbolt"); t.flush()
  t.tick(S.PICK_TIME)
  H.eq(t.Ann.last.picks[1], "divprot")
  H.eq(t.Ann.last.auto[1], true)
  H.eq(t.Bob.theirMissed, 1)
  t.tick(S.REVEAL_TIME)
  t.Bob:PickCard("frostbolt"); t.flush(); t.tick(S.PICK_TIME); t.tick(S.REVEAL_TIME)
  H.eq(t.Ann.missed, 2)
  t.Bob:PickCard("frostbolt"); t.flush(); t.tick(S.PICK_TIME)
  H.eq({ t.Ann.result, t.Ann.endReason, t.Bob.result }, { "loss", "afk", "win" })
end)

H.test("a Pick made by hand resets the missed count", function()
  local t = line()
  t.start()
  t.Bob:PickCard("manashield"); t.flush(); t.tick(S.PICK_TIME); t.tick(S.REVEAL_TIME)
  H.eq(t.Ann.missed, 1)
  t.round("holystrike", "manashield")
  H.eq(t.Ann.missed, 0)
end)

H.test("Surrender: the other side wins", function()
  local t = line()
  t.start()
  t.Bob:Surrender(); t.flush()
  H.eq({ t.Ann.result, t.Bob.result, t.Ann.endReason }, { "win", "loss", "surrender" })
end)

H.test("a Duel already decided cannot be given up any more", function()
  local t = line()
  t.start()
  t.Ann.duel.players[2].hp, t.Bob.duel.players[2].hp = 2, 2
  t.Ann:PickCard("holystrike"); t.Bob:PickCard("evocation"); t.flush()
  H.eq(t.Bob.phase, "reveal")
  H.eq(t.Bob:Surrender(), false)
  t.tick(S.REVEAL_TIME)
  H.eq({ t.Ann.result, t.Ann.endReason, t.Bob.result }, { "win", nil, "loss" })
end)

H.test("giving up during the class pick calls the Duel off", function()
  local t = line()
  assert(t.Ann:Challenge("Bob")); t.flush(); t.Bob:AcceptChallenge(); t.flush()
  t.Bob:Close(); t.flush()
  H.eq({ t.Ann.result, t.Bob.result }, { "calledoff", "calledoff" })
end)

H.test("a changed Pick after the Lock is caught (cheat), the Duel is called off", function()
  local t = line()
  t.start()
  t.Ann:PickCard("holystrike")
  t.queue = {} -- drop Ann's real Lock
  t.Bob:Receive("Ann", P.Encode("LOCK", t.Ann.id, 1, ns.Hash.Commit("holystrike", "1"), ns.Hash.Of(R.Serialize(t.Bob.duel))))
  t.Bob:PickCard("manashield"); t.flush()
  t.Bob:Receive("Ann", P.Encode("SHOW", t.Ann.id, 1, "judgement", "1", "0"))
  t.flush()
  H.eq({ t.Bob.result, t.Bob.endReason }, { "calledoff", "cheat" })
  H.eq(t.Ann.result, "calledoff")
end)

H.test("Duels that drifted apart are called off (desync)", function()
  local t = line()
  t.start()
  t.Ann.duel.players[1].hp = 7
  t.Ann:PickCard("holystrike"); t.flush()
  H.eq({ t.Bob.result, t.Bob.endReason, t.Ann.result }, { "calledoff", "desync", "calledoff" })
end)

H.test("a silent opponent: the Duel is called off after the Pick time and the grace", function()
  local t = line()
  t.start()
  t.Ann:PickCard("holystrike")
  t.queue = {}
  t.Bob = nil -- Bob is gone
  t.clock = t.clock + S.PICK_TIME + S.GRACE + 1
  t.Ann:Tick()
  H.eq({ t.Ann.result, t.Ann.endReason }, { "calledoff", "noresponse" })
end)

H.test("the next Round's Lock arriving during the reveal is kept for it", function()
  local t = line()
  t.start()
  t.Ann:PickCard("holystrike"); t.Bob:PickCard("manashield"); t.flush()
  -- Ann's reveal ends first; she picks while Bob still looks at the last Round.
  t.clock = t.clock + S.REVEAL_TIME
  t.Ann:Tick()
  t.Ann:PickCard("holystrike"); t.flush()
  H.eq(t.Bob.phase, "reveal")
  t.Bob:Tick()
  H.eq(t.Bob.phase, "round")
  H.ok(t.Bob.theirs.lock ~= nil)
  t.Bob:PickCard("frostbolt"); t.flush()
  H.eq(t.Ann.last.round, 2)
  H.ok(same(t))
end)

H.test("declining, busy, do-not-disturb, and asking again too soon", function()
  local t = line()
  t.Ann:Challenge("Bob"); t.flush()
  t.Bob:DeclineChallenge(); t.flush()
  H.eq(t.Ann.phase, "idle")
  H.eq(t.events.Ann[#t.events.Ann - 1].data.reason, "declined")
  t.Ann:Challenge("Bob"); t.flush()
  H.eq(t.events.Ann[#t.events.Ann - 1].data.reason, "wait")
  t.clock = t.clock + S.SPAM_WINDOW
  t.busy.Bob = "dnd"
  t.Ann:Challenge("Bob"); t.flush()
  H.eq(t.events.Ann[#t.events.Ann - 1].data.reason, "dnd")
  t.busy.Bob = nil
  t.Ann:Challenge("Bob"); t.flush()
  H.ok(t.Bob.incoming ~= nil)
  -- someone else while Bob is asked already
  t.Bob:Receive("Cid", P.Encode("CHAL", "77777777"))
  H.eq(t.queue[1].text, "1|DEC|77777777|busy")
end)

H.test("unanswered: the invite times out, the challenger stops waiting", function()
  local t = line()
  t.Ann:Challenge("Bob"); t.flush()
  t.tick(S.REPLY_TIME)
  H.eq(t.Bob.incoming, nil)
  H.eq(t.events.Ann[#t.events.Ann - 1].data.reason, "timeout")
  local u = line()
  u.Ann:Challenge("Nobody")
  u.tick(S.WAIT_TIME)
  H.eq(u.Ann.phase, "idle")
  H.eq(u.events.Ann[#u.events.Ann - 1].data.reason, "noanswer")
end)

H.test("withdrawing a Challenge removes the invite", function()
  local t = line()
  t.Ann:Challenge("Bob"); t.flush()
  t.Ann:CancelChallenge(); t.flush()
  H.eq(t.Bob.incoming, nil)
end)

H.test("both challenge each other at once: one Duel", function()
  local t = line()
  t.Ann:Challenge("Bob"); t.Bob:Challenge("Ann"); t.flush()
  H.eq({ t.Ann.phase, t.Bob.phase }, { "class", "class" })
  H.eq(t.Ann.id, t.Bob.id)
  H.ok(t.Ann.seat ~= t.Bob.seat)
end)

H.test("rematch: a new Challenge to the last opponent, even when they would decline others", function()
  local t = line()
  t.start(); t.Bob:Surrender(); t.flush()
  t.busy.Bob = "dnd"
  t.Bob:Rematch(); t.flush()
  H.eq(t.Ann.incoming.rematch, true)
  t.Ann:Rematch(); t.flush() -- accepting by clicking Rematch too
  H.eq({ t.Ann.phase, t.Bob.phase }, { "class", "class" })
  H.eq({ t.Ann.seat, t.Bob.seat }, { 2, 1 })
end)

H.test("a declined rematch goes back to the last result", function()
  local t = line()
  t.start(); t.Bob:Surrender(); t.flush()
  t.Ann:Rematch(); t.flush()
  t.Bob:DeclineChallenge(); t.flush()
  H.eq({ t.Ann.phase, t.Ann.result }, { "over", "win" })
  t.Ann:Rematch(); t.flush()
  H.eq(t.events.Ann[#t.events.Ann - 1].data.reason, "wait")
end)

H.test("a rematch still counts after the window closed, but not much later", function()
  local t = line()
  t.start(); t.Bob:Surrender(); t.flush()
  t.Ann:Close()
  t.busy.Ann = "combat"
  t.Bob:Rematch(); t.flush()
  H.eq(t.Ann.incoming.rematch, true)
  t.Ann:DeclineChallenge(); t.flush()
  t.clock = t.clock + S.REMATCH_WINDOW
  t.Bob:Challenge("Ann"); t.flush()
  H.eq(t.Ann.incoming, nil)
  H.eq(t.events.Bob[#t.events.Bob - 1].data.reason, "combat")
end)

H.test("a timed-out class pick does not count as a missed Pick", function()
  local t = line()
  t.Ann:Challenge("Bob"); t.flush(); t.Bob:AcceptChallenge(); t.flush()
  t.Ann:LockClass(); t.flush()
  t.tick(S.PICK_TIME)
  H.eq({ t.Ann.phase, t.Ann.theirMissed, t.Bob.missed }, { "round", 0, 0 })
end)

H.test("a Show that overtakes its Lock waits for it", function()
  local t = line()
  t.start()
  t.Ann:PickCard("holystrike"); t.Bob:PickCard("manashield")
  local annLock = table.remove(t.queue, 1)
  t.Bob:Receive("Ann", annLock.text) -- Bob has both Locks: he shows
  local bobLock = table.remove(t.queue, 1)
  t.flush() -- Bob's Show reaches Ann before his Lock
  H.eq({ t.Ann.phase, t.Ann.result }, { "round", nil })
  t.Ann:Receive("Bob", bobLock.text); t.flush()
  H.eq({ t.Ann.phase, t.Bob.phase }, { "reveal", "reveal" })
  H.ok(same(t))
end)

H.test("names are matched without case: a typed name finds the player", function()
  local t = line()
  assert(t.Ann:Challenge("bob")); t.flush()
  t.Bob:AcceptChallenge(); t.flush()
  H.eq({ t.Ann.phase, t.Ann.opponent }, { "class", "Bob" })
  H.eq(t.Ann:Challenge("ANN"), false)
end)

H.test("another protocol version: a Challenge is answered with version", function()
  local t = line()
  t.Bob:Receive("Zed", "2|CHAL|55555555|x")
  H.eq(t.queue[1].text, "1|DEC|55555555|version")
  t.queue = {}
  t.Ann:Challenge("Zed")
  t.Ann:Receive("Zed", "2|DEC|" .. t.Ann.id .. "|version|whatever")
  H.eq(t.events.Ann[#t.events.Ann - 1].data.reason, "version")
end)

H.test("messages of another Duel or another player are ignored", function()
  local t = line()
  t.start()
  t.Ann:Receive("Cid", P.Encode("GG", t.Ann.id, "surrender"))
  t.Ann:Receive("Bob", P.Encode("GG", "00000000", "surrender"))
  H.eq(t.Ann.phase, "round")
end)

H.test("Practice: the Training Dummy plays a whole Duel over the same protocol", function()
  local t = line({ seed = 11 })
  local dummy = Practice.New(t.Bob, H.rng(5))
  t.Ann:Challenge("Bob"); t.flush()
  local bot = Practice.New(t.Ann, H.rng(9)) -- Ann's picks by a Bot too
  bot.session = t.Ann
  for _ = 1, 2000 do
    dummy:Tick(t.clock); t.flush()
    if t.Ann.phase == "class" and not t.Ann.mine.lock then t.Ann:LockClass() end
    if t.Ann:CanPick() then bot:Tick(t.clock) end
    t.flush()
    t.tick(0.5)
    if t.Ann.phase == "over" then break end
  end
  H.eq(t.Ann.phase, "over")
  H.ok(t.Ann.result == "win" or t.Ann.result == "loss" or t.Ann.result == "draw", tostring(t.Ann.result))
  H.ok(R.Serialize(t.Ann.duel) == R.Serialize(t.Bob.duel))
  H.eq(t.Ann.missed, 0)
end)
