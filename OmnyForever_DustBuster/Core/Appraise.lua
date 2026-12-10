-- DustBuster: one item from what the client says about it to its Verdict
-- and the context of its tooltip lines. The one place the tooltip and the
-- Badge get a Verdict from.
local _, ns = ...

local Appraise = {}
ns.Appraise = Appraise

local Table, Verdict, Who = ns.Table, ns.Verdict, ns.Who

-- Bind types that mean the item is bound to whoever has it: when picked up, quest.
local BOUND_TYPES = { [1] = true, [4] = true }

-- item = { id, class, quality, level, vendor, bind } (the client's item
-- info); ctx = { bound (nil = not known: the bind type decides), skill (the
-- character's enchanting skill), enchanters (the account's other
-- Enchanters, Core/Enchanters.lua), price(id) → copper or nil, age(id) → days,
-- false (Auctionator keeps no age: older than 21 days) or nil (not known),
-- noPrices (Auctionator is missing), pick(bucket) → the Yield to use and
-- the n of its Own Rates (Core/Rates.lua; nil: the Default Table) }.
-- Returns { result (Core/Verdict.lua), context (Core/Lines.lua), bucket };
-- nil when the item gets no Verdict.
function Appraise.Of(item, ctx)
  local bucket = Table.Bucket(item)
  if not bucket then return nil end
  local bound = ctx.bound
  if bound == nil then bound = BOUND_TYPES[item.bind] == true end
  local who = Who.Can({ skill = ctx.skill, required = Table.RequiredSkill(item.level), bound = bound,
    enchanters = ctx.enchanters })
  if not who.show then return nil end
  local yield, own = Table.Yield(bucket), nil
  if ctx.pick then yield, own = ctx.pick(bucket) end
  local auction = not bound and ctx.price(item.id) or nil
  local result = Verdict.Of({ yield = yield, price = ctx.price, vendor = item.vendor, auction = auction,
    disenchant = who.disenchant })

  -- The oldest price the values use.
  local maxAge, over = nil, false
  local function seen(id)
    if not ctx.price(id) then return end
    local a = ctx.age(id)
    if a == false then over = true
    elseif type(a) == "number" and (not maxAge or a > maxAge) then maxAge = a end
  end
  if who.disenchant then for _, m in ipairs(yield.materials) do seen(m.id) end end
  if auction then seen(item.id) end

  return {
    result = result, bucket = bucket,
    context = { verified = yield.verified, own = own, age = maxAge, ageOver = over or nil, by = who.by, need = who.need,
      noPrices = ctx.noPrices },
  }
end
