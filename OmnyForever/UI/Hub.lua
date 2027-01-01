-- Omny Forever: the Hub window (docs/UI-Overhaul.md).
--
--   +------------------------------------------------------------+
--   | logo  Omny Forever                     [Edit layout]   [x] |  title bar 40
--   +----------+-------------------------------------------------+
--   | Overview | | Module  state text           [Move…] [Action] |  context row 30
--   | LOOT     +-------------------------------------------------+
--   |  ◆ Insta |                                                 |
--   | ECONOMY  |          the page fills the remaining space     |
--   |  ...     |          (838 x 489 minimum)                    |
--   +----------+-------------------------------------------------+
--     sidebar 176
--
-- The bottom-right grip changes the saved window dimensions. The sidebar
-- folds below 1016 and the Overview grows with the available page area.
-- Optional fields of a Module's registration (OmnyForever.RegisterModule)
-- the Hub reads besides key, name, accent and tab:
--   group    sidebar group ("Loot", "Economy", "Character", "Play", or
--            its own); known Modules have theirs, the rest go to Other
--   refresh  refresh() each time its page is shown
--   status   status() -> text (and optional {r,g,b}): its state in the
--            context row, e.g. "Session running · 12m"
--   action   { label, onClick } or action() -> that or nil: the page's
--            primary action in the context row, e.g. Start session
-- A Module calls OmnyForever.RefreshHubContext() when its state or action
-- changed while its page is shown.
-- In combat the Hub is locked, for every Module alike: greyed, readable, its
-- pages take no clicks (see "Combat lock").
local _, ns = ...

local Core = OmnyForever
local Style = Core.Style
local C = Style.COLOR
local T = ns.Tabs

local Hub = {}
ns.Hub = Hub

local NAV_W, TITLE_H, CONTEXT_H, HEIGHT = T.NAV_W, T.TITLE_H, T.CONTEXT_H, T.HEIGHT
local NAV_ITEM_H, NAV_HEAD_H, NAV_TOP = 26, 24, 10

-- Minimum page size. A module can register page.OmnyResize(width, height)
-- in its builder to reflow its existing controls at larger dimensions.
Core.PAGE_W, Core.PAGE_H = T.PAGE_W, T.PAGE_H
local OVERVIEW = "Overview"
local OVERVIEW_TEXT = "Your Omny Forever Modules, the Hub's size and your layout."

local window, nav, navContent, context, body, menu
local tabs = {} -- in sidebar order: { key, label, accent, def, build, refresh, built, button, page }
local selected = OVERVIEW
local layout = { compact = false, width = T.FULL_W, height = HEIGHT, scale = 1 }
local navScroll, navOverflow = 0, 0
local locked = false -- in combat
local veil -- the grey over the locked Hub

-- Scale and position -----------------------------------------------------------

local function screenSize()
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  return tonumber(w) or 0, tonumber(h) or 0
end

function Hub.PageHeight()
  return layout.height - TITLE_H - CONTEXT_H - 1
end

local function savePosition()
  if not OmnyForeverDB or not window then return end -- moved before PLAYER_LOGIN set it up
  local point, _, relPoint, x, y = window:GetPoint(1)
  if not point then return end
  local s = layout.scale
  OmnyForeverDB.hub = { point = point, relPoint = relPoint, x = (x or 0) * s, y = (y or 0) * s }
end

local function restorePosition()
  window:ClearAllPoints()
  local p = OmnyForeverDB and OmnyForeverDB.hub
  if type(p) == "table" and p.point then
    -- In the Hub's own units: UIParent units divided by its scale. A position
    -- saved for a smaller Hub or a smaller scale must not push it off screen.
    local s = layout.scale
    local sw, sh = screenSize()
    local pos = { point = p.point, relPoint = p.relPoint, x = (tonumber(p.x) or 0) / s, y = (tonumber(p.y) or 0) / s }
    if sw > 0 and sh > 0 then pos = ns.Position.Clamp(pos, sw / s, sh / s, layout.width, layout.height) end
    window:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
  else
    window:SetPoint("CENTER")
  end
end

-- Context row ------------------------------------------------------------------

local function tabOf(key)
  for _, tab in ipairs(tabs) do
    if tab.key == key then return tab end
  end
end

