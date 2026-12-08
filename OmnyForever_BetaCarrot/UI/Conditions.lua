-- BetaCarrot: the Conditions sub-view of the Module Tab (approved variant C).
-- Above: a PRESET / PRESET, CHANGED / OWN SITUATION tag, the rule text and
-- "Reset to Preset" (only while changed). Below: all five building blocks in
-- a fixed grid, each with Ignore / Is / Is not and its values inline (toggle
-- options for Instance Type and Gathering, chips and "Zones..." for Place).
-- A Condition without values is red ("Pick at least one"). Open World shows
-- a short text instead. Every click goes through Settings and takes effect at
-- once (UI.Edited re-evaluates).
local _, ns = ...

local UI = ns.UI

local Style = UI.Style
local C = Style.COLOR
local Editor = ns.Editor

local BAR_H = 30
local ROW_H = { Mounted = 50, InstanceType = 56, Place = 100, FishingPole = 50, Gathering = 50 }
local LEFT_W, SEG_X, VALUES_X = 150, 162, 294
local LINE_H = 24        -- a line of options or chips
local PLACE_LINES = 3    -- chip lines shown; the rest is "+n more"
local SEGMENTS = { { "ignore", "Ignore", 46 }, { "is", "Is", 26 }, { "isnot", "Is not", 46 } }

local view            -- the sub-view's frame
local width           -- its width (the values area takes what is right of VALUES_X)
local key             -- the Situation shown
local rows = {}       -- [block] = row frame

local function db() return ns.App.db end

-- A FontString's width for its text (a rough guess where the client gives none).
local function textWidth(fs, text)
  local w = fs:GetStringWidth()
  if type(w) ~= "number" or w <= 0 then w = #(text or "") * 6 end
  return math.ceil(w)
end

