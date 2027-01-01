-- SnackBar: the Settings sub-tab (UI/Tab.lua shows it). On the left the groups
-- of settings, on the right those of the group picked, one line each; the
-- tooltip of a line says what it does. These are the common settings: they count for
-- every Bar of every Setup that has none of its own (UI/Popups.lua).
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Format = ns.Format

local Page = {}
ns.SettingsTab = Page

local PAD, LEFT_W = 16, 212
local ROW_Y, ROW_H, MAX_W = 46, 36, 600
local SELECTED = { 0.153, 0.2, 0.271, 1 }
local QUIET = { 0.765, 0.808, 0.855 }
local TIP_X = 170 -- the tooltips stand between the names and the buttons of the lines

-- The groups in their order. A setting is a switch, a choice (options) or a
-- number (step). `one` is its name where it is about a single Bar. Those a Bar
-- can have for itself are Snacks.BAR_KEYS.
local GROUPS = {
  { title = "Shape and size", rows = {
    { label = "Layout", key = "layout", options = { { "One Bar", "one" }, { "Stacked", "stacked" } },
      note = "One Bar: each icon shows its count and the time left of its Buff. Stacked: the times get a bar of their own on top of the icons." },
    { label = "Icon size", key = "size", step = true, note = "How big the icons are." },
    { label = "Spacing", key = "gap", step = true, note = "The room between two icons." },
    { label = "Scale", key = "scale", step = true, note = "Makes the whole Bar bigger or smaller, its texts too." },
    { label = "Background", key = "background", note = "A dark panel behind the icons." },
  }, hint = "A Bar can have its own size, look and more, and always has its own direction: click the small button at its right on the Setups page." },
  { title = "What shows", rows = {
    { label = "Show the Bars", one = "Show this Bar", key = "shown", note = "Off: not on screen. The common switch also hides the Reagents."
      .. " How many Bars a Setup has is set on the Setups page." },
    { label = "Show low Reagents", key = "showReagents", note = "What your spells or weapon use up, such as Symbol of Kings, an Ankh or arrows,"
      .. " shows beside the first Bar once you are low on it. Each Setup then has a row Reagents on the Setups page to choose them."
      .. " Shopping and Auto-buy work without it." },
    { label = "Hide empty", key = "hideEmpty", note = "Leaves out a Snack with none left in the bags and no Buff running." },
    { label = "Hide used", key = "hideUsed", note = "Leaves out a Snack while its Buff runs, until it has as little time left as Running out says"
      .. " (or has ended, with Running out at never). In combat the Bar waits until it ends." },
    { label = "Show cooldowns", key = "showCooldown", note = "The item's cooldown as a swipe over its icon, as in your bags: the short wait"
      .. " after any use, the shared potion cooldown, a food's own." },
    { label = "Show what doesn't stack", key = "showOverlap", note = "Scrolls and some elixirs don't stack with the class Buff of their stat, nor"
      .. " with each other. Marked \"class\" or \"other\" (grey) while such a Buff is on you, and \"ask\" (blue) when a class that casts it"
      .. " is in your group or you are one." },
  } },
  { title = "Warnings", rows = {
    { label = "Highlight missing Buffs", key = "highlightMissing", note = "Marks a Snack red while its Buff is not running (only Snacks"
      .. " SnackBar has seen give a Buff)." },
    { label = "Low count", key = "lowCount", step = true, note = "At or below this the count is bigger and orange." },
    { label = "Running out", key = "warnSeconds", step = true, note = "A Buff with this little time left turns orange. A time with ~ is an"
      .. " estimate: in combat the game may hide your buffs." },
  } },
  { title = "Using Snacks", rows = {
    { label = "Click to use", key = "clickToUse", note = "A click on an icon of the Bar uses that Snack." },
    { label = "Ask before replacing", key = "askReplace", note = "Stones, oils and poisons go on the main hand, then on the off hand. When every"
      .. " weapon already has an enchant, a click asks which to replace (not in combat). Off: the one that runs out first is replaced." },
    { label = "Twins count as one", key = "twins", note = "A food stands for every food with the very same Well Fed. The Bar counts all of them"
      .. " in your bags and a click eats the one you have fewest of; the Shopping page buys the cheapest. Off: only the food you picked counts." },
  } },
}
Page.ROW = {} -- key -> its line above
for _, group in ipairs(GROUPS) do
  for _, def in ipairs(group.rows) do Page.ROW[def.key] = def end
