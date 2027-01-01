-- SnackBar: the Reagent Bar of a Setup on the Setups page (UI/Tab.lua): a row below
-- the boxes of the Bars, with the Reagents (Core/Reagents.lua) this Setup shows
-- once they are low. It is no Bar: with the setting Show low Reagents it is always there, and what is on it counts
-- neither as Snacks nor toward the number of Bars. The + square lists the other
-- Reagents of the class, a right-click opens the menu of one, the small button at the right has
-- its place and look (UI/Popups.lua). Everything in my bags has
-- one too: there a click hides one, as it does an item, and it stays in its place.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Tab = ns.Tab

local BOX, TILE, GAP = Tab.BOX, Tab.TILE, Tab.TILE_GAP
local ICONS_X = 64 -- its name needs more room than "Bar 1"
local SMALL = 24 -- an icon where the page is too low for a full one, or the line too short
local NOTE = "Each shows once it is low. Not counted as Snacks."
local LIST_W, LINE_H, LINES, LIST_TOP = 290, 28, 7, 28
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"

-- The Tab keeps what is open: Tab.reagentAdding, whether the list shows (Tab.Dismiss ends it).

local function setColor(text, color) text:SetTextColor(color[1], color[2], color[3]) end

local function setup() return Tab.BarsOpen() end

local function name(r) return r.name or ("item " .. r.itemID) end

local function itemTip(owner, r, ...)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, r.itemID)) then GameTooltip:AddLine(name(r), 1, 1, 1) end
  local low = r.low and not r.unlearned
  local color = low and (r.count > 0 and C.warn or C.empty) or C.dim
  GameTooltip:AddLine(r.count .. " in your bags. Shows at " .. r.showAt .. " or fewer.", color[1], color[2], color[3])
  local use = ns.Reagents.UseText(r)
  if use ~= "" then GameTooltip:AddLine(use, 0.7, 0.7, 0.7, true) end
  for _, line in ipairs({ ... }) do GameTooltip:AddLine(line, C.accent[1], C.accent[2], C.accent[3], true) end
  GameTooltip:Show()
end

local function hideTip() GameTooltip:Hide() end

local function openShopping()
  Tab.Show("shop")
  ns.Shop.Part("reagents")
end

-- Hides a Reagent in Everything in my bags, or shows it again.
local function show(id, on)
  if not on then return ns.App.RemoveReagent(id, 0) end
  ns.App.SetReagent(id, "on", true, 0)
  Tab.Refresh()
end

-- The menu of a Reagent on the row. The Setup is the one it was opened for, while it is there.
local function menu(owner, r)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local of = setup()
  local named = of ~= 0 and ns.App.Setups()[of].name
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(name(r))
    root:CreateButton("Numbers on Shopping", openShopping)
    if of == 0 then return root:CreateButton(r.on and "Hide" or "Show", function() show(r.id, not r.on) end) end
    root:CreateButton("Remove", function()
      for i, s in ipairs(ns.App.Setups()) do if s.name == named then ns.App.RemoveReagent(r.id, i) end end
    end)
  end)
end

-- The menu of the row itself.
local function rowMenu(owner)
  local of = setup()
  if of == 0 or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local named = ns.App.Setups()[of].name
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Reagents")
    root:CreateButton("Settings", function()
      if setup() == of and not Tab.SettingOpen(ns.Snacks.REAGENT_BAR) then Tab.ToggleSetting(ns.Snacks.REAGENT_BAR) end
    end)
    Tab.CopyMenu(root, "Copy Reagents to", function(to)
      for i, s in ipairs(ns.App.Setups()) do if s.name == named then ns.App.CopyReagents(i, to) end end
    end)
  end)
end

local function createTile(bar, k)
  local b = Tab.Above(CreateFrame("Button", nil, bar.row))
  b.reagentTile = true
  b.art = Style.Icon(b, TILE)
  b.art:SetAllPoints()
  b.count = Style.Text(b.art, "NumberFontNormalSmall", C.text, "OVERLAY")
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b.cross = Tab.HiddenCross(b.art)
  Style.Highlight(b, 0.2)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local function enter(self)
    if setup() ~= 0 then return itemTip(self, self.reagent, "Click: its numbers on the Shopping page. Right-click: menu.") end
    itemTip(self, self.reagent, self.reagent.on and "Click: hide it. Right-click: menu." or "Hidden. Click: show it again. Right-click: menu.")
  end
  b:SetScript("OnClick", function(self, button)
    if ns.Game.CursorItem() then return ns.App.DropReagent(setup()) end
    Tab.ClosePopups()
    hideTip()
    if button == "RightButton" then return menu(self, self.reagent) end
    if setup() ~= 0 then return openShopping() end
    show(self.reagent.id, not self.reagent.on)
    enter(self)
  end)
  b:SetScript("OnReceiveDrag", function() ns.App.DropReagent(setup()) end)
  b:SetScript("OnEnter", enter)
  b:SetScript("OnLeave", hideTip)
  bar.tiles[k] = b
  return b
