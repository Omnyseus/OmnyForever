-- Arcade: one player's side of a Class Duel against one opponent: the
-- Challenge, the class pick, the Rounds with their hidden Picks (Lock, then
-- Show: commit-reveal), the Pick timer, giving up and calling off. Pure: the
-- client is injected (send, now, random, busyReason, notify), so two Sessions
-- joined by a fake whisper line can play a whole Duel in a test.
--
-- Both clients run the same Rules on the same Picks; each Lock carries a
-- checksum of the Duel so far, a mismatch calls the Duel off ("desync").
--
-- Fields the UI reads (do not change them from outside):
--   phase      "idle", "challenging", "class", "round", "reveal" or "over"
--   opponent   their name; seat = mine (1 = the challenger, 2 = the challenged)
--   incoming   a Challenge to answer: { from, id, deadline, rematch } or nil
--   myClass    the class picked (or about to be) for the next Duel
--   duel       the Rules Duel (from the first Round on)
--   mine/theirs  this Round's Picks: { lock, choice, auto, shown } (theirs.choice only once shown)
--   deadline   when my Pick is due (nil while I wait for an open Pick)
--   missed     my Picks in a row the timer made; theirMissed the same for them
--   last       the last revealed Round: { round, picks, events, before, auto, keyword }
--   log        every revealed Round's { round, picks, events, auto } in order
--   result     "win", "loss", "draw" or "calledoff" once over; endReason why
local _, ns = ...

local Rules, Hash, Protocol = ns.Rules, ns.Hash, ns.Protocol

local Session = {}
Session.__index = Session
ns.Session = Session

-- Incoming message handlers by type (filled further down).
local handlers = {}

Session.PICK_TIME = 30 -- seconds for a Pick (and for the class)
Session.REPLY_TIME = 30 -- seconds to answer a Challenge
Session.WAIT_TIME = 35 -- seconds the challenger waits for an answer
Session.GRACE = 60 -- silence beyond PICK_TIME before the Duel is called off
Session.REVEAL_TIME = 5 -- seconds a revealed Round stays before the next one
Session.MAX_MISSED = 3 -- timer Picks in a row that count as giving up
Session.SPAM_WINDOW = 60 -- a new Challenge from the same player this soon after one that was declined, withdrawn or unanswered is declined ("wait")
Session.REMATCH_WINDOW = 300 -- seconds after a Duel a Challenge from the same opponent counts as a rematch

-- Whether two names are the same player (the game ignores case: a typed
-- "un ravell" whispers "Un Ravell").
local function sameName(a, b)
  return type(a) == "string" and type(b) == "string" and a:lower() == b:lower()
end
Session.SameName = sameName

local function token(random)
  return string.format("%08d", math.floor(random() * 100000000))
end

-- opts: me (own name), send(target, text) (a whisper), now() (seconds),
-- random() ([0, 1)), busyReason() (nil, or why to decline every Challenge:
-- "dnd", "combat", "instance"), notify(kind, data) (see the end of the file),
-- defaultClass (preselected class key).
function Session.New(opts)
  local s = setmetatable({}, Session)
  s.me, s.send, s.now = opts.me, opts.send, opts.now
  s.random = opts.random or math.random
  s.busyReason = opts.busyReason or function() return nil end
  s.notify = opts.notify or function() end
  s.myClass = Rules.IsClass(opts.defaultClass) and opts.defaultClass or Rules.CLASS_ORDER[1]
  s.phase = "idle"
  s.lastChallenge = {}
  s.log = {}
  return s
end

-- Free for a new Duel (nothing running, no Challenge sent).
function Session:IsFree() return self.phase == "idle" or self.phase == "over" end
local function isFree(self) return self:IsFree() end

function Session:InDuel() return self.phase == "class" or self.phase == "round" or self.phase == "reveal" end

function Session:_sendOpponent(msgType, ...) self.send(self.opponent, Protocol.Encode(msgType, ...)) end

function Session:_changed() self.notify("changed") end

-- Challenge -----------------------------------------------------------------------

