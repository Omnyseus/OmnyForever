-- Scrolls that a class Buff replaces.
local H = require("harness")
local ns = H.loadCore()
local Overlap, View = ns.Overlap, ns.View

print("Overlap")

local STAMINA, INTELLECT, SPIRIT, AGILITY, FLASK = 10307, 10308, 10306, 10309, 13510
local NAMES = { [1243] = "Power Word: Fortitude", [21562] = "Prayer of Fortitude", [1459] = "Arcane Intellect" }

H.test("only scrolls with a class Buff of their stat have a Kind", function()
  H.eq({ Overlap.KindOf(STAMINA).key, Overlap.KindOf(1180).key, Overlap.KindOf(INTELLECT).key, Overlap.KindOf(SPIRIT).key },
    { "stamina", "stamina", "intellect", "spirit" })
  H.eq(Overlap.KindOf(FLASK), nil)
  H.eq(Overlap.KindOf(AGILITY).label, "Agility") -- with the Agility elixirs, no class Buff
  H.eq(Overlap.Check(FLASK, { { spellId = 1243, name = "Power Word: Fortitude" } }, NAMES, { PRIEST = "group" }), nil)
end)

H.test("a class Buff on you covers the scroll: any rank, matched by name", function()
  local c = Overlap.Check(STAMINA, { { spellId = 10938, name = "Power Word: Fortitude" } }, NAMES, {})
  H.eq({ c.covered, c.by }, { true, "Power Word: Fortitude" })
  H.eq(Overlap.Check(STAMINA, { { spellId = 21562, name = "Prayer of Fortitude" } }, {}, {}).covered, true)
  H.eq(Overlap.Check(INTELLECT, { { spellId = 10938, name = "Power Word: Fortitude" } }, NAMES, {}), nil)
  H.eq(Overlap.Text(c), "Power Word: Fortitude is on you: this does not stack with it.")
end)

H.test("no Buff on you, but a class that casts it in the group (or you)", function()
  local c = Overlap.Check(INTELLECT, {}, NAMES, { MAGE = "group", WARRIOR = "player" })
  H.eq({ c.ask, c.self }, { "Mage", false })
  H.eq(Overlap.Text(c), "A Mage is in your group: ask for Arcane Intellect.")
  local own = Overlap.Check(STAMINA, nil, NAMES, { PRIEST = "player" })
  H.eq(Overlap.Text(own), "You can cast Power Word: Fortitude: it replaces this.")
  H.eq(Overlap.Check(STAMINA, {}, NAMES, { MAGE = "group" }), nil)
end)

H.test("the Bar's cell: covered or ask, never missing; off with Show stacking off", function()
  local on = { lowCount = 3, warnSeconds = 120, highlightMissing = true }
  local item = { itemID = STAMINA }
  local covered = View.Cell(item, 3, nil, on, nil, true, { covered = true, byClass = true, by = "Power Word: Fortitude" })
  H.eq({ covered.covered, covered.ask, covered.missing }, { true, false, false })
  local ask = View.Cell(item, 3, nil, on, nil, true, { ask = "Priest", buff = "Power Word: Fortitude" })
  H.eq({ ask.covered, ask.ask, ask.missing }, { false, true, false })
  local running = View.Cell(item, 3, { remaining = 60, duration = 1800 }, on, nil, true, { covered = true })
  H.eq(running.covered, nil) -- its own Buff runs: shown as usual
  local off = { lowCount = 3, warnSeconds = 120, highlightMissing = true, showOverlap = false }
  H.eq(View.Cell(item, 3, nil, off, nil, true, { covered = true }).missing, true)
  H.eq(View.Line(covered, nil), "3 in bags, a class Buff replaces it")
end)

