-- SnackBar: filling a mail (pure): which stacks from the bags go into it.
local _, ns = ...

local Mail = {}
ns.Mail = Mail

-- Whom the worked rows (Core/Shopping.lua) have something to send to: a list
-- of { name, needs = { { itemID, name, amount } } }. `who` is the one shopped for;
-- nil: every character, in the order they come up in the rows.
--
-- A row that stands for a Snack and its Twins (Twins count as one) has mail =
-- { { itemID, name, owned } }: what you own of each of them. Its amount is
-- then shared out over those items, the one you own most of first, each item
-- once over all receivers; every need names the row's Snack as `snack` (r.key).
function Mail.Receivers(rows, who)
  local list, byName, left = {}, {}, {}
  local function add(name, r, amount)
    if amount <= 0 then return end
    local to = byName[name]
    if not to then
      to = { name = name, needs = {} }
      byName[name], list[#list + 1] = to, to
    end
    if not r.mail then
      to.needs[#to.needs + 1] = { itemID = r.itemID, name = r.name, amount = amount, snack = r.key }
      return
    end
    if not left[r] then
      local order = {}
      for i, m in ipairs(r.mail) do order[i] = { itemID = m.itemID, name = m.name, owned = m.owned or 0 } end
      table.sort(order, function(a, b)
        if a.owned ~= b.owned then return a.owned > b.owned end
        return a.itemID < b.itemID
      end)
      left[r] = order
    end
    for _, m in ipairs(left[r]) do
      local take = math.min(amount, m.owned)
      if take > 0 then
        to.needs[#to.needs + 1] = { itemID = m.itemID, name = m.name, amount = take, snack = r.key }
        m.owned, amount = m.owned - take, amount - take
      end
    end
    -- More to send than you own of them (never by Shopping's sums): the Snack itself.
    if amount > 0 then to.needs[#to.needs + 1] = { itemID = r.itemID, name = r.name, amount = amount, snack = r.key } end
  end
  for _, r in ipairs(rows) do
    if who then add(who, r, r.send)
    else for _, part in ipairs(r.parts or {}) do add(part.name, r, part.send) end end
  end
  return list
end

-- How much of what each receiver needs is at hand, every item counted once:
-- `attached` (item ID -> count) belongs to the mail being written `to` (a
-- name), `counts` (the bags) is shared out in the order of the receivers.
-- Returns for each { name, amount = how many items it needs, inBags = how many
-- of them are at hand, items = the same for each: { itemID, name, amount, inBags } }.
function Mail.Cover(receivers, counts, attached, to)
  local left, list = {}, {}
  for id, n in pairs(counts) do left[id] = n end
  for i, receiver in ipairs(receivers) do
    local entry = { name = receiver.name, amount = 0, inBags = 0, items = {} }
    local mine = attached and to and receiver.name:lower() == to:lower() and attached or {}
    for j, need in ipairs(receiver.needs) do
      local got = math.min(need.amount, mine[need.itemID] or 0)
      local more = math.min(need.amount - got, left[need.itemID] or 0)
      left[need.itemID] = (left[need.itemID] or 0) - more
      got = got + more
      entry.items[j] = { itemID = need.itemID, name = need.name or ("item " .. need.itemID), amount = need.amount, inBags = got,
        snack = need.snack }
      entry.amount, entry.inBags = entry.amount + need.amount, entry.inBags + got
    end
    list[i] = entry
  end
  return list
end

-- What of `items` (what a receiver needs, each with its itemID and amount) one
-- of its Setups misses: `missing` is item ID -> how many. In their order.
-- Items that are Twins of one Snack (their `snack`) share what is missing of it.
function Mail.Only(items, missing)
  local list, left = {}, {}
  for _, item in ipairs(items) do
    local key = item.snack or item.itemID
    if left[key] == nil then left[key] = missing[key] or 0 end
    local amount = math.min(item.amount, left[key])
    if amount > 0 then
      left[key] = left[key] - amount
      list[#list + 1] = { itemID = item.itemID, name = item.name, amount = amount, inBags = item.inBags and math.min(item.inBags, amount),
        snack = item.snack }
    end
  end
  return list
end

-- What a covered receiver (Mail.Cover) needs for each of its Setups (list of
-- { name, missing }): a list of { name, amount, inBags, items }, as for the
-- receiver itself. A Snack of two Setups counts in both.
function Mail.BySetup(entry, setups)
  local list = {}
  for i, setup in ipairs(setups) do
    local part = { name = setup.name, amount = 0, inBags = 0, items = Mail.Only(entry.items, setup.missing) }
    for _, item in ipairs(part.items) do
      part.amount, part.inBags = part.amount + item.amount, part.inBags + item.inBags
    end
    list[i] = part
  end
  return list
end

-- Picks from stacks (list of { bag, slot, itemID, count }) what the needs ask
-- for, into `room` free places of the mail; `attached` (item ID -> count) is
-- in it already. Whole stacks first, the biggest first; what is left comes off
-- the smallest stack that is bigger. Returns { picks = list of { stack, amount,
-- split = true when only a part of the stack goes }, items = how many that is,
-- later = how many are in the bags but did not fit, short = how many are not
-- in the bags }.
function Mail.Pick(needs, stacks, room, attached)
  local plan = { picks = {}, items = 0, later = 0, short = 0 }
  for _, need in ipairs(needs) do
    local left = need.amount - (attached and attached[need.itemID] or 0)
    local mine, inBags = {}, 0
    for _, s in ipairs(stacks) do
      if s.itemID == need.itemID then mine[#mine + 1] = s; inBags = inBags + s.count end
    end
    table.sort(mine, function(a, b)
      if a.count ~= b.count then return a.count > b.count end
      if a.bag ~= b.bag then return a.bag < b.bag end
      return a.slot < b.slot
    end)
    if left > 0 then
      plan.short = plan.short + math.max(0, left - inBags)
      left = math.min(left, inBags)
      local bigger
      local function take(stack, amount)
        if #plan.picks >= room then return end
        plan.picks[#plan.picks + 1] = { stack = stack, amount = amount, split = amount < stack.count or nil }
        plan.items, left = plan.items + amount, left - amount
      end
      for _, s in ipairs(mine) do
        if left > 0 and s.count <= left then take(s, s.count) elseif s.count > left then bigger = s end
      end
      if left > 0 and bigger and bigger.count > left then take(bigger, left) end
      plan.later = plan.later + left
    end
  end
  return plan
end

-- What is not at hand for each character mail goes to, of worked rows for all
-- characters (Shopping.WorkAll) and what is covered of them (Mail.Cover): a
-- list of { name, bank, buy, items = { { itemID, name, bank, buy } } }. bank:
-- how many of an item that is to send are not in the bags nor in the mail
-- being written, so in the bank; buy: how many of a row's Snack the character
-- misses beyond what can be sent. Only characters and items with one of the
-- two: first what is to send, then what is only to buy. Not the character you
-- play, nor one your mail does not reach.
function Mail.Missing(rows, covered)
  local list, byName = {}, {}
  local function itemOf(who, itemID, name)
    local entry = byName[who]
    if not entry then
      entry = { name = who, bank = 0, buy = 0, items = {}, byID = {} }
      byName[who], list[#list + 1] = entry, entry
    end
    local item = entry.byID[itemID]
    if not item then
      item = { itemID = itemID, name = name or ("item " .. itemID), bank = 0, buy = 0 }
      entry.byID[itemID], entry.items[#entry.items + 1] = item, item
    end
    return item, entry
  end
  for _, sent in ipairs(covered or {}) do
    for _, it in ipairs(sent.items) do
      local bank = it.amount - it.inBags
      if bank > 0 then
        local item, entry = itemOf(sent.name, it.itemID, it.name)
        item.bank, entry.bank = item.bank + bank, entry.bank + bank
      end
    end
  end
  for _, r in ipairs(rows) do
    for _, part in ipairs(r.parts or {}) do
      local buy = (part.me or part.far or r.notSold) and 0 or math.max(0, (part.missing or 0) - (part.send or 0))
      if buy > 0 then
        local item, entry = itemOf(part.name, r.itemID, r.name)
        item.buy, entry.buy = item.buy + buy, entry.buy + buy
      end
    end
  end
  for _, entry in ipairs(list) do entry.byID = nil end
  return list
end

-- The sums of Mail.Missing: how many items to take out of the bank, how many to buy.
function Mail.MissingTotal(missing)
  local bank, buy = 0, 0
  for _, entry in ipairs(missing) do bank, buy = bank + entry.bank, buy + entry.buy end
  return bank, buy
end
