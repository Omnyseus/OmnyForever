-- NeedyGreedy: the Omny Forever Core's flat dark Style in NeedyGreedy's gold
-- (#FFD24A, the colour of its TOC Title bracket).
local _, ns = ...

local Style = OmnyForever.NewStyle({ accent = { 1, 0.82, 0.29 } })
ns.Style = Style

-- Coloured text, shared by the cards and the Stats ----------------------------------

-- "ffRRGGBB" of a colour { r, g, b }.
function Style.Hex(color)
  return string.format("ff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
end

-- text in colour { r, g, b }.
function Style.Colored(text, color)
  return "|c" .. Style.Hex(color) .. text .. "|r"
end

-- A player's name in their class colour (plain when the client does not know the class).
function Style.PlayerName(name, class)
  local color = ns.Game.ClassColor(class)
  return color and ("|c" .. color .. name .. "|r") or name
end

-- A label in gold when it is the chosen one (a view, the sorted column), else dim.
function Style.ShowChosen(label, chosen)
  local color = chosen and Style.COLOR.accent or Style.COLOR.dim
  label:SetTextColor(color[1], color[2], color[3])
end