-- Challenges target (a rematch when it is the last opponent). A Challenge
-- from target waiting for an answer is accepted instead. true, or false and why.
function Session:Challenge(target)
  if not isFree(self) then return false, "busy" end
  if type(target) ~= "string" or target == "" then return false, "no target" end
  if sameName(target, self.me) then return false, "self" end
  if self.incoming and sameName(self.incoming.from, target) then return self:AcceptChallenge() end
  if self.incoming then self:DeclineChallenge("busy") end
  -- A rematch keeps the last result on show while it waits for the answer.
  self.rematching = self.phase == "over" and sameName(target, self.opponent)
  if self.rematching then target = self.opponent end
  if not self.rematching then self.duel, self.result, self.endReason, self.last, self.log = nil, nil, nil, nil, {} end
  self.phase, self.opponent, self.id = "challenging", target, token(self.random)
  self.deadline = self.now() + Session.WAIT_TIME
  self:_sendOpponent("CHAL", self.id)
  self:_changed()
  return true
end

-- The Challenge sent is over without a Duel: back to the last result (a
-- rematch) or to nothing.
function Session:_challengeEnded()
  self.phase = self.rematching and "over" or "idle"
  self.rematching = nil
end

function Session:CancelChallenge()
  if self.phase ~= "challenging" then return end
  self:_sendOpponent("CAN", self.id)
  self:_challengeEnded()
  self:_changed()
end

function Session:AcceptChallenge()
  local inv = self.incoming
  if not inv or not isFree(self) then return false, "no challenge" end
  self.incoming = nil
  self.opponent, self.id, self.seat = inv.from, inv.id, 2
  self:_sendOpponent("ACC", self.id)
  self:_startClassPick()
  return true
end

-- Declines the Challenge waiting for an answer (reason: "declined" by
-- default, "timeout", "busy").
function Session:DeclineChallenge(reason)
  local inv = self.incoming
  if not inv then return end
  self.incoming = nil
  self.lastChallenge[inv.from] = self.now()
  self.send(inv.from, Protocol.Encode("DEC", inv.id, reason or "declined"))
  self:_changed()
end

-- Class pick ------------------------------------------------------------------------

function Session:_startClassPick()
  local now = self.now()
  self.phase, self.round = "class", 0
  self.duel, self.result, self.endReason, self.last, self.log = nil, nil, nil, nil, {}
  self.mine, self.theirs, self.pending = {}, {}, {}
  self.missed, self.theirMissed = 0, 0
  self.deadline, self.heard = now + Session.PICK_TIME, now
  self.notify("started", { opponent = self.opponent, seat = self.seat })
  self:_changed()
end

function Session:SelectClass(classKey)
  if self.phase ~= "class" or self.mine.lock or not Rules.IsClass(classKey) then return false end
  self.myClass = classKey
  self:_changed()
  return true
end

function Session:LockClass()
  if self.phase ~= "class" or self.mine.lock then return false end
  self:_lock(self.myClass, false)
  return true
end

-- Rounds ------------------------------------------------------------------------------

local function otherSeat(self) return 3 - self.seat end

function Session:IAmOpen() return self.duel ~= nil and self.duel.players[self.seat].openPick end
function Session:TheyAreOpen() return self.duel ~= nil and self.duel.players[otherSeat(self)].openPick end

function Session:_checksum()
  return self.duel and Hash.Of(Rules.Serialize(self.duel)) or "-"
end

-- Whether my Pick may be shown now: both Locks are in, or the Round is an
-- open one (I pick openly, or I answer an open Pick already shown).
function Session:_mayShow()
  local mine, theirs = self.mine, self.theirs
  if not mine.lock or mine.shown then return false end
  if theirs.lock then return true end
  return self.phase == "round" and (self:IAmOpen() or theirs.choice ~= nil)
end

function Session:_lock(choice, auto)
  local salt = token(self.random)
  self.mine = { choice = choice, salt = salt, lock = Hash.Commit(choice, salt), auto = auto }
  self:_sendOpponent("LOCK", self.id, self.round, self.mine.lock, self:_checksum())
  if self:_mayShow() then self:_show() end
  self:_changed()
end

function Session:_show()
  local mine = self.mine
  mine.shown = true
  self:_sendOpponent("SHOW", self.id, self.round, mine.choice, mine.salt, mine.auto and "1" or "0")
  self:_tryResolve()
