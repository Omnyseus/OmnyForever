-- LootBoss: its Module Tab in the Omny Forever Hub. Top row: the "Reminder"
-- switch (on by default), the "Collect data" switch (off by default)
-- and, only while collecting, a Bosses | Log switch on the right (the last
-- choice kept per account). Bosses: the boss list (UI/BossList.lua); it fills
-- the tab while not collecting. Log (v0.1): what is collected (number of Log
-- Lines, since when), Select all, Refresh and Clear log (asks with a second
-- click), a note box and the Export, read-only text to copy out with Ctrl+C.
-- Also the Minimap Button tooltip section.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAGE_W, PAGE_H = OmnyForever.PAGE_W, OmnyForever.PAGE_H -- the Hub's page area (838 x 489), published by the Core
local PAD = 16
local VIEW_TOP = 42 -- below the top row and its rule
local ROW_Y = -PAD + 4 -- the top row
local REMINDER_W = 110 -- the top row's room for the "Reminder" switch
local BOX_TOP = VIEW_TOP + 66
local BOX_W, BOX_H = PAGE_W - 2 * PAD, PAGE_H - BOX_TOP - 8

local page, statusText, exportBox, scroll, clearButton, noteBox
local bossesView, logView, viewButtons, collectSwitch, reminderSwitch
local exportText = ""
local clearArmed = false

-- Log view ------------------------------------------------------------------------------

local function status()
  local count = ns.App.Count()
  if count == 0 then return "Nothing logged yet. Run dungeons; boss kills and loot are logged by themselves." end
  local first = ns.App.First()
  local since = first and first:match("^(%S+ %S+)") or "?"
  return count .. " lines logged since " .. since .. "."
end

-- Fills the Export with the Log as it is now.
local function fillExport()
  exportText = ns.App.ExportText()
  exportBox:SetText(exportText)
  scroll:SetVerticalScroll(0)
end

local function setClearArmed(armed)
  clearArmed = armed
  clearButton.label:SetText(armed and "Sure? Clear" or "Clear log")
end

local function addNote()
  if ns.App.Note(noteBox:GetText()) then
    noteBox:SetText("")
    fillExport()
  end
  noteBox:ClearFocus()
end

local function createNote()
  local box = CreateFrame("EditBox", nil, logView)
  box:SetSize(BOX_W - 90, 22)
  box:SetPoint("TOPLEFT", PAD, -VIEW_TOP - 30)
  box:SetAutoFocus(false)
  box:SetFontObject(GameFontHighlightSmall)
  box:SetTextInsets(6, 6, 0, 0)
  box:SetMaxLetters(200)
  Style.Fill(box, C.panel)
  Style.Border(box, C.line)
  box:SetScript("OnEnterPressed", addNote)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local placeholder = Style.Text(box, "GameFontDisableSmall", C.faint)
  placeholder:SetPoint("LEFT", 6, 0)
  placeholder:SetText("Note for the log, e.g. \"forgot to loot the last boss\"")
  box:SetScript("OnTextChanged", function(self) placeholder:SetShown((self:GetText() or "") == "") end)
  noteBox = box
  local add = Style.Button(logView, "Add note", 84, 22, addNote)
  add:SetPoint("LEFT", box, "RIGHT", 6, 0)
end

-- The Export: a read-only multi-line box in a scroll frame (mouse wheel).
local function createExport()
  local holder = CreateFrame("Frame", nil, logView)
  holder:SetSize(BOX_W, BOX_H)
  holder:SetPoint("TOPLEFT", PAD, -BOX_TOP)
  Style.Fill(holder, C.panel)
  Style.Border(holder, C.line)

  scroll = CreateFrame("ScrollFrame", nil, holder)
  scroll:SetPoint("TOPLEFT", 6, -6)
  scroll:SetPoint("BOTTOMRIGHT", -6, 6)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local range = self:GetVerticalScrollRange() or 0
    local offset = math.max(0, math.min(range, self:GetVerticalScroll() - delta * 60))
    self:SetVerticalScroll(offset)
  end)

  local box = CreateFrame("EditBox", nil, scroll)
  box:SetMultiLine(true)
  box:SetAutoFocus(false)
  box:SetFontObject(GameFontHighlightSmall)
  box:SetWidth(BOX_W - 12)
  box:SetMaxLetters(0)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  -- Read-only: typing puts the Export back.
  box:SetScript("OnTextChanged", function(self, userInput)
    if userInput then self:SetText(exportText) end
  end)
  scroll:SetScrollChild(box)
  exportBox = box