local function tooltip(owner, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  for i, line in ipairs(lines) do
    if i == 1 then GameTooltip:AddLine(line) else GameTooltip:AddLine(line, 1, 1, 1, true) end
  end
  GameTooltip:Show()
end
local function hideTooltip() GameTooltip:Hide() end

-- Lays `items` (each with .w) out left to right in lines of LINE_H, wrapping
-- at the values area's width. With `dry`, only says whether they fit in
-- `maxLines`.
local function flow(holder, items, maxLines, dry)
  local x, line, maxW = 0, 1, width - VALUES_X
  for _, item in ipairs(items) do
    if x > 0 and x + item.w > maxW then x, line = 0, line + 1 end
    if line > maxLines then return false end
    if not dry then
      item:ClearAllPoints()
      item:SetPoint("TOPLEFT", holder, "TOPLEFT", x, -(line - 1) * LINE_H)
    end
    x = x + item.w + 4
  end
  return true
end

-- Building blocks ----------------------------------------------------------------

local function stateOf(condition)
  if not condition then return "ignore" end
  return condition.negated and "isnot" or "is"
end

-- Values of a Condition set to Ignore, until the next reload: Is / Is not
-- brings them back, so a misclick on Ignore loses nothing.
local ignoredValues = {} -- ["<key>/<block>"] = values

local function setState(block, state)
  local before = db().situations[key].conditions[block]
  local memo = key .. "/" .. block
  if state == "ignore" and before then ignoredValues[memo] = before.values end
  ns.Settings.SetBlockState(db(), key, block, state)
  local restored = not before and state ~= "ignore" and ignoredValues[memo]
  if restored then
    ns.Settings.SetCondition(db(), key, block, { negated = state == "isnot", values = restored })
  end
  if block == "Place" then
    -- A new, empty Place Condition opens the picker at once; Ignore closes it.
    if state == "ignore" then UI.CloseZonePicker()
    elseif not before and not (restored and #restored > 0) then UI.OpenZonePicker(key) end
  end
  UI.Edited()
end

local function createSegments(row, block)
  local seg = CreateFrame("Frame", nil, row)
  seg:SetPoint("TOPLEFT", SEG_X, -8)
  seg:SetSize(2, 22)
  Style.Fill(seg, C.line)
  local x = 1
  row.segments = {}
  for _, def in ipairs(SEGMENTS) do
    local state, label, w = def[1], def[2], def[3]
    local b = CreateFrame("Button", nil, seg)
    b:SetSize(w, 20)
    b:SetPoint("TOPLEFT", x, -1)
    b.fill = Style.Fill(b, C.button)
    Style.Highlight(b, 0.12)
    b.label = Style.Text(b, "GameFontHighlightSmall", C.dim)
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnClick", function() setState(block, state) end)
    row.segments[state] = b
    x = x + w + 1
  end
  seg:SetWidth(x)
end

local function paintSegments(row, state)
  for s, b in pairs(row.segments) do
    local fill, text = C.button, C.dim
    if s == state then
      fill = (s == "ignore" and C.ignored) or (s == "isnot" and C.negated) or C.accent
      text = s == "is" and C.onAccent or { 1, 1, 1 }
    end
    b.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
    b.label:SetTextColor(text[1], text[2], text[3])
  end
end

-- Toggle options (Instance Type, Gathering) ---------------------------------------

local function createOption(holder, block, value)
  local b = CreateFrame("Button", nil, holder)
  local name = Editor.VALUE_NAME[value]
  b:SetHeight(22)
  b.fill = Style.Fill(b, C.button)
  b.setBorder = Style.Border(b, C.line)
  Style.Highlight(b, 0.10)
  b.tick = CreateFrame("Frame", nil, b)
  b.tick:SetSize(12, 12)
  b.tick:SetPoint("LEFT", 6, 0)
  Style.Fill(b.tick, C.panel)
  Style.Border(b.tick, C.track)
  b.mark = Style.Rect(b.tick, C.accent, "OVERLAY")
  b.mark:SetPoint("TOPLEFT", 3, -3)
  b.mark:SetPoint("BOTTOMRIGHT", -3, 3)
  b.label = Style.Text(b, "GameFontHighlightSmall", C.dim)
  b.label:SetPoint("LEFT", b.tick, "RIGHT", 6, 0)
  b.label:SetText(name)
  b.w = 6 + 12 + 6 + textWidth(b.label, name) + 9
  b:SetWidth(b.w)
  b.value = value
  b:SetScript("OnClick", function()
    ns.Settings.ToggleValue(db(), key, block, value)
    UI.Edited()
  end)
  return b
end

local function paintOption(b, on)
  local fill = on and C.picked or C.button
  b.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
  local line = on and C.accent or C.line
  b.setBorder(line[1], line[2], line[3], 1)
  b.mark:SetShown(on)
  local text = on and C.text or C.dim
  b.label:SetTextColor(text[1], text[2], text[3])
end

local function warning(holder, text)
  local fs = Style.Text(holder, "GameFontHighlightSmall", C.bad)
  fs:SetText(text)
  fs.w = textWidth(fs, text)
  return fs
end

local function refreshOptions(row, block, condition)
  local values = condition and condition.values or {}
  local items = {}
  for _, b in ipairs(row.options) do
    local on = false
    for _, v in ipairs(values) do if v == b.value then on = true end end
    paintOption(b, on)
    b:SetEnabled(condition ~= nil)
    items[#items + 1] = b
  end
  local empty = condition ~= nil and #values == 0
  row.warn:SetShown(empty)
  if empty then items[#items + 1] = row.warn end
  flow(row.values, items, 2)
  return empty
end

-- Place chips -------------------------------------------------------------------------

local function createChip(holder)
  local chip = CreateFrame("Button", nil, holder)
  chip:SetHeight(20)
  Style.Fill(chip, C.chip)
  Style.Border(chip, C.line)
  chip.label = Style.Text(chip, "GameFontHighlightSmall", C.text)
  chip.label:SetPoint("LEFT", 7, 0)
  chip.label:SetJustifyH("LEFT")
  chip.label:SetWordWrap(false)
  chip.tag = Style.Text(chip, "GameFontDisableSmall", C.faint)
  chip.tag:SetPoint("LEFT", chip.label, "RIGHT", 5, 0)
  chip.remove = CreateFrame("Button", nil, chip)
  chip.remove:SetSize(16, 18)
  chip.remove:SetPoint("RIGHT", -1, 0)
  Style.Highlight(chip.remove, 0.2)
  chip.remove.label = Style.Text(chip.remove, "GameFontHighlightSmall", C.faint)
  chip.remove.label:SetPoint("CENTER")
  chip.remove.label:SetText("x")
  chip.remove:SetScript("OnClick", function()
    ns.Settings.ToggleValue(db(), key, "Place", chip.entry)
    UI.Edited()
  end)
  chip.remove:SetScript("OnEnter", function(self) tooltip(self, { "Remove", "Takes this Place out of the Condition." }) end)
  chip.remove:SetScript("OnLeave", hideTooltip)
  chip:SetScript("OnEnter", function(self) tooltip(self, Editor.EntryDetail(self.entry)) end)
  chip:SetScript("OnLeave", hideTooltip)
  return chip
end

local function setChip(chip, entry)
  chip.entry = entry
  local label, tag = Editor.EntryLabel(entry), Editor.EntryTag(entry)
  chip.label:SetText(label)
  chip.tag:SetText(tag or "")
  chip.tag:SetShown(tag ~= nil)
  local labelW, tagW = textWidth(chip.label, label), tag and (5 + textWidth(chip.tag, tag)) or 0
  -- A long typed name is cut to fit the values area (the label truncates).
  labelW = math.min(labelW, width - VALUES_X - 7 - tagW - 21)
  chip.label:SetWidth(labelW)
  chip.w = 7 + labelW + tagW + 4 + 17
  chip:SetWidth(chip.w)
end

local function refreshPlace(row, condition)
  local values = condition and condition.values or {}
  local chips = row.chips
  for i, entry in ipairs(values) do
    chips[i] = chips[i] or createChip(row.values)
    setChip(chips[i], entry)
  end
  for i = #values + 1, #chips do chips[i]:Hide() end
  local zones = row.zones
  local zonesText = #values > 0 and "Zones..." or "+ Choose zones..."
  zones.label:SetText(zonesText)
  zones.w = textWidth(zones.label, zonesText) + 18
  zones:SetWidth(zones.w)
  zones:SetEnabled(condition ~= nil)
  zones:Show()
  local empty = condition ~= nil and #values == 0
  row.warn:SetShown(empty)
  -- As many chips as fit in PLACE_LINES lines, then "+n more" and the button.
  local items
  for shown = #values, 0, -1 do
    items = {}
    for i = 1, shown do items[#items + 1] = chips[i] end
    if shown < #values then
      local moreText = "+" .. (#values - shown) .. " more"
      row.more.label:SetText(moreText)
      row.more.w = textWidth(row.more.label, moreText) + 14
      row.more:SetWidth(row.more.w)
      items[#items + 1] = row.more
    end
    items[#items + 1] = zones
    if empty then items[#items + 1] = row.warn end
    if flow(row.values, items, PLACE_LINES, true) then
      for i = 1, #values do chips[i]:SetShown(i <= shown) end
      row.more:SetShown(shown < #values)
      break
    end
  end
  flow(row.values, items, PLACE_LINES)
  return empty
end

local function createPlaceValues(row)
  row.chips = {}
  local function openPicker() UI.OpenZonePicker(key) end
  row.zones = Style.Button(row.values, "Zones...", 64, 20, openPicker)
  row.zones.label:SetTextColor(C.accentSoft[1], C.accentSoft[2], C.accentSoft[3])
  Style.Border(row.zones, C.changed, "OVERLAY")
  row.more = Style.Button(row.values, "+1 more", 60, 20, openPicker)
  row.more.label:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
  row.warn = warning(row.values, "none yet")
end

-- Rows ---------------------------------------------------------------------------------

local function createRow(block, y)
  local row = CreateFrame("Frame", nil, view)
  row:SetPoint("TOPLEFT", 0, -y)
  row:SetSize(width, ROW_H[block])
  local rule = Style.Rect(row, C.line, "BORDER")
  rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetHeight(1)
  row.name = Style.Text(row, "GameFontHighlight", C.text)
  row.name:SetPoint("TOPLEFT", 0, -8)
  row.name:SetText(Editor.BLOCK_NAME[block])
  row.desc = Style.Text(row, "GameFontDisableSmall", C.faint)
  row.desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
  row.desc:SetWidth(LEFT_W)
  row.desc:SetJustifyH("LEFT")
  row.desc:SetText(Editor.BLOCK_DESC[block])
  createSegments(row, block)
  row.values = CreateFrame("Frame", nil, row)
  row.values:SetPoint("TOPLEFT", VALUES_X, -8)
  row.values:SetSize(width - VALUES_X, ROW_H[block] - 12)
  if Editor.VALUES[block] then
    row.options = {}
    for _, value in ipairs(Editor.VALUES[block]) do row.options[#row.options + 1] = createOption(row.values, block, value) end
    row.warn = warning(row.values, "Pick at least one")
  elseif block == "Place" then
    createPlaceValues(row)
  end
  rows[block] = row
end

local function createBar()
  local bar = CreateFrame("Frame", nil, view)
  bar:SetPoint("TOPLEFT")
  bar:SetSize(width, BAR_H)
  bar.tag = CreateFrame("Frame", nil, bar)
  bar.tag:SetPoint("LEFT", 0, 2)
  bar.tag:SetHeight(18)
  bar.tag.setBorder = Style.Border(bar.tag, C.line)
  bar.tag.text = Style.Text(bar.tag, "GameFontDisableSmall", C.dim)
  bar.tag.text:SetPoint("CENTER")
  bar.explain = Style.Text(bar, "GameFontDisableSmall", C.faint)
  bar.explain:SetPoint("LEFT", bar.tag, "RIGHT", 10, 0)
  bar.explain:SetText("All Conditions must hold. Several values: one of them is enough.")
  bar.reset = Style.Button(bar, "Reset to Preset", 100, 18, function()
    ns.Settings.ResetConditions(db(), key)
    UI.CloseZonePicker()
    UI.Edited()
  end)
  bar.reset:SetPoint("RIGHT", -8, 2)
  bar.reset:SetScript("OnEnter", function(self)
    local situation = db().situations[key]
    local preset = situation and situation.preset and ns.Situations.PRESETS[situation.preset]
    tooltip(self, { "Reset to Preset", "Puts back the Conditions of the " .. (preset and preset.name or "")
      .. " Preset. The name and the gear stay." })
  end)
  bar.reset:SetScript("OnLeave", hideTooltip)
  view.bar = bar
end

-- Builds the sub-view into `frame` (w wide); called once by UI.BuildTab.
function UI.BuildConditions(frame, w)
  view, width = frame, w
  UI.conditions = rows -- for tests/smoke.lua
  createBar()
  local y = BAR_H
  for _, block in ipairs(ns.Conditions.BLOCKS) do
    createRow(block, y)
    y = y + ROW_H[block]
  end
  view.openWorld = Style.Text(view, "GameFontHighlightSmall", C.dim)
  view.openWorld:SetPoint("TOP", 0, -40)
  view.openWorld:SetWidth(w - 40)
  view.openWorld:SetText("Open World is always active and has no Conditions.\n"
    .. "It is your base equipment and adopts items you put on by hand.\nIt always stays last.")
end

local function setTag(text, changed)
  local tag = view.bar.tag
  tag.text:SetText(text)
  tag:SetWidth(textWidth(tag.text, text) + 12)
  local line, color = changed and C.changed or C.line, changed and C.accentSoft or C.dim
  tag.setBorder(line[1], line[2], line[3], 1)
  tag.text:SetTextColor(color[1], color[2], color[3])
end

function UI.RefreshConditions(situationKey)
  key = situationKey
  local situation = db().situations[key]
  view.openWorld:SetShown(situation == nil)
  view.bar:SetShown(situation ~= nil)
  for _, row in pairs(rows) do row:SetShown(situation ~= nil) end
  if not situation then return end
  local changed = ns.Settings.IsPresetChanged(db(), key)
  if situation.preset then setTag(changed and "PRESET, CHANGED" or "PRESET", changed) else setTag("OWN SITUATION") end
  view.bar.reset:SetShown(changed)
  for _, block in ipairs(ns.Conditions.BLOCKS) do
    local row, condition = rows[block], situation.conditions[block]
    local state = stateOf(condition)
    paintSegments(row, state)
    row.state = state -- for tests/smoke.lua
    local empty = false
    if Editor.VALUES[block] then empty = refreshOptions(row, block, condition)
    elseif block == "Place" then empty = refreshPlace(row, condition) end
    row.empty = empty
    row.values:SetAlpha(condition and 1 or 0.3)
    local color = (empty and C.bad) or (condition and C.text) or C.dim
    row.name:SetTextColor(color[1], color[2], color[3])
  end
end
