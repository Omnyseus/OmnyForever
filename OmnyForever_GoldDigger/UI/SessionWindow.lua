-- GoldDigger: the Session window (D1, D2 and D3 of the design page). Small,
-- shown only while the character has a Session, in one of two modes (kept
-- per account in GoldDiggerDB.compact; a right-click on the title bar or on
-- the bar, or /gd compact, switches):
--   normal (D1 + D2): the title bar with a square for the state and the zone
--     (accent while running, dim while paused) on the left, the running time
--     (dim) on the right. Below it the Rate big, "/ h" behind it, the Haul in
--     a row and a thin split bar of its parts; below a thin rule the loot
--     ticker, the last Loot Burst's 3 most valuable lines (the lower ones
--     fainter) and "+N more" for the rest; then a Pause / Resume button and
--     a Stop button.
--   compact (D3): one line, a stripe and a square for the state, the running
--     time, the Haul, the Rate in accent, two small buttons (pause / resume
--     and stop). As wide as its content.
-- Movable (left button) by the title bar or the bar; the position is kept in
-- GoldDiggerDB.window (per account), the same for both modes.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local SessionWindow = {}
ns.SessionWindow = SessionWindow

local WIDTH, PAD, TITLE_H, BUTTON_H = 190, 8, 22, 20
local DOT = 8 -- the state square
local RATE_Y = -TITLE_H - PAD -- the Rate's top; GameFontHighlightLarge is about 16 px high
local HAUL_Y = RATE_Y - 22 -- the Haul row's top (small text, about 10 px)
local BAR_Y, BAR_H = HAUL_Y - 16, 4 -- the split bar
local HEIGHT = -BAR_Y + BAR_H + PAD + BUTTON_H + PAD -- D1, without the ticker (108 px)
-- The loot ticker: a rule RULE_GAP below the split bar, then one line per
-- line of the Loot Burst (at most Session.RECENT) and one "+N more" line.
-- With n lines the window is TICKER_TOP + n * LINE_H taller.
local RULE_GAP, LINE_GAP, LINE_H = 6, 3, 14
local RULE_Y = BAR_Y - BAR_H - RULE_GAP
local TICKER_TOP = RULE_GAP + 1 + LINE_GAP -- from the split bar's bottom to the first line
local LINE_ALPHA = { 1, 0.85, 0.7 } -- the most valuable line first
local VALUE_W = 70 -- the ticker's value column ("+12g 34s 56c" is about 62 px)
-- The compact bar: its height, the stripe, the gaps, the buttons.
local COMPACT_H, STRIPE_W, GAP, ICON_BUTTON, BUTTON_GAP = 26, 3, 10, 18, 4
local EDGE = (COMPACT_H - ICON_BUTTON) / 2 -- px right of the stop button (as above and below it)
local DOT_X = 1 + STRIPE_W + 6 -- the square's left (the border is 1 px)
local RENDER_EVERY = 1 -- seconds between renders of the running time

local frame, normal, bar
local dot, zoneText, timeText, rateText, haulText, splitBar, pauseButton, rule
local lines = {}

-- Position ----------------------------------------------------------------------------

local function savePosition()
  if type(GoldDiggerDB) ~= "table" then return end
  local point, _, relPoint, x, y = frame:GetPoint(1)
  GoldDiggerDB.window = { point = point, relPoint = relPoint, x = x, y = y }
end

-- The saved position, else the left side of the screen, a bit above the middle.
local function restorePosition()
  frame:ClearAllPoints()
  local p = type(GoldDiggerDB) == "table" and GoldDiggerDB.window
  if type(p) == "table" and type(p.point) == "string" then
    frame:SetPoint(p.point, UIParent, type(p.relPoint) == "string" and p.relPoint or p.point,
      tonumber(p.x) or 0, tonumber(p.y) or 0)
  else
    frame:SetPoint("LEFT", UIParent, "LEFT", 40, 120)
  end
end

