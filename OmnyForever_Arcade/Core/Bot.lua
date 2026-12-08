-- Arcade: the Practice Bot's Picks. Pure: a few rules of thumb plus chance,
-- drawn from the given random function (math.random-like, [0, 1)), so tests
-- and the balance check can seed it.
local _, ns = ...

local Rules = ns.Rules
local Bot = {}
ns.Bot = Bot

-- What beats a card the bot can see (the opponent picked openly).
local COUNTER = { ATTACK = "BLOCK", BLOCK = "CONTROL", CONTROL = "ATTACK", FOCUS = "ATTACK" }

local function damageOf(card, me)
  if card.dmgPerCombo then return card.dmgPerCombo * me.combo end
  return card.dmg or 0
end

local function weighted(options, random)
  local total = 0
  for _, o in ipairs(options) do total = total + o.weight end
  if total <= 0 then return options[1].id end
  local r = random() * total
  for _, o in ipairs(options) do
    r = r - o.weight
    if r < 0 then return o.id end
  end
  return options[#options].id
end

-- The card seat plays. seen = the opponent's card id when it was picked
-- openly (nil when hidden). random = function returning [0, 1).
function Bot.Pick(duel, seat, seen, random)
  random = random or math.random
  local me, them = duel.players[seat], duel.players[3 - seat]
  local myClass = Rules.Class(me.class)
  local playable = Rules.Playable(duel, seat)

  -- The opponent's card is known: counter it with the strongest fitting card.
  if seen then
    local want = COUNTER[Rules.Card(them.class, seen).type]
    local best, bestDmg
    for _, id in ipairs(playable) do
      local card = Rules.Card(me.class, id)
      if card.type == want and not card.special then
        local dmg = damageOf(card, me)
        if not best or dmg > bestDmg then best, bestDmg = id, dmg end
      end
    end
    if best then return best end
  end

  local options = {}
  local canAttack = false
  for _, id in ipairs(playable) do
    local card = Rules.Card(me.class, id)
    if card.type == "ATTACK" then canAttack = true end
  end
  for _, id in ipairs(playable) do
    local card = Rules.Card(me.class, id)
    local w
    if card.type == "ATTACK" then
      w = 3 + damageOf(card, me) / 2
      if damageOf(card, me) * (me.buff or 1) >= them.hp then w = w + 8 end
      if card.consumeCombo and me.combo < 3 then w = w * 0.3 end
    elseif card.type == "CONTROL" then
      w = 2.5
    elseif card.type == "BLOCK" then
      w = 2 + (them.res >= 3 and 1 or 0)
    else -- FOCUS
      w = canAttack and 1.5 or 4
      if card.gain and me.res + card.gain > myClass.max + 1 then w = 0.3 end
    end
    if card.special then
      -- Saved for the moment it matters.
      if card.heal and not card.total then w = me.hp <= 9 and 6 or 0.1
      elseif card.total then w = (me.hp <= 8 and them.res >= 3) and 3 or 0.3
      elseif card.buff then w = me.res >= 3 and 2 or 0.2 end
    end
    -- Picking openly: the opponent will counter, so lose as little as possible.
    if me.openPick then
      if card.type == "ATTACK" then w = 4 - card.cost
      elseif card.type == "BLOCK" and not card.special then w = 3
      else w = 0.2 end
    end
    options[#options + 1] = { id = id, weight = math.max(w, 0) }
  end
  return weighted(options, random)
end
