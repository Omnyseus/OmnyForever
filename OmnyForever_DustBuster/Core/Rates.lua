-- DustBuster: Own Rates. For each Bucket, what the player's own Disenchants
-- of it gave: each Material's share of the Disenchants and its mean amount
-- when it came. From the Sample Size on (and with "Use own rates" on) a
-- Bucket's Own Rates replace its Default Table Yield. A Material the
-- Default Table does not list for the Bucket marks it surprising ("table
-- may be wrong").
local _, ns = ...

local Rates = {}
ns.Rates = Rates

local Table = ns.Table

-- The settings' default and the Sample Size's limits.
Rates.SAMPLE_DEFAULT, Rates.SAMPLE_MIN, Rates.SAMPLE_MAX = 30, 5, 500

-- A Sample Size within its limits (a whole number; nil or NaN: the default).
function Rates.SampleSize(n)
  if type(n) ~= "number" or n ~= n then return Rates.SAMPLE_DEFAULT end
  return math.max(Rates.SAMPLE_MIN, math.min(Rates.SAMPLE_MAX, math.floor(n)))
end

-- The settings { useOwn, sampleSize } made valid from what was saved
-- (defaults: on, 30).
function Rates.Settings(saved)
  saved = type(saved) == "table" and saved or {}
  local useOwn = saved.useOwn
  if type(useOwn) ~= "boolean" then useOwn = true end
  return { useOwn = useOwn, sampleSize = Rates.SampleSize(saved.sampleSize) }
end

-- The Materials of one Disenchant ({ { id, count }, ... }) the Default Table
-- does not list for Bucket `key`: their ids, sorted.
function Rates.Surprising(key, materials)
  local yield = key and Table.Yield(key)
  if not yield then return {} end
  local listed, out, seenId = {}, {}, {}
  for _, m in ipairs(yield.materials) do listed[m.id] = true end
  for _, m in ipairs(materials or {}) do
    if type(m.id) == "number" and not listed[m.id] and not seenId[m.id] then
      seenId[m.id] = true
      out[#out + 1] = m.id
    end
  end
  table.sort(out)
  return out
end

-- The Own Rates of every Bucket in the Disenchants `list`: { [key] = { n,
-- materials = { { id, chance, min, max, avg }, ... } (most likely first),
-- surprising = { ids } } }.
function Rates.Index(list)
  local acc = {}
  for _, d in ipairs(type(list) == "table" and list or {}) do
    if type(d) == "table" and type(d.bucket) == "string" and type(d.materials) == "table" then
      local b = acc[d.bucket] or { n = 0, by = {} }
      acc[d.bucket] = b
      b.n = b.n + 1
      -- A Material in several loot slots of one Disenchant counts once, with the amounts added.
      local amounts = {}
      for _, m in ipairs(d.materials) do
        if type(m.id) == "number" and type(m.count) == "number" then amounts[m.id] = (amounts[m.id] or 0) + m.count end
      end
      for id, count in pairs(amounts) do
        local s = b.by[id] or { times = 0, sum = 0, min = count, max = count }
        b.by[id] = s
        s.times, s.sum = s.times + 1, s.sum + count
        s.min, s.max = math.min(s.min, count), math.max(s.max, count)
      end
    end
  end
  local index = {}
  for key, b in pairs(acc) do
    local materials, all = {}, {}
    for id, s in pairs(b.by) do
      materials[#materials + 1] = { id = id, chance = s.times / b.n, min = s.min, max = s.max, avg = s.sum / s.times }
      all[#all + 1] = { id = id }
    end
    table.sort(materials, function(x, y)
      if x.chance ~= y.chance then return x.chance > y.chance end
      return x.id < y.id
    end)
    index[key] = { n = b.n, materials = materials, surprising = Rates.Surprising(key, all) }
  end
  return index
end

-- The Yield to use for `bucket` with settings { useOwn, sampleSize }: the
-- Own Rates and their n, from the Sample Size on; else the Default Table's
-- Yield and nil. A Material of the Default Table that never came is not in
-- the Own Rates: it counts as what it was, nothing.
function Rates.Pick(index, bucket, settings)
  local default = Table.Yield(bucket)
  local own = index and index[bucket.key]
  if settings and settings.useOwn and own and own.n >= settings.sampleSize then
    return { materials = own.materials, verified = default and default.verified }, own.n
  end
  return default, nil
end

-- The Buckets with Own Rates, for the tab: { { key, n, materials,
-- surprising }, ... } by quality, kind and item level.
function Rates.Buckets(index)
  local out = {}
  for key, own in pairs(index or {}) do
    out[#out + 1] = { key = key, n = own.n, materials = own.materials, surprising = own.surprising }
  end
  table.sort(out, function(a, b)
    local x, y = Table.KeyParts(a.key), Table.KeyParts(b.key)
    if x.quality ~= y.quality then return x.quality < y.quality end
    if x.kind ~= y.kind then return x.kind < y.kind end
    return x.lo < y.lo
  end)
  return out
end
