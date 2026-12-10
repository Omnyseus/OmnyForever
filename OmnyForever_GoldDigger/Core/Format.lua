-- GoldDigger: how a running time and an amount of money are written (pure).
local _, ns = ...

local Format = {}
ns.Format = Format

-- Seconds as "2:05", from an hour on "1:00:00".
function Format.Duration(seconds)
  local s = math.max(0, math.floor(seconds))
  local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
  if h > 0 then return string.format("%d:%02d:%02d", h, m, s % 60) end
  return string.format("%d:%02d", m, s % 60)
end

-- Copper as "1g 2s 3c" (rounded to whole copper, empty coins left out, "0c" for none).
function Format.Money(copper)
  local c = math.max(0, math.floor(copper + 0.5))
  local parts = {}
  if c >= 10000 then parts[#parts + 1] = math.floor(c / 10000) .. "g" end
  if c % 10000 >= 100 then parts[#parts + 1] = math.floor(c % 10000 / 100) .. "s" end
  if c % 100 > 0 or #parts == 0 then parts[#parts + 1] = (c % 100) .. "c" end
  return table.concat(parts, " ")
end

-- A change in copper as "+1g 2s" or "-7s" (rounded to whole copper, "0c" for none).
function Format.Change(copper)
  local c = math.floor(math.abs(copper) + 0.5)
  if c == 0 then return "0c" end
  return (copper < 0 and "-" or "+") .. Format.Money(c)
end

-- A saved Session's date and time as "09.12. 21:14" (day.month. hour:minute);
-- of another year than `thisYear` (or when that is not known) with the year
-- in two digits, "09.12.25 21:14". `at` is { year, month, day, hour, min }
-- (as date("*t") gives it); nil when there is none.
function Format.ShortDate(at, thisYear)
  if not at then return nil end
  local year = at.year == thisYear and "" or string.format("%02d", at.year % 100)
  return string.format("%02d.%02d.%s %02d:%02d", at.day, at.month, year, at.hour, at.min)
end

-- An item link ("|cff1eff00|Hitem:...|h[Living Essence]|h|r") as its name
-- without brackets and its colour code ("|cff1eff00", nil when it has none):
-- the Session window's loot ticker. A text that is no link is its own name
-- (brackets taken off); nil when it is no text.
function Format.LinkName(link)
  if type(link) ~= "string" then return nil end
  local name = link:match("|h%[(.-)%]|h") or link:match("^%[(.*)%]$") or link
  return name, link:match("^(|c%x%x%x%x%x%x%x%x)")
end
