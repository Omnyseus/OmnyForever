-- DustBuster: auction house prices and their age from Auctionator's stable
-- API (Auctionator.API.v1), when Auctionator is installed (an optional
-- dependency). Guarded like every client call: the API may be missing, may
-- raise an error and its value may be secret.
local _, ns = ...

local CALLER_ID = "DustBuster"

local Auction = {}
ns.Auction = Auction

local function api()
  local a = Auctionator
  local v1 = type(a) == "table" and type(a.API) == "table" and a.API.v1
  return type(v1) == "table" and v1 or nil
end

-- Whether Auctionator's API is there.
function Auction.Available()
  return api() ~= nil
end

local function ask(name, id)
  local v1 = api()
  if not (v1 and type(v1[name]) == "function") then return nil, "no Auctionator" end
  local ok, v = pcall(v1[name], CALLER_ID, id)
  if not ok then return nil, "error" end
  if ns.Game.IsSecret(v) then return nil, "secret" end
  return v
end

-- The last scanned auction house price of one item `id`, in copper; nil and
-- why ("no Auctionator", "error", "secret", "no price") when there is none.
function Auction.Price(id)
  local price, why = ask("GetAuctionPriceByItemID", id)
  if why then return nil, why end
  if type(price) ~= "number" or price <= 0 then return nil, "no price" end
  return price
end

-- How many days ago Auctionator last saw item `id` at the auction house;
-- false when Auctionator keeps no age (longer than 21 days ago, or never);
-- nil when that cannot be read (no Auctionator, an error, a secret value).
function Auction.Age(id)
  local days, why = ask("GetAuctionAgeByItemID", id)
  if why then return nil end
  if type(days) == "number" and days >= 0 then return days end
  return false
end

-- Calls fn whenever Auctionator's prices change (a scan); whether it could.
function Auction.OnUpdate(fn)
  local v1 = api()
  if not (v1 and type(v1.RegisterForDBUpdate) == "function") then return false end
  return (pcall(v1.RegisterForDBUpdate, CALLER_ID, fn))
end
