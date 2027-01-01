-- SnackBar: the popups of the Setups page (UI/Tab.lua) that have settings in
-- them. A Bar's own settings, opened with the small button at its right: its
-- direction, and all of the common settings (UI/Settings.lua) it can have for
-- itself. And what a new Setup starts with: its name, its Snacks and the Setup whose Bars it copies.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Tab = ns.Tab

local function setColor(text, color) text:SetTextColor(color[1], color[2], color[3]) end

-- A popup over the whole page (not only its right side), with a title and an x.
local function popup(w, h, onClose)
  local frame = CreateFrame("Frame", nil, Tab.host)
  frame:SetSize(w, h)
  frame:SetFrameLevel((Tab.host:GetFrameLevel() or 0) + 30)
  Style.Fill(frame, C.panel)
  Style.Border(frame, C.popupLine, "OVERLAY")
  frame:EnableMouse(true)
  frame:Hide()
  frame.title = Style.Text(frame, "GameFontHighlightSmall", C.text)
  frame.title:SetPoint("TOPLEFT", 12, -11)
  frame.close = Style.CloseButton(frame, onClose)
  frame.close:SetPoint("TOPRIGHT", -1, -1)
  return frame
end

-- A Bar's own settings ------------------------------------------------------------------

-- Its pages. On the first are those every Bar has for itself, with the words for a
-- Bar that runs across and for one that runs down. The others show the common
-- value until the Bar gets its own: that one has a dot, and an x that takes it back.
local TABS = {
  { "Direction", 66, {
    { label = "Direction", key = "orientation", options = { { "Horizontal", "horizontal" }, { "Vertical", "vertical" } },
      note = "Across the screen, or down it." },
    { label = "Stays put", key = "anchor", options = { { "Left", "start", down = "Top" }, { "Center", "center" }, { "Right", "end", down = "Bottom" } },
      note = "The side of the Bar that stays in place when Snacks come and go (Hide empty, for example)." },
    { label = "After 12", key = "grow", options = { { "Down", "after", down = "Right" }, { "Up", "before", down = "Left" } },
      note = "Where the Snacks after the first 12 of this Bar go. The first line stays where it is." },
  } },
  { "Shape and size", 96, { "layout", "size", "gap", "scale", "background" } },
  { "What shows", 78, { "shown", "hideEmpty", "hideUsed", "showCooldown", "showOverlap" } },
  { "Warnings", 66, { "highlightMissing", "lowCount", "warnSeconds" } },
  { "Use", 38, { "clickToUse" } },
}
-- The same of the Reagent Bar (Snacks.REAGENT_BAR). Where it has nothing of its own it
-- is as the first Bar; beside that it runs as it does.
local function onItsOwn(settings) return not settings.reagentsDocked end
local REAGENT_TABS = {
  { "Place", 50, {
    { label = "Beside the first Bar", key = "reagentsDocked", move = true,
      note = "At the end of the first Bar, in line with its icons. Off: a place of their own, set with Move..." },
    { label = "Direction", key = "orientation", options = TABS[1][3][1].options, note = "Across the screen, or down it.", when = onItsOwn },
    { label = "Stays put", key = "anchor", options = TABS[1][3][2].options,
      note = "The side that stays in place when Reagents come and go.", when = onItsOwn },
  } },
  { "Shape and size", 96, { "size", "gap", "scale", "background" } },
  { "What shows", 78, {
    { label = "Show the Reagents", key = "shown", note = "Off: none of them on screen in this Setup, also when one is low." },
  } },
}
local PANEL_W, PANEL_H, ROW_H, OPTION_W = 376, 220, 30, 72
local TABS_Y, ROWS_Y, RESET_W = 34, 62, 18 -- where the tabs and the lines start; the room for the x at their right
local panel
local panels = {} -- of a Bar, and of the Reagent Bar (by what Tab.setting says)

