local H = require("harness")
local ns = H.loadCore()
local R, Narrate = ns.Rules, ns.Narrate

print("Narrate")

local function round(c1, c2, picks, setup)
  local d = R.NewDuel(c1, c2)
  if setup then setup(d) end
  local _, events = R.Resolve(d, picks)
  return events
end

local function texts(lines)
  local t = {}
  for _, l in ipairs(lines) do t[#t + 1] = l.side .. ": " .. l.text end
  return t
end

H.test("a broken Block, from both sides: cause, effect and the stun in plain words", function()
  local events = round("PALADIN", "ROGUE", { "hammer", "evasion" })
  H.eq(texts(Narrate.Lines(events, 1, "Un Ravell")),
    { "me: Your Hammer of Justice breaks Un Ravell's Evasion: 4 damage, Un Ravell is stunned." })
  H.eq(texts(Narrate.Lines(events, 2, "Omny Bonk")),
    { "them: Omny Bonk's Hammer of Justice breaks your Evasion: 4 damage, you are stunned." })
end)

H.test("my lines come first, then theirs", function()
  local events = round("PALADIN", "MAGE", { "holystrike", "frostbolt" })
  H.eq(texts(Narrate.Lines(events, 2, "Omny Bonk")), {
    "me: Your Frostbolt hits Omny Bonk for 4.",
    "them: Omny Bonk's Holy Strike hits you for 3.",
  })
end)

H.test("a blocked Attack and what the Block paid", function()
  local events = round("ROGUE", "PALADIN", { "sinister", "divprot" })
  H.eq(texts(Narrate.Lines(events, 1, "Omny Bonk")), {
    "me: Your Sinister Strike is blocked by Omny Bonk's Divine Protection.",
    "them: Omny Bonk's block pays off: +1 Mana, heals 1.",
  })
end)

H.test("an Attack through a Focus and an interrupt", function()
  local events = round("MAGE", "PALADIN", { "frostbolt", "wisdom" })
  H.eq(texts(Narrate.Lines(events, 1, "Bob")), {
    "me: Your Frostbolt hits Bob for 6 (+2: Bob was focusing).",
    "them: Bob's Seal of Wisdom: +2 Mana, heals 1.",
  })
  events = round("MAGE", "PALADIN", { "frostbolt", "hammer" })
  H.eq(texts(Narrate.Lines(events, 2, "Ann")), { "them: Ann's Frostbolt hits you for 4 and interrupts your Hammer of Justice." })
end)

H.test("nothing happening is said once; a stun that did not take", function()
  H.eq(texts(Narrate.Lines(round("MAGE", "PALADIN", { "nova", "hammer" }), 2, "Ann")),
    { "both: Both Controls clash: nothing happens." })
  local immune = round("PALADIN", "ROGUE", { "hammer", "evasion" }, function(d) d.players[2].stunImmune = true end)
  H.eq(texts(Narrate.Lines(immune, 1, "Un")), { "me: Your Hammer of Justice breaks Un's Evasion: 4 damage, no stun (Un was immune)." })
end)

H.test("Vanish tells who picks openly", function()
  local events = round("ROGUE", "PALADIN", { "vanish", "wisdom" })
  H.eq(texts(Narrate.Lines(events, 2, "Ann")), {
    "me: Your Seal of Wisdom: +2 Mana, heals 1.",
    "them: Ann's Vanish: you must pick openly next Round.",
  })
  H.eq(texts(Narrate.Lines(events, 1, "Bob"))[1], "me: Your Vanish: Bob must pick openly next Round.")
end)
