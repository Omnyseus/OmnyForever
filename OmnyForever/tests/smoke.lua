-- Smoke test: loads the whole Core in TOC order against a stubbed WoW API
-- (the AddOn list served by a fake C_AddOns) and drives the Hub, the
-- Overview, the Minimap Button and /omny. Catches wiring errors the pure
-- tests cannot see. Run: luajit tests/smoke.lua
package.path = "./tests/?.lua;" .. package.path
local H = require("harness")

local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end

-- Widgets ---------------------------------------------------------------------

-- Permissive widget stub: remembers scripts, text, shown state and points;
-- every other method does nothing.
local frames
local function widget()
  local w = { scripts = {}, shown = true, points = {} }
  return setmetatable(w, { __index = function(_, k)
    if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
    if k == "GetScript" then return function(self, name) return self.scripts[name] end end
    if k == "Show" then return function(self) self.shown = true end end
    if k == "Hide" then return function(self) self.shown = false end end
    if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
    if k == "IsShown" then return function(self) return self.shown end end
    if k == "SetText" then return function(self, t) self.text = t end end
    if k == "GetText" then return function(self) return self.text end end
    if k == "SetPoint" then return function(self, ...) self.points[#self.points + 1] = { ... } end end
    if k == "ClearAllPoints" then return function(self) self.points = {} end end
    if k == "GetPoint" then return function(self) return unpack(self.points[1] or {}) end end
    if k == "CreateTexture" or k == "CreateFontString" then
      return function(self, _, layer)
        local t = widget()
        t.parent, t.layer = self, layer
        self.regions = rawget(self, "regions") or {}
        table.insert(self.regions, t)
        if frames then frames[#frames + 1] = t end
        return t
      end
    end
    if k == "GetRegions" then return function(self) return unpack(rawget(self, "regions") or {}) end end
    if k == "SetDesaturated" then return function(self, on) self.grey = on and true or false end end
    if k == "IsDesaturated" then return function(self) return rawget(self, "grey") or false end end
    if k == "SetVertexColor" then return function(self, r, g, b, a) self.color = { r, g, b, a } end end
    if k == "SetSize" then return function(self, w, h) self.w, self.h = w, h end end
    if k == "GetWidth" then return function(self) return self.w end end
    if k == "GetHeight" then return function(self) return self.h end end
    if k == "GetCenter" then return function() return 0, 0 end end
    if k == "GetEffectiveScale" then return function() return 1 end end
    return function() end
  end })
end

local events, tooltip, timers, inCombat, inInstance
local function resetClient()
  frames, events, timers, inCombat, inInstance = {}, {}, {}, false, false
  _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
  _G.InCombatLockdown = function() return inCombat end
  _G.IsInInstance = function() return inInstance, inInstance and "party" or "none" end
  _G.CreateFrame = function(_, name, parent)
    local f = widget()
    f.parent = parent
    f.listens = {}
    f.RegisterEvent = function(self, e) events[e] = self; self.listens[e] = true end
    f.children = {}
    f.GetChildren = function(self) return unpack(self.children) end
    if parent and rawget(parent, "children") then table.insert(parent.children, f) end
    f.SetFrameStrata = function(self, s) self.strata = s end
    f.GetFrameStrata = function(self) return rawget(self, "strata") or parent and parent:GetFrameStrata() end
    f.SetFrameLevel = function(self, n) self.level = n end
    f.GetFrameLevel = function(self) return rawget(self, "level") or parent and (parent:GetFrameLevel() or 0) + 1 or 0 end
    f.SetAlpha = function(self, a) self.alpha = a end
    f.UnregisterAllEvents = function(self) for e, owner in pairs(events) do if owner == self then events[e] = nil end end end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
  end
  _G.UIParent, _G.Minimap = widget(), widget()
  _G.UIParent:SetSize(1920, 1080)
  tooltip = {}
  _G.GameTooltip = setmetatable({
    AddLine = function(_, text) tooltip[#tooltip + 1] = text end,
  }, { __index = function() return function() end end })
  _G.UISpecialFrames = {}
  _G.tinsert = table.insert
  _G.SlashCmdList = {}
  _G.GetCursorPosition = function() return 0, 0 end
  _G.UnitName = function() return "Snowy", "Paws" end -- Forever: first name, surname
  _G.OmnyForeverDB = nil
end

local chat = {}
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end

-- The AddOn list -------------------------------------------------------------

-- installed: list of { name, title, notes, loaded, enabled, reason, deps }.
-- characterFirst: GetAddOnEnableState takes (character, name) as on older
-- clients (an unknown AddOn name is an error, as in the client).
local installed, calls
local function serveAddOns(list, characterFirst)
  installed, calls = list, {}
  local function find(name)
    for _, a in ipairs(installed) do if a.name == name then return a end end
  end
  _G.C_AddOns = {
    GetNumAddOns = function() return #installed end,
    GetAddOnInfo = function(i)
      local a = type(i) == "number" and installed[i] or find(i)
      local reason = a.reason or (not a.enabled and "DISABLED" or nil)
      return a.name, a.title, a.notes, reason == nil, reason
    end,
    IsAddOnLoaded = function(name) return find(name).loaded, find(name).loaded end,
    GetAddOnEnableState = function(a, b)
      local name, char = a, b
      if characterFirst then name, char = b, a end
      local addOn = assert(find(name), "unknown AddOn " .. tostring(name))
      assert(char == "Snowy", "enable state asked for this character")
      return addOn.enabled and 2 or 0
    end,
    -- As on WoW Forever: the enable state shows a switch only after the
    -- reload, so the switch is only logged here.
    EnableAddOn = function(name, char) calls[#calls + 1] = "enable " .. name .. (char and " " .. char or "") end,
    DisableAddOn = function(name, char) calls[#calls + 1] = "disable " .. name .. (char and " " .. char or "") end,
    GetAddOnDependencies = function(name) return unpack(find(name).deps or {}) end,
    GetAddOnMetadata = function(name, field)
      if field == "Version" then return find(name).version end
      return field == "Group" and name:match("^OmnyForever") and "OmnyForever" or nil
    end,
    SaveAddOns = function() calls[#calls + 1] = "save" end,
  }
  -- As on WoW Forever: C_UI.Reload is blocked for AddOns; ReloadUI works when
  -- asked for first thing in a click.
  _G.C_UI = { Reload = function() error("ADDON_ACTION_BLOCKED: C_UI.Reload") end }
  _G.ReloadUI = function() calls[#calls + 1] = "reload" end
end

local function core() return { name = "OmnyForever", title = "Omny Forever [Core]", loaded = true, enabled = true } end

-- Helpers ---------------------------------------------------------------------

local function login()
  events.PLAYER_LOGIN.scripts.OnEvent(events.PLAYER_LOGIN, "PLAYER_LOGIN")
end

local function slash(msg) SlashCmdList.OMNYFOREVER(msg) end

local function overviewRows()
  local rows = {}
  for _, f in ipairs(frames) do
    if rawget(f, "tick") and rawget(f, "status") and f.shown then rows[#rows + 1] = f end
  end
  return rows
end

local function tabButtons()
  local list = {}
  for _, f in ipairs(frames) do
    if rawget(f, "bar") and rawget(f, "label") then list[#list + 1] = f end
  end
  return list
end

local function buttonLabelled(text)
  for _, f in ipairs(frames) do
    if rawget(f, "label") and f.label.text == text and f.scripts.OnClick then return f end
  end
end

local function has(list, text)
  for _, v in ipairs(list) do if v == text then return true end end
  return false
end

io.write("Smoke\n")

-- Zero Modules installed, none registered -------------------------------------

resetClient()
serveAddOns({ core(), { name = "Auctionator", title = "Auctionator", loaded = true, enabled = true } })
H.loadAddOn()
check(type(OmnyForever) == "table" and OmnyForever.Style and OmnyForever.NewStyle and OmnyForever.Printer
  and OmnyForever.RegisterModule and OmnyForever.OpenHub and OmnyForever.ToggleHub,
  "the Core sets up the global OmnyForever table")
login()
check(OmnyForeverDB.minimap.angle == 225 and OmnyForeverMinimapButton ~= nil,
  "login creates OmnyForeverDB and the Minimap Button")
slash("")
check(OmnyForever.PAGE_W == 838 and OmnyForever.PAGE_H == 489 and OmnyForeverHub.w == 1016 and OmnyForeverHub.h == 560,
  "the Hub is 1016x560 and the Core publishes its page size, 838x489 (minus border, title bar and tab row)")
check(OmnyForeverHub.points[1][1] == "CENTER", "without a saved position the Hub opens in the centre")
local hubBackground
for _, f in ipairs(frames) do
  if f.parent == OmnyForeverHub and f.layer == "BACKGROUND" and f.color then hubBackground = f.color end
end
check(hubBackground and hubBackground[4] == 1, "the Hub's background is opaque: nothing of the world shows through")
check(OmnyForeverHub.shown and #tabButtons() == 1 and #overviewRows() == 0,
  "/omny opens the Hub with only the Overview tab and no rows when no Module is installed")
local emptyShown = false
for _, f in ipairs(frames) do
  if rawget(f, "text") == "No Omny Forever Modules installed." and f.shown then emptyShown = true end
end
check(emptyShown, "the Overview says so")
slash("")
check(OmnyForeverHub.shown, "/omny again keeps it open")

for _, Style in ipairs({ OmnyForever.Style, OmnyForever.NewStyle({ accent = { 1, 0.4, 0.8 } }) }) do
  local C, parent = Style.COLOR, widget()
  Style.Fill(parent, C.bg)
  local setBorder = Style.Border(parent, C.line, "OVERLAY")
  setBorder(1, 1, 1)
  Style.Text(parent, "GameFontNormal", C.text)
  Style.Highlight(parent)
  local clicked = false
  local button = Style.Button(parent, "OK", 80, 20, function() clicked = true end)
  button.scripts.OnClick(button)
  local switchedTo
  local switch = Style.Switch(parent, "Pause", function(on) switchedTo = on end)
  switch.scripts.OnClick(switch)
  local tickedTo
  local box = Style.Check(parent, function(on) tickedTo = on end)
  box.scripts.OnClick(box)
  local icon = Style.Icon(parent, 20)
  check(clicked and switchedTo == true and switch.on and tickedTo == true and box.ticked and icon.icon,
    "every Style building block builds" .. (Style == OmnyForever.Style and " in the Core's colours" or " in a Module's colours"))
end

-- Two Modules, one with a tab and a tooltip section ---------------------------

resetClient()
_G.OmnyForeverDB = { minimap = { angle = 90 }, hub = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 50, y = -60 } }
serveAddOns({
  core(),
  { name = "OmnyForever_BetaCarrot", title = "Omny Forever |cffff8a2a[BetaCarrot]|r", notes = "Gear.",
    loaded = true, enabled = true, deps = { "OmnyForever" } },
  { name = "OmnyForever_UwUnravelator", title = "Omny Forever |cffff66cc[UwUnravelator]|r", notes = "Prices.",
    loaded = false, enabled = true, reason = "DEP_MISSING", deps = { "OmnyForever", "AtlasLootClassic", "Auctionator" } },
  { name = "AtlasLootClassic", title = "AtlasLoot", loaded = true, enabled = true },
  { name = "OmnyForever_Snow", title = "Omny Forever |cffffffff[Snow]|r", notes = "Snow.",
    loaded = false, enabled = false, deps = { "OmnyForever" } },
})
H.loadAddOn()
local built = 0
local pageWidth, pageHeight
OmnyForever.RegisterModule({
  key = "BetaCarrot", name = "BetaCarrot", accent = { 1, 0.541, 0.165 },
  tab = function(page)
    built = built + 1
    page.marker = true
    page.OmnyResize = function(w, h) pageWidth, pageHeight = w, h end
  end,
  tooltip = function(t) t:AddLine("Active Situations: Open World") end,
})
login()
check(OmnyForeverDB.minimap.angle == 90, "a saved minimap angle is kept")

OmnyForever.ToggleHub()
local hubPoint = OmnyForeverHub.points[1]
check(OmnyForeverHub.shown and hubPoint[1] == "TOPLEFT" and hubPoint[4] == 50 and hubPoint[5] == -60,
  "the Hub opens where it was left")
local tabs = tabButtons()
check(#tabs == 2 and tabs[1].label.text == "Overview" and tabs[2].label.text == "BetaCarrot",
  "tabs: Overview, then the registered Module's tab")

local rows = overviewRows()
check(#rows == 3 and rows[1].label.text == "BetaCarrot" and rows[1].status.text == "Loaded" and rows[1].tick.ticked,
  "the Overview shows BetaCarrot Loaded and ticked")
check(rows[2].label.text == "Snow" and rows[2].status.text == "Disabled" and not rows[2].tick.ticked,
  "an unticked Module is Disabled")
check(rows[3].label.text == "UwUnravelator" and rows[3].status.text == "Unavailable" and rows[3].tick.ticked
  and rows[3].detail.text == "missing: Auctionator" and rows[3].notes.text == "Prices.",
  "UwUnravelator is Unavailable and ticked, naming the missing Auctionator")

local function confirmBox()
  for _, f in ipairs(frames) do
    if rawget(f, "question") then return f end
  end
end
check(confirmBox() and not confirmBox().shown and calls[1] == nil, "no confirm popup and no switch yet")

rows[1].tick.scripts.OnClick(rows[1].tick)
local box = confirmBox()
check(box.shown and box.question.text == "Disable BetaCarrot and reload?"
  and box.accept.label.text == "Disable & Reload" and calls[1] == nil,
  "unticking BetaCarrot asks first: Disable BetaCarrot and reload?")
buttonLabelled("Cancel").scripts.OnClick(buttonLabelled("Cancel"))
check(not box.shown and rows[1].tick.ticked and calls[1] == nil, "Cancel closes it and puts the tick back")

rows[1].tick.scripts.OnClick(rows[1].tick)
box.accept.scripts.OnClick(box.accept)
check(calls[1] == "reload" and calls[2] == "disable OmnyForever_BetaCarrot" and calls[3] == "save",
  "Disable & Reload asks for the reload first (ReloadUI), then switches BetaCarrot off for all characters and saves")

calls = {}
rows[2].tick.scripts.OnClick(rows[2].tick)
check(box.question.text == "Enable Snow and reload?" and box.accept.label.text == "Enable & Reload",
  "ticking a Disabled Module asks: Enable Snow and reload?")
box.accept.scripts.OnClick(box.accept)
check(calls[1] == "reload" and calls[2] == "enable OmnyForever_Snow" and calls[3] == "save",
  "Enable & Reload switches it on for all characters and reloads")

rows[1].tick.scripts.OnClick(rows[1].tick)
OmnyForever.ToggleHub()
OmnyForever.ToggleHub()
check(not box.shown and rows[1].tick.ticked, "closing the Hub drops an open question")

tabs[2].scripts.OnClick(tabs[2])
tabs[1].scripts.OnClick(tabs[1])
tabs[2].scripts.OnClick(tabs[2])
check(built == 1, "a Module Tab is built once, the first time it is shown")
check(pageWidth == 838 and pageHeight == 489, "initial module layout uses the minimum dimensions")
do
  local grip = OmnyForeverHubResize
  grip.scripts.OnMouseDown(grip, "LeftButton")
  OmnyForeverHub.scripts.OnSizeChanged(OmnyForeverHub, 1180, 715)
  check(pageWidth == 1002 and pageHeight == 644, "module dimensions exclude the sidebar and chrome")
  OmnyForeverHub.scripts.OnSizeChanged(OmnyForeverHub, 940, 715)
  check(pageWidth == 938 and pageHeight == 644, "compact mode releases the sidebar width")
  grip.scripts.OnMouseUp(grip)
  check(pageWidth == 838 and pageHeight == 489 and built == 1, "resizing reuses the module page")
end
OmnyForever.ToggleHub()
OmnyForever.ToggleHub()
check(tabs[2].bar.shown and not tabs[1].bar.shown, "the Minimap Button reopens the Hub on the tab it last showed")
slash("")
check(OmnyForeverHub.shown and tabs[2].bar.shown, "/omny keeps the last page selected")
OmnyForever.OpenHub("Nope")
check(tabs[1].bar.shown, "OpenHub with an unknown key shows the Overview")

OmnyForeverHub.points = { { "CENTER", UIParent, "CENTER", 12, 34 } }
OmnyForeverHub.scripts.OnDragStop(OmnyForeverHub)
check(OmnyForeverDB.hub.point == "CENTER" and OmnyForeverDB.hub.x == 12 and OmnyForeverDB.hub.y == 34,
  "moving the Hub remembers its position")

local button = OmnyForeverMinimapButton
button.scripts.OnEnter(button)
check(tooltip[1] == "Omny Forever" and has(tooltip, "BetaCarrot") and has(tooltip, "Active Situations: Open World")
  and tooltip[#tooltip]:find("Click", 1, true), "the Minimap Button tooltip: title, BetaCarrot's section, click hint")
local before = OmnyForeverHub.shown
button.scripts.OnClick(button)
check(OmnyForeverHub.shown ~= before, "clicking the Minimap Button toggles the Hub")
button.scripts.OnDragStart(button)
check(button.scripts.OnUpdate ~= nil, "dragging the Minimap Button follows the cursor")
button.scripts.OnUpdate(button)
button.scripts.OnDragStop(button)
check(button.scripts.OnUpdate == nil and type(OmnyForeverDB.minimap.angle) == "number",
  "letting go stores the new angle")

chat = {}
slash("debug")
-- The lines are in the Debug Window's text box, chat says so in one line.
local text
for _, f in ipairs(frames) do
  if type(f.text) == "string" and f.text:find("^Omny Forever debug") then text = f.text end
end
check(OmnyForeverDebugWindow and OmnyForeverDebugWindow.shown and text ~= nil,
  "/omny debug opens the Debug Window with the lines in its text box")
check(#chat == 1 and chat[1]:find("lines in the Debug Window", 1, true),
  "chat gets one line pointing to the Debug Window: " .. tostring(chat[1]))
check(has(UISpecialFrames, "OmnyForeverDebugWindow"), "Escape closes the Debug Window")
do
  local hint, all, box
  for _, f in ipairs(frames) do
    if type(f.text) == "string" and f.text:find("copies the selected text", 1, true) then hint = f end
    local label = rawget(f, "label"); if label and rawget(label, "text") == "Select all" then all = f end
    if f.scripts.OnCursorChanged then box = f end
  end
  check(hint and hint.points[2][1] == "RIGHT" and hint.points[2][2] == all, "the Debug Window's hint ends before its buttons")
  local scroll
  for _, f in ipairs(frames) do if f.scripts.OnMouseWheel and f.scripts.OnScrollRangeChanged then scroll = f end end
  local at = 0
  scroll.GetVerticalScrollRange = function() return 500 end
  scroll.GetHeight = function() return 300 end
  scroll.GetVerticalScroll = function() return at end
  scroll.SetVerticalScroll = function(_, v) at = v end
  all.scripts.OnClick(all)
  box.scripts.OnCursorChanged(box, 0, -790, 0, 10)
  check(at == 0, "selecting everything does not scroll the Debug Window to its end")
  for _ = 1, 2 do OmnyForeverDebugWindow.scripts.OnUpdate(OmnyForeverDebugWindow, 0.01) end
  box.scripts.OnCursorChanged(box, 0, -790, 0, 10)
  check(at == 500, "... but the cursor moved by hand stays in view")
end
do
  local show = OmnyForever.ShowDebugWindow
  OmnyForever.ShowDebugWindow = function() error("no window", 0) end
  chat = {}
  slash("debug")
  OmnyForever.ShowDebugWindow = show
  local all = table.concat(chat, "\n")
  check(all:find("the Debug Window failed: no window", 1, true) and all:find("Registered Modules = ", 1, true),
    "a Debug Window that fails: the lines go to chat")
end
check(text:find("C_AddOns = present", 1, true) and text:find("GetAddOnEnableState = C_AddOns", 1, true)
  and text:find("Auctionator", 1, true) and text:find("Overview: UwUnravelator = unavailable", 1, true)
  and text:find("Registered Modules = BetaCarrot (tab yes, tooltip yes)", 1, true),
  "/omny debug lists the API, the Modules, their requirements and the registrations")
check(text:find("Character = Snowy Paws (enable state asked for \"Snowy\")", 1, true)
  and text:find("C_AddOns(name, full name) ", 1, true),
  "/omny debug names the character in full, the client is asked by the first name")

-- A position saved for the old 600x404 Hub -----------------------------------

resetClient()
UIParent:SetSize(1366, 768)
_G.OmnyForeverDB = { minimap = { angle = 90 }, hub = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 700, y = -300 } }
serveAddOns({ core() })
H.loadAddOn()
local pageBuilt
OmnyForever.RegisterModule({
  key = "Snow", name = "Snow", accent = { 1, 1, 1 },
  tab = function(page) pageBuilt = page; page.area = OmnyForever.PageArea(page, 598, 333) end,
})
login()
OmnyForever.OpenHub()
hubPoint = OmnyForeverHub.points[1]
check(hubPoint[1] == "TOPLEFT" and hubPoint[4] == 350 and hubPoint[5] == -208,
  "a saved position that would push the bigger Hub off a 1366x768 screen is pulled back on screen")
check(OmnyForeverDB.hub.x == 700 and OmnyForeverDB.hub.y == -300, "the saved position itself is only replaced by a drag")
OmnyForever.OpenHub("Snow")
local area = pageBuilt.area
check(area.w == 598 and area.h == 333 and area.points[1][1] == "CENTER" and area:IsShown(),
  "PageArea gives a Module Tab a 598x333 frame centred on its page")

-- Ten Modules: the Overview scrolls ----------------------------------------------

resetClient()
local many = { core() }
for i = 1, 10 do
  local m = string.format("M%02d", i)
  many[#many + 1] = { name = "OmnyForever_" .. m, title = "Omny Forever [" .. m .. "]", notes = "Module " .. i .. ".",
    loaded = true, enabled = true, deps = { "OmnyForever" } }
end
serveAddOns(many)
H.loadAddOn()
login()
slash("")
rows = overviewRows()
check(#rows == 7 and rows[1].label.text == "M01", "ten Modules: the Overview shows the first seven rows, all on the page")
local wheel
for _, f in ipairs(frames) do if f.scripts.OnMouseWheel and rawget(f, "scrollBar") then wheel = f end end
check(wheel and wheel.scrollBar.shown and wheel.scrollBar.thumb.h and wheel.scrollBar.thumb.h < wheel.scrollBar.h,
  "and a scroll bar whose thumb shows the part on screen")
wheel.scripts.OnMouseWheel(wheel, -1)
wheel.scripts.OnMouseWheel(wheel, -1)
wheel.scripts.OnMouseWheel(wheel, -1)
wheel.scripts.OnMouseWheel(wheel, -1)
local labels = {}
for _, r in ipairs(overviewRows()) do labels[#labels + 1] = r.label.text end
check(#labels == 7 and has(labels, "M10") and not has(labels, "M03") and has(labels, "M04"),
  "the mouse wheel scrolls to the last rows, and stops there")
do -- the thumb is dragged to the top and back down
  local bar, saved, y = wheel.scrollBar, GetCursorPosition, 0
  bar.GetTop = function() return 400 end
  bar.GetEffectiveScale = function() return 2 end
  _G.GetCursorPosition = function() return 0, y end
  y = (400 - bar.h + 1) * 2 -- on the thumb's last pixel
  bar.scripts.OnMouseDown(bar, "LeftButton")
  check(overviewRows()[1].label.text == "M04", "grabbing the scroll bar's thumb moves nothing yet")
  y = 800
  bar.scripts.OnUpdate(bar)
  check(overviewRows()[1].label.text == "M01", "dragging it up shows the first rows")
  y = 0
  bar.scripts.OnUpdate(bar)
  bar.scripts.OnMouseUp(bar, "RightButton")
  check(bar.scripts.OnUpdate ~= nil, "a right-click during the drag does not end it")
  bar.scripts.OnMouseUp(bar, "LeftButton")
  check(overviewRows()[1].label.text == "M04" and not bar.scripts.OnUpdate, "dragging it down the last ones, until it is let go")
  local savedDown, down = _G.IsMouseButtonDown, true
  _G.IsMouseButtonDown = function() return down end
  bar.scripts.OnMouseDown(bar, "LeftButton")
  bar.scripts.OnUpdate(bar)
  check(bar.scripts.OnUpdate ~= nil, "the drag goes on while the button is held")
  down, y = false, 800
  bar.scripts.OnUpdate(bar)
  check(not bar.scripts.OnUpdate and overviewRows()[1].label.text == "M04", "a release the client did not report ends the drag, too")
  _G.IsMouseButtonDown = savedDown
  bar.scripts.OnMouseDown(bar, "RightButton")
  check(not bar.scripts.OnUpdate, "only the left button drags")
  bar.scripts.OnMouseWheel(bar, 1)
  check(overviewRows()[1].label.text == "M03", "the wheel over the bar scrolls as over the list")
  bar.scripts.OnMouseWheel(bar, -1)
  -- A list whose wheel is not on the bar's parent: the bar scrolls it itself.
  local holder, at = CreateFrame("Frame"), 0
  local own = OmnyForever.Style.ScrollBar(holder, 3, 100, function(n) at = n end)
  own:SetView(10, 30, 45)
  own.scripts.OnMouseWheel(own, -1)
  check(at == 13, "without one it scrolls by a tenth of what is on screen")
  own:SetView(14, 30, 45)
  own.scripts.OnMouseWheel(own, -1)
  check(at == 15, "and stops at the end")
  _G.GetCursorPosition = saved
end
local corner = OmnyForeverHubResize
corner.scripts.OnMouseDown(corner, "LeftButton")
OmnyForeverHub:SetSize(1120, 760)
OmnyForeverHub.scripts.OnSizeChanged(OmnyForeverHub, 1120, 760)
check(#overviewRows() == 10 and not wheel.scrollBar.shown, "a taller Overview fits all ten modules")
corner.scripts.OnMouseUp(corner)
corner.scripts.OnMouseDown(corner, "RightButton")
check(#overviewRows() == 7 and wheel.scrollBar.shown, "reset restores scrolling")

-- An older client: GetAddOnEnableState takes (character, name) ----------------

resetClient()
serveAddOns({
  core(),
  { name = "OmnyForever_BetaCarrot", title = "Omny Forever |cffff8a2a[BetaCarrot]|r",
    loaded = true, enabled = true, deps = { "OmnyForever" } },
}, true)
H.loadAddOn()
login()
slash("")
rows = overviewRows()
check(#rows == 1 and rows[1].status.text == "Loaded" and rows[1].tick.ticked,
  "with (character, name) the enable state is still read right: BetaCarrot Loaded and ticked")

-- Edit layout, from a compact Hub and from the world.
UIParent:SetSize(900, 700)
OmnyForever.OpenHub()
check(OmnyForeverHub.w == 840 and OmnyForever.PAGE_W == 838, "compact mode keeps the page width")
check(#OmnyForever.GetAnchors() == 0, "Core does not expose Hub or minimap anchors")
local saved
OmnyForever.RegisterAnchor("Test.Bar", {
  label = "Bar", module = "Test", size = function() return 100, 40 end,
  read = function() return saved end, save = function(p) saved = p end,
  default = function() return { point="CENTER", relPoint="CENTER", x=0, y=0 } end,
})
OmnyForever.OpenEditor("Test.Bar")
check(OmnyForever.IsEditing() and not OmnyForeverHub.shown, "the editor hides the Hub")
local function key(k) OmnyForeverEditor.scripts.OnKeyDown(OmnyForeverEditor, k) end
key("RIGHT")
key("ESCAPE")
check(not OmnyForever.IsEditing() and OmnyForeverHub.shown and not saved,
  "Escape discards the draft and restores the Hub")
OmnyForever.OpenEditor("Test.Bar")
key("RIGHT")
key("DOWN")
slash("lock")
check(saved.x == 1 and saved.y == -1 and OmnyForeverHub.shown,
  "saving the module applies nudges in screen units")
OmnyForever.ToggleHub()
inCombat = true
slash("edit")
check(not OmnyForever.IsEditing(), "editing cannot start during combat")
inCombat = false
slash("edit")
check(OmnyForever.IsEditing() and OmnyForeverEditor.shown, "the editor opens from the world")
inCombat = true
events.PLAYER_REGEN_DISABLED.scripts.OnEvent(nil, "PLAYER_REGEN_DISABLED")
check(not OmnyForeverEditor.shown and not OmnyForever.CloseEditor(true), "combat hides the draft and blocks save")
inCombat = false
events.PLAYER_REGEN_ENABLED.scripts.OnEvent(nil, "PLAYER_REGEN_ENABLED")
OmnyForever.CloseEditor(false)
check(not OmnyForeverHub.shown and not OmnyForever.IsEditing(), "discard returns to the world")

OmnyForeverMinimapButton.scripts.OnClick(OmnyForeverMinimapButton, "RightButton")
check(OmnyForever.IsEditing(), "right-clicking the minimap opens Edit layout")
OmnyForever.CloseEditor(false)
OmnyForever.OpenHub()
UIParent:SetSize(1600, 900)
local grip = OmnyForeverHubResize
grip.scripts.OnMouseDown(grip, "LeftButton")
OmnyForeverHub:SetSize(1150, 760)
OmnyForeverHub.scripts.OnSizeChanged(OmnyForeverHub, 1150, 760)
grip.scripts.OnMouseUp(grip)
OmnyForever.OpenHub()
check(OmnyForeverHub.w == 1150 and OmnyForeverHub.h == 760, "drag resize persists across opens")
grip.scripts.OnMouseDown(grip, "RightButton")
check(OmnyForeverHub.w == 1016 and OmnyForeverHub.h == 560, "right click restores the default size")

-- Combat lock -------------------------------------------------------------------

local function fight(on, silent)
  inCombat = on
  if silent then return end
  local event = on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED"
  for _, f in ipairs(frames) do
    if rawget(f, "listens") and f.listens[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event) end
  end
end
local hubPage = OmnyForever.OpenHub("Overview")
local veil
for _, f in ipairs(frames) do if rawget(f, "shield") then veil = f end end
local hidden, unfocused, focused = 0, false, true
local popup = CreateFrame("Frame", nil, hubPage)
popup:SetFrameStrata("DIALOG")
local typing = CreateFrame("EditBox", nil, hubPage)
typing:SetFrameLevel(77)
typing.HasFocus = function() return focused end
typing.ClearFocus = function() focused, unfocused = false, true end
local plain, dull, spent = hubPage:CreateTexture(), typing:CreateTexture(), hubPage:CreateTexture()
dull:SetDesaturated(true)
local stillX = OmnyForeverHub.title.close.x
hubPage.Hide = function(self) hidden = hidden + 1; self.shown = false end
check(not veil.shown and OmnyForeverHub.title.edit.shown, "out of combat the Hub is not locked")
grip.scripts.OnMouseDown(grip, "LeftButton")
fight(true)
check(OmnyForeverHub.shown and veil.shown and OmnyForeverHub.alpha < 1, "combat greys the open Hub and keeps it open")
check(veil.shield:GetFrameLevel() > 77 and not popup.shown and unfocused and hidden == 1 and hubPage.shown,
  "the shield lies over the page; typing and popups there end")
check(not OmnyForeverHub.title.edit.shown, "no Edit layout while locked")
check(plain.grey and dull.grey and not stillX:IsDesaturated(), "the pictures are grey, too, but not the x")
spent:SetDesaturated(true)
dull:SetDesaturated(true)
plain:SetDesaturated(false)
check(plain.grey, "a Module that colours one meanwhile does not bring it back early")
check(OmnyForeverHub.title.close:GetFrameLevel() > veil:GetFrameLevel(), "the x stands above the grey")
check(veil.sign.text.text == "Locked in combat" and veil.sign.parent == veil.shield, "the page says why")
check(veil.sign.points[1][1] == "CENTER" and veil.sign.points[1][2] == OmnyForeverHub, "in the middle of the window")
OmnyForeverHub.scripts.OnSizeChanged(OmnyForeverHub, 1300, 900)
check(OmnyForeverHub.w == 1016, "a resize under way ends with the start of combat")
local level = veil:GetFrameLevel()
OmnyForever.OpenHub("Overview")
check(veil:GetFrameLevel() == level, "opening it again does not lift the veil higher")
OmnyForever.ToggleHub()
check(not OmnyForeverHub.shown, "a locked Hub closes")
OmnyForever.ToggleHub()
check(OmnyForeverHub.shown and veil.shown, "and opens locked")
fight(false)
check(not veil.shown and OmnyForeverHub.alpha == 1 and OmnyForeverHub.title.edit.shown, "the end of combat unlocks it")
check(not plain.grey and dull.grey and spent.grey, "each picture is as before, or as its Module set it meanwhile")
fight(true)
veil.scripts.OnUpdate(veil, 1)
check(veil.shown, "it stays locked while combat lasts")
fight(false, true)
veil.scripts.OnUpdate(veil, 1)
check(not veil.shown, "a missed end of combat unlocks it too")
OmnyForever.ToggleHub()
fight(true)
OmnyForeverHub:Show()
check(veil.shown and veil.shield:GetFrameLevel() > 77, "combat while it is closed locks it, too")
fight(false)
hubPage.Hide = nil
OmnyForever.OpenHub("Overview")

-- What's New ------------------------------------------------------------------

local SNACK = {
  { "0.3.0", { "Newest", "Third, see [Shop](shop) or [Gone](gone)." }, { "Also", "In the [shop](shop)." } },
  { "0.2.0", { "Middle", "Second." } }, { "0.1.0", { "Oldest", "First." } },
}
local snackVersion, shopFrame, shopError
-- A login with the Core and one Module that has news; db = the saved variables.
local function newsLogin(db)
  resetClient()
  _G.OmnyForeverDB = db
  local coreAddOn = core()
  coreAddOn.version = "0.5.0"
  serveAddOns({ coreAddOn, { name = "OmnyForever_Snack", title = "[Snack]", loaded = true, enabled = true, version = snackVersion } })
  H.loadAddOn()
  OmnyForever.RegisterModule({ key = "Snack", name = "Snack", accent = { 0, 1, 0 }, tab = function(page)
    shopFrame = CreateFrame("Frame", nil, page)
    shopFrame.IsVisible = shopFrame.IsShown
  end })
  OmnyForever.RegisterNews("Snack", "INV_Potion_76", SNACK, { shop = function()
    if shopError then error("no shop") end
    return shopFrame
  end })
  login()
end
local function runTimers()
  local due = timers
  timers = {}
  for _, fn in ipairs(due) do fn() end
end
local function newsShown() return rawget(_G, "OmnyForeverWhatsNew") ~= nil and OmnyForeverWhatsNew.shown end
local function newsText()
  local parts = {}
  for _, f in ipairs(frames) do
    local at, visible = f, type(rawget(f, "text")) == "string"
    while visible and at and at ~= OmnyForeverWhatsNew.content do visible, at = at.shown, rawget(at, "parent") end
    if visible and at then parts[#parts + 1] = f.text end
  end
  return table.concat(parts, "\n")
end
local function forget() _G.OmnyForeverWhatsNew = nil end

forget()
snackVersion = "0.2.0"
newsLogin(nil)
runTimers()
check(not newsShown() and OmnyForeverDB.whatsNew.auto and OmnyForeverDB.whatsNew.seen.Snack == "0.2.0",
  "a first install shows no news, it only remembers the versions")

local saved = OmnyForeverDB
snackVersion = "0.3.0"
newsLogin(saved)
check(not newsShown(), "after an update nothing opens during the login itself")
inCombat = true
runTimers()
check(not newsShown() and events.PLAYER_REGEN_ENABLED, "in combat What's New waits")
inCombat, inInstance = false, true
local waiter = events.PLAYER_REGEN_ENABLED
waiter.scripts.OnEvent(waiter, "PLAYER_REGEN_ENABLED")
runTimers()
check(not newsShown(), "in an instance it waits on")
inInstance = false
waiter.scripts.OnEvent(waiter, "PLAYER_ENTERING_WORLD")
runTimers()
check(newsShown() and not events.PLAYER_REGEN_ENABLED, "outside it opens, and stops waiting")
local shown = newsText()
local win = OmnyForeverWhatsNew
check(shown:find("Newest", 1, true) and shown:find("Third, see Shop or Gone.", 1, true) and shown:find("In the shop.", 1, true)
  and not shown:find("Second", 1, true) and not win.rail.shown and win.w == 500 and not win.next.shown,
  "it shows only the update's news; one Module alone stands in a narrow window without the list")
check(#win.links.big == 1 and win.links.big[1].label.text == "Shop" and #win.links.row == 1 and win.links.row[1].label.text == "Shop",
  "each link with a target has a button, one without is plain text")
check(OmnyForeverDB.whatsNew.seen.Snack == "0.3.0", "opened once, the news is seen")
OmnyForeverWhatsNew.older.scripts.OnClick(OmnyForeverWhatsNew.older)
check(newsText():find("First.", 1, true) and newsText():find("Seen before", 1, true) and win.rail.shown and win.w == 720 and win.railRows[2].name.text == "Omny Forever",
  "Older news shows every entry, and the Core in the list")
win.railRows[2].scripts.OnClick(win.railRows[2])
check(newsText():find("Omny Forever", 1, true) and not newsText():find("First.", 1, true),
  "a click in the list shows that Module's page")
win.railRows[1].scripts.OnClick(win.railRows[1])

local link = win.links.big[1]
link.scripts.OnClick(link)
check(OmnyForeverHub.shown and shopFrame and shopFrame.shown, "a click on a link button opens the Hub on the Module's page")
local glow
for _, f in ipairs(frames) do if rawget(f, "time") then glow = f end end
check(glow and glow.shown and glow.points[1][2] == shopFrame, "and highlights what its target returns")
glow.scripts.OnUpdate(glow, 1)
check(glow.shown, "the highlight pulses")
glow.scripts.OnUpdate(glow, 5)
check(not glow.shown, "and goes")
shopError = true
OmnyForever.ToggleHub()
link.scripts.OnClick(link)
check(OmnyForeverHub.shown and not glow.shown, "a target that fails still opens the Module's page")
shopError = false

OmnyForever.OpenHub("Overview")
local ticks = {}
for _, f in ipairs(frames) do
  if rawget(f, "text") == "Show after updates" then ticks[#ticks + 1] = f.parent end
end
check(#ticks == 2 and ticks[1].ticked and ticks[2].ticked, "the window and the Overview both have the tick box, ticked")
ticks[1].scripts.OnClick(ticks[1])
check(OmnyForeverDB.whatsNew.auto == false and not ticks[2].ticked, "unticking one unticks the other: one setting")

saved = OmnyForeverDB
saved.whatsNew.seen.Snack = "0.1.0"
forget()
newsLogin(saved)
runTimers()
check(not newsShown(), "switched off, nothing opens after an update")
OmnyForever.OpenHub("Overview")
check(buttonLabelled("What's New"), "the Overview has a What's New button")
local dot
for _, f in ipairs(frames) do dot = dot or rawget(f, "dot") end
check(dot and dot.shown, "the Overview's button has a dot while there is unread news")
slash("news")
check(newsShown() and not dot.shown, "/omny news opens it all the same, and the dot goes")
check(newsText():find("Third", 1, true) and newsText():find("Second", 1, true) and not newsText():find("First", 1, true),
  "every skipped version is there")
check(newsText():find("You skipped this one", 1, true), "and named as skipped")
slash("debug")
local seen
for _, f in ipairs(frames) do if type(f.text) == "string" and f.text:find("Snack 0.3.0, seen 0.3.0, at login 0.1.0", 1, true) then seen = true end end
check(seen, "/omny debug lists the versions seen")

saved = OmnyForeverDB
forget()
newsLogin(saved)
runTimers()
check(not newsShown(), "seen news does not open again")
slash("news")
check(newsShown() and newsText():find("First", 1, true) and not OmnyForeverWhatsNew.older.shown,
  "without news of its own a session shows all of it")

-- News of two: the list, its unread dots and the button to the next one.
saved = OmnyForeverDB
saved.whatsNew.auto = true
saved.whatsNew.seen = { Snack = "0.2.0", OmnyForever = "0.4.0" }
forget()
newsLogin(saved)
runTimers()
win = OmnyForeverWhatsNew
check(newsShown() and win.rail.shown and win.w == 720 and win.railRows[1].label.text == "Newest" and not win.railRows[1].dot.shown and win.railRows[2].dot.shown,
  "news of two Modules: a list with each one's headline and a dot at the one not read")
check(win.next.shown and win.next.label.text == "Next: Omny Forever", "a button names the next one")
win.next.scripts.OnClick(win.next)
check(newsText():find("Omny Forever", 1, true) and not win.railRows[2].dot.shown and not win.next.shown, "it opens it; with all read, dot and button go")

-- Updated, but only reloaded: the client does not load new files until it restarts.
resetClient()
_G.OmnyForeverDB = { minimap = { angle = 90 } }
forget()
serveAddOns({ core() })
H.loadAddOn({ ["Logic/News.lua"] = true, ["UI/WhatsNew.lua"] = true, ["News.lua"] = true })
login()
OmnyForever.OpenHub("Overview")
slash("news")
slash("debug")
check(OmnyForeverHub.shown and not newsShown() and OmnyForeverDB.whatsNew.seen == nil,
  "before the client restarts, login, Hub, /omny news and /omny debug work without the new files")
forget()
newsLogin(OmnyForeverDB)
runTimers()
check(newsShown() and newsText():find("Third", 1, true), "after the restart the update's news shows")

io.write("\nsmoke passed\n")
