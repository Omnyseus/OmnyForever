-- UwUnravelator: its Module Tab in the Omny Forever Hub. Left: what the
-- Module does and where to find it (Item Tooltip, Breakdown Panel, commands).
-- Right: every Craft Choice with a remove button (removing one = buy that
-- Intermediate again); the mouse wheel scrolls a list longer than the page.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAGE_W, PAGE_H = OmnyForever.PAGE_W, OmnyForever.PAGE_H -- the Hub's page area (838 x 489), published by the Core
local INFO_W, PAD = 262, 16
local LIST_W = PAGE_W - INFO_W
local LIST_TOP, ROW_H, ICON = 76, 30, 22
local ROWS = math.floor((PAGE_H - LIST_TOP - 30) / ROW_H) -- 12 rows, a line for the scroll hint below

-- Seconds until uncached names have loaded (as in the Breakdown Panel).
local NAME_LOAD_DELAY = 1

local page, countText, emptyText, scrollHint
local rows = {}
local entries, offset = {}, 0

local function hex(c)
  return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end
local ACCENT, TEXT = hex(C.accent), hex(C.text)

-- Info ------------------------------------------------------------------------------

-- Where the Module shows up.
local INFO = {
  { heading = "ITEM TOOLTIP", text = "Any Crafted Item shows its Summary (Craft cost, AH price, Margin). "
    .. "Hold Shift for the whole Breakdown." },
  { heading = "BREAKDOWN PANEL", text = "Next to the auction house: the Breakdown of the selected item, "
    .. "Search all reagents, and a Craft toggle per Intermediate." },
  { heading = "COMMANDS", text = TEXT .. "/uwu|r  show / hide the Breakdown Panel\n"
    .. TEXT .. "/uwu <itemlink>|r  Breakdown in chat\n"
    .. TEXT .. "/uwu debug|r  API checks" },
}

local function createInfo()
  local info = CreateFrame("Frame", nil, page)
  info:SetPoint("TOPLEFT")
  info:SetPoint("BOTTOMLEFT")
  info:SetWidth(INFO_W)
  Style.Fill(info, C.panel)
  local edge = Style.Rect(info, C.line, "BORDER")
  edge:SetPoint("TOPRIGHT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetWidth(1)

  local about = Style.Text(info, "GameFontHighlightSmall", C.text)
  about:SetPoint("TOPLEFT", PAD, -PAD)
  about:SetWidth(INFO_W - 2 * PAD)
  about:SetJustifyH("LEFT")
  about:SetText("Unravels a Crafted Item into its Reagents and shows what they cost at the auction house "
    .. "(Recipes from AtlasLoot, prices from Auctionator).")

  local above = about
  for _, part in ipairs(INFO) do
    local heading = Style.Text(info, "GameFontDisableSmall", C.accent)
    heading:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -14)
    heading:SetText(part.heading)
    local text = Style.Text(info, "GameFontHighlightSmall", C.dim)
    text:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -4)
    text:SetWidth(INFO_W - 2 * PAD)
    text:SetJustifyH("LEFT")
    text:SetSpacing(2)
    text:SetText(part.text)
    above = text
  end
end

-- Craft Choices list ----------------------------------------------------------

local function showItemTooltip(row)
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:SetHyperlink("item:" .. row.itemID) -- as the Breakdown Panel does
  GameTooltip:Show()
end

-- Back to buying; the list and an open Breakdown Panel follow at once.
local function remove(button, itemID)
  if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
  ns.App.SetCraftChoice(itemID, false)
end

local function createRow(list, i)
  local row = CreateFrame("Button", nil, list)
  row:SetSize(LIST_W - 2 * PAD, ROW_H)
  row:SetPoint("TOPLEFT", PAD, -LIST_TOP - (i - 1) * ROW_H)
  row.zebra = Style.Fill(row, { 1, 1, 1, 0.025 })
  row.zebra:SetShown(i % 2 == 1)
  Style.Highlight(row, 0.08)
  row:SetScript("OnEnter", showItemTooltip)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)

  row.iconFrame = Style.Icon(row, ICON)
  row.iconFrame:SetPoint("LEFT", 4, 0)

  row.remove = Style.Button(row, "Remove", 58, 18, function(self) remove(self, row.itemID) end)
  row.remove:SetPoint("RIGHT", -6, 0)
  row.remove.label:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
  row.remove:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Buy it again instead of crafting", 1, 1, 1)
    GameTooltip:Show()
  end)
  row.remove:SetScript("OnLeave", function() GameTooltip:Hide() end)

  row.name = Style.Text(row, "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", row.iconFrame, "RIGHT", 8, 0)
  row.name:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  rows[i] = row
