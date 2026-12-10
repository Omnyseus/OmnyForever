-- Own Rates: per Bucket from the logged Disenchants, and when they replace the Default Table.
local H = require("harness")
local ns = H.loadCore()
local R, T, V = ns.Rates, ns.Table, ns.Verdict

print("Rates")

local KEY = "2:armor:41-45"
local function d(key, ...)
  local materials = {}
  for i = 1, select("#", ...), 2 do materials[#materials + 1] = { id = select(i, ...), count = select(i + 1, ...) } end
  return { bucket = key, materials = materials }
end

-- 4 Disenchants of green armor 41-45: Vision Dust 2, 4 and 3, once Lesser Nether Essence 1.
local LIST = {
  d(KEY, 11137, 2), d(KEY, 11137, 4), d(KEY, 11137, 3), d(KEY, 11174, 1),
  d("3:armor:41-45", 11177, 1),
}

H.test("a Bucket's Own Rates: each Material's share of the Disenchants and its mean amount when it came", function()
  local own = R.Index(LIST)[KEY]
  H.eq(own.n, 4)
  H.eq(own.materials, {
    { id = 11137, chance = 0.75, min = 2, max = 4, avg = 3 },
    { id = 11174, chance = 0.25, min = 1, max = 1, avg = 1 },
  })
  H.eq(own.surprising, {})
end)

H.test("a Material the Default Table does not list for the Bucket makes it surprising", function()
  local own = R.Index({ d(KEY, 11137, 2), d(KEY, 11176, 1) })[KEY]
  H.eq(own.surprising, { 11176 })
end)

H.test("a Material in two loot slots of one Disenchant counts once, with both amounts", function()
  local own = R.Index({ d(KEY, 11137, 2, 11137, 3), d(KEY, 11174, 1) })[KEY]
  H.eq(own.materials[1], { id = 11137, chance = 0.5, min = 5, max = 5, avg = 5 })
end)

H.test("the Materials of one Disenchant the Default Table does not list for its Bucket", function()
  H.eq(R.Surprising(KEY, { { id = 11137, count = 2 }, { id = 11176, count = 1 } }), { 11176 })
  H.eq(R.Surprising(KEY, { { id = 11137, count = 2 } }), {})
  H.eq(R.Surprising(nil, { { id = 11137, count = 2 } }), {})
end)

H.test("settings from the saved store are made valid", function()
  H.eq(R.Settings(nil), { useOwn = true, sampleSize = 30 })
  H.eq(R.Settings({ useOwn = false, sampleSize = 7.6 }), { useOwn = false, sampleSize = 7 })
  H.eq(R.Settings({ useOwn = "yes", sampleSize = 0 }), { useOwn = true, sampleSize = 5 })
  H.eq(R.Settings({ sampleSize = 9999 }).sampleSize, 500)
  H.eq(R.Settings({ sampleSize = 0 / 0 }).sampleSize, 30, "NaN")
end)

H.test("Disenchants without a Bucket are left out", function()
  H.eq(R.Index({ { materials = {} }, d(nil, 11137, 1) }), {})
end)

H.test("below the Sample Size the Default Table is used", function()
  local y, n = R.Pick(R.Index(LIST), T.Bucket({ class = 4, quality = 2, level = 41 }), { useOwn = true, sampleSize = 5 })
  H.eq({ y == T.Yield(KEY), n }, { true, nil })
end)

H.test("from the Sample Size on the Own Rates are used, and say how many", function()
  local y, n = R.Pick(R.Index(LIST), T.Bucket({ class = 4, quality = 2, level = 41 }), { useOwn = true, sampleSize = 4 })
  H.eq({ y.materials[1].avg, n, y.verified }, { 3, 4, true })
end)

H.test("with Own Rates switched off the Default Table is used", function()
  local y, n = R.Pick(R.Index(LIST), T.Bucket({ class = 4, quality = 2, level = 41 }), { useOwn = false, sampleSize = 1 })
  H.eq({ y == T.Yield(KEY), n }, { true, nil })
end)

H.test("the Disenchant Value of Own Rates uses the mean amount", function()
  local own = R.Index(LIST)[KEY]
  -- 0.95 × (0.75 × 3 × 1000 + 0.25 × 1 × 2000) = 0.95 × 2750 = 2612.5
  H.eq(V.DisenchantValue(own, function(id) return ({ [11137] = 1000, [11174] = 2000 })[id] end), 2612)
end)

H.test("the Buckets with Own Rates, for the tab, by quality, kind and item level", function()
  local list = R.Buckets(R.Index(LIST))
  H.eq({ #list, list[1].key, list[1].n, list[2].key }, { 2, "2:armor:41-45", 4, "3:armor:41-45" })
end)

H.test("a Bucket's name", function()
  H.eq({ T.BucketName("2:armor:41-45"), T.BucketName("4:weapon:61-90") }, { "Green armor 41-45", "Epic weapon 61-90" })
end)
