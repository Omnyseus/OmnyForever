-- Arcade: its Module Tab in the Omny Forever Hub, filling the page in two
-- columns of equal width. Left: Practice vs Bot, a Challenge by name, the group members with Omny Arcade (asked when
-- the tab shows) and the Challenge waiting for an answer. Right: the Stats
-- (totals and Classes | Opponents | Recent) and the settings.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Rules = ns.Rules

local Tab = {}
ns.Tab = Tab

local PAGE_W, PAGE_H = OmnyForever.PAGE_W, OmnyForever.PAGE_H -- the Hub's page area (838 x 489), published by the Core
local PAD, GAP = 16, 32 -- the page's edges, between the columns
local LEFT_W = math.floor((PAGE_W - 2 * PAD - GAP) / 2) -- 387
local RIGHT_X, RIGHT_W = PAD + LEFT_W + GAP, LEFT_W
local GROUP_TOP = 126 -- the first Group row
local ROW_H = 22
local ROWS = math.floor((PAGE_H - GROUP_TOP - 36) / ROW_H) -- 14, room for the Challenge waiting below
local STATUS_X = math.floor(LEFT_W * 0.4) -- a Group row's status
local LIST_TOP, LIST_ROW_H = 94, 18 -- the Stats list
local SETTINGS_H = 108 -- below the Stats list: a gap, the header, three switches, the bottom margin
local LIST_ROWS = math.floor((PAGE_H - LIST_TOP - SETTINGS_H) / LIST_ROW_H) -- 15
local SETTINGS_TOP = LIST_TOP + LIST_ROWS * LIST_ROW_H + 12
local VIEW_W = math.floor((RIGHT_W - 4) / 3) -- a Classes | Opponents | Recent button

local page, nameBox, groupRows, groupEmpty, pendingText, cancelBtn
local totalsText, rateText, viewButtons, listRows, listEmpty
local switches = {}
local view, listOffset, groupOffset = "Classes", 0, 0

local function S() return ns.App.session end

local STATUS = {
  ready = { "Ready", "hp" }, busy = { "In a Duel", "amber" }, dnd = { "Do not disturb", "dim" },
  version = { "Other Omny Arcade version", "low" }, asking = { "Asking...", "dim" }, none = { "No Omny Arcade", "faint" },
}

local function header(text, x, y)
  local fs = Style.Text(page, "GameFontHighlightSmall", C.dim)
  fs:SetPoint("TOPLEFT", x, y)
  fs:SetText(text)
  return fs
end

-- Left: play ---------------------------------------------------------------------------

