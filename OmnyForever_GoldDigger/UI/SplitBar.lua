-- GoldDigger: the split bar, one building block for the tab's Session card
-- and the Session window. Three Rects side by side, as wide as the parts of
-- a Haul (money gold, vendor-valued items silver-grey, auction-valued items
-- ice blue; Core/Split.lua does the arithmetic), 1px apart; a part of 0
-- copper is not drawn; an empty Haul shows the bar in the track colour.
-- Optionally a legend below it: a small coloured square and "Money 3g 26s"
-- per part.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local SplitBar = {}
ns.SplitBar = SplitBar

local GAP = 1 -- px between two parts
local LABELS = { money = "Money", vendor = "Vendor", auction = "Auction" }
local SQUARE, LEGEND_GAP = 8, 14 -- the legend's squares; px between two of its entries
SplitBar.LEGEND_Y = 6 -- px from the bar's bottom to the top of the legend
SplitBar.LEGEND_H = 12 -- the legend's height (one line of small text)

-- A split bar on `parent`, `width` x `height` px (the legend, when
-- `withLegend`, hangs below that, LEGEND_Y + LEGEND_H). Place it with
-- bar:SetPoint; bar:SetSplit(split) draws a Session.Split.
function SplitBar.New(parent, width, height, withLegend)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(width, height)
  bar.track = Style.Fill(bar, C.track)
  bar.parts = {}
  for _, part in ipairs(ns.Split.PARTS) do
    local rect = Style.Rect(bar, C[part])
    rect:SetHeight(height)
    bar.parts[part] = rect
  end
  if withLegend then
    bar.legend = {}
    local anchor
    for _, part in ipairs(ns.Split.PARTS) do
      local square = Style.Rect(bar, C[part])
      square:SetSize(SQUARE, SQUARE)
      if anchor then
        square:SetPoint("LEFT", anchor, "RIGHT", LEGEND_GAP, 0)
      else
        square:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -SplitBar.LEGEND_Y - 2) -- centred on the text's line
      end
      local text = Style.Text(bar, "GameFontHighlightSmall", C.dim)
      text:SetPoint("LEFT", square, "RIGHT", 5, 0)
      bar.legend[part] = text
      anchor = text
    end
  end

  -- Draws `split` ({ money, vendor, auction } in copper): each part as wide
  -- as its share, left to right; the legend names each part's copper.
  function bar:SetSplit(split)
    local widths = ns.Split.Widths(split, width, GAP)
    local x = 0
    for _, part in ipairs(ns.Split.PARTS) do
      local rect, w = self.parts[part], widths[part]
      rect:ClearAllPoints()
      if w > 0 then
        rect:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
        rect:SetWidth(w)
        rect:Show()
        x = x + w + GAP
      else
        rect:Hide()
      end
    end
    self.widths = widths
    self.track:SetShown(x == 0) -- nothing drawn: an empty Haul
    if self.legend then
      for _, part in ipairs(ns.Split.PARTS) do
        self.legend[part]:SetText(LABELS[part] .. " " .. Style.Coins(ns.Format.Money(split[part] or 0)))
      end
    end
  end

  return bar
end
