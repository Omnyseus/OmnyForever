-- Arcade: Practice vs Bot. The Training Dummy is a second Session in the
-- same client, joined to the player's by a local line instead of whispers
-- (Main.lua), so Practice plays the very same protocol as a real Duel. This
-- drives the Dummy's Session: it accepts, picks a class at random and picks
-- its cards with the Bot after a short "thinking" pause. Pure.
local _, ns = ...

local Rules, Bot = ns.Rules, ns.Bot

local Practice = {}
Practice.__index = Practice
ns.Practice = Practice

-- The Dummy's name: no player can be called that (names hold no "<").
Practice.BOT = "<Training Dummy>"
-- Seconds the Dummy thinks before a Pick: THINK_MIN plus up to THINK_SPREAD.
Practice.THINK_MIN, Practice.THINK_SPREAD = 1, 2

-- session = the Dummy's Session; random = function returning [0, 1).
function Practice.New(session, random)
  return setmetatable({ session = session, random = random or math.random }, Practice)
end

-- Lets the Dummy act if it is its turn (call it as often as Session:Tick).
function Practice:Tick(now)
  local s = self.session
  if s.incoming then
    s:AcceptChallenge()
    return
  end
  if s.phase == "class" and not s.mine.lock then
    local order = Rules.CLASS_ORDER
    s:SelectClass(order[math.floor(self.random() * #order) + 1])
    s:LockClass()
  elseif s.phase == "round" and s:CanPick() then
    if not self.pickAt then self.pickAt = now + Practice.THINK_MIN + self.random() * Practice.THINK_SPREAD end
    if now >= self.pickAt then
      self.pickAt = nil
      local seen = (s:TheyAreOpen() and not s:IAmOpen()) and s.theirs.choice or nil
      s:PickCard(Bot.Pick(s.duel, s.seat, seen, self.random))
    end
  else
    self.pickAt = nil
  end
end
