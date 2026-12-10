-- The Default Table: an item's Bucket, the Bucket's Yield, verified, Required Skill.
local H = require("harness")
local ns = H.loadCore()
local T = ns.Table

local ARMOR, WEAPON = 4, 2
local GREEN, BLUE, EPIC = 2, 3, 4

print("Table")

H.test("a green armor of item level 41 is in the green armor 41-45 Bucket", function()
  local b = T.Bucket({ class = ARMOR, quality = GREEN, level = 41 })
  H.eq({ b.key, b.lo, b.hi, b.quality, b.kind }, { "2:armor:41-45", 41, 45, GREEN, "armor" })
end)

H.test("items that cannot be disenchanted have no Bucket", function()
  H.eq(T.Bucket({ class = 15, quality = GREEN, level = 41 }), nil, "misc")
  H.eq(T.Bucket({ class = ARMOR, quality = 1, level = 41 }), nil, "white")
  H.eq(T.Bucket({ class = ARMOR, quality = 5, level = 41 }), nil, "legendary")
  H.eq(T.Bucket({ class = ARMOR, quality = GREEN }), nil, "no item level")
end)

H.test("green armor 36-40 yields Vision Dust, Greater Mystic Essence or a Large Glowing Shard (verified)", function()
  local y = T.Yield(T.Bucket({ class = ARMOR, quality = GREEN, level = 38 }))
  H.eq(y.verified, true)
  H.eq(y.materials, {
    { id = 11137, chance = 0.75, min = 1, max = 2 },
    { id = 11135, chance = 0.20, min = 1, max = 2 },
    { id = 11139, chance = 0.05, min = 1, max = 1 },
  })
end)

H.test("green weapons give mostly essence", function()
  local y = T.Yield(T.Bucket({ class = WEAPON, quality = GREEN, level = 46 }))
  H.eq(y.materials, {
    { id = 11176, chance = 0.20, min = 1, max = 2 },
    { id = 11175, chance = 0.75, min = 1, max = 2 },
    { id = 11178, chance = 0.05, min = 1, max = 1 },
  })
end)

H.test("green 21-25 has a 10 % shard and 15 % essence (armor), weapons the other way round", function()
  H.eq(T.Yield(T.Bucket({ class = ARMOR, quality = GREEN, level = 23 })).materials, {
    { id = 10940, chance = 0.75, min = 4, max = 6 },
    { id = 10998, chance = 0.15, min = 1, max = 2 },
    { id = 10978, chance = 0.10, min = 1, max = 1 },
  })
  local w = T.Yield(T.Bucket({ class = WEAPON, quality = GREEN, level = 23 })).materials
  H.eq({ w[1].chance, w[2].chance, w[3].chance }, { 0.15, 0.75, 0.10 })
end)

H.test("green below 16 gives dust or essence only", function()
  H.eq(T.Yield(T.Bucket({ class = WEAPON, quality = GREEN, level = 10 })).materials, {
    { id = 10940, chance = 0.20, min = 1, max = 2 },
    { id = 10938, chance = 0.80, min = 1, max = 2 },
  })
end)

H.test("green 41-45 gives 2-5 Vision Dust and Lesser Nether Essence", function()
  local y = T.Yield(T.Bucket({ class = ARMOR, quality = GREEN, level = 45 }))
  H.eq({ y.materials[1].id, y.materials[1].min, y.materials[1].max, y.materials[2].id }, { 11137, 2, 5, 11174 })
end)

H.test("blue armor and weapons give one shard; 56 and above may give a Nexus Crystal", function()
  H.eq(T.Yield(T.Bucket({ class = ARMOR, quality = BLUE, level = 42 })).materials,
    { { id = 11177, chance = 1, min = 1, max = 1 } })
  H.eq(T.Yield(T.Bucket({ class = WEAPON, quality = BLUE, level = 53 })).materials,
    { { id = 14343, chance = 1, min = 1, max = 1 } })
  H.eq(T.Yield(T.Bucket({ class = ARMOR, quality = BLUE, level = 61 })).materials,
    { { id = 14344, chance = 0.995, min = 1, max = 1 }, { id = 20725, chance = 0.005, min = 1, max = 1 } })
end)

H.test("epic 56-60 gives one Nexus Crystal, above that one or two", function()
  H.eq(T.Yield(T.Bucket({ class = ARMOR, quality = EPIC, level = 58 })).materials,
    { { id = 20725, chance = 1, min = 1, max = 1 } })
  H.eq(T.Yield(T.Bucket({ class = WEAPON, quality = EPIC, level = 76 })).materials,
    { { id = 20725, chance = 1, min = 1, max = 2 } })
end)

H.test("the bands checked on Wowhead Forever are verified, the others are not", function()
  local function verified(quality, level) return T.Yield(T.Bucket({ class = ARMOR, quality = quality, level = level })).verified end
  H.eq({ verified(GREEN, 36), verified(GREEN, 65), verified(BLUE, 41), verified(BLUE, 61), verified(EPIC, 83) },
    { true, true, true, true, true })
  H.eq({ verified(GREEN, 20), verified(GREEN, 35), verified(GREEN, 70), verified(BLUE, 30), verified(EPIC, 45) },
    { false, false, false, false, false })
end)

H.test("every item level from 1 to 90 has a Bucket for every quality and kind", function()
  for _, class in ipairs({ ARMOR, WEAPON }) do
    for quality = GREEN, EPIC do
      for level = 1, 90 do
        local b = T.Bucket({ class = class, quality = quality, level = level })
        assert(b and T.Yield(b), "no Bucket for " .. class .. "/" .. quality .. "/" .. level)
      end
    end
  end
end)

H.test("Required Skill by item level", function()
  H.eq({ T.RequiredSkill(10), T.RequiredSkill(20), T.RequiredSkill(21), T.RequiredSkill(40), T.RequiredSkill(41),
    T.RequiredSkill(50), T.RequiredSkill(55), T.RequiredSkill(60), T.RequiredSkill(61), T.RequiredSkill(83) },
    { 1, 1, 25, 100, 125, 150, 175, 200, 225, 225 })
end)

H.test("a Material has a name for the tooltip", function()
  H.eq({ T.MaterialName(11137), T.MaterialName(20725), T.MaterialName(1) }, { "Vision Dust", "Nexus Crystal", nil })
end)