end

-- Whether I may pick a card now (my Pick is not made, and an open Pick of
-- theirs is shown already).
function Session:CanPick()
  if self.phase ~= "round" or self.mine.lock then return false end
  if self:TheyAreOpen() and not self:IAmOpen() and self.theirs.choice == nil then return false end
  return true
end

function Session:PickCard(cardId)
  if not self:CanPick() then return false, "not now" end
  local ok, why = Rules.CanPlay(self.duel, self.seat, cardId)
  if not ok then return false, why end
  self.missed = 0
  self:_lock(cardId, false)
  return true
end

function Session:_startRound()
  local now = self.now()
  self.phase, self.round = "round", self.duel.round
  self.mine, self.theirs = {}, {}
  self.heard = now
  -- Answering an open Pick: the timer starts once it is shown.
  if self:TheyAreOpen() and not self:IAmOpen() then self.deadline = nil else self.deadline = now + Session.PICK_TIME end
  local pending = self.pending
  self.pending = {}
  for _, m in ipairs(pending) do handlers[m.type](self, m.from, m.fields) end
  self:_changed()
end

function Session:_tryResolve()
  local mine, theirs = self.mine, self.theirs
  if not mine.shown or theirs.choice == nil then return end
  local seat, other = self.seat, otherSeat(self)
  if self.round == 0 then
    local classes = {}
    classes[seat], classes[other] = mine.choice, theirs.choice
    self.duel = Rules.NewDuel(classes[1], classes[2])
    self.notify("dueling", { myClass = mine.choice, theirClass = theirs.choice })
    self:_startRound()
    return
  end
  local picks, auto = {}, {}
  picks[seat], picks[other] = mine.choice, theirs.choice
  auto[seat], auto[other] = mine.auto and true or false, theirs.auto and true or false
  local before = self.duel
  local duel, events = Rules.Resolve(before, picks)
  local cards = { Rules.Card(before.players[1].class, picks[1]), Rules.Card(before.players[2].class, picks[2]) }
  self.last = { round = before.round, picks = picks, events = events, before = before, auto = auto,
    keyword = Rules.Keyword(cards[1], cards[2]) }
  self.log[#self.log + 1] = self.last
  self.duel = duel
  self.phase, self.revealUntil, self.deadline = "reveal", self.now() + Session.REVEAL_TIME, nil
  self.notify("revealed", self.last)
  self:_changed()
end

-- The end ------------------------------------------------------------------------------

function Session:_finish(reason)
  local w = self.duel and self.duel.winner
  self.result = (w == "draw" and "draw") or (w == self.seat and "win") or (w and "loss") or "calledoff"
  self.phase, self.endReason, self.deadline, self.endedAt = "over", reason, nil, self.now()
  local mineP = self.duel and self.duel.players[self.seat]
  local theirsP = self.duel and self.duel.players[otherSeat(self)]
  self.notify("ended", { result = self.result, reason = reason, opponent = self.opponent,
    myClass = mineP and mineP.class, theirClass = theirsP and theirsP.class,
    rounds = self.duel and (self.duel.round - 1) or 0, myHp = mineP and mineP.hp, theirHp = theirsP and theirsP.hp })
  self:_changed()
end

-- Gives up (reason: "surrender", "afk", "closed"): the opponent wins. Before
-- the first Round (no classes yet) it calls the Duel off instead.
function Session:Surrender(reason)
  if not self:InDuel() then return false end
  -- Already decided (the last Round's reveal): nothing left to give up.
  if self.duel and self.duel.winner then return false end
  reason = reason or "surrender"
  if not self.duel then return self:CallOff(reason) end
  self:_sendOpponent("GG", self.id, reason)
  if not self.duel.winner then self.duel = Rules.Concede(self.duel, self.seat) end
  self:_finish(reason)
  return true
end

-- Ends the Duel without a result (reason: "desync", "cheat", "noresponse", ...).
function Session:CallOff(reason)
  if not self:InDuel() then return false end
  self:_sendOpponent("BYE", self.id, reason)
  self.duel = nil
  self:_finish(reason)
  return true
end

-- Leaves the result behind (the Duel window closes).
function Session:Close()
  if self:InDuel() then return self:Surrender("closed") end
  if self.phase == "over" then
    self.phase = "idle"
    self:_changed()
  end
  return true
end

-- Rematch: a new Challenge to the last opponent (or accepting theirs).
function Session:Rematch()
  if self.phase ~= "over" or not self.opponent then return false end
  return self:Challenge(self.opponent)
end

-- Incoming messages ---------------------------------------------------------------------

-- Whether a message belongs to the running Duel (its id, from its opponent).
local function ours(self, from, id)
  return sameName(from, self.opponent) and id == self.id
end

-- A whisper from `from` with Omny Arcade's prefix. PING and PONG are not the
-- Session's (the lobby answers them).
function Session:Receive(from, text)
  local msg = Protocol.Decode(text)
  if not msg then return end
  if msg.version ~= Protocol.VERSION then
    if msg.type == "CHAL" then
      self.send(from, Protocol.Encode("DEC", msg.fields[1] or "0", "version"))
    elseif msg.type == "DEC" and msg.fields[2] == "version" then
      handlers.DEC(self, from, { msg.fields[1], "version" })
    end
    return
  end
  -- The opponent may start the next Round while this client still shows
  -- the last one: keep its Lock and Show for when this one gets there.
  if (msg.type == "LOCK" or msg.type == "SHOW") and self.phase == "reveal" and ours(self, from, msg.fields[1])
    and tonumber(msg.fields[2]) == self.duel.round then
    self.pending[#self.pending + 1] = { type = msg.type, from = from, fields = msg.fields }
    return
  end
  local handler = handlers[msg.type]
  if handler then handler(self, from, msg.fields) end
end

function handlers.CHAL(self, from, f)
  local id = f[1]
  -- We challenged each other at the same moment: the smaller id wins on both sides.
  if self.phase == "challenging" and sameName(from, self.opponent) then
    if id < self.id then
      self:_challengeEnded()
      self.incoming = { from = from, id = id, deadline = self.now() + Session.REPLY_TIME }
      self:AcceptChallenge()
    end
    return
  end
  if not isFree(self) or (self.incoming and not sameName(self.incoming.from, from)) then
    self.send(from, Protocol.Encode("DEC", id, "busy"))
    return
  end
  -- A rematch (the last opponent, soon after the Duel) is not declined for
  -- Do not disturb, combat or an instance; asking too often is.
  local rematch = sameName(from, self.opponent) and self.result ~= nil and self.endedAt ~= nil
    and self.now() - self.endedAt < Session.REMATCH_WINDOW
  local reason = not rematch and self.busyReason()
  if reason then
    self.send(from, Protocol.Encode("DEC", id, reason))
    return
  end
  local last = self.lastChallenge[from]
  if last and self.now() - last < Session.SPAM_WINDOW then
    self.send(from, Protocol.Encode("DEC", id, "wait"))
    return
  end
  self.incoming = { from = from, id = id, deadline = self.now() + Session.REPLY_TIME, rematch = rematch }
  self.notify("challenged", self.incoming)
  self:_changed()
end

function handlers.ACC(self, from, f)
  if self.phase ~= "challenging" or not ours(self, from, f[1]) then return end
  self.seat, self.opponent = 1, from -- their name as the game writes it
  self:_startClassPick()
end

function handlers.DEC(self, from, f)
  if self.phase ~= "challenging" or not ours(self, from, f[1]) then return end
  self:_challengeEnded()
  self.notify("declined", { from = from, reason = f[2] })
  self:_changed()
end

function handlers.CAN(self, from, f)
  local inv = self.incoming
  if not inv or not sameName(inv.from, from) or inv.id ~= f[1] then return end
  self.incoming = nil
  self.lastChallenge[from] = self.now()
  self.notify("challengeGone", { from = from, reason = "cancelled" })
  self:_changed()
end

function handlers.LOCK(self, from, f)
  if (self.phase ~= "class" and self.phase ~= "round") or not ours(self, from, f[1]) then return end
  if tonumber(f[2]) ~= self.round or self.theirs.lock then return end
  if self.phase == "round" and f[4] ~= self:_checksum() then
    self:CallOff("desync")
    return
  end
  self.theirs.lock, self.heard = f[3], self.now()
  self.notify("theyLocked", { round = self.round })
  local early = self.theirs.early
  if early then
    self.theirs.early = nil
    return handlers.SHOW(self, from, early)
  end
  if self:_mayShow() then self:_show() end
  self:_changed()
end

function handlers.SHOW(self, from, f)
  if (self.phase ~= "class" and self.phase ~= "round") or not ours(self, from, f[1]) then return end
  if tonumber(f[2]) ~= self.round or self.theirs.choice ~= nil then return end
  -- A Show that overtook its Lock waits for it.
  if self.theirs.lock == nil then
    self.theirs.early = f
    return
  end
  local choice, salt = f[3], f[4]
  local valid = self.theirs.lock ~= nil and Hash.Commit(choice, salt) == self.theirs.lock
  if valid then
    if self.round == 0 then valid = Rules.IsClass(choice)
    else valid = Rules.CanPlay(self.duel, otherSeat(self), choice) == true end
  end
  if not valid then
    self:CallOff("cheat")
    return
  end
  self.theirs.choice, self.theirs.auto, self.heard = choice, f[5] == "1", self.now()
  if self.round > 0 then self.theirMissed = self.theirs.auto and (self.theirMissed or 0) + 1 or 0 end
  if self.phase == "round" and self:TheyAreOpen() and not self:IAmOpen() and not self.mine.lock then
    self.deadline = self.now() + Session.PICK_TIME
    self.notify("openPick", { card = choice })
  end
  if self:_mayShow() then self:_show() else self:_tryResolve() end
  self:_changed()
end

function handlers.GG(self, from, f)
  if not self:InDuel() or not ours(self, from, f[1]) then return end
  if not self.duel then
    self.duel = nil
    self:_finish(f[2])
    return
  end
  if not self.duel.winner then self.duel = Rules.Concede(self.duel, otherSeat(self)) end
  self:_finish(f[2])
end

function handlers.BYE(self, from, f)
  if not self:InDuel() or not ours(self, from, f[1]) then return end
  self.duel = nil
  self:_finish(f[2])
end

-- Time -------------------------------------------------------------------------------------

-- Moves the timers on: call it often (the UI does a few times a second).
function Session:Tick()
  local now = self.now()
  if self.incoming and now >= self.incoming.deadline then
    local from = self.incoming.from
    self:DeclineChallenge("timeout")
    self.notify("challengeGone", { from = from, reason = "timeout" })
  end
  if self.phase == "challenging" and now >= self.deadline then
    self:_challengeEnded()
    self.notify("declined", { from = self.opponent, reason = "noanswer" })
    self:_changed()
    return
  end
  if self.phase == "reveal" and now >= self.revealUntil then
    if self.duel.winner then self:_finish(nil) else self:_startRound() end
    return
  end
  if self.phase == "class" and not self.mine.lock and now >= self.deadline then
    self:_lock(self.myClass, true)
  elseif self.phase == "round" and not self.mine.lock and self.deadline and now >= self.deadline then
    self.missed = (self.missed or 0) + 1
    if self.missed >= Session.MAX_MISSED then
      self:Surrender("afk")
      return
    end
    self:_lock(Rules.AutoCard(self.duel.players[self.seat].class), true)
  end
  if (self.phase == "class" or self.phase == "round") and self.theirs.choice == nil
    and now - self.heard > Session.PICK_TIME + Session.GRACE then
    self:CallOff("noresponse")
  end
end

-- notify(kind, data) kinds: "changed" (anything the UI shows), "challenged"
-- (incoming), "challengeGone" ({ from, reason }), "declined" ({ from, reason:
-- declined, busy, dnd, combat, instance, timeout, wait, version, noanswer}),
-- "started" (the class pick began), "dueling" ({ myClass, theirClass }),
-- "theyLocked" ({ round }: their hidden Pick is made), "openPick" ({ card }), "revealed" (last), "ended" ({ result, reason,
-- opponent, myClass, theirClass, rounds, myHp, theirHp }).
