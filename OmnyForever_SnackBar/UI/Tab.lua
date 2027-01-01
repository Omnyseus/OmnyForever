-- SnackBar: its Module Tab in the Omny Forever Hub. Three sub-tabs.
--
-- Setups (the workspace)
--   Left: what the Bar shows, in one menu (Automatic by the Conditions, always
--   one Setup, that is Pinned, or Everything in my bags, Bag Mode), then the
--   Setups in their order of priority, and Everything in my bags. The
--   highlighted entry is the one the right side shows; the dot is the one the
--   Bar shows now. A double click renames, a drag moves a Setup in the
--   priority, a right-click opens its menu.
--   Right: the Setup: its name with Rename, Duplicate, Delete and what full
--   buffs cost (a click opens the whole table), when it shows (Conditions opens
--   them in its place), and its Snacks as icons, a box for each Bar. A
--   drag moves a Snack, to another Bar too; a click shows its details in a card
--   under it; a right-click opens its menu. The + square at the end of every Bar
--   opens the picker beside it for that Bar and takes what is dropped on it. Below
--   the Bars the Setup's Reagent Bar (UI/ReagentBar.lua).
--   Everything in my bags: the consumables in the bags now, by kind. A click
--   hides an item or a Reagent (off the Bar for good, still listed), another brings it
--   back.
-- Shopping (UI/Shop.lua)
--   Snacks with their Want and the Shopping List; Reagents (UI/Reagents.lua) with
--   the count from which each is low, Auto-buy and Want; side by side on a wide page.
-- Settings (UI/Settings.lua)
--   The settings of the Bar, the same for every Setup, in groups. The Bar is
--   moved with the Hub's Move... (the Core's layout editor), not from here.
--
-- The page is at least 838 x 489 and grows with the Hub: the Hub calls
-- page.OmnyResize(w, h) (set in Tab.Build) and the tab lays itself out anew.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Conditions = ns.Conditions

local Tab = {}
ns.Tab = Tab

local MIN_W, MIN_H = OmnyForever.PAGE_W or 838, OmnyForever.PAGE_H or 489
local PAD = 16
local HEAD_H = 34 -- the sub-tab row
local LEFT_W = 212
local PANE_Y = 74 -- where what is below a Setup's name and rule starts
local SELECTED = { 0.153, 0.2, 0.271, 1 } -- the entry shown on the right
local QUIET = { 0.765, 0.808, 0.855 }
local RED = "|cffe64c4c"
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"

local page
local W, H = MIN_W, MIN_H -- the page as last laid out
local view -- the sub-tab shown: "setups", "shop" or "settings"
local views, viewButtons = {}, {}
local selected -- the index of the Setup the tab edits (nil: the one on the Bar)
local onBags = false -- Everything in my bags is shown in place of a Setup
local mode = "snacks" -- what of the Setup: "snacks", "rules" (Conditions) or "worth"
local adding -- the Bar the picker adds to, while it is open
local picked -- the Snack whose details show

-- Whether the tab is on screen (the Hub open on it).
function Tab.Visible() return page ~= nil and page:IsVisible() end

-- The Setup whose Bars the page shows (0: Everything in my bags), nil on the other pages.
function Tab.BarsOpen()
  if not Tab.Visible() or view ~= "setups" then return nil end
  return onBags and 0 or Tab.Selected()
end

-- The index of the Setup the tab edits.
function Tab.Selected()
  local count = #ns.App.Setups()
  if selected and selected > count then selected = count end
  return selected or ns.App.active
end

local function setups() return ns.App.Setups() end

-- What is open besides the picker and the card: Tab.setting, the Bar whose
-- own settings show, the same of the Reagent Bar (UI/ReagentBar.lua), and the form of a new Setup (both UI/Popups.lua).
function Tab.Dismiss()
  Tab.setting, Tab.reagentAdding = nil, nil
  if Tab.CloseNew then Tab.CloseNew() end
end

-- Shows Setup i (nil: the one on the Bar) and its Snacks.
local function select(i)
  Tab.Dismiss()
  selected, onBags = i, false
  mode, adding, picked = "snacks", nil, nil
  Tab.Refresh()
end
Tab.Select = select

local function setMode(to)
  Tab.Dismiss()
  mode, adding = to, nil
  Tab.Refresh()
end

local function clamp(v, low, high) return math.max(low, math.min(high, v)) end

local function tooltip(owner, line, note)
  owner:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine(type(line) == "function" and line() or line, 1, 1, 1)
    if note then GameTooltip:AddLine(type(note) == "function" and note() or note, 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
  end)
  owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

Tab.Tip = tooltip

local function heading(parent, text, x, y)
  local h = Style.Text(parent, "GameFontDisableSmall", C.accent)
  h:SetPoint("TOPLEFT", x, -y)
  h:SetText(text)
  return h
end

local function paragraph(parent, template, color)
  local t = Style.Text(parent, template or "GameFontDisableSmall", color or C.faint)
  t:SetJustifyH("LEFT")
  t:SetJustifyV("TOP")
  t:SetSpacing(2)
  return t
end

-- Marks a button as the picked one of its group: accent label and underline.
local function setChosen(b, on)
  if not b.mark then
    b.mark = Style.Rect(b, C.accent, "OVERLAY")
    b.mark:SetPoint("BOTTOMLEFT", 1, 1)
    b.mark:SetPoint("BOTTOMRIGHT", -1, 1)
    b.mark:SetHeight(2)
  end
  b.mark:SetShown(on)
  local color = on and C.accent or C.dim
  b.label:SetTextColor(color[1], color[2], color[3])
end

-- The item's own tooltip with `extra` in the accent below, and `note` above that.
local function itemTooltip(owner, anchor, itemID, extra, note)
  GameTooltip:SetOwner(owner, anchor)
  if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, itemID)) then
    GameTooltip:AddLine(ns.App.Item(itemID).name or ("item " .. itemID), 1, 1, 1)
  end
  if note then GameTooltip:AddLine(note, 0.7, 0.7, 0.7, true) end
  if extra then GameTooltip:AddLine(extra, C.accent[1], C.accent[2], C.accent[3]) end
  GameTooltip:Show()
end

-- Dragging a Snack or a Setup to another place ---------------------------------------------

-- What can be dragged: "items" (the Snacks of the Setup, by item ID) and
-- "setups" (by name; not the Default). Each: key(row) (what the row shows, nil
-- when it cannot move), aim() (the place under the mouse, nil outside, and
-- draws where it would go) and move(key, place).
local lists = {}
local renameBox -- the box a Setup is renamed in (made with the detail)
local drag -- while something is dragged: { list, key, place }
local hold -- while the mouse is down on a row, not yet moved: { list, row, key, wait }
local dragDriver, dropLine, heldFrame
local HOLD_FOR = 0.2 -- seconds until a held row looks picked up; a click is shorter
local paintPlus -- defined with the Snacks: the + squares light up during a drag

-- Whether what shows `key` in list `name` is being dragged.
local function dragged(name, key)
  return drag ~= nil and drag.list == lists[name] and drag.key == key
end

local function stopHold()
  if not hold then return end
  hold = nil
  ns.Game.MoveCursor(false)
  heldFrame:Hide()
  if not drag then dragDriver:Hide() end
end

local function stopDrag()
  stopHold()
  if not drag then return end
  drag = nil
  ns.Game.MoveCursor(false)
  dropLine:Hide()
  dragDriver:Hide()
  paintPlus()
end

-- The client only calls it a drag once the mouse moves; the frame says before
-- that the row is in hand.
local function onHold(elapsed)
  if hold.list.key(hold.row) ~= hold.key then return stopHold() end -- the row shows something else now
  if hold.wait <= 0 then return ns.Game.MoveCursor(true) end
  hold.wait = hold.wait - elapsed
  if hold.wait > 0 then return end
  heldFrame:ClearAllPoints()
  heldFrame:SetAllPoints(hold.row)
  heldFrame:Show()
  ns.Game.MoveCursor(true)
end

-- The mouse as seen from the top left of `frame` (right, down), nil before it is on screen.
local function mouseIn(frame)
  local left, top = frame:GetLeft(), frame:GetTop()
  if not (left and top) then return end
  local x, y = GetCursorPosition()
  local scale = frame:GetEffectiveScale()
  return x / scale - left, top - y / scale
end

local function showDropLine(anchor, x, y, w, h)
  dropLine:ClearAllPoints()
  dropLine:SetPoint("TOPLEFT", anchor, "TOPLEFT", x, -y)
  dropLine:SetSize(w, h)
  dropLine:Show()
end

local function onDrag()
  ns.Game.MoveCursor(true)
  dropLine:Hide()
  drag.place = drag.list.aim()
  paintPlus()
end

local function startHold(list, row, button)
  if button ~= "LeftButton" then return end
  local key = list.key(row)
  if key == nil then return end
  hold = { list = list, row = row, key = key, wait = HOLD_FOR }
  dragDriver:Show()
end

local function startDrag(list, row)
  stopHold()
  local key = list.key(row)
  if key == nil then return end
  drag = { list = list, key = key }
  Tab.Dismiss()
  adding, picked = nil, nil -- nothing lies over the places it can go to
  GameTooltip:Hide()
  dragDriver:Show()
  Tab.Refresh()
end

local function drop()
  if not drag then return end
  local list, key, place = drag.list, drag.key, drag.place
  stopDrag()
  if not (place and list.move(key, place)) then Tab.Refresh() end
end

-- Makes `row` one that can be dragged within list `name`; onUp(row, button)
-- is what else letting go of a mouse button on it does.
local function draggable(row, name, onUp)
  row:SetScript("OnMouseDown", function(self, button) startHold(lists[name], self, button) end)
  row:SetScript("OnMouseUp", function(self, button)
    stopHold()
    if onUp then onUp(self, button) end
  end)
  row:RegisterForDrag("LeftButton")
  row:SetScript("OnDragStart", function(self) startDrag(lists[name], self) end)
  row:SetScript("OnDragStop", drop)
end

local function createDrag()
  local host = views.setups
  dragDriver = CreateFrame("Frame", nil, host)
  dragDriver:Hide()
  dragDriver:SetScript("OnUpdate", function(_, elapsed)
    if drag then onDrag() elseif hold then onHold(elapsed) end
  end)
  host:SetScript("OnHide", stopDrag) -- another sub-tab, or the Hub closed
  dropLine = CreateFrame("Frame", nil, host)
  dropLine:SetFrameLevel((host:GetFrameLevel() or 0) + 15) -- above the rows
  Style.Fill(dropLine, C.accent)
  dropLine:Hide()
  heldFrame = CreateFrame("Frame", nil, host)
  heldFrame:SetFrameLevel((host:GetFrameLevel() or 0) + 15)
  Style.Border(heldFrame, C.accent, "OVERLAY")
  heldFrame:Hide()
  Tab.dropLine, Tab.heldFrame, Tab.dragDriver = dropLine, heldFrame, dragDriver -- for tests/smoke.lua
end

-- The index of the Setup named `name` (names are unique per character).
local function setupIndex(name)
  for k, s in ipairs(setups()) do if s.name == name then return k end end
end

-- Puts the Setup named `name` where `gap` Setups stand above it; the tab goes
-- on editing the Setup it edited.
local function moveSetup(name, gap)
  local edited = setups()[Tab.Selected()]
  local from = setupIndex(name)
  if not (from and ns.App.MoveSetupTo(from, gap)) then return false end
  if selected and edited then selected = setupIndex(edited.name) end
  Tab.Refresh()
  return true
end

-- What the Bar shows: Automatic (nil), one Setup always (its name), or everything in the bags.
local function showOnBar(name)
  if ns.App.BagMode() then ns.App.SetSetting("bags", false) end
  onBags = false
  ns.App.Pin(name)
  Tab.Refresh()
end

local function showBagsOnBar()
  Tab.Dismiss()
  onBags, adding = true, nil
  ns.App.SetSetting("bags", true)
  Tab.Refresh()
end

local startRename -- defined with the list of Setups

local function duplicate(name)
  local k = setupIndex(name)
  local new = k and ns.App.NewSetup(k)
  if new then select(new) end
end

-- The menu of a Setup (right-click). It goes by the name: the list may have
-- changed by the time an entry is clicked.
local function setupMenu(owner, name)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  renameBox:ClearFocus() -- a rename still open is taken first
  local i = setupIndex(name)
  local s = i and setups()[i]
  if not s then return end
  local movable = #setups() - 1
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(name)
    if ns.App.Pinned() == name then root:CreateButton("Automatic again", function() showOnBar(nil) end)
    else root:CreateButton("Always show it", function() if setupIndex(name) then showOnBar(name) end end) end
    root:CreateButton("Rename", function()
      local k = setupIndex(name)
      if not k then return end
      select(k)
      startRename()
    end)
    if #setups() < ns.Snacks.MAX_SETUPS then root:CreateButton("Duplicate", function() duplicate(name) end) end
    if not s.default then
      if i > 1 then root:CreateButton("Move to top", function() moveSetup(name, 0) end) end
      if i < movable then root:CreateButton("Move to bottom", function() moveSetup(name, movable) end) end
      root:CreateButton("Delete", function() Tab.AskDelete(setupIndex(name)) end) -- asks first
    end
  end)
end

-- Several Bars: a menu entry to move the Snack of the Setup index() to another.
function Tab.BarMenu(root, itemID, index)
  if ns.App.Bars(Tab.Selected()) < 2 then return end
  local on = root:CreateButton("Move to Bar")
  for n = 1, ns.App.Bars(Tab.Selected()) do
    local function isOn() return index() ~= nil and ns.App.BarOf(itemID, index()) == n end
    local function set() if index() then ns.App.SetBarOf(itemID, n, index()) end end
    local text = ns.App.BarName(n, Tab.Selected()) .. (not isOn() and ns.App.BarFull(n, Tab.Selected()) and " (full)" or "")
    if on.CreateRadio then on:CreateRadio(text, isOn, set)
    else on:CreateButton(text .. (isOn() and " (now)" or ""), set) end
  end
end