H.test("of two elixirs of one stat only the stronger counts", function()
  local GREATER_AGI = { spellId = 11334, name = "Greater Agility" }
  local AGI = { spellId = 11328, name = "Agility" }
  -- Elixir of Agility (+15) under Greater Agility (+25): Covered
  local c = Overlap.Check(8949, { GREATER_AGI }, {}, {})
  H.eq({ c.covered, c.byClass, c.by }, { true, false, "Greater Agility" })
  H.eq(Overlap.Text(c), "Greater Agility is on you: this does not stack with it.")
  -- the other way round: the stronger, it replaces the weaker
  local up = Overlap.Check(9187, { AGI }, {}, {})
  H.eq({ up.covered, up.stronger }, { nil, true })
  H.eq(Overlap.Text(up), "Agility (Agility +15) is on you: this one is stronger (+25) and replaces it.")
  local cell = View.Cell({ itemID = 9187 }, 2, nil, { lowCount = 3, warnSeconds = 120, highlightMissing = true }, nil, true, up)
  H.eq({ cell.covered, cell.ask, cell.missing }, { false, false, true }) -- still missing: use it
  -- as strong: nothing to gain, Covered
  H.eq(Overlap.Check(9187, { { spellId = 17538, name = "Elixir of the Mongoose" } }, {}, {}).partial, nil)
  H.eq(Overlap.Check(9187, { { spellId = 17538, name = "Elixir of the Mongoose" } }, {}, {}).covered, true)
  -- Intellect: Greater Intellect covers Elixir of Intellect, the Sages and the Owl's Intellect
  local GI = { { spellId = 11396, name = "Greater Intellect" } }
  H.eq(Overlap.Check(250354, GI, {}, {}).covered, true)
  H.eq(Overlap.Check(13447, GI, {}, {}).keeps, "Spirit")
  H.eq(Overlap.Check(250337, GI, {}, {}).keeps, "2% crit")
  -- Spirit: the Whale (+25) over Greater Spirit (+18)
  H.eq(Overlap.Check(250347, { { spellId = 1250981, name = "Elixir of the Whale" } }, {}, {}).covered, true)
  -- its own Buff is not another's
  H.eq(Overlap.Check(9187, { GREATER_AGI }, {}, {}), nil)
end)

H.test("a two-stat elixir counts in both directions for each of its stats", function()
  local GREATER_AGI = { spellId = 11334, name = "Greater Agility" }
  -- Cunning (Agi + Int) under Greater Agility: its Agility is lost, its Intellect counts
  local cunning = Overlap.Check(250328, { GREATER_AGI }, {}, {})
  H.eq({ cunning.partial, cunning.stats, cunning.keeps }, { true, "Agility", "Intellect" })
  -- Greater Agility under Cunning (+25 Agility too): Covered
  H.eq(Overlap.Check(9187, { { spellId = 1250918, name = "Elixir of Cunning" } }, {}, {}).covered, true)
  -- Greater Strength (+25) under Brute Force (+18 Str): the stronger
  H.eq(Overlap.Check(9206, { { spellId = 17537, name = "Elixir of Brute Force" } }, {}, {}).stronger, true)
  -- Brute Force under Greater Strength: its Strength is lost, its Stamina counts
  H.eq(Overlap.Check(13453, { { spellId = 11405, name = "Greater Strength" } }, {}, {}).keeps, "Stamina")
  -- Ferocity (Str + Agi) under Greater Strength and Greater Agility: nothing left
  local fero = Overlap.Check(250350, { { spellId = 11405, name = "Greater Strength" }, GREATER_AGI }, {}, {})
  H.eq({ fero.covered, fero.byClass, fero.by }, { true, false, "Greater Strength and Greater Agility" })
end)

H.test("one crit elixir: a crit overlap loses only the crit, the other stat still counts", function()
  local MONGOOSE = { spellId = 17538, name = "Elixir of the Mongoose" }
  local OWL = { spellId = 1250940, name = "Elixir of the Owl" }
  local g = Overlap.Check(250351, { MONGOOSE }, {}, {}) -- Grizzly while Mongoose is on
  H.eq({ g.partial, g.stats, g.keeps }, { true, "2% crit", "Strength" })
  local m = Overlap.Check(13452, { OWL }, {}, {}) -- Mongoose while the Owl is on
  H.eq({ m.partial, m.stats, m.keeps }, { true, "2% crit", "Agility" })
  -- Endless Opportunity (4%) is stronger than a 2% crit, and covers it
  H.eq(Overlap.Check(289087, { OWL }, {}, {}).stronger, true)
  local o = Overlap.Check(250337, { { spellId = 1327753, name = "Elixir of Endless Opportunity" } }, {}, {})
  H.eq({ o.partial, o.stats, o.keeps }, { true, "2% crit", "Intellect" })
end)

H.test("Juju Power (+30) covers the weaker Strength Snacks and none of them covers it", function()
  local spells = { [12451] = 16323 }
  local JUJU = { { spellId = 16323, name = "Juju Power" } }
  local j = Overlap.Check(250351, JUJU, {}, {}, spells) -- Grizzly
  H.eq({ j.partial, j.by, j.keeps }, { true, "Juju Power", "2% crit" })
  H.eq(Overlap.Check(10310, JUJU, {}, {}, spells).covered, true) -- Scroll of Strength IV
  for _, weaker in ipairs({ { 2367, 4 }, { 11405, 25 } }) do -- Elixir of Minor and of Greater Strength
    local c = Overlap.Check(12451, { { spellId = weaker[1], name = "Weaker" } }, {}, {}, spells)
    H.eq({ c.covered, c.stronger, c.beats[1].from, c.beats[1].to }, { nil, true, weaker[2], 30 })
  end
  local listed = {}
  for _, id in ipairs(Overlap.GroupItems()) do listed[id] = true end
  H.eq({ listed[12451], listed[12460], listed[9187] }, { nil, true, nil }) -- spell looked up only when not in the data
end)

