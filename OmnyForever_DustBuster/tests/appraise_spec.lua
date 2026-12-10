-- Appraise: one item from what the client says to its Verdict and tooltip context.
local H = require("harness")
local ns = H.loadCore()
local A = ns.Appraise

print("Appraise")

local MANTLE = { id = 9881, class = 4, quality = 2, level = 41, vendor = 3464, bind = 2 }
local PRICES = { [11137] = 1500, [11174] = 2500, [11177] = 1500 }
local AGES = { [11137] = 1, [11174] = 3, [11177] = 0 }
local function ctx(t)
  t.price = t.price or function(id) return PRICES[id] end
  t.age = t.age or function(id) return AGES[id] end
  return t
end

H.test("Sorcerer Mantle on an Enchanter with 150 skill: Disenchant, verified, prices up to 3 days old", function()
  local a = A.Of(MANTLE, ctx({ skill = 150, bound = true }))
  H.eq({ a.result.verdict, a.result.disenchant, a.bucket.key, a.context.verified, a.context.age, a.context.by },
    { "disenchant", 4524, "2:armor:41-45", true, 3, "you" })
end)

H.test("an unbound item is also offered at the auction house, and that price's age counts", function()
  local prices = { [9881] = 20000, [11137] = 1500, [11174] = 2500, [11177] = 1500 }
  local ages = { [9881] = 5, [11137] = 1, [11174] = 3, [11177] = 0 }
  local a = A.Of(MANTLE, ctx({ skill = 150, bound = false, price = function(id) return prices[id] end,
    age = function(id) return ages[id] end }))
  H.eq({ a.result.verdict, a.result.auction, a.context.age }, { "auction", 19000, 5 })
end)

H.test("a bound item is not offered at the auction house", function()
  local a = A.Of(MANTLE, ctx({ skill = 150, bound = true, price = function(id) return id == 9881 and 20000 or PRICES[id] end }))
  H.eq(a.result.auction, nil)
end)

H.test("a price Auctionator says no age for is older than 21 days", function()
  local a = A.Of(MANTLE, ctx({ skill = 150, bound = true, age = function(id) if id == 11174 then return false end return 1 end }))
  H.eq(a.context.ageOver, true)
end)

H.test("a price whose age cannot be read is not called old", function()
  local a = A.Of(MANTLE, ctx({ skill = 150, bound = true, age = function() return nil end }))
  H.eq({ a.context.ageOver, a.context.age }, { nil, nil })
end)

H.test("without Auctionator the context says so", function()
  local a = A.Of(MANTLE, ctx({ skill = 150, bound = true, noPrices = true, price = function() return nil end }))
  H.eq({ a.result.verdict, a.context.noPrices }, { "unknown", true })
end)

H.test("a bound item on a character who cannot disenchant it has no Verdict", function()
  H.eq(A.Of(MANTLE, ctx({ skill = 100, bound = true })), nil)
end)

H.test("an unbound item on a character who cannot disenchant it gets one, by no Enchanter known", function()
  local a = A.Of(MANTLE, ctx({ bound = false }))
  H.eq({ a.result.verdict, a.context.by }, { "disenchant", nil })
end)

H.test("without the bound state, the bind type decides (when picked up and quest are bound)", function()
  H.eq(A.Of({ id = 1, class = 4, quality = 2, level = 41, vendor = 100, bind = 1 }, ctx({})), nil)
  H.eq(A.Of({ id = 1, class = 4, quality = 2, level = 41, vendor = 100, bind = 4 }, ctx({})), nil)
  H.eq(A.Of({ id = 1, class = 4, quality = 2, level = 41, vendor = 100, bind = 2 }, ctx({})).result.verdict, "disenchant")
end)

H.test("a Bucket with Own Rates in use: valued by them, and the tooltip says own rates, n", function()
  local own = { materials = { { id = 11137, chance = 1, min = 4, max = 4, avg = 4 } }, verified = true }
  local a = A.Of(MANTLE, ctx({ skill = 150, bound = true, pick = function(bucket)
    assert(bucket.key == "2:armor:41-45")
    return own, 31
  end }))
  -- 0.95 × 4 × 1500 = 5700
  H.eq({ a.result.disenchant, a.context.own }, { 5700, 31 })
end)

H.test("an item that cannot be disenchanted has no Verdict", function()
  H.eq(A.Of({ id = 2, class = 15, quality = 2, level = 41, vendor = 100 }, ctx({ skill = 300 })), nil)
end)
