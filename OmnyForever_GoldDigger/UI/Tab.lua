-- GoldDigger: its Module Tab in the Omny Forever Hub. Two columns:
--   left    the Session: what the character's Session is doing and the Start
--           button (Pause / Resume and Stop are in the Session window).
--           Below it the saved Sessions of the account, newest first: per
--           Session a row (zone, character, date, running time, Haul, Rate)
--           that a click opens to the parts of its Haul (money,
--           vendor-valued items, auction-valued items) and its items, the
--           most valuable first;
--           the x of a row deletes the Session (asks first); the mouse wheel
--           scrolls the list
--   right   the Ledger: the account's total, its change over today, 7 days
--           and 30 days, and the gold per character, the richest first
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAD = 16
local REFRESH_EVERY = 1 -- seconds, while the tab is open (a Session's running time, the day turning)
local LEDGER_W, ROW_H = 290, 18
-- The changes shown: over how many days, and the label.
local CHANGES = { { days = 1, label = "Today" }, { days = 7, label = "7 days" }, { days = 30, label = "30 days" } }
local UP, DOWN = { 0.45, 0.85, 0.5 }, { 0.95, 0.45, 0.45 } -- a gain, a loss
local CHANGES_Y = -PAD - 56
local CHARACTERS_Y = CHANGES_Y - #CHANGES * ROW_H - 40 -- below the changes, a rule and the "Characters" heading
-- The character rows that fit in the Ledger column of the Core's page;
-- beyond that the poorest are summed in one row.
local MAX_CHARACTERS = math.floor((OmnyForever.PAGE_H - 2 * PAD + CHARACTERS_Y - PAD / 2) / ROW_H)

-- The saved Sessions list: the rest of the left column.
local LIST_TOP = 130
local LIST_W = OmnyForever.PAGE_W - 3 * PAD - LEDGER_W
local LIST_H = OmnyForever.PAGE_H - LIST_TOP - PAD
local SESSION_H, PART_H, ITEM_H, GAP = 36, 18, 18, 2
local INDENT, VALUE_RIGHT = 26, -34 -- where a row's texts start; where its money ends (left of the x)
local WHEEL_STEP = 2 -- rows one notch of the mouse wheel scrolls

local page, statusText, savedText, startButton
local listEmptyText, content, confirmPopup
local opened -- the saved Session shown with the parts of its Haul and its items, nil when none
local offset, maxOffset = 0, 0 -- rows scrolled away at the top; how many can be, so that the last one is fully shown
local ledgerPanel, totalText, emptyText
local changeTexts, characterRows = {}, {}

local function money(copper)
  return Style.Coins(ns.Format.Money(copper))
end

-- Session -----------------------------------------------------------------------

local function statusLine(s)
  if not s then return "No Session. Start one when you begin to farm." end
  local now = ns.Game.Now()
  return string.format("Session %s%s: %s, Haul %s, Rate %s / h", s.state, s.zone and (" (" .. s.zone .. ")") or "",
    ns.Format.Duration(ns.Session.RunningTime(s, now)), money(ns.Session.Haul(s)), money(ns.Session.Rate(s, now)))
end

local function refreshSession()
  local s = ns.App.Session()
  statusText:SetText(statusLine(s))
  startButton:SetShown(s == nil)
end

local function buildSession()
  local heading = Style.Text(page, "GameFontNormal", C.accent)
  heading:SetPoint("TOPLEFT", PAD, -PAD)
  heading:SetText("Session")
  statusText = Style.Text(page, "GameFontHighlightSmall", C.text)
  statusText:SetPoint("TOPLEFT", PAD, -PAD - 24)
  statusText:SetPoint("RIGHT", ledgerPanel, "LEFT", -PAD, 0)
  statusText:SetJustifyH("LEFT")
  startButton = Style.Button(page, "Start Session", 110, 22, function() ns.App.Start() end)
  startButton:SetPoint("TOPLEFT", PAD, -PAD - 46)
  page.start = startButton
  local hint = Style.Text(page, "GameFontHighlightSmall", C.dim)
  hint:SetPoint("TOPLEFT", PAD + 122, -PAD - 51)
  hint:SetText("/gd start, /gd pause, /gd resume, /gd stop")
end

-- Saved Sessions ----------------------------------------------------------------

-- "Felwood" and "Omny Bonk, 2026-12-09 21:14, Time 32:00": how a saved Session is named.
local function zoneOf(s)
  return type(s.zone) == "string" and s.zone or "Unknown zone"
end

local function detailOf(s)
  return string.format("%s, %s, Time %s", type(s.character) == "string" and s.character or "?",
    ns.Game.DateText(s.startedAt or s.stoppedAt) or "no date", ns.Format.Duration(ns.Session.RunningTime(s, ns.Game.Now())))
end

-- The popup over the page (as NeedyGreedy's Clear History): a dim layer that
-- swallows clicks and a box with the question, Delete and Cancel.
local function buildConfirmPopup()
  confirmPopup = CreateFrame("Frame", nil, page)
  confirmPopup:SetAllPoints()
  confirmPopup:SetFrameLevel((page:GetFrameLevel() or 0) + 20) -- above the list and its rows
  confirmPopup:EnableMouse(true)
  confirmPopup:EnableMouseWheel(true) -- the list below does not scroll meanwhile
  confirmPopup:SetScript("OnMouseWheel", function() end)
  Style.Fill(confirmPopup, { 0, 0, 0, 0.55 })
  local box = CreateFrame("Frame", nil, confirmPopup)
  box:SetSize(340, 108)
  box:SetPoint("CENTER", 0, 10)
  Style.Fill(box, C.panel)
  Style.Border(box, C.accent)
  local question = Style.Text(box, "GameFontNormal", C.text)
  question:SetPoint("TOP", 0, -20)
  question:SetText("Delete this saved Session?")
  confirmPopup.note = Style.Text(box, "GameFontDisableSmall", C.dim)
  confirmPopup.note:SetPoint("TOP", question, "BOTTOM", 0, -8)
  confirmPopup.note:SetWidth(320)
  confirmPopup.delete = Style.Button(box, "Delete", 130, 24, function()
    local session = confirmPopup.session
    confirmPopup.session = nil
    confirmPopup:Hide()
    ns.App.Delete(session)
  end)
  confirmPopup.delete:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -4, 16)
  confirmPopup.cancel = Style.Button(box, "Cancel", 130, 24, function()
    confirmPopup.session = nil
    confirmPopup:Hide()
  end)
  confirmPopup.cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", 4, 16)
  confirmPopup:Hide()
  page.confirm = confirmPopup
end

local function askDelete(s)
  confirmPopup.session = s
  confirmPopup.note:SetText(string.format("%s: %s, Haul %s", zoneOf(s), detailOf(s), money(ns.Session.Haul(s))))
  confirmPopup:Show()
end

-- One notch of the mouse wheel over the list or one of its rows.
local function onWheel(_, delta)
  offset = offset + (delta > 0 and -WHEEL_STEP or WHEEL_STEP) -- kept inside the list by refreshSaved
  ns.Game.HideTooltip() -- another row is under the mouse now
  Tab.Refresh()
end

-- A frame of the list (a "Button" or a "Frame") of the given height,
-- scrolling the list with the wheel.
local function listRow(frameType, height)
  local row = CreateFrame(frameType, nil, content)
  row:SetSize(LIST_W, height)
  row:EnableMouseWheel(true)
  row:SetScript("OnMouseWheel", onWheel)
  return row
end

-- A text of `row` in one line, `width` wide, at the left (from x) or the right (to x) of its top.
local function rowText(row, color, justify, x, y, width)
  local text = Style.Text(row, "GameFontHighlightSmall", color)
  text:SetPoint(justify == "LEFT" and "TOPLEFT" or "TOPRIGHT", x, y)
  text:SetWidth(width)
  text:SetJustifyH(justify)
  text:SetWordWrap(false)
  return text
end

-- The row of a saved Session: a click opens or closes it, its x deletes it.
local function newSessionRow()
  local row = listRow("Button", SESSION_H)
  Style.Fill(row, C.bg)
  Style.Border(row, C.line)
  Style.Highlight(row, 0.08)
  row.mark = rowText(row, C.dim, "LEFT", 9, -5, 12)
  row.zone = rowText(row, C.text, "LEFT", INDENT, -5, 290)
  row.detail = rowText(row, C.dim, "LEFT", INDENT, -20, 290)
  row.haul = rowText(row, C.text, "RIGHT", VALUE_RIGHT, -5, 140)
  row.rate = rowText(row, C.dim, "RIGHT", VALUE_RIGHT, -20, 140)
  row:SetScript("OnClick", function(self)
    -- The clicked row stays where it is on the page, whatever opens or
    -- closes above it (only this Session is open afterwards, or none).
    local place = self.entry.index - offset
    opened = opened ~= self.entry.session and self.entry.session or nil
    offset = self.entry.number - place
    Tab.Refresh()
  end)
  row.delete = Style.Button(row, "x", 18, 18, function() askDelete(row.entry.session) end)
  row.delete:SetPoint("RIGHT", -8, 0)
  return row
end

local function fillSession(row, entry)
  local s = entry.session
  row.entry = entry
  row.mark:SetText(s == opened and "-" or "+")
  row.zone:SetText(zoneOf(s))
  local color = s == opened and C.accent or C.text
  row.zone:SetTextColor(color[1], color[2], color[3])
  row.detail:SetText(detailOf(s))
  row.haul:SetText("Haul " .. money(ns.Session.Haul(s)))
  row.rate:SetText("Rate " .. money(ns.Session.Rate(s, ns.Game.Now())) .. " / h")
end

-- One part of the opened Session's Haul: what it is, and its copper.
local function newPartRow()
  local row = listRow("Frame", PART_H)
  row.part = rowText(row, C.dim, "LEFT", INDENT, -3, 250)
  row.value = rowText(row, C.text, "RIGHT", VALUE_RIGHT, -3, 120)
  return row
end

local function fillPart(row, entry)
  row.part:SetText(entry.part)
  row.value:SetText(entry.copper and money(entry.copper) or "")
end

-- One looted item of the opened Session: icon, name, count, price source, Item Value.
local function newItemRow()
  local row = listRow("Frame", ITEM_H)
  row.icon = Style.Icon(row, 14)
  row.icon:SetPoint("LEFT", INDENT, 0)
  row.name = rowText(row, C.text, "LEFT", INDENT + 20, -3, 230)
  row.count = rowText(row, C.text, "RIGHT", -180, -3, 40)
  row.source = rowText(row, C.dim, "RIGHT", -116, -3, 60)
  row.value = rowText(row, C.text, "RIGHT", VALUE_RIGHT, -3, 80)
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self) ns.Game.ShowItemTooltip(self, self.link) end)
  row:SetScript("OnLeave", ns.Game.HideTooltip)
  return row
