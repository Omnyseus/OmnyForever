-- SnackBar: the Missing window. What is not at hand of what the other
-- characters are to get by mail, one line for each item under its character:
-- how many are still in the bank of the character you play, and how many are
-- to be bought (App.MailMissing). It opens by itself when Fill mail finds
-- items that are not in the bags, from the SnackBar tab of the mail window and
-- by /snack missing. It stays open away from the mailbox and reads the bags
-- anew as they change, so a line goes when its items are taken out or bought.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Missing = {}
ns.Missing = Missing

local WIDTH, ROW_H, HEAD_H, FOOT_H, MIN_ROWS, MAX_ROWS = 340, 20, 22, 34, 3, 14
local BAR_H = 29 -- Style.Window's title bar and its border
local COL_BANK, COL_BUY, COL_W = -76, -14, 56
local DEFAULT = { point = "CENTER", relPoint = "CENTER", x = 280, y = 40 }
local EVENTS = { "BAG_UPDATE_DELAYED", "MAIL_SEND_SUCCESS", "MAIL_SEND_INFO_UPDATE" }

local window, body, bar, empty, more
local rows, lines = {}, {}
local offset, queued = 0, false

local function setColor(text, color) text:SetTextColor(color[1], color[2], color[3]) end
local function amount(n) return n > 0 and tostring(n) or "-" end

local function place()
  local p = ns.App.store and ns.App.store:MissingPosition() or DEFAULT
  window:ClearAllPoints()
  window:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
end

local function rowAt(i)
  local row = rows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, body)
  row.missingRow = true
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  row:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
  row:SetHeight(ROW_H)
  row.icon = Style.Icon(row, 16)
  row.icon:SetPoint("LEFT", 10, 0)
  row.buy = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.buy:SetPoint("RIGHT", COL_BUY, 0)
  row.buy:SetWidth(COL_W)
  row.buy:SetJustifyH("RIGHT")
  row.bank = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.bank:SetPoint("RIGHT", COL_BANK, 0)
  row.bank:SetWidth(COL_W)
  row.bank:SetJustifyH("RIGHT")
  row.name = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.name:SetPoint("RIGHT", row.bank, "LEFT", -6, 0)
  rows[i] = row
  return row
end

-- A line is a character (its sums) or one of its items.
local function fill(row, line)
  row.line = line
  row.icon:SetShown(line.itemID ~= nil)
  row.name:SetPoint("LEFT", line.itemID and 32 or 10, 0)
  row.name:SetText(line.name)
  row.bank:SetText(amount(line.bank))
  row.buy:SetText(amount(line.buy))
  if line.itemID then
    row.icon.icon:SetTexture(ns.App.Item(line.itemID).icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    setColor(row.name, C.text)
    setColor(row.bank, line.bank > 0 and C.warn or C.faint)
    setColor(row.buy, line.buy > 0 and C.accent or C.faint)
  else
    setColor(row.name, C.accent)
    setColor(row.bank, C.dim)
    setColor(row.buy, C.dim)
  end
end

-- Reads anew what is missing and shows it from the line scrolled to.
function Missing.Refresh()
  if not window or not window:IsShown() then return end
  lines = {}
  for _, entry in ipairs(ns.App.MailMissing()) do
    lines[#lines + 1] = { name = entry.name, bank = entry.bank, buy = entry.buy }
    for _, item in ipairs(entry.items) do lines[#lines + 1] = item end
  end
  local visible = math.max(MIN_ROWS, math.min(MAX_ROWS, #lines))
  offset = math.max(0, math.min(offset, #lines - visible))
  window:SetHeight(BAR_H + HEAD_H + visible * ROW_H + FOOT_H)
  body:SetHeight(visible * ROW_H)
  for i = 1, math.max(#rows, math.min(visible, #lines)) do
    local row, line = rowAt(i), i <= visible and lines[offset + i] or nil
    row:SetShown(line ~= nil)
    if line then fill(row, line) else row.line = nil end
  end
  bar:SetView(offset, visible, #lines, visible * ROW_H)
  local below = #lines - offset - visible
  more:SetText(below > 0 and (below .. " more: scroll with the mouse wheel")
    or "Bank: take them out of your bank. Buy: at the auction house.")
  empty:SetShown(#lines == 0)
end

-- Refreshes once shortly after: taking a stack out of the bank changes the
-- bags several times in a row.
function Missing.Queue()
  if queued or not window or not window:IsShown() then return end
  queued = true
  ns.Game.After(0.2, function()
    queued = false
    Missing.Refresh()
  end)
end

local function create()
  window = Style.Window(WIDTH, BAR_H + HEAD_H + MIN_ROWS * ROW_H + FOOT_H, "SnackBar  |cffeff4faMissing to send|r", {
    name = "OmnyForeverSnackBarMissing",
    onMoved = function(self)
      local point, _, relPoint, x, y = self:GetPoint(1)
      if point and ns.App.store then ns.App.store:SetMissingPosition(point, relPoint, x, y) end
    end,
  })
  if type(UISpecialFrames) == "table" then tinsert(UISpecialFrames, "OmnyForeverSnackBarMissing") end -- Escape closes it
  local item = Style.Text(window.body, "GameFontDisableSmall", C.faint)
  item:SetPoint("TOPLEFT", 10, -6)
  item:SetText("For")
  for _, column in ipairs({ { "Bank", COL_BANK }, { "Buy", COL_BUY } }) do
    local label = Style.Text(window.body, "GameFontDisableSmall", C.faint)
    label:SetPoint("TOPRIGHT", column[2], -6)
    label:SetWidth(COL_W)
    label:SetJustifyH("RIGHT")
    label:SetText(column[1])
  end
  body = CreateFrame("Frame", nil, window.body)
  body:SetPoint("TOPLEFT", 0, -HEAD_H)
  body:SetPoint("TOPRIGHT", 0, -HEAD_H)
  body:EnableMouseWheel(true)
  body:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta * 2
    Missing.Refresh()
  end)
  bar = Style.ScrollBar(window.body, 3, 100, function(n)
    offset = n
    Missing.Refresh()
  end)
  bar:SetPoint("TOPRIGHT", body, "TOPRIGHT", -4, 0)
  empty = Style.Text(body, "GameFontHighlightSmall", C.dim)
  empty:SetPoint("TOPLEFT", 10, -8)
  empty:SetPoint("RIGHT", -10, 0)
  empty:SetJustifyH("LEFT")
  empty:SetText("Nothing is missing: all there is to send is in your bags.")
  more = Style.Text(window.body, "GameFontDisableSmall", C.faint)
  more:SetPoint("BOTTOMLEFT", 10, 10)
  more:SetPoint("RIGHT", -10, 0)
  more:SetJustifyH("LEFT")
  more:SetWordWrap(false)
  for _, event in ipairs(EVENTS) do pcall(window.RegisterEvent, window, event) end
  window:SetScript("OnEvent", Missing.Queue)
end

-- Opens the window (made at the first time) at its saved place, from its top.
function Missing.Open()
  if not ns.App.store then return end
  if not window then create() end
  offset = 0
  place()
  window:Show()
  Missing.Refresh()
end

function Missing.Close() if window then window:Hide() end end

function Missing.IsShown() return window ~= nil and window:IsShown() end

-- The lines shown, as text (for the tests): "Name: 3 bank, 2 buy".
function Missing.Lines()
  local list = {}
  for _, row in ipairs(rows) do
    if row:IsShown() and row.line then
      list[#list + 1] = row.name:GetText() .. ": " .. row.bank:GetText() .. " bank, " .. row.buy:GetText() .. " buy"
    end
  end
  return list
end
