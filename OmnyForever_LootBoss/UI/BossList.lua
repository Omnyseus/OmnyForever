-- LootBoss: the Bosses view of the Module Tab. Column heads (Boss, Real,
-- Today · character), then per dungeon a header line "▾ Blackrock Depths ...
-- 8 / 10 Reals today" and, while it is expanded, one row per Boss: its name,
-- the Real pill (✓ yes, ? unknown, ✗ no; a click marks it no or back) and
-- Today ("looted 21:32" or "open" for ✓ and ?, "–" for ✗). A click on a
-- header collapses it to that line (▸) or expands it again (Core/Fold.lua
-- decides which are expanded). The columns spread with the list's width
-- (Real at its middle). The mouse wheel scrolls it a few lines at a time;
-- "scroll for more" below the list says when it is longer than the view.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local BossList = {}
ns.BossList = BossList

local LINE_H, HEAD_H, HINT_H = 20, 16, 16 -- a line, the column heads above the list, the hint below it
local TODAY_GAP = 80 -- from the Real column to the Today column
local NAME_X, HEADER_X = 8, 22 -- a Boss's name, a dungeon's name (after its arrow)
-- The header's arrow: the client's dropdown arrow (pointing right, ▸),
-- turned a quarter clockwise (pointing down, ▾) while expanded.
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"
local WHEEL_LINES = 3

-- The Real Status looks: the pill's border and mark, the row's name colour.
local Q = { 0.780, 0.659, 1 } -- unknown (purple)
local NO = { 0.878, 0.424, 0.459 } -- no (red)
local LOOK = {
  yes = { border = C.accent, icon = "Interface\\RaidFrame\\ReadyCheck-Ready", name = C.text,
    tip = "Pays a Real." },
  unknown = { border = Q, label = "?", name = C.text, tip = "Not known yet whether it pays a Real." },
  no = { border = NO, icon = "Interface\\RaidFrame\\ReadyCheck-NotReady", name = C.faint,
    tip = "Pays no Real (marked by you)." },
}

local view, list, emptyText, moreText, todayHead
local listW, listH = 0, 0
local COL_REAL, COL_TODAY = 0, 0 -- x of the Real and Today columns, set by Build from the width
local lines = {} -- the line widgets, top first
local offset = 0 -- the first list item shown

local function hex(color)
  return string.format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
end

local function setColor(fs, color) fs:SetTextColor(color[1], color[2], color[3]) end

