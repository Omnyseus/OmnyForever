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
        if frames then frames[#frames + 1] = t end
        return t
      end
    end
    if k == "SetVertexColor" then return function(self, r, g, b, a) self.color = { r, g, b, a } end end
    if k == "SetSize" then return function(self, w, h) self.w, self.h = w, h end end
    if k == "GetWidth" then return function(self) return self.w end end
    if k == "GetHeight" then return function(self) return self.h end end
    if k == "GetCenter" then return function() return 0, 0 end end
    if k == "GetEffectiveScale" then return function() return 1 end end
    return function() end
  end })
end

local events, tooltip
local function resetClient()
  frames, events = {}, {}
  _G.CreateFrame = function(_, name)
    local f = widget()
    f.RegisterEvent = function(self, e) events[e] = self end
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
  _G.UnitName = function() return "Snowy" end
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
    GetAddOnMetadata = function(name, field) return field == "Group" and name:match("^OmnyForever") and "OmnyForever" or nil end,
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
check(OmnyForever.PAGE_W == 838 and OmnyForever.PAGE_H == 489 and OmnyForeverHub.w == 840 and OmnyForeverHub.h == 560,
  "the Hub is 840x560 and the Core publishes its page size, 838x489 (minus border, title bar and tab row)")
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
OmnyForever.RegisterModule({
  key = "BetaCarrot", name = "BetaCarrot", accent = { 1, 0.541, 0.165 },
  tab = function(page) built = built + 1; page.marker = true end,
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
OmnyForever.ToggleHub()
OmnyForever.ToggleHub()
check(tabs[2].bar.shown and not tabs[1].bar.shown, "the Minimap Button reopens the Hub on the tab it last showed")
slash("")
check(OmnyForeverHub.shown and tabs[1].bar.shown, "/omny switches the open Hub to the Overview")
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
local text = table.concat(chat, "\n")
check(text:find("C_AddOns = present", 1, true) and text:find("GetAddOnEnableState = C_AddOns", 1, true)
  and text:find("Auctionator", 1, true) and text:find("Overview: UwUnravelator = unavailable", 1, true)
  and text:find("Registered Modules = BetaCarrot (tab yes, tooltip yes)", 1, true),
  "/omny debug lists the API, the Modules, their requirements and the registrations")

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
check(hubPoint[1] == "TOPLEFT" and hubPoint[4] == 526 and hubPoint[5] == -208,
  "a saved position that would push the bigger Hub off a 1366x768 screen is pulled back on screen")
check(OmnyForeverDB.hub.x == 700 and OmnyForeverDB.hub.y == -300, "the saved position itself is only replaced by a drag")
OmnyForever.OpenHub("Snow")
local area = pageBuilt.area
check(area.w == 598 and area.h == 333 and area.points[1][1] == "CENTER" and area:IsShown(),
  "PageArea gives a Module Tab a 598x333 frame centred on its page")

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

io.write("\nsmoke passed\n")
