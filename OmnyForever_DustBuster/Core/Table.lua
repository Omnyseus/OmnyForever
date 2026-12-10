-- DustBuster: the Default Table. Which Bucket a Disenchantable Item is in
-- (item level band, quality, armor or weapon), what disenchanting an item of
-- that Bucket yields (each Material with its chance and amount range),
-- whether that Yield was checked for WoW Forever, and the Required Skill.
--
-- The Default Table is Classic's disenchanting by item level (as
-- Auctionator's Classic data), not shifted. Checked
-- on Wowhead Forever 2026-12-09/10: green 36-65, blue 41-65 and epic 56-90
-- match it ("verified"); the rest is assumed.
local _, ns = ...

local Table = {}
ns.Table = Table

local ARMOR, WEAPON = 4, 2
local GREEN, BLUE, EPIC = 2, 3, 4

Table.ARMOR, Table.WEAPON = ARMOR, WEAPON
Table.GREEN, Table.BLUE, Table.EPIC = GREEN, BLUE, EPIC

-- Materials: id → English name (the tooltip names a Material without a price).
local NAMES = {
  [10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust", [11176] = "Dream Dust",
  [16204] = "Illusion Dust",
  [10938] = "Lesser Magic Essence", [10939] = "Greater Magic Essence", [10998] = "Lesser Astral Essence",
  [11082] = "Greater Astral Essence", [11134] = "Lesser Mystic Essence", [11135] = "Greater Mystic Essence",
  [11174] = "Lesser Nether Essence", [11175] = "Greater Nether Essence", [16202] = "Lesser Eternal Essence",
  [16203] = "Greater Eternal Essence",
  [10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard", [11138] = "Small Glowing Shard",
  [11139] = "Large Glowing Shard", [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
  [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard",
  [20725] = "Nexus Crystal",
}

-- Green bands: lo, hi, dust { id, min, max }, essence { id, min, max }, shard id (or none), verified,
-- and the armor shares of dust / essence / shard when not the usual 75 / 20 / 5
-- (weapons swap dust and essence).
local GREEN_BANDS = {
  { 1, 15, { 10940, 1, 2 }, { 10938, 1, 2 }, nil, false, { 0.80, 0.20 } },
  { 16, 20, { 10940, 2, 3 }, { 10939, 1, 2 }, 10978, false },
  { 21, 25, { 10940, 4, 6 }, { 10998, 1, 2 }, 10978, false, { 0.75, 0.15, 0.10 } },
  { 26, 30, { 11083, 1, 2 }, { 11082, 1, 2 }, 11084, false },
  { 31, 35, { 11083, 2, 5 }, { 11134, 1, 2 }, 11138, false },
  { 36, 40, { 11137, 1, 2 }, { 11135, 1, 2 }, 11139, true },
  { 41, 45, { 11137, 2, 5 }, { 11174, 1, 2 }, 11177, true },
  { 46, 50, { 11176, 1, 2 }, { 11175, 1, 2 }, 11178, true },
  { 51, 55, { 11176, 2, 5 }, { 16202, 1, 2 }, 14343, true },
  { 56, 60, { 16204, 1, 2 }, { 16203, 1, 2 }, 14344, true },
  { 61, 65, { 16204, 2, 5 }, { 16203, 2, 3 }, 14344, true },
  { 66, 90, { 16204, 2, 5 }, { 16203, 2, 3 }, 14344, false },
}

-- Blue and epic bands: lo, hi, materials { id, chance, min, max }..., verified.
local BLUE_BANDS = {
  { 1, 25, { { 10978, 1, 1, 1 } }, false },
  { 26, 30, { { 11084, 1, 1, 1 } }, false },
  { 31, 35, { { 11138, 1, 1, 1 } }, false },
  { 36, 40, { { 11139, 1, 1, 1 } }, false },
  { 41, 45, { { 11177, 1, 1, 1 } }, true },
  { 46, 50, { { 11178, 1, 1, 1 } }, true },
  { 51, 55, { { 14343, 1, 1, 1 } }, true },
  { 56, 65, { { 14344, 0.995, 1, 1 }, { 20725, 0.005, 1, 1 } }, true },
  { 66, 90, { { 14344, 0.995, 1, 1 }, { 20725, 0.005, 1, 1 } }, false },
}
local EPIC_BANDS = {
  { 1, 45, { { 11177, 1, 2, 4 } }, false },
  { 46, 50, { { 11178, 1, 2, 4 } }, false },
  { 51, 55, { { 14343, 1, 2, 4 } }, false },
  { 56, 60, { { 20725, 1, 1, 1 } }, true },
  { 61, 90, { { 20725, 1, 1, 2 } }, true },
}

local function material(id, chance, min, max)
  return { id = id, chance = chance, min = min, max = max }
end

-- The Yields, by Bucket key "<quality>:<kind>:<lo>-<hi>", and the bands in
-- order per quality and kind for the lookup.
local YIELDS, BANDS = {}, {}

local function add(quality, kind, lo, hi, materials, verified)
  local key = quality .. ":" .. kind .. ":" .. lo .. "-" .. hi
  YIELDS[key] = { materials = materials, verified = verified }
  local list = BANDS[quality .. ":" .. kind] or {}
  BANDS[quality .. ":" .. kind] = list
  list[#list + 1] = { lo = lo, hi = hi, key = key }
end

for _, b in ipairs(GREEN_BANDS) do
  local lo, hi, dust, essence, shard, verified = b[1], b[2], b[3], b[4], b[5], b[6]
  local shares = b[7] or { 0.75, 0.20, 0.05 }
  for _, kind in ipairs({ "armor", "weapon" }) do
    local d, e = shares[1], shares[2]
    if kind == "weapon" then d, e = e, d end
    local list = { material(dust[1], d, dust[2], dust[3]), material(essence[1], e, essence[2], essence[3]) }
    if shard then list[3] = material(shard, shares[3], 1, 1) end
    add(GREEN, kind, lo, hi, list, verified)
  end
end
for quality, bands in pairs({ [BLUE] = BLUE_BANDS, [EPIC] = EPIC_BANDS }) do
  for _, b in ipairs(bands) do
    for _, kind in ipairs({ "armor", "weapon" }) do
      local list = {}
      for i, m in ipairs(b[3]) do list[i] = material(m[1], m[2], m[3], m[4]) end
      add(quality, kind, b[1], b[2], list, b[4])
    end
  end
end

local KINDS = { [ARMOR] = "armor", [WEAPON] = "weapon" }

-- The Bucket of an item { class, quality, level }: { key, lo, hi, quality,
-- kind }; nil when the item cannot be disenchanted (not armor or a weapon,
-- not green, blue or epic, no item level, beyond the table).
function Table.Bucket(item)
  local kind = item and KINDS[item.class]
  local level = item and item.level
  if not kind or type(level) ~= "number" then return nil end
  local bands = BANDS[tostring(item.quality) .. ":" .. kind]
  if not bands then return nil end
  for _, band in ipairs(bands) do
    if level >= band.lo and level <= band.hi then
      return { key = band.key, lo = band.lo, hi = band.hi, quality = item.quality, kind = kind }
    end
  end
end

-- The Default Table's Yield of a Bucket (or a Bucket key): { materials =
-- { { id, chance, min, max }, ... }, verified }. Do not change it.
function Table.Yield(bucket)
  local key = type(bucket) == "table" and bucket.key or bucket
  return YIELDS[key]
end

-- The enchanting skill an item of this item level needs (Classic; not
-- checked on Forever).
function Table.RequiredSkill(level)
  if level <= 20 then return 1 end
  if level > 60 then return 225 end
  return 25 * (math.floor((level - 21) / 5) + 1)
end

local QUALITY_NAMES = { [GREEN] = "Green", [BLUE] = "Blue", [EPIC] = "Epic" }

-- A Bucket key's parts { quality, kind, lo, hi } (zeros and "" when it is
-- no key).
function Table.KeyParts(key)
  local q, kind, lo, hi = tostring(key):match("^(%d+):(%a+):(%d+)%-(%d+)$")
  return { quality = tonumber(q) or 0, kind = kind or "", lo = tonumber(lo) or 0, hi = tonumber(hi) or 0 }
end

-- A Bucket's name for the tab: "Green armor 41-45".
function Table.BucketName(key)
  local p = Table.KeyParts(key)
  if p.kind == "" then return tostring(key) end
  return (QUALITY_NAMES[p.quality] or ("Quality " .. p.quality)) .. " " .. p.kind .. " " .. p.lo .. "-" .. p.hi
end

-- A Material's English name, nil for an unknown id.
function Table.MaterialName(id)
  return NAMES[id]
end