end

-- The list the + square opens --------------------------------------------------------------

local function createLine(bar, k)
  local list = bar.list
  local b = CreateFrame("Button", nil, list)
  b.reagentLine = true
  b:SetSize(LIST_W - 24, LINE_H - 2)
  b:SetPoint("TOPLEFT", 8, -(LIST_TOP + (k - 1) * LINE_H))
  b.art = Style.Icon(b, 22)
  b.art:SetPoint("LEFT", 2, 0)
  b.name = Style.Text(b, "GameFontHighlightSmall")
  b.name:SetPoint("LEFT", 32, 6)
  b.name:SetPoint("RIGHT", -4, 6)
  b.use = Style.Text(b, "GameFontDisableSmall", C.faint)
  b.use:SetPoint("LEFT", 32, -6)
  b.use:SetPoint("RIGHT", -4, -6)
  for _, text in ipairs({ b.name, b.use }) do
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
  end
  Style.Highlight(b, 0.12)
  b:SetScript("OnClick", function(self)
    hideTip()
    ns.App.SetReagent(self.reagent.id, "on", true, setup())
    Tab.Refresh()
  end)
  b:SetScript("OnEnter", function(self) itemTip(self, self.reagent, "Click: put it on.") end)
  b:SetScript("OnLeave", hideTip)
  list.lines[k] = b
  return b
end

local function createList(bar)
  local list = Tab.Popup(CreateFrame("Frame", nil, bar.pane))
  bar.list = list
  list.lines, list.offset = {}, 0
  list.title = Style.Text(list, "GameFontHighlightSmall", C.text)
  list.title:SetPoint("TOPLEFT", 10, -10)
  list.close = Style.CloseButton(list, function() Tab.ClosePopups() end)
  list.close:SetPoint("TOPRIGHT", -1, -1)
  local function scroll(to)
    list.offset = to
    hideTip()
    Tab.Refresh()
  end
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta) scroll(list.offset - delta) end)
  list.bar = Style.ScrollBar(list, 3, LINES * LINE_H, scroll)
  list.bar:SetPoint("TOPRIGHT", -5, -LIST_TOP)
end

