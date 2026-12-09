-- GoldDigger: the Item Value (pure): what a looted item is worth, from the
-- prices known of it. `prices` is what the client knows of one item:
--   vendor   what a vendor pays for one, in copper (nil or 0: nothing)
--   auction  its auction house price for one, in copper (nil: none known)
--   bind     its bind type as the client gives it (BOUND below; nil: unknown)
local _, ns = ...

local ItemValue = {}
ns.ItemValue = ItemValue

-- v when it is a positive number, else 0.
local function positive(v)
  return type(v) == "number" and v > 0 and v or 0
end

-- The client's bind types that keep a looted item from being traded: bound
-- when picked up (1) and quest items (4). Bound when equipped (2) or used
-- (3) and unbound (0) items can be traded as looted.
local BOUND = { [1] = true, [4] = true }

-- Whether an item of bind type `bind` can be traded as looted. An unknown
-- bind type (nil, the client did not say) counts as tradable: only items
-- that were on the auction house have an auction price at all.
function ItemValue.CanTrade(bind)
  return not BOUND[bind]
end

-- The Item Value of `count` of an item in copper, and the price it was
-- valued at (the price source): "auction" when the item can be traded and
-- its auction house price is higher than its vendor price, else "vendor".
-- 0 when the item has no price.
function ItemValue.Of(prices, count)
  prices = type(prices) == "table" and prices or {}
  local vendor, auction = positive(prices.vendor), positive(prices.auction)
  if ItemValue.CanTrade(prices.bind) and auction > vendor then return auction * positive(count), "auction" end
  return vendor * positive(count), "vendor"
end
