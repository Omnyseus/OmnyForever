-- SnackBar: what the account's other characters own, for the column "Bank & alts" on
-- Shopping. Each character's own counts are kept in SnackBarDB.owned while it is
-- played; where Syndicator (an optional dependency) knows a character, its record is used
-- instead, as it has the mail too.
local _, ns = ...

local Alts = {}
ns.Alts = Alts

local known -- the list of Alts.List, until something changed

-- Lets the next Alts.List read everything anew.
function Alts.Forget() known = nil end

-- Keeps what the character you play has of the items in `ids`: db.owned[name] =
-- { faction, bags, bank = item ID -> count, those it has }. A count the client
-- hides right now stays as it was.
function Alts.Record(db, ids)
  local me = ns.Game.Character()
  if not me then return end
  if type(db.owned) ~= "table" then db.owned = {} end
  local old = type(db.owned[me]) == "table" and db.owned[me] or {}
  local oldBags, oldBank = type(old.bags) == "table" and old.bags or {}, type(old.bank) == "table" and old.bank or {}
  local entry = { faction = ns.Game.Faction() or old.faction, bags = {}, bank = {} }
  for _, id in ipairs(ids) do
    local bags, all = ns.Game.CountIfKnown(id), ns.Game.OwnedIfKnown(id)
    if bags and all then
      entry.bags[id] = bags > 0 and bags or nil
      entry.bank[id] = all > bags and all - bags or nil
    else
      entry.bags[id], entry.bank[id] = oldBags[id], oldBank[id]
    end
  end
  db.owned[me] = entry
end

local function count(list, id)
  local n = type(list) == "table" and list[id]
  return type(n) == "number" and n > 0 and n or 0
end

-- The other characters by name: { { name, reached = whether your mail goes to it,
-- count = function(itemID) } }. The list is shared, not to be changed.
function Alts.List(db)
  if known then return known end
  local me, mine = ns.Game.Character(), ns.Game.Faction()
  local owned = type(db.owned) == "table" and db.owned or {}
  local names, seen = {}, {}
  local function name(n)
    if type(n) == "string" and n ~= me and not seen[n] then seen[n] = true; names[#names + 1] = n end
  end
  for n, entry in pairs(owned) do if type(entry) == "table" then name(n) end end
  for _, n in ipairs(ns.Stock.Names()) do name(n) end
  table.sort(names)
  known = {}
  for i, n in ipairs(names) do
    local own, stock = type(owned[n]) == "table" and owned[n] or {}, ns.Stock.Of(n)
    local reached = not (mine and own.faction and own.faction ~= mine)
    if stock then reached = stock.reached end
    known[i] = { name = n, reached = reached, count = function(id)
      if not stock then return count(own.bags, id) + count(own.bank, id) end
      return count(stock.bags, id) + count(stock.away, id) + (stock.bankSeen and 0 or count(own.bank, id))
    end }
  end
  return known
end

-- Who else has some of the items in `ids` (a Snack and its Twins, or one): the sum of
-- those your mail reaches, and { { name, n, far = true when it does not } }. `but`: a
-- character left out; then yours is one of them.
function Alts.Of(db, ids, but)
  local sum, list = 0, {}
  local function add(name, reached, countOf)
    local n = 0
    for _, id in ipairs(ids) do n = n + countOf(id) end
    if n == 0 then return end
    list[#list + 1] = { name = name, n = n, far = not reached }
    if reached then sum = sum + n end
  end
  local reached = true
  for _, alt in ipairs(Alts.List(db)) do if alt.name == but then reached = alt.reached end end
  if but then add(ns.Game.Character(), reached, ns.Game.Owned) end
  for _, alt in ipairs(Alts.List(db)) do
    if alt.name ~= but then add(alt.name, alt.reached, alt.count) end
  end
  return sum, list
end
