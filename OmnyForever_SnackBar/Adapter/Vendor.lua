-- SnackBar: the vendor window. Reads what the vendor sells and what room the
-- bags have, and buys what Reagents.BuyPlan lists (the setting autoBuy).
-- Buying needs no click on Forever (wow-data forever/FACTS.md). One call takes
-- at most one full stack, and a failed one raises no error, so each waits until
-- the bags hold what the one before bought.
local _, ns = ...

local Vendor = {}
ns.Vendor = Vendor

local STEP, WAIT = 0.1, 3 -- seconds between looks at the bags, and until a buy counts as failed
local BAGS = { 0, 1, 2, 3, 4 }
local QUIVER, POUCH = 1, 2 -- bits of a bag's family: arrows, bullets
local running -- the run going on (a token), nil when none

local function readable(v, kind) return not ns.Game.IsSecret(v) and type(v) == kind end

local function try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
end

local function number(v) return readable(v, "number") and v or nil end

-- What the vendor sells: { index, itemID, price (copper for `bundle` items),
-- bundle, stack (a full one), stock (nil: no limit), other (costs something
-- beside money), barred (not sold to this character), name }.
function Vendor.Rows()
  local list = {}
  local info = type(C_MerchantFrame) == "table" and C_MerchantFrame.GetItemInfo
  for i = 1, number(try(GetMerchantNumItems)) or 0 do
    local item, id = try(info, i), number(try(GetMerchantItemID, i))
    local price = readable(item, "table") and number(item.price)
    if id and price then
      local bundle = math.max(1, number(item.stackCount) or 1)
      local stock = number(item.numAvailable)
      list[#list + 1] = {
        index = i, itemID = id, price = price, bundle = bundle,
        stack = math.max(bundle, number(try(GetMerchantItemMaxStack, i)) or bundle),
        stock = stock and stock >= 0 and stock or nil,
        other = item.hasExtendedCost ~= false and item.hasExtendedCost ~= nil, barred = item.isPurchasable == false,
        name = readable(item.name, "string") and item.name or nil,
      }
    end
  end
  return list
end

-- What a bag takes: 0 anything.
local function familyOf(bag)
  local _, family = try(type(C_Container) == "table" and C_Container.GetContainerNumFreeSlots, bag)
  return number(family) or 0
end

-- The slots of the bags, each { itemID, count } or {} when empty: normal = of
-- the bags that take anything, arrows = of the quiver, bullets = of the ammo
-- pouch (nil: none worn). Neither takes the other's ammunition.
function Vendor.Bags()
  local bags = { normal = {} }
  local container = type(C_Container) == "table" and C_Container or {}
  for _, bag in ipairs(BAGS) do
    local kind = familyOf(bag)
    local slots
    if kind == 0 then slots = bags.normal
    elseif kind == QUIVER or kind == POUCH then
      local of = kind == QUIVER and "arrows" or "bullets"
      bags[of] = bags[of] or {}
      slots = bags[of]
    end
    for slot = 1, slots and number(try(container.GetContainerNumSlots, bag)) or 0 do
      local id = try(container.GetContainerItemID, bag, slot)
      local entry = {}
      if id ~= nil then
        local item = try(container.GetContainerItemInfo, bag, slot)
        -- What the client hides is a full slot of something else.
        entry.itemID = number(id) or -1
        entry.count = readable(item, "table") and number(item.stackCount) or math.huge
      end
      slots[#slots + 1] = entry
    end
  end
  return bags
end

-- Whether a bag for bullets (gun) or for arrows is worn.
function Vendor.HasAmmoBag(gun)
  for _, bag in ipairs(BAGS) do
    if familyOf(bag) == (gun and POUCH or QUIVER) then return true end
  end
  return false
end

function Vendor.Money() return number(try(GetMoney)) or 0 end

function Vendor.IsBuying() return running ~= nil end

-- Buys the calls of a plan one after the other. done(bought) once all are
-- through or the vendor closed: bought = { [itemID] = n } by the bag counts,
-- with closed = true when the vendor closed first. A call that brings nothing
-- drops the other ones of its item, and so does a row that holds something
-- else by now: the vendor's filter moves them.
function Vendor.Buy(buys, done)
  local token = { bought = {}, done = done }
  running = token
  local bought, failed = token.bought, {}
  local function count(id) return ns.Game.CountIfKnown(id) end
  local function step(i)
    if running ~= token then return end
    local buy = buys[i]
    if not buy then return Vendor.Stop(false) end
    local id = buy.itemID
    local before = count(id)
    if failed[id] or not before then return step(i + 1) end
    if number(try(GetMerchantItemID, buy.index)) ~= id then
      failed[id] = true
      return step(i + 1)
    end
    try(BuyMerchantItem, buy.index, buy.n)
    local waited, had = 0, bought[id] or 0
    local function look()
      if running ~= token then return end
      waited = waited + STEP
      local got = math.max(0, math.min(buy.n, (count(id) or before) - before))
      bought[id] = had + got
      if got < buy.n and waited < WAIT then return ns.Game.After(STEP, look) end
      if got == 0 then failed[id] = true end
      step(i + 1)
    end
    ns.Game.After(STEP, look)
  end
  step(1)
end

-- Ends the run (closed: because the vendor closed).
function Vendor.Stop(closed)
  local token = running
  if not token then return end
  running = nil
  token.bought.closed = closed or nil
  token.done(token.bought)
end
