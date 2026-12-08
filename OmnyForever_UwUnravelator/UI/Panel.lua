-- UwUnravelator: Breakdown Panel. Docked to the right of AuctionHouseFrame,
-- shows the Breakdown of the item selected in the browse results.
-- Blizzard_AuctionHouseUI is load-on-demand, so the panel is built once
-- AuctionHouseFrame exists (ADDON_LOADED, or AUCTION_HOUSE_SHOW as a fallback).
-- The selection is followed by hooking AuctionHouseFrame:SelectBrowseResult
-- (verified with /uwu debug); the browse result carries itemKey.itemID.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Panel = {}
ns.Panel = Panel

local WIDTH, PAD = 340, 12
local TITLE_H, HEADER_H, ROW_H, ICON, SUMMARY_H, BUTTON_H = 26, 44, 38, 28, 18, 24
local INNER = WIDTH - 2 * PAD

-- Text colours of the Price Source markers.
local VENDOR_HEX, STALE_HEX = "|cffe6c35c", "|cff808080"

local frame
local header, hintText, reagentsLabel, summaryCard, searchAll, footer
local reagentRows, summaryRows = {}, {}
local itemID -- the item the panel shows, nil before the first selection
local namesMissing -- set by nameOf during a render

-- Seconds until uncached names have loaded, and until Auctionator has stored
-- the prices of new auction house results.
local NAME_LOAD_DELAY, PRICE_STORE_DELAY = 1, 0.5

-- Name of an item; an uncached one is requested (and shows as "item:<id>").
local function nameOf(id)
  local name = ns.Items.Info(id)
  if name then return name end
  ns.Items.Request(id)
  namesMissing = true
  return "item:" .. id
end

local function money(copper)
  return copper and Style.Coins(ns.Money.format(copper)) or "?"
end