-- `handle` (the title bar, the compact bar) moves the window with the left
-- button; a right-click on it switches between normal and compact.
local function makeHandle(handle)
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function() frame:StartMoving() end)
  handle:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    frame:SetUserPlaced(false) -- GoldDiggerDB keeps the position, not the layout cache
    savePosition()
  end)
  handle:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then ns.App.ToggleCompact() end
  end)
end

-- Content -----------------------------------------------------------------------------

local function money(copper)
  return Style.Coins(ns.Format.Money(copper))
end

-- One line of the ticker for a line of the Loot Burst (Session.Ticker):
-- its money as "Money", an item by its name in its quality colour ("x2"
-- for more than one); on the right what it added, "?" while the item is
-- not valued yet.
local function fillLine(line, event)
  if event.money then
    line.name:SetText("Money")
    line.name:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
  else
    local name, color = ns.Format.LinkName(event.link)
    name = (name or ("item " .. tostring(event.id))) .. (event.count > 1 and (" x" .. event.count) or "")
    line.name:SetText(color and (color .. name .. "|r") or name)
    line.name:SetTextColor(C.text[1], C.text[2], C.text[3])
  end
  local value = event.money or event.value
  line.value:SetText(value and ("+" .. money(value)) or "?")
  local color = value and C.text or C.faint
  line.value:SetTextColor(color[1], color[2], color[3])
end

-- The ticker's last line: "+6 more" and what they added together (faint),
-- "?" when nothing of them is valued but some wait for their value.
local function fillMore(line, more)
  line.name:SetText("+" .. more.lines .. " more")
  line.value:SetText((more.value > 0 or not more.unvalued) and ("+" .. money(more.value)) or "?")
  for _, text in ipairs({ line.name, line.value }) do text:SetTextColor(C.faint[1], C.faint[2], C.faint[3]) end
end