end

local function createLogView()
  logView = CreateFrame("Frame", nil, page)
  logView:SetAllPoints()
  statusText = Style.Text(logView, "GameFontHighlightSmall", C.text)
  statusText:SetPoint("TOPLEFT", PAD, -VIEW_TOP - 4)
  statusText:SetWidth(BOX_W - 250)
  statusText:SetJustifyH("LEFT")

  clearButton = Style.Button(logView, "Clear log", 76, 20, function()
    if clearArmed then
      ns.App.Clear()
      setClearArmed(false)
      fillExport()
    else
      setClearArmed(true)
    end
  end)
  clearButton:SetPoint("TOPRIGHT", -PAD, -VIEW_TOP)
  local refresh = Style.Button(logView, "Refresh", 64, 20, function() setClearArmed(false); fillExport() end)
  refresh:SetPoint("RIGHT", clearButton, "LEFT", -6, 0)
  local select = Style.Button(logView, "Select all", 76, 20, function()
    setClearArmed(false)
    fillExport()
    exportBox:SetFocus()
    exportBox:HighlightText()
  end)
  select:SetPoint("RIGHT", refresh, "LEFT", -6, 0)

  createNote()
  local hint = Style.Text(logView, "GameFontDisableSmall", C.faint)
  hint:SetPoint("TOPLEFT", PAD, -VIEW_TOP - 56)
  hint:SetText("Select all, then Ctrl+C, and paste it into the chat with Claude.")
  createExport()
  -- Showing the Log view: a fresh Export, Clear log not armed.
  logView:SetScript("OnShow", function()
    setClearArmed(false)
    statusText:SetText(status())
    fillExport()
  end)
end

-- The top row ----------------------------------------------------------------------------

local VIEWS = { "Bosses", "Log" }

-- A switch's tooltip: its name, then lines of explanation.
local function switchTooltip(switch, title, lines)
  switch:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title, 1, 1, 1)
    for _, line in ipairs(lines) do GameTooltip:AddLine(line, 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
  end)
  switch:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- "Reminder": the first switch of the row. Its clickable area ends after its
-- label (70 px past the knob), short of "Collect data" at REMINDER_W.
local function createReminderSwitch()
  reminderSwitch = Style.Switch(page, "Reminder", function(on) ns.App.SetReminder(on) end)
  reminderSwitch:SetPoint("TOPLEFT", PAD, ROW_Y - 1)
  reminderSwitch:SetHitRectInsets(0, -70, -3, -3)
  switchTooltip(reminderSwitch, "Reminder", {
    "After a kill of a boss that has not paid its Real today: a Hint once you are out of combat, an Alert window 30 s later.",
    "Not for bosses marked \"pays no Real\", nor outside 5-player dungeons.",
  })
end

