-- GoldDigger: the Session window. Small, shown only while the character has
-- a Session: its running time, Haul and Rate, a Pause / Resume button and a
-- Stop button. Movable by its title bar; the position is kept in
-- GoldDiggerDB.window (per account).
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local SessionWindow = {}
ns.SessionWindow = SessionWindow

local WIDTH, PAD, TITLE_H, ROW_H, BUTTON_H = 190, 8, 22, 18, 20
local ROWS = { "Time", "Haul", "Rate" }
local HEIGHT = TITLE_H + PAD + #ROWS * ROW_H + PAD + BUTTON_H + PAD
local RENDER_EVERY = 1 -- seconds between renders of the running time

local frame, stateText, pauseButton
local values = {} -- the value text per row label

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
  stateText:SetText(running and "running" or "paused")
  local color = running and C.accent or C.dim
  stateText:SetTextColor(color[1], color[2], color[3])
  values.Time:SetText(ns.Format.Duration(ns.Session.RunningTime(s, now)))
  values.Haul:SetText(Style.Coins(ns.Format.Money(ns.Session.Haul(s))))
  values.Rate:SetText(Style.Coins(ns.Format.Money(ns.Session.Rate(s, now))) .. " / h")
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
  local name = Style.Text(title, "GameFontNormalSmall", C.accent)
  name:SetPoint("LEFT", PAD, 0)
  name:SetText("GoldDigger")
  stateText = Style.Text(title, "GameFontHighlightSmall", C.dim)
  stateText:SetPoint("RIGHT", -PAD, 0)
end

local function createRows()
  for i, label in ipairs(ROWS) do
    local y = -TITLE_H - PAD - (i - 1) * ROW_H
    local name = Style.Text(frame, "GameFontHighlightSmall", C.dim)
    name:SetPoint("TOPLEFT", PAD, y)
    name:SetText(label)
    values[label] = Style.Text(frame, "GameFontHighlightSmall", C.text)
    values[label]:SetPoint("TOPRIGHT", -PAD, y)
  end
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
  createRows()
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
