-- UwUnravelator: copper amounts as text (pure Lua, no WoW API).
local _, ns = ...

local Money = {}
ns.Money = Money

local function formatPositive(copper)
  local g = math.floor(copper / 10000)
  local s = math.floor(copper / 100) % 100
  local c = copper % 100
  if g > 0 then
    return c > 0 and string.format("%dg %02ds %02dc", g, s, c) or string.format("%dg %02ds", g, s)
  elseif s > 0 then
    return c > 0 and string.format("%ds %02dc", s, c) or string.format("%ds", s)
  end
  return string.format("%dc", c)
end

-- Starts at the highest non-zero unit, pads the lower units to two digits and
-- leaves off zero copper: 12005 -> "1g 20s 05c", 60000 -> "6g 00s", 7 -> "7c",
-- -500 -> "-5s" (a negative Margin).
function Money.format(copper)
  if copper < 0 then return "-" .. formatPositive(-copper) end
  return formatPositive(copper)
end
