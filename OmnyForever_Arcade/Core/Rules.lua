-- Arcade: the Class Duel rules. Pure (no client calls): a Duel is a plain
-- table, Resolve turns it and both Picks into the next one. Both clients run
-- this same code on the same Picks, so it must stay deterministic (no
-- randomness, no pairs() order in anything that reaches the Duel).
local _, ns = ...

local Rules = {}
ns.Rules = Rules

Rules.MAX_HP = 20
Rules.MAX_COMBO = 5
-- Extra damage an Attack deals to a Focus (the focusing player is exposed).
Rules.EXPOSED = 2
-- Extra damage a Control deals through a Block it breaks (so blocking every
-- Round does not pay: seen in the first real Duel, 2026-12-06).
Rules.GUARD_BREAK = 2
-- From this Round on every hit deals 1 more damage (Enrage) ...
Rules.ENRAGE_FROM = 13
-- ... and after this Round the player with more health wins (equal: a Draw).
Rules.MAX_ROUNDS = 15

Rules.TYPE_NAMES = { ATTACK = "Attack", CONTROL = "Control", BLOCK = "Block", FOCUS = "Focus" }
Rules.CLASS_ORDER = { "WARRIOR", "MAGE", "ROGUE", "PALADIN" }

-- Card fields: id (no "|" or ":", it travels in messages), name, type, cost,
-- icon, text; dmg (damage on a hit), dmgPerCombo (instead of dmg), stun
-- (a Control hit stuns), gain (resource on Focus), heal, buff (next Attack
-- deals buff x damage), comboOnHit, needCombo, consumeCombo (all Combo Points
-- are spent when played, hit or not), needTargetHpMax (only while the
-- opponent has at most that much health), blockGain / blockCombo / blockHeal
-- (when it blocks an Attack), special (once per Duel), total (a Block that
-- also stops Control), expose (the opponent picks openly next Round),
-- gainOnHit (resource when it hits).
local I = "Interface\\Icons\\"
Rules.CLASSES = {
  WARRIOR = {
    name = "Warrior", resource = "Rage", start = 2, regen = 1, max = 8, rageOnDamage = true,
    style = "Builds Rage from every hit, dealt or taken. Execute ends it.",
    cards = {
      { id = "heroic", name = "Heroic Strike", type = "ATTACK", cost = 1, dmg = 4, icon = I .. "Ability_Rogue_Ambush",
        text = "4 damage." },
      { id = "execute", name = "Execute", type = "ATTACK", cost = 3, dmg = 7, needTargetHpMax = 10,
        icon = I .. "INV_Sword_48", text = "7 damage. Only if the opponent has 10 health or less." },
      { id = "charge", name = "Charge", type = "CONTROL", cost = 0, dmg = 1, stun = true, gainOnHit = 1,
        icon = I .. "Ability_Warrior_Charge", text = "1 damage, stuns, +1 Rage. +2 vs Block." },
      { id = "shieldblock", name = "Shield Block", type = "BLOCK", cost = 0, blockGain = 2,
        icon = I .. "Ability_Defend", text = "Blocks an Attack: +2 Rage." },
      { id = "bloodrage", name = "Bloodrage", type = "FOCUS", cost = 0, gain = 3,
        icon = I .. "Ability_Racial_BloodRage", text = "+3 Rage." },
      { id = "reckless", name = "Recklessness", type = "FOCUS", cost = 0, special = true, gain = 1, buff = 2,
        icon = I .. "Ability_CriticalStrike", text = "+1 Rage. Your next Attack deals double damage." },
    },
  },
  MAGE = {
    name = "Mage", resource = "Mana", start = 5, regen = 1, max = 10,
    style = "Big spells from a deep Mana pool. Ice Block saves the day once.",
    cards = {
      { id = "frostbolt", name = "Frostbolt", type = "ATTACK", cost = 2, dmg = 4, icon = I .. "Spell_Frost_FrostBolt02",
        text = "4 damage." },
      { id = "pyro", name = "Pyroblast", type = "ATTACK", cost = 5, dmg = 7, icon = I .. "Spell_Fire_Fireball02",
        text = "7 damage." },
      { id = "nova", name = "Frost Nova", type = "CONTROL", cost = 2, dmg = 2, stun = true,
        icon = I .. "Spell_Frost_FrostNova", text = "2 damage, stuns. +2 vs Block." },
      { id = "manashield", name = "Mana Shield", type = "BLOCK", cost = 0, blockGain = 1,
        icon = I .. "Spell_Shadow_DetectLesserInvisibility", text = "Blocks an Attack: +1 Mana." },
      { id = "evocation", name = "Evocation", type = "FOCUS", cost = 0, gain = 4, icon = I .. "Spell_Nature_Purge",
        text = "+4 Mana." },
      { id = "iceblock", name = "Ice Block", type = "BLOCK", cost = 0, special = true, total = true, heal = 2,
        icon = I .. "Spell_Frost_Frost", text = "Blocks everything, Control too. Heals 2." },
    },
  },
  ROGUE = {
    name = "Rogue", resource = "Energy", start = 3, regen = 2, max = 6, combo = true,
    style = "Cheap strikes build Combo Points, Eviscerate cashes them in.",
    cards = {
      { id = "sinister", name = "Sinister Strike", type = "ATTACK", cost = 1, dmg = 3, comboOnHit = 1,
        icon = I .. "Spell_Shadow_RitualOfSacrifice", text = "3 damage. +1 Combo Point on a hit." },
      { id = "eviscerate", name = "Eviscerate", type = "ATTACK", cost = 2, dmgPerCombo = 3, needCombo = 1,
        consumeCombo = true, icon = I .. "Ability_Rogue_Eviscerate",
        text = "3 damage per Combo Point. Spends all, even if blocked." },
      { id = "kidney", name = "Kidney Shot", type = "CONTROL", cost = 3, dmg = 1, stun = true, comboOnHit = 1,
        icon = I .. "Ability_Rogue_KidneyShot", text = "1 damage, stuns, +1 Combo Point. +2 vs Block." },
      { id = "evasion", name = "Evasion", type = "BLOCK", cost = 0, blockCombo = 1,
        icon = I .. "Spell_Shadow_ShadowWard", text = "Blocks an Attack: +1 Combo Point." },
      { id = "adrenaline", name = "Adrenaline Rush", type = "FOCUS", cost = 0, gain = 2,
        icon = I .. "Spell_Shadow_ShadowWordDominate", text = "+2 Energy." },
      { id = "vanish", name = "Vanish", type = "BLOCK", cost = 0, special = true, total = true, expose = true,
        icon = I .. "Ability_Vanish", text = "Blocks everything. The opponent must pick openly next Round." },
    },
  },
  PALADIN = {
    name = "Paladin", resource = "Mana", start = 4, regen = 1, max = 8,
    style = "Steady strikes and the best healing. Hard to put down.",
    cards = {
      { id = "holystrike", name = "Holy Strike", type = "ATTACK", cost = 1, dmg = 3, icon = I .. "Spell_Holy_HolyBolt",
        text = "3 damage." },
      { id = "judgement", name = "Judgement", type = "ATTACK", cost = 3, dmg = 5, icon = I .. "Spell_Holy_RighteousFury",
        text = "5 damage." },
      { id = "hammer", name = "Hammer of Justice", type = "CONTROL", cost = 2, dmg = 2, stun = true,
        icon = I .. "Spell_Holy_SealOfMight", text = "2 damage, stuns. +2 vs Block." },
      { id = "divprot", name = "Divine Protection", type = "BLOCK", cost = 0, blockGain = 1, blockHeal = 1,
        icon = I .. "Spell_Holy_Restoration", text = "Blocks an Attack: +1 Mana, heals 1." },
      { id = "wisdom", name = "Seal of Wisdom", type = "FOCUS", cost = 0, gain = 2, heal = 1,
        icon = I .. "Spell_Holy_RighteousnessAura", text = "+2 Mana, heals 1." },
      { id = "layhands", name = "Lay on Hands", type = "FOCUS", cost = 0, special = true, heal = 6,
        icon = I .. "Spell_Holy_LayOnHands", text = "Heals 6." },
    },
  },
}

