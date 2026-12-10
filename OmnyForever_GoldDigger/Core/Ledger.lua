-- GoldDigger: the Ledger (pure), kept in GoldDiggerDB.ledger:
--   version      the format's version
--   characters   { [character] = { first = copper, days = { [day] = copper } } }
-- `days` holds the last gold seen on each day the character was played,
-- `first` the first gold ever seen of it. A day is a whole number: the days
-- from 1970-01-01 to the local calendar date (Ledger.Day).
local _, ns = ...

local Ledger = {}
Ledger.__index = Ledger
ns.Ledger = Ledger

local VERSION = 1

-- The day number of a calendar date (2026-12-09 -> 20796).
function Ledger.Day(year, month, day)
  local y = month <= 2 and year - 1 or year
  local era = math.floor(y / 400)
  local yearOfEra = y - era * 400
  local dayOfYear = math.floor((153 * (month + (month > 2 and -3 or 9)) + 2) / 5) + day - 1 -- from 1 March
  local dayOfEra = yearOfEra * 365 + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100) + dayOfYear
  return era * 146097 + dayOfEra - 719468
end

-- The calendar date of a day number as year, month, day (20796 -> 2026, 12,
-- 9); the other way round of Ledger.Day.
function Ledger.Date(dayNumber)
  local z = dayNumber + 719468
  local era = math.floor(z / 146097)
  local dayOfEra = z - era * 146097
  local yearOfEra = math.floor((dayOfEra - math.floor(dayOfEra / 1460) + math.floor(dayOfEra / 36524)
    - math.floor(dayOfEra / 146096)) / 365)
  local dayOfYear = dayOfEra - (365 * yearOfEra + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100)) -- from 1 March
  local mp = math.floor((5 * dayOfYear + 2) / 153)
  local day = dayOfYear - math.floor((153 * mp + 2) / 5) + 1
  local month = mp < 10 and mp + 3 or mp - 9
  return yearOfEra + era * 400 + (month <= 2 and 1 or 0), month, day
end

-- Whether v is a whole number from 0 up (a day, an amount of copper).
local function isCount(v)
  return type(v) == "number" and v >= 0 and v == math.floor(v)
end

-- What of a stored character can be read: its days with gold, and its first
-- gold (the earliest day's when that is lost); nil when no day is left.
local function readCharacter(stored)
  if type(stored) ~= "table" or type(stored.days) ~= "table" then return nil end
  local days, earliest = {}, nil
  for day, copper in pairs(stored.days) do
    if isCount(day) and isCount(copper) then
      days[day] = copper
      if not earliest or day < earliest then earliest = day end
    end
  end
  if not earliest then return nil end
  return { first = isCount(stored.first) and stored.first or days[earliest], days = days }
end

-- The Ledger kept in `db` (GoldDiggerDB); what is missing or broken there is
-- made new, a stored value that is no gold is dropped.
function Ledger.Open(db)
  local stored = type(db.ledger) == "table" and db.ledger.characters
  local characters = {}
  for character, c in pairs(type(stored) == "table" and stored or {}) do
    if type(character) == "string" then characters[character] = readCharacter(c) end
  end
  db.ledger = { version = VERSION, characters = characters }
  return setmetatable({ characters = characters }, Ledger)
end

-- Notes that `character` holds `copper` on `day`; the last value of a day
-- wins. Whether it was recorded: not without a name, a day or an amount.
function Ledger:Record(character, day, copper)
  if type(character) ~= "string" or character == "" or not isCount(day) or not isCount(copper) then return false end
  local c = self.characters[character]
  if not c then
    c = { first = copper, days = {} }
    self.characters[character] = c
  end
  c.days[day] = copper
  return true
end

-- What was recorded under the name `old` belongs to `new` (a character once
-- recorded under its first name alone): its days are carried over, a day
-- `new` already has stays as it is.
function Ledger:Rename(old, new)
  local from = self.characters[old]
  if not from or old == new then return end
  self.characters[old] = nil
  local to = self.characters[new]
  if not to then
    self.characters[new] = from
    return
  end
  local earliest = math.huge
  for day in pairs(to.days) do earliest = math.min(earliest, day) end
  for day, copper in pairs(from.days) do
    if day < earliest then to.first = from.first end
    if to.days[day] == nil then to.days[day] = copper end
  end
end

-- The last recorded day of a character (up to the day `upTo`, when given)
-- and its gold then; nil when it has none.
local function latest(c, upTo)
  local last
  for day in pairs(c.days) do
    if (not upTo or day <= upTo) and (not last or day > last) then last = day end
  end
  if last then return last, c.days[last] end
end

-- The gold `character` held when last seen, nil when it was never recorded.
function Ledger:Gold(character)
  local c = self.characters[character]
  if not c then return nil end
  local _, copper = latest(c)
  return copper
end

-- Every recorded character as { character, gold }: the gold it held when
-- last seen; the richest first, then by name.
function Ledger:Characters()
  local list = {}
  for character, c in pairs(self.characters) do
    local _, copper = latest(c)
    list[#list + 1] = { character = character, gold = copper }
  end
  table.sort(list, function(a, b)
    if a.gold ~= b.gold then return a.gold > b.gold end
    return a.character < b.character
  end)
  return list
end

-- The account's gold: what every character held when last seen.
function Ledger:Total()
  local total = 0
  for _, c in ipairs(self:Characters()) do total = total + c.gold end
  return total
end

-- How the account's gold changed over the last `days` days as of `today`
-- (1 = today): per character its gold now against its last value before the
-- span; a character first seen inside the span counts from its first value.
function Ledger:Change(today, days)
  local change = 0
  for _, c in pairs(self.characters) do
    local _, now = latest(c)
    local _, before = latest(c, today - days)
    change = change + now - (before or c.first)
  end
  return change
end

-- The account's change on each of the last `days` days as of `today`, the
-- oldest first and today last: { { day, change }, ... }. A day's change is,
-- summed over the characters played that day, its last value of that day
-- against its last value before it (a character's first day counts from its
-- first value, as in Change). `change` is nil on a day no character was
-- played: nothing is known of it, which is not the same as 0.
function Ledger:DailyChanges(today, days)
  local first = today - days + 1
  local list = {}
  for day = first, today do list[#list + 1] = { day = day } end
  -- Per character one walk through the days, carrying its last value on.
  for _, c in pairs(self.characters) do
    local _, before = latest(c, first - 1)
    local last = before or c.first
    for i, entry in ipairs(list) do
      local value = c.days[entry.day]
      if value then
        list[i].change = (entry.change or 0) + value - last
        last = value
      end
    end
  end
  return list
end