end

local view, title, scope
local current = 1
local groupRows = {}

local function setColor(text, color) text:SetTextColor(color[1], color[2], color[3]) end

-- Marks a button as the picked one of its line.
local function setChosen(b, on)
  if not b.mark then
    b.mark = Style.Rect(b, C.accent, "OVERLAY")
    b.mark:SetPoint("BOTTOMLEFT", 1, 1)
    b.mark:SetPoint("BOTTOMRIGHT", -1, 1)
    b.mark:SetHeight(2)
  end
  b.mark:SetShown(on)
  setColor(b.label, on and C.accent or C.dim)
end

local function createLine(host, def, y)
  local line = CreateFrame("Frame", nil, host)
  line:SetPoint("TOPLEFT", 0, -y)
  line:SetPoint("TOPRIGHT", 0, -y)
  line:SetHeight(ROW_H)
  line:EnableMouse(true)
  local rule = Style.Rect(line, C.line, "BORDER")
  rule:SetPoint("TOPLEFT")
  rule:SetPoint("TOPRIGHT")
  rule:SetHeight(1)
  -- One place for the whole line, so that it stays put on the way to a button.
  local function explain(owner)
    owner:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_NONE")
      GameTooltip:ClearAllPoints()
      if line.first then GameTooltip:SetPoint("TOPRIGHT", line.first, "TOPLEFT", -8, 4) -- the buttons can reach far to the left
      else GameTooltip:SetPoint("TOPLEFT", line, "TOPLEFT", TIP_X, -4) end
      GameTooltip:AddLine(def.label, 1, 1, 1)
      GameTooltip:AddLine(def.note, 0.7, 0.7, 0.7, true)
      if line.differ and #line.differ > 0 then
        GameTooltip:AddLine("With their own: " .. table.concat(line.differ, ", "), C.accent[1], C.accent[2], C.accent[3], true)
      end
      GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  explain(line)
  -- Which Bars do not go by it: "Food has its own", or how many; all of them in the tooltip.
  local own = Style.Text(line, "GameFontHighlightSmall", C.accent)
  line.own = own
  local function button(label, w, onClick)
    local b = Style.Button(line, label, w, 20, onClick)
    explain(b)
    return b
  end

  local function name()
    local text = Style.Text(line, "GameFontHighlightSmall", C.text)
    text:SetPoint("LEFT", 2, 0)
    text:SetText(def.label)
    own:SetPoint("LEFT", text, "RIGHT", 12, 0)
  end

  if def.options then
    name()
    local list, right = {}, 0
    for i = #def.options, 1, -1 do
      local o, w = def.options[i], 84
      local b = button(o[1], w, function() ns.App.SetSetting(def.key, o[2]) end)
      b:SetPoint("RIGHT", -right, 0)
      right = right + w + 4
      list[i] = b
    end
    line.first = list[1]
    function line.Refresh(settings)
      for i, o in ipairs(def.options) do setChosen(list[i], settings[def.key] == o[2]) end
    end
  elseif def.step then
    name()
    local plus = button("+", 20, function() ns.App.StepSetting(def.key, 1) end)
    plus:SetPoint("RIGHT")
    local value = Style.Text(line, "GameFontHighlightSmall", C.text)
    value:SetPoint("RIGHT", plus, "LEFT", -6, 0)
    value:SetWidth(84)
    value:SetJustifyH("CENTER")
    local minus = button("-", 20, function() ns.App.StepSetting(def.key, -1) end)
    minus:SetPoint("RIGHT", value, "LEFT", -6, 0)
    function line.Refresh(settings)
      value:SetText(Format.Setting(def.key, settings[def.key]))
    end
  else
    -- The whole line switches it.
    local s = Style.Switch(line, def.label, function(on) ns.App.SetSetting(def.key, on) end)
    s:SetPoint("RIGHT")
    s.label:ClearAllPoints()
    s.label:SetPoint("LEFT", line, "LEFT", 2, 0)
    own:SetPoint("LEFT", s.label, "RIGHT", 12, 0)
    explain(s)
    line.switch = s
    function line.Refresh(settings)
      s:SetOn(settings[def.key])
    end
  end
  return line
