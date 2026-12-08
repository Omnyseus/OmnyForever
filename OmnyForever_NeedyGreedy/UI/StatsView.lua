-- NeedyGreedy: the Stats view of the Module Tab (UI/Tab.lua switches between
-- it and the History). On top the You card: the logged-in character's
-- Drops, Wins, Need/Greed/Pass Rate, Need Win Rate, Average Roll (next to the
-- fair 50.5) and Dry Streak. Below, the table of every player in the History
-- (Player, Drops, Wins, Need %, Need Win %, Ø Roll), sorted by a click on a
-- column header, scrolled with the mouse wheel; the Pinned Players on top
-- (a pin in front of each name toggles one), a thin line below them, and a
-- "Pinned only" switch. The columns of both are laid out for BASE_W and
-- spread over the width the view gets. Everything is worked out from the History
-- (Core/Stats.lua) each time it shows; the pins are kept by Core/Pins.lua.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local StatsView = {}
ns.StatsView = StatsView

local YOU_H = 58
local BASE_W = 566 -- the width the columns below are laid out for (the old Hub's page); Build spreads them
local ROW_H, INSET = 15, 7
-- The You card's columns: YOU and the name, then three columns of numbers.
local COLUMN_X = { 8, 150, 250, 360 }

-- The table below the You card: its header row, then one row per player.
local TABLE_TOP = YOU_H + 8
local HEADER_H, LINE_H = 16, 15
-- The table's columns: the field of Core/Stats.lua's player they show, the
-- header, x and width; numbers right-aligned. The pin stands in front of the
-- Player column.
local COLUMNS = {
  { field = "name", title = "Player", x = 22, w = 170, left = true },
  { field = "drops", title = "Drops", x = 200, w = 60 },
  { field = "wins", title = "Wins", x = 270, w = 60 },
  { field = "needRate", title = "Need %", x = 340, w = 70, percent = true },
  { field = "needWinRate", title = "Need Win %", x = 420, w = 80, percent = true },
  { field = "averageRoll", title = "Ø Roll", x = 510, w = 50, roll = true },
}
-- The sorted column's arrow: down for most first, up for least first.
local ARROW = { [true] = "|TInterface\\Buttons\\Arrow-Down-Up:10:10|t", [false] = "|TInterface\\Buttons\\Arrow-Up-Up:10:10|t" }

local PIN_SIZE = 14
local WHITE = "Interface\\Buttons\\WHITE8X8"

local view, you, tableFrame, headerButtons, emptyTable, pinnedOnlySwitch
local rows = {} -- reused row widgets
local visibleRows = 0 -- how many rows fit below the header
local sort = ns.Stats.DEFAULT_SORT -- for this session
local offset = 0 -- the first player shown
local lastPlayers = 0 -- how many players the table had last time

-- "Label value": the label dim, the value white.
local function cell(label, value)
  return Style.Colored(label, C.dim) .. " |cffffffff" .. value .. "|r"
end

-- You card ------------------------------------------------------------------------------

-- The You card: "YOU" and the name on the left, then three columns of "Label value".
local function createYou(width)
  you = CreateFrame("Frame", nil, view)
  you:SetSize(width, YOU_H)
  you:SetPoint("TOPLEFT", 0, 0)
  Style.Fill(you, C.panel)
  Style.Border(you, C.line)
  local label = Style.Text(you, "GameFontDisableSmall", C.accent)
  label:SetPoint("TOPLEFT", COLUMN_X[1], -INSET)
  label:SetText("YOU")
  you.name = Style.Text(you, "GameFontNormal", C.text)
  you.name:SetPoint("TOPLEFT", COLUMN_X[1], -INSET - ROW_H)
  you.name:SetWidth(COLUMN_X[2] - COLUMN_X[1] - 8)
  you.name:SetJustifyH("LEFT")
  you.name:SetWordWrap(false)
  -- grid[column][row], columns 2 to 4.
  you.grid = {}
  for col = 2, 4 do
    you.grid[col] = {}
    for row = 1, 3 do
      local fs = Style.Text(you, "GameFontHighlightSmall", C.text)
      fs:SetPoint("TOPLEFT", COLUMN_X[col], -INSET - (row - 1) * ROW_H)
      fs:SetJustifyH("LEFT")
      you.grid[col][row] = fs
    end
  end
  you.empty = Style.Text(you, "GameFontHighlightSmall", C.dim)
  you.empty:SetPoint("TOPLEFT", COLUMN_X[2], -INSET)
end

-- Fills the You card with s (Core/Stats.lua's player) for character `name`;
-- without Drops it says so.
local function fillYou(s, name, class)
  you.name:SetText(Style.PlayerName(name, class))
  local has = s ~= nil and (s.drops > 0 or s.wins > 0)
  you.empty:SetShown(not has)
  you.empty:SetText("No Drops yet for " .. name)
  local Stats = ns.Stats
  local texts = has and {
    [2] = { cell("Drops", s.drops), cell("Wins", s.wins), "" },
    [3] = { cell("Need", Stats.PercentText(s.needRate)), cell("Greed", Stats.PercentText(s.greedRate)),
      cell("Pass", Stats.PercentText(s.passRate)) },
    [4] = { cell("Need Win Rate", Stats.PercentText(s.needWinRate)),
      cell("Average Roll", Stats.RollText(s.averageRoll)) .. " " .. Style.Colored("(fair 50.5)", C.faint),
      cell("Dry Streak", s.dryStreak) .. " " .. Style.Colored("(longest " .. s.longestDryStreak .. ")", C.faint) },
  }
  for col = 2, 4 do
    for row = 1, 3 do
      local fs = you.grid[col][row]
      fs:SetShown(has)
      fs:SetText(has and texts[col][row] or "")
    end
  end
end

-- Player table ---------------------------------------------------------------------------

-- A cell's text: the number (a percent, a Roll or "–"), a percent grey for a
-- small sample (Stats.IsSmallSample).
local function cellText(column, s)
  local Stats, v = ns.Stats, s[column.field]
  if column.field == "name" then return Style.PlayerName(v, s.class) end
  if column.percent then
    local text = Stats.PercentText(v)
    return Stats.IsSmallSample(s) and Style.Colored(text, C.faint) or text
  end
  if column.roll then return Stats.RollText(v) end
  return tostring(v)
end

-- The header row: one button per column (a click sorts by it), a line below.
local function createHeader()
  headerButtons = {}
  for _, column in ipairs(COLUMNS) do
    local b = CreateFrame("Button", nil, tableFrame)
    b:SetSize(column.w, HEADER_H)
    b:SetPoint("TOPLEFT", column.x, 0)
    Style.Highlight(b)
    b.label = Style.Text(b, "GameFontNormalSmall", C.dim)
    b.label:SetPoint(column.left and "LEFT" or "RIGHT", column.left and 0 or -2, 0)
    b:SetScript("OnClick", function()
      sort = ns.Stats.SortBy(sort, column.field)
      StatsView.Refresh()
    end)
    b.column = column
    headerButtons[#headerButtons + 1] = b
  end
  local rule = Style.Rect(tableFrame, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", 0, -HEADER_H)
  rule:SetPoint("TOPRIGHT", 0, -HEADER_H)
  rule:SetHeight(1)
end

-- The header: the sorted column in gold with its arrow (down: most first).
local function showHeader()
  for _, b in ipairs(headerButtons) do
    local sorted = b.column.field == sort.column
    Style.ShowChosen(b.label, sorted)
    b.label:SetText(sorted and (b.column.title .. " " .. ARROW[sort.descending]) or b.column.title)
  end
end

-- A row's pin: the game's map pin where the client has it (grey and faint
-- while not pinned), else a small square (gold or faint).
local function showPin(b, pinned)
  local color = pinned and C.accent or C.faint
  if b.atlas then
    b.icon:SetDesaturated(not pinned)
    b.icon:SetAlpha(pinned and 1 or 0.4)
  else
    b.icon:SetVertexColor(color[1], color[2], color[3], 1)
  end
  b.pinned = pinned
end

-- The pin in front of row r's name: a click pins or unpins its player.
local function createPin(r)
  local b = CreateFrame("Button", nil, r)
  b:SetSize(PIN_SIZE, PIN_SIZE)
  b:SetPoint("LEFT", 3, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.atlas = ns.Game.PinIcon(b.icon)
  if b.atlas then
    b.icon:SetAllPoints()
  else
    b.icon:SetTexture(WHITE)
    b.icon:SetSize(7, 7)
    b.icon:SetPoint("CENTER")
  end
  Style.Highlight(b, 0.25)
  b:SetScript("OnClick", function()
    if ns.App.pins and r.player then ns.App.pins:Toggle(r.player.name) end
    StatsView.Refresh()
  end)
  b:SetScript("OnEnter", function(self)
    if not r.player then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.pinned and ("Unpin " .. r.player.name) or ("Pin " .. r.player.name), 1, 1, 1)
    GameTooltip:AddLine("Pinned Players stand on top of the table.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- The i-th row from the top (made the first time it is needed): its pin and one text per column.
local function tableRow(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Frame", nil, tableFrame)
  r:SetSize(tableFrame.width, LINE_H)
  r:SetPoint("TOPLEFT", 0, -(HEADER_H + 3 + (i - 1) * LINE_H))
  r.pin = createPin(r)
  r.cells = {}
  for c, column in ipairs(COLUMNS) do
    local fs = Style.Text(r, "GameFontHighlightSmall", C.text)
    fs:SetPoint("TOPLEFT", column.x, 0)
    fs:SetWidth(column.w - 2)
    fs:SetJustifyH(column.left and "LEFT" or "RIGHT")
    fs:SetWordWrap(false)
    r.cells[c] = fs
  end
  rows[i] = r
  return r
end

-- Keeps offset where the last row shown is at most the last player.
local function clampOffset(value)
  offset = math.max(0, math.min(value, lastPlayers - visibleRows))
end

-- The table below the You card, `width` wide down to `height`; the mouse wheel scrolls it a row at a time.
local function createTable(width, height)
  tableFrame = CreateFrame("Frame", nil, view)
  tableFrame:SetPoint("TOPLEFT", 0, -TABLE_TOP)
  tableFrame:SetSize(width, height - TABLE_TOP)
  tableFrame.width = width
  visibleRows = math.floor((height - TABLE_TOP - HEADER_H - 3) / LINE_H)
  createHeader()
  tableFrame:EnableMouseWheel(true)
  tableFrame:SetScript("OnMouseWheel", function(_, delta)
    clampOffset(offset - (delta > 0 and 1 or -1))
    StatsView.Refresh()
  end)
  emptyTable = Style.Text(tableFrame, "GameFontHighlightSmall", C.dim)
  emptyTable:SetPoint("TOPLEFT", COLUMNS[1].x, -(HEADER_H + 4))
  -- The thin line below the Pinned Players.
  tableFrame.pinnedLine = Style.Rect(tableFrame, C.accent, "OVERLAY")
  tableFrame.pinnedLine:SetHeight(1)
  tableFrame.pinnedLine:SetAlpha(0.5)
end

-- "Pinned only" at the right end of row (the History | Stats switch's row), shown with the Stats.
local PINNED_ONLY_LABEL_W = 62 -- the switch's label and the gap before it, right of the switch
local function createPinnedOnly(row)
  pinnedOnlySwitch = Style.Switch(view, "Pinned only", function(on)
    if ns.App.pins then ns.App.pins:SetPinnedOnly(on) end
    offset = 0
    StatsView.Refresh()
  end)
  pinnedOnlySwitch:SetPoint("RIGHT", row, "RIGHT", -PINNED_ONLY_LABEL_W, 0)
  -- Clickable up to the end of its label, not past the page's edge.
  pinnedOnlySwitch:SetHitRectInsets(0, -PINNED_ONLY_LABEL_W, -3, -3)
end

-- Fills the table with its rows (Stats.Table's), from offset + 1 on, the
-- line below the first pinnedCount; pinnedOnly: only Pinned Players asked for.
local function fillTable(players, pinnedCount, pinnedOnly)
  lastPlayers = #players
  clampOffset(offset)
  showHeader()
  for i = 1, visibleRows do
    local s = players[offset + i]
    if s then
      local r = tableRow(i)
      r.player = s
      showPin(r.pin, offset + i <= pinnedCount)
      for c, column in ipairs(COLUMNS) do r.cells[c]:SetText(cellText(column, s)) end
      r:Show()
    elseif rows[i] then
      rows[i].player = nil
      rows[i]:Hide()
    end
  end
  -- The line, when Pinned Players and others are both shown.
  local below = pinnedCount - offset
  local line = tableFrame.pinnedLine
  line:SetShown(below >= 1 and below < visibleRows and pinnedCount < #players)
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", 0, -(HEADER_H + 3 + below * LINE_H))
  line:SetPoint("TOPRIGHT", 0, -(HEADER_H + 3 + below * LINE_H))
  emptyTable:SetShown(#players == 0)
  emptyTable:SetText(pinnedOnly and "No Pinned Players yet. Pin one with the pin in front of the name."
    or "No players yet.")
end

-- View ---------------------------------------------------------------------------------

-- Spreads the columns laid out for BASE_W over `width`: every x and width
-- grows by the same factor, except the Player column's x (it stays after the
-- pin). Works from the laid-out values, so building again gives the same.
local BASE_COLUMN_X, BASE_COLUMNS = {}, {}
for i, x in ipairs(COLUMN_X) do BASE_COLUMN_X[i] = x end
for i, column in ipairs(COLUMNS) do BASE_COLUMNS[i] = { x = column.x, w = column.w } end
local function spread(width)
  local scale = width / BASE_W
  for i, column in ipairs(COLUMNS) do
    local base = BASE_COLUMNS[i]
    column.x = i > 1 and math.floor(base.x * scale) or base.x
    column.w = math.floor(base.w * scale)
  end
  for i = 2, #COLUMN_X do COLUMN_X[i] = math.floor(BASE_COLUMN_X[i] * scale) end
end

-- Builds the Stats view into a frame of `parent`, width x height at its top
-- left (x, y), its "Pinned only" switch at the right end of switchRow (the
-- frame of the History | Stats row); returns that frame (UI/Tab.lua shows
-- and hides it).
function StatsView.Build(parent, x, y, width, height, switchRow)
  view = CreateFrame("Frame", nil, parent)
  view:SetPoint("TOPLEFT", x, y)
  view:SetSize(width, height)
  spread(width)
  createYou(width)
  createTable(width, height)
  createPinnedOnly(switchRow)
  return view
end

-- Shows the Stats of the History as it is now.
function StatsView.Refresh()
  if not view then return end
  local players = ns.Stats.Players(ns.App.Drops())
  local character = ns.Game.Character()
  local s = ns.Stats.You(players, character)
  fillYou(s, s and s.name or ns.Stats.NamePart(character) or ns.Drop.SECRET, s and s.class or ns.Game.Class())
  local pins = ns.App.pins
  local pinnedOnly = pins ~= nil and pins:PinnedOnly()
  pinnedOnlySwitch:SetOn(pinnedOnly)
  local list, pinnedCount = ns.Stats.Table(players, sort, function(player) return pins ~= nil and pins:IsPinned(player.name) end,
    pinnedOnly)
  fillTable(list, pinnedCount, pinnedOnly)
end
