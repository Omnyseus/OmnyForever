-- DustBuster: the Disenchants. Each one with the item, its Bucket, its
-- vendor price, the Materials it gave priced as they were, and its Gain;
-- the totals for the Session, today and in total. Kept per account, the
-- newest Log.CAP.
local _, ns = ...

local Log = {}
ns.Log = Log

Log.CAP = 5000

-- A Disenchant from what was seen: args = { at (time), day ("YYYY-MM-DD",
-- local), character, item = { id, link, level, quality, class, vendor },
-- materials = { { id, count, price (copper, nil = none) }, ... } }.
-- Gain = the Materials' auction house value minus the cut, minus the item's
-- vendor price; a Material without a price counts as nothing (unpriced).
function Log.Disenchant(args)
  local item = args.item
  local sum, unpriced = 0, nil
  local materials = {}
  for i, m in ipairs(args.materials) do
    materials[i] = { id = m.id, count = m.count, price = m.price }
    if type(m.price) == "number" then sum = sum + m.count * m.price else unpriced = true end
  end
  local bucket = ns.Table.Bucket(item)
  local vendor = item.vendor or 0
  return {
    at = args.at, day = args.day, character = args.character,
    itemID = item.id, link = item.link, level = item.level, bucket = bucket and bucket.key or nil,
    vendor = vendor, materials = materials, unpriced = unpriced,
    gain = math.floor(sum * (1 - ns.Verdict.CUT)) - vendor,
  }
end

-- Adds Disenchant d to the end of `list`, dropping the oldest beyond `cap`
-- (default Log.CAP).
function Log.Add(list, d, cap)
  list[#list + 1] = d
  local over = #list - (cap or Log.CAP)
  if over > 0 then
    for _ = 1, over do table.remove(list, 1) end
  end
end

local function sum(t, d)
  t.gain = t.gain + (type(d.gain) == "number" and d.gain or 0)
  t.count = t.count + 1
end

-- The totals { session, today, total } (each { gain, count }) of `list` for
-- q = { character, since (the time its Session started), today (the day) }.
function Log.Totals(list, q)
  local out = { session = { gain = 0, count = 0 }, today = { gain = 0, count = 0 }, total = { gain = 0, count = 0 } }
  for _, d in ipairs(type(list) == "table" and list or {}) do
    if type(d) == "table" then
      sum(out.total, d)
      if q.today ~= nil and d.day == q.today then sum(out.today, d) end
      if d.character == q.character and type(d.at) == "number" and d.at >= q.since then sum(out.session, d) end
    end
  end
  return out
end

-- Starts character's Session at `now` on its login (isInitialLogin); a
-- reload keeps the one it has, a character without one starts it now.
function Log.StartSession(sessions, character, now, isInitialLogin)
  if isInitialLogin == true or sessions[character] == nil then sessions[character] = now end
end

-- The newest `n` Disenchants, newest first.
function Log.Newest(list, n)
  local out = {}
  list = type(list) == "table" and list or {}
  for i = #list, math.max(1, #list - n + 1), -1 do out[#out + 1] = list[i] end
  return out
end
