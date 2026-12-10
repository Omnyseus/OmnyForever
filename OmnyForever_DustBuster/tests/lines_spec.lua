-- Who can disenchant an item (whether it gets a Verdict), and the tooltip lines.
local H = require("harness")
local ns = H.loadCore()
local W, L = ns.Who, ns.Lines

print("Who")

H.test("with enough skill every item gets a Verdict, disenchanted by the player", function()
  H.eq(W.Can({ skill = 150, required = 125, bound = true }), { show = true, disenchant = true, by = "you" })
end)

H.test("without enough skill an unbound item still gets one", function()
  H.eq(W.Can({ skill = 100, required = 125, bound = false }), { show = true, disenchant = true, need = 125 }, "too low")
  H.eq(W.Can({ required = 125, bound = false }), { show = true, disenchant = true }, "no enchanting at all: none known")
end)

H.test("a bound item no one can disenchant gets nothing", function()
  H.eq(W.Can({ skill = 100, required = 125, bound = true }), { show = false })
  H.eq(W.Can({ required = 1, bound = true }), { show = false })
end)

print("Lines")

local function texts(lines)
  local out = {}
  for i, l in ipairs(lines) do out[i] = l.left .. (l.right and (" | " .. l.right) or "") .. (l.color and (" <" .. l.color .. ">") or "") end
  return out
end

H.test("a Disenchant Verdict with its values, basis and price age", function()
  local r = { verdict = "disenchant", disenchant = 4524, vendor = 3464, margin = 1060, missing = {}, ignored = {} }
  H.eq(texts(L.For(r, { verified = true, age = 2, by = "you" })), {
    "DustBuster: Disenchant | +10s 60c <disenchant>",
    "Disenchant | 45s 24c",
    "Vendor | 34s 64c",
    "default table, verified · prices up to 2 days old <dim>",
  })
end)

H.test("Auction is listed when the item has an Auction Value", function()
  local r = { verdict = "auction", disenchant = 3301, vendor = 1000, auction = 9500, margin = 6199, missing = {}, ignored = {} }
  H.eq(texts(L.For(r, { verified = false, age = 0, by = "you" })), {
    "DustBuster: Auction | +61s 99c <auction>",
    "Disenchant | 33s 01c",
    "Vendor | 10s",
    "Auction | 95s",
    "default table, unverified · prices from today <dim>",
  })
end)

H.test("old prices are marked", function()
  local r = { verdict = "vendor", disenchant = 100, vendor = 3000, margin = 2900, missing = {}, ignored = {} }
  local lines = texts(L.For(r, { verified = true, age = 9, by = "you" }))
  H.eq(lines[4], "default table, verified · old prices: 9 days <old>")
  lines = texts(L.For(r, { verified = true, ageOver = true, by = "you" }))
  H.eq(lines[4], "default table, verified · old prices: over 21 days <old>")
end)

H.test("Own Rates name their sample", function()
  local r = { verdict = "vendor", disenchant = 100, vendor = 3000, margin = 2900, missing = {}, ignored = {} }
  H.eq(texts(L.For(r, { own = 47, age = 1, by = "you" }))[4], "own rates, n=47 · prices up to 1 day old <dim>")
end)

H.test("Unknown names the Materials without a price", function()
  local r = { verdict = "unknown", vendor = 3000, missing = { 11137, 11135 }, ignored = {} }
  H.eq(texts(L.For(r, { verified = true, by = "you" })), {
    "DustBuster: ? <unknown>",
    "Disenchant | ?",
    "Vendor | 30s",
    "no price: Vision Dust, Greater Mystic Essence <unknown>",
    "default table, verified <dim>",
  })
end)

H.test("without Auctionator it says so instead of naming every Material", function()
  local r = { verdict = "unknown", vendor = 3000, missing = { 11137, 11135 }, ignored = {} }
  H.eq(texts(L.For(r, { verified = true, by = "you", noPrices = true }))[4], "no prices (Auctionator missing) <unknown>")
end)

H.test("an unpriced unlikely Material is named as left out", function()
  local r = { verdict = "disenchant", disenchant = 2992, vendor = 1000, margin = 1992, missing = {}, ignored = { 11139 } }
  H.eq(texts(L.For(r, { verified = true, age = 1, by = "you" }))[4], "left out (no price): Large Glowing Shard <dim>")
end)

H.test("who disenchants it, when not the player", function()
  local r = { verdict = "disenchant", disenchant = 4524, vendor = 3464, margin = 1060, missing = {}, ignored = {} }
  local lines = texts(L.For(r, { verified = true, age = 1 }))
  H.eq(lines[#lines], "no enchanter known <dim>")
  lines = texts(L.For(r, { verified = true, age = 1, by = "Omny Smith" }))
  H.eq(lines[#lines], "Omny Smith can disenchant it <dim>")
end)

H.test("a Verdict without a Disenchant Value leaves the line out", function()
  local r = { verdict = "auction", vendor = 1000, auction = 1900, margin = 900, missing = {}, ignored = {} }
  H.eq(texts(L.For(r, { verified = true, age = 1 }))[2], "Vendor | 10s")
end)
