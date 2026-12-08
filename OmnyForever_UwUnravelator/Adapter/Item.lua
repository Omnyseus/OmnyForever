-- UwUnravelator: item names and links. WoW Forever 1.60 has the item functions
-- only under C_Item; older clients only as globals.
local _, ns = ...

local Items = {}
ns.Items = Items

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- itemID from an item link ("|Hitem:12425:...") or a plain number, else nil.
function Items.IDFrom(text)
  return tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
end

-- Name, link, quality and icon of a cached item, nil while the client has not
-- loaded it.
function Items.Info(itemID)
  local name, itemLink, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
  return name, itemLink, quality, icon
end

-- Icon of an item (known even before the item is cached), or nil.
function Items.Icon(itemID)
  if C_Item and C_Item.GetItemIconByID then
    local icon = C_Item.GetItemIconByID(itemID)
    if icon then return icon end
  end
  return select(4, Items.Info(itemID))
end

-- r, g, b of an item quality (white when unknown).
function Items.QualityColor(quality)
  local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  if c then return c.r, c.g, c.b end
  return 1, 1, 1
end

-- Asks the client to load an uncached item; Info returns it a moment later.
function Items.Request(itemID)
  if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
end

-- /uwu debug: which item API this client has.
function Items.DebugRows()
  return {
    { "GetItemInfo", (C_Item and C_Item.GetItemInfo) and "C_Item" or (GetItemInfo and "global" or "MISSING") },
    { "C_Item.RequestLoadItemDataByID", tostring(C_Item ~= nil and C_Item.RequestLoadItemDataByID ~= nil) },
  }
end
