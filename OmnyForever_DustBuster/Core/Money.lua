-- DustBuster: copper as text ("1g 09s 50c"), for the tooltip and the tab.
local _, ns = ...

local Money = {}
ns.Money = Money

-- Copper (a whole number ≥ 0) as "1g 09s 50c": leading zero units left out,
-- trailing zero units too, the units after the first two-digit.
function Money.Text(copper)
  copper = math.floor(math.abs(copper or 0) + 0.5)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = g .. "g" end
  if s > 0 or (g > 0 and c > 0) then parts[#parts + 1] = (#parts > 0 and string.format("%02d", s) or s) .. "s" end
  if c > 0 then parts[#parts + 1] = (#parts > 0 and string.format("%02d", c) or c) .. "c" end
  if #parts == 0 then return "0c" end
  return table.concat(parts, " ")
end

-- Copper with its sign: "+10s 60c", "-2s 50c", "0c".
function Money.Signed(copper)
  local rounded = math.floor((copper or 0) + 0.5)
  if rounded == 0 then return "0c" end
  return (rounded > 0 and "+" or "-") .. Money.Text(rounded)
end
