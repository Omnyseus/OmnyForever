-- UwUnravelator: builds the Breakdown of a Crafted Item (pure Lua, no WoW API).
-- Recipes and prices come in through injected lookups so tests can stub them.
--
-- Interface: Breakdown.build(itemID, lookups) -> Breakdown, or nil for an item
-- that no Recipe creates. All prices are in copper.
--   lookups.recipeFor(itemID)   -> { yield = n, reagents = { { itemID, count } } } or nil
--   lookups.ahPrice(itemID)     -> last scanned auction price or nil
--   lookups.ahAge(itemID)       -> days since that scan or nil
--   lookups.vendorPrice(itemID) -> merchant buy price or nil (else ns.VendorPrices)
--   lookups.craftChoice(itemID) -> true if the player chose to Craft this
--                                  Intermediate (optional; default: buy)
-- Breakdown = {
--   itemID, yield,
--   reagents = { { itemID, count, unitPrice?, source? ("AH" | "Vendor" | "Craft"),
--                  via? (Reagent itemIDs of a crafted Intermediate), staleDays?, lineTotal?,
--                  alternative? -- Intermediates only: the option not chosen,
--                               -- { unitPrice, source, via? } (unitPrice nil if unpriced)
--                } },
--   craftCost,      -- per single Crafted Item
--   isLowerBound,   -- an Unpriced Reagent is missing from craftCost (margin is then an upper bound)
--   ahPrice?, ahStaleDays?, margin?,
-- }
local _, ns = ...

local Breakdown = {}
ns.Breakdown = Breakdown

-- Cheapest price for buying one item: AH or Vendor (the injected vendor price,
-- else the built-in table). Ties go to the AH.
local function buyPrice(itemID, lookups)
  local price, source = lookups.ahPrice(itemID), "AH"
  local vendor = lookups.vendorPrice(itemID) or ns.VendorPrices[itemID]
  if vendor and (not price or vendor < price) then price, source = vendor, "Vendor" end
  if not price then return nil end
  return price, source
end

local STALE_DAYS = 3

-- Age in days of an AH price that is a Stale Price, else nil.
local function staleDays(itemID, lookups)
  local age = lookups.ahAge(itemID)
  if age and age >= STALE_DAYS then return age end
end

-- Copper sum of all reagents divided by the Yield, rounded to the nearest copper.
local function perCraftedItem(sum, yield)
  return math.floor(sum / yield + 0.5)
end

-- Price of crafting one Intermediate from its own Reagents' AH/Vendor prices
-- (one level deep). nil unless every one of those Reagents has a price.
local function craftPrice(itemID, lookups)
  local recipe = lookups.recipeFor(itemID)
  if not recipe then return nil end
  local sum, via = 0, {}
  for _, r in ipairs(recipe.reagents) do
    local price = buyPrice(r.itemID, lookups)
    if not price then return nil end
    sum = sum + r.count * price
    via[#via + 1] = r.itemID
  end
  return perCraftedItem(sum, recipe.yield), via
end

-- Unit Price and Price Source of one Reagent. An Intermediate is bought
-- (AH / Vendor) unless the player chose to Craft it, or it has no buy price.
-- Returns price, source, via, alternative (Intermediates only).
local function unitPrice(itemID, lookups)
  local price, source = buyPrice(itemID, lookups)
  if not lookups.recipeFor(itemID) then return price, source end
  local craft, via = craftPrice(itemID, lookups)
  local wantsCraft = lookups.craftChoice and lookups.craftChoice(itemID)
  if craft and (wantsCraft or not price) then
    return craft, "Craft", via, { unitPrice = price, source = source }
  end
  return price, source, nil, { unitPrice = craft, source = "Craft", via = via }
end

function Breakdown.build(itemID, lookups)
  local recipe = lookups.recipeFor(itemID)
  if not recipe then return nil end

  local reagents, sum, isLowerBound = {}, 0, false
  for _, r in ipairs(recipe.reagents) do
    local price, source, via, alternative = unitPrice(r.itemID, lookups)
    local lineTotal = price and r.count * price
    reagents[#reagents + 1] = {
      itemID = r.itemID, count = r.count,
      unitPrice = price, source = source, via = via, lineTotal = lineTotal,
      staleDays = source == "AH" and staleDays(r.itemID, lookups) or nil,
      alternative = alternative,
    }
    if lineTotal then sum = sum + lineTotal else isLowerBound = true end -- Unpriced Reagent
  end

  local craftCost = perCraftedItem(sum, recipe.yield)
  local ahPrice = lookups.ahPrice(itemID)
  return {
    itemID = itemID,
    yield = recipe.yield,
    reagents = reagents,
    craftCost = craftCost,
    isLowerBound = isLowerBound,
    ahPrice = ahPrice,
    ahStaleDays = ahPrice and staleDays(itemID, lookups),
    margin = ahPrice and ahPrice - craftCost,
  }
end
