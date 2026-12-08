local H = require("harness")
local ns = H.loadCore()
local R = ns.Rules

print("Rules")

-- A Duel after one Round of picks (seat 1, seat 2), with optional setup.
local function play(c1, c2, picks, setup)
  local d = R.NewDuel(c1, c2)
  if setup then setup(d) end
  return R.Resolve(d, picks)
end

H.test("a new Duel starts at full health with each class's starting resource", function()
  local d = R.NewDuel("WARRIOR", "MAGE")
  H.eq(d.round, 1)
  H.eq({ d.players[1].hp, d.players[2].hp }, { R.MAX_HP, R.MAX_HP })
  H.eq({ d.players[1].res, d.players[2].res }, { R.CLASSES.WARRIOR.start, R.CLASSES.MAGE.start })
  H.eq(d.winner, nil)
end)

H.test("every class has six cards: two Attacks, a Control, a free Block, a Focus and one special", function()
  for _, class in ipairs(R.CLASS_ORDER) do
    local count, specials = { ATTACK = 0, CONTROL = 0, BLOCK = 0, FOCUS = 0 }, 0
    for _, c in ipairs(R.CLASSES[class].cards) do
      count[c.type] = count[c.type] + 1
      if c.special then specials = specials + 1 end
      H.ok(not c.id:find("[|:]"), class .. " card id must not hold | or :")
    end
    H.eq(#R.CLASSES[class].cards, 6, class)
    H.eq(specials, 1, class .. " specials")
    H.ok(count.ATTACK == 2 and count.CONTROL == 1 and count.FOCUS >= 1 and count.BLOCK >= 1, class .. " card types")
    H.eq(R.Card(class, R.AutoCard(class)).cost, 0, class .. " auto card is free")
  end
end)

H.test("Attack against Block: blocked, the blocker gets the block bonus", function()
  local d, events = play("PALADIN", "WARRIOR", { "holystrike", "shieldblock" })
  H.eq(d.players[2].hp, R.MAX_HP)
  -- Rage: start 2 + 2 for the block + 1 regen.
  H.eq(d.players[2].res, 2 + 2 + 1)
  H.eq(events[1].text, "Holy Strike is blocked by Shield Block.")
end)

H.test("Control against Block breaks it, deals damage and stuns", function()
  local d, events = play("PALADIN", "WARRIOR", { "hammer", "shieldblock" })
  H.eq(d.players[2].hp, R.MAX_HP - (2 + R.GUARD_BREAK))
  H.eq({ events[1].kind, events[1].dmg, events[1].stun, events[1].other }, { "broke", 4, true, "Shield Block" })
  H.eq(d.players[2].openPick, true)
  H.eq(d.players[2].stunImmune, true)
end)

H.test("Attack interrupts Control", function()
  local d = play("PALADIN", "WARRIOR", { "holystrike", "charge" })
  H.eq(d.players[2].hp, R.MAX_HP - 3)
  H.eq(d.players[1].hp, R.MAX_HP)
  H.eq(d.players[1].openPick, false)
end)

H.test("Attack against Attack: both hit", function()
  local d = play("PALADIN", "MAGE", { "holystrike", "frostbolt" })
  H.eq({ d.players[1].hp, d.players[2].hp }, { R.MAX_HP - 4, R.MAX_HP - 3 })
end)

H.test("an Attack hits a Focus for 2 more (exposed), the Focus still works", function()
  local d = play("MAGE", "PALADIN", { "frostbolt", "wisdom" })
  -- 20 - (4 + 2) + 1 heal
  H.eq(d.players[2].hp, R.MAX_HP - 6 + 1)
  H.eq(d.players[2].res, 4 + 2 + 1)
end)

H.test("Control against Focus: the Focus fizzles and the focusing player is stunned", function()
  local d = play("MAGE", "PALADIN", { "nova", "wisdom" })
  H.eq(d.players[2].hp, R.MAX_HP - 2)
  H.eq(d.players[2].res, 4 + 1)
  H.eq(d.players[2].openPick, true)
end)

H.test("a stunned player cannot be stunned again in the Round they pick openly", function()
  local d = play("MAGE", "ROGUE", { "nova", "evasion" })
  H.eq(R.OpenSeats(d), { 2 })
  local events
  d, events = R.Resolve(d, { "nova", "evasion" })
  H.eq(d.players[2].hp, R.MAX_HP - 2 * (2 + R.GUARD_BREAK))
  H.eq(events[1].stun, false)
  H.eq(d.players[2].openPick, false)
  H.eq(R.OpenSeats(d), {})
end)

H.test("a total Block stops Control too, heals, and is gone afterwards", function()
  local d = play("PALADIN", "MAGE", { "hammer", "iceblock" }, function(x) x.players[2].hp = 10 end)
  H.eq(d.players[2].hp, 12)
  H.eq(d.players[2].openPick, false)
  local ok, why = R.CanPlay(d, 2, "iceblock")
  H.eq({ ok, why }, { false, "Used" })
end)

H.test("Vanish makes the opponent pick openly next Round", function()
  local d = play("ROGUE", "PALADIN", { "vanish", "judgement" }, function(x) x.players[2].res = 5 end)
  H.eq(d.players[1].hp, R.MAX_HP)
  H.eq(R.OpenSeats(d), { 2 })
  H.eq(d.players[2].stunImmune, false)
end)

H.test("Execute only while the opponent is low", function()
  local d = R.NewDuel("WARRIOR", "MAGE")
  d.players[1].res = 5
  local ok, why = R.CanPlay(d, 1, "execute")
  H.eq({ ok, why }, { false, "Target above 10 health" })
  d.players[2].hp = 10
  H.eq(R.CanPlay(d, 1, "execute"), true)
  d = R.Resolve(d, { "execute", "frostbolt" })
  H.eq(d.players[2].hp, 3)
end)

H.test("Eviscerate deals damage per Combo Point and spends them, even when blocked", function()
  local d = R.NewDuel("ROGUE", "WARRIOR")
  H.eq(select(2, R.CanPlay(d, 1, "eviscerate")), "Needs a Combo Point")
  d = R.Resolve(d, { "sinister", "bloodrage" })
  H.eq(d.players[1].combo, 1)
  d.players[1].combo = 3
  local blocked = R.Resolve(d, { "eviscerate", "shieldblock" })
  H.eq(blocked.players[1].combo, 0)
  local hit = R.Resolve(d, { "eviscerate", "bloodrage" })
  H.eq(hit.players[2].hp, d.players[2].hp - (3 * 3 + R.EXPOSED))
end)

H.test("Recklessness doubles the next Attack once", function()
  local d = R.Resolve(R.NewDuel("WARRIOR", "MAGE"), { "reckless", "manashield" })
  H.eq(d.players[1].buff, 2)
  d = R.Resolve(d, { "heroic", "frostbolt" })
  H.eq(d.players[2].hp, R.MAX_HP - 8)
  H.eq(d.players[1].buff, 1)
end)

H.test("a Warrior gains Rage for hits dealt and taken", function()
  local d = play("WARRIOR", "MAGE", { "heroic", "frostbolt" })
  -- start 2 - 1 cost + 1 dealt + 1 taken + 1 regen
  H.eq(d.players[1].res, 4)
end)

H.test("resources cap at the class maximum", function()
  local d = play("MAGE", "PALADIN", { "evocation", "divprot" }, function(x) x.players[1].res = 9 end)
  H.eq(d.players[1].res, R.CLASSES.MAGE.max)
end)

H.test("a fallen player loses; both fallen: the less negative wins", function()
  local d = play("MAGE", "PALADIN", { "frostbolt", "holystrike" }, function(x) x.players[2].hp = 3 end)
  H.eq(d.winner, 1)
  d = play("MAGE", "PALADIN", { "frostbolt", "holystrike" }, function(x) x.players[1].hp = 2; x.players[2].hp = 3 end)
  -- seat 1: 2 - 3 = -1, seat 2: 3 - 4 = -1: a draw
  H.eq(d.winner, "draw")
  d = play("MAGE", "PALADIN", { "frostbolt", "holystrike" }, function(x) x.players[1].hp = 3; x.players[2].hp = 3 end)
  H.eq(d.winner, 1)
end)

H.test("from the Enrage Round on every hit deals 1 more", function()
  local d = play("PALADIN", "MAGE", { "holystrike", "manashield" }, function(x) x.round = R.ENRAGE_FROM end)
  d = play("PALADIN", "MAGE", { "holystrike", "evocation" }, function(x) x.round = R.ENRAGE_FROM end)
  H.eq(d.players[2].hp, R.MAX_HP - (3 + 1 + R.EXPOSED))
end)

H.test("after the last Round more health wins", function()
  local d = play("PALADIN", "MAGE", { "divprot", "manashield" }, function(x) x.round = R.MAX_ROUNDS; x.players[2].hp = 5 end)
  H.eq(d.winner, 1)
  d = play("PALADIN", "MAGE", { "divprot", "manashield" }, function(x) x.round = R.MAX_ROUNDS end)
  H.eq(d.winner, "draw")
end)

H.test("an unplayable pick is an error, the given Duel is not changed", function()
  local d = R.NewDuel("MAGE", "PALADIN")
  d.players[1].res = 1
  H.ok(not pcall(R.Resolve, d, { "pyro", "holystrike" }))
  local before = R.Serialize(d)
  R.Resolve(d, { "manashield", "holystrike" })
  H.eq(R.Serialize(d), before)
end)

H.test("Concede: the other seat wins", function()
  H.eq(R.Concede(R.NewDuel("MAGE", "ROGUE"), 1).winner, 2)
end)

H.test("Beats: the triangle, Focus is weak, a total Block also beats Control", function()
  local c = function(cl, id) return R.Card(cl, id) end
  H.eq(R.Beats(c("MAGE", "frostbolt"), c("PALADIN", "hammer")), 1)
  H.eq(R.Beats(c("MAGE", "frostbolt"), c("PALADIN", "divprot")), -1)
  H.eq(R.Beats(c("MAGE", "nova"), c("PALADIN", "divprot")), 1)
  H.eq(R.Beats(c("MAGE", "nova"), c("PALADIN", "wisdom")), 1)
  H.eq(R.Beats(c("PALADIN", "hammer"), c("MAGE", "iceblock")), -1)
  H.eq(R.Beats(c("MAGE", "evocation"), c("PALADIN", "divprot")), 0)
  H.eq(R.Beats(c("MAGE", "frostbolt"), c("PALADIN", "holystrike")), 0)
end)

H.test("blocking every Round loses to a player who keeps breaking the Block", function()
  local d = R.NewDuel("ROGUE", "PALADIN")
  while not d.winner do
    local rogue = R.CanPlay(d, 1, "kidney") and "kidney" or "adrenaline"
    d = R.Resolve(d, { rogue, "divprot" })
  end
  H.eq(d.winner, 1)
end)

H.test("Keyword names the clash", function()
  local c = function(cl, id) return R.Card(cl, id) end
  H.eq(R.Keyword(c("MAGE", "frostbolt"), c("PALADIN", "divprot")), "BLOCKED")
  H.eq(R.Keyword(c("MAGE", "nova"), c("PALADIN", "divprot")), "GUARD BROKEN")
  H.eq(R.Keyword(c("PALADIN", "hammer"), c("MAGE", "iceblock")), "BLOCKED")
  H.eq(R.Keyword(c("MAGE", "frostbolt"), c("PALADIN", "holystrike")), "TRADE")
  H.eq(R.Keyword(c("MAGE", "evocation"), c("PALADIN", "hammer")), "FIZZLED")
  H.eq(R.Keyword(c("MAGE", "evocation"), c("PALADIN", "divprot")), "STANDOFF")
end)