-- One line of a page: its name and its control.
local function createRow(panel, def, y)
  local reagents = panel.defs == REAGENT_TABS
  local own = panel.tab ~= 1 -- a common setting, with an x
  local line = CreateFrame("Frame", nil, panel)
  line:SetPoint("TOPLEFT", 14, -y)
  line:SetSize(PANEL_W - 24, panel.rowH - 2)
  line:EnableMouse(true)
  line.key = def.key
  local label = Style.Text(line, "GameFontHighlightSmall", C.dim)
  label:SetPoint("LEFT")
  label:SetText(def.one or def.label)
  line.label = label
  local right = own and RESET_W or 0
  local function set(value) ns.App.SetBarSetting(panel.bar, def.key, value, panel.setup) end
  local function explain(owner)
    owner:SetScript("OnEnter", function()
      GameTooltip:SetOwner(line, "ANCHOR_NONE")
      GameTooltip:ClearAllPoints()
      GameTooltip:SetPoint("TOPRIGHT", panel, "TOPLEFT", -6, 0)
      GameTooltip:AddLine(def.one or def.label, 1, 1, 1)
      GameTooltip:AddLine(def.note, 0.7, 0.7, 0.7, true)
      if own then
        local like = reagents and def.key ~= "shown" and "the first Bar's" or "the common setting"
        GameTooltip:AddLine(line.dot:IsShown() and (reagents and "Only for the Reagents." or "Only for this Bar.") .. " The x at its right brings " .. like .. " back."
          or reagents and def.key ~= "shown" and "As the first Bar. A change here is for the Reagents only."
          or "As on the Settings page. A change here is for " .. (reagents and "the Reagents" or "this Bar") .. " only.", C.accent[1], C.accent[2], C.accent[3], true)
      end
      GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  explain(line)
  line.dot = Style.Rect(line, C.accent, "OVERLAY")
  line.dot:SetSize(5, 5)
  line.dot:SetPoint("RIGHT", line, "LEFT", -3, 0)
  line.dot:Hide()
  if own then
    line.reset = Style.CloseButton(line, function()
      GameTooltip:Hide()
      set(nil)
    end)
    line.reset:SetSize(RESET_W, 20)
    line.reset:SetPoint("RIGHT", 4, 0)
    line.reset:SetFrameLevel((line:GetFrameLevel() or 0) + 5) -- above the control
    line.reset.resets = def.key -- for tests/smoke.lua
  end
  if def.options then
    line.options = {}
    for k = #def.options, 1, -1 do
      local o = def.options[k]
      local b = Style.Button(line, o[1], OPTION_W, 20, function() set(o[2]) end)
      b:SetPoint("RIGHT", -right - (#def.options - k) * (OPTION_W + 4), 0)
      b.mark = Style.Rect(b, C.accent, "OVERLAY")
      b.mark:SetPoint("BOTTOMLEFT", 1, 1)
      b.mark:SetPoint("BOTTOMRIGHT", -1, 1)
      b.mark:SetHeight(2)
      explain(b)
      line.options[k] = b
    end
    function line.Refresh(settings)
      for k, o in ipairs(def.options) do
        local b, on = line.options[k], settings[def.key] == o[2]
        b.label:SetText(settings.orientation == "vertical" and o.down or o[1])
        b.mark:SetShown(on)
        setColor(b.label, on and C.accent or C.dim)
      end
    end
  elseif def.step then
    local function step(dir) ns.App.StepBarSetting(panel.bar, def.key, dir, panel.setup) end
    local plus = Style.Button(line, "+", 20, 20, function() step(1) end)
    plus:SetPoint("RIGHT", -right, 0)
    local value = Style.Text(line, "GameFontHighlightSmall", C.text)
    value:SetPoint("RIGHT", plus, "LEFT", -4, 0)
    value:SetWidth(64)
    value:SetJustifyH("CENTER")
    local minus = Style.Button(line, "-", 20, 20, function() step(-1) end)
    minus:SetPoint("RIGHT", value, "LEFT", -4, 0)
    explain(plus)
    explain(minus)
    function line.Refresh(settings) value:SetText(ns.Format.Setting(def.key, settings[def.key])) end
  else
    local s = Style.Switch(line, "", set)
    s:SetPoint("RIGHT", -right, 0)
    -- It takes clicks on its name at the left; a Switch's own area reaches far to
    -- the right, over the x.
    s:SetHitRectInsets(-(PANEL_W - 24 - right - 30), 0, -6, -6)
    explain(s)
    line.switch = s
    if def.move then
      line.move = Style.Button(line, "Move...", 64, 20, function()
        local core = ns.Bar.Editor()
        if core then core.OpenEditor(ns.Strip.ANCHOR) end
      end)
      line.move:SetPoint("RIGHT", s, "LEFT", -10, 0)
      line.move:SetFrameLevel((s:GetFrameLevel() or 0) + 2) -- above the switch, which reaches over the line
    end
    function line.Refresh(settings)
      s:SetOn(settings[def.key])
      if line.move then line.move:SetShown(not settings[def.key] and ns.Bar.Editor() ~= nil) end
    end
  end
  return line
end

-- Gives `panel` the tabs of its settings, `tabsY` below its top.
local function addTabs(panel, defs, tabsY, rowH)
  panel.defs, panel.tab, panel.rowsY, panel.rowH = defs, 1, tabsY + ROWS_Y - TABS_Y, rowH
  local rule = Style.Rect(panel, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", 12, -tabsY - 22)
  rule:SetPoint("TOPRIGHT", -12, -tabsY - 22)
  rule:SetHeight(1)
  panel.tabs, panel.pages = {}, {}
  local x = 8
  for t, def in ipairs(defs) do
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(def[2], 22)
    b:SetPoint("TOPLEFT", x, -tabsY)
    x = x + def[2] + 2
    b.label = Style.Text(b, "GameFontHighlightSmall", C.dim)
    b.label:SetPoint("CENTER", 0, 1)
    b.label:SetText(def[1])
    b.mark = Style.Rect(b, C.accent, "OVERLAY")
    b.mark:SetPoint("BOTTOMLEFT", 2, 0)
    b.mark:SetPoint("BOTTOMRIGHT", -2, 0)
    b.mark:SetHeight(2)
    b.dot = Style.Rect(b, C.accent, "OVERLAY") -- something on it is the Bar's own
    b.dot:SetSize(4, 4)
    b.dot:SetPoint("LEFT", b.label, "RIGHT", 2, 4)
    Style.Highlight(b, 0.1)
    b:SetScript("OnClick", function()
      panel.tab = t
      Tab.Refresh()
    end)
    panel.tabs[t] = b
    panel.pages[t] = {}
  end
  return panel
end

-- Fills `panel` in with the settings of Bar n (or the Reagent Bar) of Setup i.
local function fill(panel, n, i)
  panel.bar, panel.setup = n, i
  local settings, own
  if panel.defs == REAGENT_TABS then settings, own = ns.App.ReagentSettings(i)
  else settings, own = ns.App.BarSettings(n, i), ns.App.BarOwn(n, i) end
  for t, def in ipairs(panel.defs) do
    local rows, on, some = panel.pages[t], t == panel.tab, false
    for r, key in ipairs(def[3]) do
      if on and not rows[r] then
        rows[r] = createRow(panel, type(key) == "table" and key or ns.SettingsTab.ROW[key], panel.rowsY + (r - 1) * panel.rowH)
      end
      if t > 1 and own[type(key) == "table" and key.key or key] then some = true end
      if rows[r] then rows[r]:SetShown(on and not (type(key) == "table" and key.when and not key.when(settings))) end
    end
    for _, line in ipairs(on and rows or {}) do
      local mine = t == 1 or own[line.key] == true
      line.Refresh(settings)
      line.dot:SetShown(t > 1 and mine)
      setColor(line.label, mine and C.text or C.dim)
      if line.reset then line.reset:SetShown(mine) end
    end
    local b = panel.tabs[t]
    b.mark:SetShown(on)
    b.dot:SetShown(some)
    setColor(b.label, on and C.accent or C.dim)
  end
end

-- The settings of the Bar of Everything in my bags, on its page itself: a frame of
-- Tab.BAG_W x Tab.BAG_H with Fill(reagents), which shows those of its Reagents instead.
Tab.BAG_W, Tab.BAG_H = PANEL_W, 20 + ROWS_Y - TABS_Y + 5 * 26
function Tab.CreateBagSettings(pane)
  local frame = CreateFrame("Frame", nil, pane)
  frame:SetSize(Tab.BAG_W, Tab.BAG_H)
  frame.title = Style.Text(frame, "GameFontHighlightSmall", C.text)
  frame.title:SetPoint("TOPLEFT", 12, -2)
  local function part(defs)
    local f = CreateFrame("Frame", nil, frame)
    f:SetAllPoints()
    return addTabs(f, defs, 20, 26)
  end
  frame.bar = part(TABS)
  function frame.Fill(reagents)
    if reagents and not frame.reagents then frame.reagents = part(REAGENT_TABS) end
    frame.bar:SetShown(not reagents)
    if frame.reagents then frame.reagents:SetShown(reagents) end
    frame.title:SetText(reagents and "Reagent settings" or "Bar settings")
    if reagents then fill(frame.reagents, ns.Snacks.REAGENT_BAR, 0) else fill(frame.bar, 1, 0) end
  end
  return frame
end

-- Shows the settings of the Bar in Tab.setting (nil: none), left of `x`, its top at
-- `y` or as low as the page (`height`) allows.
function Tab.ShowBarPanel(x, y, height)
  local n = Tab.setting
  local defs = n == ns.Snacks.REAGENT_BAR and REAGENT_TABS or TABS
  if panel and (not n or panel.defs ~= defs) then panel:Hide() end
  if not n then return end
  panels[defs] = panels[defs] or addTabs(popup(PANEL_W, PANEL_H, function() Tab.ClosePopups() end), defs, TABS_Y, ROW_H)
  panel = panels[defs]
  Tab.barPanel = panel -- for tests/smoke.lua
  local i = Tab.BarsOpen()
  panel.title:SetText(defs == REAGENT_TABS and "Reagents of " .. (i == 0 and "Everything in my bags" or ns.App.Setups()[i].name)
    or ns.App.BarTitle(n, i))
  fill(panel, n, i)
  panel:ClearAllPoints()
  panel:SetPoint("TOPRIGHT", Tab.host, "TOPLEFT", x, -math.max(0, math.min(y, height - PANEL_H - 6)))
  panel:Show()
end

-- A new Setup ---------------------------------------------------------------------------

local FORM_W, FORM_H = 270, 206
local MENU_ROOM = 380 -- from the form's top to the end of its longest list
local form, menu
local start -- what it starts with: { kind = "copy", setup = name }, { kind = "none" } or { kind = "preset", preset, raid }
local like -- the name of the Setup whose Bars it copies
local typed -- the name is the player's own, no longer the one suggested

local function indexOf(name)
  for k, s in ipairs(ns.App.Setups()) do if s.name == name then return k end end
end

local function presetTitle(p, kind) return p.spec .. (kind == "dungeon" and " Dungeon" or " Raid") end

local function paint()
  form.snacks.text:SetText(start.kind == "copy" and ("Copy of " .. start.setup) or start.kind == "none" and "None yet"
    or ("Preset: " .. presetTitle(start.preset, start.raid)))
  form.bars.text:SetText(like)
  if not typed then form.name:SetText(start.kind == "preset" and presetTitle(start.preset, start.raid) or ns.App.FreeSetupName()) end
end

local function choose(what)
  start = what
  paint()
end

-- The Presets of a class, each as a choice.
local function presetItems(items, class)
  for _, p in ipairs(ns.Presets.ForClass(class)) do
    for _, kind in ipairs(p.dungeon and { "raid", "dungeon" } or { "raid" }) do
      items[#items + 1] = { text = presetTitle(p, kind), onClick = function() choose({ kind = "preset", preset = p, raid = kind }) end,
        active = start.preset == p and start.raid == kind }
    end
  end
  return items
end

local function classMenu()
  local items = { { heading = "Presets for" } }
  for _, class in ipairs(ns.Presets.Classes(ns.App.PlayerClass())) do
    items[#items + 1] = { text = ns.Presets.CLASS_NAMES[class], onClick = function()
      menu:Open(form.snacks, presetItems({ { heading = ns.Presets.CLASS_NAMES[class] } }, class), FORM_W - 24)
    end }
  end
  menu:Open(form.snacks, items, FORM_W - 24)
end

local function snacksMenu()
  local shown = ns.App.Setups()[Tab.Selected()].name
  local items = {
    { text = "Copy of " .. shown, active = start.kind == "copy", onClick = function() choose({ kind = "copy", setup = shown }) end },
    { text = "None yet", active = start.kind == "none", onClick = function() choose({ kind = "none" }) end },
  }
  local own = ns.App.PlayerClass()
  if ns.Presets.CLASS_NAMES[own] then
    items[#items + 1] = { heading = "Presets for " .. ns.Presets.CLASS_NAMES[own] }
    presetItems(items, own)
  end
  items[#items + 1] = { text = "Presets of all classes...", onClick = classMenu }
  menu:Open(form.snacks, items, FORM_W - 24)
end

local function barsMenu()
  local items = {}
  for _, s in ipairs(ns.App.Setups()) do
    items[#items + 1] = { text = s.name, active = s.name == like, onClick = function() like = s.name; paint() end }
  end
  menu:Open(form.bars, items, FORM_W - 24)
end

local function create()
  local from, bars = indexOf(start.setup) or Tab.Selected(), indexOf(like) or Tab.Selected()
  local name = form.name:GetText():match("^%s*(.-)%s*$")
  if name == "" then name = nil end
  local i
  if start.kind == "preset" then i = ns.App.ApplyPreset(start.preset, start.raid, bars, name)
  else i = ns.App.NewSetup(start.kind == "copy" and from or 0, bars, name) end
  if i then Tab.Select(i) end
end

local function createForm()
  form = popup(FORM_W, FORM_H, function() form:Hide() end)
  Tab.newForm = form -- for tests/smoke.lua
  form.title:SetText("New Setup")
  menu = Style.Menu(Tab.host)
  form.menu = menu
  form:SetScript("OnHide", function() menu:Close() end)
  local function label(text, y)
    local l = Style.Text(form, "GameFontHighlightSmall", C.dim)
    l:SetPoint("TOPLEFT", 12, -y)
    l:SetText(text)
  end
  local function field(y, onClick, tip, note)
    local b = Style.Button(form, "", FORM_W - 24, 22, function(self)
      form.name:ClearFocus()
      if menu:IsShown() then menu:Close() else onClick(self) end
    end)
    b:SetPoint("TOPLEFT", 12, -y)
    b.text = b.label
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -20, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    local arrow = Style.Text(b, "GameFontHighlightSmall", C.accent)
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetText("v")
    Tab.Tip(b, tip, note)
    return b
  end
  label("Name", 34)
  form.name = CreateFrame("EditBox", nil, form)
  form.name:SetSize(FORM_W - 24, 22)
  form.name:SetPoint("TOPLEFT", 12, -48)
  Style.Fill(form.name, C.bg)
  Style.Border(form.name, C.line)
  form.name:SetFontObject("GameFontHighlightSmall")
  form.name:SetTextInsets(8, 6, 0, 0)
  form.name:SetAutoFocus(false)
  form.name:SetMaxLetters(ns.Snacks.NAME_MAX)
  form.name:SetScript("OnTextChanged", function(_, byHand) if byHand then typed = true end end)
  form.name:SetScript("OnEnterPressed", create)
  form.name:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
    form:Hide()
  end)
  label("Snacks", 78)
  form.snacks = field(92, snacksMenu, "Its Snacks", "Those of the Setup shown, none, or a ready list for a class and spec from " .. ns.Presets.SOURCE .. ".")
  label("Bars like", 122)
  form.bars = field(136, barsMenu, "Bars like", "The new Setup gets a copy of that Setup's Bars: how many, their names, places and directions, and its Reagents. Each has its own from then on.")
  form.create = Style.Button(form, "Create", 80, 22, create)
  form.create:SetPoint("BOTTOMRIGHT", -12, 12)
  setColor(form.create.label, C.accent)
end

-- Opens the form at x, y of the page (`height` high), or closes it.
function Tab.OpenNew(x, y, height)
  if form and form:IsShown() then return form:Hide() end
  Tab.ClosePopups()
  if not form then createForm() end
  local shown = ns.App.Setups()[Tab.Selected()].name
  start, like, typed = { kind = "copy", setup = shown }, shown, false
  paint()
  form:ClearAllPoints()
  form:SetPoint("TOPLEFT", Tab.host, "TOPLEFT", x, -math.max(0, math.min(y, height - MENU_ROOM)))
  form:Show()
  form.name:SetFocus()
  form.name:HighlightText()
end

function Tab.CloseNew() if form then form:Hide() end end
