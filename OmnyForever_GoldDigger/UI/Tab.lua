-- GoldDigger: its Module Tab in the Omny Forever Hub. Two columns:
--   left    the Session as a card: running or paused its Rate big, its
--           running time, Haul, item count and the split bar of its Haul,
--           Pause / Resume and Stop (as in the Session window); without one
--           the best Rate so far and a Start Session button.
--           Below it the saved Sessions of the account as a table: a
--           header (Zone, Date, Time, Haul, Rate / h; a click on Date, Haul
--           or Rate sorts by it, a second click turns the order round), per
--           Session a row (zone, date, running time, Haul, Rate with a bar
--           as wide as its share of the best Rate; the best one tagged
--           Best; the mouse over it names the character) that a click opens
--           to the split bar of its Haul and its items, the most valuable
--           first; the x of a row deletes the Session (asks first); the
--           mouse wheel scrolls the list
--   right   the Ledger: the account's total big, its change over today, 7
--           days and 30 days as tiles, a chart of its change on each of
--           the last 30 days (the mouse over a day shows its date and
--           change), and the gold per character, the richest first, each
--           with a bar as wide as its share of the richest one's gold, the
--           logged-in character in the accent
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAD = 16
local REFRESH_EVERY = 1 -- seconds, while the tab is open (a Session's running time, the day turning)
-- The Ledger column: 290 px wide, the page's height less PAD above and
-- below (457 px); inside it PAD all round, so its texts are 258 px wide.
-- From its top (y: px down): the heading 16-28, "TOTAL · 3 CHARACTERS"
-- 40-50, the total big (GameFontHighlightHuge, about 20 px) 54-76, the
-- three tiles 84-118, the chart 130-176 with its baseline at 176 and its
-- axis texts 180-190, a rule at 202, the "Characters" heading 210-220, the
-- character rows from 228 (18 px high, 20 apart) down to 441.
local LEDGER_W = 290
local LEDGER_IN = LEDGER_W - 2 * PAD -- 258
local LEDGER_COUNT_Y, LEDGER_TOTAL_Y = 40, 54
-- The changes shown as tiles: over how many days, and the label.
local CHANGES = { { days = 1, label = "Today" }, { days = 7, label = "7 days" }, { days = 30, label = "30 days" } }
local TILES_Y, TILE_H, TILE_GAP = 84, 34, 3
local TILE_W = (LEDGER_IN - (#CHANGES - 1) * TILE_GAP) / #CHANGES -- 84
local UP, DOWN = { 0.45, 0.85, 0.5 }, { 0.95, 0.45, 0.45 } -- a gain, a loss (the tiles' texts)
-- The chart of the change per day: CHART_DAYS bars, today the last (right),
-- BAR_GAP px apart, as high as the change (the largest of the days CHART_H).
local CHART_DAYS, CHART_Y, CHART_H, BAR_GAP = 30, 130, 46, 2
local GAIN_BAR, LOSS_BAR = { 0.243, 0.29, 0.165 }, { 0.353, 0.184, 0.208 } -- muted accent (#3E4A2A), muted red (#5A2F35)
local CHARACTERS_Y, CHARACTER_H, CHARACTER_GAP = 228, 18, 2
-- The character rows that fit in the Ledger column of the Core's page (10);
-- beyond that the poorest are summed in one row.
local MAX_CHARACTERS = math.floor((OmnyForever.PAGE_H - 2 * PAD - PAD - CHARACTERS_Y + CHARACTER_GAP)
  / (CHARACTER_H + CHARACTER_GAP))

-- The left column's width (the card and the list).
local LIST_W = OmnyForever.PAGE_W - 3 * PAD - LEDGER_W
-- The Session card on top of it (y: px down from the card's top). Both
-- layers fit the same height, so the list below never moves:
--   running   state line 14-22, Rate (GameFontHighlightHuge, about 20 px)
--             30-50, the labels of Time / Haul / Items 58-68 and their
--             values 71-81, the split bar 92-98, its legend 104-116;
--             Pause 12-34 and Stop 40-62 at the right (x 404-484)
--   none      state line, "Ready to farm?" 34-46, the best Rate 54-64 (up to
--             x 348), Start Session 32-58 (x 364-484), the commands 104-116
local CARD_H, STRIPE_W, CARD_IN = 128, 3, 16 -- height; the stripe on the left; where the texts start
local CARD_STATE_Y, CARD_RATE_Y, CARD_VALUES_Y, CARD_BAR_Y, CARD_BAR_H, CARD_HINT_Y = 14, 30, 58, 92, 6, 104
local CARD_BUTTON_W, START_W = 80, 120
local CARD_BUTTONS_X = LIST_W - CARD_IN - CARD_BUTTON_W
-- The saved Sessions: the rest of the left column, below the card, a rule
-- (LIST_TOP - 32) and the heading (LIST_TOP - 22); the header at LIST_TOP,
-- the rows below it (ROWS_TOP).
local LIST_TOP, HEAD_H = PAD + CARD_H + 42, 18
local ROWS_TOP = LIST_TOP + HEAD_H
local LIST_H = OmnyForever.PAGE_H - ROWS_TOP - PAD
local SESSION_H, SPLIT_H, NOTE_H, ITEM_H, GAP = 24, 34, 18, 18, 2
-- The columns of a Session row and the header (x in px from the row's left;
-- the list is 500 px wide): the mark 8-18, the zone 22-146 (with the Best
-- tag 22-54 in front of it, the zone 60-146), the date 150-226 ("09.12.25
-- 21:14" is about 68 px), the time 232-280, the Haul 286-366 ("1234g 45s
-- 67c" is about 73 px), the Rate 374-470 with its bar behind it, the x 476-494.
local COLUMNS = {
  zone = { x = 22, width = 124 },
  date = { x = 150, width = 76 },
  time = { right = 280, width = 48 },
  haul = { right = 366, width = 80 },
  rate = { right = 470, width = 96 },
}
local MARK_X, ROW_TEXT_Y, BEST_W = 8, -6, 32
local EVEN_FILL = { 0.078, 0.094, 0.125, 0.97 } -- even rows, a little lighter than C.bg (#141820)
local OPEN_FILL = { 0.110, 0.137, 0.086, 0.97 } -- the opened row, tinted to the accent (#1C2316)
local BEST_BORDER = { 0.353, 0.29, 0.071 } -- the Best tag's border, a dark gold (#5A4A12)
-- The opened Session's rows: where they start (INDENT), where their money
-- ends (VALUE_INSET from the right, left of the x column); an item row's
-- name 46-276, count 282-316, price source tag ending at 384, value 390-470.
local INDENT, VALUE_INSET = 26, 30
local ITEM_NAME_X, ITEM_NAME_W, ITEM_COUNT_RIGHT, ITEM_TAG_RIGHT = 46, 230, 316, 384
-- The price source tags: text, width, text colour and border colour.
local SOURCE_TAGS = {
  auction = { text = "AH", width = 24, color = Style.COLOR.auction, border = { 0.173, 0.29, 0.353 } },
  vendor = { text = "Vendor", width = 44, color = Style.COLOR.vendor, border = { 0.267, 0.275, 0.302 } },
  none = { text = "?", width = 18, color = Style.COLOR.faint, border = Style.COLOR.line },
}
local WHEEL_STEP = 2 -- rows one notch of the mouse wheel scrolls

local page, card, savedText
local listEmptyText, content, confirmPopup
local headers = {} -- the sortable header labels (buttons) by what they sort by
local view = {} -- per refresh: the best saved Session and its Rate, this year
local opened -- the saved Session shown with the parts of its Haul and its items, nil when none
local offset, maxOffset = 0, 0 -- rows scrolled away at the top; how many can be, so that the last one is fully shown
local ledgerPanel, countText, totalText, emptyText
local changeTexts, characterRows, bars = {}, {}, {}

local function money(copper)
  return Style.Coins(ns.Format.Money(copper))
end

-- "Felwood": where a Session started.
local function zoneOf(s)
  return type(s.zone) == "string" and s.zone or "Unknown zone"
end

-- Session -----------------------------------------------------------------------

-- The card on top of the left column. Running or paused: a state line, the
-- Rate big, Time / Haul / Items, the split bar with its legend, Pause /
-- Resume and Stop on the right. No Session: "Ready to farm?", the best Rate
-- of the saved Sessions, a filled Start Session button and the commands.
-- Both are drawn on a layer of their own (`live`, `idle`) of which one shows.
-- While running the stripe, the square and the state line are accent;
-- paused or without a Session the stripe is grey, the others dim.
local function refreshSession()
  local s = ns.App.Session()
  local running = s ~= nil and s.state == "running"
  local color, stripe = running and C.accent or C.dim, running and C.accent or C.track
  card.stripe:SetVertexColor(stripe[1], stripe[2], stripe[3], 1)
  card.dot:SetVertexColor(color[1], color[2], color[3], 1)
  card.state:SetTextColor(color[1], color[2], color[3])
  card.live:SetShown(s ~= nil)
  card.idle:SetShown(s == nil)
  if not s then
    card.state:SetText("NO SESSION")
    local best, rate = ns.App.Best()
    card.best:SetShown(best ~= nil)
    if best then
      card.best:SetText("Best Rate so far: " .. money(rate) .. " / h in " .. zoneOf(best))
    end
    return
  end
  local now = ns.Game.Now()
  card.state:SetText("SESSION " .. (running and "RUNNING" or "PAUSED")
    .. (type(s.zone) == "string" and (" \194\183 " .. s.zone) or ""))
  card.rate:SetText(money(ns.Session.Rate(s, now)))
  card.time:SetText(ns.Format.Duration(ns.Session.RunningTime(s, now)))
  card.haul:SetText(money(ns.Session.Haul(s)))
  card.items:SetText(tostring(ns.Session.ItemCount(s)))
  card.split:SetSplit(ns.Session.Split(s))
  card.pause.label:SetText(running and "Pause" or "Resume")
end

-- A small label (dim, upper case) with its value below it, at x of the live layer.
local function cardValue(label, x)
  local name = Style.Text(card.live, "GameFontHighlightSmall", C.dim)
  name:SetPoint("TOPLEFT", x, -CARD_VALUES_Y)
  name:SetText(label)
  local value = Style.Text(card.live, "GameFontHighlightSmall", C.text)
  value:SetPoint("TOPLEFT", x, -CARD_VALUES_Y - 13)
  return value
end

local function buildSession()
  card = CreateFrame("Frame", nil, page)
  card:SetPoint("TOPLEFT", PAD, -PAD)
  card:SetSize(LIST_W, CARD_H)
  Style.Fill(card, C.bg)
  Style.Border(card, C.line)
  card.stripe = Style.Rect(card, C.track)
  card.stripe:SetPoint("TOPLEFT")
  card.stripe:SetPoint("BOTTOMLEFT")
  card.stripe:SetWidth(STRIPE_W)
  page.card = card
  card.dot = Style.Rect(card, C.dim, "OVERLAY")
  card.dot:SetSize(8, 8)
  card.dot:SetPoint("TOPLEFT", CARD_IN, -CARD_STATE_Y)
  card.state = Style.Text(card, "GameFontHighlightSmall", C.dim)
  card.state:SetPoint("LEFT", card.dot, "RIGHT", 6, 0)
  card.state:SetWidth(CARD_BUTTONS_X - CARD_IN - 14 - 16) -- up to the buttons
  card.state:SetJustifyH("LEFT")
  card.state:SetWordWrap(false)

  -- Running or paused.
  local live = CreateFrame("Frame", nil, card)
  live:SetAllPoints()
  card.live = live
  card.rate = Style.Text(live, Style.Font("GameFontHighlightHuge", "GameFontHighlightLarge"), C.text)
  card.rate:SetPoint("TOPLEFT", CARD_IN, -CARD_RATE_Y)
  local perHour = Style.Text(live, "GameFontHighlight", C.dim)
  perHour:SetPoint("BOTTOMLEFT", card.rate, "BOTTOMRIGHT", 6, 1)
  perHour:SetText("/ h")
  card.time = cardValue("TIME", CARD_IN)
  card.haul = cardValue("HAUL", CARD_IN + 80)
  card.items = cardValue("ITEMS", CARD_IN + 210)
  card.split = ns.SplitBar.New(live, LIST_W - 2 * CARD_IN, CARD_BAR_H, true)
  card.split:SetPoint("TOPLEFT", CARD_IN, -CARD_BAR_Y)
  card.pause = Style.Button(live, "Pause", CARD_BUTTON_W, 22, function() ns.App.TogglePause() end)
  card.pause:SetPoint("TOPLEFT", CARD_BUTTONS_X, -CARD_STATE_Y + 2)
  card.stop = Style.Button(live, "Stop", CARD_BUTTON_W, 22, function() ns.App.Stop() end)
  card.stop:SetPoint("TOPLEFT", CARD_BUTTONS_X, -CARD_STATE_Y - 26)

  -- No Session.
  local idle = CreateFrame("Frame", nil, card)
  idle:SetAllPoints()
  card.idle = idle
  local ready = Style.Text(idle, "GameFontHighlight", C.text)
  ready:SetPoint("TOPLEFT", CARD_IN, -CARD_RATE_Y - 4)
  ready:SetText("Ready to farm?")
  card.best = Style.Text(idle, "GameFontHighlightSmall", C.dim)
  card.best:SetPoint("TOPLEFT", CARD_IN, -CARD_RATE_Y - 24)
  card.best:SetWidth(LIST_W - 2 * CARD_IN - START_W - 16) -- left of Start Session
  card.best:SetJustifyH("LEFT")
  card.best:SetWordWrap(false)
  card.start = Style.PrimaryButton(idle, "Start Session", START_W, 26, function() ns.App.Start() end)
  card.start:SetPoint("TOPRIGHT", -CARD_IN, -CARD_RATE_Y - 2)
  page.start = card.start
  local hint = Style.Text(idle, "GameFontHighlightSmall", C.faint)
  hint:SetPoint("TOPLEFT", CARD_IN, -CARD_HINT_Y)
  hint:SetText("/gd start \194\183 /gd pause \194\183 /gd resume \194\183 /gd stop")
end

-- Saved Sessions ----------------------------------------------------------------

-- "Omny Bonk, 2026-12-09 21:14, Time 32:00": how a saved Session is described below its zone.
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

-- A text of `row` in one line, `width` wide: from x at the left, or (`justify`
-- "RIGHT") ending at x from the row's left; `y` down from its top.
local function rowText(row, color, justify, x, y, width)
  local text = Style.Text(row, "GameFontHighlightSmall", color)
  if justify == "LEFT" then text:SetPoint("TOPLEFT", x, y) else text:SetPoint("TOPRIGHT", row, "TOPLEFT", x, y) end
  text:SetWidth(width)
  text:SetJustifyH(justify)
  text:SetWordWrap(false)
  return text
end

-- A small box with a 1 px border and a text in it (the Best tag, an item's
-- price source); box.text, box.border(r, g, b) recolours the border.
local function tagBox(parent, width, height)
  local box = CreateFrame("Frame", nil, parent)
  box:SetSize(width, height)
  box.border = Style.Border(box, C.line)
  box.text = Style.Text(box, "GameFontHighlightSmall", C.text)
  box.text:SetPoint("CENTER", 0, 0)
  return box
end

-- What the mouse over a saved Session's row shows: its zone, character,
-- start, running time, Haul and Rate.
local function showSessionTooltip(row)
  local s = row.entry.session
  local now = ns.Game.Now()
  ns.Game.ShowTextTooltip(row, zoneOf(s), {
    type(s.character) == "string" and s.character or "?",
    "Started " .. (ns.Game.DateText(s.startedAt or s.stoppedAt) or "no date"),
    "Time " .. ns.Format.Duration(ns.Session.RunningTime(s, now)),
    "Haul " .. money(ns.Session.Haul(s)),
    "Rate " .. money(ns.Session.Rate(s, now)) .. " / h",
  })
end

-- The row of a saved Session, one line in the columns of the header: +/-,
-- the Best tag (the best one only), zone, date, running time, Haul, Rate
-- with its bar, the x. A click opens or closes it, its x deletes it, the
-- mouse over it shows the tooltip.
local function newSessionRow()
  local row = listRow("Button", SESSION_H)
  row.fill = Style.Fill(row, C.bg)
  Style.Highlight(row, 0.08)
  row.stripe = Style.Rect(row, C.accent)
  row.stripe:SetPoint("TOPLEFT")
  row.stripe:SetPoint("BOTTOMLEFT")
  row.stripe:SetWidth(2)
  row.rateBar = Style.Rect(row, { C.accent[1], C.accent[2], C.accent[3], 0.15 })
  row.rateBar:SetPoint("TOPLEFT", COLUMNS.rate.right - COLUMNS.rate.width, -5)
  row.rateBar:SetHeight(SESSION_H - 10)
  row.mark = rowText(row, C.dim, "LEFT", MARK_X, ROW_TEXT_Y, 10)
  row.best = tagBox(row, BEST_W, 14)
  row.best:SetPoint("LEFT", COLUMNS.zone.x, 0)
  row.best.text:SetText("Best")
  row.best.text:SetTextColor(C.money[1], C.money[2], C.money[3])
  row.best.border(BEST_BORDER[1], BEST_BORDER[2], BEST_BORDER[3])
  row.zone = rowText(row, C.text, "LEFT", COLUMNS.zone.x, ROW_TEXT_Y, COLUMNS.zone.width)
  row.date = rowText(row, C.dim, "LEFT", COLUMNS.date.x, ROW_TEXT_Y, COLUMNS.date.width)
  row.time = rowText(row, C.dim, "RIGHT", COLUMNS.time.right, ROW_TEXT_Y, COLUMNS.time.width)
  row.haul = rowText(row, C.text, "RIGHT", COLUMNS.haul.right, ROW_TEXT_Y, COLUMNS.haul.width)
  row.rate = rowText(row, C.text, "RIGHT", COLUMNS.rate.right - 2, ROW_TEXT_Y, COLUMNS.rate.width - 4)
  row:SetScript("OnClick", function(self)
    -- The clicked row stays where it is on the page, whatever opens or
    -- closes above it (only this Session is open afterwards, or none).
    local place = self.entry.index - offset
    opened = opened ~= self.entry.session and self.entry.session or nil
    offset = self.entry.number - place
    Tab.Refresh()
  end)
  row:SetScript("OnEnter", showSessionTooltip)
  row:SetScript("OnLeave", ns.Game.HideTooltip)
  row.delete = Style.Button(row, "x", 18, 18, function() askDelete(row.entry.session) end)
  row.delete:SetPoint("RIGHT", -6, 0)
  return row
end

local function fillSession(row, entry)
  local s, isOpen = entry.session, entry.session == opened
  local now = ns.Game.Now()
  row.entry = entry
  -- Even rows slightly lighter; the opened one tinted, with the accent stripe.
  local fill = isOpen and OPEN_FILL or entry.number % 2 == 0 and EVEN_FILL or C.bg
  row.fill:SetVertexColor(fill[1], fill[2], fill[3], fill[4] or 1)
  row.stripe:SetShown(isOpen)
  row.mark:SetText(isOpen and "-" or "+")
  -- The best one: the Best tag in front of its zone.
  local isBest = s == view.best
  row.best:SetShown(isBest)
  local zoneX = isBest and COLUMNS.zone.x + BEST_W + 6 or COLUMNS.zone.x
  row.zone:ClearAllPoints()
  row.zone:SetPoint("TOPLEFT", zoneX, ROW_TEXT_Y)
  row.zone:SetWidth(COLUMNS.zone.x + COLUMNS.zone.width - zoneX)
  row.zone:SetText(zoneOf(s))
  local color = isOpen and C.accent or C.text
  row.zone:SetTextColor(color[1], color[2], color[3])
  row.date:SetText(ns.Format.ShortDate(ns.Game.DateParts(s.startedAt or s.stoppedAt), view.year) or "no date")
  row.time:SetText(ns.Format.Duration(ns.Session.RunningTime(s, now)))
  row.haul:SetText(money(ns.Session.Haul(s)))
  local rate = ns.Session.Rate(s, now)
  row.rate:SetText(money(rate))
  -- The Rate's bar: as wide as its share of the best Rate (at least 1 px).
  local width = view.bestRate and rate > 0 and math.max(1, math.floor(COLUMNS.rate.width * math.min(1, rate / view.bestRate) + 0.5)) or 0
  row.rateBar:SetShown(width > 0)
  if width > 0 then row.rateBar:SetWidth(width) end
  row.rateWidth = width
end

-- The parts of the opened Session's Haul: the split bar with its legend.
local function newSplitRow()
  local row = listRow("Frame", SPLIT_H)
  row.haulSplit = ns.SplitBar.New(row, LIST_W - INDENT - VALUE_INSET, 6, true)
  row.haulSplit:SetPoint("TOPLEFT", INDENT, -6)
  return row
end

local function fillSplit(row, entry)
  row.haulSplit:SetSplit(entry.split)
end

-- A line of text below the opened Session ("No items looted.").
local function newNoteRow()
  local row = listRow("Frame", NOTE_H)
  row.note = rowText(row, C.dim, "LEFT", INDENT, -3, 250)
  return row
end

local function fillNote(row, entry)
  row.note:SetText(entry.text)
end

-- One looted item of the opened Session: icon, name (in its quality colour,
-- from the link), count, price source as a tag, Item Value.
local function newItemRow()
  local row = listRow("Frame", ITEM_H)
  row.icon = Style.Icon(row, 14)
  row.icon:SetPoint("LEFT", INDENT, 0)
  row.name = rowText(row, C.text, "LEFT", ITEM_NAME_X, -3, ITEM_NAME_W)
  row.count = rowText(row, C.dim, "RIGHT", ITEM_COUNT_RIGHT, -3, 34)
  row.source = tagBox(row, 24, 14)
  row.source:SetPoint("RIGHT", row, "LEFT", ITEM_TAG_RIGHT, 0)
  row.value = rowText(row, C.text, "RIGHT", LIST_W - VALUE_INSET, -3, 80)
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
  -- An item the client did not know when it was looted has no value yet: "?".
  local tag = SOURCE_TAGS[item.source] or SOURCE_TAGS.none
  row.source:SetWidth(tag.width)
  row.source.text:SetText(tag.text)
  row.source.text:SetTextColor(tag.color[1], tag.color[2], tag.color[3])
  row.source.border(tag.border[1], tag.border[2], tag.border[3])
  row.value:SetText(item.value and money(item.value) or "?")
  local color = item.value and C.text or C.faint
  row.value:SetTextColor(color[1], color[2], color[3])
end

-- The kinds of entries of the list: a row's height, how one is made and
-- filled, and the rows made so far (reused).
local KINDS = {
  session = { height = SESSION_H, new = newSessionRow, fill = fillSession, rows = {} },
  split = { height = SPLIT_H, new = newSplitRow, fill = fillSplit, rows = {} },
  note = { height = NOTE_H, new = newNoteRow, fill = fillNote, rows = {} },
  item = { height = ITEM_H, new = newItemRow, fill = fillItem, rows = {} },
}

-- The list as it is shown, top first, in the order of the header: per saved
-- Session its entry (`number`: the how-manieth Session, `index`: the
-- how-manieth entry) and, for the opened one, the split bar of its Haul and
-- its items. Second result: how many are saved.
local function listEntries()
  local list, saved, found = {}, ns.App.Sorted(), false
  for number, s in ipairs(saved) do
    list[#list + 1] = { kind = "session", session = s, number = number, index = #list + 1 }
    if s == opened then
      found = true
      list[#list + 1] = { kind = "split", split = ns.Session.Split(s) }
      local items = ns.Session.ItemRows(s)
      for _, item in ipairs(items) do list[#list + 1] = { kind = "item", item = item } end
      if #items == 0 then list[#list + 1] = { kind = "note", text = "No items looted." } end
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

-- The header: the sortable columns' labels, the active one accent with "v"
-- (the highest first) or "^" (turned round) behind it.
local function refreshHeader()
  local by, reversed = ns.App.Sort()
  for key, header in pairs(headers) do
    local active = key == by
    header.label:SetText(header.text .. (active and (reversed and " ^" or " v") or ""))
    local color = active and C.accent or C.faint
    header.label:SetTextColor(color[1], color[2], color[3])
  end
end

local function refreshSaved()
  refreshHeader()
  local best, bestRate = ns.App.Best()
  view.best, view.bestRate, view.year = best, bestRate, ns.Game.Today()
  local list, count = listEntries()
  maxOffset = lastOffset(list)
  offset = math.max(0, math.min(offset, maxOffset))
  render(list)
  listEmptyText:SetShown(count == 0)
  local text = count == 0 and "" or (count .. " \194\183 total " .. money(ns.App.TotalHaul()))
  if maxOffset > 0 then text = text .. "  -  scroll for more" end
  savedText:SetText(text)
end

-- A label of the header at column `column`: plain text, or (with `by`) a
-- button that sorts the list by it.
local function headerLabel(head, text, column, by)
  local holder = head
  if by then
    holder = CreateFrame("Button", nil, head)
    holder:SetPoint("TOPLEFT", column.x or (column.right - column.width), 0)
    holder:SetSize(column.width, HEAD_H)
    Style.Highlight(holder, 0.08)
    holder:SetScript("OnClick", function()
      offset = 0 -- the new order from its top
      ns.App.SortBy(by)
    end)
  end
  local label = Style.Text(holder, "GameFontHighlightSmall", C.faint)
  label:SetWidth(column.width)
  label:SetWordWrap(false)
  if column.x then
    label:SetPoint("TOPLEFT", head, "TOPLEFT", column.x, -3)
    label:SetJustifyH("LEFT")
  else
    label:SetPoint("TOPRIGHT", head, "TOPLEFT", column.right, -3)
    label:SetJustifyH("RIGHT")
  end
  label:SetText(text)
  if by then
    holder.label, holder.text = label, text
    headers[by] = holder
  end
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

  -- The header: the columns' names, a line below them.
  local head = CreateFrame("Frame", nil, page)
  head:SetPoint("TOPLEFT", PAD, -LIST_TOP)
  head:SetSize(LIST_W, HEAD_H)
  local line = Style.Rect(head, C.line)
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  line:SetHeight(1)
  headerLabel(head, "ZONE", COLUMNS.zone)
  headerLabel(head, "DATE", COLUMNS.date, "date")
  headerLabel(head, "TIME", COLUMNS.time)
  headerLabel(head, "HAUL", COLUMNS.haul, "haul")
  headerLabel(head, "RATE / H", COLUMNS.rate, "rate")
  page.head = head
  page.headers = headers

  -- Clips the row that does not fit any more at the bottom.
  local scroll = CreateFrame("ScrollFrame", nil, page)
  scroll:SetPoint("TOPLEFT", PAD, -ROWS_TOP)
  scroll:SetSize(LIST_W, LIST_H)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", onWheel)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(LIST_W, LIST_H)
  scroll:SetScrollChild(content)
  page.list = scroll

  listEmptyText = Style.Text(page, "GameFontHighlightSmall", C.dim)
  listEmptyText:SetPoint("TOPLEFT", PAD, -ROWS_TOP - 4)
  listEmptyText:SetWidth(LIST_W)
  listEmptyText:SetJustifyH("LEFT")
  listEmptyText:SetText("No saved Sessions yet. Stop a Session and it is listed here.")
end

-- Ledger ------------------------------------------------------------------------

-- A text of the Ledger column in one line, `width` wide, from x at the
-- left (y down from the top of `parent`).
local function ledgerText(parent, template, color, x, y, width)
  local text = Style.Text(parent, template, color)
  text:SetPoint("TOPLEFT", x, -y)
  text:SetWidth(width)
  text:SetJustifyH("LEFT")
  text:SetWordWrap(false)
  return text
end

-- A change in green (a gain) or red (a loss), dim when 0; "-" (dim) when it
-- is not known.
local function setChange(text, copper)
  local color = not copper and C.dim or copper > 0 and UP or copper < 0 and DOWN or C.dim
  text:SetText(copper and Style.Coins(ns.Format.Change(copper)) or "-")
  text:SetTextColor(color[1], color[2], color[3])
end

-- "2026-12-09": the calendar date of a Ledger day.
local function dayText(day)
  local year, month, dayOfMonth = ns.Ledger.Date(day)
  return string.format("%04d-%02d-%02d", year, month, dayOfMonth)
end

-- What the mouse over a day of the chart shows: its date and its change.
local function showDayTooltip(hit)
  local entry = hit.entry
  if not entry then return end
  ns.Game.ShowTextTooltip(hit, dayText(entry.day) .. (hit.isToday and "  (today)" or ""), {
    entry.change and Style.Coins(ns.Format.Change(entry.change)) or "No character played",
  })
end

-- The chart's bars, one per day, today the last: height as the change (the
-- largest change of the days CHART_H, at least 1 px), a gain muted accent, a
-- loss muted red, today in the full colour; no bar for a day without
-- change or without any character played. `days`: Ledger:DailyChanges, nil
-- when the client gives no date (then the chart is empty).
local function refreshChart(days)
  local largest = 0
  for _, entry in ipairs(days or {}) do
    if entry.change then largest = math.max(largest, math.abs(entry.change)) end
  end
  for i, bar in ipairs(bars) do
    local entry = days and days[i]
    local change = entry and entry.change or 0
    bar.hit.entry = entry
    local height = largest > 0 and change ~= 0 and math.max(1, math.floor(CHART_H * math.abs(change) / largest + 0.5)) or 0
    bar:SetShown(height > 0)
    if height > 0 then
      bar:SetHeight(height)
      local color = change > 0 and (bar.hit.isToday and C.accent or GAIN_BAR) or (bar.hit.isToday and DOWN or LOSS_BAR)
      bar:SetVertexColor(color[1], color[2], color[3], 1)
    end
  end
end

-- Row i of the character list: a bar behind it as wide as its share of the
-- richest character's gold (accent at 11 % with a 2 px accent edge; `share`
-- nil: none), its name (accent for the logged-in character) and its gold.
local function setCharacterRow(i, name, copper, share, isCurrent)
  local row = characterRows[i]
  if not row then
    row = CreateFrame("Frame", nil, ledgerPanel)
    row:SetPoint("TOPLEFT", PAD, -CHARACTERS_Y - (i - 1) * (CHARACTER_H + CHARACTER_GAP))
    row:SetSize(LEDGER_IN, CHARACTER_H)
    row.share = Style.Rect(row, { C.accent[1], C.accent[2], C.accent[3], 0.11 })
    row.share:SetPoint("TOPLEFT")
    row.share:SetPoint("BOTTOMLEFT")
    row.edge = Style.Rect(row, C.accent)
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    row.name = ledgerText(row, "GameFontHighlightSmall", C.text, 8, 4, 150)
    row.value = Style.Text(row, "GameFontHighlightSmall", C.text)
    row.value:SetPoint("TOPRIGHT", -6, -4)
    row.value:SetJustifyH("RIGHT")
    characterRows[i] = row
  end
  -- At least the edge's width: a character with a little gold is still seen.
  local width = share and copper > 0 and math.max(2, math.floor(LEDGER_IN * math.min(1, share) + 0.5)) or 0
  row.share:SetShown(width > 0)
  row.edge:SetShown(width > 0)
  if width > 0 then row.share:SetWidth(width) end
  row.shareWidth = width
  row.name:SetText(name)
  local color = isCurrent and C.accent or share and C.text or C.dim
  row.name:SetTextColor(color[1], color[2], color[3])
  row.value:SetText(money(copper))
  row:Show()
end

local function refreshLedger()
  local view = ns.App.Ledger(CHART_DAYS) or { total = 0, characters = {} }
  local characters = view.characters
  countText:SetText(#characters == 0 and "TOTAL"
    or ("TOTAL \194\183 " .. #characters .. (#characters == 1 and " CHARACTER" or " CHARACTERS")))
  totalText:SetText(money(view.total))
  for _, change in ipairs(CHANGES) do setChange(changeTexts[change.days], ns.App.Change(change.days)) end
  refreshChart(view.days)
  emptyText:SetShown(#characters == 0)
  -- Every character while they fit, else one fewer and the rest summed in the last row.
  local richest = characters[1] and characters[1].gold or 0
  local named = #characters <= MAX_CHARACTERS and #characters or MAX_CHARACTERS - 1
  for i = 1, named do
    local c = characters[i]
    setCharacterRow(i, c.character, c.gold, richest > 0 and c.gold / richest or nil, c.character == view.current)
  end
  local rows = named
  if named < #characters then
    local rest = 0
    for i = named + 1, #characters do rest = rest + characters[i].gold end
    rows = named + 1
    setCharacterRow(rows, (#characters - named) .. " more", rest, nil, false)
  end
  for i = rows + 1, #characterRows do characterRows[i]:Hide() end
end

-- The chart: a frame CHART_H high with CHART_DAYS bars standing on a thin
-- baseline, BAR_GAP apart, together LEDGER_IN wide (6 or 7 px each); per
-- day a frame over its whole column for the mouse (the tooltip, also on a
-- day without a bar).
local function buildChart()
  local chart = CreateFrame("Frame", nil, ledgerPanel)
  chart:SetPoint("TOPLEFT", PAD, -CHART_Y)
  chart:SetSize(LEDGER_IN, CHART_H)
  local baseline = Style.Rect(chart, C.line)
  baseline:SetPoint("TOPLEFT", chart, "BOTTOMLEFT", 0, 0)
  baseline:SetSize(LEDGER_IN, 1)
  local step = (LEDGER_IN + BAR_GAP) / CHART_DAYS
  for i = 1, CHART_DAYS do
    local left, right = math.floor((i - 1) * step), math.floor(i * step) - BAR_GAP
    local bar = Style.Rect(chart, GAIN_BAR)
    bar:SetPoint("BOTTOMLEFT", left, 0)
    bar:SetWidth(right - left)
    bar.left, bar.width = left, right - left
    local hit = CreateFrame("Frame", nil, chart)
    hit:SetPoint("TOPLEFT", left, 0)
    hit:SetSize(right - left + BAR_GAP, CHART_H)
    hit.isToday = i == CHART_DAYS
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", showDayTooltip)
    hit:SetScript("OnLeave", ns.Game.HideTooltip)
    bar.hit = hit
    bars[i] = bar
  end
  ledgerPanel.chart, ledgerPanel.bars = chart, bars
  local ago = ledgerText(ledgerPanel, "GameFontHighlightSmall", C.faint, PAD, CHART_Y + CHART_H + 4, LEDGER_IN / 2)
  ago:SetText(CHART_DAYS .. " days ago")
  local today = Style.Text(ledgerPanel, "GameFontHighlightSmall", C.faint)
  today:SetPoint("TOPRIGHT", -PAD, -CHART_Y - CHART_H - 4)
  today:SetJustifyH("RIGHT")
  today:SetText("today")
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
  countText = ledgerText(ledgerPanel, "GameFontHighlightSmall", C.dim, PAD, LEDGER_COUNT_Y, LEDGER_IN)
  totalText = ledgerText(ledgerPanel, Style.Font("GameFontHighlightHuge", "GameFontHighlightLarge"), C.text,
    PAD, LEDGER_TOTAL_Y, LEDGER_IN)
  ledgerPanel.total = totalText
  -- The tiles: a label (dim) and the change below it.
  for i, change in ipairs(CHANGES) do
    local tile = CreateFrame("Frame", nil, ledgerPanel)
    tile:SetPoint("TOPLEFT", PAD + (i - 1) * (TILE_W + TILE_GAP), -TILES_Y)
    tile:SetSize(TILE_W, TILE_H)
    Style.Fill(tile, C.panel)
    Style.Border(tile, C.line)
    local label = ledgerText(tile, "GameFontHighlightSmall", C.dim, 7, 5, TILE_W - 12)
    label:SetText(change.label)
    changeTexts[change.days] = ledgerText(tile, "GameFontHighlightSmall", C.text, 7, 19, TILE_W - 12)
  end
  ledgerPanel.changes = changeTexts
  buildChart()
  local rule = Style.Rect(ledgerPanel, C.line)
  rule:SetPoint("TOPLEFT", PAD, -CHARACTERS_Y + 26)
  rule:SetPoint("TOPRIGHT", -PAD, -CHARACTERS_Y + 26)
  rule:SetHeight(1)
  local charactersHeading = Style.Text(ledgerPanel, "GameFontNormalSmall", C.accent)
  charactersHeading:SetPoint("TOPLEFT", PAD, -CHARACTERS_Y + 18)
  charactersHeading:SetText("Characters")
  ledgerPanel.characters = characterRows
  emptyText = Style.Text(ledgerPanel, "GameFontHighlightSmall", C.dim)
  emptyText:SetPoint("TOPLEFT", PAD, -CHARACTERS_Y - 4)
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
