-- GoldDigger: the Item Value (pure): what a looted item is worth, from the
-- prices known of it. `prices` is what the client knows of one item:
--   vendor   what a vendor pays for one, in copper (nil or 0: nothing)
-- This far the Item Value is the vendor price. The auction house price
-- (ticket 03) becomes one more field of `prices` and one more rule here.
local _, ns = ...

local ItemValue = {}
ns.ItemValue = ItemValue

-- v when it is a positive number, else 0.
local function positive(v)
  return type(v) == "number" and v > 0 and v or 0
end

-- The Item Value of `count` of an item in copper, and the price it was
-- valued at (the price source, this far always "vendor"). 0 when the item
-- has no price.
function ItemValue.Of(prices, count)
  local vendor = positive(type(prices) == "table" and prices.vendor)
  return vendor * positive(count), "vendor"
end