end

local function createList()
  local list = CreateFrame("Frame", nil, page)
  list:SetPoint("TOPLEFT", INFO_W, 0)
  list:SetPoint("BOTTOMRIGHT")
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta
    Tab.Refresh()
  end)

  local heading = Style.Text(list, "GameFontHighlightLarge")
  heading:SetPoint("TOPLEFT", PAD + 4, -PAD)
  heading:SetText("Craft Choices")
  countText = Style.Text(list, "GameFontHighlightSmall", C.faint)
  countText:SetPoint("LEFT", heading, "RIGHT", 8, -1)
  local hint = Style.Text(list, "GameFontDisableSmall", C.dim)
  hint:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -4)
  hint:SetWidth(LIST_W - 2 * PAD - 8)
  hint:SetJustifyH("LEFT")
  hint:SetText("Intermediates you craft instead of buying. Remove one to buy it again.")
  local rule = Style.Rect(list, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", PAD, -LIST_TOP + 6)
  rule:SetPoint("TOPRIGHT", -PAD, -LIST_TOP + 6)
  rule:SetHeight(1)

  for i = 1, ROWS do createRow(list, i) end

  emptyText = Style.Text(list, "GameFontHighlightSmall", C.dim)
  emptyText:SetPoint("TOPLEFT", PAD + 4, -LIST_TOP - 6)
  emptyText:SetWidth(LIST_W - 2 * PAD - 8)
  emptyText:SetJustifyH("LEFT")
  emptyText:SetSpacing(2)
  emptyText:SetText("No Craft Choices yet: every Intermediate is bought.\n\nAt the auction house, click "
    .. ACCENT .. "Craft|r on an Intermediate in the Breakdown Panel to craft it instead.")

  scrollHint = Style.Text(list, "GameFontDisableSmall", C.faint)
  scrollHint:SetPoint("BOTTOMLEFT", PAD + 4, 10)
end

-- Item name and quality as the Craft Choices list needs them (nil while the
-- client has not cached the item).
local function itemInfo(itemID)
  local name, _, quality = ns.Items.Info(itemID)
  return name, quality
end

-- Renders once more after the names have loaded (at most one pending).
local renderPending = false
local function renderSoon()
  if renderPending then return end
  renderPending = true
  C_Timer.After(NAME_LOAD_DELAY, function()
    renderPending = false
    Tab.Refresh(true)
  end)
end

-- Fills the list with the saved Craft Choices while the tab is shown (the
-- page's OnShow catches up on changes made meanwhile). Uncached names are
-- requested and the list rendered once more when they have loaded; a
-- scheduled render does not schedule another one (names that never load stay
-- "item:<id>").
function Tab.Refresh(isScheduled)
  if not (page and page:IsVisible()) then return end
  local missing
  entries, missing = ns.CraftChoices.List(ns.App.CraftChoices(), itemInfo)
  offset = math.max(0, math.min(offset, #entries - ROWS))
  for _, entry in ipairs(entries) do
    if not entry.name then ns.Items.Request(entry.itemID) end
  end

  for i, row in ipairs(rows) do
    local entry = entries[offset + i]
    row:SetShown(entry ~= nil)
    if entry then
      row.itemID = entry.itemID
      row.iconFrame.icon:SetTexture(ns.Items.Icon(entry.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
      if entry.name then
        row.name:SetText(entry.name)
        row.name:SetTextColor(ns.Items.QualityColor(entry.quality))
      else
        row.name:SetText("item:" .. entry.itemID)
        row.name:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
      end
    end
  end

  countText:SetText(#entries > 0 and tostring(#entries) or "")
  emptyText:SetShown(#entries == 0)
  scrollHint:SetShown(#entries > ROWS)
  scrollHint:SetText(string.format("%d-%d of %d  -  scroll for more", offset + 1,
    math.min(offset + ROWS, #entries), #entries))
  if missing and not isScheduled then renderSoon() end
end

-- Builds the Module Tab into `p`, the empty page below the Hub's tab row
-- (OmnyForever.RegisterModule's `tab`; called once, the first time it shows).
function Tab.Build(p)
  page = p
  createInfo()
  createList()
  page:SetScript("OnShow", function() Tab.Refresh() end) -- the Hub shows the page right after building it
end
