-- BetaCarrot: its Module Tab in the Omny Forever Hub (approved variant C,
-- ticket 03). Left: the Situations in the player's Priority order with an
-- active dot and the number of assigned slots (200 px, scrolls with the mouse
-- wheel), below it "+ New" and "+ Preset (n)" (a menu of the deleted Presets).
-- Right: the selected Situation's heading (click it or "Rename" to rename it
-- inline: Enter saves, Esc cancels) with Up / Down (Reset while the order is
-- not the default), on the right "Rename" / "Delete" (a confirm popup inside
-- the Hub; Open World: a FIXED tag instead), the generated hint, and two
-- sub-views: Gear (the Equipment
-- Slots in two columns; click a slot to pick an item, right-click for
-- Unchanged) and Conditions (UI/Conditions.lua, with the zone picker of
-- UI/ZonePicker.lua). The chosen sub-view stays when switching Situations.
-- Bottom: the Situations active right now (or Paused) and the Paused switch.
local _, ns = ...

local UI = ns.UI or {}
ns.UI = UI

local Style = UI.Style
local C = Style.COLOR
local Slots = ns.Slots

local PAGE_W, PAGE_H = OmnyForever.PAGE_W, OmnyForever.PAGE_H -- the Hub's page area (838 x 489), from the Core
local FOOT_H, SIDE_W = 34, 200
local SIDE_ROW_H = 26
local SIDE_FOOT_H = 40 -- below the list: "+ New" / "+ Preset"
local SIDE_ROWS = math.floor((PAGE_H - FOOT_H - SIDE_FOOT_H - 8) / SIDE_ROW_H) -- 15 rows visible
local MAIN_W = PAGE_W - SIDE_W
local CONTENT_TOP = 96
local SLOT_SIZE = 36
local PICKER_ROWS, PICKER_ROW_H = 12, 24
local MENU_ROW_H = 32 -- a row of the "+ Preset" menu
local HEADING_MAX = 300 -- px; a wider name is cut, so Up / Down / Reset stay left of Rename / Delete
local OPEN_WORLD = "OpenWorld"

-- Empty paper-doll icon per Equipment Slot, shown for Unchanged.
local UNCHANGED_ICON = {
  [1] = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Head",
  [10] = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Hands",
  [8] = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Feet",
  [16] = "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand",
  [17] = "Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand",
  [13] = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket",
  [14] = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket",
}

local DOT_ON = "Interface\\FriendsFrame\\StatusIcon-Online"
local DOT_OFF = "Interface\\FriendsFrame\\StatusIcon-Offline"

local page, picker -- page: the Module Tab frame the Hub hands to UI.BuildTab; picker: the item picker
local presetMenu   -- the "+ Preset" menu (over a click catcher covering the page)
local confirm      -- the Delete popup (over a shade covering the page)
local selected = "Mounted"
local view = "gear"  -- "gear" | "conditions", kept when switching Situations
local listOffset = 0 -- first Situation shown in the scrolled list
local sideRows = {}  -- the visible rows of the list
local renaming = false -- the heading is the inline rename box
local togglePresetMenu -- below the list's "+ Preset" button

local function assignmentOf(situation)
  return ns.App.db.assignments[situation]
end

local function nameOf(situation)
  return ns.Situations.Labels({ situation }, ns.App.db)[1]
end

local function isActive(situation)
  local result = ns.App.result
  if not result then return false end
  for _, key in ipairs(result.active) do if key == situation then return true end end
  return false
end

