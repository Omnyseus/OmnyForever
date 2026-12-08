local H = require("harness")
local test, eq = H.test, H.eq

local THORIUM_ORE, THORIUM_BAR, IMPERIAL_PLATE_BRACERS = 10620, 12359, 12425
local DENSE_STONE, DENSE_SHARPENING_STONE = 12365, 12404
local ARCANE_CRYSTAL, ARCANITE_BAR = 12363, 12360
local COAL = 3857
local LINEN_CLOTH = 2589

-- Builds the injected lookups from plain tables:
-- { recipes = { [itemID] = { yield=, reagents= } }, ah = {}, age = {}, vendor = {}, craft = {} }
local function lookups(w)
  return {
    recipeFor = function(id) return (w.recipes or {})[id] end,
    ahPrice = function(id) return (w.ah or {})[id] end,
    ahAge = function(id) return (w.age or {})[id] end,
    vendorPrice = function(id) return (w.vendor or {})[id] end,
    craftChoice = function(id) return (w.craft or {})[id] end,
  }
end

local function build(itemID, w)
  return H.loadCore().Breakdown.build(itemID, lookups(w))
end

print("Breakdown")

test("an item that no Recipe creates has no Breakdown", function()
  eq(build(LINEN_CLOTH, { ah = { [LINEN_CLOTH] = 50 } }), nil)
end)

test("each Reagent is priced from the AH; Craft Cost is the sum of Line Totals, Margin is AH Price minus Craft Cost", function()
  local b = build(IMPERIAL_PLATE_BRACERS, {
    recipes = { [IMPERIAL_PLATE_BRACERS] = { yield = 1, reagents = { { itemID = THORIUM_BAR, count = 12 } } } },
    ah = { [THORIUM_BAR] = 1500, [IMPERIAL_PLATE_BRACERS] = 25000 },
  })
  eq(b.reagents, { { itemID = THORIUM_BAR, count = 12, unitPrice = 1500, source = "AH", lineTotal = 18000 } })
  eq({ b.craftCost, b.isLowerBound, b.ahPrice, b.margin }, { 18000, false, 25000, 7000 })
end)

test("Craft Cost is per single Crafted Item: Line Totals divided by the Yield, rounded to the nearest copper", function()
  local b = build(DENSE_SHARPENING_STONE, {
    recipes = { [DENSE_SHARPENING_STONE] = { yield = 4, reagents = { { itemID = DENSE_STONE, count = 1 } } } },
    ah = { [DENSE_STONE] = 10, [DENSE_SHARPENING_STONE] = 5 },
  })
  eq({ b.yield, b.reagents[1].lineTotal, b.craftCost, b.margin }, { 4, 10, 3, 2 })
end)

test("without an AH Price of the Crafted Item there is no Margin", function()
  local b = build(IMPERIAL_PLATE_BRACERS, {
    recipes = { [IMPERIAL_PLATE_BRACERS] = { yield = 1, reagents = { { itemID = THORIUM_BAR, count = 12 } } } },
    ah = { [THORIUM_BAR] = 1500 },
  })
  eq({ b.craftCost, b.ahPrice, b.margin }, { 18000, nil, nil })
end)

-- Arcanite Bar from a Thorium Bar and an Arcane Crystal (no Recipe for those two
-- in these worlds unless a test adds one).
local function arcanite(w)
  w.recipes = w.recipes or {}
  w.recipes[ARCANITE_BAR] = { yield = 1, reagents = { { itemID = THORIUM_BAR, count = 1 }, { itemID = ARCANE_CRYSTAL, count = 1 } } }
  return build(ARCANITE_BAR, w)
end

test("a Vendor price cheaper than the AH price is the Unit Price", function()
  local b = arcanite({ ah = { [THORIUM_BAR] = 1500, [ARCANE_CRYSTAL] = 50000 }, vendor = { [THORIUM_BAR] = 1000 } })
  eq(b.reagents[1], { itemID = THORIUM_BAR, count = 1, unitPrice = 1000, source = "Vendor", lineTotal = 1000 })
end)

test("without a cached Vendor price the built-in table of common vendor Reagents is used (Coal: 5s)", function()
  local b = build(THORIUM_BAR, {
    recipes = { [THORIUM_BAR] = { yield = 1, reagents = { { itemID = COAL, count = 1 } } } },
  })
  eq(b.reagents[1], { itemID = COAL, count = 1, unitPrice = 500, source = "Vendor", lineTotal = 500 })
end)

test("an Unpriced Reagent has no Unit Price or Line Total and makes the Craft Cost a lower bound (and so the Margin an upper bound)", function()
  local b = arcanite({ ah = { [THORIUM_BAR] = 1500, [ARCANITE_BAR] = 60000 } })
  eq(b.reagents[2], { itemID = ARCANE_CRYSTAL, count = 1 })
  eq({ b.craftCost, b.isLowerBound, b.margin }, { 1500, true, 58500 })
end)

local THORIUM_BAR_RECIPE = { yield = 1, reagents = { { itemID = THORIUM_ORE, count = 1 } } }

test("an Intermediate is bought by default; the Craft option is kept as its alternative", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = THORIUM_BAR_RECIPE },
    ah = { [THORIUM_BAR] = 1500, [THORIUM_ORE] = 900, [ARCANE_CRYSTAL] = 50000 },
  })
  eq(b.reagents[1], { itemID = THORIUM_BAR, count = 1, unitPrice = 1500, source = "AH", lineTotal = 1500,
    alternative = { unitPrice = 900, source = "Craft", via = { THORIUM_ORE } } })
  eq(b.craftCost, 51500)