-- Lookups --------------------------------------------------------------------------

function Rules.Class(classKey) return Rules.CLASSES[classKey] end

function Rules.IsClass(classKey) return Rules.CLASSES[classKey] ~= nil end

function Rules.Card(classKey, cardId)
  local class = Rules.CLASSES[classKey]
  if not class then return nil end
  for _, card in ipairs(class.cards) do
    if card.id == cardId then return card end
  end
end

-- The card a player who did not pick in time plays: the class's free Block
-- (cost 0, not a special). Every class has exactly one.
function Rules.AutoCard(classKey)
  for _, card in ipairs(Rules.CLASSES[classKey].cards) do
    if card.type == "BLOCK" and card.cost == 0 and not card.special then return card.id end
  end
end

-- A Duel ---------------------------------------------------------------------------

local function newPlayer(classKey)
  local class = Rules.CLASSES[classKey]
  return { class = classKey, hp = Rules.MAX_HP, res = class.start, combo = 0, used = {}, buff = 1,
    openPick = false, stunImmune = false }
end

-- A new Duel, seat 1 against seat 2, Round 1. Unknown classes are an error.
function Rules.NewDuel(class1, class2)
  assert(Rules.CLASSES[class1] and Rules.CLASSES[class2], "unknown class")
  return { round = 1, players = { newPlayer(class1), newPlayer(class2) }, winner = nil }