H.test("two Buffs that replace it: \"are on you\", \"with them\"", function()
  local spells = { [12451] = 16323 }
  local both = Overlap.Check(250351, { { spellId = 16323, name = "Juju Power" },
    { spellId = 17538, name = "Elixir of the Mongoose" } }, {}, {}, spells) -- Grizzly
  H.eq({ both.covered, both.byClass, both.several }, { true, false, true })
  H.eq(Overlap.Text(both), "Juju Power and Elixir of the Mongoose are on you: this does not stack with them.")
  local one = Overlap.Check(250351, { { spellId = 17538, name = "Elixir of the Mongoose" } }, {}, {}, spells)
  H.eq({ one.several, Overlap.Text(one):find(" is on you", 1, true) ~= nil }, { nil, true })
end)

H.test("on Forever an elixir of one stat doesn't stack with the class Buff of it either", function()
  H.eq(Overlap.KindOf(9179).key, "intellect") -- Elixir of Greater Intellect
  H.eq(Overlap.KindOf(250347).key, "spirit") -- Elixir of Greater Spirit
  local c = Overlap.Check(9179, { { spellId = 10157, name = "Arcane Intellect" } }, NAMES, {})
  H.eq({ c.covered, c.byClass, c.by }, { true, true, "Arcane Intellect" })
  H.eq(Overlap.Check(9179, {}, NAMES, { MAGE = "group" }).ask, "Mage")
end)

H.test("an elixir of two stats: covered only when every part is replaced and nothing else is left", function()
  local AI = { spellId = 1459, name = "Arcane Intellect" }
  local DS = { spellId = 14752, name = "Divine Spirit" }
  local names = { [1459] = "Arcane Intellect", [14752] = "Divine Spirit", [1243] = "Power Word: Fortitude" }
  -- Elixir of the Sages (Int + Spi)
  local half = Overlap.Check(13447, { AI }, names, {})
  H.eq({ half.partial, half.stats, half.covered }, { true, "Intellect", nil })
  H.eq(Overlap.Text(half), "Arcane Intellect is on you: this elixir's Intellect does not stack with it (its Spirit still counts).")
  local both = Overlap.Check(13447, { AI, DS }, names, {})
  H.eq({ both.covered, both.by }, { true, "Arcane Intellect and Divine Spirit" })
  -- Elixir of the Owl (Int + 2% crit): crit still counts with no other crit elixir
  local owl = Overlap.Check(250337, { AI }, names, {})
  H.eq(Overlap.Text(owl), "Arcane Intellect is on you: this elixir's Intellect does not stack with it (its 2% crit still counts).")
  -- Brute Force (Str + Sta) under Fortitude
  H.eq(Overlap.Check(13453, { { spellId = 10938, name = "Power Word: Fortitude" } }, names, {}).keeps, "Strength")
  H.eq(Overlap.Check(13447, {}, names, { MAGE = "group" }), nil) -- no "ask" for a partial
  -- the Bar marks a partial one nothing
  local cell = View.Cell({ itemID = 13447 }, 2, nil, { lowCount = 3, warnSeconds = 120, highlightMissing = true }, nil, true, half)
  H.eq({ cell.covered, cell.ask, cell.missing }, { false, false, true })
end)

H.test("an elixir of two stats: each part is checked against class Buffs and other Snacks", function()
  local AI = { spellId = 1459, name = "Arcane Intellect" }
  local MONGOOSE = { spellId = 17538, name = "Elixir of the Mongoose" }
  local names = { [1459] = "Arcane Intellect" }
  local spells = { [13452] = 17538 }
  -- the Owl under Mongoose only: its crit is lost, its Intellect still counts
  local owl = Overlap.Check(250337, { MONGOOSE }, names, {}, spells)
  H.eq({ owl.partial, owl.covered, owl.stats, owl.keeps }, { true, nil, "2% crit", "Intellect" })
  -- the Owl under Mongoose and Arcane Intellect: nothing left
  local gone = Overlap.Check(250337, { AI, MONGOOSE }, names, {}, spells)
  H.eq({ gone.covered, gone.byClass, gone.by }, { true, false, "Arcane Intellect and Elixir of the Mongoose" })
  -- Cunning (Agi + Int) under the same two: its Agility is lost to Mongoose too
  local cunning = Overlap.Check(250328, { AI, MONGOOSE }, names, {}, spells)
  H.eq({ cunning.covered, cunning.byClass }, { true, false })
  H.eq(Overlap.Check(250328, { AI }, names, {}, spells).keeps, "Agility")
end)