-- "Collect data": a switch after the room for "Reminder". Its clickable area
-- ends after its label (Style.Switch's reaches 180 px past the knob), so the
-- switches of the row do not cover each other.
local function createCollectSwitch()
  collectSwitch = Style.Switch(page, "Collect data", function(on) ns.App.SetCollecting(on) end)
  collectSwitch:SetPoint("TOPLEFT", PAD + REMINDER_W, ROW_Y - 1)
  collectSwitch:SetHitRectInsets(0, -82, -3, -3)
  switchTooltip(collectSwitch, "Collect data", {
    "Logs boss kills, loot windows and Reals for an Export.", "Turning it off keeps the log until Clear log.",
  })
end

-- Bosses | Log on the right of the row (only while collecting): one flat
-- button per view, the chosen one in the accent with an accent line under it.
local function createViewSwitch()
  local rule = Style.Rect(page, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", PAD, -VIEW_TOP + 8)
  rule:SetPoint("TOPRIGHT", -PAD, -VIEW_TOP + 8)
  rule:SetHeight(1)
  viewButtons = {}
  local x = -PAD - 64 * (#VIEWS - 1)
  for _, view in ipairs(VIEWS) do
    local b = CreateFrame("Button", nil, page)
    b:SetSize(60, 18)
    b:SetPoint("TOPRIGHT", x, ROW_Y)
    Style.Highlight(b)
    b.label = Style.Text(b, "GameFontNormalSmall", C.dim)
    b.label:SetPoint("CENTER")
    b.label:SetText(view)
    b.mark = Style.Rect(b, C.accent)
    b.mark:SetPoint("BOTTOMLEFT")
    b.mark:SetPoint("BOTTOMRIGHT")
    b.mark:SetHeight(2)
    b:SetScript("OnClick", function()
      ns.App.SetView(view)
      Tab.Refresh()
    end)
    viewButtons[view] = b
    x = x + 64
  end
end

local function showSwitches(chosen)
  local collecting = ns.App.Collecting()
  reminderSwitch:SetOn(ns.App.ReminderOn())
  collectSwitch:SetOn(collecting)
  for view, b in pairs(viewButtons) do
    b:SetShown(collecting)
    local color = view == chosen and C.accent or C.dim
    b.label:SetTextColor(color[1], color[2], color[3])
    b.mark:SetShown(view == chosen)
  end
end

-- Shows the chosen view while the tab is shown (the page's OnShow catches up
-- on changes made meanwhile).
function Tab.Refresh()
  if not (page and page:IsVisible()) then return end
  local view = ns.App.View()
  showSwitches(view)
  bossesView:SetShown(view == "Bosses")
  logView:SetShown(view == "Log")
  if view == "Bosses" then
    ns.BossList.Refresh()
  else
    statusText:SetText(status())
  end
end

-- Builds the Module Tab into `p`, the empty page below the Hub's tab row
-- (OmnyForever.RegisterModule's `tab`; called once, the first time it shows).
function Tab.Build(p)
  page = p
  createReminderSwitch()
  createCollectSwitch()
  createViewSwitch()
  bossesView = ns.BossList.Build(page, PAD, -VIEW_TOP, PAGE_W - 2 * PAD, PAGE_H - VIEW_TOP - 8)
  createLogView()
  -- Both hidden until Refresh shows the chosen one (its OnShow fills it).
  bossesView:Hide()
  logView:Hide()
  -- The tab opens (the Hub on it, or its tab clicked; here the first time):
  -- the dungeon the player is in expands in the boss list (not on a
  -- Bosses | Log switch).
  local function opened()
    ns.App.TabShown()
    Tab.Refresh()
  end
  p:SetScript("OnShow", opened)
  opened()
end

-- The Minimap Button tooltip section: the Reals today and, inside a
-- dungeon, its Bosses still open today.
function Tab.Tooltip(tooltip)
  tooltip:AddLine("Reals today: " .. ns.App.RealsToday(), C.text[1], C.text[2], C.text[3])
  local dungeon, open = ns.App.OpenHere()
  if dungeon then
    if #open == 0 then
      tooltip:AddLine("Nothing open in " .. dungeon .. ".", C.dim[1], C.dim[2], C.dim[3])
    else
      tooltip:AddLine("Open in " .. dungeon .. ":", C.dim[1], C.dim[2], C.dim[3])
      for _, boss in ipairs(open) do
        tooltip:AddLine("  " .. boss.name .. (boss.status == "unknown" and " (?)" or ""), C.text[1], C.text[2], C.text[3])
      end
    end
  end
  if ns.App.Collecting() then
    tooltip:AddLine("Collecting: " .. ns.App.Count() .. " lines logged", C.faint[1], C.faint[2], C.faint[3])
  end
end
