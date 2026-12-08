-- BetaCarrot: the zone picker, a window over the right side of the Module Tab
-- for the selected Situation's Place Condition (approved prototype). Title
-- "Place: <Situation>", a search box (enUS, deDE, ID), the Zone List in
-- collapsible groups with ticked counts ("Your entries" on top: typed and
-- current entries, click to remove), and a footer with "Add current zone",
-- the manual entry (name or number; Add or Enter) and a one-line message.
-- Closes with x, Esc in its boxes (Esc elsewhere closes the whole Hub),
-- selecting another Situation, the Gear sub-view or the page hiding.
local _, ns = ...

local UI = ns.UI

local Style = UI.Style
local C = Style.COLOR
local Editor = ns.Editor

local W, H = 316, 460
local TITLE_H, LIST_TOP, FOOT_H = 30, 66, 84
local ROW_H = 22
local ROWS = math.floor((H - LIST_TOP - FOOT_H - 4) / ROW_H) -- 13

local picker
local key             -- the Situation whose Place Condition is edited
local search = ""
local collapsed = {}  -- [group key] = true (kept until the next reload)
local offset = 0
local message = ""
local shownRows = {}  -- PickerRows of the last fill

local function db() return ns.App.db end

local function placeCondition()
  local situation = key and db() and db().situations[key]
  return situation and situation.conditions.Place
end

local function setMessage(text)
  message = text or ""
  picker.message:SetText(message)
end

-- The list -------------------------------------------------------------------------------