end

local function createGroup(i, group)
  local row = CreateFrame("Button", nil, view.left)
  row.sel = Style.Fill(row, SELECTED)
  row.bar = Style.Rect(row, C.accent, "OVERLAY")
  row.bar:SetPoint("TOPLEFT")
  row.bar:SetPoint("BOTTOMLEFT")
  row.bar:SetWidth(3)
  Style.Highlight(row, 0.08)
  row:SetSize(LEFT_W - 17, 26)
  row:SetPoint("TOPLEFT", 8, -(12 + (i - 1) * 28))
  row.label = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.label:SetPoint("LEFT", 12, 0)
  row.label:SetText(group.title)
  row:SetScript("OnClick", function() Page.Show(i) end)
  row.lines = {}
  row.host = CreateFrame("Frame", nil, view)
  row.host:SetPoint("TOPLEFT", LEFT_W + PAD, -ROW_Y)
  for n, def in ipairs(group.rows) do row.lines[n] = createLine(row.host, def, (n - 1) * ROW_H) end
  if group.hint then
    row.hint = Style.Text(row.host, "GameFontHighlightSmall", C.dim)
    row.hint:SetPoint("TOPLEFT", 2, -(#group.rows * ROW_H + 10))
    row.hint:SetJustifyH("LEFT")
    row.hint:SetText(group.hint)
  end
  groupRows[i] = row
end

-- Shows group i.
function Page.Show(i)
  current = i
  Page.Refresh()
end

function Page.Refresh()
  local settings = ns.App.Settings()
  for i, row in ipairs(groupRows) do
    local on = i == current
    row.sel:SetShown(on)
    row.bar:SetShown(on)
    setColor(row.label, on and C.text or QUIET)
    row.host:SetShown(on)
    if on then
      title:SetText(GROUPS[i].title)
      for k, line in ipairs(row.lines) do
        line.Refresh(settings)
        local key, first = GROUPS[i].rows[k].key, nil
        if ns.Snacks.BAR_KEYS[key] then line.differ, first = ns.App.BarsWithOwn(key) end
        local count = line.differ and #line.differ or 0
        line.own:SetText(count == 1 and (first .. " has its own") or count > 1 and (count .. " Bars have their own") or "")
      end
    end
  end
end

-- Lays the page out for a view of w x h.
function Page.Layout(w)
  local width = math.min(MAX_W, w - LEFT_W - 2 * PAD)
  for _, row in ipairs(groupRows) do
    row.host:SetSize(width, #row.lines * ROW_H)
    if row.hint then row.hint:SetWidth(width - 4) end
    for _, line in ipairs(row.lines) do
      if line.switch then line.switch:SetHitRectInsets(-(width - 30), 0, -9, -9) end
    end
  end
end

-- Builds the page into `frame` (once).
function Page.Build(frame)
  view = frame
  view.left = CreateFrame("Frame", nil, view)
  view.left:SetPoint("TOPLEFT")
  view.left:SetPoint("BOTTOMLEFT")
  view.left:SetWidth(LEFT_W)
  Style.Fill(view.left, C.bg)
  local edge = Style.Rect(view.left, C.line, "BORDER")
  edge:SetPoint("TOPRIGHT")
  edge:SetPoint("BOTTOMRIGHT")
  edge:SetWidth(1)
  title = Style.Text(view, "GameFontNormalLarge", C.text)
  title:SetPoint("TOPLEFT", LEFT_W + PAD, -13)
  scope = Style.Text(view, "GameFontHighlightSmall", C.dim)
  scope:SetPoint("LEFT", title, "RIGHT", 12, -1)
  scope:SetText("for every Bar that has none of its own")
  for i, group in ipairs(GROUPS) do createGroup(i, group) end
end
