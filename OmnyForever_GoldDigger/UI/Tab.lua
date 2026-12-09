-- GoldDigger: its Module Tab in the Omny Forever Hub. Two columns:
--   left    the Session: what the character's Session is doing, the Start
--           button (Pause / Resume and Stop are in the Session window) and,
--           this far, how many Sessions are saved; the saved Sessions list
--           gets the rest of this column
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

local page, statusText, savedText, startButton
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
  local saved = #ns.App.Saved()
  savedText:SetText(saved == 1 and "1 saved Session" or (saved .. " saved Sessions"))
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
  savedText = Style.Text(page, "GameFontHighlightSmall", C.dim)
  savedText:SetPoint("TOPLEFT", PAD, -PAD - 80)
  local hint = Style.Text(page, "GameFontHighlightSmall", C.dim)
  hint:SetPoint("TOPLEFT", PAD, -PAD - 98)
  hint:SetText("/gd start, /gd pause, /gd resume, /gd stop")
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
  refreshLedger()
end

-- Builds the Module Tab into `p`, the empty page below the Hub's tab row
-- (OmnyForever.RegisterModule's `tab`; called once, the first time it shows).
function Tab.Build(p)
  page = p
  Style.Fill(page, C.panel)
  buildLedger()
  buildSession()

  page.sinceRefresh = 0
  page:SetScript("OnUpdate", function(_, elapsed)
    page.sinceRefresh = page.sinceRefresh + elapsed
    if page.sinceRefresh < REFRESH_EVERY then return end
    page.sinceRefresh = 0
    Tab.Refresh()
  end)
  page:SetScript("OnShow", Tab.Refresh) -- the Hub shows the page right after building it
  Tab.Refresh()
end