end

local function fillItem(row, entry)
  local item = entry.item
  row.link = item.link
  row.icon.icon:SetTexture(ns.Game.ItemIcon(item.id))
  row.name:SetText(type(item.link) == "string" and item.link or ("item " .. tostring(item.id)))
  row.count:SetText("x" .. item.count)
  -- An item the client did not know when it was looted has no value yet.
  row.source:SetText(item.source or "not valued yet")
  row.value:SetText(item.value and money(item.value) or "?")
end

-- The kinds of entries of the list: a row's height, how one is made and
-- filled, and the rows made so far (reused).
local KINDS = {
  session = { height = SESSION_H, new = newSessionRow, fill = fillSession, rows = {} },
  part = { height = PART_H, new = newPartRow, fill = fillPart, rows = {} },
  item = { height = ITEM_H, new = newItemRow, fill = fillItem, rows = {} },
}

-- The list as it is shown, top first: per saved Session its entry (`number`:
-- the how-manieth Session, `index`: the how-manieth entry) and, for the
-- opened one, the parts of its Haul and its items. Second result: how many
-- are saved.
local function listEntries()
  local list, saved, found = {}, ns.App.Newest(), false
  for number, s in ipairs(saved) do
    list[#list + 1] = { kind = "session", session = s, number = number, index = #list + 1 }
    if s == opened then
      found = true
      local split = ns.Session.Split(s)
      list[#list + 1] = { kind = "part", part = "Money", copper = split.money }
      list[#list + 1] = { kind = "part", part = "Vendor-valued items", copper = split.vendor }
      list[#list + 1] = { kind = "part", part = "Auction-valued items", copper = split.auction }
      local items = ns.Session.ItemRows(s)
      for _, item in ipairs(items) do list[#list + 1] = { kind = "item", item = item } end
      if #items == 0 then list[#list + 1] = { kind = "part", part = "No items looted." } end
    end
  end
  if not found then opened = nil end -- deleted meanwhile
  return list, #saved
end

-- How many entries can be scrolled away at the top so that the rest just
-- fits the list: 0 when all fit.
local function lastOffset(list)
  local y = -GAP
  for i = #list, 1, -1 do
    y = y + KINDS[list[i].kind].height + GAP
    if y > LIST_H then return i end
  end
  return 0
end

-- Fills the list from entry offset + 1 on, down to its bottom.
local function render(list)
  local y, used = 0, {}
  for i = offset + 1, #list do
    if y >= LIST_H then break end
    local entry = list[i]
    local kind = KINDS[entry.kind]
    local n = (used[kind] or 0) + 1
    used[kind] = n
    kind.rows[n] = kind.rows[n] or kind.new()
    local row = kind.rows[n]
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    kind.fill(row, entry)
    row:Show()
    y = y + kind.height + GAP
  end
  for _, kind in pairs(KINDS) do
    for i = (used[kind] or 0) + 1, #kind.rows do kind.rows[i]:Hide() end
  end
end

local function refreshSaved()
  local list, count = listEntries()
  maxOffset = lastOffset(list)
  offset = math.max(0, math.min(offset, maxOffset))
  render(list)
  listEmptyText:SetShown(count == 0)
  local text = count == 0 and "" or (count == 1 and "1 saved Session" or (count .. " saved Sessions"))
  if maxOffset > 0 then text = text .. "  -  scroll for more" end
  savedText:SetText(text)
end

local function buildSaved()
  local rule = Style.Rect(page, C.line)
  rule:SetPoint("TOPLEFT", PAD, -LIST_TOP + 32)
  rule:SetSize(LIST_W, 1)
  local heading = Style.Text(page, "GameFontNormal", C.accent)
  heading:SetPoint("TOPLEFT", PAD, -LIST_TOP + 22)
  heading:SetText("Saved Sessions")
  savedText = Style.Text(page, "GameFontHighlightSmall", C.dim)
  savedText:SetPoint("TOPRIGHT", page, "TOPLEFT", PAD + LIST_W, -LIST_TOP + 20)
  savedText:SetJustifyH("RIGHT")

  -- Clips the row that does not fit any more at the bottom.
  local scroll = CreateFrame("ScrollFrame", nil, page)
  scroll:SetPoint("TOPLEFT", PAD, -LIST_TOP)
  scroll:SetSize(LIST_W, LIST_H)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", onWheel)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(LIST_W, LIST_H)
  scroll:SetScrollChild(content)
  page.list = scroll

  listEmptyText = Style.Text(page, "GameFontHighlightSmall", C.dim)
  listEmptyText:SetPoint("TOPLEFT", PAD, -LIST_TOP - 4)
  listEmptyText:SetWidth(LIST_W)
  listEmptyText:SetJustifyH("LEFT")
  listEmptyText:SetText("No saved Sessions yet. Stop a Session and it is listed here.")
end

-- Ledger ------------------------------------------------------------------------

-- A row of the Ledger column at `y`: a label on the left, a value on the right.
local function ledgerRow(y, labelColor)
  local label = Style.Text(ledgerPanel, "GameFontHighlightSmall", labelColor)
  label:SetPoint("TOPLEFT", PAD, y)
  local value = Style.Text(ledgerPanel, "GameFontHighlightSmall", C.text)
  value:SetPoint("TOPRIGHT", -PAD, y)
  return { label = label, value = value }
end

-- A change in green (a gain) or red (a loss); "-" when it is not known.
local function setChange(text, copper)
  local color = not copper and C.dim or copper > 0 and UP or copper < 0 and DOWN or C.dim
  text:SetText(copper and Style.Coins(ns.Format.Change(copper)) or "-")
  text:SetTextColor(color[1], color[2], color[3])
end

-- Shows row i of the character list with `name` and `copper`.
local function setCharacterRow(i, name, copper)
  local row = characterRows[i]
  if not row then
    row = ledgerRow(CHARACTERS_Y - (i - 1) * ROW_H, C.text)
    characterRows[i] = row
  end
  row.label:SetText(name)
  row.value:SetText(money(copper))
  row.label:Show()
  row.value:Show()
end

local function refreshLedger()
  local view = ns.App.Ledger() or { total = 0, characters = {} }
  totalText:SetText(money(view.total))
  for _, change in ipairs(CHANGES) do setChange(changeTexts[change.days], ns.App.Change(change.days)) end
  local characters = view.characters
  emptyText:SetShown(#characters == 0)
  -- Every character while they fit, else one fewer and the rest summed in the last row.
  local named = #characters <= MAX_CHARACTERS and #characters or MAX_CHARACTERS - 1
  for i = 1, named do setCharacterRow(i, characters[i].character, characters[i].gold) end
  local rows = named
  if named < #characters then
    local rest = 0
    for i = named + 1, #characters do rest = rest + characters[i].gold end
    rows = named + 1
    setCharacterRow(rows, (#characters - named) .. " more", rest)
  end
  for i = rows + 1, #characterRows do
    characterRows[i].label:Hide()
    characterRows[i].value:Hide()
  end
end

local function buildLedger()
  ledgerPanel = CreateFrame("Frame", nil, page)
  ledgerPanel:SetPoint("TOPRIGHT", -PAD, -PAD)
  ledgerPanel:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  ledgerPanel:SetWidth(LEDGER_W)
  Style.Fill(ledgerPanel, C.bg)
  Style.Border(ledgerPanel, C.line)
  page.ledger = ledgerPanel
  local heading = Style.Text(ledgerPanel, "GameFontNormal", C.accent)
  heading:SetPoint("TOPLEFT", PAD, -PAD)
  heading:SetText("Ledger")
  local totalLabel = Style.Text(ledgerPanel, "GameFontHighlightSmall", C.dim)
  totalLabel:SetPoint("TOPLEFT", PAD, -PAD - 28)
  totalLabel:SetText("Total")
  totalText = Style.Text(ledgerPanel, "GameFontHighlightLarge", C.text)
  totalText:SetPoint("TOPRIGHT", -PAD, -PAD - 24)
  for i, change in ipairs(CHANGES) do
    local row = ledgerRow(CHANGES_Y - (i - 1) * ROW_H, C.dim)
    row.label:SetText(change.label)
    changeTexts[change.days] = row.value
  end
  local rule = Style.Rect(ledgerPanel, C.line)
  rule:SetPoint("TOPLEFT", PAD, CHARACTERS_Y + 32)
  rule:SetPoint("TOPRIGHT", -PAD, CHARACTERS_Y + 32)
  rule:SetHeight(1)
  local charactersHeading = Style.Text(ledgerPanel, "GameFontNormalSmall", C.accent)
  charactersHeading:SetPoint("TOPLEFT", PAD, CHARACTERS_Y + 22)
  charactersHeading:SetText("Characters")
  emptyText = Style.Text(ledgerPanel, "GameFontHighlightSmall", C.dim)
  emptyText:SetPoint("TOPLEFT", PAD, CHARACTERS_Y)
  emptyText:SetText("No gold recorded yet.")
end

-- Tab ---------------------------------------------------------------------------

-- Shows the Session, the saved Sessions and the Ledger as they are now (when
-- the tab is open).
function Tab.Refresh()
  if not (page and page:IsVisible()) then return end
  refreshSession()
  refreshSaved()
  refreshLedger()
end

-- Builds the Module Tab into `p`, the empty page below the Hub's tab row
-- (OmnyForever.RegisterModule's `tab`; called once, the first time it shows).
function Tab.Build(p)
  page = p
  Style.Fill(page, C.panel)
  buildLedger()
  buildSession()
  buildSaved()
  buildConfirmPopup()

  page.sinceRefresh = 0
  page:SetScript("OnUpdate", function(_, elapsed)
    page.sinceRefresh = page.sinceRefresh + elapsed
    if page.sinceRefresh < REFRESH_EVERY then return end
    page.sinceRefresh = 0
    Tab.Refresh()
  end)
  page:SetScript("OnShow", function() -- the Hub shows the page right after building it
    confirmPopup.session = nil
    confirmPopup:Hide()
    Tab.Refresh()
  end)
  Tab.Refresh()
end