H.test("one Blasted Lands buff at a time", function()
  local spells = { [8410] = 10667, [8411] = 10668, [8412] = 10669, [8423] = 10692, [8424] = 10693 }
  local c = Overlap.Check(8412, { { spellId = 10668, name = "Spirit of Boar" } }, {}, {}, spells)
  H.eq({ c.covered, c.by }, { true, "Spirit of Boar" })
  H.eq(Overlap.Check(8411, { { spellId = 10668, name = "Spirit of Boar" } }, {}, {}, spells), nil) -- its own
end)

H.test("another food's Well Fed covers a food that learned Well Fed; its own or a short Aura does not", function()
  local salmon = { spells = { [1001] = "Well Fed" } }
  local other = { { spellId = 2002, name = "Well Fed", duration = 900 } }
  H.eq(Overlap.SameName(salmon, other), { covered = true, by = "Well Fed" })
  H.eq(Overlap.Text(Overlap.SameName(salmon, other)), "Well Fed is on you: this does not stack with it.")
  H.eq(Overlap.SameName(salmon, { { spellId = 1001, name = "Well Fed", duration = 900 } }), nil)
  H.eq(Overlap.SameName(salmon, { { spellId = 2002, name = "Well Fed", duration = 30 } }), nil)
  H.eq(Overlap.SameName({ spells = { [3003] = "Dragonbreath Chili" } }, other), nil)
  H.eq(Overlap.SameName(nil, other), nil)
  H.eq(Overlap.SameName({ spells = { [1001] = true } }, other), nil)
end)

H.test("another food's Well Fed names its stat: a label for the Bar, stat and amount in the tooltip", function()
  local squid = { spells = { [1249523] = "Well Fed" } }
  local strength = { { spellId = 1248422, name = "Well Fed", duration = 900, points = { 3 } } }
  local c = Overlap.SameName(squid, strength)
  H.eq(c, { amount = 3, by = "Well Fed", color = { 0.95, 0.30, 0.25 }, covered = true, label = "Str", stat = "Strength" })
  H.eq(Overlap.Text(c), "Well Fed (Strength +3) is on you: this does not stack with it.")
  local hidden = Overlap.SameName(squid, { { spellId = 1248422, name = "Well Fed", duration = 900 } })
  H.eq(Overlap.Text(hidden), "Well Fed (Strength) is on you: this does not stack with it.")
  local settings = { lowCount = 3, warnSeconds = 60, showOverlap = true, highlightMissing = true }
  local cell = View.Cell({ itemID = 13928 }, 5, nil, settings, nil, true, c)
  H.eq({ cell.covered, cell.coveredLabel, cell.missing, cell.coveredColor }, { true, "Str", false, { 0.95, 0.30, 0.25 } })
  H.eq(View.Line(cell, nil), "5 in bags, another food's Well Fed (Str) is on you")
  -- a Well Fed not in the list keeps "other"
  local odd = Overlap.SameName(squid, { { spellId = 19705, name = "Well Fed", duration = 900 } })
  H.eq(odd.label, nil)
end)

H.test("a scroll under a stronger elixir of its stat is covered, and the other way round", function()
  for _, t in ipairs({ { INTELLECT, 11396 }, { SPIRIT, 1250979 }, { STAMINA, 17537 }, { 954, 11405 }, { 1477, 11334 } }) do
    local c = Overlap.Check(t[1], { { spellId = t[2], name = "Elixir" } }, {}, {})
    H.eq({ c.covered, c.byClass, c.by }, { true, false, "Elixir" })
  end
  -- Elixir of Intellect (+10) is weaker than the scroll (+16), a lower rank too.
  H.eq(Overlap.Check(INTELLECT, { { spellId = 1250989, name = "Intellect" } }, {}, {}).stronger, true)
  H.eq(Overlap.Check(955, { { spellId = 12176, name = "Intellect" } }, {}, {}).covered, true)
  H.eq(Overlap.Check(INTELLECT, { { spellId = 12176, name = "Intellect" } }, {}, {}), nil) -- its own Buff
  H.eq(Overlap.Check(250354, { { spellId = 12176, name = "Intellect" } }, {}, {}).covered, true) -- the elixir under the scroll
end)