end

local function copy(t)
  if type(t) ~= "table" then return t end
  local c = {}
  for k, v in pairs(t) do c[k] = copy(v) end
  return c
end
Rules.Copy = copy

-- Whether seat may play cardId now: true, or false and why (shown on the card).
function Rules.CanPlay(duel, seat, cardId)
  local me, them = duel.players[seat], duel.players[3 - seat]
  local card = Rules.Card(me.class, cardId)
  if not card then return false, "Unknown card" end
  if duel.winner then return false, "Duel over" end
  if card.special and me.used[cardId] then return false, "Used" end
  if me.res < card.cost then return false, "Not enough " .. Rules.CLASSES[me.class].resource end
  if card.needCombo and me.combo < card.needCombo then return false, "Needs a Combo Point" end
  if card.needTargetHpMax and them.hp > card.needTargetHpMax then
    return false, "Target above " .. card.needTargetHpMax .. " health"
  end
  return true
end

-- The ids seat may play now, in card order.
function Rules.Playable(duel, seat)
  local ids = {}
  for _, card in ipairs(Rules.CLASSES[duel.players[seat].class].cards) do
    if Rules.CanPlay(duel, seat, card.id) then ids[#ids + 1] = card.id end
  end
  return ids
end

-- The seats that must pick openly (first) this Round: stunned or exposed.
function Rules.OpenSeats(duel)
  local seats = {}
  for seat = 1, 2 do
    if duel.players[seat].openPick then seats[#seats + 1] = seat end
  end
  return seats
end

-- One word for what happened between two cards (the reveal's headline).
function Rules.Keyword(a, b)
  local ta, tb = a.type, b.type
  local function pair(x, y) return (ta == x and tb == y) or (ta == y and tb == x) end
  if ta == "ATTACK" and tb == "ATTACK" then return "TRADE" end
  if pair("ATTACK", "BLOCK") then return "BLOCKED" end
  if pair("ATTACK", "CONTROL") then return "INTERRUPTED" end
  if pair("ATTACK", "FOCUS") then return "EXPOSED" end
  if pair("CONTROL", "BLOCK") then return ((ta == "BLOCK" and a.total) or (tb == "BLOCK" and b.total)) and "BLOCKED" or "GUARD BROKEN" end
  if pair("CONTROL", "FOCUS") then return "FIZZLED" end
  if ta == "CONTROL" and tb == "CONTROL" then return "CLASH" end
  return "STANDOFF"
end

-- Whether card a beats card b (1), loses to it (-1) or neither (0): Attack
-- beats Control and Focus, Control beats Block (not a total one) and Focus,
-- Block beats Attack.
function Rules.Beats(a, b)
  local function wins(x, y)
    if x.type == "ATTACK" then return y.type == "CONTROL" or y.type == "FOCUS" end
    if x.type == "CONTROL" then return (y.type == "BLOCK" and not y.total) or y.type == "FOCUS" end
    if x.type == "BLOCK" then return y.type == "ATTACK" or (x.total and y.type == "CONTROL") end
    return false
  end
  if wins(a, b) then return 1 end
  if wins(b, a) then return -1 end
  return 0
end

-- Resolves one Round. picks = { cardId of seat 1, cardId of seat 2 } (both
-- must be playable; an error otherwise). Returns the next Duel (the given
-- one is not changed) and the events in order, without player names (the
-- UI words them, Core/Narrate.lua): { seat = who did it (nil: about the
-- Duel), kind, card = the card's name, other = the other card's name, dmg,
-- stun (true: stunned, false: immune), gains (text like "+1 Mana, heals 1"),
-- text = a plain line for both }. Kinds: hit, blocked, interrupted, clash,
-- stopped, broke (Control through a Block), disrupted (Control through a
-- Focus), fizzled, held (a Block that blocked), idle (nothing to block),
-- heal, expose, focus, info.
function Rules.Resolve(duel, picks)
  for seat = 1, 2 do
    local ok, why = Rules.CanPlay(duel, seat, picks[seat])
    if not ok then error("seat " .. seat .. ": " .. tostring(why), 2) end
  end
  local d = copy(duel)
  local P = d.players
  local cards = { Rules.Card(P[1].class, picks[1]), Rules.Card(P[2].class, picks[2]) }
  local immune = { P[1].stunImmune, P[2].stunImmune }
  local comboBefore = { P[1].combo, P[2].combo }
  local enrage = d.round >= Rules.ENRAGE_FROM and 1 or 0
  local fx = {}
  for seat = 1, 2 do fx[seat] = { dmg = 0, heal = 0, gain = 0, combo = 0, dealt = false, stunned = false, exposed = false } end
  local events = {}
  local function say(seat, kind, text, extra)
    local e = extra or {}
    e.seat, e.kind, e.text = seat, kind, text
    if seat then e.card, e.other = cards[seat].name, cards[3 - seat].name end
    events[#events + 1] = e
  end

  for seat = 1, 2 do
    local p, card = P[seat], cards[seat]
    p.openPick, p.stunImmune = false, false
    p.res = p.res - card.cost
    if card.special then p.used[card.id] = true end
    if card.consumeCombo then p.combo = 0 end
  end

  for seat = 1, 2 do
    local other = 3 - seat
    local me, mine, theirs = P[seat], cards[seat], cards[other]
    local res = Rules.CLASSES[me.class].resource
    if mine.type == "ATTACK" then
      local mult = me.buff or 1
      me.buff = 1
      if theirs.type == "BLOCK" then
        say(seat, "blocked", mine.name .. " is blocked by " .. theirs.name .. (mult > 1 and ", Recklessness wasted." or "."),
          { wasted = mult > 1 })
      else
        local dmg = (mine.dmgPerCombo and mine.dmgPerCombo * comboBefore[seat] or mine.dmg) * mult + enrage
        if theirs.type == "FOCUS" then dmg = dmg + Rules.EXPOSED end
        fx[other].dmg = fx[other].dmg + dmg
        fx[seat].dealt = true
        if mine.comboOnHit then fx[seat].combo = fx[seat].combo + mine.comboOnHit end
        local how = theirs.type == "CONTROL" and (", interrupting " .. theirs.name)
          or theirs.type == "FOCUS" and " (exposed +" .. Rules.EXPOSED .. ")" or ""
        say(seat, "hit", mine.name .. " hits for " .. dmg .. how .. (mult > 1 and ", doubled by Recklessness." or "."),
          { dmg = dmg, interrupts = theirs.type == "CONTROL", exposed = theirs.type == "FOCUS", doubled = mult > 1 })
      end
    elseif mine.type == "CONTROL" then
      if theirs.type == "ATTACK" then
        say(seat, "interrupted", mine.name .. " is interrupted.")
      elseif theirs.type == "CONTROL" then
        say(seat, "clash", mine.name .. " clashes with " .. theirs.name .. ".")
      elseif theirs.total then
        say(seat, "stopped", mine.name .. " is stopped by " .. theirs.name .. ".")
      else
        local dmg = mine.dmg + enrage + (theirs.type == "BLOCK" and Rules.GUARD_BREAK or 0)
        fx[other].dmg = fx[other].dmg + dmg
        fx[seat].dealt = true
        if mine.gainOnHit then fx[seat].gain = fx[seat].gain + mine.gainOnHit end
        if mine.comboOnHit then fx[seat].combo = fx[seat].combo + mine.comboOnHit end
        local stun = mine.stun and not immune[other]
        if stun then fx[other].stunned = true end
        local how = theirs.type == "BLOCK" and (" breaks " .. theirs.name) or (" stops " .. theirs.name)
        say(seat, theirs.type == "BLOCK" and "broke" or "disrupted",
          mine.name .. how .. " for " .. dmg .. (stun and ", stunned!" or ", no stun (immune)."),
          { dmg = dmg, stun = stun and true or false })
      end
    elseif mine.type == "BLOCK" then
      if theirs.type == "ATTACK" then
        local bits = {}
        if mine.blockGain then fx[seat].gain = fx[seat].gain + mine.blockGain; bits[#bits + 1] = "+" .. mine.blockGain .. " " .. res end
        if mine.blockCombo then fx[seat].combo = fx[seat].combo + mine.blockCombo; bits[#bits + 1] = "+" .. mine.blockCombo .. " Combo" end
        if mine.blockHeal then fx[seat].heal = fx[seat].heal + mine.blockHeal; bits[#bits + 1] = "heals " .. mine.blockHeal end
        local gains = table.concat(bits, ", ")
        say(seat, "held", mine.name .. " holds" .. (gains ~= "" and (": " .. gains) or "") .. ".", { gains = gains })
      elseif theirs.type ~= "CONTROL" and not mine.total then
        say(seat, "idle", mine.name .. " waits, nothing to block.")
      end
      if mine.heal then fx[seat].heal = fx[seat].heal + mine.heal; say(seat, "heal", mine.name .. " heals " .. mine.heal .. ".", { heal = mine.heal }) end
      if mine.expose then fx[other].exposed = true; say(seat, "expose", mine.name .. ": the opponent picks openly next Round.") end
    elseif mine.type == "FOCUS" then
      if theirs.type == "CONTROL" then
        say(seat, "fizzled", mine.name .. " fizzles.")
      else
        local bits = {}
        if mine.gain then fx[seat].gain = fx[seat].gain + mine.gain; bits[#bits + 1] = "+" .. mine.gain .. " " .. res end
        if mine.heal then fx[seat].heal = fx[seat].heal + mine.heal; bits[#bits + 1] = "heals " .. mine.heal end
        if mine.buff then me.buff = mine.buff; bits[#bits + 1] = "next Attack x" .. mine.buff end
        local gains = table.concat(bits, ", ")
        say(seat, "focus", mine.name .. ": " .. gains .. ".", { gains = gains })
      end
    end
  end

  for seat = 1, 2 do
    local p, f, class = P[seat], fx[seat], Rules.CLASSES[P[seat].class]
    p.hp = math.min(Rules.MAX_HP, p.hp - f.dmg + f.heal)
    local gain = f.gain
    if class.rageOnDamage then gain = gain + (f.dealt and 1 or 0) + (f.dmg > 0 and 1 or 0) end
    p.res = math.min(class.max, p.res + gain + class.regen)
    if class.combo then p.combo = math.min(Rules.MAX_COMBO, p.combo + f.combo) end
    if f.stunned then p.openPick, p.stunImmune = true, true end
    if f.exposed then p.openPick = true end
  end

  local down1, down2 = P[1].hp <= 0, P[2].hp <= 0
  if down1 and down2 then
    -- Both fell: the one who stands less deep in the negative wins.
    d.winner = P[1].hp > P[2].hp and 1 or P[2].hp > P[1].hp and 2 or "draw"
  elseif down1 then d.winner = 2
  elseif down2 then d.winner = 1
  elseif d.round >= Rules.MAX_ROUNDS then
    d.winner = P[1].hp > P[2].hp and 1 or P[2].hp > P[1].hp and 2 or "draw"
    say(nil, "info", "Round " .. Rules.MAX_ROUNDS .. " is over: " ..
      (d.winner == "draw" and "equal health, a draw." or "more health wins."))
  end
  if not d.winner and d.round + 1 == Rules.ENRAGE_FROM then say(nil, "info", "Enrage: every hit deals 1 more damage from now on.") end
  d.round = d.round + 1
  return d, events
end

-- Ends the Duel for a seat that gave up (Surrender, three missed Picks or
-- leaving): the other seat wins. Returns the next Duel.
function Rules.Concede(duel, seat)
  local d = copy(duel)
  if not d.winner then d.winner = 3 - seat end
  return d
end

-- A text that is equal on both clients exactly when the Duels are (for the checksum).
function Rules.Serialize(duel)
  local parts = { tostring(duel.round), tostring(duel.winner) }
  for seat = 1, 2 do
    local p = duel.players[seat]
    local used = {}
    for id, on in pairs(p.used) do if on then used[#used + 1] = id end end
    table.sort(used)
    parts[#parts + 1] = table.concat({ p.class, p.hp, p.res, p.combo, p.buff, tostring(p.openPick),
      tostring(p.stunImmune), table.concat(used, "+") }, ",")
  end
  return table.concat(parts, ";")
end
