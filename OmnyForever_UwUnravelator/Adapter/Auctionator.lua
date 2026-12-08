-- UwUnravelator: prices from Auctionator's stable API (Auctionator.API.v1).
-- All prices in copper; nil when Auctionator has none.
local _, ns = ...

local CALLER_ID = "UwUnravelator"

local Prices = {}
ns.Prices = Prices

local function api()
  return Auctionator and Auctionator.API and Auctionator.API.v1
end

-- Last scanned auction price (AH Price Source).
function Prices.AH(itemID)
  local v1 = api()
  return v1 and v1.GetAuctionPriceByItemID(CALLER_ID, itemID)
end

-- Days since that scan; nil if never seen or older than 21 days.
function Prices.AHAge(itemID)
  local v1 = api()
  return v1 and v1.GetAuctionAgeByItemID(CALLER_ID, itemID)
end

-- Merchant buy price, cached by Auctionator whenever the player opens a merchant.
function Prices.Vendor(itemID)
  local v1 = api()
  return v1 and v1.GetVendorPriceByItemID(CALLER_ID, itemID)
end

-- Searches the auction house for items with exactly these names, in
-- Auctionator's Shopping tab (MultiSearchExact: a plain MultiSearch would also
-- list "Bolt of Linen Cloth" for "Linen Cloth"). Auctionator raises an error
-- when the auction house is closed; returns nil or that error's text.
function Prices.SearchExact(names)
  local v1 = api()
  if not (v1 and v1.MultiSearchExact) then return "Auctionator.API.v1.MultiSearchExact is missing" end
  local ok, err = pcall(v1.MultiSearchExact, CALLER_ID, names)
  return not ok and tostring(err) or nil
end

-- /uwu debug: whether the API is there and what it returns for samples.
local THORIUM_BAR, COAL = 12359, 3857
function Prices.DebugRows()
  local v1 = api()
  local rows = { { "Auctionator.API.v1", v1 and "present" or "MISSING" } }
  if not v1 then return rows end
  rows[#rows + 1] = { "Thorium Bar (12359)", string.format("AH = %s, age = %s days",
    tostring(Prices.AH(THORIUM_BAR)), tostring(Prices.AHAge(THORIUM_BAR))) }
  rows[#rows + 1] = { "Coal (3857)", "Vendor = " .. tostring(Prices.Vendor(COAL)) ..
    " (nil until a merchant selling it was opened)" }
  return rows
end
