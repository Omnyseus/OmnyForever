-- GoldDigger: its Module Tab in the Omny Forever Hub. This far a placeholder:
-- what the character's Session is doing, the Start button (Pause / Resume and
-- Stop are in the Session window) and how many Sessions are saved. The saved
-- Sessions and the Ledger follow.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAD = 16
local REFRESH_EVERY = 1 -- seconds, while a Session is shown

local page, statusText, savedText, startButton

local function statusLine(s)
  if not s then return "No Session. Start one when you begin to farm." end
  local now = ns.Game.Now()
  return string.format("Session %s%s: %s, Haul %s, Rate %s / h", s.state, s.zone and (" (" .. s.zone .. ")") or "",
    ns.Format.Duration(ns.Session.RunningTime(s, now)), Style.Coins(ns.Format.Money(ns.Session.Haul(s))),
    Style.Coins(ns.Format.Money(ns.Session.Rate(s, now))))
end

-- Shows the Session and the saved Sessions as they are now (when the tab is open).
function Tab.Refresh()
  if not (page and page:IsVisible()) then return end
  local s = ns.App.Session()
  statusText:SetText(statusLine(s))
  startButton:SetShown(s == nil)
  local saved = #ns.App.Saved()
  savedText:SetText(saved == 1 and "1 saved Session" or (saved .. " saved Sessions"))
end

-- Builds the Module Tab into `p`, the empty page below the Hub's tab row
-- (OmnyForever.RegisterModule's `tab`; called once, the first time it shows).
function Tab.Build(p)
  page = p
  Style.Fill(page, C.panel)
  local heading = Style.Text(page, "GameFontNormal", C.accent)
  heading:SetPoint("TOPLEFT", PAD, -PAD)
  heading:SetText("Session")
  statusText = Style.Text(page, "GameFontHighlightSmall", C.text)
  statusText:SetPoint("TOPLEFT", PAD, -PAD - 24)
  startButton = Style.Button(page, "Start Session", 110, 22, function() ns.App.Start() end)
  startButton:SetPoint("TOPLEFT", PAD, -PAD - 46)
  page.start = startButton
  savedText = Style.Text(page, "GameFontHighlightSmall", C.dim)
  savedText:SetPoint("TOPLEFT", PAD, -PAD - 80)
  local hint = Style.Text(page, "GameFontHighlightSmall", C.dim)
  hint:SetPoint("TOPLEFT", PAD, -PAD - 98)
  hint:SetText("/gd start, /gd pause, /gd resume, /gd stop")

  page.sinceRefresh = 0
  page:SetScript("OnUpdate", function(_, elapsed)
    page.sinceRefresh = page.sinceRefresh + elapsed
    if page.sinceRefresh < REFRESH_EVERY then return end
    page.sinceRefresh = 0
    if ns.App.Session() then Tab.Refresh() end
  end)
  page:SetScript("OnShow", Tab.Refresh) -- the Hub shows the page right after building it
  Tab.Refresh()
end
