local H = require("harness")
local test, eq = H.test, H.eq
local BreakdownText = H.loadCore().BreakdownText

local GREEN, RED, GREY, END = "|cff00ff00", "|cffff0000", "|cff808080", "|r"

print("BreakdownText")

test("the Summary shows Craft Cost, AH Price and a positive Margin in green", function()
  eq(BreakdownText.summary({ craftCost = 18000, isLowerBound = false, ahPrice = 25000, margin = 7000, reagents = {} }), {
    { "Craft cost", "1g 80s" },
    { "AH price", "2g 50s" },
    { "Margin", GREEN .. "70s" .. END },
  })
end)

test("with an Unpriced Reagent the Craft Cost is shown as a lower bound and the Margin as an upper bound; a negative Margin is red", function()
  eq(BreakdownText.summary({ craftCost = 30000, isLowerBound = true, ahPrice = 25000, margin = -5000, reagents = {} }), {
    { "Craft cost", ">= 3g 00s ?" },
    { "AH price", "2g 50s" },
    { "Margin", RED .. "<= -50s ?" .. END },
  })
end)

test("without an AH Price the Summary shows '-' and no Margin", function()
  eq(BreakdownText.summary({ craftCost = 18000, isLowerBound = false, reagents = {} }), {
    { "Craft cost", "1g 80s" },
    { "AH price", "-" },
  })
end)

test("with a Yield > 1 the Craft Cost label says it is per item", function()
  eq(BreakdownText.summary({ craftCost = 300, isLowerBound = false, yield = 5, reagents = {} })[1],
    { "Craft cost (per item, makes 5)", "3s" })
end)

test("a Stale AH Price carries its age in grey", function()
  eq(BreakdownText.summary({ craftCost = 18000, isLowerBound = false, ahPrice = 25000, ahStaleDays = 7, margin = 7000, reagents = {} })[2],
    { "AH price", "2g 50s " .. GREY .. "(7d)" .. END })
end)

local NAMES = { [12359] = "Thorium Bar", [10620] = "Thorium Ore", [12363] = "Arcane Crystal", [3857] = "Coal", [7077] = "Heart of Fire" }
local function nameOf(itemID) return NAMES[itemID] end

local function reagentRow(reagent)
  return BreakdownText.reagents({ reagents = { reagent } }, nameOf)[1]
end

test("a Reagent row shows quantity and name, then Unit Price each and Line Total", function()
  eq(reagentRow({ itemID = 12359, count = 12, unitPrice = 1500, source = "AH", lineTotal = 18000 }),
    { "12x Thorium Bar", "15s each   1g 80s" })
end)

test("a Vendor Unit Price is marked 'vendor'", function()
  eq(reagentRow({ itemID = 3857, count = 2, unitPrice = 500, source = "Vendor", lineTotal = 1000 }),
    { "2x Coal", "5s each   10s  vendor" })
end)

test("a Craft Unit Price names the Reagents of the Intermediate it is crafted from", function()
  eq(reagentRow({ itemID = 12359, count = 5, unitPrice = 900, source = "Craft", via = { 10620, 7077 }, lineTotal = 4500 }),
    { "5x Thorium Bar", "9s each   45s  via Thorium Ore, Heart of Fire" })
end)

test("a Stale AH Unit Price carries its age in grey", function()
  eq(reagentRow({ itemID = 12359, count = 12, unitPrice = 1500, source = "AH", staleDays = 4, lineTotal = 18000 }),
    { "12x Thorium Bar", "15s each   1g 80s  " .. GREY .. "(4d)" .. END })
end)

test("an Unpriced Reagent shows '?' for Unit Price and Line Total", function()
  eq(reagentRow({ itemID = 12363, count = 1 }), { "1x Arcane Crystal", "? each   ?" })
end)
