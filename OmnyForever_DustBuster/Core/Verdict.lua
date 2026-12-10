-- DustBuster: the Verdict of one item. What disenchanting it is expected to
-- earn (Disenchant Value), what selling it as it is at the auction house
-- earns (Auction Value), and which of these and the vendor price is the most.
local _, ns = ...

local Verdict = {}
ns.Verdict = Verdict

-- The auction house keeps 5 % of a sale.
Verdict.CUT = 0.05

-- A Material at least this likely must have a price, or the Verdict is
-- Unknown; a less likely one without a price counts as nothing.
Verdict.NEEDED_CHANCE = 0.10

-- The Disenchant Value of a Yield (a Material's amount: its mean `avg` when
-- measured, else the middle of its range) with price(id) → copper or nil:
-- value (whole copper, rounded down) or nil, the ids of the needed Materials
-- without a price, the ids of the unneeded ones without a price.
function Verdict.DisenchantValue(yield, price)
  local sum, missing, ignored = 0, {}, {}
  for _, m in ipairs(yield.materials) do
    local p = price(m.id)
    if type(p) == "number" then
      sum = sum + m.chance * (m.avg or (m.min + m.max) / 2) * p
    elseif m.chance >= Verdict.NEEDED_CHANCE then
      missing[#missing + 1] = m.id
    else
      ignored[#ignored + 1] = m.id
    end
  end
  if #missing > 0 then return nil, missing, ignored end
  return math.floor(sum * (1 - Verdict.CUT)), missing, ignored
end

-- The Verdict of one item. args = { yield, price = function(id), vendor
-- (copper, nil = 0), auction (the item's own price; nil when it is bound or
-- has none), disenchant (whether someone can disenchant it) }.
-- Returns { verdict = "disenchant" | "vendor" | "auction" | "unknown",
-- disenchant, vendor, auction (values in copper, nil when not an option),
-- margin (the winner over the runner-up; nil when Unknown), missing, ignored }.
function Verdict.Of(args)
  local r = { vendor = args.vendor or 0, missing = {}, ignored = {} }
  if type(args.auction) == "number" then r.auction = math.floor(args.auction * (1 - Verdict.CUT)) end
  if args.disenchant then
    r.disenchant, r.missing, r.ignored = Verdict.DisenchantValue(args.yield, args.price)
    if not r.disenchant then
      r.verdict = "unknown"
      return r
    end
  end
  -- In tie order: the vendor first, then the auction house, then disenchanting.
  local options = { { "vendor", r.vendor }, { "auction", r.auction }, { "disenchant", r.disenchant } }
  local best, second
  for _, o in ipairs(options) do
    if o[2] then
      if not best or o[2] > best[2] then best, second = o, best
      elseif not second or o[2] > second[2] then second = o end
    end
  end
  r.verdict = best[1]
  r.margin = second and best[2] - second[2] or nil
  return r
end
