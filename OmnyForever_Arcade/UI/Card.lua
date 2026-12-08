-- Arcade: one card (100x116), the same widget in the hand and on the stage.
-- A type stripe on top, the icon, type and cost ("1x" for a Special), the
-- name, the effect text and a footer: what the card beats, why it cannot be
-- played, or whether it beats the opponent's open card. The full text also
-- shows in a tooltip.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Rules = ns.Rules

local Card = {}
ns.Card = Card

Card.W, Card.H = 100, 116

local function costText(class, card)
  if card.cost == 0 then return "Free" end
  return card.cost .. " " .. Rules.Class(class).resource
end

-- What a card beats, for its footer: text and the colour of the beaten type.
local function beatsText(card)
  if card.type == "ATTACK" then return "beats Control", Style.TYPE.CONTROL end
  if card.type == "CONTROL" then return "beats Block", Style.TYPE.BLOCK end
  if card.type == "BLOCK" then
    return card.total and "beats Attack, Control" or "beats Attack", Style.TYPE.ATTACK
  end
  return "weak to Attack", Style.TYPE.ATTACK
end

-- A new card under parent; onClick(cardId) when clicked while playable.
function Card.New(parent, onClick)
  local f = CreateFrame("Button", nil, parent)
  f:SetSize(Card.W, Card.H)
  f.bg = Style.Fill(f, C.panel)
  f.border = Style.Border(f, C.line, "OVERLAY")
  f.stripe = Style.Rect(f, C.line, "ARTWORK")
  f.stripe:SetPoint("TOPLEFT")
  f.stripe:SetPoint("TOPRIGHT")
  f.stripe:SetHeight(3)
  f.icon = Style.Icon(f, 22)
  f.icon:SetPoint("TOPLEFT", 6, -9)
  f.typeText = Style.Text(f, "GameFontHighlightSmall", C.dim)
  f.typeText:SetPoint("TOPLEFT", 32, -8)
  f.special = Style.Text(f, "GameFontHighlightSmall", C.accent)
  f.special:SetPoint("TOPRIGHT", -5, -8)
  f.cost = Style.Text(f, "GameFontHighlightSmall", C.dim)
  f.cost:SetPoint("TOPLEFT", 32, -20)
  f.name = Style.Text(f, "GameFontHighlightSmall", C.text)
  f.name:SetPoint("TOPLEFT", 6, -35)
  f.name:SetWidth(88)
  f.name:SetJustifyH("LEFT")
  f.body = Style.Text(f, "GameFontDisableSmall", C.dim)
  f.body:SetPoint("TOPLEFT", 6, -59)
  f.body:SetWidth(88)
  f.body:SetJustifyH("LEFT")
  f.body:SetJustifyV("TOP")
  f.body:SetHeight(44)
  f.footer = Style.Text(f, "GameFontHighlightSmall", C.accent)
  f.footer:SetPoint("BOTTOMLEFT", 6, 4)
  f.footer:SetWidth(90)
  f.footer:SetJustifyH("LEFT")
  f.center = Style.Text(f, "GameFontNormal", C.faint)
  f.center:SetPoint("CENTER")
  f.washed = Style.Rect(f, { C.accent[1], C.accent[2], C.accent[3], 0.12 }, "BORDER")
  f.washed:SetAllPoints()
  Style.Highlight(f)
  f:SetScript("OnClick", function(self)
    if self.playable and onClick then onClick(self.cardId) end
  end)
  Card.WithTooltip(f, "ANCHOR_TOP")
  return f
end

-- Shows the full card in the tooltip while the mouse is over owner (which
-- holds .class and .cardId; nothing when it holds none).
function Card.WithTooltip(owner, anchor)
  owner:SetScript("OnEnter", function(self)
    if not self.cardId or not GameTooltip then return end
    local card = Rules.Card(self.class, self.cardId)
    GameTooltip:SetOwner(self, anchor)
    GameTooltip:SetText(card.name)
    GameTooltip:AddLine(Rules.TYPE_NAMES[card.type] .. ", " .. costText(self.class, card) .. ", " .. (beatsText(card)), 0.8, 0.8, 0.8)
    GameTooltip:AddLine(card.text, 1, 1, 1, true)
    if card.special then GameTooltip:AddLine("Once per Duel.", C.accent[1], C.accent[2], C.accent[3]) end
    GameTooltip:Show()
  end)
  owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

local function setFace(f, shown)
  for _, w in ipairs({ f.icon, f.typeText, f.special, f.cost, f.name, f.body, f.footer, f.stripe }) do w:SetShown(shown) end
end

local function paint(fs, color) fs:SetTextColor(color[1], color[2], color[3]) end

-- Shows a card face up. opts:
--   state  "playable", "disabled", "picked", "dim" or "plain"
--   why    shown in red when disabled
--   versus the opponent's open card: the footer says whether this one beats it
--   result "won" / "lost" on the stage (green frame / faded)
function Card.Fill(f, class, cardId, opts)
  opts = opts or {}
  local card = Rules.Card(class, cardId)
  f.class, f.cardId = class, cardId
  setFace(f, true)
  f.center:SetText("")
  local color = Style.TYPE[card.type]
  f.stripe:SetVertexColor(color[1], color[2], color[3], 1)
  f.icon.icon:SetTexture(card.icon)
  f.typeText:SetText(Rules.TYPE_NAMES[card.type]:upper())
  paint(f.typeText, color)
  f.special:SetText(card.special and "1x" or "")
  f.cost:SetText(costText(class, card))
  paint(f.cost, Style.RESOURCE[Rules.Class(class).resource] or C.dim)
  f.name:SetText(card.name)
  f.body:SetText(card.text)

  local state = opts.state or "plain"
  local edge = state == "picked" and C.accent or state == "playable" and C.track or C.line
  local alpha = (state == "disabled" or state == "dim") and 0.4 or 1
  if state == "disabled" and opts.why then
    f.footer:SetText(opts.why)
    paint(f.footer, C.low)
  elseif opts.versus and state == "playable" then
    local beats = Rules.Beats(card, opts.versus)
    if beats > 0 then
      f.footer:SetText("BEATS IT")
      paint(f.footer, C.hp)
      edge = C.hp
    elseif beats < 0 then
      f.footer:SetText("LOSES TO IT")
      paint(f.footer, C.low)
      alpha = 0.6
    else
      f.footer:SetText("no clash")
      paint(f.footer, C.dim)
    end
  else
    local text, beaten = beatsText(card)
    f.footer:SetText(text)
    paint(f.footer, beaten)
  end
  if opts.result == "won" then edge = C.hp
  elseif opts.result == "lost" then edge, alpha = C.low, 0.55 end
  f.border(edge[1], edge[2], edge[3], 1)
  f.playable = state == "playable"
  f.washed:SetShown(state == "picked")
  f:SetAlpha(alpha)
  f:Show()
end

-- The back of a card: locked (a hidden Pick is made: "LOCKED IN" on an
-- accent wash) or empty ("?").
function Card.Back(f, locked)
  f.class, f.cardId, f.playable = nil, nil, false
  setFace(f, false)
  f.washed:SetShown(locked)
  f:SetAlpha(1)
  if locked then
    f.center:SetText("LOCKED IN")
    paint(f.center, C.accent)
    f.border(C.accent[1], C.accent[2], C.accent[3], 1)
  else
    f.center:SetText("?")
    paint(f.center, C.faint)
    f.border(C.line[1], C.line[2], C.line[3], 1)
  end
  f:Show()
end