-- The Real pill of a row; a click toggles its Boss between no and the status before.
local function newPill(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(34, 16)
  Style.Fill(b, C.bg)
  b.setBorder = Style.Border(b, C.line)
  Style.Highlight(b)
  b.icon = b:CreateTexture(nil, "OVERLAY")
  b.icon:SetSize(14, 14)
  b.icon:SetPoint("CENTER")
  b.label = Style.Text(b, "GameFontHighlightSmall", C.text)
  b.label:SetPoint("CENTER")
  b:SetScript("OnClick", function(self) if self.bossID then ns.App.Toggle(self.bossID) end end)
  b:SetScript("OnEnter", function(self)
    local look = LOOK[self.status]
    if not look then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(look.tip, 1, 1, 1)
    GameTooltip:AddLine(self.status == "no" and "Click: undo" or "Click: mark as \"pays no Real\"", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local function showPill(pill, id, status)
  local look = LOOK[status] or LOOK.unknown
  pill.bossID, pill.status = id, status
  pill.setBorder(look.border[1], look.border[2], look.border[3])
  if look.icon then
    pill.icon:SetTexture(look.icon)
    pill.icon:Show()
  else
    pill.icon:Hide()
  end
  pill.label:SetText(look.label or "")
  setColor(pill.label, look.border)
end

-- Line i of the list: a dungeon header or a Boss row, filled by render.
local function line(i)
  if lines[i] then return lines[i] end
  local f = CreateFrame("Frame", nil, list)
  f:SetSize(listW - 2, LINE_H)
  f:SetPoint("TOPLEFT", 1, -1 - (i - 1) * LINE_H)
  f.bg = Style.Fill(f, C.title)
  f.name = Style.Text(f, "GameFontHighlightSmall", C.text)
  f.name:SetPoint("LEFT", NAME_X, 0)
  f.name:SetWidth(COL_REAL - 16)
  f.name:SetJustifyH("LEFT")
  f.sum = Style.Text(f, "GameFontHighlightSmall", C.dim)
  f.sum:SetPoint("RIGHT", -8, 0)
  f.sum:SetJustifyH("RIGHT")
  f.pill = newPill(f)
  f.pill:SetPoint("LEFT", COL_REAL, 0)
  f.today = Style.Text(f, "GameFontHighlightSmall", C.dim)
  f.today:SetPoint("LEFT", COL_TODAY, 0)
  f.today:SetJustifyH("LEFT")
  f.arrow = f:CreateTexture(nil, "OVERLAY")
  f.arrow:SetSize(12, 12)
  f.arrow:SetPoint("LEFT", 6, 0)
  f.arrow:SetTexture(ARROW)
  -- A header's whole line is the click target that folds it.
  f.toggle = CreateFrame("Button", nil, f)
  f.toggle:SetAllPoints()
  Style.Highlight(f.toggle, 0.08)
  f.toggle:SetScript("OnClick", function(self) if self.dungeon then ns.App.ToggleDungeon(self.dungeon) end end)
  lines[i] = f
  return f
end

local function showHeader(f, item, expanded)
  f.bg:Show()
  if expanded then f.arrow:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0) else f.arrow:SetTexCoord(0, 1, 0, 1) end
  local tint = expanded and C.text or C.dim
  f.arrow:SetVertexColor(tint[1], tint[2], tint[3])
  f.arrow:Show()
  f.name:SetPoint("LEFT", HEADER_X, 0)
  f.name:SetText(item.name)
  setColor(f.name, C.text)
  f.sum:SetText(hex(C.accent) .. item.paid .. "|r / " .. item.reals .. " Reals today")
  f.sum:Show()
  f.pill:Hide()
  f.today:Hide()
  f.toggle.dungeon = item.name
  f.toggle:Show()
end

local function showRow(f, boss)
  local look = LOOK[boss.status] or LOOK.unknown
  f.bg:Hide()
  f.arrow:Hide()
  f.toggle:Hide()
  f.name:SetPoint("LEFT", NAME_X, 0)
  f.name:SetText(boss.name)
  setColor(f.name, look.name)
  f.sum:Hide()
  showPill(f.pill, boss.id, boss.status)
  f.pill:Show()
  if boss.status == "no" then
    f.today:SetText("–")
    setColor(f.today, C.faint)
  elseif boss.paidAt then
    f.today:SetText("looted " .. ns.Game.Clock(boss.paidAt))
    setColor(f.today, C.accent)
  else
    f.today:SetText("open")
    setColor(f.today, C.warn)
  end
  f.today:Show()
end

local function visibleLines()
  return math.floor((listH - 2) / LINE_H)
end

function BossList.Refresh()
  if not (view and view:IsVisible()) then return end
  todayHead:SetText("Today · " .. ns.Game.Character())
  local all, shown = ns.App.BossLines(), visibleLines()
  offset = math.max(0, math.min(offset, #all - shown))
  for i = 1, shown do
    local item = all[offset + i]
    if item then
      local f = line(i)
      if item.header then showHeader(f, item.header, item.expanded) else showRow(f, item.boss) end
      f:Show()
    elseif lines[i] then
      lines[i]:Hide()
    end
  end
  emptyText:SetShown(#all == 0)
  moreText:SetShown(#all > shown)
end

-- Builds the view into page at x, y (TOPLEFT), w x h; returns its frame.
function BossList.Build(page, x, y, w, h)
  view = CreateFrame("Frame", nil, page)
  view:SetAllPoints()
  COL_REAL = math.floor(w / 2)
  COL_TODAY = COL_REAL + TODAY_GAP

  local heads = { { "Boss", 8 }, { "Real", COL_REAL }, { "Today", COL_TODAY } }
  for _, head in ipairs(heads) do
    local fs = Style.Text(view, "GameFontDisableSmall", C.faint)
    fs:SetPoint("TOPLEFT", x + head[2], y)
    fs:SetText(head[1])
    if head[1] == "Today" then todayHead = fs end
  end
  todayHead:SetWidth(w - COL_TODAY - 8) -- a long character name stops at the list's edge
  todayHead:SetJustifyH("LEFT")
  todayHead:SetWordWrap(false)

  listW, listH = w, h - HEAD_H - HINT_H
  -- Below the list, at its right end: clear of the column heads.
  moreText = Style.Text(view, "GameFontDisableSmall", C.faint)
  moreText:SetPoint("TOPRIGHT", view, "TOPLEFT", x + w, y - HEAD_H - listH - 3)
  moreText:SetText("scroll for more")
  list = CreateFrame("Frame", nil, view)
  list:SetPoint("TOPLEFT", x, y - HEAD_H)
  list:SetSize(listW, listH)
  Style.Fill(list, C.panel)
  Style.Border(list, C.line)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, offset - delta * WHEEL_LINES)
    BossList.Refresh()
  end)

  emptyText = Style.Text(list, "GameFontHighlightSmall", C.dim)
  emptyText:SetPoint("TOPLEFT", 8, -8)
  emptyText:SetText("No bosses yet. Kill a dungeon boss and it shows up here.")
  return view
end
