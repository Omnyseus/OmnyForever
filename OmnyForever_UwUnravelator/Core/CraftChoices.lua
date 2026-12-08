-- UwUnravelator: the Craft Choices list of the Module Tab. Pure Lua, no WoW
-- API: the saved choices and the item info are handed in.
local _, ns = ...

local CraftChoices = {}
ns.CraftChoices = CraftChoices

-- Cached names first (alphabetical), then the uncached ones by itemID.
local function before(a, b)
  if a.name and b.name then return a.name < b.name end
  if a.name or b.name then return a.name ~= nil end
  return a.itemID < b.itemID
end

-- Every Intermediate with a Craft Choice as { itemID, name, quality }, sorted
-- for the list. craft = UwUnravelatorDB.craft (nil before the first choice),
-- info(itemID) -> name, quality (nil while the client has not cached it).
-- Second result: whether a name is still missing (the list should be built
-- again once it has loaded).
function CraftChoices.List(craft, info)
  local list, missing = {}, false
  for itemID in pairs(craft or {}) do
    local name, quality = info(itemID)
    if not name then missing = true end
    list[#list + 1] = { itemID = itemID, name = name, quality = quality }
  end
  table.sort(list, before)
  return list, missing
end