local function challengeTyped()
  local name = (nameBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then return end
  if ns.App.Challenge(name) then nameBox:SetText("") end
  nameBox:ClearFocus()
end

local function buildLeft()
  header("CLASS DUEL", PAD, -12)
  local practice = Style.Button(page, "Practice vs Bot", 150, 24, function() ns.App.Practice() end)
  practice:SetPoint("TOPLEFT", PAD, -30)

  local box = CreateFrame("EditBox", nil, page)
  box:SetSize(200, 22)
  box:SetPoint("TOPLEFT", PAD, -64)
  box:SetAutoFocus(false)
  box:SetFontObject(GameFontHighlightSmall)
  box:SetTextInsets(6, 6, 0, 0)
  box:SetMaxLetters(48)
  Style.Fill(box, C.panel)
  Style.Border(box, C.line)
  box:SetScript("OnEnterPressed", challengeTyped)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  nameBox = box
  local placeholder = Style.Text(box, "GameFontDisableSmall", C.faint)
  placeholder:SetPoint("LEFT", 6, 0)
  placeholder:SetText("Player name")
  box:SetScript("OnTextChanged", function(self) placeholder:SetShown((self:GetText() or "") == "") end)
  local challenge = Style.Button(page, "Challenge", 76, 22, challengeTyped)
  challenge:SetPoint("LEFT", box, "RIGHT", 6, 0)
  local hint = Style.Text(page, "GameFontDisableSmall", C.faint)
  hint:SetPoint("TOPLEFT", PAD, -90)
  hint:SetText("or /oa duel <name>, or /oa duel with a player targeted")

  header("GROUP", PAD, -GROUP_TOP + 16)
  local refresh = Style.Button(page, "Refresh", 60, 16, function() ns.App.AskGroup() end)
  refresh:SetPoint("TOPLEFT", PAD + LEFT_W - 60, -GROUP_TOP + 18)
  groupRows = {}
  for i = 1, ROWS do
    local row = CreateFrame("Frame", nil, page)
    row:SetSize(LEFT_W, ROW_H)
    row:SetPoint("TOPLEFT", PAD, -GROUP_TOP - (i - 1) * ROW_H)
    if i % 2 == 0 then Style.Fill(row, C.panel) end
    row.name = Style.Text(row, "GameFontHighlightSmall", C.text)
    row.name:SetPoint("LEFT", 6, 0)
    row.status = Style.Text(row, "GameFontHighlightSmall", C.dim)
    row.status:SetPoint("LEFT", STATUS_X, 0)
    row.button = Style.Button(row, "Challenge", 76, 18, function() ns.App.Challenge(row.player) end)
    row.button:SetPoint("RIGHT", -2, 0)
    groupRows[i] = row
  end
  -- A raid has more members than rows: the mouse wheel scrolls them.
  local wheel = CreateFrame("Frame", nil, page)
  wheel:SetSize(LEFT_W, ROWS * ROW_H)
  wheel:SetPoint("TOPLEFT", PAD, -GROUP_TOP)
  wheel:EnableMouseWheel(true)
  wheel:SetScript("OnMouseWheel", function(_, delta)
    groupOffset = math.max(0, groupOffset - delta)
    Tab.Refresh()
  end)
  groupEmpty = Style.Text(page, "GameFontDisableSmall", C.faint)
  groupEmpty:SetPoint("TOPLEFT", PAD + 6, -GROUP_TOP - 6)
  groupEmpty:SetText("Join a party or raid to see players here.")

  pendingText = Style.Text(page, "GameFontHighlightSmall", C.accent)
  pendingText:SetPoint("BOTTOMLEFT", PAD, 14)
  cancelBtn = Style.Button(page, "Cancel", 60, 18, function() S():CancelChallenge() end)
  cancelBtn:SetPoint("BOTTOMLEFT", PAD + LEFT_W - 60, 11)
end

-- Right: Stats and settings ------------------------------------------------------------------

local function percent(r) return r.games > 0 and math.floor(100 * r.w / r.games + 0.5) or 0 end

local function listItems()
  local stats = ns.App.stats
  if not stats then return {} end
  local items = {}
  if view == "Classes" then
    for _, r in ipairs(stats:Classes()) do
      items[#items + 1] = { left = Style.PlayerName(Rules.Class(r.class).name, r.class),
        right = r.w .. "-" .. r.l .. (r.d > 0 and ("-" .. r.d) or ""), share = r.games > 0 and r.w / r.games or nil }
    end
  elseif view == "Opponents" then
    for _, r in ipairs(stats:Opponents()) do
      items[#items + 1] = { left = r.name, right = r.w .. "-" .. r.l .. (r.d > 0 and ("-" .. r.d) or "") }
    end
  else
    for _, r in ipairs(stats:Recent()) do
      local mark = r.result == "win" and Style.Colored("W", C.hp) or r.result == "loss" and Style.Colored("L", C.low) or "D"
      items[#items + 1] = { left = mark .. "  " .. tostring(r.opponent),
        right = (r.myClass and Rules.Class(r.myClass) and Rules.Class(r.myClass).name or "?") .. " vs "
          .. (r.theirClass and Rules.Class(r.theirClass) and Rules.Class(r.theirClass).name or "?") .. ", R" .. tostring(r.rounds) }
    end
  end
  return items
end

local function buildRight()
  header("STATS", RIGHT_X, -12)
  totalsText = Style.Text(page, "GameFontNormalLarge", C.text)
  totalsText:SetPoint("TOPLEFT", RIGHT_X, -28)
  rateText = Style.Text(page, "GameFontHighlightSmall", C.dim)
  rateText:SetPoint("TOPLEFT", RIGHT_X, -50)
  viewButtons = {}
  for i, name in ipairs({ "Classes", "Opponents", "Recent" }) do
    local b = Style.Button(page, name, VIEW_W, 18, function()
      view, listOffset = name, 0
      Tab.Refresh()
    end)
    b:SetPoint("TOPLEFT", RIGHT_X + (i - 1) * (VIEW_W + 2), -70)
    viewButtons[name] = b
  end
  local list = CreateFrame("Frame", nil, page)
  list:SetSize(RIGHT_W, LIST_ROWS * LIST_ROW_H)
  list:SetPoint("TOPLEFT", RIGHT_X, -LIST_TOP)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta)
    local max = math.max(0, #listItems() - LIST_ROWS)
    listOffset = math.max(0, math.min(max, listOffset - delta))
    Tab.Refresh()
  end)
  listRows = {}
  for i = 1, LIST_ROWS do
    local row = CreateFrame("Frame", nil, list)
    row:SetSize(RIGHT_W, LIST_ROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * LIST_ROW_H)
    if i % 2 == 1 then Style.Fill(row, C.panel) end
    row.left = Style.Text(row, "GameFontHighlightSmall", C.text)
    row.left:SetPoint("LEFT", 6, 0)
    row.right = Style.Text(row, "GameFontHighlightSmall", C.dim)
    row.right:SetPoint("RIGHT", -6, 0)
    row.bar = Style.Bar(row, 40, 3)
    row.bar:SetPoint("BOTTOMRIGHT", -6, 1)
    listRows[i] = row
  end
  listEmpty = Style.Text(list, "GameFontDisableSmall", C.faint)
  listEmpty:SetPoint("TOPLEFT", 6, -4)
  listEmpty:SetWidth(RIGHT_W - 12)
  listEmpty:SetJustifyH("LEFT")
  listEmpty:SetText("No Duels yet. Practice does not count.")

  header("SETTINGS", RIGHT_X, -SETTINGS_TOP)
  local settings = { { "dnd", "Do not disturb" }, { "sounds", "Sounds" }, { "emotes", "Auto-emotes (cheer, bow)" } }
  for i, s in ipairs(settings) do
    local key = s[1]
    local sw = Style.Switch(page, s[2], function(on) ns.App.SetSetting(key, on) end)
    sw:SetPoint("TOPLEFT", RIGHT_X, -SETTINGS_TOP - 18 - (i - 1) * 22)
    switches[key] = sw
  end
end

-- Refresh ----------------------------------------------------------------------------------

local function refreshGroup()
  local members = ns.Game.GroupMembers()
  local now = ns.Game.Now()
  local free = S():IsFree()
  groupOffset = math.max(0, math.min(groupOffset, #members - ROWS))
  for i, row in ipairs(groupRows) do
    local m = members[i + groupOffset]
    if m then
      row.player = m.name
      row.name:SetText(Style.PlayerName(Style.Short(m.name), m.class))
      local status = ns.App.lobby:Status(m.name, now)
      local st = STATUS[status] or STATUS.none
      row.status:SetText(st[1])
      local color = C[st[2]] or C.dim
      row.status:SetTextColor(color[1], color[2], color[3])
      row.button:SetShown(status == "ready" and free)
      row:Show()
    else
      row:Hide()
    end
  end
  groupEmpty:SetShown(#members == 0)
end

local function refreshPending()
  local s = S()
  if s.phase == "challenging" then
    local left = math.max(0, math.ceil(s.deadline - ns.Game.Now()))
    pendingText:SetText("Challenge sent to " .. Style.Short(s.opponent) .. "... " .. left .. "s")
    cancelBtn:Show()
  else
    pendingText:SetText(s:InDuel() and ("In a Duel with " .. Style.Short(s.opponent)) or "")
    cancelBtn:Hide()
  end
end

local function refreshStats()
  local stats = ns.App.stats
  local t = stats and stats:Totals() or { w = 0, l = 0, d = 0, games = 0 }
  totalsText:SetText(t.w .. " W  " .. t.l .. " L" .. (t.d > 0 and ("  " .. t.d .. " D") or ""))
  local streak = stats and stats:Streak()
  rateText:SetText(t.games > 0 and (percent(t) .. "% won" .. (streak and ("  -  streak " .. streak) or "")) or "")
  for name, b in pairs(viewButtons) do
    local color = name == view and C.accent or C.dim
    b.label:SetTextColor(color[1], color[2], color[3])
  end
  local items = listItems()
  for i, row in ipairs(listRows) do
    local item = items[i + listOffset]
    if item then
      row.left:SetText(item.left)
      row.right:SetText(item.right)
      row.bar:SetShown(item.share ~= nil)
      if item.share then row.bar:SetValue(item.share, 1); row.bar:SetColor(C.accent) end
      row:Show()
    else
      row:Hide()
    end
  end
  local empty = #items == 0 or t.games == 0
  listEmpty:SetShown(empty)
  if empty then for _, row in ipairs(listRows) do row:Hide() end end
end

function Tab.Refresh()
  if not page or not page:IsVisible() then return end
  refreshGroup()
  refreshPending()
  refreshStats()
  for key, sw in pairs(switches) do sw:SetOn(ns.App.Setting(key)) end
end

function Tab.Build(p)
  page = p
  buildLeft()
  buildRight()
  local elapsed = 0
  p:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.5 then return end
    elapsed = 0
    Tab.Refresh()
  end)
  p:SetScript("OnShow", function()
    ns.App.AskGroup()
    Tab.Refresh()
  end)
  ns.App.AskGroup()
  Tab.Refresh()
end
