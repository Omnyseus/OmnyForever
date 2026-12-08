local H = require("harness")
local test, eq = H.test, H.eq
local CraftChoices = H.loadCore().CraftChoices

print("CraftChoices")

local THORIUM_BAR, BRONZE_BAR, MOONCLOTH, ARCANITE_BAR = 12359, 2841, 14342, 12360

-- Item info the way the client has it cached: name, quality.
local function cached(items)
  return function(itemID)
    local item = items[itemID]
    if item then return item[1], item[2] end
  end
end

test("no Craft Choices saved yet gives an empty list", function()
  eq(CraftChoices.List(nil, cached({})), {})
  eq(CraftChoices.List({}, cached({})), {})
end)

test("every Craft Choice is listed once, by name, with its quality", function()
  local info = cached({ [THORIUM_BAR] = { "Thorium Bar", 1 }, [BRONZE_BAR] = { "Bronze Bar", 1 },
    [MOONCLOTH] = { "Mooncloth", 2 } })
  eq(CraftChoices.List({ [THORIUM_BAR] = true, [MOONCLOTH] = true, [BRONZE_BAR] = true }, info), {
    { itemID = BRONZE_BAR, name = "Bronze Bar", quality = 1 },
    { itemID = MOONCLOTH, name = "Mooncloth", quality = 2 },
    { itemID = THORIUM_BAR, name = "Thorium Bar", quality = 1 },
  })
end)

test("Intermediates whose names are not cached yet come last, by itemID, and say a name is missing", function()
  local info = cached({ [THORIUM_BAR] = { "Thorium Bar", 1 } })
  local list, missing = CraftChoices.List({ [MOONCLOTH] = true, [THORIUM_BAR] = true, [ARCANITE_BAR] = true }, info)
  eq(list, {
    { itemID = THORIUM_BAR, name = "Thorium Bar", quality = 1 },
    { itemID = ARCANITE_BAR },
    { itemID = MOONCLOTH },
  })
  eq(missing, true)
  eq(select(2, CraftChoices.List({ [THORIUM_BAR] = true }, info)), false, "all names cached")
end)