end)

test("an Intermediate the player chose to Craft is priced by Craft; buying is its alternative", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = THORIUM_BAR_RECIPE },
    ah = { [THORIUM_BAR] = 1500, [THORIUM_ORE] = 900, [ARCANE_CRYSTAL] = 50000 },
    craft = { [THORIUM_BAR] = true },
  })
  eq(b.reagents[1], { itemID = THORIUM_BAR, count = 1, unitPrice = 900, source = "Craft", via = { THORIUM_ORE }, lineTotal = 900,
    alternative = { unitPrice = 1500, source = "AH" } })
  eq(b.craftCost, 50900)
end)

test("the Craft Choice applies even when crafting is dearer than buying", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = THORIUM_BAR_RECIPE },
    ah = { [THORIUM_BAR] = 800, [THORIUM_ORE] = 900, [ARCANE_CRYSTAL] = 50000 },
    craft = { [THORIUM_BAR] = true },
  })
  eq({ b.reagents[1].unitPrice, b.reagents[1].source }, { 900, "Craft" })
end)

test("an Intermediate without a buy price is priced by Craft without a choice", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = THORIUM_BAR_RECIPE },
    ah = { [THORIUM_ORE] = 900, [ARCANE_CRYSTAL] = 50000 },
  })
  eq({ b.reagents[1].unitPrice, b.reagents[1].source, b.isLowerBound }, { 900, "Craft", false })
end)

test("choosing Craft for an Intermediate whose own Reagents are unpriced falls back to buying it", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = THORIUM_BAR_RECIPE },
    ah = { [THORIUM_BAR] = 1500, [ARCANE_CRYSTAL] = 50000 },
    craft = { [THORIUM_BAR] = true },
  })
  eq({ b.reagents[1].unitPrice, b.reagents[1].source, b.reagents[1].alternative.unitPrice }, { 1500, "AH", nil })
end)

test("an AH price whose last scan is 3 or more days old is a Stale Price and carries its age", function()
  local b = arcanite({
    ah = { [THORIUM_BAR] = 1500, [ARCANE_CRYSTAL] = 50000, [ARCANITE_BAR] = 60000 },
    age = { [THORIUM_BAR] = 3, [ARCANE_CRYSTAL] = 2, [ARCANITE_BAR] = 7 },
  })
  eq({ b.reagents[1].staleDays, b.reagents[2].staleDays, b.ahStaleDays }, { 3, nil, 7 })
end)

test("an Intermediate whose own Reagents are not all priced is not priced by Craft", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = { yield = 1, reagents = { { itemID = THORIUM_ORE, count = 1 }, { itemID = COAL, count = 1 } } } },
    ah = { [THORIUM_BAR] = 1500, [ARCANE_CRYSTAL] = 50000 },
    vendor = { [COAL] = 1 },
  })
  eq({ b.reagents[1].unitPrice, b.reagents[1].source }, { 1500, "AH" })
end)

test("an Intermediate is resolved only one level deep", function()
  local b = arcanite({
    recipes = {
      [THORIUM_BAR] = THORIUM_BAR_RECIPE,
      [THORIUM_ORE] = { yield = 1, reagents = { { itemID = DENSE_STONE, count = 1 } } },
    },
    ah = { [THORIUM_BAR] = 1500, [THORIUM_ORE] = 900, [DENSE_STONE] = 1, [ARCANE_CRYSTAL] = 50000 },
    craft = { [THORIUM_BAR] = true, [THORIUM_ORE] = true },
  })
  eq({ b.reagents[1].unitPrice, b.reagents[1].source }, { 900, "Craft" })
end)

test("the Craft price of an Intermediate is per single item of its own Yield", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = { yield = 2, reagents = { { itemID = THORIUM_ORE, count = 1 } } } },
    ah = { [THORIUM_BAR] = 1500, [THORIUM_ORE] = 901, [ARCANE_CRYSTAL] = 50000 },
    craft = { [THORIUM_BAR] = true },
  })
  eq({ b.reagents[1].unitPrice, b.reagents[1].source }, { 451, "Craft" })
end)

test("on equal prices the AH wins over Vendor", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = THORIUM_BAR_RECIPE },
    ah = { [THORIUM_BAR] = 900, [THORIUM_ORE] = 900, [ARCANE_CRYSTAL] = 500 },
    vendor = { [ARCANE_CRYSTAL] = 500 },
  })
  eq({ b.reagents[1].source, b.reagents[2].source }, { "AH", "AH" })
end)

test("a cached Vendor price wins over the built-in table", function()
  local b = build(THORIUM_BAR, {
    recipes = { [THORIUM_BAR] = { yield = 1, reagents = { { itemID = COAL, count = 1 } } } },
    vendor = { [COAL] = 450 },
  })
  eq(b.reagents[1].unitPrice, 450)
end)

test("only an AH Unit Price can be a Stale Price, not a Vendor or Craft one", function()
  local b = arcanite({
    recipes = { [THORIUM_BAR] = THORIUM_BAR_RECIPE },
    ah = { [THORIUM_BAR] = 1500, [THORIUM_ORE] = 900, [ARCANE_CRYSTAL] = 50000 },
    vendor = { [ARCANE_CRYSTAL] = 40000 },
    age = { [THORIUM_BAR] = 5, [ARCANE_CRYSTAL] = 5 },
    craft = { [THORIUM_BAR] = true },
  })
  eq({ b.reagents[1].source, b.reagents[1].staleDays, b.reagents[2].source, b.reagents[2].staleDays }, { "Craft", nil, "Vendor", nil })
end)
