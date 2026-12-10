-- GoldDigger: the Session window (D1 of the design page). Small, shown only
-- while the character has a Session. The title bar: a square for the state
-- and the zone (accent while running, dim while paused) on the left, the
-- running time (dim) on the right. Below it the Rate big, "/ h" behind it,
-- the Haul in a row and a thin split bar of its parts; then a Pause /
-- Resume button and a Stop button. Movable by its title bar; the position
-- is kept in GoldDiggerDB.window (per account).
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
local HEIGHT = -BAR_Y + BAR_H + PAD + BUTTON_H + PAD
local RENDER_EVERY = 1 -- seconds between renders of the running time

local frame, dot, zoneText, timeText, rateText, haulText, splitBar, pauseButton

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

-- Content -----------------------------------------------------------------------------

local function render()
  local s = ns.App.Session()
  if not s then return end
  local now = ns.Game.Now()
  local running = s.state == "running"
  local color = running and C.accent or C.dim
  dot:SetVertexColor(color[1], color[2], color[3], 1)
  zoneText:SetText(type(s.zone) == "string" and s.zone or "GoldDigger")
  zoneText:SetTextColor(color[1], color[2], color[3])
  timeText:SetText(ns.Format.Duration(ns.Session.RunningTime(s, now)))
  rateText:SetText(Style.Coins(ns.Format.Money(ns.Session.Rate(s, now))))
  haulText:SetText(Style.Coins(ns.Format.Money(ns.Session.Haul(s))))
  splitBar:SetSplit(ns.Session.Split(s))
  pauseButton.label:SetText(running and "Pause" or "Resume")
end

local function createTitle()
  local title = CreateFrame("Frame", nil, frame)
  title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(TITLE_H)
  Style.Fill(title, C.title)
  title:EnableMouse(true)
  title:RegisterForDrag("LeftButton")
  title:SetScript("OnDragStart", function() frame:StartMoving() end)
  title:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    frame:SetUserPlaced(false) -- GoldDiggerDB keeps the position, not the layout cache
    savePosition()
  end)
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
  rateText = Style.Text(frame, "GameFontHighlightLarge", C.text)
  rateText:SetPoint("TOPLEFT", PAD, RATE_Y)
  frame.rate = rateText
  local perHour = Style.Text(frame, "GameFontHighlightSmall", C.dim)
  perHour:SetPoint("BOTTOMLEFT", rateText, "BOTTOMRIGHT", 4, 1)
  perHour:SetText("/ h")
  local haulLabel = Style.Text(frame, "GameFontHighlightSmall", C.dim)
  haulLabel:SetPoint("TOPLEFT", PAD, HAUL_Y)
  haulLabel:SetText("Haul")
  haulText = Style.Text(frame, "GameFontHighlightSmall", C.text)
  haulText:SetPoint("TOPRIGHT", -PAD, HAUL_Y)
  splitBar = ns.SplitBar.New(frame, WIDTH - 2 * PAD, BAR_H)
  splitBar:SetPoint("TOPLEFT", PAD, BAR_Y)
  frame.split = splitBar
end

local function createButtons()
  local w = (WIDTH - 3 * PAD) / 2
  pauseButton = Style.Button(frame, "Pause", w, BUTTON_H, function() ns.App.TogglePause() end)
  pauseButton:SetPoint("BOTTOMLEFT", PAD, PAD)
  frame.pause = pauseButton
  frame.stop = Style.Button(frame, "Stop", w, BUTTON_H, function() ns.App.Stop() end)
  frame.stop:SetPoint("BOTTOMRIGHT", -PAD, PAD)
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
  createTitle()
  createBody()
  createButtons()
  frame.sinceRender = 0
  frame:SetScript("OnUpdate", function(_, elapsed)
    frame.sinceRender = frame.sinceRender + elapsed
    if frame.sinceRender < RENDER_EVERY then return end
    frame.sinceRender = 0
    render()
  end)
  frame:SetScript("OnShow", restorePosition)
end

-- Shows the window with the character's Session, or hides it when there is none.
function SessionWindow.Refresh()
  if not ns.App.Session() then
    if frame then frame:Hide() end
    return
  end
  if not frame then create() end
  frame:Show()
  render()
end