-- The normal window: the title, the Rate, the Haul, the split bar and the
-- ticker; as tall as D1 plus the ticker's lines.
local function renderNormal(s, now, color)
  dot:SetVertexColor(color[1], color[2], color[3], 1)
  zoneText:SetText(type(s.zone) == "string" and s.zone or "GoldDigger")
  zoneText:SetTextColor(color[1], color[2], color[3])
  timeText:SetText(ns.Format.Duration(ns.Session.RunningTime(s, now)))
  rateText:SetText(money(ns.Session.Rate(s, now)))
  haulText:SetText(money(ns.Session.Haul(s)))
  splitBar:SetSplit(ns.Session.Split(s))
  pauseButton.label:SetText(s.state == "running" and "Pause" or "Resume")
  local shown, more = ns.Session.Ticker(s)
  for i, line in ipairs(lines) do
    if shown[i] then fillLine(line, shown[i]) end
    line:SetShown(shown[i] ~= nil)
  end
  local moreLine = lines[#lines]
  if more then fillMore(moreLine, more) end
  moreLine:SetShown(more ~= nil)
  local n = #shown + (more and 1 or 0)
  rule:SetShown(n > 0)
  frame:SetSize(WIDTH, HEIGHT + (n > 0 and (TICKER_TOP + n * LINE_H) or 0))
end

-- The compact bar: stripe, square, time, Haul, Rate, buttons; as wide as that.
local function renderCompact(s, now, color)
  local running = s.state == "running"
  local stripe = running and C.accent or C.track
  bar.stripe:SetVertexColor(stripe[1], stripe[2], stripe[3], 1)
  bar.dot:SetVertexColor(color[1], color[2], color[3], 1)
  bar.time:SetText(ns.Format.Duration(ns.Session.RunningTime(s, now)))
  bar.haul:SetText(money(ns.Session.Haul(s)))
  bar.rate:SetText(money(ns.Session.Rate(s, now)) .. " / h")
  bar.pause.label:SetText(running and "II" or ">")
  local texts = 0
  for _, text in ipairs({ bar.time, bar.haul, bar.rate }) do texts = texts + math.ceil(text:GetStringWidth() or 0) end
  frame:SetSize(DOT_X + DOT + 6 + texts + 3 * GAP + ICON_BUTTON + BUTTON_GAP + ICON_BUTTON + EDGE, COMPACT_H)
end

local function render()
  local s = ns.App.Session()
  if not s then return end
  local compact = ns.App.Compact()
  normal:SetShown(not compact)
  bar:SetShown(compact)
  local color = s.state == "running" and C.accent or C.dim
  if compact then renderCompact(s, ns.Game.Now(), color) else renderNormal(s, ns.Game.Now(), color) end
end

local function createTitle()
  local title = CreateFrame("Frame", nil, normal)
  title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(TITLE_H)
  Style.Fill(title, C.title)
  makeHandle(title)
  frame.title = title
  dot = Style.Rect(title, C.accent, "OVERLAY")
  dot:SetSize(DOT, DOT)
  dot:SetPoint("LEFT", PAD, 0)
  frame.dot = dot
  timeText = Style.Text(title, "GameFontHighlightSmall", C.dim)
  timeText:SetPoint("RIGHT", -PAD, 0)
  zoneText = Style.Text(title, "GameFontNormalSmall", C.accent)
  zoneText:SetPoint("LEFT", dot, "RIGHT", 6, 0)
  frame.zone = zoneText
  zoneText:SetWidth(WIDTH - PAD - DOT - 6 - 8 - 46 - PAD) -- left of the time ("1:00:00" is about 40 px)
  zoneText:SetJustifyH("LEFT")
  zoneText:SetWordWrap(false)
end

-- The Rate big with "/ h" behind it, the Haul row, the split bar.
local function createBody()
  rateText = Style.Text(normal, "GameFontHighlightLarge", C.text)
  rateText:SetPoint("TOPLEFT", PAD, RATE_Y)
  frame.rate = rateText
  local perHour = Style.Text(normal, "GameFontHighlightSmall", C.dim)
  perHour:SetPoint("BOTTOMLEFT", rateText, "BOTTOMRIGHT", 4, 1)
  perHour:SetText("/ h")
  local haulLabel = Style.Text(normal, "GameFontHighlightSmall", C.dim)
  haulLabel:SetPoint("TOPLEFT", PAD, HAUL_Y)
  haulLabel:SetText("Haul")
  haulText = Style.Text(normal, "GameFontHighlightSmall", C.text)
  haulText:SetPoint("TOPRIGHT", -PAD, HAUL_Y)
  splitBar = ns.SplitBar.New(normal, WIDTH - 2 * PAD, BAR_H)
  splitBar:SetPoint("TOPLEFT", PAD, BAR_Y)
  frame.split = splitBar
end

-- The loot ticker below a thin rule: one line per line of the Loot Burst,
-- name left, value right, the lower ones fainter; then the "+N more" line.
local function createTicker()
  rule = Style.Rect(normal, C.line)
  rule:SetPoint("TOPLEFT", PAD, RULE_Y)
  rule:SetPoint("TOPRIGHT", -PAD, RULE_Y)
  rule:SetHeight(1)
  frame.rule = rule
  for i = 1, ns.Session.RECENT + 1 do
    local line = CreateFrame("Frame", nil, normal)
    line:SetPoint("TOPLEFT", PAD, BAR_Y - BAR_H - TICKER_TOP - (i - 1) * LINE_H)
    line:SetSize(WIDTH - 2 * PAD, LINE_H)
    line:SetAlpha(LINE_ALPHA[i] or 1) -- the "+N more" line is faint by its colour
    line.name = Style.Text(line, "GameFontHighlightSmall", C.text)
    line.name:SetPoint("LEFT")
    line.name:SetWidth(WIDTH - 2 * PAD - VALUE_W - 6)
    line.name:SetJustifyH("LEFT")
    line.name:SetWordWrap(false)
    line.value = Style.Text(line, "GameFontHighlightSmall", C.text)
    line.value:SetPoint("RIGHT")
    line.value:SetWidth(VALUE_W)
    line.value:SetJustifyH("RIGHT")
    line.value:SetWordWrap(false)
    line:Hide()
    lines[i] = line
  end
  frame.ticker = lines
end

local function createButtons()
  local w = (WIDTH - 3 * PAD) / 2
  pauseButton = Style.Button(normal, "Pause", w, BUTTON_H, function() ns.App.TogglePause() end)
  pauseButton:SetPoint("BOTTOMLEFT", PAD, PAD)
  frame.pause = pauseButton
  frame.stop = Style.Button(normal, "Stop", w, BUTTON_H, function() ns.App.Stop() end)
  frame.stop:SetPoint("BOTTOMRIGHT", -PAD, PAD)
end

-- A small square button of the compact bar, its tooltip saying what it does.
local function iconButton(label, onClick, tooltip)
  local b = Style.Button(bar, label, ICON_BUTTON, ICON_BUTTON, onClick)
  b:SetScript("OnEnter", function(self) ns.Game.ShowTextTooltip(self, tooltip(), {}) end)
  b:SetScript("OnLeave", ns.Game.HideTooltip)
  return b
end

-- The compact bar (D3). FRIZQT has no pause or stop glyph: "II" / ">" and "X".
local function createCompact()
  bar = CreateFrame("Frame", nil, frame)
  bar:SetAllPoints()
  makeHandle(bar)
  frame.compact = bar
  bar.stripe = Style.Rect(bar, C.accent)
  bar.stripe:SetPoint("TOPLEFT", 1, -1)
  bar.stripe:SetPoint("BOTTOMLEFT", 1, 1)
  bar.stripe:SetWidth(STRIPE_W)
  bar.dot = Style.Rect(bar, C.accent, "OVERLAY")
  bar.dot:SetSize(DOT, DOT)
  bar.dot:SetPoint("LEFT", DOT_X, 0)
  bar.time = Style.Text(bar, "GameFontHighlightSmall", C.dim)
  bar.time:SetPoint("LEFT", bar.dot, "RIGHT", 6, 0)
  bar.haul = Style.Text(bar, "GameFontHighlightSmall", C.text)
  bar.haul:SetPoint("LEFT", bar.time, "RIGHT", GAP, 0)
  bar.rate = Style.Text(bar, "GameFontHighlightSmall", C.accent)
  bar.rate:SetPoint("LEFT", bar.haul, "RIGHT", GAP, 0)
  bar.stop = iconButton("X", function() ns.App.Stop() end, function() return "Stop and save the Session" end)
  bar.stop:SetPoint("RIGHT", -EDGE, 0)
  bar.pause = iconButton("II", function() ns.App.TogglePause() end, function()
    local s = ns.App.Session()
    return s and s.state == "paused" and "Resume the Session" or "Pause the Session"
  end)
  bar.pause:SetPoint("RIGHT", bar.stop, "LEFT", -BUTTON_GAP, 0)
  bar:Hide()
end

local function create()
  frame = CreateFrame("Frame", "GoldDiggerSessionWindow", UIParent)
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetFrameStrata("MEDIUM")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:Hide()
  Style.Fill(frame, C.bg)
  Style.Border(frame, C.line, "OVERLAY")
  normal = CreateFrame("Frame", nil, frame)
  normal:SetAllPoints()
  frame.normal = normal
  createTitle()
  createBody()
  createTicker()
  createButtons()
  createCompact()
  frame.sinceRender = 0
  frame:SetScript("OnUpdate", function(_, elapsed)
    frame.sinceRender = frame.sinceRender + elapsed
    if frame.sinceRender < RENDER_EVERY then return end
    frame.sinceRender = 0
    render()
  end)
  frame:SetScript("OnShow", restorePosition)
end

-- Shows the window with the character's Session (normal or compact), or
-- hides it when there is none.
function SessionWindow.Refresh()
  if not ns.App.Session() then
    if frame then frame:Hide() end
    return
  end
  if not frame then create() end
  frame:Show()
  render()
end