-- Searches the auction house for these items. Names that are not cached yet
-- cannot be searched: they are requested and the player is asked to retry.
local function search(ids)
  local names, missing = {}, false
  for _, id in ipairs(ids) do
    local name = ns.Items.Info(id)
    if name then names[#names + 1] = name else ns.Items.Request(id); missing = true end
  end
  if missing then
    ns.App.Print("Item names are still loading - try again in a moment.")
    return
  end
  local err = ns.Prices.SearchExact(names)
  if err then ns.App.Print("Search failed: " .. err) end
end

-- Every Reagent of b, then the Reagents its Intermediates are crafted from
-- (their prices make up the Craft price), each once.
local function reagentIDsToSearch(b)
  local ids, seen = {}, {}
  local function add(id)
    if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
  end
  for _, r in ipairs(b.reagents) do add(r.itemID) end
  for _, r in ipairs(b.reagents) do
    for _, viaID in ipairs(r.via or {}) do add(viaID) end
  end
  return ids
end

-- Second line of a Reagent row: Unit Price, Stale age and Vendor marker. A
-- crafted Intermediate shows it on its Craft toggle instead.
local function reagentDetail(r)
  local text = money(r.unitPrice) .. " each"
  if r.staleDays then text = text .. "  " .. STALE_HEX .. "(" .. r.staleDays .. "d)|r" end
  if r.source == "Vendor" then text = text .. "  " .. VENDOR_HEX .. "vendor|r" end
  return text
end

local function names(ids)
  local list = {}
  for _, id in ipairs(ids or {}) do list[#list + 1] = nameOf(id) end
  return table.concat(list, ", ")
end

-- Tooltip of a Craft toggle: both options with their prices.
local function craftToggleTooltip(toggle)
  local r = toggle.reagent
  local crafting = r.source == "Craft"
  local buy = crafting and r.alternative or r
  local craft = crafting and r or r.alternative
  GameTooltip:SetOwner(toggle, "ANCHOR_RIGHT")
  GameTooltip:AddLine("Craft instead of buying", 1, 1, 1)
  GameTooltip:AddDoubleLine("Buy" .. (buy.source == "Vendor" and " (vendor)" or ""), money(buy.unitPrice) .. " each",
    C.dim[1], C.dim[2], C.dim[3], 1, 1, 1)
  local craftLabel = craft.via and ("Craft from " .. names(craft.via)) or "Craft (its reagents are not all priced)"
  GameTooltip:AddDoubleLine(craftLabel, money(craft.unitPrice) .. " each", 0.4, 0.85, 0.8, 1, 1, 1)
  GameTooltip:AddLine(crafting and "Click: buy it instead" or "Click: craft it instead",
    C.faint[1], C.faint[2], C.faint[3])
  GameTooltip:Show()
end


local render -- defined below; scheduled renders and Panel.Refresh call it

-- Building blocks -------------------------------------------------------------------

local function reagentRow(i)
  if reagentRows[i] then return reagentRows[i] end
  local row = CreateFrame("Button", nil, frame)
  row:SetScript("OnClick", function(self) search({ self.itemID }) end)
  row:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. self.itemID) -- SetItemByID is not verified on WoW Forever
    GameTooltip:AddLine("Click: search the auction house", C.faint[1], C.faint[2], C.faint[3])
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:SetSize(INNER, ROW_H)
  row.zebra = Style.Fill(row, { 1, 1, 1, 0.025 })
  Style.Highlight(row, 0.12)

  row.iconFrame = Style.Icon(row, ICON)
  row.iconFrame:SetPoint("LEFT", 4, 0)

  row.total = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.total:SetPoint("TOPRIGHT", -6, -6)
  row.total:SetJustifyH("RIGHT")

  row.name = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.name:SetPoint("TOPLEFT", row.iconFrame, "TOPRIGHT", 8, 1)
  row.name:SetPoint("RIGHT", row.total, "LEFT", -8, 0)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)

  -- Craft toggle, only on Intermediates: a pill that lights up while the
  -- player has chosen to Craft this Reagent instead of buying it.
  local toggle = CreateFrame("Button", nil, row)
  toggle:SetSize(46, 14)
  toggle:SetPoint("BOTTOMRIGHT", -6, 5)
  toggle.bg = Style.Fill(toggle, C.button)
  Style.Border(toggle, C.line)
  Style.Highlight(toggle, 0.25)
  toggle.label = Style.Text(toggle, "GameFontHighlightSmall", C.dim)
  toggle.label:SetPoint("CENTER", 0, 0)
  toggle.label:SetText("Craft")
  toggle:SetScript("OnClick", function(self)
    ns.App.SetCraftChoice(self.reagent.itemID, self.reagent.source ~= "Craft") -- re-renders the panel
    if GameTooltip.IsOwned and GameTooltip:IsOwned(self) then craftToggleTooltip(self) end
  end)
  toggle:SetScript("OnEnter", craftToggleTooltip)
  toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row.toggle = toggle

  row.detail = Style.Text(row, "GameFontHighlightSmall", C.dim)
  row.detail:SetPoint("BOTTOMLEFT", row.iconFrame, "BOTTOMRIGHT", 8, -1)
  row.detail:SetPoint("RIGHT", row, "RIGHT", -58, 0)
  row.detail:SetJustifyH("LEFT")
  row.detail:SetWordWrap(false)

  reagentRows[i] = row
  return row
end

local function summaryRow(i)
  if summaryRows[i] then return summaryRows[i] end
  local row = CreateFrame("Frame", nil, summaryCard)
  row:SetSize(INNER - 16, SUMMARY_H)
  row.label = Style.Text(row, "GameFontNormalSmall", C.dim)
  row.label:SetPoint("LEFT", 0, 0)
  row.value = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.value:SetPoint("RIGHT", 0, 0)
  summaryRows[i] = row
  return row
end

local function hideFrom(list, first)
  for i = first, #list do list[i]:Hide() end
end

-- Render ------------------------------------------------------------------------