local function count(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

-- An edit took place: re-evaluate at once (swaps follow); Evaluate redraws
-- the tab (UI.Refresh).
function UI.Edited()
  ns.App.Evaluate()
end

-- Tooltip ---------------------------------------------------------------------

local function showSlotTooltip(owner, itemID, slot)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if itemID then
    GameTooltip:SetItemByID(itemID)
  else
    GameTooltip:AddLine("Unchanged")
    if slot == Slots.MAIN_HAND and ns.Situations.KeepsFishingPole(ns.App.db, selected) then
      GameTooltip:AddLine("Keeps the fishing pole you hold.", 1, 1, 1, true)
    else
      GameTooltip:AddLine("Leaves this Equipment Slot to the Situation with the next lower Priority.", 1, 1, 1, true)
    end
  end
  if slot then
    GameTooltip:AddLine(nameOf(selected) .. " - " .. Slots.LABEL[slot], C.dim[1], C.dim[2], C.dim[3])
    GameTooltip:AddLine("Click: choose item   Right-click: Unchanged", C.faint[1], C.faint[2], C.faint[3])
  end
  GameTooltip:Show()
end

local function showTextTooltip(owner, title, text)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(title)
  GameTooltip:AddLine(text, 1, 1, 1, true)
  GameTooltip:Show()
end

-- Item picker -------------------------------------------------------------------

local function setSlot(slot, itemID)
  ns.Settings.SetSlot(ns.App.db, selected, slot, itemID)
  if picker then picker:Hide() end
  UI.Edited()
end

local function fillPicker()
  for i, row in ipairs(picker.rows) do
    local entry = picker.entries[i + picker.offset]
    if entry then
      row.itemID = entry.itemID
      row.item:SetItem(entry.itemID, UNCHANGED_ICON[picker.slot])
      row.label:SetText(entry.name)
      local q = entry.itemID and Style.QUALITY[ns.WoW.ItemQuality(entry.itemID) or 1] or C.dim
      row.label:SetTextColor(q[1], q[2], q[3])
      row.check:SetShown(entry.itemID == assignmentOf(selected)[picker.slot])
      row:Show()
    else
      row:Hide()
    end
  end
end

local function createPicker()
  picker = CreateFrame("Frame", "BetaCarrotItemPicker", page)
  picker:SetFrameStrata("DIALOG")
  picker:SetWidth(250)
  picker:EnableMouse(true)
  picker:EnableMouseWheel(true)
  picker:Hide()
  Style.Fill(picker, C.panel)
  Style.Border(picker, C.line)
  picker.rows, picker.offset = {}, 0
  for i = 1, PICKER_ROWS do
    local row = CreateFrame("Button", nil, picker)
    row:SetSize(238, PICKER_ROW_H)
    row:SetPoint("TOPLEFT", 6, -6 - (i - 1) * PICKER_ROW_H)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    hl:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.15)
    hl:SetAllPoints()
    row.item = Style.ItemButton(row, 20)
    row.item:SetPoint("LEFT", 2, 0)
    row.item:EnableMouse(false)
    row.label = Style.Text(row, "GameFontHighlightSmall")
    row.label:SetPoint("LEFT", row.item, "RIGHT", 8, 0)
    row.label:SetPoint("RIGHT", -20, 0)
    row.label:SetJustifyH("LEFT")
    row.check = Style.Rect(row, C.accent, "OVERLAY")
    row.check:SetSize(6, 6)
    row.check:SetPoint("RIGHT", -8, 0)
    row:SetScript("OnClick", function(self) setSlot(picker.slot, self.itemID) end)
    row:SetScript("OnEnter", function(self) showSlotTooltip(self, self.itemID) end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    picker.rows[i] = row
  end
  picker:SetScript("OnMouseWheel", function(self, delta)
    local maxOffset = math.max(0, #self.entries - PICKER_ROWS)
    self.offset = math.min(maxOffset, math.max(0, self.offset - delta))
    fillPicker()
  end)
end

local function openPicker(button)
  if picker:IsShown() and picker.slot == button.slot then picker:Hide(); return end
  picker.slot, picker.offset = button.slot, 0
  picker.entries = { { itemID = nil, name = "Unchanged" } }
  for _, item in ipairs(ns.WoW.ItemsFor(button.slot)) do picker.entries[#picker.entries + 1] = item end
  picker:SetHeight(12 + math.min(PICKER_ROWS, #picker.entries) * PICKER_ROW_H)
  picker:ClearAllPoints()
  picker:SetPoint("TOPLEFT", button, "TOPRIGHT", 6, 0)
  picker:SetClampedToScreen(true)
  fillPicker()
  picker:Show()
end

-- Situation list ------------------------------------------------------------------

local function indexOf(list, value)
  for i, v in ipairs(list) do if v == value then return i end end
  return nil
end

-- Scrolls the list so the selected Situation is in view.
local function showSelected()
  local at = indexOf(ns.App.db.order, selected)
  if not at then return end
  if at <= listOffset then listOffset = at - 1
  elseif at > listOffset + SIDE_ROWS then listOffset = at - SIDE_ROWS end
end

-- Rename (inline in the heading) ------------------------------------------------------

-- Ends renaming without redrawing; `save` keeps the typed name unless
-- Settings refuses it (empty, taken or too long: the old name stays).
-- Returns whether a rename was open (the caller redraws).
local function endRename(save)
  if not renaming then return false end
  renaming = false
  local box = page.renameBox
  local text = box:GetText() or ""
  box:ClearFocus() -- its OnEditFocusLost finds renaming over
  box:Hide()
  if save then ns.Settings.RenameSituation(ns.App.db, selected, text) end
  return true
end

local function finishRename(save)
  if endRename(save) then UI.RefreshTab() end
end

-- Opens the rename box on the selected Situation's name (not Open World);
-- focusRename puts the cursor into it once it is shown.
local function openRename()
  if not ns.App.db.situations[selected] then return false end
  renaming = true
  page.renameBox:SetText(nameOf(selected))
  return true
end

local function focusRename()
  page.renameBox:SetFocus()
  page.renameBox:HighlightText()
end

local function startRename()
  if renaming or not openRename() then return end
  UI.RefreshTab()
  focusRename()
end

-- Closes what floats over the page: the item picker, the zone picker and the
-- "+ Preset" menu.
local function closePopups()
  if picker then picker:Hide() end
  UI.CloseZonePicker()
  if presetMenu then presetMenu.catcher:Hide() end
end

local function moveSelected(delta)
  local renamed = endRename(true)
  if ns.Settings.MoveSituation(ns.App.db, selected, delta) then
    showSelected()
    UI.Edited()
  elseif renamed then
    UI.RefreshTab()
  end
end

local function resetOrder()
  endRename(true)
  ns.Settings.ResetOrder(ns.App.db)
  showSelected()
  UI.Edited()
end

local function selectSituation(situation)
  local renamed = endRename(true)
  if situation == selected then -- keeps an open picker
    if renamed then UI.RefreshTab() end
    return
  end
  selected = situation
  closePopups()
  showSelected()
  UI.RefreshTab()
end

-- "+ New": an own Situation on top, selected, the Conditions sub-view open
-- and its name in the rename box.
local function newSituation()
  endRename(true)
  closePopups()
  selected = ns.Settings.CreateSituation(ns.App.db)
  view = "conditions"
  showSelected()
  openRename()
  UI.Edited()
  focusRename()
end

-- A deleted Preset back from the "+ Preset" menu, selected.
local function addPreset(key)
  closePopups()
  if not ns.Settings.AddPreset(ns.App.db, key) then return end
  selected = key
  showSelected()
  UI.Edited()
end

local function askDelete()
  endRename(true)
  closePopups()
  local db = ns.App.db
  if not db.situations[selected] then UI.RefreshTab(); return end
  local question, detail = ns.Editor.DeleteQuestion(db.situations[selected], count(db.assignments[selected]))
  confirm.key = selected
  confirm.question:SetText(question)
  confirm.detail:SetText(detail)
  UI.RefreshTab()
  confirm:Show()
end

-- Deletes the Situation the popup asked about; the one that takes its place
-- in the list is selected.
local function doDelete()
  confirm:Hide()
  local db = ns.App.db
  local at = indexOf(db.order, confirm.key)
  if not at or not ns.Settings.DeleteSituation(db, confirm.key) then return end
  selected = db.order[math.min(at, #db.order)]
  showSelected()
  UI.Edited()
end

local function scrollList(delta)
  local maxOffset = math.max(0, #ns.App.db.order - SIDE_ROWS)
  listOffset = math.max(0, math.min(maxOffset, listOffset - delta))
  UI.RefreshTab()
end

local function createSidebar(body)
  local side = CreateFrame("Frame", nil, body)
  side:SetPoint("TOPLEFT")
  side:SetPoint("BOTTOMLEFT")
  side:SetWidth(SIDE_W)
  side:EnableMouseWheel(true)
  side:SetScript("OnMouseWheel", function(_, delta) scrollList(delta) end)
  Style.Fill(side, C.panel)
  local edge = Style.Rect(side, C.line, "BORDER")
  edge:SetPoint("TOPRIGHT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetWidth(1)
  UI.sideRows = sideRows -- for tests/smoke.lua

  for i = 1, SIDE_ROWS do
    local row = CreateFrame("Button", nil, side)
    row:SetSize(SIDE_W - 1, SIDE_ROW_H)
    row:SetPoint("TOPLEFT", 0, -8 - (i - 1) * SIDE_ROW_H)
    row.selectedBg = Style.Rect(row, { C.accent[1], C.accent[2], C.accent[3], 0.16 }, "BACKGROUND")
    row.selectedBg:SetAllPoints()
    row.bar = Style.Rect(row, C.accent, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", 0, -4); row.bar:SetPoint("BOTTOMLEFT", 0, 4); row.bar:SetWidth(3)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    hl:SetVertexColor(1, 1, 1, 0.05)
    hl:SetAllPoints()
    row.number = Style.Text(row, "GameFontDisableSmall", C.faint)
    row.number:SetPoint("LEFT", 8, 0)
    row.number:SetWidth(18)
    row.number:SetJustifyH("RIGHT")
    row.dot = row:CreateTexture(nil, "ARTWORK")
    row.dot:SetSize(12, 12)
    row.dot:SetPoint("LEFT", row.number, "RIGHT", 7, 0)
    row.count = Style.Text(row, "GameFontDisableSmall", C.faint)
    row.count:SetPoint("RIGHT", -10, 0)
    row.label = Style.Text(row, "GameFontHighlight")
    row.label:SetPoint("LEFT", row.dot, "RIGHT", 7, 0)
    row.label:SetPoint("RIGHT", row.count, "LEFT", -4, 0) -- a long own name is cut
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", function(self) if self.key then selectSituation(self.key) end end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta) scrollList(delta) end)
    sideRows[i] = row
  end

  local footLine = Style.Rect(side, C.line, "BORDER")
  footLine:SetPoint("BOTTOMLEFT", 0, SIDE_FOOT_H); footLine:SetPoint("BOTTOMRIGHT", -1, SIDE_FOOT_H); footLine:SetHeight(1)
  local w = math.floor((SIDE_W - 1 - 20 - 6) / 2)
  page.newButton = Style.Button(side, "+ New", w, 22, newSituation)
  page.newButton:SetPoint("BOTTOMLEFT", 10, 9)
  page.newButton:SetScript("OnEnter", function(self)
    showTextTooltip(self, "New Situation", "Goes to the top of the Priority and starts without Conditions:"
      .. " never active until it has one.")
  end)
  page.newButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.presetButton = Style.Button(side, "+ Preset", w, 22, function() togglePresetMenu() end)
  page.presetButton:SetPoint("LEFT", page.newButton, "RIGHT", 6, 0)
  page.presetButton:SetScript("OnEnter", function(self)
    local none = #ns.Settings.DeletedPresets(ns.App.db) == 0
    showTextTooltip(self, "Add a Preset again", none and "No Preset is deleted."
      or "Brings back a deleted Preset with its Preset Conditions and empty gear, at its default place in the Priority.")
  end)
  page.presetButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- "+ Preset" menu -------------------------------------------------------------------

local function presetMenuRow(i)
  local row = presetMenu.rows[i]
  if row then return row end
  row = CreateFrame("Button", nil, presetMenu)
  row:SetSize(presetMenu.w - 2, MENU_ROW_H)
  row:SetPoint("TOPLEFT", 1, -1 - (i - 1) * MENU_ROW_H)
  Style.Highlight(row, 0.12)
  row.name = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.name:SetPoint("TOPLEFT", 10, -5)
  row.note = Style.Text(row, "GameFontDisableSmall", C.faint)
  row.note:SetPoint("BOTTOMLEFT", 10, 5)
  row.note:SetText("Back with its Preset Conditions, empty gear")
  row:SetScript("OnClick", function(self) addPreset(self.key) end)
  presetMenu.rows[i] = row
  return row
end

-- One row per deleted Preset, in the Default Priority.
local function fillPresetMenu()
  local keys = ns.Settings.DeletedPresets(ns.App.db)
  for i, key in ipairs(keys) do
    local row = presetMenuRow(i)
    row.key = key
    row.name:SetText(ns.Situations.PRESETS[key].name)
    row:Show()
  end
  for i = #keys + 1, #presetMenu.rows do presetMenu.rows[i]:Hide() end
  presetMenu:SetHeight(2 + #keys * MENU_ROW_H)
  return #keys
end

togglePresetMenu = function()
  local renamed = endRename(true)
  if presetMenu.catcher:IsShown() then presetMenu.catcher:Hide()
  else
    closePopups()
    if fillPresetMenu() > 0 then presetMenu.catcher:Show() end
  end
  if renamed then UI.RefreshTab() end
end

-- The menu sits on a catcher covering the page: a click beside the menu
-- (the "+ Preset" button included) closes it.
local function createPresetMenu()
  local catcher = CreateFrame("Button", nil, page)
  catcher:SetAllPoints()
  catcher:SetFrameStrata("DIALOG")
  catcher:EnableMouse(true)
  catcher:SetScript("OnClick", function(self) self:Hide() end)
  catcher:Hide()
  presetMenu = CreateFrame("Frame", "BetaCarrotPresetMenu", catcher)
  presetMenu.w = 240
  presetMenu:SetWidth(presetMenu.w)
  presetMenu:SetPoint("BOTTOMLEFT", page.presetButton, "TOPLEFT", 0, 4)
  presetMenu:EnableMouse(true)
  Style.Fill(presetMenu, C.panel)
  Style.Border(presetMenu, C.popupLine, "OVERLAY")
  presetMenu.catcher, presetMenu.rows = catcher, {}
  page.presetMenu = presetMenu -- for tests/smoke.lua
end

-- Delete popup -----------------------------------------------------------------------

-- A shade over the whole page (it takes the clicks and the mouse wheel; the
-- pickers and the menu on the same strata are closed first) with the question.
local function createConfirm()
  confirm = CreateFrame("Button", "BetaCarrotDeleteConfirm", page)
  confirm:SetAllPoints()
  confirm:SetFrameStrata("DIALOG")
  confirm:EnableMouse(true)
  confirm:EnableMouseWheel(true)
  confirm:SetScript("OnMouseWheel", function() end)
  confirm:Hide()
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
  confirm.detail = Style.Text(box, "GameFontDisableSmall", C.dim)
  confirm.detail:SetPoint("TOPLEFT", confirm.question, "BOTTOMLEFT", 0, -8)
  confirm.detail:SetWidth(344)
  confirm.detail:SetJustifyH("LEFT")
  confirm.cancel = Style.Button(box, "Cancel", 72, 22, function() confirm:Hide() end)
  confirm.cancel:SetPoint("BOTTOMRIGHT", -18, 14)
  confirm.delete = Style.Button(box, "Delete", 72, 22, doDelete)
  confirm.delete:SetPoint("RIGHT", confirm.cancel, "LEFT", -6, 0)
  confirm.delete.label:SetTextColor(C.bad[1], C.bad[2], C.bad[3])
end

local function refreshSidebar(db)
  local maxOffset = math.max(0, #db.order - SIDE_ROWS)
  listOffset = math.min(listOffset, maxOffset)
  for i, row in ipairs(sideRows) do
    local position = i + listOffset
    local situation = db.order[position]
    row.key = situation
    row:SetShown(situation ~= nil)
    if situation then
      local isSelected = situation == selected
      local active = isActive(situation)
      row.number:SetText(position)
      row.label:SetText(nameOf(situation))
      row.selectedBg:SetShown(isSelected)
      row.bar:SetShown(isSelected)
      row.dot:SetTexture(active and DOT_ON or DOT_OFF)
      local c = (isSelected or active) and C.text or C.dim
      row.label:SetTextColor(c[1], c[2], c[3])
      local n = count(db.assignments[situation])
      row.count:SetText(n > 0 and n or "")
    end
  end
end

local function refreshSideFoot(db)
  local deleted = #ns.Settings.DeletedPresets(db)
  page.presetButton.label:SetText(ns.Editor.PresetButtonLabel(deleted))
  page.presetButton:SetEnabled(deleted > 0)
  page.presetButton:SetAlpha(deleted > 0 and 1 or 0.35)
  if presetMenu.catcher:IsShown() and fillPresetMenu() == 0 then presetMenu.catcher:Hide() end
end

-- Heading, hint, sub-view tabs ------------------------------------------------------

local function setView(v)
  endRename(true)
  view = v
  if picker then picker:Hide() end
  if v == "gear" then UI.CloseZonePicker() end
  UI.RefreshTab()
end

-- The inline rename box: Enter saves, Esc cancels, a click elsewhere saves.
local function createRenameBox(row)
  local box = CreateFrame("EditBox", nil, row)
  box:SetSize(230, 24)
  box:SetPoint("LEFT", -7, 0)
  box:SetAutoFocus(false)
  box:SetFontObject(GameFontHighlightLarge)
  box:SetTextInsets(6, 6, 0, 0)
  box:SetMaxLetters(ns.Settings.NAME_MAX)
  box:Hide()
  Style.Fill(box, C.input)
  Style.Border(box, C.accent)
  box:SetScript("OnEnterPressed", function() finishRename(true) end)
  box:SetScript("OnEscapePressed", function() finishRename(false) end)
  box:SetScript("OnEditFocusLost", function() finishRename(true) end)
  box:SetScript("OnEnter", function(self)
    showTextTooltip(self, "Rename", "Enter: save   Esc: cancel. An empty or taken name keeps the old one.")
  end)
  box:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.renameBox = box
end

local function createHeading(main)
  local row = CreateFrame("Frame", nil, main)
  row:SetPoint("TOPLEFT", 20, -12)
  row:SetPoint("TOPRIGHT", -16, -12)
  row:SetHeight(26)
  page.heading = Style.Text(row, "GameFontHighlightLarge")
  page.heading:SetPoint("LEFT")
  page.heading:SetWordWrap(false)
  page.headingMeasure = Style.Text(row, "GameFontHighlightLarge") -- never width-bound: the name's full width
  page.headingMeasure:SetPoint("LEFT")
  page.headingMeasure:SetAlpha(0)
  page.headingButton = CreateFrame("Button", nil, row) -- a click on the name renames it
  page.headingButton:SetAllPoints(page.heading)
  page.headingButton:SetScript("OnClick", startRename)
  page.headingButton:SetScript("OnEnter", function(self) showTextTooltip(self, "Rename", "Click to rename.") end)
  page.headingButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  createRenameBox(row)
  -- Priority: move the selected Situation up or down (Open World stays last).
  local HIGHER = "A higher Situation wins every Equipment Slot it does not leave Unchanged."
  page.moveUp = Style.Button(main, "Up", 38, 18, function() moveSelected(-1) end)
  page.moveUp:SetScript("OnEnter", function(self) showTextTooltip(self, "Higher Priority", HIGHER) end)
  page.moveUp:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.moveDown = Style.Button(main, "Down", 44, 18, function() moveSelected(1) end)
  page.moveDown:SetPoint("LEFT", page.moveUp, "RIGHT", 4, 0)
  page.moveDown:SetScript("OnEnter", function(self) showTextTooltip(self, "Lower Priority", HIGHER) end)
  page.moveDown:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.resetOrder = Style.Button(main, "Reset", 44, 18, resetOrder)
  page.resetOrder:SetScript("OnEnter", function(self)
    showTextTooltip(self, "Reset Priority", "Puts the Presets back into the default order. Own Situations stay on top.")
  end)
  page.resetOrder:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Right of the heading row: Rename / Delete, or FIXED for Open World.
  page.deleteButton = Style.Button(row, "Delete", 52, 18, askDelete)
  page.deleteButton:SetPoint("RIGHT")
  page.deleteButton:SetScript("OnEnter", function(self)
    showTextTooltip(self, "Delete", "Asks first. The Situation, its gear and its place in the Priority are gone.")
  end)
  page.deleteButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.renameButton = Style.Button(row, "Rename", 58, 18, startRename)
  page.renameButton:SetPoint("RIGHT", page.deleteButton, "LEFT", -4, 0)
  local tag = CreateFrame("Frame", nil, row)
  tag:SetSize(44, 18)
  tag:SetPoint("RIGHT")
  tag:EnableMouse(true)
  Style.Border(tag, C.line)
  tag.text = Style.Text(tag, "GameFontDisableSmall", C.dim)
  tag.text:SetPoint("CENTER")
  tag.text:SetText("FIXED")
  tag:SetScript("OnEnter", function(self)
    showTextTooltip(self, "Open World", "Open World cannot be renamed, moved or deleted.")
  end)
  tag:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.fixedTag = tag

  page.hint = Style.Text(main, "GameFontDisableSmall", C.dim)
  page.hint:SetPoint("TOPLEFT", 20, -42)
  page.hint:SetWidth(MAIN_W - 40)
  page.hint:SetJustifyH("LEFT")
  page.hint:SetWordWrap(false)
end

local function createSubTab(main, v, label, x)
  local b = CreateFrame("Button", nil, main)
  b:SetHeight(26)
  b:SetPoint("TOPLEFT", x, -62)
  Style.Highlight(b, 0.06)
  b.label = Style.Text(b, "GameFontHighlightSmall", C.dim)
  b.label:SetPoint("LEFT", 14, 0)
  b.label:SetText(label)
  b.badge = Style.Text(b, "GameFontDisableSmall", C.faint)
  b.badge:SetPoint("LEFT", b.label, "RIGHT", 5, 0)
  b.underline = Style.Rect(b, C.accent, "OVERLAY")
  b.underline:SetPoint("BOTTOMLEFT", 6, 0); b.underline:SetPoint("BOTTOMRIGHT", -6, 0); b.underline:SetHeight(2)
  b:SetWidth(#label * 6 + 48)
  b:SetScript("OnClick", function() setView(v) end)
  return b
end

local function createSubTabs(main)
  page.subTabs = {}
  page.subTabs.gear = createSubTab(main, "gear", "Gear", 20)
  page.subTabs.conditions = createSubTab(main, "conditions", "Conditions", 20 + 2 + 72)
  local rule = Style.Rect(main, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", 20, -88)
  rule:SetSize(MAIN_W - 40, 1)
end

-- Gear sub-view ------------------------------------------------------------------

local function createSlot(parent, slot)
  local button = Style.ItemButton(parent, SLOT_SIZE)
  button.slot = slot
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then setSlot(self.slot, nil) else openPicker(self) end
  end)
  button:SetScript("OnEnter", function(self) showSlotTooltip(self, assignmentOf(selected)[self.slot], self.slot) end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local caption = Style.Text(parent, "GameFontDisableSmall", C.dim)
  caption:SetText(Slots.LABEL[slot]:upper())
  caption:SetPoint("BOTTOMLEFT", button, "RIGHT", 9, 1)
  local name = Style.Text(parent, "GameFontHighlightSmall")
  name:SetWidth(200)
  name:SetPoint("TOPLEFT", button, "RIGHT", 9, -1)
  name:SetJustifyH("LEFT")
  page.slots[slot] = { button = button, name = name }
  return button
end

local function createGear(content, w)
  page.gear = CreateFrame("Frame", nil, content)
  page.gear:SetAllPoints()
  -- Two columns: armor on the left, weapons and trinkets on the right.
  local COLUMNS = {
    { x = 0, title = "ARMOR", slots = { Slots.HEAD, Slots.HANDS, Slots.FEET } },
    { x = w / 2, title = "WEAPONS & TRINKETS", slots = { Slots.MAIN_HAND, Slots.OFF_HAND, Slots.TRINKET_1, Slots.TRINKET_2 } },
  }
  for _, column in ipairs(COLUMNS) do
    local header = Style.Text(page.gear, "GameFontDisableSmall", C.faint)
    header:SetPoint("TOPLEFT", column.x, 0)
    header:SetText(column.title)
    local rule = Style.Rect(page.gear, C.line, "BORDER")
    rule:SetPoint("TOPLEFT", column.x, -14)
    rule:SetSize(w / 2 - 16, 1)
    for row, slot in ipairs(column.slots) do
      createSlot(page.gear, slot):SetPoint("TOPLEFT", column.x, -24 - (row - 1) * 50)
    end
  end
  local note = Style.Text(page.gear, "GameFontDisableSmall", C.faint)
  note:SetPoint("TOPLEFT", 0, -24 - 4 * 50)
  note:SetText("Empty slots are Unchanged: the Situation with the next lower Priority decides them.")
end

local function createMain(body)
  local main = CreateFrame("Frame", nil, body)
  main:SetPoint("TOPLEFT", SIDE_W, 0)
  main:SetPoint("BOTTOMRIGHT")
  createHeading(main)
  createSubTabs(main)
  local content = CreateFrame("Frame", nil, main)
  content:SetPoint("TOPLEFT", 20, -CONTENT_TOP)
  content:SetPoint("BOTTOMRIGHT", -12, 6)
  local contentW = MAIN_W - 20 - 12
  createGear(content, contentW - 20)
  page.conditionsView = CreateFrame("Frame", nil, content)
  page.conditionsView:SetAllPoints()
  UI.BuildConditions(page.conditionsView, contentW)
end

-- Footer ----------------------------------------------------------------------------

local function createFooter()
  local foot = CreateFrame("Frame", nil, page)
  foot:SetPoint("BOTTOMLEFT"); foot:SetPoint("BOTTOMRIGHT"); foot:SetHeight(FOOT_H)
  page.footFill = Style.Fill(foot, C.panel)
  local footLine = Style.Rect(foot, C.line, "BORDER")
  footLine:SetPoint("TOPLEFT"); footLine:SetPoint("TOPRIGHT"); footLine:SetHeight(1)
  -- On = Paused: BetaCarrot stays loaded but swaps nothing (no reload).
  page.pausedSwitch = Style.Switch(foot, "Paused", function(on) ns.App.SetPaused(on) end)
  page.pausedSwitch:SetPoint("RIGHT", -58, 0)
  page.pausedSwitch:SetHitRectInsets(0, -44, -3, -3) -- the label, not beyond the Hub
  page.pausedSwitch:SetScript("OnEnter", function(self)
    showTextTooltip(self, "Paused", "BetaCarrot keeps detecting Situations but swaps nothing. Takes effect at once.")
  end)
  page.pausedSwitch:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.activeText = Style.Text(foot, "GameFontHighlightSmall", C.dim)
  page.activeText:SetPoint("LEFT", 14, 0)
  page.activeText:SetPoint("RIGHT", page.pausedSwitch, "LEFT", -16, 0)
  page.activeText:SetJustifyH("LEFT")
  page.activeText:SetWordWrap(false)
end

-- Builds the Module Tab into `p`, the empty page below the Hub's tab row
-- (OmnyForever.RegisterModule's `tab`; called once, the first time it shows).
function UI.BuildTab(p)
  page = p
  UI.page = page -- for tests/smoke.lua
  page.slots = {} -- [slot] = { button, name }
  page:SetScript("OnShow", UI.RefreshTab)
  page:SetScript("OnHide", function()
    endRename(true)
    closePopups()
    confirm:Hide()
  end)
  createFooter()
  local body = CreateFrame("Frame", nil, page)
  body:SetPoint("TOPLEFT")
  body:SetPoint("BOTTOMRIGHT", 0, FOOT_H)
  createSidebar(body)
  createMain(body)
  createPicker()
  UI.BuildZonePicker(page)
  createPresetMenu()
  createConfirm()
end

local function hex(c)
  return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

-- Footer text: the Situations active now (and a Pending Swap), led by a red
-- "Paused" while BetaCarrot is Paused.
local function activeLine()
  local result = ns.App.result
  local line = ns.App.db.paused and (hex(C.paused) .. "Paused|r   ") or ""
  if not result then return line end
  local accent = hex(C.accentSoft)
  local parts = {}
  for _, label in ipairs(ns.Situations.Labels(result.active, ns.App.db)) do parts[#parts + 1] = accent .. label .. "|r" end
  line = line .. "Active now: " .. table.concat(parts, " > ")
  if result.pending then line = line .. "   |cffffb066Pending Swap|r" end
  local kept = {}
  for _, slot in ipairs(ns.Slots.ORDER) do
    if result.handOverrides and result.handOverrides[slot] then kept[#kept + 1] = ns.Slots.LABEL[slot] end
  end
  if #kept > 0 then line = line .. "   |cffffd100By hand: " .. table.concat(kept, ", ") .. "|r" end
  return line
end

local function refreshHeading(db)
  local name = nameOf(selected)
  page.heading:SetText(name)
  page.headingMeasure:SetText(name)
  local w = page.headingMeasure:GetStringWidth()
  page.heading:SetWidth(math.min(math.ceil((type(w) == "number" and w > 0) and w or #name * 9) + 2, HEADING_MAX))
  local editable = db.situations[selected] ~= nil -- everything but Open World
  page.heading:SetShown(not renaming)
  page.renameBox:SetShown(renaming)
  page.headingButton:SetShown(editable and not renaming)
  page.renameButton:SetShown(editable)
  page.deleteButton:SetShown(editable)
  page.fixedTag:SetShown(not editable)
  page.moveUp:ClearAllPoints()
  page.moveUp:SetPoint("LEFT", renaming and page.renameBox or page.heading, "RIGHT", renaming and 6 or 12, 0)
  local position = indexOf(db.order, selected) or 0
  local movable = selected ~= OPEN_WORLD
  page.moveUp:SetShown(movable)
  page.moveDown:SetShown(movable)
  page.moveUp:SetEnabled(position > 1)
  page.moveUp:SetAlpha(position > 1 and 1 or 0.35)
  page.moveDown:SetEnabled(position < #db.order - 1)
  page.moveDown:SetAlpha(position < #db.order - 1 and 1 or 0.35)
  page.resetOrder:ClearAllPoints()
  page.resetOrder:SetPoint("LEFT", movable and page.moveDown or page.heading, "RIGHT", movable and 4 or 12, 0)
  page.resetOrder:SetShown(not ns.Settings.IsDefaultOrder(db))
  local hint, never = ns.Editor.Hint(db.situations[selected], selected)
  page.hint:SetText(hint)
  local c = never and C.accentSoft or C.dim
  page.hint:SetTextColor(c[1], c[2], c[3])
end

local function refreshSubTabs(db)
  local situation = db.situations[selected]
  local badges = {
    gear = count(db.assignments[selected]),
    conditions = situation and count(situation.conditions) or 0,
  }
  for v, tab in pairs(page.subTabs) do
    local on = v == view
    local c = on and C.text or C.dim
    tab.label:SetTextColor(c[1], c[2], c[3])
    tab.underline:SetShown(on)
    tab.badge:SetText(badges[v] > 0 and badges[v] or "")
  end
end

local function refreshGear(db)
  local assignment = db.assignments[selected]
  for slot, w in pairs(page.slots) do
    local itemID = assignment[slot]
    w.button:SetItem(itemID, UNCHANGED_ICON[slot])
    if itemID then
      local q = Style.QUALITY[ns.WoW.ItemQuality(itemID) or 1] or Style.QUALITY[1]
      w.name:SetText(ns.WoW.ItemName(itemID))
      w.name:SetTextColor(q[1], q[2], q[3])
    else
      w.name:SetText("Unchanged")
      w.name:SetTextColor(C.faint[1], C.faint[2], C.faint[3])
    end
  end
end

function UI.RefreshTab()
  local db = ns.App.db
  if not page or not page:IsVisible() or not db then return end
  -- The selected Situation may be gone (deleted); fall back to the top one.
  if not indexOf(db.order, selected) then
    endRename(false)
    selected = db.order[1]; listOffset = 0
  end
  refreshSidebar(db)
  refreshSideFoot(db)
  refreshHeading(db)
  refreshSubTabs(db)
  page.gear:SetShown(view == "gear")
  page.conditionsView:SetShown(view == "conditions")
  if view == "gear" then refreshGear(db) else UI.RefreshConditions(selected) end
  page.pausedSwitch:SetOn(db.paused)
  local fill = db.paused and C.pausedFoot or C.panel
  page.footFill:SetVertexColor(fill[1], fill[2], fill[3], fill[4] or 1)
  page.activeText:SetText(activeLine())
  if picker:IsShown() then fillPicker() end
  UI.RefreshZonePicker()
end

function UI.Init()
  UI.InitPendingNotice()
  UI.Refresh()
end

function UI.Refresh()
  UI.RefreshPendingNotice()
  UI.RefreshTab()
end
