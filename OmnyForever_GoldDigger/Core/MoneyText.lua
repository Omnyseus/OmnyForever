-- GoldDigger: reads the money out of the game's loot message (pure). The
-- message is written in the client's language, so the client's own texts say
-- what to look for:
--   own      the texts of the player's own money ("You loot %s", "Your
--            share of the loot is %s."); %s is the amount
--   gold, silver, copper   the coin texts ("%d Gold")
local _, ns = ...

local MoneyText = {}
ns.MoneyText = MoneyText

local COPPER_PER = { gold = 10000, silver = 100, copper = 1 }
local NUMBER = "(%d[%d%.,]*)" -- with thousands separators

-- A Lua pattern for a client text: everything literal, its one placeholder
-- (%s, %d, %1$s, %1$d) replaced by `capture`. nil for no text.
local function pattern(text, capture)
  if type(text) ~= "string" then return nil end
  local marked = text:gsub("%%%d*%$?[sd]", "\0")
  local escaped = marked:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
  return (escaped:gsub("%z", function() return capture end))
end

-- The amount part of an own-money message, nil for any other message. A text
-- with more around the amount is tried before a shorter one that would
-- swallow it ("You loot %s (%s deposited to guild bank)" before "You loot
-- %s"); of several amounts the first is the player's.
local function ownAmount(text, own)
  local formats = {}
  for _, format in ipairs(type(own) == "table" and own or {}) do
    if type(format) == "string" then formats[#formats + 1] = format end
  end
  table.sort(formats, function(a, b) return #a > #b end)
  for _, format in ipairs(formats) do
    local amount = text:match("^" .. pattern(format, "(.+)") .. "$")
    if amount then return amount end
  end
end

-- The copper of the player's own looted money in `text`; nil when the
-- message is not about the player's own money or names no coins.
function MoneyText.Copper(text, strings)
  if type(text) ~= "string" or type(strings) ~= "table" then return nil end
  local amount = ownAmount(text, strings.own)
  if not amount then return nil end
  local total, found = 0, false
  for coin, worth in pairs(COPPER_PER) do
    local p = pattern(strings[coin], NUMBER)
    local digits = p and amount:match(p)
    if digits then
      total, found = total + tonumber((digits:gsub("%D", ""))) * worth, true
    end
  end
  if found then return total end
end
