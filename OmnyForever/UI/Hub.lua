-- Omny Forever: the Hub window. Title bar with the logo, a tab row
-- (Overview, then one Module Tab per Loaded Module that registered a tab
-- builder) and the page of the selected tab (OmnyForever.PAGE_W x PAGE_H).
-- Built the first time it opens; its position is remembered in
-- OmnyForeverDB.hub (per account) and kept on screen when restored.
local _, ns = ...

local Core = OmnyForever
local Style = Core.Style
local C = Style.COLOR

local WIDTH, HEIGHT = 840, 560
local TITLE_H, TABS_H = 40, 30

-- The page a Module Tab gets (838 x 489): the Hub minus its 1px border, its
-- title bar and its tab row. Module Tabs lay out from these values (since
-- 2026-12-06 all five fill the page; OmnyForever.PageArea is unused but kept).
Core.PAGE_W, Core.PAGE_H = WIDTH - 2, HEIGHT - TITLE_H - TABS_H - 1
local OVERVIEW = "Overview"

local window
local tabs = {} -- in tab order: { key, label, accent, build, refresh, built, button, page }
local selected = OVERVIEW

local function savePosition()
  if not OmnyForeverDB then return end -- moved before PLAYER_LOGIN set it up
  local point, _, relPoint, x, y = window:GetPoint(1)
  OmnyForeverDB.hub = { point = point, relPoint = relPoint, x = x, y = y }
end

local function restorePosition()
  window:ClearAllPoints()
  local p = OmnyForeverDB and OmnyForeverDB.hub
  if p and p.point then
    -- A position saved for a smaller Hub must not push this one off screen.
    p = ns.Position.Clamp(p, UIParent:GetWidth(), UIParent:GetHeight(), WIDTH, HEIGHT)
    window:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
  else
    window:SetPoint("CENTER")
  end
end

local function tabOf(key)
  for _, tab in ipairs(tabs) do
    if tab.key == key then return tab end
  end
end

local function selectTab(key)
  selected = tabOf(key) and key or OVERVIEW
  for _, tab in ipairs(tabs) do
    local active = tab.key == selected
    if active and not tab.built then
      tab.built = true
      tab.build(tab.page)
    end
    tab.page:SetShown(active)
    tab.button.bar:SetShown(active)
    local color = active and C.text or C.dim
    tab.button.label:SetTextColor(color[1], color[2], color[3])
  end
  local tab = tabOf(selected)
  if tab.refresh then tab.refresh() end
end

local function createTitle()
  local title = CreateFrame("Frame", nil, window)
  title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(TITLE_H)
  Style.Fill(title, C.title)
  local logo = title:CreateTexture(nil, "ARTWORK")
  logo:SetSize(22, 22)
  logo:SetPoint("LEFT", 14, 0)
  logo:SetTexture(Core.ICON)
  logo:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local name = Style.Text(title, "GameFontNormal", C.accent)
  name:SetPoint("LEFT", logo, "RIGHT", 10, 0)
  name:SetText("Omny Forever")
  local sub = Style.Text(title, "GameFontDisableSmall", C.dim)
  sub:SetPoint("LEFT", name, "RIGHT", 10, 0)
  sub:SetText("Your WoW Forever AddOns")

  local close = CreateFrame("Button", nil, title)
  close:SetSize(24, 24)
  close:SetPoint("RIGHT", -8, 0)
  local x = Style.Text(close, "GameFontHighlight", C.dim)
  x:SetPoint("CENTER")
  x:SetText("x")
  close:SetScript("OnEnter", function() x:SetTextColor(C.accent[1], C.accent[2], C.accent[3]) end)
  close:SetScript("OnLeave", function() x:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
  close:SetScript("OnClick", function() window:Hide() end)
end

-- One tab button along the top and its (hidden) page below the tab row.
local function addTab(row, body, tab)
  local prev = tabs[#tabs]
  local b = CreateFrame("Button", nil, row)
  b.label = Style.Text(b, "GameFontHighlightSmall", C.dim)
  b.label:SetPoint("CENTER", 0, 1)
  b.label:SetText(tab.label)
  b:SetSize(math.max(84, (b.label:GetStringWidth() or 0) + 28), TABS_H)
  if prev then b:SetPoint("LEFT", prev.button, "RIGHT", 2, 0) else b:SetPoint("LEFT", 10, 0) end
  Style.Highlight(b, 0.08)
  local accent = tab.accent or C.accent
  b.bar = Style.Rect(b, accent, "OVERLAY")
  b.bar:SetPoint("BOTTOMLEFT", 8, 0)
  b.bar:SetPoint("BOTTOMRIGHT", -8, 0)
  b.bar:SetHeight(2)
  b:SetScript("OnClick", function() selectTab(tab.key) end)
  tab.button = b

  tab.page = CreateFrame("Frame", nil, body)
  tab.page:SetAllPoints()
  tab.page:Hide()
  tabs[#tabs + 1] = tab
end

local function createWindow()
  window = CreateFrame("Frame", "OmnyForeverHub", UIParent)
  window:SetSize(WIDTH, HEIGHT)
  window:SetFrameStrata("HIGH")
  window:SetToplevel(true)
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self:SetUserPlaced(false) -- OmnyForeverDB keeps the position, not the layout cache
    savePosition()
  end)
  window:Hide()
  tinsert(UISpecialFrames, "OmnyForeverHub") -- Escape closes it
  Style.Fill(window, { C.bg[1], C.bg[2], C.bg[3], 1 }) -- opaque: no names of the world behind it show through the pages
  Style.Border(window, C.line, "OVERLAY")
  restorePosition()

  createTitle()

  local row = CreateFrame("Frame", nil, window)
  row:SetPoint("TOPLEFT", 1, -TITLE_H)
  row:SetPoint("TOPRIGHT", -1, -TITLE_H)
  row:SetHeight(TABS_H)
  Style.Fill(row, C.panel)
  local rule = Style.Rect(row, C.line, "BORDER")
  rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetHeight(1)

  local body = CreateFrame("Frame", nil, window)
  body:SetPoint("TOPLEFT", 1, -(TITLE_H + TABS_H))
  body:SetPoint("BOTTOMRIGHT", -1, 1)

  addTab(row, body, { key = OVERVIEW, label = "Overview", build = ns.Overview.Build, refresh = ns.Overview.Refresh })
  for _, m in ipairs(Core.Modules()) do
    if m.tab then addTab(row, body, { key = m.key, label = m.name, accent = m.accent, build = m.tab }) end
  end
end

-- A w x h frame centred on a Module Tab's page, for a Module Tab laid out for
-- a smaller page (e.g. the 598 x 333 of the old 600 x 404 Hub). No Module
-- uses it since they all fill the page (2026-12-06); kept for one that may.
function Core.PageArea(page, w, h)
  local area = CreateFrame("Frame", nil, page)
  area:SetSize(w, h)
  area:SetPoint("CENTER")
  return area
end

-- Opens the Hub on the tab of Module `key` (nil or unknown: the Overview).
function Core.OpenHub(key)
  if not window then createWindow() end
  window:Show()
  selectTab(key or OVERVIEW)
end

-- Shows the Hub on the tab it last showed, or hides it.
function Core.ToggleHub()
  if window and window:IsShown() then window:Hide() else Core.OpenHub(selected) end
end