-- Header: icon, item link and what the Recipe makes.
local function fillHeader(b)
  header:SetShown(itemID ~= nil)
  header.rule:SetShown(itemID ~= nil)
  if not itemID then return end
  local name, itemLink = ns.Items.Info(itemID)
  header.iconFrame.icon:SetTexture(ns.Items.Icon(itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
  header.name:SetText(itemLink or name or nameOf(itemID))
  if b then
    local count = #b.reagents
    local sub = count .. (count == 1 and " reagent" or " reagents")
    if (b.yield or 1) > 1 then sub = sub .. "  |  Recipe makes " .. b.yield end
    header.sub:SetText(sub)
  else
    header.sub:SetText("")
  end
end

-- Fills the panel with the Breakdown of itemID and sizes it to fit.
local function fill()
  local y = -TITLE_H - PAD
  local b = itemID and ns.Breakdown.build(itemID, ns.App.lookups)
  fillHeader(b)
  if itemID then y = y - HEADER_H end

  reagentsLabel:SetShown(b ~= nil)
  if b then
    reagentsLabel:ClearAllPoints()
    reagentsLabel:SetPoint("TOPLEFT", PAD + 4, y)
    y = y - 16
  end

  local reagents = b and b.reagents or {}
  for i, r in ipairs(reagents) do
    local row = reagentRow(i)
    row.itemID = r.itemID
    local _, _, quality = ns.Items.Info(r.itemID)
    row.iconFrame.icon:SetTexture(ns.Items.Icon(r.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    row.name:SetText(r.count .. "x " .. nameOf(r.itemID))
    row.name:SetTextColor(ns.Items.QualityColor(quality))
    row.total:SetText(money(r.lineTotal))
    row.detail:SetText(reagentDetail(r))
    row.toggle.reagent = r
    row.toggle:SetShown(r.alternative ~= nil)
    local on = r.source == "Craft"
    local bg = on and C.accent or C.button
    row.toggle.bg:SetVertexColor(bg[1], bg[2], bg[3], on and 0.85 or 1)
    local fg = on and { 1, 1, 1 } or C.dim
    row.toggle.label:SetTextColor(fg[1], fg[2], fg[3])
    row.zebra:SetShown(i % 2 == 1)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", PAD, y)
    row:Show()
    y = y - ROW_H
  end
  hideFrom(reagentRows, #reagents + 1)

  local summary = b and ns.BreakdownText.summary(b) or {}
  summaryCard:SetShown(#summary > 0)
  if #summary > 0 then
    y = y - 10
    summaryCard:ClearAllPoints()
    summaryCard:SetPoint("TOPLEFT", PAD, y)
    local cy = -8
    for i, text in ipairs(summary) do
      local row = summaryRow(i)
      local isMargin = i == #summary and text[1] == "Margin"
      row.label:SetText(text[1])
      -- Margin carries its own green/red, coin letters would break it.
      row.value:SetText(isMargin and text[2] or Style.Coins(text[2]))
      row.value:SetFontObject(isMargin and "GameFontHighlight" or "GameFontHighlightSmall")
      row.label:SetFontObject(isMargin and "GameFontNormal" or "GameFontNormalSmall")
      row.label:SetTextColor(isMargin and 1 or C.dim[1], isMargin and 0.82 or C.dim[2], isMargin and 0 or C.dim[3])
      if isMargin then cy = cy - 4 end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 8, cy)
      row:Show()
      cy = cy - SUMMARY_H - (isMargin and 2 or 0)
    end
    hideFrom(summaryRows, #summary + 1)
    summaryCard:SetHeight(-cy + 6)
    y = y + cy - 6
  else
    hideFrom(summaryRows, 1)
  end

  searchAll:SetShown(b ~= nil)
  footer:SetShown(b ~= nil)
  if b then
    searchAll:ClearAllPoints()
    searchAll:SetPoint("TOPLEFT", PAD, y - 10)
    y = y - 10 - BUTTON_H
    footer:ClearAllPoints()
    footer:SetPoint("TOP", frame, "TOP", 0, y - 6)
    y = y - 6 - 12
  end

  hintText:SetShown(b == nil)
  if not b then
    hintText:SetText(itemID and "Not a Crafted Item: no AtlasLoot Recipe creates it."
      or "Select an item in the browse results to see its Breakdown.")
    hintText:ClearAllPoints()
    hintText:SetPoint("TOPLEFT", PAD + 4, y - 4)
    y = y - 36
  end
  frame:SetHeight(-y + PAD)
end

-- Renders once more after delay seconds (at most one such render pending).
local renderPending = false
local function renderSoon(delay)
  if renderPending then return end
  renderPending = true
  C_Timer.After(delay, function()
    renderPending = false
    render(true)
  end)
end

-- Fills the panel. Uncached names are requested and the panel rendered once
-- more when they have loaded; a scheduled render does not schedule another
-- one (names that never load stay "item:<id>").
function render(isScheduled)
  namesMissing = false
  fill()
  if namesMissing and not isScheduled then renderSoon(NAME_LOAD_DELAY) end
end

-- Frame -------------------------------------------------------------------------------

local function create()
  frame = CreateFrame("Frame", "UwUnravelatorPanel", AuctionHouseFrame)
  frame:SetWidth(WIDTH)
  frame:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 4, 0)
  frame:EnableMouse(true)
  Style.Fill(frame, C.bg)
  Style.Border(frame, C.line)

  local titleBar = Style.Rect(frame, C.title, "BORDER")
  titleBar:SetPoint("TOPLEFT", 1, -1)
  titleBar:SetPoint("TOPRIGHT", -1, -1)
  titleBar:SetHeight(TITLE_H - 1)
  local title = Style.Text(frame, "GameFontNormal", C.accent)
  title:SetPoint("TOPLEFT", PAD, -6)
  title:SetText("UwUnravelator")

  local close = Style.Text(frame, "GameFontHighlightSmall", C.faint)
  close:SetPoint("TOPRIGHT", -PAD, -7)
  close:SetText("/uwu to hide")

  header = CreateFrame("Frame", nil, frame)
  header:SetSize(INNER, HEADER_H - 8)
  header:SetPoint("TOPLEFT", PAD, -TITLE_H - PAD + 2)
  header.iconFrame = Style.Icon(header, 34)
  header.iconFrame:SetPoint("LEFT", 0, 0)
  header.name = Style.Text(header, "GameFontNormal")
  header.name:SetPoint("TOPLEFT", header.iconFrame, "TOPRIGHT", 10, -2)
  header.name:SetPoint("RIGHT", header, "RIGHT", 0, 0)
  header.name:SetJustifyH("LEFT")
  header.name:SetWordWrap(false)
  header.sub = Style.Text(header, "GameFontHighlightSmall", C.dim)
  header.sub:SetPoint("BOTTOMLEFT", header.iconFrame, "BOTTOMRIGHT", 10, 2)
  local rule = Style.Rect(frame, C.line)
  rule:SetPoint("TOPLEFT", PAD, -TITLE_H - HEADER_H - PAD + 6)
  rule:SetPoint("TOPRIGHT", -PAD, -TITLE_H - HEADER_H - PAD + 6)
  rule:SetHeight(1)
  header.rule = rule

  reagentsLabel = Style.Text(frame, "GameFontNormalSmall", C.faint)
  reagentsLabel:SetText("REAGENTS")

  summaryCard = CreateFrame("Frame", nil, frame)
  summaryCard:SetWidth(INNER)
  Style.Fill(summaryCard, C.title)
  Style.Border(summaryCard, C.line)
  local accentBar = Style.Rect(summaryCard, C.accent, "ARTWORK")
  accentBar:SetPoint("TOPLEFT", 0, 0)
  accentBar:SetPoint("BOTTOMLEFT", 0, 0)
  accentBar:SetWidth(2)

  searchAll = Style.Button(frame, "Search all reagents", INNER, BUTTON_H, function()
    local b = ns.Breakdown.build(itemID, ns.App.lookups)
    if b then search(reagentIDsToSearch(b)) end
  end)
  searchAll.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3])

  footer = Style.Text(frame, "GameFontHighlightSmall", C.faint)
  footer:SetText("Click a reagent to search it")

  hintText = Style.Text(frame, "GameFontHighlightSmall", C.dim)
  hintText:SetWidth(INNER - 8)
  hintText:SetJustifyH("LEFT")

  frame:SetScript("OnShow", function() render() end)
  render()
end

-- Shows the Breakdown of id (nil: the "select an item" hint).
function Panel.ShowItem(id)
  itemID = id
  if frame then render() end
end

-- Renders the panel again if it is open (App.SetCraftChoice calls it).
function Panel.Refresh()
  if frame and frame:IsVisible() then render() end
end

-- Shows or hides the panel (it stays hidden across auction house visits until
-- toggled again). Returns whether it is shown now, nil if the auction house
-- UI has not loaded yet.
function Panel.Toggle()
  if not frame then return nil end
  frame:SetShown(not frame:IsShown())
  return frame:IsShown()
end

local function attach()
  if frame or not AuctionHouseFrame then return end
  create()
  hooksecurefunc(AuctionHouseFrame, "SelectBrowseResult", function(_, browseResult)
    local key = browseResult and browseResult.itemKey
    Panel.ShowItem(key and key.itemID)
  end)
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:RegisterEvent("AUCTION_HOUSE_SHOW")
watcher:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
watcher:SetScript("OnEvent", function(_, event, addonName)
  if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
    -- New results (a browse or an Auctionator search): Auctionator stores their
    -- prices on the same event, so the panel re-renders a moment later.
    if frame and itemID and frame:IsVisible() then renderSoon(PRICE_STORE_DELAY) end
    return
  end
  if event == "ADDON_LOADED" and addonName ~= "Blizzard_AuctionHouseUI" then return end
  attach()
end)
attach() -- in case the auction house UI loaded before UwUnravelator
