-- The account's Enchanters, and who disenchants an item the player's character cannot.
local H = require("harness")
local ns = H.loadCore()
local E, W = ns.Enchanters, ns.Who

print("Enchanters")

H.test("a character's enchanting skill is remembered under its name with surname", function()
  local db = {}
  E.Note(db, "Omny Smith", 150, 1000)
  H.eq(db, { ["Omny Smith"] = { skill = 150, seen = 1000 } })
end)

H.test("a newer skill replaces the old one", function()
  local db = {}
  E.Note(db, "Omny Smith", 150, 1000)
  E.Note(db, "Omny Smith", 155, 2000)
  H.eq(db["Omny Smith"], { skill = 155, seen = 2000 })
end)

H.test("a character without enchanting is no Enchanter (it may have unlearned it)", function()
  local db = {}
  E.Note(db, "Omny Smith", 150, 1000)
  E.Note(db, "Omny Smith", nil, 2000)
  E.Note(db, "Omny Bonk", nil, 2000)
  H.eq(db, {})
end)

H.test("the Enchanters, highest skill first, then by name", function()
  local db = {}
  E.Note(db, "Bea Bonk", 100, 1)
  E.Note(db, "Omny Smith", 225, 1)
  E.Note(db, "Al Bonk", 100, 1)
  H.eq(E.List(db), { { name = "Omny Smith", skill = 225 }, { name = "Al Bonk", skill = 100 }, { name = "Bea Bonk", skill = 100 } })
end)

H.test("the other characters' Enchanters leave out the player's own", function()
  local db = {}
  E.Note(db, "Omny Smith", 225, 1)
  E.Note(db, "Omny Bonk", 50, 1)
  H.eq(E.Others(db, "Omny Bonk"), { { name = "Omny Smith", skill = 225 } })
end)

H.test("an empty or broken store has no Enchanters", function()
  H.eq(E.List(nil), {})
  H.eq(E.List({ x = "junk", ["Omny Smith"] = { skill = "high" } }), {})
end)

print("Who with Enchanters")

local OTHERS = { { name = "Omny Smith", skill = 225 }, { name = "Al Bonk", skill = 100 } }

H.test("an unbound item the player cannot disenchant names the Enchanter who can", function()
  H.eq(W.Can({ skill = 50, required = 150, bound = false, enchanters = OTHERS }),
    { show = true, disenchant = true, by = "Omny Smith" })
end)

H.test("the Enchanter with the lowest skill that suffices is named (the one leveling is left free)", function()
  H.eq(W.Can({ required = 75, bound = false, enchanters = OTHERS }).by, "Al Bonk")
end)

H.test("when no Enchanter's skill suffices it says which skill is needed", function()
  H.eq(W.Can({ required = 225, bound = false, enchanters = { { name = "Al Bonk", skill = 100 } } }),
    { show = true, disenchant = true, need = 225 })
end)

H.test("the player's own too low skill also makes the needed skill known", function()
  H.eq(W.Can({ skill = 100, required = 125, bound = false, enchanters = {} }),
    { show = true, disenchant = true, need = 125 })
end)

H.test("a bound item still needs the player's own skill", function()
  H.eq(W.Can({ skill = 50, required = 150, bound = true, enchanters = OTHERS }), { show = false })
end)

H.test("the player's own skill comes first", function()
  H.eq(W.Can({ skill = 225, required = 150, bound = false, enchanters = OTHERS }).by, "you")
end)

print("Lines with Enchanters")

H.test("an Unknown Verdict still says who would disenchant it", function()
  local r = { verdict = "unknown", vendor = 3464, missing = { 11137 }, ignored = {} }
  local lines = ns.Lines.For(r, { verified = true, by = "Omny Smith" })
  H.eq(lines[#lines].left, "Omny Smith can disenchant it")
end)

H.test("the tooltip says which skill no Enchanter has yet", function()
  local r = { verdict = "disenchant", disenchant = 4524, vendor = 3464, margin = 1060, missing = {}, ignored = {} }
  local lines = ns.Lines.For(r, { verified = true, age = 1, need = 225 })
  H.eq(lines[#lines].left, "no enchanter has skill 225 yet")
end)