-- The anchors (OmnyForever.GetAnchors, the layout editor) of a Module, by
-- its display name (or key). Overview has no movable module windows.
local function anchorsOf(tab)
  if not tab.def then return {} end
  local ok, all = pcall(Core.GetAnchors)
  if not ok or type(all) ~= "table" then return {} end
  local a1, a2 = tab.label, tab.key
  local list = {}
  for _, a in ipairs(all) do
    if type(a) == "table" and a.id ~= nil and (a.module == a1 or a.module == a2) then list[#list + 1] = a end
  end
  return list
end

local function openEditor(id)
  if type(Core.OpenEditor) ~= "function" then return end
  if menu then menu:Close() end
  if id ~= nil then Core.OpenEditor(id) else Core.OpenEditor() end
end

local function call(fn)
  if type(fn) ~= "function" then return fn end
  local ok, a, b = pcall(fn)
  if ok then return a, b end
end

-- Puts the selected page's name, state and actions into the context row.
local function refreshContext()
  if not context then return end
  local tab = tabOf(selected)
  local accent = tab.accent or C.accent
  context.edge:SetVertexColor(accent[1], accent[2], accent[3], 1)
  context.name:SetText(tab.label)
  context.name:SetTextColor(accent[1], accent[2], accent[3])

  local state, color
  if tab.def then state, color = call(tab.def.status) else state = OVERVIEW_TEXT end
  if type(state) ~= "string" then state = nil end
  color = type(color) == "table" and color or C.dim
  context.state:SetText(state or "")
  context.state:SetTextColor(color[1], color[2], color[3])

  local right = context
  local action = not locked and tab.def and call(tab.def.action)
  if type(action) == "table" and action.label then
    context.action.label:SetText(action.label)
    context.action:SetWidth(math.max(96, (context.action.label:GetStringWidth() or 0) + 28))
    context.action.onClick = action.onClick
    context.action:Show()
    right = context.action
  else
    context.action:Hide()
  end

  local anchors = anchorsOf(tab)
  context.anchors = anchors
  context.move:ClearAllPoints()
  if right == context then context.move:SetPoint("RIGHT", -8, 0) else context.move:SetPoint("RIGHT", right, "LEFT", -8, 0) end
  context.move:SetShown(not locked and #anchors > 0 and type(Core.OpenEditor) == "function")
  if #anchors == 1 then
    context.move.label:SetText("Move " .. (anchors[1].label or "") .. "…")
  else
    context.move.label:SetText("Move…")
  end
  context.move:SetWidth(math.max(72, (context.move.label:GetStringWidth() or 0) + 24))
  context.state:ClearAllPoints()
  context.state:SetPoint("LEFT", context.name, "RIGHT", 10, 0)
  if context.move:IsShown() then right = context.move end
  if right == context then context.state:SetPoint("RIGHT", -8, 0)
  else context.state:SetPoint("RIGHT", right, "LEFT", -10, 0) end
end

-- Called by a Module when its state or primary action changed.
function Core.RefreshHubContext()
  if window and window:IsShown() then refreshContext() end
end

-- Combat lock ------------------------------------------------------------------

-- From the start of combat to its end nothing on a page can be changed: a grey
-- veil lies over the Hub and a shield over the page takes its clicks and the
-- mouse wheel. The title bar (moving, closing) and the sidebar stay in use.
-- Windows a Module opened outside the Hub are not touched.
local LOCK_ALPHA = 0.85 -- of the whole Hub
local LOCK_GREY = { 0.42, 0.44, 0.47, 0.38 }
local LOCK_RED = { 1, 0.25, 0.25 }
local LOCK_CHECK = 0.5 -- seconds between two looks whether combat is over

local function inCombat()
  return InCombatLockdown ~= nil and InCombatLockdown() and true or false
end

-- The pictures greyed by the lock, each with whether it was grey before. What a
-- Module sets meanwhile (an item used up in the fight) is kept for afterwards.
local greyed = {}

local function grey(region)
  if greyed[region] ~= nil or not (region.SetDesaturated and region.IsDesaturated) then return end
  greyed[region] = region:IsDesaturated() and true or false
  region:SetDesaturated(true)
  region.SetDesaturated = function(_, on) greyed[region] = on and true or false end
end

local function ungrey()
  for region, was in pairs(greyed) do
    region.SetDesaturated = nil -- the client's own again
    region:SetDesaturated(was)
  end
  greyed = {}
end

-- Readies `frame` and what is in it for the shield: ends typing, greys the
-- pictures, closes popups on a higher strata (they would lie above it).
-- Returns the highest frame level found, at least `top`.
local function settle(frame, top)
  if frame.HasFocus and frame:HasFocus() then frame:ClearFocus() end
  top = math.max(top, frame:GetFrameLevel() or 0)
  for _, region in ipairs({ frame:GetRegions() }) do grey(region) end
  local strata = frame:GetFrameStrata()
  for _, child in ipairs({ frame:GetChildren() }) do
    if child == veil or child == menu.catcher or child == window.title.close then -- ours
    elseif child:GetFrameStrata() ~= strata then
      if child:IsShown() then child:Hide() end
    else
      top = settle(child, top)
    end
  end
  return top
end

-- Puts the veil just above all the Hub holds, no higher: a window standing in
-- front of the Hub stays in front.
local function cover()
  local top = settle(window, 0)
  veil:SetFrameLevel(top + 5)
  veil.shield:SetFrameLevel(top + 6)
  window.title.close:SetFrameLevel(top + 7) -- not greyed: it still closes the Hub
  menu.catcher:SetFrameLevel(top + 10) -- the compact Hub's Modules menu still opens
end

local function createVeil()
  veil = CreateFrame("Frame", nil, window) -- takes no clicks itself
  veil:SetAllPoints()
  Style.Fill(veil, LOCK_GREY, "ARTWORK")
  veil.shield = CreateFrame("Frame", nil, veil)
  veil.shield:SetAllPoints(body)
  veil.shield:EnableMouse(true)
  veil.shield:EnableMouseWheel(true)
  veil.shield:SetScript("OnMouseWheel", function() end)
  -- Says why, in the middle of the window and not faded.
  local sign = CreateFrame("Frame", nil, veil.shield)
  sign:SetSize(300, 56)
  sign:SetPoint("CENTER", window, "CENTER")
  if sign.SetIgnoreParentAlpha then sign:SetIgnoreParentAlpha(true) end
  Style.Fill(sign, { C.bg[1], C.bg[2], C.bg[3], 0.92 })
  Style.Border(sign, LOCK_RED)
  sign.text = Style.Text(sign, "GameFontNormalHuge", LOCK_RED)
  sign.text:SetPoint("CENTER")
  sign.text:SetText("Locked in combat")
  veil.sign = sign
  veil:Hide()
end

local function showEdit()
  window.title.edit:SetShown(not locked and type(Core.OpenEditor) == "function" and #Core.GetAnchors() > 0)
end

-- Selection --------------------------------------------------------------------

local function paintButton(b, active)
  if not b then return end
  b.bar:SetShown(active)
  b.active:SetShown(active)
  local color = active and C.text or { 0.765, 0.808, 0.855 }
  b.label:SetTextColor(color[1], color[2], color[3])
end

local function resizePage(tab)
  if not tab or not tab.built or tab.key == OVERVIEW then return end
  local w = math.max(T.PAGE_W, math.floor(layout.width) - 2 - (layout.compact and 0 or NAV_W))
  local h = math.max(T.PAGE_H, math.floor(Hub.PageHeight()))
  if w == tab.width and h == tab.height then return end
  tab.width, tab.height = w, h
  if type(tab.page.OmnyResize) == "function" then tab.page.OmnyResize(w, h) end
end

local function selectTab(key)
  selected = tabOf(key) and key or OVERVIEW
  if menu then menu:Close() end
  for _, tab in ipairs(tabs) do
    local active = tab.key == selected
    if active and not tab.built then
      tab.built = true
      tab.build(tab.page)
    end
    tab.page:SetShown(active)
    if active then resizePage(tab) end
    paintButton(tab.button, active)
  end
  local tab = tabOf(selected)
  if tab.refresh then tab.refresh() end
  refreshContext()
  if locked then cover() end
end

-- Sidebar ----------------------------------------------------------------------

local function placeNav()
  local avail = layout.height - TITLE_H - 1 - NAV_TOP
  navOverflow = math.max(0, (navContent.total or 0) - avail)
  navScroll = math.max(0, math.min(navScroll, navOverflow))
  navContent:ClearAllPoints()
  navContent:SetPoint("TOPLEFT", 0, -NAV_TOP + navScroll)
  navContent:SetPoint("TOPRIGHT", 0, -NAV_TOP + navScroll)
end

local function navButton(tab, y)
  local b = CreateFrame("Button", nil, navContent)
  b:SetHeight(NAV_ITEM_H)
  b:SetPoint("TOPLEFT", 8, -y)
  b:SetPoint("TOPRIGHT", -9, -y)
  b.active = Style.Fill(b, { 0.153, 0.2, 0.271, 1 })
  Style.Highlight(b, 0.08)
  local accent = tab.accent or C.accent
  b.bar = Style.Rect(b, accent, "OVERLAY") -- the selection edge
  b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(3)
  b.mark = Style.Rect(b, accent, "ARTWORK")
  b.mark:SetSize(6, 6)
  b.mark:SetPoint("LEFT", 13, 0)
  if b.mark.SetRotation then b.mark:SetRotation(math.pi / 4) end
  b.label = Style.Text(b, "GameFontHighlight", C.dim)
  b.label:SetPoint("LEFT", 28, 0)
  b.label:SetPoint("RIGHT", -4, 0)
  b.label:SetJustifyH("LEFT")
  b.label:SetText(tab.label)
  b:SetScript("OnClick", function() selectTab(tab.key) end)
  b:EnableMouseWheel(true)
  b:SetScript("OnMouseWheel", function(_, delta) navScroll = navScroll - delta * NAV_ITEM_H; placeNav() end)
  tab.button = b
  paintButton(b, false)
end

local function navHeading(text, y)
  local h = Style.Heading(navContent, text)
  h:SetPoint("BOTTOMLEFT", navContent, "TOPLEFT", 16, -y - NAV_HEAD_H + 6)
  return h
end

local function createNav()
  nav = CreateFrame("Frame", nil, window)
  nav:SetPoint("TOPLEFT", 1, -TITLE_H)
  nav:SetPoint("BOTTOMLEFT", 1, 1)
  nav:SetWidth(NAV_W)
  Style.Fill(nav, C.panel)
  if nav.SetClipsChildren then nav:SetClipsChildren(true) end
  local edge = Style.Rect(nav, C.line, "BORDER")
  edge:SetPoint("TOPRIGHT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetWidth(1)
  nav:EnableMouseWheel(true)
  nav:SetScript("OnMouseWheel", function(_, delta) navScroll = navScroll - delta * NAV_ITEM_H; placeNav() end)
  navContent = CreateFrame("Frame", nil, nav)
  navContent:SetHeight(1)
end

-- The sidebar's entries: Overview, then each group with its Modules.
local function buildNav(groups)
  local y = 0
  navButton(tabs[1], y)
  y = y + NAV_ITEM_H
  for _, g in ipairs(groups) do
    y = y + 6
    navHeading(g.label, y)
    y = y + NAV_HEAD_H
    for _, m in ipairs(g.modules) do
      navButton(tabOf(m.key), y)
      y = y + NAV_ITEM_H
    end
  end
  navContent.total = y + 8
  placeNav()
end

-- The compact Hub's Modules menu (the sidebar as a list).
local function openMenu()
  local items = {}
  local group
  for _, tab in ipairs(tabs) do
    if tab.group and tab.group ~= group then
      group = tab.group
      items[#items + 1] = { heading = group }
    end
    local key = tab.key
    items[#items + 1] = { text = tab.label, accent = tab.accent, active = key == selected,
      onClick = function() selectTab(key) end }
  end
  menu:Open(context.menu, items, NAV_W)
end

-- Title bar, context row, window -----------------------------------------------

local function createTitle()
  local title = CreateFrame("Frame", nil, window)
  title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(TITLE_H)
  Style.Fill(title, C.title)
  local rule = Style.Rect(title, C.line, "BORDER")
  rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetHeight(1)
  -- Only the title bar moves the Hub.
  title:EnableMouse(true)
  title:RegisterForDrag("LeftButton")
  title:SetScript("OnDragStart", function() window:StartMoving() end)
  title:SetScript("OnDragStop", function() window:GetScript("OnDragStop")(window) end)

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
  sub:SetText(Core.Flavor.subtitle)

  local close = Style.CloseButton(title, function() window:Hide() end)
  close:SetPoint("RIGHT", -6, 0)
  if close.SetIgnoreParentAlpha then close:SetIgnoreParentAlpha(true) end -- nor faded with the locked Hub
  title.close = close
  title.edit = Style.PrimaryButton(title, "Edit layout", 104, 24, function() openEditor() end)
  title.edit:SetPoint("RIGHT", close, "LEFT", -8, 0)
  window.title = title
end

local function createContext()
  context = CreateFrame("Frame", nil, window)
  context:SetHeight(CONTEXT_H)
  Style.Fill(context, C.bg)
  local rule = Style.Rect(context, C.line, "BORDER")
  rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetHeight(1)
  context.edge = Style.Rect(context, C.accent, "ARTWORK") -- the Module's narrow edge
  context.edge:SetPoint("TOPLEFT"); context.edge:SetPoint("BOTTOMLEFT", 0, 1); context.edge:SetWidth(3)

  -- Compact only: the sidebar as a menu.
  context.menu = Style.Button(context, "Modules", 80, 22, function()
    if menu:IsShown() then menu:Close() else openMenu() end
  end)
  context.menu:SetPoint("LEFT", 10, 0)

  context.name = Style.Text(context, "GameFontNormal", C.accent)
  context.state = Style.Text(context, "GameFontHighlightSmall", C.dim)
  context.state:SetJustifyH("LEFT")
  if context.state.SetWordWrap then context.state:SetWordWrap(false) end

  context.action = Style.PrimaryButton(context, "", 96, 22, function(self)
    if self.onClick then self.onClick() end
    refreshContext()
  end)
  context.action:SetPoint("RIGHT", -8, 0)
  context.action:Hide()
  context.move = Style.Button(context, "Move…", 72, 22, function()
    local anchors = context.anchors or {}
    if #anchors == 1 then openEditor(anchors[1].id) return end
    if menu:IsShown() then menu:Close() return end
    local items = {}
    for _, a in ipairs(anchors) do
      local id = a.id
      items[#items + 1] = { text = a.label or tostring(id), accent = tabOf(selected).accent,
        onClick = function() openEditor(id) end }
    end
    menu:Open(context.move, items, 180, true)
  end)
  context.move:Hide()
end

local resizing = false

local function arrange()
  local left = layout.compact and 1 or 1 + NAV_W
  nav:SetShown(not layout.compact)
  context.menu:SetShown(layout.compact)
  context.name:ClearAllPoints()
  if layout.compact then context.name:SetPoint("LEFT", context.menu, "RIGHT", 12, 0)
  else context.name:SetPoint("LEFT", 14, 0) end
  context:ClearAllPoints()
  context:SetPoint("TOPLEFT", left, -TITLE_H)
  context:SetPoint("TOPRIGHT", -1, -TITLE_H)
  body:ClearAllPoints()
  body:SetPoint("TOPLEFT", left, -(TITLE_H + CONTEXT_H))
  body:SetPoint("BOTTOMRIGHT", -1, 1)
  placeNav()
  if menu then menu:Close() end
  if selected == OVERVIEW then ns.Overview.Refresh() else resizePage(tabOf(selected)) end
end

local function applyLayout()
  local sw, sh = screenSize()
  layout = T.Layout(sw, sh, OmnyForeverDB and OmnyForeverDB.hubSize)
  if window.SetScale then window:SetScale(layout.scale) end
  if window.SetResizeBounds and sw > 0 and sh > 0 then
    window:SetResizeBounds(T.COMPACT_W, HEIGHT, math.max(T.COMPACT_W, sw / layout.scale),
      math.max(HEIGHT, sh / layout.scale))
  end
  window:SetSize(layout.width, layout.height)
  arrange()
  restorePosition()
end

local function stopResize()
  if not resizing then return end
  resizing = false
  window:StopMovingOrSizing()
  window:SetUserPlaced(false)
  OmnyForeverDB.hubSize = { width = window:GetWidth(), height = window:GetHeight() }
  savePosition()
  applyLayout()
end

-- Locks (true) or unlocks the Hub: see "Combat lock".
local function setLocked(on)
  if not window or on == locked then return end
  if on then stopResize(); menu:Close() end
  locked = on
  window:SetAlpha(on and LOCK_ALPHA or 1)
  veil:SetShown(on)
  if not on then ungrey() end
  showEdit()
  if on and window:IsShown() then
    -- As if the player left the page and came back: the Module ends what is
    -- under way there (a drag, a name being typed, an open picker).
    tabOf(selected).page:Hide()
    selectTab(selected)
  else
    refreshContext()
    if on then cover() end
  end
end

-- The lockdown itself begins only after PLAYER_REGEN_DISABLED.
local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_DISABLED")
combat:RegisterEvent("PLAYER_REGEN_ENABLED")
combat:SetScript("OnEvent", function(_, event) setLocked(event == "PLAYER_REGEN_DISABLED") end)

local function createGrip()
  window:SetResizable(true)
  if not window.SetResizeBounds and window.SetMinResize then window:SetMinResize(T.COMPACT_W, HEIGHT) end
  local grip = CreateFrame("Button", "OmnyForeverHubResize", window)
  grip:SetPoint("BOTTOMRIGHT", -1, 1)
  grip:SetSize(20, 20)
  grip:SetFrameLevel((window:GetFrameLevel() or 0) + 35)
  Style.Highlight(grip)
  for i = 0, 2 do
    for j = 0, 2 - i do
      local dot = Style.Rect(grip, C.accent)
      dot:SetSize(2, 2)
      dot:SetPoint("BOTTOMRIGHT", -4 - i * 4, 4 + j * 4)
    end
  end
  grip:SetScript("OnMouseDown", function(_, key)
    if key == "RightButton" then
      OmnyForeverDB.hubSize = nil
      applyLayout()
    elseif key == "LeftButton" then
      resizing = true
      window:StartSizing("BOTTOMRIGHT")
    end
  end)
  grip:SetScript("OnMouseUp", stopResize)
  window:SetScript("OnSizeChanged", function(_, w, h)
    if not resizing then return end
    local compact = w < T.FULL_W
    local oldFit = ns.Overview.VisibleRows()
    local reflow = compact ~= layout.compact
    layout.width, layout.height, layout.compact = w, h, compact
    if reflow or oldFit ~= ns.Overview.VisibleRows() then
      arrange()
    else
      placeNav()
      resizePage(tabOf(selected))
    end
  end)
end

local function addTab(tab)
  tab.page = CreateFrame("Frame", nil, body)
  tab.page:SetAllPoints()
  tab.page:Hide()
  tabs[#tabs + 1] = tab
end

local function createWindow()
  window = CreateFrame("Frame", "OmnyForeverHub", UIParent)
  window:SetSize(T.FULL_W, HEIGHT)
  window:SetFrameStrata("HIGH")
  window:SetToplevel(true)
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true) -- no clicks into the world through the Hub
  window:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self:SetUserPlaced(false) -- OmnyForeverDB keeps the position, not the layout cache
    savePosition()
  end)
  window:SetScript("OnHide", function() stopResize(); if menu then menu:Close() end end)
  window:SetScript("OnEvent", function(self)
    if self:IsShown() then applyLayout() end
  end)
  window:RegisterEvent("DISPLAY_SIZE_CHANGED")
  window:RegisterEvent("UI_SCALE_CHANGED")
  window:Hide()
  tinsert(UISpecialFrames, "OmnyForeverHub") -- Escape closes it
  Style.Fill(window, { C.bg[1], C.bg[2], C.bg[3], 1 }) -- opaque: no names of the world behind it show through the pages
  Style.Border(window, C.line, "OVERLAY")

  createTitle()
  createNav()
  createContext()
  body = CreateFrame("Frame", nil, window)
  menu = Style.Menu(window)

  addTab({ key = OVERVIEW, label = "Overview", build = ns.Overview.Build, refresh = ns.Overview.Refresh })
  local groups = T.Groups(Core.Modules())
  for _, g in ipairs(groups) do
    for _, m in ipairs(g.modules) do
      addTab({ key = m.key, label = m.name, accent = m.accent, def = m, group = g.label, build = m.tab,
        refresh = type(m.refresh) == "function" and m.refresh or nil })
    end
  end
  buildNav(groups)
  createGrip()
  createVeil()
  -- The end of combat has been seen to come without PLAYER_REGEN_ENABLED.
  local waited = 0
  veil:SetScript("OnUpdate", function(_, elapsed)
    waited = waited + elapsed
    if waited < LOCK_CHECK then return end
    waited = 0
    if not inCombat() then setLocked(false) end
  end)
  applyLayout()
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

-- Opens the Hub on the page of Module `key`; without one on the page it
-- showed last this session (the Overview at first); an unknown key shows
-- the Overview.
function Core.OpenHub(key)
  if not window then createWindow() end
  setLocked(inCombat())
  showEdit()
  applyLayout()
  window:Show()
  if key == nil then key = selected end
  selectTab(key)
  return tabOf(selected).page
end

-- Shows the Hub on the page it last showed, or hides it.
function Core.ToggleHub()
  if window and window:IsShown() then window:Hide() else Core.OpenHub(selected) end
end

-- Whether the Hub is open (for the layout editor, which hides and restores it).
function Core.IsHubShown()
  return window ~= nil and window:IsShown() and true or false
end