-- "<text>" with the other Setups below it in a menu; copy(k) for the one chosen, or
-- below it what more(node, k) adds.
function Tab.CopyMenu(root, text, copy, more)
  if #setups() < 2 then return end
  local to = root:CreateButton(text)
  for k, s in ipairs(setups()) do
    if k ~= Tab.Selected() then
      local function index() return setupIndex(s.name) end
      local node = to:CreateButton(s.name, not (more and more(k)) and function() if index() then copy(index()) end end or nil)
      if more and more(k) then more(k, node, index) end
    end
  end
end

-- The menu of Bar n of the Setup being edited.
function Tab.BarRowMenu(owner, n)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local edited, bars = setups()[Tab.Selected()].name, ns.App.Bars(Tab.Selected())
  -- The Bar the menu was opened for, while it is still there.
  local function from()
    local i = setupIndex(edited)
    return i and ns.App.Bars(i) == bars and i or nil
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(ns.App.BarName(n, Tab.Selected()))
    root:CreateButton("Rename", function() if from() == Tab.Selected() then Tab.StartBarName(n) end end)
    root:CreateButton("Settings", function() if from() == Tab.Selected() and not Tab.SettingOpen(n) then Tab.ToggleSetting(n) end end)
    Tab.CopyMenu(root, "Copy Bar to", function(to) if from() then ns.App.CopyBar(n, from(), to) end end, function(k, node, index)
      if not node then return ns.App.CopyReplaces(k) end
      for into = 1, ns.App.Bars(k) do -- four Bars with Snacks: one has to go
        node:CreateButton("In place of " .. ns.App.BarName(into, k), function()
          if from() and index() then ns.App.CopyBar(n, from(), index(), into) end
        end)
      end
    end)
    if bars > 1 then root:CreateButton("Remove", function() if from() == Tab.Selected() then Tab.AskRemoveBar(n) end end) end
  end)
end

-- The menu of a Snack of the Setup being edited (More... in its details).
function Tab.SnackMenu(owner, itemID, details)
  if not (itemID and MenuUtil and MenuUtil.CreateContextMenu) then return end
  local edited = setups()[Tab.Selected()]
  local list = ns.App.List(Tab.Selected())
  local at
  for k, id in ipairs(list) do if id == itemID then at = k end end
  if not (edited and at) then return end
  -- The Setup the menu was opened for, while it is still there.
  local function index() return setupIndex(edited.name) end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(ns.App.Item(itemID).name or ("item " .. itemID))
    if details then root:CreateButton("Details", details) end
    Tab.BarMenu(root, itemID, index)
    if at > 1 then
      root:CreateButton("Move to top", function() if index() then ns.App.MoveTo(itemID, 0, index()) end end)
    end
    if at < #list then
      root:CreateButton("Move to bottom", function() if index() then ns.App.MoveTo(itemID, #list, index()) end end)
    end
    local others
    for _, s in ipairs(setups()) do
      if s.name ~= edited.name then
        others = others or root:CreateButton("Copy to")
        others:CreateButton(s.name, function()
          local k = setupIndex(s.name)
          if k then ns.App.Add(itemID, k) end
        end)
      end
    end
    if ns.App.CanForget(itemID) then
      root:CreateButton("Forget its Buff", function() ns.App.Forget(itemID) end)
    end
    root:CreateButton("Remove", function() if index() then ns.App.Remove(itemID, index()) end end)
  end)
end

-- The menu of an item of Everything in my bags.
function Tab.BagMenu(owner, itemID)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local hidden = ns.App.IsCrossedOut(itemID)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(ns.App.Item(itemID).name or ("item " .. itemID))
    root:CreateButton(hidden and "Show" or "Hide", function()
      if ns.App.IsCrossedOut(itemID) == hidden then ns.App.ToggleCrossedOut(itemID) end
    end)
    local to = root:CreateButton("Copy to")
    for _, s in ipairs(setups()) do
      to:CreateButton(s.name, function()
        local k = setupIndex(s.name)
        if k then ns.App.Add(itemID, k) end
      end)
    end
  end)
end

-- Setups: the list on the left -------------------------------------------------------------

local leftCol, detail, bagsPane
local barButton, barMenu, newButton, bagsRow
local setupRows = {}
local lastRowClick = {} -- { index, at }: for the double click that renames
local ROWS_Y, ROW_H = 80, 28 -- where the Setups start in the left column, and how high each is

function startRename()
  if mode ~= "snacks" or onBags then
    onBags = false
    setMode("snacks")
  end
  renameBox:SetText(setups()[Tab.Selected()].name)
  renameBox:Show()
  renameBox:SetFocus()
end

