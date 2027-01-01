-- SnackBar: what another character of the account owns, from Syndicator (an
-- optional dependency), which records it: bags, bank and mail as of that
-- character's last visit (mail sent to it counts once it is sent). Guarded
-- like every client call; GoldDigger's Hoard reads the same data.
local _, ns = ...

local Stock = {}
ns.Stock = Stock

local function api()
  local a = type(Syndicator) == "table" and Syndicator.API
  if type(a) == "table" and type(a.GetAllCharacters) == "function" and type(a.GetByCharacterFullName) == "function" then
    return a
  end
end

function Stock.Available() return api() ~= nil end

local function readable(v, kind) return not ns.Game.IsSecret(v) and type(v) == kind end

-- Adds the items in `slots` (one bag, one bank tab or the mail) to counts.
-- A mailed item whose mail ran out is gone.
local function add(counts, slots, now)
  for _, slot in pairs(type(slots) == "table" and slots or {}) do
    if type(slot) == "table" and readable(slot.itemID, "number") and readable(slot.itemCount, "number")
      and not (now and readable(slot.expirationTime, "number") and slot.expirationTime < now) then
      counts[slot.itemID] = (counts[slot.itemID] or 0) + slot.itemCount
    end
  end
end

-- The data of the character (first name and surname), or nil.
local function dataOf(character)
  local a = api()
  if not a then return nil end
  local ok, names = pcall(a.GetAllCharacters)
  for _, fullName in ipairs(ok and type(names) == "table" and names or {}) do
    local okData, data = pcall(a.GetByCharacterFullName, fullName)
    if okData and type(data) == "table" and type(data.details) == "table"
      and readable(data.details.character, "string") and data.details.character == character then
      return data
    end
  end
end

-- The characters Syndicator knows (first name and surname); none without it.
function Stock.Names()
  local a, list = api(), {}
  if not a then return list end
  local ok, names = pcall(a.GetAllCharacters)
  for _, fullName in ipairs(ok and type(names) == "table" and names or {}) do
    local okData, data = pcall(a.GetByCharacterFullName, fullName)
    if okData and type(data) == "table" and type(data.details) == "table" and readable(data.details.character, "string") then
      list[#list + 1] = data.details.character
    end
  end
  return list
end

-- Whether Syndicator has seen the character.
function Stock.Knows(character) return dataOf(character) ~= nil end

-- Whether mail from the character you play goes to the one of `data`: on WoW
-- Forever it stays within a faction and a ruleset (PvE, PvP ..., which
-- Syndicator keeps as the realm). True when either is not known.
local function reached(data)
  local mine = dataOf(ns.Game.Character())
  if not mine then return true end
  for _, key in ipairs({ "faction", "realmNormalized" }) do
    local a, b = mine.details[key], data.details[key]
    if readable(a, "string") and readable(b, "string") and a ~= b then return false end
  end
  return true
end

-- { bags, away = item ID -> count (away: bank and mail), bankSeen, reached =
-- whether your mail goes to it }, or nil when Syndicator is missing or never saw the character.
function Stock.Of(character)
  local data = dataOf(character)
  if not data then return nil end
  local stock = { bags = {}, away = {}, bankSeen = false, reached = reached(data) }
  for _, bag in pairs(type(data.bags) == "table" and data.bags or {}) do add(stock.bags, bag) end
  -- WoW Forever's bank has tabs; `bank` is the one of older clients.
  if type(data.bankTabs) == "table" and next(data.bankTabs) ~= nil then
    stock.bankSeen = true
    for _, tab in pairs(data.bankTabs) do add(stock.away, type(tab) == "table" and tab.slots) end
  elseif type(data.bank) == "table" and next(data.bank) ~= nil then
    stock.bankSeen = true
    for _, bag in pairs(data.bank) do add(stock.away, bag) end
  end
  add(stock.away, data.mail, ns.Game.ServerTime())
  return stock
end

-- Calls fn whenever what Syndicator knows of bags, banks or mail changed.
function Stock.OnChange(fn)
  local registry = type(Syndicator) == "table" and Syndicator.CallbackRegistry
  if type(registry) ~= "table" or type(registry.RegisterCallback) ~= "function" then return end
  for _, event in ipairs({ "Ready", "BagCacheUpdate", "MailCacheUpdate", "CharacterDeleted" }) do
    pcall(registry.RegisterCallback, registry, event, function() fn() end, Stock)
  end
end