-- Shows the Reagents that are not on the Bar, beside the + square (at x, y of the pane) or
-- above the row where the pane ends.
local function showList(bar, off, x, y, size, width, height)
  local open = Tab.reagentAdding and #off > 0
  Tab.reagentAdding = open or nil
  if bar.list then bar.list:SetShown(open or false) end
  if not open then return end
  if not bar.list then createList(bar) end
  local list = bar.list
  local lines = math.min(LINES, #off)
  list.offset = math.max(0, math.min(list.offset, #off - lines))
  for k = 1, math.max(lines, #list.lines) do
    local b, r = list.lines[k] or createLine(bar, k), k <= lines and off[list.offset + k] or nil
    b:SetShown(r ~= nil)
    if r then
      b.reagent = r
      b.art.icon:SetTexture(r.icon or QUESTION_MARK)
      b.art.icon:SetAlpha(r.unlearned and 0.45 or 1)
      b.name:SetText(name(r))
      setColor(b.name, r.unlearned and C.dim or Style.QUALITY[r.quality or 1] or C.text)
      b.use:SetText(r.count .. " in bags. " .. ns.Reagents.UseText(r))
    end
  end
  list.bar:SetView(list.offset, lines, #off, lines * LINE_H)
  list.title:SetText("Show once it is low")
  local h = LIST_TOP + lines * LINE_H + 6
  list:SetSize(LIST_W, h)
  list:ClearAllPoints()
  local beside = x + size + 6
  if beside + LIST_W <= width then list:SetPoint("TOPLEFT", bar.pane, "TOPLEFT", beside, -math.max(0, math.min(y, height - h)))
  else list:SetPoint("BOTTOMRIGHT", bar.pane, "TOPLEFT", x + size, -(y - BOX.top - 4)) end
  list:Show()
end

-- The row -----------------------------------------------------------------------------------

-- The Reagent Bar of `pane`: bar.Show(x, y, width, height) fills it in for the Setup
-- open there with its top at y (of the pane, `height` high); bar.row.top is y then.
function Tab.CreateReagentBar(pane)
  local bar = { pane = pane, tiles = {} }
  local row = CreateFrame("Frame", nil, pane)
  bar.row = row
  row.reagentRow = true
  row:SetFrameLevel((pane:GetFrameLevel() or 0) + 1)
  Style.Fill(row, C.bg)
  Style.Border(row, C.track)
  local edge = Style.Rect(row, C.accent, "OVERLAY")
  edge:SetPoint("TOPLEFT")
  edge:SetPoint("BOTTOMLEFT")
  edge:SetWidth(2)
  row.title = Style.Text(row, "GameFontHighlightSmall", C.dim)
  row.title:SetPoint("LEFT", 9, 0)
  row.title:SetText("Reagents")
  row.note = Style.Text(row, "GameFontDisableSmall", C.faint)
  row.note:SetPoint("RIGHT", -34, 0)
  row.note:SetText(NOTE)
  row:EnableMouse(true)
  local function take() ns.App.DropReagent(setup()) end
  row:SetScript("OnReceiveDrag", take)
  row:SetScript("OnMouseUp", function(self, button)
    if ns.Game.CursorItem() then return take() end
    Tab.ClosePopups()
    if button == "RightButton" then rowMenu(self) end
  end)
  row.turn = Tab.SettingsButton(row, ns.Snacks.REAGENT_BAR, "Settings of the Reagents",
    "Where they show on screen, which way they run, and their own size and look.")
  row.turn:SetPoint("BOTTOMRIGHT", -4, BOX.top + 1)
  local plus = Tab.Above(CreateFrame("Button", nil, row))
  row.plus = plus
  plus.setBorder = Style.Border(plus, C.track)
  Style.Highlight(plus, 0.2)
  local sign = Style.Text(plus, "GameFontNormalLarge", C.accent)
  sign:SetPoint("CENTER")
  sign:SetText("+")
  plus:SetScript("OnClick", function()
    if ns.Game.CursorItem() then return take() end
    local open = not Tab.reagentAdding
    Tab.ClosePopups()
    Tab.reagentAdding = open or nil
    hideTip()
    Tab.Refresh()
  end)
  plus:SetScript("OnReceiveDrag", take)
  Tab.Tip(plus, "Add a Reagent", "Click to choose what your spells or weapon use up. Or drop it here from your bags.")

  function bar.Show(x, y, width, height)
    local on, off = {}, {}
    for _, r in ipairs(ns.App.ReagentRows(setup())) do
      local to = (r.on or r.hidden and setup() == 0) and on or off
      to[#to + 1] = r
    end
    row:SetShown(ns.App.Settings().showReagents and #on + #off > 0)
    row.top = y
    if not row:IsShown() then
      if bar.list then bar.list:Hide() end
      return
    end
    local places = #on + (#off > 0 and 1 or 0)
    local size = (y + TILE + 2 * BOX.top > height or ICONS_X + places * (TILE + GAP) > width - 24) and SMALL or TILE
    local step = size + (size == TILE and GAP or 4)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", x, -y)
    row:SetSize(width, size + 2 * BOX.top)
    for k = 1, math.max(#on, #bar.tiles) do
      local b, r = bar.tiles[k] or createTile(bar, k), on[k]
      b:SetShown(r ~= nil)
      if r then
        b.reagent = r
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ICONS_X + (k - 1) * step, -BOX.top)
        local none = r.count == 0
        b.art.icon:SetTexture(r.icon or QUESTION_MARK)
        b.art.icon:SetDesaturated(none or r.unlearned ~= nil or not r.on)
        b.art.icon:SetAlpha((r.unlearned or not r.on) and 0.35 or 1)
        b.cross:SetShown(not r.on)
        b.count:SetText(r.on and tostring(r.count) or "")
        setColor(b.count, r.unlearned and C.dim or none and C.empty or r.low and C.warn or C.text)
      end
    end
    local plusX = ICONS_X + #on * step
    plus:SetShown(#off > 0)
    plus:SetSize(size, size)
    plus:ClearAllPoints()
    plus:SetPoint("TOPLEFT", plusX, -BOX.top)
    local c = Tab.reagentAdding and C.accent or C.track
    plus.setBorder(c[1], c[2], c[3], 1)
    row.note:SetShown(ICONS_X + places * step + (row.note:GetStringWidth() or 0) + 44 <= width)
    local settings = ns.App.ReagentSettings(setup())
    row.turn.Paint(settings.orientation == "vertical")
    showList(bar, off, x + plusX, y + BOX.top, size, x + width, height)
  end
  return bar
end