local function fill()
  local condition = placeCondition()
  if not condition then return end
  shownRows = Editor.PickerRows(condition.values, search, collapsed)
  offset = math.max(0, math.min(offset, #shownRows - ROWS))
  for i, row in ipairs(picker.rows) do
    local data = shownRows[i + offset]
    row.data = data
    row:SetShown(data ~= nil)
    if data then
      local header = data.kind == "group"
      local none = data.kind == "none"
      row.tick:SetShown(not header and not none)
      row.label:ClearAllPoints()
      row.label:SetPoint("LEFT", (header or none) and 6 or 28, 0)
      local color = (header or none) and C.faint or C.text
      row.label:SetTextColor(color[1], color[2], color[3])
      row.other:SetText("")
      row.right:SetText("")
      if header then
        local sign = data.key == "Own" and "" or (data.open and "- " or "+ ")
        row.label:SetText(sign .. data.name:upper())
        row.right:SetText(data.count > 0 and data.count or "")
        row.right:SetTextColor(C.accentSoft[1], C.accentSoft[2], C.accentSoft[3])
      elseif none then
        row.label:SetText("Nothing in the list. Add it by name or number below.")
      else
        row.mark:SetShown(data.kind == "own" or data.ticked)
        row.label:SetText(data.kind == "own" and data.label or data.entry.names[1])
        row.other:SetText(data.other or "")
        row.right:SetText(data.kind == "own" and data.tag or data.id)
        row.right:SetTextColor(C.faint[1], C.faint[2], C.faint[3])
      end
    end
  end
end

local function clickRow(row)
  local data = row.data
  if not data or data.kind == "none" then return end
  if data.kind == "group" then
    if data.key ~= "Own" and not search:match("%S") then collapsed[data.key] = not collapsed[data.key] end
    fill()
    return
  end
  ns.Settings.ToggleValue(db(), key, "Place", data.entry)
  setMessage("")
  UI.Edited()
end

local function rowTooltip(row)
  local data = row.data
  if not data or (data.kind ~= "own" and data.kind ~= "entry") then return end
  local lines = Editor.EntryDetail(data.entry)
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine(lines[1])
  GameTooltip:AddLine(lines[2], 1, 1, 1, true)
  local ticked = data.kind == "own" or data.ticked
  GameTooltip:AddLine(ticked and "Click to remove" or "Click to add", C.faint[1], C.faint[2], C.faint[3])
  GameTooltip:Show()
end

local function createRow(i)
  local row = CreateFrame("Button", nil, picker)
  row:SetSize(W - 8, ROW_H)
  row:SetPoint("TOPLEFT", 4, -LIST_TOP - (i - 1) * ROW_H)
  Style.Highlight(row, 0.15)
  row.tick = CreateFrame("Frame", nil, row)
  row.tick:SetSize(14, 14)
  row.tick:SetPoint("LEFT", 6, 0)
  Style.Fill(row.tick, C.panel)
  Style.Border(row.tick, C.track)
  row.mark = Style.Rect(row.tick, C.accent, "OVERLAY")
  row.mark:SetPoint("TOPLEFT", 3, -3)
  row.mark:SetPoint("BOTTOMRIGHT", -3, 3)
  row.label = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.label:SetJustifyH("LEFT")
  row.other = Style.Text(row, "GameFontDisableSmall", C.faint)
  row.right = Style.Text(row, "GameFontDisableSmall", C.faint)
  row.right:SetPoint("RIGHT", -6, 0)
  row.other:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
  row.other:SetPoint("RIGHT", row.right, "LEFT", -6, 0) -- a long deDE name is cut, not drawn over the ID
  row.other:SetJustifyH("LEFT")
  row.other:SetWordWrap(false)
  row:SetScript("OnClick", clickRow)
  row:SetScript("OnEnter", rowTooltip)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

-- Boxes ------------------------------------------------------------------------------------

local function box(parent, w, h, placeholderText, maxLetters)
  local b = CreateFrame("EditBox", nil, parent)
  b:SetSize(w, h)
  b:SetAutoFocus(false)
  b:SetFontObject(GameFontHighlightSmall)
  b:SetTextInsets(6, 6, 0, 0)
  b:SetMaxLetters(maxLetters)
  Style.Fill(b, C.input)
  Style.Border(b, C.line)
  local placeholder = Style.Text(b, "GameFontDisableSmall", C.faint)
  placeholder:SetPoint("LEFT", 6, 0)
  placeholder:SetText(placeholderText)
  b.placeholder = placeholder
  b:SetScript("OnEscapePressed", function() UI.CloseZonePicker() end)
  return b
end

-- Adds `entry` (typed as `text`, or nil for "Add current zone") and says what happened.
local function add(text, entry)
  local added = ns.Settings.AddPlace(db(), key, entry)
  if added == nil then UI.CloseZonePicker(); return end
  setMessage(Editor.AddedMessage(text, entry, added))
  UI.Edited()
end

local function addTyped()
  local text = (picker.manual:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local entry = ns.Conditions.EntryFromText(text, ns.ZoneList.ENTRIES)
  if not entry then return end
  picker.manual:SetText("")
  add(text, entry)
end

local function addCurrent()
  add(nil, ns.Conditions.EntryFromWorld(ns.WoW.World(), ns.ZoneList.ENTRIES))
end

local function hereText()
  local world = ns.WoW.World()
  local zone, sub = world.zoneText or "?", world.subZoneText
  return "You are in " .. zone .. ((sub and sub ~= "" and sub ~= zone) and (" (" .. sub .. ")") or "")
end

local function createFooter()
  local line = Style.Rect(picker, C.line, "BORDER")
  line:SetPoint("BOTTOMLEFT", 0, FOOT_H); line:SetPoint("BOTTOMRIGHT", 0, FOOT_H); line:SetHeight(1)
  picker.addCurrent = Style.Button(picker, "Add current zone", 104, 20, addCurrent)
  picker.addCurrent:SetPoint("BOTTOMLEFT", 8, FOOT_H - 28)
  picker.addCurrent:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Add current zone")
    GameTooltip:AddLine("Ticks the Zone List entry where you stand; a zone the list does not know is added"
      .. " with its map ID, instance ID and name.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  picker.addCurrent:SetScript("OnLeave", function() GameTooltip:Hide() end)
  picker.here = Style.Text(picker, "GameFontDisableSmall", C.dim)
  picker.here:SetPoint("LEFT", picker.addCurrent, "RIGHT", 8, 0)
  picker.here:SetPoint("RIGHT", picker, "RIGHT", -8, 0)
  picker.here:SetJustifyH("LEFT")
  picker.here:SetWordWrap(false)
  picker.manual = box(picker, W - 16 - 50, 22, "Name or number, e.g. Booty Bay or 1446", 60)
  picker.manual:SetPoint("BOTTOMLEFT", 8, FOOT_H - 56)
  picker.manual:SetScript("OnEnterPressed", addTyped)
  picker.manual:SetScript("OnTextChanged", function(self)
    self.placeholder:SetShown((self:GetText() or "") == "")
  end)
  picker.addTyped = Style.Button(picker, "Add", 44, 22, addTyped)
  picker.addTyped:SetPoint("LEFT", picker.manual, "RIGHT", 6, 0)
  picker.message = Style.Text(picker, "GameFontDisableSmall", C.accentSoft)
  picker.message:SetPoint("BOTTOMLEFT", 8, 8)
  picker.message:SetPoint("BOTTOMRIGHT", -8, 8)
  picker.message:SetJustifyH("LEFT")
  picker.message:SetWordWrap(false)
end

-- Builds the window into the Module Tab's page; called once by UI.BuildTab.
function UI.BuildZonePicker(page)
  picker = CreateFrame("Frame", "BetaCarrotZonePicker", page)
  picker:SetFrameStrata("DIALOG")
  picker:SetSize(W, H)
  picker:SetPoint("TOPRIGHT", page, "TOPRIGHT", -13, -8)
  picker:EnableMouse(true)
  picker:EnableMouseWheel(true)
  picker:Hide()
  Style.Fill(picker, C.panel)
  Style.Border(picker, C.popupLine, "OVERLAY")

  local title = CreateFrame("Frame", nil, picker)
  title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(TITLE_H)
  Style.Fill(title, C.title)
  picker.title = Style.Text(title, "GameFontHighlightSmall", C.text)
  picker.title:SetPoint("LEFT", 10, 0)
  picker.title:SetPoint("RIGHT", -34, 0)
  picker.title:SetJustifyH("LEFT")
  picker.title:SetWordWrap(false)
  picker.close = Style.Button(title, "x", 22, 18, function() UI.CloseZonePicker() end)
  picker.close:SetPoint("RIGHT", -6, 0)

  picker.search = box(picker, W - 16, 24, "Search zones, instances, IDs (enUS / deDE)", 40)
  picker.search:SetPoint("TOPLEFT", 8, -TITLE_H - 8)
  picker.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  picker.search:SetScript("OnTextChanged", function(self)
    local text = self:GetText() or ""
    self.placeholder:SetShown(text == "")
    if text ~= search then
      search, offset = text, 0
      fill()
    end
  end)

  picker.rows = {}
  for i = 1, ROWS do picker.rows[i] = createRow(i) end
  picker:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, math.min(offset - delta * 3, #shownRows - ROWS))
    fill()
  end)
  createFooter()
end

function UI.OpenZonePicker(situationKey)
  key = situationKey
  if not placeCondition() then return end
  search, offset = "", 0
  picker.search:SetText("")
  picker.manual:SetText("")
  setMessage("")
  picker:Show()
  UI.RefreshZonePicker()
  picker.search:SetFocus()
end

function UI.CloseZonePicker()
  if not picker or not picker:IsShown() then return end
  picker.search:ClearFocus()
  picker.manual:ClearFocus()
  picker:Hide()
end

function UI.IsZonePickerShown()
  return picker ~= nil and picker:IsShown()
end

-- Follows the settings (and where the player stands); closes when the
-- Situation or its Place Condition is gone.
function UI.RefreshZonePicker()
  if not picker or not picker:IsShown() then return end
  if not placeCondition() then UI.CloseZonePicker(); return end
  picker.title:SetText("Place: " .. db().situations[key].name)
  picker.here:SetText(hereText())
  fill()
end