-- The menu of what the Bar shows.
local function openBarMenu()
  if barMenu:IsShown() then return barMenu:Close() end
  local bags, pinned = ns.App.BagMode(), ns.App.Pinned()
  local items = { { text = "Automatic, by Conditions", active = not bags and not pinned, onClick = function() showOnBar(nil) end } }
  for _, s in ipairs(setups()) do
    items[#items + 1] = { text = "Always " .. s.name, active = not bags and pinned == s.name, onClick = function() showOnBar(s.name) end }
  end
  items[#items + 1] = { text = "Everything in my bags", active = bags, onClick = showBagsOnBar }
  barMenu:Open(barButton, items, LEFT_W + 20)
end

-- When a Setup shows, in a few words.
local function ruleOf(s)
  if s.default then return "when no other Setup does" end
  return Conditions.Summary(s.conditions)
end

-- One entry of the left column.
local function createEntry()
  local row = CreateFrame("Button", nil, leftCol)
  row:SetSize(LEFT_W - 17, ROW_H - 2)
  row.sel = Style.Fill(row, SELECTED)
  row.bar = Style.Rect(row, C.accent, "OVERLAY") -- the edge of the entry shown
  row.bar:SetPoint("TOPLEFT")
  row.bar:SetPoint("BOTTOMLEFT")
  row.bar:SetWidth(3)
  Style.Highlight(row, 0.08)
  row.title = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.title:SetPoint("LEFT", 12, 0)
  row.title:SetPoint("RIGHT", -22, 0)
  row.title:SetJustifyH("LEFT")
  row.title:SetWordWrap(false)
  row.dot = Style.Rect(row, C.accent, "OVERLAY") -- on the Bar now
  row.dot:SetSize(6, 6)
  row.dot:SetPoint("RIGHT", -8, 0)
  row.never = Style.Text(row, "GameFontHighlightSmall", C.empty)
  row.never:SetPoint("RIGHT", -8, 0)
  row.never:SetText("!")
  row.never:Hide()
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function row.Paint(self, shown, onBar)
    self.sel:SetShown(shown)
    self.bar:SetShown(shown)
    self.dot:SetShown(onBar)
    local color = shown and C.text or QUIET
    self.title:SetTextColor(color[1], color[2], color[3])
  end
  return row
end

local function createSetupRow(i)
  local row = createEntry()
  row.setupIndex = i
  row:SetPoint("TOPLEFT", 8, -(ROWS_Y + (i - 1) * ROW_H))
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, button)
    if button == "RightButton" then return setupMenu(self, self.setupName) end
    local now = GetTime()
    if not onBags and Tab.Selected() == i and lastRowClick.index == i and now - lastRowClick.at < 0.4 then
      lastRowClick.index = nil
      startRename()
      return
    end
    lastRowClick.index, lastRowClick.at = i, now
    select(i)
  end)
  row:SetScript("OnEnter", function(self)
    local s = setups()[i]
    if not s or drag then return end
    local rule = ruleOf(s)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(s.name, 1, 1, 1)
    GameTooltip:AddLine(s.default and "Shows when no other Setup does." or rule and ("Shows when: " .. rule)
      or (RED .. "Never shows by itself: it has no Conditions.|r"), 0.7, 0.7, 0.7, true)
    if self.dot:IsShown() then GameTooltip:AddLine("On the Bar now.", C.accent[1], C.accent[2], C.accent[3]) end
    GameTooltip:AddLine("Double-click: rename. " .. (s.default and "" or "Drag: change its place, the first that fits shows. ") .. "Right-click: menu.",
      0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  draggable(row, "setups")
  setupRows[i] = row
end

local function createLeft()
  leftCol = CreateFrame("Frame", nil, views.setups)
  leftCol:SetPoint("TOPLEFT")
  leftCol:SetPoint("BOTTOMLEFT")
  leftCol:SetWidth(LEFT_W)
  Style.Fill(leftCol, C.bg)
  local edge = Style.Rect(leftCol, C.line, "BORDER")
  edge:SetPoint("TOPRIGHT")
  edge:SetPoint("BOTTOMRIGHT")
  edge:SetWidth(1)

  local function label(text, y)
    local l = Style.Text(leftCol, "GameFontHighlightSmall", C.dim)
    l:SetPoint("TOPLEFT", 11, -y)
    l:SetText(text)
  end
  label("The Bar shows", 12)
  barButton = Style.Button(leftCol, "", LEFT_W - 21, 24, openBarMenu)
  barButton:SetPoint("TOPLEFT", 10, -28)
  barButton.label:ClearAllPoints()
  barButton.label:SetPoint("LEFT", 8, 0)
  barButton.label:SetPoint("RIGHT", -20, 0)
  barButton.label:SetJustifyH("LEFT")
  barButton.label:SetWordWrap(false)
  local arrow = Style.Text(barButton, "GameFontHighlightSmall", C.accent)
  arrow:SetPoint("RIGHT", -8, 0)
  arrow:SetText("v")
  tooltip(barButton, "What the Bar shows", "Automatic: the first Setup below whose Conditions all hold, else the Default. Always: that Setup,"
    .. " whatever its Conditions say. Everything in my bags: every consumable you carry; your Setups are kept and rest meanwhile.")
  Tab.barButton = barButton -- for tests/smoke.lua

  label("Setups", 63)
  for i = 1, ns.Snacks.MAX_SETUPS do createSetupRow(i) end
  lists.setups = {
    key = function(row) if row.setupName and not row.isDefault then return row.setupName end end,
    -- Beside the list, or more than a row above or below it, there is no place.
    aim = function()
      local first, count = setupRows[1], #setups() - 1 -- the Default stays last
      local x, y = mouseIn(first)
      if not x or x < 0 or x > first:GetWidth() or y < -ROW_H or y > (count + 1) * ROW_H then return nil end
      local gap = clamp(math.floor(y / ROW_H + 0.5), 0, count)
      showDropLine(first, 0, gap * ROW_H - 1, first:GetWidth(), 2)
      return gap
    end,
    move = moveSetup,
  }

  bagsRow = createEntry()
  bagsRow.title:SetText("Everything in my bags")
  bagsRow:SetScript("OnClick", function()
    Tab.Dismiss()
    onBags, adding = true, nil
    Tab.Refresh()
  end)
  tooltip(bagsRow, "Everything in my bags", "What the Bar shows when you choose this under The Bar shows. Here you say what it leaves out.")
  newButton = Style.Button(leftCol, "+ New Setup", LEFT_W - 21, 22, function(self)
    Tab.OpenNew(LEFT_W + 8, self.top - 60, H - HEAD_H)
  end)
  tooltip(newButton, "New Setup", "Choose its name, the Snacks it starts with (a copy, none or a ready list for a class) and the Setup whose Bars it copies.")
end

local function showLeft()
  local list, edit, active, pinned = setups(), Tab.Selected(), ns.App.active, ns.App.Pinned()
  local resting = ns.App.BagMode()
  for i, row in ipairs(setupRows) do
    local s = list[i]
    row:SetShown(s ~= nil)
    if s then
      row.setupName, row.isDefault = s.name, s.default
      row.title:SetText(s.name)
      row:Paint(i == edit and not onBags, i == active and not resting)
      row.never:SetShown(not ruleOf(s) and not row.dot:IsShown())
      row:SetAlpha(dragged("setups", s.name) and 0.25 or resting and 0.6 or 1)
    end
  end
  local y = ROWS_Y + #list * ROW_H + 8
  bagsRow:ClearAllPoints()
  bagsRow:SetPoint("TOPLEFT", 8, -y)
  bagsRow:Paint(onBags, resting)
  newButton:ClearAllPoints()
  newButton:SetPoint("TOPLEFT", 10, -(y + ROW_H + 8))
  newButton.top = y + ROW_H + 8
  newButton:SetShown(#list < ns.Snacks.MAX_SETUPS)
  local now = list[active] and list[active].name or "?"
  barButton.label:SetText(resting and "Everything in my bags" or pinned and ("Always " .. pinned) or ("Automatic: " .. now))
end

-- Setups: the Setup shown on the right --------------------------------------------------------

local setupName, setupRule
local headButtons = {} -- rename, duplicate, delete, worth, change, done
local snacksPane, rulesPane, worthPane

-- Money with its g / s / c in coin colours, as on the Shopping page.
local function money(copper) return Style.Coins(ns.Shopping.Money(copper)) end

-- Copper as text; from 1g on without the copper, to read at a glance.
local function coarse(copper)
  return money(copper >= 10000 and math.floor(copper / 100 + 0.5) * 100 or copper)
end

-- "12g 40s": what has a price added up (each Snack's row says which has
-- none); "no price" when nothing has one.
local function worthMoney(sum, exact)
  if sum.count == 0 then return "nothing" end
  if sum.unpriced == sum.count then return "no price" end
  return exact and money(sum.cost) or coarse(sum.cost)
end

local function createDetail()
  detail = CreateFrame("Frame", nil, views.setups)
  detail:SetPoint("TOPLEFT", LEFT_W, 0)
  detail:SetPoint("BOTTOMRIGHT")
  setupName = Style.Text(detail, "GameFontNormalLarge", C.text)
  setupName:SetPoint("TOPLEFT", PAD, -13)
  setupName:SetJustifyH("LEFT")
  setupName:SetWordWrap(false)

  renameBox = CreateFrame("EditBox", nil, detail)
  renameBox:SetSize(230, 22)
  renameBox:SetPoint("TOPLEFT", PAD - 6, -11)
  renameBox:SetFrameLevel(detail:GetFrameLevel() + 5)
  Style.Fill(renameBox, C.bg)
  Style.Border(renameBox, C.accent)
  renameBox:SetFontObject("GameFontHighlight")
  renameBox:SetTextInsets(6, 6, 0, 0)
  renameBox:SetAutoFocus(false)
  renameBox:SetMaxLetters(ns.Snacks.NAME_MAX)
  renameBox:Hide()
  -- Enter or a click elsewhere keeps the name typed, Escape the old one;
  -- either way the box closes (it would else stay open without focus).
  local cancel = false
  renameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  renameBox:SetScript("OnEscapePressed", function(self)
    cancel = true
    self:ClearFocus()
  end)
  renameBox:SetScript("OnEditFocusLost", function(self)
    if not self:IsShown() then return end
    if not cancel then ns.App.RenameSetup(Tab.Selected(), self:GetText()) end
    cancel = false
    self:Hide()
    Tab.Refresh()
  end)

  local function button(key, label, w, onClick, line, noteText)
    local b = Style.Button(detail, label, w, 20, onClick)
    b.w = w
    if line then tooltip(b, line, noteText) end
    headButtons[key] = b
    return b
  end
  button("rename", "Rename", 58, function() startRename() end, "Rename this Setup", "Or double-click it in the list.")
  button("duplicate", "Duplicate", 66, function() duplicate(setups()[Tab.Selected()].name) end, "Duplicate this Setup",
    "A new Setup with the same Snacks. Give it Conditions of its own.")
  button("delete", "Delete", 52, function() Tab.AskDelete(Tab.Selected()) end, "Delete this Setup",
    "Asks first. The Default Setup cannot be deleted.")
  headButtons.delete.label:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
  button("change", "Conditions", 76, function() setMode("rules") end, "When this Setup shows",
    "Instance type, group, resting, equipment set, place."):SetPoint("TOPRIGHT", -PAD, -40)
  button("done", "Done", 60, function() setMode("snacks") end):SetPoint("TOPRIGHT", -PAD, -12)

  -- What full buffs cost, or a wipe: a right-click changes which (for the account),
  -- a click opens the whole table, pointing at it shows it at once.
  local worth = button("worth", "", 70, nil)
  worth:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  worth:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      ns.App.SetSetting("worthShows", ns.App.Settings().worthShows == "wipe" and "full" or "wipe")
      if self:IsMouseOver() then Tab.WorthTip(self) end -- the refresh took the table away
      return
    end
    setMode("worth")
  end)
  worth:SetScript("OnEnter", function(self) Tab.WorthTip(self) end)
  worth:SetScript("OnLeave", function() Tab.WorthTip(nil) end)

  setupRule = Style.Text(detail, "GameFontHighlightSmall", C.dim)
  setupRule:SetPoint("TOPLEFT", PAD, -44)
  setupRule:SetJustifyH("LEFT")
  setupRule:SetWordWrap(false)
  local rule = Style.Rect(detail, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", PAD, -(PANE_Y - 9))
  rule:SetPoint("TOPRIGHT", -PAD, -(PANE_Y - 9))
  rule:SetHeight(1)

  snacksPane = CreateFrame("Frame", nil, detail)
  rulesPane = CreateFrame("Frame", nil, detail)
  worthPane = CreateFrame("Frame", nil, detail)
  snacksPane:SetPoint("TOPLEFT", PAD, -PANE_Y)
  Tab.rulesEdge = Style.Rect(rulesPane, C.line, "BORDER") -- between the Bars and the Conditions beside them
  Tab.rulesEdge:SetPoint("TOPLEFT", -Tab.BESIDE_GAP / 2, 0)
  Tab.rulesEdge:SetPoint("BOTTOMLEFT", -Tab.BESIDE_GAP / 2, 0)
  Tab.rulesEdge:SetWidth(1)
  worthPane:SetPoint("TOPLEFT", PAD, -(PANE_Y - 16)) -- its lines leave room for a title
end

-- The name and the line below it end before the buttons.
function Tab.FitHead()
  local width = W - LEFT_W - PAD
  setupName:SetWidth(math.max(60, width - (headButtons.taken or 0) - 4))
  setupRule:SetWidth(width - PAD - (headButtons.change:IsShown() and 84 or 0))
end

local function showSetup()
  local i = Tab.Selected()
  local s = setups()[i]
  if (s.default or Tab.beside) and mode == "rules" then mode = "snacks" end
  local home = mode == "snacks"
  setupName:SetText(mode == "rules" and ("When " .. s.name .. " shows") or mode == "worth" and ("What " .. s.name .. " is worth") or s.name)

  local rule = ruleOf(s)
  local text
  if mode == "rules" then text = "Every row that is not on Ignore must hold. Of several Setups that fit, the one higher in the list shows."
  elseif mode == "worth" then text = "Right-click the sum on the Setup to name " .. (ns.App.Settings().worthShows == "wipe" and "full buffs" or "a wipe") .. " there instead."
  else
    text = s.default and "Shows when no other Setup does." or rule and ("Shows when: " .. rule) or (RED .. "Never shows by itself: it has no Conditions yet.|r")
    if ns.App.BagMode() then text = "|cff2ec4b6Resting|r, as the Bar shows everything in your bags. " .. text
    elseif ns.App.Pinned() == s.name then
      text = "|cff2ec4b6Always on the Bar|r, whatever its Conditions say." .. (rule and not s.default and (" Else when: " .. rule) or "")
    end
  end
  setupRule:SetText(text)

  -- The sum on the button: "Full buffs 2g 39s".
  local worth = ns.App.Worth(i)
  local wipe = ns.App.Settings().worthShows == "wipe"
  local sum = wipe and worth.wipe or worth.full
  local cost = sum.count > 0 and sum.unpriced < sum.count and ("  |cffffffff" .. coarse(sum.cost):gsub("|r", "|r|cffffffff") .. "|r") or ""
  local b = headButtons.worth
  b.label:SetText((wipe and "Per wipe" or "Full buffs") .. cost)
  b.w = math.max(70, math.floor((b.label:GetStringWidth() or 60) + 0.5) + 20)
  b:SetWidth(b.w)
  headButtons.worth:SetShown(home)
  headButtons.rename:SetShown(home)
  headButtons.duplicate:SetShown(home and #setups() < ns.Snacks.MAX_SETUPS)
  headButtons.delete:SetShown(home and not s.default)
  headButtons.change:SetShown(home and not s.default and not Tab.beside)
  headButtons.done:SetShown(not home)
  -- From the right edge, those shown.
  local x = home and PAD or PAD + 68
  for _, key in ipairs({ "delete", "duplicate", "rename", "worth" }) do
    local button = headButtons[key]
    if button:IsShown() then
      button:ClearAllPoints()
      button:SetPoint("TOPRIGHT", -x, -12)
      x = x + button.w + 4
    end
  end
  headButtons.taken = x
  Tab.FitHead()
  snacksPane:SetShown(home)
  rulesPane:SetShown(mode == "rules" or home and Tab.beside and not s.default)
  worthPane:SetShown(mode == "worth")
end

-- The Snacks of the Setup, a row of icons for each Bar --------------------------------------

local TILE, GAP, LINE = 40, 6, 12 -- an icon, the room between two, icons in a line (as on the Bar)
local STEP = TILE + GAP
-- The box of a Bar: from the pane's left edge out, its icons from its own left
-- and top edge, the room to the next box; `head` is the line above the first.
local BOX = { x = -8, icons = 40, top = 5, gap = 6, head = 20 }
Tab.BOX, Tab.TILE, Tab.TILE_GAP = BOX, TILE, GAP -- for UI/ReagentBar.lua
-- The icons of the Bars as shown now: smaller when the page is too low for all boxes.
BOX.size, BOX.step, BOX.least = TILE, STEP, 36 -- least: what a box needs for its name and its two buttons
local CARD_W, CARD_H = 300, 98 -- the card with the details of a Snack
local tiles, barRows = {}, {}
local sortKind, sortName, addBar, info
local showPicker -- defined with the picker
local paneW, paneH = 594, 370
-- The boxes of the Bars end after a line of icons and the + square. On a page with room
-- for it the Conditions show beside them (Tab.beside), else in their place.
Tab.SNACKS_W, Tab.BESIDE_GAP, Tab.BESIDE_MIN = 594, 32, 440

-- The Snacks of the Setup shown by the Bar they sit on.
local function byBar()
  local i, by = Tab.Selected(), {}
  local barOf = ns.App.BarMap(i)
  for n = 1, ns.App.Bars(i) do by[n] = {} end
  local list = ns.App.List(i)
  for _, id in ipairs(list) do
    local ids = by[barOf(id)] or by[1]
    ids[#ids + 1] = id
  end
  return by, list
end

-- Puts the Snack at a place { bar, gap }: `gap` Snacks of that Bar stand before it.
local function moveSnack(id, place)
  local i = Tab.Selected()
  if place.new then -- let go of on the empty Bar at the end
    local n = ns.App.AddBar(Tab.Selected())
    return n ~= nil and ns.App.SetBarOf(id, n, i)
  end
  local by, list = byBar()
  local ids = by[place.bar]
  if not ids then return false end
  if ns.App.BarOf(id, i) ~= place.bar and ns.App.BarFull(place.bar, i) then return ns.App.SetBarOf(id, place.bar, i) end -- says that it is full
  local before = place.gap > 0 and ids[place.gap] or nil
  local at -- how many of the whole Setup stand before it
  for k, other in ipairs(list) do
    if before and other == before then at = k elseif not before and other == ids[1] then at = k - 1 end
  end
  local moved = at ~= nil and ns.App.MoveTo(id, at, i)
  return ns.App.SetBarOf(id, place.bar, i) or moved
end

-- Where the k-th place of a Bar is in its box: right, down.
local function placeOf(k)
  local line = math.floor((k - 1) / LINE)
  return BOX.icons + (k - 1 - line * LINE) * BOX.step, BOX.top + line * BOX.step
end

-- The place under the mouse.
local function aimSnack()
  for n, row in ipairs(barRows) do
    if row:IsShown() then
      local x, y = mouseIn(row)
      if x and x > 0 and x < row:GetWidth() and y > 0 and y < row:GetHeight() + BOX.gap / 2 then
        local count = row.count
        local line = clamp(math.floor((y - BOX.top) / BOX.step), 0, math.floor(count / LINE))
        local col = clamp(math.floor((x - BOX.icons) / BOX.step + 0.5), 0, math.min(LINE, count - line * LINE))
        local gap = line * LINE + col
        if gap < count then showDropLine(row, BOX.icons + col * BOX.step - (BOX.step - BOX.size) / 2 - 1, BOX.top + line * BOX.step, 2, BOX.size) end
        return { bar = n, gap = gap, last = gap == count }
      end
    end
  end
  if addBar:IsShown() then
    local x, y = mouseIn(addBar)
    if x and x > 0 and x < addBar:GetWidth() and y > 0 and y < addBar:GetHeight() then return { new = true } end
  end
end

-- The + squares and the empty Bar at the end: lit while a Snack is dragged,
-- most where it would go.
paintPlus = function()
  local dragging = drag ~= nil and drag.list == lists.items
  local place = dragging and drag.place
  for n, row in ipairs(barRows) do
    local aimed = place and place.bar == n and place.last or not dragging and adding == n
    local c = (aimed or dragging) and C.accent or C.track
    row.plus.setBorder(c[1], c[2], c[3], 1)
    row.plus.fill:SetAlpha(aimed and 0.4 or dragging and 0.15 or 0)
  end
  local c = dragging and C.accent or C.popupLine
  for _, dash in ipairs(addBar.dashes) do dash:SetVertexColor(c[1], c[2], c[3], 1) end
  addBar.fill:SetAlpha(place and place.new and 0.4 or 0)
end

-- Closes the picker and the card, when one is open: a click beside them.
function Tab.ClosePopups()
  if Tab.barNameBox then Tab.barNameBox:ClearFocus() end -- a name being typed counts
  if Tab.CloseNew then Tab.CloseNew() end
  if not (adding or picked or Tab.setting or Tab.reagentAdding) then return end
  Tab.Dismiss()
  adding, picked = nil, nil
  Tab.Refresh()
end

-- Opens the picker for Bar n, or closes it there.
local function toggleAdd(n)
  if ns.Game.CursorItem() then return ns.App.Drop(n) end -- let go of with a click
  Tab.Dismiss()
  adding = adding ~= n and n or nil
  picked = nil
  Tab.Refresh()
end

-- The rows of the Bars take the mouse (a drop onto one counts), so what lies
-- on them needs a higher level: at the same one the client may give the row
-- the clicks.
function Tab.Above(frame)
  frame:SetFrameLevel((snacksPane:GetFrameLevel() or 0) + 4)
  return frame
end

-- A popup on the page: above all the Bars hold.
function Tab.Popup(frame)
  frame:SetFrameLevel((snacksPane:GetFrameLevel() or 0) + 20)
  Style.Fill(frame, C.panel)
  Style.Border(frame, C.popupLine, "OVERLAY")
  frame:EnableMouse(true)
  frame:Hide()
  return frame
end

-- A small button above the rows.
function Tab.Small(parent, label, w, onClick, line, note)
  local b = Tab.Above(Style.Button(parent, label, w, 16, onClick))
  b.label:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
  tooltip(b, line, note)
  return b
end

-- The empty Bar below the others: a dashed outline, what a click does in words
-- where the others have their name, and a grey + square. Dragged onto it, a Snack is the new
-- Bar's first.
function Tab.CreateGhost()
  local b = Tab.Above(CreateFrame("Button", nil, snacksPane))
  b:SetHeight(TILE + 2 * BOX.top)
  b.fill = Style.Fill(b, C.accent)
  b.fill:SetAlpha(0)
  b.dashes = {}
  b.slot = CreateFrame("Frame", nil, b)
  b.slot:SetSize(TILE, TILE)
  Style.Border(b.slot, C.track)
  local sign = Style.Text(b.slot, "GameFontNormalLarge", C.faint)
  sign:SetPoint("CENTER")
  sign:SetText("+")
  b.label = Style.Text(b, "GameFontHighlightSmall", C.accent)
  b.label:SetPoint("LEFT", 8, 0)
  b.slot:SetPoint("LEFT", b.label, "RIGHT", 10, 0)
  Style.Highlight(b, 0.15)
  local function add()
    local n = ns.App.AddBar(Tab.Selected())
    if n and ns.Game.CursorItem() then ns.App.Drop(n) end
  end
  b:SetScript("OnClick", add)
  b:SetScript("OnReceiveDrag", add)
  tooltip(b, "Add a Bar", "Click for one more Bar, or drop a Snack here to start it with that one."
    .. " Move... at the top places each on its own.")
  -- Lays the dashes along the edges of a width w. Those along the top and the bottom
  -- stay where they are, so another width shows or hides some and cuts the last.
  local function dash(point, x, y, w, h)
    local t = Style.Rect(b, C.popupLine, "BORDER")
    b.dashes[#b.dashes + 1] = t
    t:SetPoint(point, x, y)
    t:SetSize(w, h)
    return t
  end
  for y = 0, b:GetHeight() - 1, 10 do
    dash("TOPLEFT", 0, -y, 1, math.min(6, b:GetHeight() - y))
    dash("TOPRIGHT", 0, -y, 1, math.min(6, b:GetHeight() - y))
  end
  local along, shown = {}, 0 -- the pairs above and below, and how many show
  function b.Dash(w)
    if b.dashed == w then return end
    b.dashed = w
    b:SetWidth(w)
    local need = math.ceil(w / 10)
    if along[shown] then for _, t in ipairs(along[shown]) do t:SetWidth(6) end end -- the one that was cut
    for i = shown + 1, need do
      along[i] = along[i] or { dash("TOPLEFT", (i - 1) * 10, 0, 6, 1), dash("BOTTOMLEFT", (i - 1) * 10, 0, 6, 1) }
      for _, t in ipairs(along[i]) do t:Show() end
    end
    for i = need + 1, shown do for _, t in ipairs(along[i]) do t:Hide() end end
    shown = need
    for _, t in ipairs(along[need]) do t:SetWidth(math.min(6, w - (need - 1) * 10)) end
  end
  return b
end

-- Opens Bar n's own settings, or closes them there.
-- On the page Everything in my bags they show in any case: n says which.
function Tab.SettingOpen(n)
  if onBags then return (Tab.bagShows or 1) == n end
  return Tab.setting == n
end

function Tab.ToggleSetting(n)
  if onBags then
    Tab.ClosePopups()
    Tab.bagShows = n ~= 1 and not Tab.SettingOpen(n) and n or nil
    return Tab.Refresh()
  end
  local open = Tab.setting ~= n
  Tab.Dismiss()
  adding, picked = nil, nil
  Tab.setting = open and n or nil
  GameTooltip:Hide()
  Tab.Refresh()
end

function Tab.IsDown(n) return ns.App.BarSettings(n, Tab.Selected()).orientation == "vertical" end

-- Writes a Bar's name into its narrow column: smaller, down to three quarters,
-- when a word of it is wider than the column.
function Tab.FitName(text, name)
  if text.fitted == name then return end
  text.fitted = name
  if text.SetTextScale and text.GetUnboundedStringWidth then
    text:SetTextScale(1)
    local widest = 0
    for word in name:gmatch("%S+") do
      text:SetText(word)
      widest = math.max(widest, text:GetUnboundedStringWidth() or 0)
    end
    local room = BOX.icons - 10
    if widest > room then text:SetTextScale(math.max(0.75, room / widest)) end
  end
  text:SetText(name)
end

-- The box a Bar's name is typed in, over the name: Enter or a click elsewhere
-- keeps it (an empty one brings "Bar n" back), Escape the old one.
function Tab.StartBarName(n)
  Tab.ClosePopups()
  local box = Tab.barNameBox
  if not box then
    box = CreateFrame("EditBox", nil, snacksPane)
    Tab.barNameBox = box
    box:SetSize(150, 24)
    box:SetFrameLevel((snacksPane:GetFrameLevel() or 0) + 9) -- above the icons
    Style.Fill(box, C.bg)
    Style.Border(box, C.accent)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextInsets(6, 6, 0, 0)
    box:SetAutoFocus(false)
    box:SetMaxLetters(ns.Snacks.BAR_NAME_MAX)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
      self.bar = nil
      self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function(self)
      local bar = self.bar
      self.bar = nil
      self:Hide()
      if bar and self:GetText() ~= ns.App.BarTitle(bar, box.setup) then ns.App.NameBar(bar, self:GetText(), box.setup) end
    end)
  end
  box:ClearAllPoints()
  box:SetPoint("TOPLEFT", barRows[n], "TOPLEFT", 2, -(BOX.top + TILE / 2 - 12))
  box:SetText(ns.App.BarTitle(n, Tab.Selected()))
  box:Show()
  box:SetFocus()
  box:HighlightText()
  box.bar, box.setup = n, Tab.Selected()
end

-- The box of a Bar with the place for its name.
function Tab.CreateBox(pane)
  local row = CreateFrame("Frame", nil, pane)
  row:SetFrameLevel((pane:GetFrameLevel() or 0) + 1)
  row.title = Style.Text(row, "GameFontHighlightSmall", C.dim)
  row.title:SetPoint("LEFT", row, "TOPLEFT", 7, -(BOX.top + TILE / 2))
  row.title:SetWidth(BOX.icons - 9)
  row.title:SetJustifyH("LEFT")
  -- A name takes up to three short lines; what is longer ends in dots.
  row.title:SetWordWrap(true)
  if row.title.SetNonSpaceWrap then row.title:SetNonSpaceWrap(true) end
  if row.title.SetMaxLines then row.title:SetMaxLines(3) end
  Style.Fill(row, C.bg) -- darker than the page
  Style.Border(row, C.track)
  row:EnableMouse(true)
  return row
end

-- The small button at the right of a box that opens the settings of Bar n; the little
-- bar on it lies or stands as the Bar does (Paint).
function Tab.SettingsButton(row, n, line, note)
  local b = Tab.Small(row, "", 16, function() Tab.ToggleSetting(n) end, line, note)
  b.turns = n
  b.setBorder = Style.Border(b, C.line)
  b.sign = Style.Rect(b, C.dim, "OVERLAY")
  b.sign:SetPoint("CENTER")
  function b.Paint(down)
    b.sign:SetSize(down and 4 or 10, down and 10 or 4)
    local edge = Tab.SettingOpen(n) and C.accent or C.line
    b.setBorder(edge[1], edge[2], edge[3], 1)
  end
  return b
end

-- The cross over an icon that is hidden in Everything in my bags.
function Tab.HiddenCross(art)
  local cross = art:CreateTexture(nil, "OVERLAY")
  cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
  cross:SetPoint("TOPLEFT", 5, -5)
  cross:SetPoint("BOTTOMRIGHT", -5, 5)
  cross:Hide()
  return cross
end

local function createBarRow(n)
  local row = Tab.CreateBox(snacksPane)
  row.count = 0
  local function take() ns.App.Drop(n) end
  row:SetScript("OnReceiveDrag", take)
  local function menu(self)
    GameTooltip:Hide()
    Tab.ClosePopups()
    Tab.BarRowMenu(self, n)
  end
  row:SetScript("OnMouseUp", function(self, button)
    if ns.Game.CursorItem() then take() elseif button == "RightButton" then menu(self) else Tab.ClosePopups() end
  end)
  row.name = Tab.Above(CreateFrame("Button", nil, row))
  row.name:SetSize(BOX.icons - 4, TILE)
  row.name:SetPoint("TOPLEFT", 2, -BOX.top)
  row.name:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row.name:SetScript("OnClick", function(self, button)
    if ns.Game.CursorItem() then take() elseif button == "RightButton" then menu(self) else Tab.StartBarName(n) end
  end)
  row.name:SetScript("OnReceiveDrag", take)
  Style.Highlight(row.name, 0.12)
  tooltip(row.name, function() return ns.App.BarTitle(n, Tab.Selected()) end, function()
    return (ns.App.BarFull(n, Tab.Selected()) and "Full: a Bar takes " .. ns.Snacks.MAX .. " Snacks. " or "") .. "Click to give this Bar a name. Right-click: menu, to copy it to another Setup for example."
  end)
  row.remove = Tab.Small(row, "x", 16, function() Tab.AskRemoveBar(n) end, function() return "Remove " .. ns.App.BarName(n, Tab.Selected()) end,
    function() return "Its Snacks go to " .. (n == 1 and "the next Bar" or ns.App.BarName(1, Tab.Selected())) .. ". Asks first." end)
  row.remove:SetPoint("TOPRIGHT", -4, -(BOX.top + 1))
  row.turn = Tab.SettingsButton(row, n, function() return "Settings of " .. ns.App.BarName(n, Tab.Selected()) end,
    function() return "Runs " .. (Tab.IsDown(n) and "down" or "across") .. " the screen. Click to change that, and to give this Bar its own size, look and warnings." end)
  row.turn:SetPoint("TOPRIGHT", -4, -(BOX.top + TILE - 17))
  local plus = Tab.Above(CreateFrame("Button", nil, row))
  plus.plusOf = n
  plus:SetSize(TILE, TILE)
  plus.fill = Style.Fill(plus, C.accent)
  plus.setBorder = Style.Border(plus, C.track)
  Style.Highlight(plus, 0.2)
  local sign = Style.Text(plus, "GameFontNormalLarge", C.accent)
  sign:SetPoint("CENTER")
  sign:SetText("+")
  plus:SetScript("OnClick", function() toggleAdd(n) end)
  plus:SetScript("OnReceiveDrag", take)
  tooltip(plus, "Add a Snack", function() return "Click to choose one" .. (n > 1 and " for " .. ns.App.BarName(n, Tab.Selected()) or "") .. ". Or drop a Snack here from another place, or an item from your bags." end)
  row.plus = plus
  barRows[n] = row
end

-- The i-th icon (created on first use).
local function tileAt(i)
  local b = tiles[i]
  if b then return b end
  b = Tab.Above(CreateFrame("Button", nil, snacksPane))
  b.snackTile = true
  b:SetSize(TILE, TILE)
  b.art = Style.Icon(b, TILE)
  b.art:SetAllPoints()
  b.count = Style.Text(b.art, "NumberFontNormalSmall", C.text, "OVERLAY")
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b.ring = CreateFrame("Frame", nil, b)
  b.ring:SetPoint("TOPLEFT", -2, 2)
  b.ring:SetPoint("BOTTOMRIGHT", 2, -2)
  Style.Border(b.ring, C.accent, "OVERLAY")
  Style.Highlight(b, 0.2)
  b:SetScript("OnClick", function(self)
    if ns.Game.CursorItem() then return ns.App.Drop(self.barNumber) end
    Tab.Dismiss()
    picked = picked ~= self.itemID and self.itemID or nil
    adding = nil
    Tab.Refresh()
  end)
  b:SetScript("OnReceiveDrag", function(self) ns.App.Drop(self.barNumber) end)
  b:SetScript("OnEnter", function(self)
    if self.itemID and not drag then
      itemTooltip(self, "ANCHOR_RIGHT", self.itemID, "Click: details. Drag: move it. Right-click: menu.", Tab.StateOf(self.itemID))
    end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  draggable(b, "items", function(self, button)
    if button == "RightButton" and self.itemID and not drag then
      local id = self.itemID
      GameTooltip:Hide()
      Tab.ClosePopups()
      Tab.SnackMenu(self, id, function()
        Tab.Dismiss()
        picked, adding = id, nil
        Tab.Refresh()
      end)
    end
  end)
  tiles[i] = b
  return b
end

-- "12 in bags, 45 min left (Well Fed)".
function Tab.StateOf(id)
  local learned = ns.App.LearnedText(id)
  local i = Tab.Selected()
  return ns.App.Line(id, ns.App.BarOf(id, i), i) .. (learned and (" (" .. learned .. ")") or "")
end

local function createSnacks()
  lists.items = {
    key = function(tile) if tile:IsShown() then return tile.itemID end end,
    aim = aimSnack,
    move = moveSnack,
  }
  for n = 1, ns.Snacks.MAX_BARS do createBarRow(n) end
  sortKind = Tab.Small(snacksPane, "By kind", 54, function() ns.App.Sort("kind", Tab.Selected()) end, "Sort by kind",
    "Flasks, elixirs, food, potions, scrolls, for weapons, bandages, explosives, other; by name within a kind. On the Bar too.")
  sortName = Tab.Small(snacksPane, "By name", 54, function() ns.App.Sort("name", Tab.Selected()) end, "Sort by name", "From A to Z. On the Bar too.")
  addBar = Tab.CreateGhost()
  Tab.reagents = Tab.CreateReagentBar(snacksPane)
  Tab.undo = Tab.Small(snacksPane, "Undo", 40, function(self)
    GameTooltip:Hide()
    Tab.ClosePopups()
    ns.App.Undo(Tab.Selected())
  end, "Undo", function()
    return (ns.App.UndoLine(Tab.Selected()) or "") .. " A click for each step, up to " .. ns.Snacks.MAX_UNDO
      .. ", until you log out or reload."
  end)
  Tab.undo.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3])

  -- The Snack clicked, in words: a card under its icon.
  info = Tab.Popup(CreateFrame("Frame", nil, snacksPane))
  info:SetSize(CARD_W, CARD_H)
  info.art = Style.Icon(info, 32)
  info.art:SetPoint("TOPLEFT", 10, -10)
  info.name = Style.Text(info, "GameFontHighlightSmall")
  info.name:SetPoint("TOPLEFT", 52, -10)
  info.name:SetWidth(CARD_W - 62)
  info.name:SetJustifyH("LEFT")
  info.name:SetWordWrap(false)
  info.state = Style.Text(info, "GameFontHighlightSmall", C.dim)
  info.state:SetPoint("TOPLEFT", 52, -25)
  info.state:SetPoint("BOTTOMRIGHT", -10, 34)
  info.state:SetJustifyH("LEFT")
  info.state:SetJustifyV("TOP")
  info.remove = Style.Button(info, "Remove", 60, 20, function() ns.App.Remove(picked, Tab.Selected()) end)
  info.remove:SetPoint("BOTTOMRIGHT", -10, 10)
  tooltip(info.remove, "Remove from this Setup", "Undo brings it back.")
  info.more = Style.Button(info, "More...", 60, 20, function(self) Tab.SnackMenu(self, picked) end)
  info.more:SetPoint("RIGHT", info.remove, "LEFT", -4, 0)
  tooltip(info.more, "More", "Move it to another Bar, to the top or the bottom, copy it to another Setup, or forget its Buff. Also with a right-click on its icon.")
  info.bar = Style.Button(info, "", 70, 20, function()
    ns.App.SetBarOf(picked, ns.App.BarOf(picked, Tab.Selected()) % ns.App.Bars(Tab.Selected()) + 1, Tab.Selected())
  end)
  info.bar:SetPoint("RIGHT", info.more, "LEFT", -4, 0)
  tooltip(info.bar, "Move it to the next Bar", "Or drag its icon there.")
  info.hint = Style.Text(snacksPane, "GameFontHighlightSmall", C.faint)
  info.hint:SetPoint("TOPLEFT", 0, -2)
  info.hint:SetWidth(400)
  info.hint:SetJustifyH("LEFT")
  info.hint:SetWordWrap(false)
end

-- The card of Snack `id`, whose icon is at x, y: under it, or above it where
-- the page ends.
local function showInfo(id, x, y)
  info:SetShown(id ~= nil)
  if not id then return end
  local below = y + BOX.size + 6
  info:ClearAllPoints()
  info:SetPoint("TOPLEFT", clamp(x, 0, Tab.SNACKS_W - CARD_W), -(below + CARD_H <= paneH and below or y - CARD_H - 6))
  local item, i = ns.App.Item(id), Tab.Selected()
  info.art.icon:SetTexture(item.icon or QUESTION_MARK)
  info.name:SetText(item.name or ("item " .. id))
  local q = Style.QUALITY[item.quality or 1] or C.text
  info.name:SetTextColor(q[1], q[2], q[3])
  local words = { Tab.StateOf(id) }
  for _, line in ipairs(ns.App.Worth(i).lines) do
    if line.itemID == id then
      local gains = ns.Gains.Text(line.stats, true)
      if gains and gains ~= "" then words[#words + 1] = gains end
      if line.price then words[#words + 1] = coarse(line.price) .. " each" end
      if line.part == "off" then words[#words + 1] = "not counted: " .. line.why end
    end
  end
  info.state:SetText(table.concat(words, ", "))
  local bars = ns.App.Bars(Tab.Selected())
  info.bar:SetShown(bars > 1)
  info.bar.label:SetText("To " .. ns.App.BarName(ns.App.BarOf(id, i) % bars + 1, i))
  info.bar:SetWidth(clamp((info.bar.label:GetStringWidth() or 0) + 16, 70, CARD_W - 152)) -- a name can be long
end

-- With room for the + square after the last icon, unless the Bar is full.
local function barHeight(count)
  local lines = count >= ns.Snacks.MAX and math.ceil(count / LINE) or math.floor(count / LINE) + 1
  return math.max(BOX.least, lines * BOX.step - (BOX.step - BOX.size)) + 2 * BOX.top
end

-- The biggest icons with which the boxes of all Bars, the empty one at the end and a small
-- Reagent Bar fit on the page.
function Tab.FitTiles(by)
  for size = TILE, 26, -1 do
    BOX.size, BOX.step = size, size + (size == TILE and GAP or 4)
    local y = BOX.head + (#by < ns.Snacks.MAX_BARS and TILE + 2 * BOX.top + BOX.gap or 0) + 24 + 2 * BOX.top
    for _, ids in ipairs(by) do y = y + barHeight(#ids) + BOX.gap end
    if y <= paneH then return end
  end
end

local function showSnacks()
  local by, list = byBar()
  local bars = #by
  if adding and (adding > bars or #by[adding] >= ns.Snacks.MAX) then adding = nil end
  Tab.FitTiles(by)
  local y, used = BOX.head, 0
  local boxW = Tab.SNACKS_W - 2 * BOX.x
  local heldX, heldY -- where the Snack clicked is
  for n, row in ipairs(barRows) do
    local ids = by[n]
    row:SetShown(ids ~= nil)
    row.count = ids and #ids or 0
    if ids then
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", BOX.x, -y)
      row:SetSize(boxW, barHeight(#ids))
      Tab.FitName(row.title, ns.App.BarTitle(n, Tab.Selected()))
      row.remove:SetShown(bars > 1)
      row.turn.Paint(Tab.IsDown(n))
      row.top = y
      local settings = ns.App.BarSettings(n, Tab.Selected())
      for k, id in ipairs(ids) do
        used = used + 1
        local b, cell = tileAt(used), ns.App.Cell(id, n, Tab.Selected(), settings)
        local x, down = placeOf(k)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", BOX.x + x, -(y + down))
        b:SetSize(BOX.size, BOX.size)
        b.itemID, b.barNumber = id, n
        if id == picked then heldX, heldY = BOX.x + x, y + down end
        b.art.icon:SetTexture(cell.icon or QUESTION_MARK)
        local none = cell.stock == "empty"
        b.art.icon:SetDesaturated(none)
        b.count:SetText(cell.countText)
        local color = none and C.empty or cell.stock == "low" and C.warn or C.text
        b.count:SetTextColor(color[1], color[2], color[3])
        b.ring:SetShown(id == picked)
        b:SetAlpha(dragged("items", id) and 0.25 or 1)
        b:Show()
      end
      local x, down = placeOf(#ids + 1)
      row.plus:SetShown(#ids < ns.Snacks.MAX)
      row.plus:SetSize(BOX.size, BOX.size)
      row.turn:SetPoint("TOPRIGHT", -4, -(BOX.top + math.max(BOX.size, BOX.least) - 17))
      row.plus:ClearAllPoints()
      row.plus:SetPoint("TOPLEFT", x, -down)
      row.plusX, row.plusY = BOX.x + x, y + down
      y = y + row:GetHeight() + BOX.gap
    end
  end
  for i = used + 1, #tiles do
    tiles[i]:Hide()
    tiles[i].itemID = nil
  end
  if not heldX then picked = nil end
  local reagents = Tab.setting == ns.Snacks.REAGENT_BAR
  if not reagents and (Tab.setting or 0) > bars then Tab.setting = nil end
  addBar:SetShown(bars < ns.Snacks.MAX_BARS)
  addBar:ClearAllPoints()
  addBar:SetPoint("TOPLEFT", BOX.x, -y)
  if addBar:IsShown() then addBar.Dash(boxW) end
  addBar.label:SetText("+ Add Bar " .. bars + 1)
  Tab.reagents.Show(BOX.x, y + (addBar:IsShown() and addBar:GetHeight() + BOX.gap or 0), boxW, paneH)
  paintPlus()

  -- Above the Bars: what can be done with a Snack, how many, and the order.
  Tab.undo:ClearAllPoints()
  Tab.undo:SetPoint("TOPRIGHT", #list > 1 and -122 or 0, 0)
  sortKind:SetShown(#list > 1)
  sortName:SetShown(#list > 1)
  sortName:ClearAllPoints()
  sortName:SetPoint("TOPRIGHT")
  sortKind:ClearAllPoints()
  sortKind:SetPoint("RIGHT", sortName, "LEFT", -4, 0)
  showInfo(picked, heldX, heldY)
  info.hint:SetText(#list == 0 and "No Snacks yet. Click the + square to choose what the Bar shows."
    or "Click a Snack for details, drag it to move it, right-click it for more.")
  Tab.undo:SetShown(ns.App.UndoText(Tab.Selected()) ~= nil)
  showPicker()
  local row = reagents and Tab.reagents.row or barRows[Tab.setting or 0]
  Tab.ShowBarPanel(LEFT_W + PAD + Tab.SNACKS_W - BOX.x - 26, PANE_Y + (row and row.top or 0), H - HEAD_H)
end

-- Worth: what a wipe costs and the stats of the Setup -------------------------------------

-- The Snacks by what a death does to them; within each the dearest first.
local PARTS = {
  { key = "wipe", title = "GONE WHEN YOU DIE", note = "a wipe costs one of each" },
  { key = "kept", title = "STAYS THROUGH DEATH", note = "flask, weapon" },
  { key = "off", title = "NOT COUNTED", note = "another Snack of the Setup fills its slot" },
  { key = "none", title = "NO BUFF TO RENEW", note = "not counted" },
}
local WORTH_FIT = 18 -- the lines the smallest page (about) and the tooltip have room for
local worthTable, worthTip -- the pane's table, and the one that pops up at the button

-- A table of what a Setup is worth in `parent`: its lines (a group's title,
-- a Snack or a sum; name, stats and price each in a column), the stats added
-- up and a note below. With more lines than fit the pane's table scrolls
-- (`scrolls`), the tooltip's says how many are left out; the sums always show.
local showWorth
local function createWorth(parent, title, scrolls)
  local t = { frame = parent, lines = {}, rowH = 18 }
  t.title = heading(parent, title, 0, 0)
  function t.add() -- one more line, in the columns of now
    local line = CreateFrame("Frame", nil, parent)
    line.icon = Style.Icon(line, 14)
    line.icon:SetPoint("LEFT", 2, 0)
    line.name = Style.Text(line, "GameFontHighlightSmall")
    line.name:SetJustifyH("LEFT")
    line.name:SetWordWrap(false)
    line.stats = Style.Text(line, "GameFontDisableSmall", C.dim)
    line.stats:SetJustifyH("LEFT")
    line.stats:SetWordWrap(false)
    line.price = Style.Text(line, "GameFontHighlightSmall")
    line.price:SetPoint("RIGHT", -4, 0)
    line.price:SetJustifyH("RIGHT")
    line:EnableMouse(true)
    line:SetScript("OnEnter", function(self)
      if self.itemID then itemTooltip(self, "ANCHOR_RIGHT", self.itemID, self.why) end
    end)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    t.lines[#t.lines + 1] = line
    t.columns(line)
  end
  if scrolls then
    t.at = 0 -- the lines above the first one shown
    parent:EnableMouseWheel(true)
    parent:SetScript("OnMouseWheel", function(_, delta) t.at = t.at - delta; showWorth(t) end)
    t.bar = Style.ScrollBar(parent, 3, 100, function(n) t.at = n; showWorth(t) end)
    Tab.worthBar = t.bar -- for tests/smoke.lua
  end
  t.stats = paragraph(parent, "GameFontHighlightSmall", C.accent)
  t.note = paragraph(parent)
  t.empty = paragraph(parent, "GameFontHighlightSmall", C.dim)
  t.empty:SetPoint("TOPLEFT", 4, -24)
  t.empty:SetText("Nothing to add up yet: this Setup has no Snack with a Buff or a weapon enchant.")
  return t
end

-- One line of the pane: a group's title, a Snack, or a sum.
local function setWorthLine(line, entry, y)
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", 0, -y)
  line:Show()
  line.itemID, line.why = entry.itemID, entry.why
  line.icon:SetShown(entry.itemID ~= nil)
  line.name:ClearAllPoints()
  line.name:SetPoint("LEFT", entry.itemID and 22 or 2, 0)
  line.name:SetWidth(entry.itemID and line.nameW or (line.nameW + 20))
  local color = entry.color or C.text
  line.name:SetTextColor(color[1], color[2], color[3])
  line.name:SetText(entry.name)
  line.stats:SetText(entry.stats or "")
  line.price:SetText(entry.price or "")
  local pc = entry.faint and C.faint or C.text
  line.price:SetTextColor(pc[1], pc[2], pc[3])
  if entry.itemID then line.icon.icon:SetTexture(ns.App.Item(entry.itemID).icon or QUESTION_MARK) end
end

-- Fills the table for the Setup shown; returns where its lines end.
showWorth = function(t)
  local worth = ns.App.Worth(Tab.Selected())
  local entries, sums = {}, {}
  for _, part in ipairs(PARTS) do
    local lines = {}
    for n, line in ipairs(worth.lines) do
      if line.part == part.key then lines[#lines + 1] = { line = line, n = n, price = line.price and line.price * line.uses or -1 } end
    end
    table.sort(lines, function(a, b)
      if a.price ~= b.price then return a.price > b.price end
      return a.n < b.n
    end)
    if #lines > 0 then entries[#entries + 1] = { name = part.title, stats = part.note, color = C.accent } end
    for _, entry in ipairs(lines) do
      local line = entry.line
      local item = ns.App.Item(line.itemID)
      local counts = part.key == "wipe" or part.key == "kept"
      entries[#entries + 1] = { itemID = line.itemID, name = (line.uses > 1 and line.uses .. "x " or "") .. (item.name or ("item " .. line.itemID)),
        color = Style.QUALITY[item.quality or 1], stats = part.key == "off" and line.why or ns.Gains.Text(line.stats),
        why = part.key == "off" and ("Not counted: " .. line.why) or nil,
        price = line.price and money(line.price * line.uses) or (counts and "no price" or ""), faint = not counts or not line.price }
    end
  end
  local some = worth.full.count > 0
  if some then
    -- The sum the button on the Setup names is marked.
    local shows = ns.App.Settings().worthShows
    local function mark(key) return shows == key and " (on the button)" or "" end
    sums[#sums + 1] = { name = "Per wipe" .. mark("wipe"), stats = "Buffs that are lost on wipe", color = { 1, 0.82, 0 }, price = worthMoney(worth.wipe, true), gap = true }
    sums[#sums + 1] = { name = "Full buffs" .. mark("full"), stats = "Cost of fully buffing", color = { 1, 0.82, 0 }, price = worthMoney(worth.full, true) }
  end
  -- What there is room for beside the sums.
  local total, room = #entries, t.fit - #sums
  local shown = {}
  if t.bar then
    local setup = setups()[Tab.Selected()].name
    if setup ~= t.setup then t.setup, t.at = setup, 0 end
    t.at = clamp(t.at, 0, math.max(0, total - room))
    for i = 1, math.min(room, total) do shown[i] = entries[t.at + i] end
    t.bar:SetView(t.at, room, total, room * t.rowH)
  elseif total <= room then shown = entries
  else
    local left = 0
    for i, entry in ipairs(entries) do
      if i < room then shown[i] = entry elseif entry.itemID then left = left + 1 end
    end
    shown[room] = { name = "and " .. left .. " more", stats = "click to see them all", color = C.dim }
  end
  for _, sum in ipairs(sums) do shown[#shown + 1] = sum end
  local y = 20
  while #t.lines < #shown do t.add() end
  for i, line in ipairs(t.lines) do
    local entry = shown[i]
    if entry then
      if entry.gap then y = y + 6 end
      setWorthLine(line, entry, y)
      y = y + t.rowH
    else line:Hide() end
  end
  t.empty:SetShown(#shown == 0)
  local stats = some and ns.Gains.Text(worth.stats) or ""
  t.stats:ClearAllPoints()
  t.stats:SetPoint("TOPLEFT", 2, -(y + 8))
  t.stats:SetText(stats)
  t.stats:SetShown(stats ~= "")
  t.note:ClearAllPoints()
  t.note:SetPoint("BOTTOMLEFT", 2, 0)
  t.note:SetText("Prices: Auctionator's last scan" .. (ns.Auction.Available() and "" or " (not installed)")
    .. "; an oil counts one charge. Stats: the game's data, without class Buffs; of two elixirs or scrolls of one stat the stronger.")
  t.note:SetShown(#shown > 0 and not t.short)
  return y + 8 + (stats ~= "" and ((t.stats:GetStringHeight() or 28) + 8) or 0), #shown
end

-- Columns for a table w wide; its lines rowH high, at most `fit` of them.
local function layoutWorth(t, w, rowH, fit)
  t.rowH, t.fit = rowH, fit
  if t.bar then
    t.bar:ClearAllPoints()
    t.bar:SetPoint("TOPLEFT", w + 2, -20)
  end
  local nameW = clamp(math.floor(w * 0.4), 150, 260)
  function t.columns(line)
    line:SetSize(w, rowH)
    line.nameW = nameW
    line.stats:ClearAllPoints()
    line.stats:SetPoint("LEFT", 22 + nameW + 8, 0)
    line.stats:SetWidth(math.max(1, w - 22 - nameW - 8 - 96))
    line.price:SetWidth(90)
  end
  for _, line in ipairs(t.lines) do t.columns(line) end
  t.stats:SetWidth(w - 4)
  t.note:SetWidth(w - 4)
  t.empty:SetWidth(w - 8)
end

-- The same table as a tooltip under the button that names the sum.
local TIP_W, TIP_PAD = 480, 10
local function showWorthTip(button)
  if not worthTip then
    local f = CreateFrame("Frame", nil, detail)
    f:SetFrameStrata("TOOLTIP")
    Style.Fill(f, C.bg)
    Style.Border(f, C.line)
    f.inner = CreateFrame("Frame", nil, f)
    f.inner:SetPoint("TOPLEFT", TIP_PAD, -TIP_PAD)
    f.inner:SetPoint("BOTTOMRIGHT", -TIP_PAD, TIP_PAD)
    worthTip = createWorth(f.inner, "")
    worthTip.short, worthTip.box = true, f
    layoutWorth(worthTip, TIP_W - 2 * TIP_PAD, 17, WORTH_FIT)
  end
  worthTip.title:SetText("WHAT " .. setups()[Tab.Selected()].name:upper() .. " IS WORTH")
  local height, entries = showWorth(worthTip)
  -- In place of the pane's note: how to change the sum on the button.
  worthTip.note:SetText("Right-click: the button names "
    .. (ns.App.Settings().worthShows == "wipe" and "Full buffs" or "Per wipe") .. " instead.")
  worthTip.note:Show()
  worthTip.box:ClearAllPoints()
  worthTip.box:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -4)
  worthTip.box:SetSize(TIP_W, (entries > 0 and height or 44) + 18 + 2 * TIP_PAD)
  worthTip.box:Show()
end
local function hideWorthTip() if worthTip then worthTip.box:Hide() end end

function Tab.WorthTip(button)
  if button then showWorthTip(button) else hideWorthTip() end
end

-- Adding: in the bags, Common, by text ---------------------------------------------------

-- What the grid offers: "bags" (the consumables in the bags) or "common"
-- (the other characters' Snacks and the Common Snacks: no need to own one).
local source, offset = "bags", 0
local sourceButtons = {}
local addArea, grid, input, addButton
local ADD_W, addWidth = 58, 200 -- the Add button; the width it and the box share
local bagButtons = {}
local bagsEmpty, bagsMore, bagsBar
local CELL, CELL_GAP = 28, 4
local gridCols, gridRows = 8, 6

-- What is typed into the box, nil for nothing.
local function searched()
  local text = input:GetText() or ""
  return text:find("%S") and text or nil
end

-- What the source offers, only what matches the box while something is typed,
-- and which of it is on the Setup already ({ [id] = true }): shown greyed out.
local function candidates()
  local list, onSetup
  if source == "common" then list, onSetup = ns.App.CommonCandidates(Tab.Selected())
  else list, onSetup = ns.App.BagCandidates(Tab.Selected()) end
  local text = searched()
  return text and ns.Common.Search(list, text, ns.App.SearchWords) or list, onSetup
end

-- Those of the list that can still be added.
local function addable(list, onSetup)
  local free = {}
  for _, id in ipairs(list) do if not onSetup[id] then free[#free + 1] = id end end
  return free
end

-- The i-th icon of the grid (created on first use: a bigger page has more).
local function bagButton(i)
  local b = bagButtons[i]
  if b then return b end
  b = CreateFrame("Button", nil, grid)
  b:SetSize(CELL, CELL)
  b.holder = Style.Icon(b, CELL)
  b.holder:SetAllPoints()
  b.check = b.holder:CreateTexture(nil, "OVERLAY")
  b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  b.check:SetSize(14, 14)
  b.check:SetPoint("BOTTOMRIGHT", 1, -1)
  Style.Highlight(b, 0.3)
  b:SetScript("OnClick", function(self) if not self.onSetup then ns.App.Add(self.itemID, Tab.Selected(), adding) end end)
  b:SetScript("OnEnter", function(self)
    itemTooltip(self, "ANCHOR_BOTTOMRIGHT", self.itemID, self.onSetup and "Already on this Setup." or "Click to add it to this Setup.")
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  bagButtons[i] = b
  return b
end

-- The one item the box stands for: the one its ID or full name says (once the
-- client knows it), else the only icon left that is not on the Setup. nil:
-- none, several, or on the Setup already.
local function toAdd(list, onSetup)
  local text = searched()
  if not text then return nil end
  local id = ns.App.FindText(text)
  if not id then
    local free = addable(list, onSetup)
    return #free == 1 and free[1] or nil
  end
  for _, tracked in ipairs(ns.App.List(Tab.Selected())) do if tracked == id then return nil end end
  return ns.App.Item(id).name and id or nil
end

-- Add shows only while it would add something, with that item's icon.
local function showAdd(list, onSetup)
  local id = toAdd(list, onSetup)
  addButton.itemID = id
  if id then addButton.holder.icon:SetTexture(ns.App.Item(id).icon or QUESTION_MARK) end
  addButton:SetShown(id ~= nil)
  input:SetWidth(id and addWidth - ADD_W - 6 or addWidth)
end

local function showBags()
  local list, onSetup = candidates()
  local cells = gridCols * gridRows
  local maxOffset = math.max(0, math.ceil((#list - cells) / gridCols) * gridCols)
  offset = math.max(0, math.min(offset, maxOffset))
  local step = CELL + CELL_GAP
  for i = 1, math.min(cells, #list - offset) do bagButton(i) end
  for i, b in ipairs(bagButtons) do
    local id = i <= cells and list[offset + i] or nil
    b:SetShown(id ~= nil)
    if id then
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", ((i - 1) % gridCols) * step, -math.floor((i - 1) / gridCols) * step)
      b.itemID = id
      b.onSetup = onSetup[id] == true
      b.holder.icon:SetTexture(ns.App.Item(id).icon or QUESTION_MARK)
      b.holder.icon:SetDesaturated(b.onSetup)
      b.holder.icon:SetAlpha(b.onSetup and 0.45 or 1)
      b.check:SetShown(b.onSetup)
    end
  end
  bagsEmpty:SetText(searched() and ((source == "common" and "No Common Snack matches." or "Nothing in your bags matches. Try Common.")
      .. " For any other item type its ID or full name.")
    or source == "common" and "No Common Snacks."
    or "No consumables in your bags. Try Common, or type an item above.")
  bagsEmpty:SetShown(#list == 0)
  local below = #list - offset - cells
  bagsMore:SetText(below > 0 and (below .. " more: scroll with the mouse wheel") or "")
  bagsBar:SetView(offset / gridCols, gridRows, math.ceil(#list / gridCols), gridRows * (CELL + CELL_GAP) - CELL_GAP)
  for key, b in pairs(sourceButtons) do setChosen(b, key == source) end
  showAdd(list, onSetup)
end

local function setSource(key)
  source, offset = key, 0
  showBags()
end

-- How to search, on the box: what to type and what it finds.
local SEARCH_TIPS = {
  { "mongoose", "part of a name" },
  { "flask", "a kind" },
  { "agility", "what it does" },
  { "str, sta", "has both" },
  { "fire res", "protects from fire" },
  { "13452", "an item ID" },
}
local SEARCH_SHORT = "Short forms: str, agi, sta, int, spi, ap, sp, crit, hit, hp, mp, hp5, mp5, res, fap"

local function searchTips(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT") -- above: the icons it narrows down stay in view
  GameTooltip:AddLine("Search tips", 1, 1, 1)
  for _, tip in ipairs(SEARCH_TIPS) do
    GameTooltip:AddDoubleLine(tip[1], tip[2], C.accent[1], C.accent[2], C.accent[3], 0.7, 0.7, 0.7)
  end
  GameTooltip:AddLine(SEARCH_SHORT, 0.7, 0.7, 0.7, true)
  GameTooltip:AddLine("Enter adds the item when only one is left. Escape empties the box, then closes this.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end

local function createAdd()
  addArea = Tab.Popup(CreateFrame("Frame", nil, snacksPane))
  Tab.addArea = addArea -- for tests/smoke.lua
  local step = CELL + CELL_GAP
  addWidth = gridCols * step + 4 -- showAdd shares it out
  addArea:SetSize(addWidth + 20, 84 + gridRows * step + 18)
  addArea.title = Style.Text(addArea, "GameFontHighlightSmall", C.text)
  addArea.title:SetPoint("TOPLEFT", 10, -10)
  addArea.close = Style.CloseButton(addArea, function() Tab.ClosePopups() end)
  addArea.close:SetPoint("TOPRIGHT", -1, -1)
  local function take() if adding then ns.App.Drop(adding) end end
  addArea:SetScript("OnReceiveDrag", take)
  addArea:SetScript("OnMouseUp", take)
  -- The + square goes on with each Snack added. The picker follows once the
  -- mouse has left it, so no icon moves under a click.
  addArea:SetScript("OnUpdate", function(self)
    if self.follow and not self:IsMouseOver() then self.place() end
  end)
  local bags = Style.Button(addArea, "In your bags", 84, 20, function() setSource("bags") end)
  bags:SetPoint("TOPLEFT", 10, -56)
  local common = Style.Button(addArea, "Common", 64, 20, function() setSource("common") end)
  common:SetPoint("LEFT", bags, "RIGHT", 4, 0)
  tooltip(common, "Common consumables", "Well-known flasks, elixirs, potions, food and more, and the Snacks of your"
    .. " other characters. You do not need to own one: it shows with 0 until you do.")
  sourceButtons.bags, sourceButtons.common = bags, common

  grid = CreateFrame("Frame", nil, addArea)
  grid:SetPoint("TOPLEFT", 10, -84)
  grid:SetSize(gridCols * step, gridRows * step - CELL_GAP)
  grid:EnableMouseWheel(true)
  grid:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta * gridCols
    showBags()
  end)
  bagsBar = Style.ScrollBar(addArea, 3, 100, function(n)
    offset = n * gridCols
    showBags()
  end)
  bagsBar:SetPoint("TOPLEFT", grid, "TOPRIGHT", 1, 0)
  grid.scrollBar = bagsBar
  bagsEmpty = paragraph(addArea, "GameFontHighlightSmall", C.dim)
  bagsEmpty:SetPoint("TOPLEFT", 10, -88)
  bagsEmpty:SetWidth(addWidth)
  bagsMore = Style.Text(addArea, "GameFontDisableSmall", C.faint)
  bagsMore:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -2)

  -- The box: what is typed narrows the icons below down (by name, kind or effect).
  -- Enter or Add takes any item: an item ID, a pasted item link, the name of
  -- an item the game knows, or the only icon left.
  input = CreateFrame("EditBox", nil, addArea)
  input.itemBox = true
  input:SetHeight(20)
  input:SetPoint("TOPLEFT", 10, -30)
  Style.Fill(input, C.bg)
  Style.Border(input, C.line)
  input:SetFontObject("GameFontHighlightSmall")
  input:SetTextInsets(6, 6, 0, 0)
  input:SetAutoFocus(false)
  input:SetMaxLetters(255)
  local hint = Style.Text(input, "GameFontDisableSmall", C.faint)
  hint:SetPoint("LEFT", 6, 0)
  hint:SetText("Search, or item ID")
  local function submit()
    local text = input:GetText()
    if searched() and not ns.App.FindText(text) then
      local found = addable(candidates())
      if #found > 1 then return end -- still a choice: click one or type on
      if found[1] then
        ns.App.Add(found[1], Tab.Selected(), adding)
        input:SetText("")
        input:ClearFocus()
        return
      end
    end
    if ns.App.AddText(text, adding) then input:SetText("") end
    input:ClearFocus()
  end
  input:SetScript("OnEnter", searchTips)
  input:SetScript("OnLeave", function() GameTooltip:Hide() end)
  input:SetScript("OnTextChanged", function(self, typed)
    if typed then GameTooltip:Hide() end
    hint:SetShown((self:GetText() or "") == "")
    offset = 0
    showBags()
  end)
  input:SetScript("OnEnterPressed", submit)
  input:SetScript("OnEscapePressed", function(self)
    local typed = searched()
    self:SetText("")
    self:ClearFocus()
    if not typed then Tab.ClosePopups() end
  end)
  addButton = Style.Button(addArea, "Add", ADD_W, 20, submit)
  addButton:SetPoint("LEFT", input, "RIGHT", 6, 0)
  addButton.holder = Style.Icon(addButton, 16)
  addButton.holder:SetPoint("LEFT", 3, 0)
  addButton.label:ClearAllPoints()
  addButton.label:SetPoint("LEFT", addButton.holder, "RIGHT", 6, 0)
  addButton:SetScript("OnEnter", function(self)
    if self.itemID then itemTooltip(self, "ANCHOR_BOTTOMRIGHT", self.itemID, "Click to add it to this Setup.") end
  end)
  addButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  addButton:Hide()
  -- No shift-click into this box: hooking the chat's link insertion taints
  -- the chat edit box on Forever (secret header width when sending a
  -- whisper). "/snack add" in chat takes a shift-clicked link instead.
end

-- The picker beside the + square it was opened with: right of it, or left of
-- it where the page ends; as high as it can start with all of it on the page.
showPicker = function()
  addArea:SetShown(adding ~= nil)
  if not adding then
    addArea.bar = nil
    return
  end
  function addArea.place()
    local row, w, h = barRows[adding], addArea:GetWidth(), addArea:GetHeight()
    local x = row.plusX + BOX.size + 8
    if x + w > paneW + PAD - 4 then x = math.max(0, row.plusX - 8 - w) end
    addArea:ClearAllPoints()
    addArea:SetPoint("TOPLEFT", x, -clamp(row.plusY, 0, math.max(0, paneH - h)))
    addArea.bar, addArea.plusX, addArea.plusY, addArea.follow = adding, row.plusX, row.plusY, nil
  end
  local row = barRows[adding]
  if addArea.bar ~= adding then addArea.place()
  else addArea.follow = row.plusX ~= addArea.plusX or row.plusY ~= addArea.plusY end
  addArea.title:SetText(ns.App.Bars(Tab.Selected()) > 1 and ("Add to " .. ns.App.BarName(adding, Tab.Selected())) or "Add a Snack")
  showBags()
end

-- Everything in my bags ------------------------------------------------------------------

-- Looks as a Setup with one Bar: a box with the items, a line of 12 each, and the Reagent
-- Bar below it. What is hidden stays in its place, grey with a cross.
local bagIntro, bagCount, bagScroll
local bagIcons = {}
local bagLines, bagOffset = 2, 0 -- the lines that fit, and how many are scrolled past

local function createBagView()
  bagsPane = CreateFrame("Frame", nil, views.setups)
  bagsPane:SetPoint("TOPLEFT", LEFT_W, 0)
  bagsPane:SetPoint("BOTTOMRIGHT")
  local title = Style.Text(bagsPane, "GameFontNormalLarge", C.text)
  title:SetPoint("TOPLEFT", PAD, -13)
  title:SetText("Everything in my bags")
  bagCount = Style.Text(bagsPane, "GameFontHighlightSmall", C.dim)
  bagCount:SetPoint("TOPRIGHT", -PAD, -16)
  bagIntro = paragraph(bagsPane, "GameFontHighlightSmall", C.dim)
  bagIntro:SetPoint("TOPLEFT", PAD, -40)
  bagScroll = Style.ScrollBar(bagsPane, 3, 100, function(n)
    bagOffset = n
    Tab.Refresh()
  end)
  bagsPane:EnableMouseWheel(true)
  bagsPane:SetScript("OnMouseWheel", function(_, delta)
    bagOffset = bagOffset - delta
    Tab.Refresh()
  end)
  local row = Tab.CreateBox(bagsPane)
  Tab.bagRow = row
  row:SetPoint("TOPLEFT", PAD + BOX.x, -PANE_Y)
  row.title:SetText("Bar")
  row.kinds = {} -- the lines between two kinds
  row.turn = Tab.SettingsButton(row, 1, "Settings of its Bar", "They show on this page.")
  Tab.bagReagents = Tab.CreateReagentBar(bagsPane)
  Tab.bagSettings = Tab.CreateBagSettings(bagsPane)
end

-- The i-th icon of the card (created on first use).
local function bagIcon(i)
  local b = bagIcons[i]
  if b then return b end
  b = Tab.Above(CreateFrame("Button", nil, bagsPane))
  b.bagItem = Style.Icon(b, TILE)
  b.bagItem:SetAllPoints()
  b.count = Style.Text(b.bagItem, "NumberFontNormalSmall", C.text, "OVERLAY")
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b.cross = Tab.HiddenCross(b.bagItem)
  Style.Highlight(b, 0.2)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local function enter(self)
    local hidden = ns.App.IsCrossedOut(self.itemID)
    itemTooltip(self, "ANCHOR_RIGHT", self.itemID, "Click: " .. (hidden and "show it again" or "hide it") .. ". Right-click: menu.",
      self.group .. ". " .. (hidden and "Hidden: not on the Bar." or ns.App.Line(self.itemID) .. "."))
  end
  b:SetScript("OnClick", function(self, button)
    Tab.ClosePopups()
    if button == "RightButton" then
      GameTooltip:Hide()
      return Tab.BagMenu(self, self.itemID)
    end
    ns.App.ToggleCrossedOut(self.itemID)
    enter(self)
  end)
  b:SetScript("OnEnter", enter)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  bagIcons[i] = b
  return b
end

local function showBagView()
  local bags, on = ns.App.BagSnacks(), ns.App.BagMode()
  bagIntro:SetText((#bags.all == 0 and "No consumables in your bags. They show here as soon as you carry some."
    or "Click an item or a Reagent to hide it, also when you loot it again. Click it again to show it.")
    .. "\n" .. (on and "The Bar shows these now; your Setups rest."
    or "|cffff9d38Not on the Bar now.|r Choose Everything in my bags under The Bar shows."))
  Tab.LayoutBags()
  local row = Tab.bagRow
  local lines = math.max(1, math.ceil(#bags.all / LINE))
  local fit = math.min(lines, bagLines)
  bagOffset = clamp(bagOffset, 0, lines - fit)
  local down, settings = ns.App.BarSettings(1, 0).orientation == "vertical", ns.App.BarSettings(1, 0)
  row:SetSize(Tab.SNACKS_W - 2 * BOX.x, Tab.BagHeight(fit))
  row.turn:SetPoint("TOPRIGHT", -4, -(BOX.top + math.max(BOX.size, BOX.least) - 17))
  row.turn.Paint(down)
  local used, marks = 0, 0
  for k = bagOffset * LINE + 1, math.min(#bags.all, (bagOffset + fit) * LINE) do
    used = used + 1
    local id = bags.all[k]
    local b, cell, hidden = bagIcon(used), ns.App.Cell(id, 1, 0, settings), ns.App.IsCrossedOut(id)
    local x, y = placeOf(used)
    b.itemID, b.group = id, bags.kinds[id].label or bags.kinds[id].key
    b:SetSize(BOX.size, BOX.size)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", PAD + BOX.x + x, -(PANE_Y + y))
    b.bagItem.icon:SetTexture(cell.icon or QUESTION_MARK)
    b.bagItem.icon:SetDesaturated(hidden)
    b.bagItem.icon:SetAlpha(hidden and 0.35 or 1)
    b.cross:SetShown(hidden)
    b.count:SetText(hidden and "" or cell.countText)
    b:Show()
    -- A line where the next kind starts.
    if k > 1 and bags.kinds[id] ~= bags.kinds[bags.all[k - 1]] then
      marks = marks + 1
      row.kinds[marks] = row.kinds[marks] or Style.Rect(row, C.faint, "OVERLAY")
      local mark = row.kinds[marks]
      mark:SetSize(1, BOX.size)
      mark:ClearAllPoints()
      mark:SetPoint("TOPLEFT", x - math.ceil((BOX.step - BOX.size) / 2), -y)
      mark:Show()
    end
  end
  for i = used + 1, #bagIcons do bagIcons[i]:Hide() end
  for i = marks + 1, #row.kinds do row.kinds[i]:Hide() end
  bagScroll:SetView(bagOffset, fit, lines, row:GetHeight())
  -- Right below the Reagent Bar, then the settings (or those at the right).
  local y = PANE_Y + row:GetHeight() + BOX.gap
  Tab.bagReagents.Show(PAD + BOX.x, y, Tab.SNACKS_W - 2 * BOX.x, PANE_Y + paneH)
  local reagentRow = Tab.bagReagents.row
  if reagentRow:IsShown() then y = y + reagentRow:GetHeight() + BOX.gap + 2 elseif Tab.bagShows then Tab.bagShows = nil end
  Tab.bagSettings:SetPoint("TOPLEFT", Tab.bagBeside and PAD + Tab.SNACKS_W + Tab.BESIDE_GAP or PAD - 12, -(Tab.bagBeside and PANE_Y or y))
  Tab.bagSettings.Fill(Tab.bagShows ~= nil)
  local crossedOut = #bags.all - #bags.shown
  Tab.ShowBarPanel() -- none here
  bagCount:SetText(#bags.shown .. (on and " on the Bar" or " for the Bar") .. (crossedOut > 0 and (", " .. crossedOut .. " hidden") or ""))
end

-- Conditions --------------------------------------------------------------------------------

local Places = OmnyForever.Places

-- Bind to the unique Setup name so a reorder or selection change can never
-- write into another Setup while the picker is open.
local function currentPlace(setup)
  if view ~= "setups" or onBags or not rulesPane:IsShown() then return end
  local current = setups()[Tab.Selected()]
  if current and current.name == setup.name then return current.conditions.Place end
end

local function changePlace(setup, entry, addOnly)
  local cond = currentPlace(setup)
  if not cond then return end
  for _, name in ipairs(cond.values or {}) do
    if Places.SameValue(Conditions.PlaceEntry(name), entry) then
      if not addOnly then ns.App.ToggleValue(Tab.Selected(), "Place", name) end
      return false
    end
  end
  local name = entry.names and entry.names[1] or entry.text or entry.name
  local id = entry.id or entry.instanceID or entry.mapID
  if not name or name == "" then name = id and tostring(id) end
  if not name then return end
  ns.App.ToggleValue(Tab.Selected(), "Place", name)
  return true
end

local picker = OmnyForever.NewZonePicker(Style, {
  frameName = "SnackBarZonePicker",
  title = function(setup) return setup.name end,
  world = ns.Game.World,
  condition = function(setup)
    local cond = currentPlace(setup)
    if not cond then return end
    local values = {}
    for _, name in ipairs(cond.values or {}) do values[#values + 1] = Conditions.PlaceEntry(name) end
    return { values = values }
  end,
  toggle = changePlace,
  add = function(setup, entry) return changePlace(setup, entry, true) end,
  edited = function() Tab.Refresh() end,
})

local editor = OmnyForever.NewConditionsEditor(Style, {
  model = Conditions,
  entry = Conditions.PlaceEntry,
  -- The sets the game knows now, and any the Condition names that is gone.
  options = function()
    local names, seen = {}, {}
    local function add(name)
      if not seen[name] then seen[name] = true; names[#names + 1] = name end
    end
    for _, set in ipairs(ns.Game.EquipmentSets()) do add(set.name) end
    local s = setups()[Tab.Selected()]
    local cond = s and s.conditions.EquipmentSet
    for _, name in ipairs(cond and cond.values or {}) do add(name) end
    return names
  end,
  setState = function(block, state) ns.App.SetBlock(Tab.Selected(), block, state) end,
  toggle = function(block, value) ns.App.ToggleValue(Tab.Selected(), block, value) end,
  edited = function() Tab.Refresh() end,
  openPlaces = function()
    picker.OpenZonePicker(setups()[Tab.Selected()])
    -- Beside the Bars it opens over them, so that the Places stay in sight.
    local zones = _G.SnackBarZonePicker
    zones:ClearAllPoints()
    if Tab.beside then zones:SetPoint("TOPRIGHT", rulesPane, "TOPLEFT", -Tab.BESIDE_GAP / 2, PANE_Y + HEAD_H - 8)
    else zones:SetPoint("TOPRIGHT", page, "TOPRIGHT", -13, -8) end
  end,
  closePlaces = function() picker.CloseZonePicker() end,
})

local function createConditions()
  editor.Build(rulesPane)
  editor.view:SetPoint("TOPLEFT")
  picker.BuildZonePicker(page)
end

local function showConditions()
  if not rulesPane:IsShown() then return end
  local s = setups()[Tab.Selected()]
  local editable = s ~= nil and not s.default
  editor.view:SetShown(editable)
  if editable then editor.Refresh(tostring(ns.Game.Character()) .. "/" .. s.name, s.conditions) end
end

-- Layout -----------------------------------------------------------------------------------

-- Takes the page's size (at least 838 x 489) and sizes the panes.
-- Extra width and height go to the Conditions and the tables.
local function takeSize(w, h)
  W = math.max(MIN_W, tonumber(w) or 0)
  H = math.max(MIN_H, tonumber(h) or 0)
  paneW, paneH = W - LEFT_W - 2 * PAD, H - HEAD_H - PANE_Y - 10
  snacksPane:SetSize(Tab.SNACKS_W, paneH)
  local left = Tab.SNACKS_W + Tab.BESIDE_GAP
  Tab.beside = paneW - left >= Tab.BESIDE_MIN
  Tab.rulesW = math.min(Tab.beside and paneW - left or paneW, 700)
  Tab.rulesEdge:SetShown(Tab.beside)
  rulesPane:SetPoint("TOPLEFT", PAD + (Tab.beside and left or 0), -PANE_Y)
  rulesPane:SetSize(Tab.rulesW, paneH)
  worthPane:SetSize(math.min(paneW, 700), paneH)
end

-- The parts of the page that follow its size. Each returns whether other rows
-- fit than before, so that its content has to be filled in anew.
function Tab.LayoutWorth()
  local w, lineH = math.min(paneW, 700) - 8, clamp(math.floor((paneH - 74) / WORTH_FIT), 15, 20)
  local fit = math.floor((paneH - 74) / lineH)
  local other = worthTable.w ~= w or worthTable.rowH ~= lineH or worthTable.fit ~= fit
  worthTable.w = w
  if other then layoutWorth(worthTable, w, lineH, fit) end
  return other
end

function Tab.PageSize() return W, H end -- for tests/smoke.lua

-- The box of the bags with so many lines of icons.
function Tab.BagHeight(lines) return math.max(BOX.least, lines * BOX.step - (BOX.step - BOX.size)) + 2 * BOX.top end

-- Smaller icons until all of them fit, then as many lines as do.
function Tab.LayoutBags()
  local lines, size, beside = bagLines, BOX.size, Tab.bagBeside
  Tab.bagBeside = paneW >= Tab.SNACKS_W + Tab.BESIDE_GAP + Tab.BAG_W
  local h = paneH
  if not Tab.bagBeside then h = h - Tab.BAG_H - 2 end
  if #ns.App.ReagentRows(0) > 0 then h = h - TILE - 2 * BOX.top - BOX.gap end
  h = h - BOX.gap
  local need = math.max(1, math.ceil(#ns.App.BagSnacks().all / LINE))
  for s = TILE, 26, -1 do
    BOX.size, BOX.step = s, s + (s == TILE and GAP or 4)
    if Tab.BagHeight(need) <= h then break end
  end
  bagLines = need
  while bagLines > 1 and Tab.BagHeight(bagLines) > h do bagLines = bagLines - 1 end
  bagIntro:SetWidth(Tab.SNACKS_W)
  bagScroll:SetPoint("TOPLEFT", PAD + Tab.SNACKS_W - BOX.x + 3, -PANE_Y)
  return lines ~= bagLines or size ~= BOX.size or beside ~= Tab.bagBeside
end

-- Lays the whole tab out for a page of w x h and shows it anew.
local function layout(w, h)
  if not page then return end
  takeSize(w, h)
  addArea.bar = nil -- the picker finds its place anew
  Tab.LayoutWorth()
  editor.Resize(Tab.rulesW, paneH)
  Tab.LayoutBags()
  ns.SettingsTab.Layout(W, H - HEAD_H)
  ns.Shop.Layout(W, H - HEAD_H)
  Tab.Refresh()
end

-- While the Hub's corner is dragged a new size comes with every frame. To lay out
-- and read everything anew (layout) is too much for each frame, so only what is on
-- screen follows, filled in anew only when other rows fit, from what was read at the
-- start of the drag (ns.App.Still). The whole tab is laid out once the mouse lets go.
function Tab.Follow(w, h)
  local beside = Tab.beside
  takeSize(w, h)
  if view == "shop" then
    if ns.Shop.Layout(W, H - HEAD_H) then ns.Shop.Refresh() end
  elseif view == "settings" then ns.SettingsTab.Layout(W)
  elseif onBags then
    if Tab.LayoutBags() then showBagView() end
  else
    Tab.FitHead()
    if beside ~= Tab.beside then showSetup() end
    if mode == "worth" and Tab.LayoutWorth() then showWorth(worthTable) end
    if rulesPane:IsShown() then
      editor.Resize(Tab.rulesW, paneH)
      showConditions()
    end
  end
end

-- The Hub's resize callback.
function Tab.Resize(w, h)
  if not (ns.Game.LeftButtonDown() and page:IsVisible()) then
    Tab.dragged = nil
    return layout(w, h)
  end
  Tab.dragged = Tab.dragged or { read = {} }
  Tab.dragged.w, Tab.dragged.h = w, h
  ns.App.Still(Tab.dragged.read, Tab.Follow, w, h)
end

-- Each frame: has the mouse let go of the corner?
function Tab.Settle()
  local size = Tab.dragged
  if not size or ns.Game.LeftButtonDown() then return end
  Tab.dragged = nil
  layout(size.w, size.h)
end

-- Refresh / Build ------------------------------------------------------------------------

-- The question before something is deleted (as BetaCarrot asks before a
-- Situation goes): a dark layer over the page with `verb` and Cancel.
local confirm
function Tab.Ask(question, note, verb, onYes)
  if not confirm then
    confirm = CreateFrame("Button", "SnackBarDeleteConfirm", page)
    confirm:SetAllPoints()
    confirm:SetFrameStrata("DIALOG")
    confirm:EnableMouse(true)
    confirm:EnableMouseWheel(true)
    confirm:SetScript("OnMouseWheel", function() end) -- the lists below it stay put
    Style.Fill(confirm, { 0, 0, 0, 0.55 })
    local box = CreateFrame("Frame", nil, confirm)
    box:SetSize(380, 118)
    box:SetPoint("CENTER")
    box:EnableMouse(true)
    Style.Fill(box, C.panel)
    Style.Border(box, C.popupLine, "OVERLAY")
    confirm.question = Style.Text(box, "GameFontHighlight")
    confirm.question:SetPoint("TOPLEFT", 18, -18)
    confirm.question:SetPoint("TOPRIGHT", -18, -18)
    confirm.question:SetJustifyH("LEFT")
    confirm.question:SetWordWrap(false)
    confirm.note = Style.Text(box, "GameFontDisableSmall", C.dim)
    confirm.note:SetPoint("TOPLEFT", confirm.question, "BOTTOMLEFT", 0, -8)
    confirm.note:SetWidth(344)
    confirm.note:SetJustifyH("LEFT")
    local cancel = Style.Button(box, "Cancel", 72, 22, function() confirm:Hide() end)
    cancel:SetPoint("BOTTOMRIGHT", -18, 14)
    confirm.delete = Style.Button(box, "Delete", 72, 22, function()
      confirm:Hide()
      confirm.onYes()
    end)
    confirm.delete:SetPoint("RIGHT", cancel, "LEFT", -6, 0)
    confirm.delete.label:SetTextColor(C.empty[1], C.empty[2], C.empty[3])
  end
  confirm.question:SetText(question)
  confirm.note:SetText(note)
  confirm.delete.label:SetText(verb)
  confirm.onYes = onYes
  confirm:Show()
end

-- Keeps the Setup's name (unique per character), not its index: /snack preset
-- may put another Setup on top while the question is open.
function Tab.AskDelete(i)
  renameBox:ClearFocus() -- a rename still open is taken first
  picker.CloseZonePicker()
  local s = i and setups()[i]
  if not s then return end
  local name = s.name
  Tab.Ask("Delete the Setup \"" .. name .. "\"?", "Its Snacks, Conditions and own Wants are gone with it.", "Delete", function()
    local k = setupIndex(name)
    if k and ns.App.DeleteSetup(k) then select(nil) end
  end)
end

-- Keeps the Setup by its name too: the Conditions may switch to another meanwhile.
function Tab.AskRemoveBar(n)
  renameBox:ClearFocus()
  if Tab.barNameBox then Tab.barNameBox:ClearFocus() end
  local i = Tab.Selected()
  local count, name = ns.App.Bars(i), setups()[i].name
  if n > count or count < 2 then return end
  local to, several = ns.App.RemovedTo(n, i)
  if not to then return ns.App.RemoveBar(n, i) end -- says why it stays
  Tab.Ask("Remove " .. ns.App.BarName(n, i) .. "?", several and "Its Snacks move to the other Bars, where there is room." or "Its Snacks move to "
    .. (n == 1 and (ns.App.BarName(2, i) .. ", which is the first Bar then.") or (ns.App.BarName(1, i) .. ".")), "Remove", function()
    local k = setupIndex(name)
    if k and ns.App.Bars(k) == count then ns.App.RemoveBar(n, k) end -- /snack bars may have changed them meanwhile
  end)
end

local SUB_TABS = { { "setups", "Setups", 80 }, { "shop", "Shopping", 110 }, { "settings", "Settings", 80 } }

-- Shows sub-tab `key` (SUB_TABS), also before the tab was built.
function Tab.Show(key)
  Tab.Dismiss()
  if page then -- a number still being typed is kept
    ns.Shop.Commit()
    ns.ReagentTab.Commit()
    barMenu:Close()
  end
  view = "setups"
  for _, v in ipairs(SUB_TABS) do if v[1] == key then view = key end end
  if view == "shop" then ns.Shop.Open() end
  Tab.Refresh()
end

-- The search box of the picker, brought on screen (What's New links to it).
function Tab.ShowSearch()
  Tab.Dismiss()
  onBags, mode, picked = false, "snacks", nil
  for n = ns.App.Bars(Tab.Selected()), 1, -1 do -- the first Bar with room
    if not ns.App.BarFull(n, Tab.Selected()) then adding = n end
  end
  Tab.Show("setups")
  return adding and input or snacksPane -- every Bar is full: the Bars
end

-- "On the Bar: <Setup> (always | automatic)", in Bag Mode what is crossed
-- out: the Hub's status. What is to buy stands on the Shopping button.
function Tab.BarState()
  if ns.App.BagMode() then
    local bags = ns.App.BagSnacks()
    local crossedOut = #bags.all - #bags.shown
    return "On the Bar: |cff2ec4b6everything in my bags|r" .. (crossedOut > 0 and (" (" .. crossedOut .. " hidden)") or "")
  end
  local s = setups()[ns.App.active]
  return "On the Bar: |cff2ec4b6" .. (s and s.name or "?") .. "|r" .. (ns.App.Pinned() and " (always)" or " (automatic)")
end

-- Shows the sub-tab chosen as things are now, while the tab is shown (the
-- page's OnShow catches up on changes made meanwhile).
function Tab.Refresh()
  if not (page and page:IsVisible()) then return end
  for key, frame in pairs(views) do frame:SetShown(key == view) end
  for key, b in pairs(viewButtons) do b:SetActive(key == view) end
  local missing = ns.App.ShoppingCount()
  viewButtons.shop.count:SetText(missing > 0 and tostring(missing) or "")
  ns.Strip.SyncAnchor()
  ns.Bar.SyncAnchors() -- Move... is about the Setup open here
  if OmnyForever.RefreshHubContext then OmnyForever.RefreshHubContext() end
  -- The zone picker stays open only over the Conditions it was opened for.
  local open = setups()[Tab.Selected()]
  local rules = view == "setups" and not onBags and (mode == "rules" or Tab.beside and mode == "snacks") and open and open.name
  if not rules or rules ~= Tab.rulesOf then picker.CloseZonePicker() end
  Tab.rulesOf = rules
  if view == "shop" then return ns.Shop.Refresh() end
  if view == "settings" then return ns.SettingsTab.Refresh() end
  showLeft()
  detail:SetShown(not onBags)
  bagsPane:SetShown(onBags)
  if onBags then return showBagView() end
  showSetup()
  hideWorthTip()
  if mode ~= "snacks" then Tab.ShowBarPanel() end
  if mode == "worth" then showWorth(worthTable)
  elseif mode == "snacks" then showSnacks() end
  if rulesPane:IsShown() then
    showConditions()
    picker.RefreshZonePicker()
  end
end

-- Builds the Module Tab into `p` (OmnyForever.RegisterModule's `tab`; once).
function Tab.Build(p)
  page = p
  Style.Fill(page, C.panel)
  if not view then view, onBags = "setups", ns.App.BagMode() end
  local x = PAD
  for _, v in ipairs(SUB_TABS) do
    local b = Style.ViewButton(page, v[2], v[3], 22)
    b:SetPoint("TOPLEFT", x, -6)
    b:SetScript("OnClick", function() Tab.Show(v[1]) end)
    viewButtons[v[1]] = b
    x = x + v[3] + 4
    local frame = CreateFrame("Frame", nil, page)
    frame:SetPoint("TOPLEFT", 0, -HEAD_H)
    frame:SetPoint("BOTTOMRIGHT")
    views[v[1]] = frame
  end
  local count = Style.Text(viewButtons.shop, "GameFontNormalSmall", C.warn) -- how many Snacks are to buy
  count:SetPoint("LEFT", viewButtons.shop.label, "RIGHT", 5, 0)
  viewButtons.shop.count = count
  viewButtons.shop.label:ClearAllPoints()
  viewButtons.shop.label:SetPoint("CENTER", -8, 1)
  local rule = Style.Rect(page, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", 0, -(HEAD_H - 1))
  rule:SetPoint("TOPRIGHT", 0, -(HEAD_H - 1))
  rule:SetHeight(1)

  Tab.host = views.setups -- for UI/Popups.lua
  ns.SettingsTab.Build(views.settings)
  ns.Shop.Build(views.shop)
  createDrag()
  createLeft()
  createDetail()
  createSnacks()
  worthTable = createWorth(worthPane, "", true)
  createAdd()
  createBagView()
  createConditions()
  barMenu = Style.Menu(views.setups)
  Tab.barMenu = barMenu -- for tests/smoke.lua

  -- An item dragged from the bags and let go over a Setup is added.
  local function drop()
    if view ~= "setups" or onBags then return end
    if ns.Game.CursorItem() then ns.App.Drop(adding or 1) else Tab.ClosePopups() end
  end
  page:EnableMouse(true)
  page:SetScript("OnReceiveDrag", drop)
  page:SetScript("OnMouseUp", drop)
  page:SetScript("OnShow", Tab.Refresh)
  page:SetScript("OnHide", function()
    ns.Shop.Commit()
    ns.ReagentTab.Commit()
    picker.CloseZonePicker()
    barMenu:Close()
    Tab.Dismiss()
    if confirm then confirm:Hide() end -- not left open for the next visit
  end)
  -- The counts and times run while they are shown.
  local waited = 0
  page:SetScript("OnUpdate", function(_, elapsed)
    Tab.Settle()
    waited = waited + elapsed
    if waited < 1 then return end
    waited = 0
    if view ~= "setups" then return end
    if onBags then showBagView() elseif mode == "snacks" then showSnacks() end
  end)

  -- The Hub says how big the page is: after the build and whenever it is resized.
  page.OmnyResize = Tab.Resize
  layout(MIN_W, MIN_H)
end

-- The Minimap Button tooltip section: each Snack on the Bar with its count and
-- Buff (at most TIP_LINES; in Bag Mode there can be more, the last line says how many).
local TIP_LINES = 12
function Tab.Tooltip(tip)
  local list = ns.App.List()
  local all = ns.App.Setups()
  if ns.App.BagMode() then
    tip:AddLine("Everything in my bags", C.dim[1], C.dim[2], C.dim[3])
    if #list == 0 then
      tip:AddLine("Nothing for the Bar in your bags", C.dim[1], C.dim[2], C.dim[3])
      return
    end
  elseif #all > 1 then
    local s = all[ns.App.active]
    tip:AddLine("Setup: " .. (s and s.name or "?") .. (ns.App.Pinned() and " (always)" or ""), C.dim[1], C.dim[2], C.dim[3])
  end
  if #list == 0 then
    tip:AddLine("No Snacks tracked", C.dim[1], C.dim[2], C.dim[3])
    return
  end
  for i, id in ipairs(list) do
    if i > TIP_LINES then
      tip:AddLine("and " .. (#list - TIP_LINES) .. " more on the Bar", C.dim[1], C.dim[2], C.dim[3])
      break
    end
    local cell = ns.App.Cell(id)
    local color = cell.stock == "empty" and C.empty or ((cell.stock == "low" or cell.expiring) and C.warn or C.text)
    tip:AddLine((cell.name or ("item " .. id)) .. ": " .. ns.App.Line(id), color[1], color[2], color[3])
  end
end
