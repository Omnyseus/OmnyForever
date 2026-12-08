-- Arcade: the Omny Forever Core's flat dark Style in Arcade's violet
-- (#B98CF5, the colour of its TOC Title bracket), plus the card type colours
-- and a few shared bits of the Duel window, the Module Tab and the popup.
local _, ns = ...

local Style = OmnyForever.NewStyle({
  accent = { 0.725, 0.549, 0.961 },
  hp = { 0.345, 0.761, 0.490 },
  low = { 0.898, 0.392, 0.353 },
  amber = { 0.910, 0.714, 0.298 },
  steel = { 0.624, 0.706, 0.784 },
})
ns.Style = Style
local C = Style.COLOR

-- Card type colours (the type is always written on the card as well).
Style.TYPE = {
  ATTACK = { 0.898, 0.392, 0.353 },
  CONTROL = { 0.910, 0.714, 0.298 },
  BLOCK = { 0.624, 0.706, 0.784 },
  FOCUS = { 0.353, 0.663, 0.902 },
}

-- Resource colours as in the game's bars.
Style.RESOURCE = {
  Rage = { 0.85, 0.25, 0.25 },
  Mana = { 0.30, 0.50, 1.00 },
  Energy = { 1.00, 0.85, 0.30 },
}

function Style.Hex(color)
  return string.format("ff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
end

function Style.Colored(text, color) return "|c" .. Style.Hex(color) .. text .. "|r" end

-- A player's name without the realm ("Bob-Realm" -> "Bob"), for showing.
function Style.Short(name) return ((name or "?"):gsub("%-.*$", "")) end

-- A player's name in their class colour (plain when unknown).
function Style.PlayerName(name, class)
  local hex = ns.Game.ClassColor(class)
  return hex and ("|c" .. hex .. name .. "|r") or name
end

-- A class icon (the character creation circle icons) into texture tex.
function Style.SetClassIcon(tex, class)
  local l, r, t, b = ns.Game.ClassIconCoords(class)
  if l then
    tex:SetTexture(ns.Game.CLASS_ICONS)
    tex:SetTexCoord(l, r, t, b)
  else
    tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
end

-- A horizontal bar: bar:SetValue(value, max, text), bar:SetColor(color).
function Style.Bar(parent, width, height)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(width, height)
  Style.Fill(bar, C.track)
  local fill = Style.Rect(bar, C.hp, "ARTWORK")
  fill:SetPoint("TOPLEFT")
  fill:SetPoint("BOTTOMLEFT")
  local text = Style.Text(bar, "GameFontHighlightSmall", C.text)
  text:SetPoint("CENTER")
  function bar:SetColor(color) fill:SetVertexColor(color[1], color[2], color[3], 1) end
  function bar:SetValue(value, max, label)
    local share = max > 0 and math.max(0, math.min(1, value / max)) or 0
    fill:SetWidth(math.max(1, width * share))
    fill:SetShown(share > 0)
    text:SetText(label or "")
  end
  return bar
end

-- A small status chip (text in color on a faint wash of it); chip:Set(text, color).
function Style.Chip(parent)
  local chip = CreateFrame("Frame", nil, parent)
  chip:SetHeight(14)
  local wash = Style.Fill(chip, C.panel, "BACKGROUND")
  local border = Style.Border(chip, C.line)
  local text = Style.Text(chip, "GameFontHighlightSmall", C.text)
  text:SetPoint("CENTER")
  function chip:Set(label, color)
    text:SetText(label)
    text:SetTextColor(color[1], color[2], color[3])
    wash:SetVertexColor(color[1], color[2], color[3], 0.18)
    border(color[1], color[2], color[3], 0.8)
    self:SetWidth((text:GetStringWidth() or 40) + 10)
  end
  return chip
end

-- Makes frame movable by dragging handle; save(point, relPoint, x, y) after a move.
function Style.Movable(frame, handle, save)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function() frame:StartMoving() end)
  handle:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    local point, _, relPoint, x, y = frame:GetPoint(1)
    save(point, relPoint, x, y)
  end)
end

-- A title bar (height h) with an accent stripe and a title; returns bar, title text.
function Style.TitleBar(frame, title, h)
  local bar = CreateFrame("Frame", nil, frame)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("TOPRIGHT")
  bar:SetHeight(h)
  Style.Fill(bar, C.title)
  local stripe = Style.Rect(bar, C.accent, "ARTWORK")
  stripe:SetPoint("TOPLEFT")
  stripe:SetPoint("BOTTOMLEFT")
  stripe:SetWidth(3)
  local text = Style.Text(bar, "GameFontNormal", C.accent)
  text:SetPoint("LEFT", 10, 0)
  text:SetText(title)
  return bar, text
end
