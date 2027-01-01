-- Smoke test: loads the Core and GoldDigger in TOC order against a stubbed
-- WoW API with fake loot messages, item info and (for a part) a fake
-- Auctionator API and drives /gd, a Session
-- (start, looted money, looted items, pause, resume, a /reload, a logout and login, a second character,
-- stop), the Session window (its loot ticker of the Loot Burst, the compact bar), the Module Tab: the
-- Dashboard (two characters over several days, the chart and its tooltips, the running and the last
-- Sessions), the Sessions (Farms, table, loot, correcting, delete), the Stock, the Settings; and
-- /gd debug. Catches wiring errors the pure tests cannot see.
-- Run from the Module folder: luajit tests/smoke.lua

-- WoW API ----------------------------------------------------------------------

local chat = {}
-- The wall clock (time()), moved on by the test.
local wallClock = 1765270800
_G.time = function() return wallClock end
_G.GetTime = function() return 5 end
_G.date = function(format, t) return os.date(format, t or wallClock) end -- the calendar follows the test's clock
-- The player's character (WoW Forever: first name and surname, no realm) and zone.
local characterName, zoneText = "Omny Bonk", "Felwood"
_G.UnitName = function() return characterName end
_G.GetRealZoneText = function() return zoneText end
-- The gold in each character's bags, in copper.
local goldOf = { ["Omny Bonk"] = 1000000, ["Hunty Bonk"] = 250000 }
_G.GetMoney = function() return goldOf[characterName] end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}
-- Timers do not fire by themselves: runTimers() fires those waiting.
local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function runTimers()
  local due = timers
  timers = {}
  for _, fn in ipairs(due) do fn() end
end
_G.GameTooltip = { SetOwner = function() end, SetText = function() end, AddLine = function() end,
  Show = function() end, Hide = function() end }
-- The client's own loot texts (a German client: the message is not English).
_G.YOU_LOOT_MONEY, _G.LOOT_MONEY_SPLIT = "Ihr erhaltet Beute: %s", "Euer Anteil an der Beute: %s"
_G.GOLD_AMOUNT, _G.SILVER_AMOUNT, _G.COPPER_AMOUNT = "%d Gold", "%d Silber", "%d Kupfer"
_G.LOOT_ITEM_SELF, _G.LOOT_ITEM_SELF_MULTIPLE = "Ihr erhaltet Beute: %s.", "Ihr erhaltet Beute: %sx%d."
_G.LOOT_ITEM_PUSHED_SELF, _G.LOOT_ITEM_PUSHED_SELF_MULTIPLE = "Ihr bekommt den Gegenstand: %s.", "Ihr bekommt den Gegenstand: %sx%d."
_G.LOOT_ITEM_CREATED_SELF, _G.LOOT_ITEM_CREATED_SELF_MULTIPLE = "Ihr stellt her: %s.", "Ihr stellt her: %sx%d."
-- The items the client knows (its item cache): name, quality, what a
-- vendor pays for one and its bind type (none when left out). An item not
-- in it yet is unknown until it loaded.
local ITEMS = {
  [14047] = { name = "Runenstoff", quality = 1, sellPrice = 400 },
  [7074] = { name = "Angeschlagene Klaue", quality = 0, sellPrice = 7 }, -- grey
  [11078] = { name = "Reliktkastenschlüssel", quality = 1, sellPrice = 0, bind = 4 }, -- a quest item: no vendor price
}
local function itemLink(id, name)
  return "|cffffffff|Hitem:" .. id .. "::::::::60:::::::|h[" .. (name or ITEMS[id].name) .. "]|h|r"
end
-- GetItemInfo with the real order of results (the 11th is the sell price,
-- the 14th the bind type).
_G.GetItemInfo = function(item)
  local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
  local i = ITEMS[id]
  if not i then return nil end
  return i.name, itemLink(id), i.quality, 55, 50, "Handwerkswaren", "Stoff", 20, "", 132903, i.sellPrice, 7, 5, i.bind or 0
end

-- Events this client knows; registering any other one errors, as in WoW.
-- LOOT_READY and CHAT_MSG_CURRENCY are missing here.
local KNOWN_EVENTS = { DISPLAY_SIZE_CHANGED = true, UI_SCALE_CHANGED = true, PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, PLAYER_LOGOUT = true, ADDON_LOADED = true,
  CHAT_MSG_MONEY = true, CHAT_MSG_LOOT = true, LOOT_OPENED = true, LOOT_SLOT_CLEARED = true, LOOT_CLOSED = true,
  PLAYER_MONEY = true, GET_ITEM_INFO_RECEIVED = true }
_G.C_EventUtils = { IsEventValid = function(event) return KNOWN_EVENTS[event] == true end }

-- Secret values: the client hides them from AddOns; reading them errors, so
-- only issecretvalue may look at them.
local SECRET = setmetatable({}, {
  __tostring = function() error("attempt to read a secret value") end,
  __concat = function() error("attempt to concatenate a secret value") end,
  __eq = function() error("attempt to compare a secret value") end,
})
_G.issecretvalue = function(v) return rawequal(v, SECRET) end

-- Frames, textures and font strings: every widget remembers its parent, shown
-- state, text and scripts; unknown methods (layout, colours) do nothing.
local widgets = {}
local Widget = {}
local function newWidget(kind, parent)
  local w = { kind = kind, parent = parent, shown = true, scripts = {}, events = {} }
  widgets[#widgets + 1] = w
  return setmetatable(w, { __index = function(_, k)
    if Widget[k] then return Widget[k] end
    if type(k) == "string" and k:match("^%u") then return function() end end
  end })
end
function Widget:RegisterEvent(event)
  if not KNOWN_EVENTS[event] then error("Attempt to register unknown event \"" .. event .. "\"") end
  self.events[event] = true
end
function Widget:UnregisterEvent(event) self.events[event] = nil end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:GetScript(name) return self.scripts[name] end
function Widget:Show()
  if self.shown then return end
  self.shown = true
  if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Widget:Hide()
  if not self.shown then return end
  self.shown = false
  if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Widget:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Widget:IsShown() return self.shown end
function Widget:IsVisible() return self.shown and (self.parent == nil or self.parent:IsVisible()) end
function Widget:SetSize(w, h) self.sizeW, self.sizeH = w, h end
function Widget:SetWidth(w) self.sizeW = w end
function Widget:SetAlpha(a) self.alpha = a end
function Widget:GetAlpha() return self.alpha or 1 end
-- A font string's text width: 5 px per letter, colour codes not counted.
function Widget:GetStringWidth()
  return #((self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 5
end
-- A font string made from a template the client lacks has no font: setting its text errors, as in WoW.
function Widget:SetText(text)
  if self.kind == "FontString" and not self.font then error("FontString:SetText(): Font not set") end
  self.text = text
end
function Widget:SetTexture(texture) self.texture = texture end
function Widget:GetText() return self.text end
function Widget:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
function Widget:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
function Widget:CreateTexture() return newWidget("Texture", self) end
function Widget:CreateFontString(_, _, template)
  local fs = newWidget("FontString", self)
  fs.template = template
  fs.font = template == nil or _G[template] ~= nil
  return fs
end
function Widget:SetFontObject(font) self.font = font ~= nil end
-- The same point set again replaces the one before, as in WoW.
function Widget:SetPoint(...)
  self.points = self.points or {}
  for i, p in ipairs(self.points) do
    if p[1] == (...) then self.points[i] = { ... } return end
  end
  self.points[#self.points + 1] = { ... }
end
function Widget:ClearAllPoints() self.points = {} end
function Widget:GetPoint(i) return unpack((self.points or {})[i or 1] or {}) end
function Widget:SetHeight(h) self.height = h end
function Widget:GetHeight() return self.height end
function Widget:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
-- A mouse button released over a frame (a click without a drag).
function Widget:MouseUp(button) if self.scripts.OnMouseUp then self.scripts.OnMouseUp(self, button) end end
_G.UIParent = newWidget("Frame")
UIParent:SetHeight(768)
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent)
  local w = newWidget(kind, parent)
  if name then _G[name] = w end
  return w
end
_G.UISpecialFrames, _G.tinsert = {}, table.insert
-- The font templates this client has (FontStyles.xml).
for _, font in ipairs({ "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontNormalHuge", "GameFontHighlight",
  "GameFontHighlightSmall", "GameFontHighlightLarge", "GameFontHighlightHuge", "GameFontDisableSmall" }) do
  _G[font] = {}
end
-- The Hub's Overview reads the AddOn list; this test only needs it to work.
_G.C_AddOns = {
  GetNumAddOns = function() return 0 end,
  GetAddOnInfo = function() end, IsAddOnLoaded = function() end, GetAddOnDependencies = function() end,
}
local function fireEvent(event, ...)
  for _, f in ipairs(widgets) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end
-- Lets `seconds` pass for the shown frames (their OnUpdate).
local function tick(seconds)
  for _, f in ipairs(widgets) do
    if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f, seconds) end
  end
end

local function isInside(w, root)
  while w do if w == root then return true end; w = w.parent end
  return false
end
local function visibleTexts(root)
  local texts = {}
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w.text and w:IsVisible() and isInside(w, root) then texts[#texts + 1] = w.text end
  end
  return texts
end

-- Load the Core, then the Module ---------------------------------------------------

local function loadAddOn(dir, addonName)
  local ns = {}
  for line in io.lines(dir .. addonName .. ".toc") do
    if line:match("%.lua%s*$") then
      assert(loadfile(dir .. (line:gsub("\\", "/"):gsub("%s+$", ""))))(addonName, ns)
    end
  end
  return ns
end
-- The AddOns load and the character enters the world: after a login
-- (isReload false) or a /reload.
local gdNs -- GoldDigger's addon namespace, of the last load
local function enter(isReload)
  loadAddOn("../OmnyForever/", "OmnyForever") -- the Core first (## Dependencies)
  -- The Debug Window's lines go to chat, so the checks below read them there.
  OmnyForever.ShowDebugWindow = function(_, text) for line in text:gmatch("[^\n]+") do _G.print(line) end end
  gdNs = loadAddOn("", "OmnyForever_GoldDigger")
  fireEvent("GROUP_ROSTER_UPDATE") -- the client may send it before the login
  fireEvent("PLAYER_LOGIN")
  fireEvent("PLAYER_ENTERING_WORLD", not isReload, isReload)
end
local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end
-- The character leaves the world (PLAYER_LOGOUT fires before a reload too),
-- the old UI is gone, GoldDiggerDB comes back as saved.
local function leave()
  fireEvent("PLAYER_LOGOUT")
  for _, w in ipairs(widgets) do w.events, w.scripts.OnUpdate = {}, nil end
  GoldDiggerSessionWindow = nil
  GoldDiggerDB = copy(GoldDiggerDB)
end
local function reload() leave(); enter(true) end
local function relog(seconds, name)
  leave()
  wallClock = wallClock + seconds
  characterName = name or characterName
  enter(false)
end

enter(false)

local function gd(msg)
  chat = {}
  SlashCmdList.GOLDDIGGER(msg)
  return chat
end
local function has(lines, text)
  for _, l in ipairs(lines) do if l:find(text, 1, true) then return true end end
  return false
end
local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end

-- An anchor of the Core's layout editor: nil for a Core without RegisterAnchor, false when missing.
local function anchorOf(id)
  if not OmnyForever.GetAnchors then return nil end
  for _, d in ipairs(OmnyForever.GetAnchors()) do if d.id == id then return d end end
  return false
end
local function near(a, b) return type(a) == "number" and math.abs(a - b) < 1e-6 end
local function windowShown() return GoldDiggerSessionWindow ~= nil and GoldDiggerSessionWindow:IsShown() end
local function windowTexts() return visibleTexts(GoldDiggerSessionWindow) end
local function current(name) return GoldDiggerDB.current[name or characterName] end
local function loot(message) fireEvent("CHAT_MSG_MONEY", message) end
-- The chat message of a looted item or stack.
local function lootItem(id, count, name)
  fireEvent("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. itemLink(id, name) .. (count and ("x" .. count) or "") .. ".")
end
-- The client now knows item `id`.
local function itemLoaded(id, info)
  ITEMS[id] = info
  fireEvent("GET_ITEM_INFO_RECEIVED", id, true)
end
local function held(session, id)
  for _, e in ipairs(session.items) do if e.id == id then return e end end
end
-- The character's gold becomes `copper` (a sale, a repair, loot).
local function setGold(copper)
  goldOf[characterName] = copper
  fireEvent("PLAYER_MONEY")
end
-- The Ledger's day number of the test's clock, and what the Ledger keeps of a character.
local function dayNow()
  local t = os.date("*t", wallClock)
  local y, m = t.year, t.month
  if m <= 2 then y, m = y - 1, m + 12 end -- Julian day number, moved to 1970-01-01 = 0
  return math.floor(365.25 * (y + 4716)) + math.floor(30.6001 * (m + 1)) + t.day - 13 - 1524 - 2440588
end
local function kept(name) return GoldDiggerDB.ledger.characters[name] end

io.write("Smoke\n")

local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "GoldDigger" and registered[1].name == "GoldDigger"
  and registered[1].accent[1] == 0.722 and registered[1].accent[2] == 0.878 and registered[1].accent[3] == 0.29
  and registered[1].tab and not registered[1].tooltip,
  "GoldDigger registers with the Core: lime accent, a Module Tab, no Minimap Button tooltip section")
check(type(GoldDiggerDB) == "table" and GoldDiggerDB.version == 1 and next(GoldDiggerDB.current) == nil,
  "GoldDiggerDB exists after login (versioned), without a Session")
check(not windowShown(), "the Session window is hidden while no Session exists")

-- /gd and the Module Tab.
gd("")
local hub = OmnyForeverHub
-- A text without colour codes and links (as the player reads it).
local function plain(text)
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))
end
-- The GoldDigger tab of the open Hub and the parts of its page `key` ("dashboard", "sessions", "stock", "settings").
local function theTab()
  for _, w in ipairs(widgets) do if rawget(w, "subTabs") and isInside(w, hub) then return w end end
end
local function parts(key) return theTab().pages[key].parts end
-- The scroll bar's track grabbed at its middle and pulled past its end (`to`: "top" or "bottom").
local function drag(bar, to)
  local saved, y = GetCursorPosition, -(bar.sizeH or 0) / 2
  bar.GetTop = function() return 0 end
  bar.GetEffectiveScale = function() return 1 end
  _G.GetCursorPosition = function() return 0, y end
  bar.scripts.OnMouseDown(bar, "LeftButton")
  y = to == "top" and 9999 or -9999
  bar.scripts.OnUpdate(bar)
  bar.scripts.OnMouseUp(bar, "LeftButton")
  _G.GetCursorPosition = saved
end
local function option(key) return theTab().pages.settings.options[key].control end
local function live() return parts("dashboard").live end
local function openPage(key) theTab().subTabs[key]:Click() end
local function hubTexts()
  local texts = visibleTexts(hub)
  for i, text in ipairs(texts) do texts[i] = plain(text) end
  return texts
end
local function hubButton(text)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.label and w.label.text == text and w:IsVisible() and isInside(w, hub) then return w end
  end
end
check(hub and hub:IsShown() and theTab().pages.dashboard:IsShown() and not theTab().pages.sessions:IsShown()
  and hubButton("Dashboard") and hubButton("Sessions") and hubButton("Stock") and hubButton("Settings")
  and has(hubTexts(), "No Session") and has(hubTexts(), "Start one and farm: it counts what you loot."),
  "/gd opens the Hub on the Dashboard: four sub-tabs, no Session yet")
-- The first part of a texture's or a text's colour.
local ACCENT, DIM, FAINT, ON_ACCENT = 0.722, 0.541, 0.361, 0.067
local function tint(w) return w.color and w.color[1] end
local function textTint(w) return w.textColor and w.textColor[1] end
check(tint(live().dot) == FAINT and textTint(hubButton("Start Session").label) == ON_ACCENT and not hubButton("Pause") and not hubButton("Stop"),
  "without a Session its card has a grey square and Start Session filled (dark label), no Pause or Stop")
openPage("settings")
hubButton("Reprice all"):Click()
check(not theTab().confirm:IsVisible() and hubButton("Reprice all"):GetAlpha() < 1, "Reprice all does nothing while no Session is saved")
openPage("sessions")
check(has(hubTexts(), "No saved Sessions yet. Stop a Session and it is listed here.") and not parts("sessions").detail:IsShown(),
  "the page Sessions says that none is saved")
openPage("dashboard")
check(has(gd("nonsense"), "/gd start") and has(chat, "/gd compact"), "an unknown /gd command prints the commands")
check(has(gd("pause"), "No Session") and has(gd("stop"), "No Session") and next(GoldDiggerDB.current) == nil,
  "/gd pause and /gd stop without a Session say so")
loot("Ihr erhaltet Beute: 5 Silber")
check(next(GoldDiggerDB.current) == nil and #GoldDiggerDB.saved == 0, "money looted without a Session is not counted")

-- Start (the tab's button), looted money.
hubButton("Start Session"):Click()
local s = current()
check(s and s.state == "running" and s.character == "Omny Bonk" and s.zone == "Felwood" and s.startedAt == wallClock
  and s.money == 0, "Start Session starts the character's Session: running, with character, zone and start")
local window = GoldDiggerSessionWindow
check(windowShown() and window.zone.text == "Felwood" and tint(window.dot) == ACCENT and textTint(window.zone) == ACCENT
  and has(windowTexts(), "0:00") and window.rate.text == "0|cffeda55fc|r" and has(windowTexts(), "/ h") and has(windowTexts(), "Haul")
  and has(windowTexts(), "Pause") and has(windowTexts(), "Stop") and tint(window.split.track) and window.split.track:IsShown(),
  "the Session window (D1) shows by itself: accent square and zone, 0:00, the Rate, the Haul, an empty split bar, Pause, Stop")
-- The window's loot ticker as shown: per line its name, value and alpha.
local function ticker()
  local shown = {}
  for _, line in ipairs(GoldDiggerSessionWindow.ticker) do
    if line:IsVisible() then shown[#shown + 1] = { name = line.name.text, value = line.value.text, alpha = line:GetAlpha(),
      icon = line.icon:IsShown() and line.icon.icon.texture or nil, link = line.link } end
  end
  return shown
end
check(#ticker() == 0 and not window.rule:IsShown() and window.sizeW == 190 and window.sizeH == 108,
  "no Haul yet: the ticker's rule and lines are hidden, the window is as tall as D1 (190 x 108)")
check(not hubButton("Start Session") and live().name.text == "On the way" and tint(live().dot) == ACCENT and live().time.text == "0:00"
  and plain(live().haul.text) == "0c" and plain(live().rate.text) == "0c / h" and hubButton("Pause") and hubButton("Stop"),
  "the Dashboard's card shows the running Session instead of Start: accent square, on the way without loot, time, Haul, Rate, Pause, Stop")
check(window.rate.template == "GameFontHighlightLarge", "the Rate is the window's big number")
check(has(gd("start"), "already exists") and current() == s, "/gd start with a Session says one exists")

loot("Ihr erhaltet Beute: 1 Gold, 2 Silber, 3 Kupfer")
check(s.money == 10203, "the player's looted money goes into the Haul")
loot("Euer Anteil an der Beute: 50 Kupfer")
check(s.money == 10253, "the player's share of a group's money goes into the Haul")
local lines = ticker()
check(#lines == 1 and lines[1].name == "Money" and lines[1].value == "+1|cffffd100g|r 2|cffc7c7cfs|r 53|cffeda55fc|r"
  and textTint(window.ticker[1].name) == DIM and window.rule:IsShown() and window.sizeH == 108 + 10 + 14,
  "money looted within seconds is one Loot Burst: one \"Money\" line (dim) with the sum below the rule; the window grows by it")
check(lines[1].icon == "Interface\\Icons\\INV_Misc_Coin_01" and lines[1].link == nil,
  "the money line has a coin icon and no item tooltip")
loot("Bonk erhält Beute: 9 Gold")
loot(SECRET)
check(s.money == 10253, "another player's money and a secret message are not counted, without an error")
wallClock = wallClock + 1800
tick(1)
check(window.title and has(visibleTexts(window.title), "30:00") and has(windowTexts(), "1|cffffd100g|r 2|cffc7c7cfs|r 53|cffeda55fc|r")
  and window.rate.text == "2|cffffd100g|r 5|cffc7c7cfs|r 6|cffeda55fc|r",
  "half an hour later the window shows 30:00, the Haul and the Rate per hour")

-- Pause and resume (the window's button, /gd).
GoldDiggerSessionWindow.pause:Click()
check(s.state == "paused" and tint(window.dot) == DIM and textTint(window.zone) == DIM and has(windowTexts(), "Resume")
  and window.strip:IsShown() and window.strip.word.text == "PAUSED" and window.strip.since.text == "0:00"
  and not window.rate.text:find("|c", 1, true) and window.resume:IsShown() and not window.pause:IsShown()
  and has(visibleTexts(window.title), "Felwood"),
  "the window's Pause button pauses the Session: the zone in full, a PAUSED strip with how long, the Rate without coin colours, Resume filled")
loot("Ihr erhaltet Beute: 9 Gold")
wallClock = wallClock + 600
tick(1)
check(s.money == 10253 and has(windowTexts(), "30:00"), "while paused neither money nor time counts")
GoldDiggerSessionWindow.pause:Click()
check(s.state == "running" and has(windowTexts(), "Pause"), "the Resume button resumes it")
local function hubStatus() return (OmnyForever.Modules()[1].status()) end
check(hubStatus() == "Session running", "the Hub's status: Session running")
gd("pause")
check(hubStatus() == "Session paused", "the Hub's status: Session paused")
gd("resume")
check(has(gd("pause"), "Session paused") and s.state == "paused" and has(gd("resume"), "Session resumed")
  and s.state == "running", "/gd pause and /gd resume do the same")

-- Looted items: each with its Item Value at the vendor price.
lootItem(14047, 3)
check(#s.items == 1 and s.items[1].id == 14047 and s.items[1].link == itemLink(14047) and s.items[1].count == 3
  and s.items[1].value == 1200 and s.items[1].source == "vendor",
  "a looted stack goes into the Session: item ID, link, count, Item Value (vendor price x count), price source")
lootItem(14047, 2)
lootItem(7074)
check(#s.items == 2 and held(s, 14047).count == 5 and held(s, 14047).value == 2000 and held(s, 7074).count == 1
  and held(s, 7074).value == 7, "the same item again adds to its count and value; a grey item counts at its vendor price")
lootItem(11078)
check(#s.items == 3 and held(s, 11078).value == 0 and held(s, 11078).source == "vendor",
  "an item without a vendor price is held with the value 0")
lines = ticker()
check(#lines == 3 and lines[1].name == "|cffffffffRunenstoff x5|r" and lines[1].value == "+20|cffc7c7cfs|r"
  and lines[2].name == "|cffffffffAngeschlagene Klaue|r" and lines[2].value == "+7|cffeda55fc|r"
  and lines[3].name == "|cffffffffReliktkastenschl\195\188ssel|r" and lines[3].value == "+0|cffeda55fc|r"
  and lines[1].alpha == 1 and lines[2].alpha == 0.85 and lines[3].alpha == 0.7
  and window.sizeH == 108 + 10 + 3 * 14 and #s.recent == 3
  and lines[1].icon and lines[1].icon ~= "Interface\\Icons\\INV_Misc_Coin_01" and lines[1].link == itemLink(14047),
  "loot after a pause is a new Loot Burst: one line per item (\"x5\" for both stacks), the most valuable first, lower lines fainter")
tick(1)
check(has(windowTexts(), "1|cffffd100g|r 22|cffc7c7cfs|r 60|cffeda55fc|r"),
  "the window's Haul is the looted money plus the Item Values")
-- 1g 2s 53c money and 20s 7c of vendor-valued items: two parts, 1px apart.
check(window.split.widths.money == 144 and window.split.widths.vendor == 29 and window.split.widths.auction == 0
  and window.split.parts.money:IsShown() and not window.split.parts.auction:IsShown() and not window.split.track:IsShown(),
  "the window's split bar (174 px) shows money and vendor-valued items by their share, no auction part")
check(live().name.text == "Felwood" and plain(live().haul.text) == "1g 22s" and live().time.text == "30:00"
  and plain(live().rate.text) == "2g 45s / h" and live().note.text == "7 items looted",
  "the Dashboard's card: once something is looted its Farm, the Haul and Rate short, how many items")
hubButton("Pause"):Click()
check(s.state == "paused" and live().note.text == "Paused, the clock stands" and tint(live().dot) == FAINT and hubButton("Resume")
  and has(windowTexts(), "Resume"), "the card's Pause button pauses the Session: grey square, said below, Resume (in the window too)")
hubButton("Resume"):Click()
check(s.state == "running" and hubButton("Pause") and tint(live().dot) == ACCENT, "the card's Resume button resumes it")
openPage("sessions")
do
  local p = parts("sessions")
  check(p.live:IsShown() and plain(p.live.farm.text) == "Felwood  running" and p.live.texts.date.text == "now" and p.detail:IsShown()
    and plain(p.detail.haul.text) == "1g 22s" and hubButton("Pause") and not hubButton("Delete"),
    "the page Sessions has the running one on top of the table and shows it at the right, with Pause and Stop")
  check(p.detail.split.widths.money == 253 and p.detail.split.widths.vendor == 50 and plain(p.detail.parts.money.value.text) == "1g 2s"
    and plain(p.detail.parts.vendor.value.text) == "20s" and plain(p.detail.parts.auction.value.text) == "0c",
    "its split bar (304 px) and what each part is worth")
end
openPage("dashboard")
fireEvent("CHAT_MSG_LOOT", "Bonk bekommt Beute: " .. itemLink(14047) .. "x20.")
fireEvent("CHAT_MSG_LOOT", "Ihr bekommt den Gegenstand: " .. itemLink(14047) .. "x20.") -- a quest reward, a bought item
fireEvent("CHAT_MSG_LOOT", "Ihr stellt her: " .. itemLink(14047) .. ".") -- crafted
fireEvent("CHAT_MSG_LOOT", SECRET)
check(#s.items == 3 and held(s, 14047).count == 5,
  "another player's loot, a quest reward or bought item, a crafted item and a secret message are not counted")
check(has(gd("debug"), "last own item message = " .. OmnyForever.DebugPlain(itemLink(14047)) .. " x1, item 14047, created, value 4s (vendor), not counted: no loot (created)"),
  "/gd debug says what the last item message of the player's own was and why it was not counted")
gd("pause")
lootItem(14047, 20)
check(held(s, 14047).count == 5 and has(gd("debug"), "x20, item 14047, loot, value 80s (vendor), not counted: Session paused"),
  "an item looted while paused is not counted; /gd debug says what was read and why it was not counted")
gd("resume")
-- An item the client does not know yet is counted, and valued once it does.
lootItem(8846, 2, "Gromsblut")
lines = ticker()
check(#lines == 4 and lines[4].name == "+1 more" and lines[4].value == "?" and lines[4].alpha == 1
  and textTint(window.ticker[4].name) == 0.361 and textTint(window.ticker[4].value) == 0.361
  and window.sizeH == 108 + 10 + 4 * 14,
  "a 4th line goes into \"+1 more\" (faint); an item the client does not know yet shows \"?\" and comes last")
check(lines[4].icon == nil and lines[4].link == nil and lines[3].icon ~= nil,
  "the \"+N more\" line has no icon and no tooltip; the item lines have their icons")
check(held(s, 8846).count == 2 and held(s, 8846).value == nil
  and has(gd("debug"), "item 8846, loot, value unknown (not loaded), counted, valued once the client knows the item")
  and has(chat, "GET_ITEM_INFO_RECEIVED = registered, items waiting for their prices = 8846"),
  "an item the client does not know yet is held without a value; /gd debug says it waits")
fireEvent("GET_ITEM_INFO_RECEIVED", 14047, true) -- some other item loaded
check(held(s, 8846).value == nil, "another item's info changes nothing")
itemLoaded(8846, { name = "Gromsblut", quality = 1, sellPrice = 250 })
check(held(s, 8846).value == 500 and held(s, 8846).source == "vendor"
  and has(gd("debug"), "items waiting for their prices = none"), "it is valued once the client knows it")
check(ticker()[2].name == "|cffffffffGromsblut x2|r" and ticker()[2].value == "+5|cffc7c7cfs|r"
  and ticker()[4].name == "+1 more" and ticker()[4].value == "+0|cffeda55fc|r",
  "and its ticker line shows its value then and moves up")
lootItem(13463, 1, "Traumblatt") -- still unknown at the /reload below
lootItem(14047, 1)
check(has(gd("debug"), "last own item message = " .. OmnyForever.DebugPlain(itemLink(14047)) .. " x1, item 14047, loot, value 4s (vendor), counted")
  and has(chat, "loot: Ihr erhaltet Beute: %sx%d.") and has(chat, "pushed: Ihr bekommt den Gegenstand: %s.")
  and has(chat, "items = 5 (value 29s 7c)"),
  "/gd debug prints the item texts, the last item message (item, count, value, counted) and the Session's items")

-- The window's position.
check(GoldDiggerSessionWindow.points[1][1] == "LEFT", "the window starts at the left of the screen")
GoldDiggerSessionWindow:ClearAllPoints()
GoldDiggerSessionWindow:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -200) -- as the game leaves it after a drag
GoldDiggerSessionWindow.title.scripts.OnDragStop()
check(GoldDiggerDB.window.point == "TOPLEFT" and GoldDiggerDB.window.x == 300 and GoldDiggerDB.window.y == -200,
  "dragging the window stores its position per account")

-- /reload: the Session goes on.
wallClock = wallClock + 60
reload()
s = current()
check(s and s.state == "running" and s.money == 10253 and held(s, 14047).count == 6 and held(s, 14047).value == 2400
  and windowShown() and has(windowTexts(), "31:00") and has(windowTexts(), "1|cffffd100g|r 31|cffc7c7cfs|r 60|cffeda55fc|r"),
  "after a /reload the Session is still running, with its Haul (money and items) and running time, and the window is back")
check(held(s, 13463).value == nil, "an item still unknown at the /reload still waits")
lines = ticker()
check(#lines == 4 and lines[1].name == "|cffffffffRunenstoff x6|r" and lines[1].value == "+24|cffc7c7cfs|r"
  and lines[2].name == "|cffffffffGromsblut x2|r" and lines[3].name == "|cffffffffAngeschlagene Klaue|r"
  and lines[4].name == "+2 more" and lines[4].value == "?"
  and GoldDiggerSessionWindow.sizeH == 108 + 10 + 4 * 14, "the Loot Burst is the same after the /reload")
itemLoaded(13463, { name = "Traumblatt", quality = 1, sellPrice = 300 })
check(held(s, 13463).value == 300, "and is valued once the client knows it")
tick(1)
check(ticker()[3].name == "|cffffffffTraumblatt|r" and ticker()[4].name == "+2 more" and ticker()[4].value == "+7|cffeda55fc|r",
  "once valued it moves up; the \"+N more\" line sums what its lines added")
check(GoldDiggerSessionWindow.points[1][1] == "TOPLEFT" and GoldDiggerSessionWindow.points[1][4] == 300,
  "the window is where it was dragged to")
fireEvent("PLAYER_ENTERING_WORLD", false, false) -- a loading screen (an instance portal)
check(s.state == "running", "a loading screen does not pause the Session")

-- The compact bar (D3): a right-click on the title bar, on the bar, /gd compact.
window = GoldDiggerSessionWindow
window.title:MouseUp("LeftButton")
check(not GoldDiggerDB.compact and window.normal:IsShown(), "a left click on the title bar does not switch")
window.title:MouseUp("RightButton")
local bar = window.compact
-- Expected width: 1 + stripe 3 + 6, square 8, 6, the three texts (5 px a letter here) 10 apart, 10, two 18 px buttons 4 apart, 4.
local function barWidth(time, haul, rate) return 10 + 8 + 6 + (#time + #haul + #rate) * 5 + 3 * 10 + 18 + 4 + 18 + 4 end
check(GoldDiggerDB.compact == true and bar:IsShown() and not window.normal:IsShown() and window.sizeH == 26
  and not has(windowTexts(), "Haul") and bar.time.text == "31:00" and bar.haul.text == "1|cffffd100g|r 34|cffc7c7cfs|r 60|cffeda55fc|r"
  and bar.rate.text == "2|cffffd100g|r 60|cffc7c7cfs|r 52|cffeda55fc|r / h" and textTint(bar.rate) == ACCENT
  and textTint(bar.time) == DIM and bar.pause.label.text == "II" and bar.stop.label.text == "X"
  and tint(bar.stripe) == ACCENT and tint(bar.dot) == ACCENT
  and window.sizeW == barWidth("31:00", "1g 34s 60c", "2g 60s 52c / h"),
  "a right-click on the title bar makes the window the compact bar (26 px, as wide as its content): stripe, square, time, Haul, Rate in accent, II, X")
bar.pause:Click()
check(s.state == "paused" and tint(bar.stripe) == DIM and not bar.dot:IsShown() and bar.pause.label.text == ">"
  and bar.state:IsShown() and bar.state.text == "PAUSED 0:00" and textTint(bar.rate) == DIM,
  "the bar's II pauses the Session: stripe grey, PAUSED and how long in place of the square, the Rate dim, the button says >")
bar.pause:Click()
check(s.state == "running" and tint(bar.stripe) == ACCENT and bar.pause.label.text == "II" and not bar.state:IsShown()
  and bar.dot:IsShown() and textTint(bar.rate) == ACCENT, "> resumes it: the square back, the Rate in accent")
window:ClearAllPoints()
window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 500, -100)
bar.scripts.OnDragStop()
check(GoldDiggerDB.window.x == 500 and GoldDiggerDB.window.y == -100 and bar.scripts.OnDragStart ~= nil,
  "the bar is dragged like the title bar and its position is kept")
reload()
window = GoldDiggerSessionWindow
check(window.compact:IsShown() and not window.normal:IsShown() and window.sizeH == 26 and window.points[1][4] == 500,
  "after a /reload the window is still compact, where it was dragged to")
window.compact:MouseUp("RightButton")
check(GoldDiggerDB.compact == false and window.normal:IsShown() and not window.compact:IsShown()
  and window.sizeW == 190 and window.sizeH == 108 + 10 + 4 * 14 and has(windowTexts(), "Haul"),
  "a right-click on the bar makes it the normal window again, with its ticker")
check(has(gd("compact"), "Session window: compact") and GoldDiggerDB.compact == true and window.compact:IsShown(),
  "/gd compact switches to the compact bar")
check(has(gd("compact"), "Session window: normal") and GoldDiggerDB.compact == false and window.normal:IsShown(),
  "and back")

-- Logout: paused; another character has no Session; back on the first it is there, paused.
lootItem(12365, 1, "Verdichteter Stein") -- unknown now, known by the next login (no event seen)
ITEMS[12365] = { name = "Verdichteter Stein", quality = 1, sellPrice = 100 }
relog(7200, "Hunty Bonk")
check(held(current("Omny Bonk"), 12365).value == 100, "an item that waited is valued at the next load, once the client knows it")
check(current("Omny Bonk").state == "paused" and current() == nil and not windowShown(),
  "after a logout the Session is paused, and another character has none (no window)")
zoneText = "Tanaris"
gd("start")
loot("Ihr erhaltet Beute: 70 Kupfer")
check(current().zone == "Tanaris" and current().money == 70 and current("Omny Bonk").money == 10253 and windowShown(),
  "the other character starts its own Session")
relog(3600, "Omny Bonk")
s = current()
check(s.state == "paused" and windowShown() and tint(GoldDiggerSessionWindow.dot) == DIM and has(windowTexts(), "31:00")
  and has(windowTexts(), "Resume"),
  "back on the first character its Session is there, paused, the time away not counted")
gd("resume")
wallClock = wallClock + 60
loot("Ihr erhaltet Beute: 47 Kupfer")

-- /gd debug.
fireEvent("CHAT_MSG_LOOT", "Ihr erhaltet Beute: [Runenstoff]x2.", SECRET)
local dump = gd("debug")
check(has(dump, "CHAT_MSG_MONEY = registered, seen 1x, not secret (last: Ihr erhaltet Beute: 47 Kupfer)")
  and has(dump, "CHAT_MSG_LOOT = registered, seen 1x, SECRET (last: Ihr erhaltet Beute: [Runenstoff]x2., <secret>)")
  and has(dump, "last own item message = [Runenstoff] x2, item nil, loot, no value, not counted: no item ID in the message")
  and has(dump, "LOOT_READY = NOT REGISTERED") and has(dump, "LOOT_OPENED = registered, not seen yet"),
  "/gd debug lists the loot events: registered or not, how often seen, the last arguments, secret or not")
check(has(dump, "last money message = 47 copper, counted") and has(dump, "Ihr erhaltet Beute: %s")
  and has(dump, "state=running") and has(dump, "character=Omny Bonk") and has(dump, "money=10300")
  and has(dump, "saved Sessions = 0"), "/gd debug prints the money texts, the last money message and the Session as stored")

-- Stop: saved, the window goes, a new Session can start.
local stopChat = gd("stop")
check(has(stopChat, "Session stopped and saved: 32:00, Haul 1g 36s 7c") and #GoldDiggerDB.saved[1].items == 6 and current() == nil and #GoldDiggerDB.saved == 1
  and GoldDiggerDB.saved[1].state == "stopped" and GoldDiggerDB.saved[1].money == 10300
  and GoldDiggerDB.saved[1].zone == "Felwood" and GoldDiggerDB.saved[1].stoppedAt == wallClock,
  "/gd stop stops the Session and saves it, with its items")
check(not windowShown(), "the window hides when the Session is stopped")
check(current("Hunty Bonk").state == "paused", "the other character's Session is untouched")
gd("")
hub = OmnyForeverHub
check(hubButton("Start Session") and plain(live().note.text) == "Last: Felwood, 1g 36s at 2g 55s / h" and has(hubTexts(), "All 1")
  and #parts("dashboard").last.rows == 1 and plain(parts("dashboard").last.rows[1].haul.text) == "1g 36s",
  "the Dashboard offers Start again, names the last Session with its Rate and lists it")
gd("start")
check(#ticker() == 0 and GoldDiggerSessionWindow.sizeH == 108 and GoldDiggerDB.saved[1].recent == nil,
  "a new Session's window has no ticker; the saved Session keeps no Haul events")
GoldDiggerSessionWindow.stop:Click()
check(#GoldDiggerDB.saved == 2 and current() == nil and not windowShown(), "the window's Stop button stops and saves too")
check(#parts("dashboard").last.rows == 2 and has(hubTexts(), "All 2"), "and the Dashboard lists it, too")

-- Auctionator (Auctionator\Source\API1, the real signature: callerID first,
-- errors like the original; no price before its database is there). Until
-- here there was none: every item at its vendor price.
lootItem(14047) -- no Session: read and valued, not counted
check(has(gd("debug"), "Auctionator.API.v1 = MISSING") and has(chat, "auction none (no Auctionator), price source vendor"),
  "without Auctionator /gd debug says so, and the last item was valued at its vendor price")
local AH = { [14047] = 1500, [7074] = 3, [11078] = 5000, [16802] = 90000, [8170] = 2200, [12803] = 40000 }
local ahReady, callers = true, {}
_G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(callerID, itemID)
  if type(callerID) ~= "string" then error("Auctionator.API: callerID must be a string") end
  if type(itemID) ~= "number" then error("Usage Auctionator.API.v1.GetAuctionPriceByItemID(string, number)") end
  callers[callerID] = true
  if not ahReady then return nil end
  return AH[itemID]
end } } }
ITEMS[16802] = { name = "Arkanistengurt", quality = 4, sellPrice = 2500, bind = 1 } -- bound when picked up
ITEMS[8170] = { name = "Unverwüstliches Leder", quality = 1, sellPrice = 500 }
gd("start")
s = current()
lootItem(14047, 2)
check(#s.items == 1 and s.items[1].value == 3000 and s.items[1].source == "auction",
  "with Auctionator an item that can be traded is valued at its auction price when that is higher (price source \"auction\")")
check(next(callers) == "GoldDigger" and next(callers, "GoldDigger") == nil, "Auctionator is called with callerID \"GoldDigger\"")
check(has(gd("debug"), "x2, item 14047, loot, value 30s (auction), counted")
  and has(chat, "last own item's prices = bind type 0 (none), can be traded, vendor 4s, auction 15s, price source auction")
  and has(chat, "Auctionator.API.v1 = present"),
  "/gd debug shows the last item's bind type, vendor price, auction price and the price source chosen")
lootItem(7074)
check(held(s, 7074).value == 7 and held(s, 7074).source == "vendor",
  "an auction price below the vendor price leaves the item at its vendor price")
lootItem(16802)
lootItem(11078)
check(held(s, 16802).value == 2500 and held(s, 16802).source == "vendor" and held(s, 11078).value == 0
  and held(s, 11078).source == "vendor"
  and has(gd("debug"), "bind type 4 (quest), cannot be traded, vendor 0c, auction 50s, price source vendor"),
  "an item bound when picked up and a quest item stay at their vendor price, whatever Auctionator says")
lootItem(13463)
check(held(s, 13463).value == 300 and held(s, 13463).source == "vendor"
  and has(gd("debug"), "auction none (no price), price source vendor"),
  "an item Auctionator has no price for is valued at its vendor price")
AH[14047] = 2000
lootItem(14047, 1)
check(#s.items == 5 and held(s, 14047).count == 3 and held(s, 14047).value == 5000,
  "an Item Value is fixed when looted: a later auction price counts for what is looted then")
-- An item the client does not know yet gets its auction price when it is valued.
lootItem(12803, 2, "Lebende Essenz")
check(held(s, 12803).value == nil, "an item the client does not know yet waits, with Auctionator too")
itemLoaded(12803, { name = "Lebende Essenz", quality = 2, sellPrice = 1000 })
check(held(s, 12803).value == 80000 and held(s, 12803).source == "auction"
  and has(gd("debug"), "value 8g (auction), counted") and has(chat, "vendor 10s, auction 4g, price source auction"),
  "and is valued at its auction price once it is known; /gd debug shows its prices then")
-- Auctionator's price is secret, its API errors, its database is not there yet.
AH[8170] = SECRET
lootItem(8170)
check(held(s, 8170).value == 500 and has(gd("debug"), "auction none (secret), price source vendor"),
  "a secret auction price is no price, without an error")
AH[8170] = nil
-- A client that hides or does not give the bind type: taken as tradable.
ITEMS[7074].bind = SECRET
AH[7074] = 30
lootItem(7074)
ITEMS[7074].bind, AH[7074] = nil, 3
local auctionClaw
for _, e in ipairs(s.items) do if e.id == 7074 and e.source == "auction" then auctionClaw = e end end
check(auctionClaw and auctionClaw.value == 30
  and has(gd("debug"), "bind type not given, taken as tradable, vendor 7c, auction 30c, price source auction"),
  "a secret bind type is taken as tradable, without an error; /gd debug says so")
Auctionator.API.v1.GetAuctionPriceByItemID = function() error("Auctionator broke") end
lootItem(8170)
check(held(s, 8170).value == 1000 and has(gd("debug"), "auction none (error), price source vendor"),
  "an Auctionator call that errors is no price, without an error")
Auctionator.API.v1 = nil
lootItem(14047, 1)
local vendorCloth
for _, e in ipairs(s.items) do if e.id == 14047 and e.source == "vendor" then vendorCloth = e end end
check(vendorCloth and vendorCloth.value == 400 and held(s, 14047).value == 5000,
  "the same item at its vendor price is held beside the one at its auction price")
tick(1)
check(has(windowTexts(), "8|cffffd100g|r 92|cffc7c7cfs|r 37|cffeda55fc|r"), "the window's Haul counts both")
window = GoldDiggerSessionWindow -- made anew since the /reload
check(window.split.widths.money == 0 and window.split.widths.vendor == 9 and window.split.widths.auction == 164
  and not window.split.parts.money:IsShown() and window.split.parts.auction:IsShown(),
  "without looted money the split bar shows vendor- and auction-valued items only")
_G.Auctionator = nil
gd("")
hub = OmnyForeverHub
hubButton("Stop"):Click() -- the card's
check(current() == nil and not windowShown() and hubButton("Start Session"), "the card's Stop button stops and saves the Session")
check(#GoldDiggerDB.saved == 3 and #GoldDiggerDB.saved[3].items == 9, "the Session is saved with its items at both price sources")

-- What the game's tooltip was last given: its title and lines.
local tooltip = {}
GameTooltip.SetText = function(_, text) tooltip = { title = text, lines = {} } end
GameTooltip.AddLine = function(_, text) tooltip.lines[#tooltip.lines + 1] = plain(text) end

-- The Ledger: each character's gold per day, on the Dashboard.
-- What is owned: "name number (changes)" for the big figure.
local function hero()
  local net = parts("dashboard").hero.net
  return net.label.text .. " " .. plain(net.number.text) .. " (" .. plain(net.sub.text) .. ")"
end
-- The gold per character: name and gold; the logged-in one marked.
local function who()
  local list = {}
  for _, part in ipairs(parts("dashboard").who.parts) do
    if part:IsVisible() then list[#list + 1] = (textTint(part.name) == ACCENT and "*" or "") .. part.name.text .. " " .. plain(part.gold.text) end
  end
  return table.concat(list, ", ")
end
-- The day card: its title and values.
local function dayCard()
  local card = parts("dashboard").day
  local v = card.values
  return plain(table.concat({ card.title.text, v.gold.text, v.looted.text, v.rest.text, v.stock.text, v.farmed.text }, " | "))
end
-- The chart's days, the oldest first, and what the mouse over one shows.
local function chartDays()
  local list = {}
  for _, w in ipairs(widgets) do
    if rawget(w, "entry") and w.entry.day and w.parent == theTab().pages.dashboard.chart and w:IsVisible() then list[#list + 1] = w end
  end
  return list
end
local function dayTooltip(i)
  tooltip = {}
  local hit = chartDays()[i]
  hit.scripts.OnEnter(hit)
  return plain(tooltip.title) .. " | " .. table.concat(tooltip.lines, " | ")
end
local function dateOn(day) return os.date("%d.%m.", wallClock - (dayNow() - day) * 86400) end

local firstDay = dayNow()
check(GoldDiggerDB.ledger.version == 1 and kept("Omny Bonk").first == 1000000
  and kept("Omny Bonk").days[firstDay] == 1000000 and kept("Hunty Bonk").days[firstDay] == 250000,
  "each character's gold was recorded for the day at its login (the Ledger is versioned)")
gd("")
check(hero() == "Gold 125g ()" and who() == "*Omny Bonk 100g, Hunty Bonk 25g" and not parts("dashboard").hero.gold:IsShown()
  and has(hubTexts(), "needs Syndicator"),
  "the Dashboard shows the account's gold big (no Net Worth without a Stock) and per character, the richest first, the logged-in one accent")
check(#chartDays() == 1 and dayTooltip(1) == "Today | Gold 125g (0c) | Stock not noted yet | Farmed 10g 29s in 4 Sessions",
  "the chart's only day: its gold and what was farmed")
setGold(940000)
check(kept("Omny Bonk").days[firstDay] == 940000 and kept("Omny Bonk").first == 1000000 and hero() == "Gold 119g ()"
  and dayCard() == "Today | -6g | +1g 3s | -7g 3s | not noted yet | 10g 29s in 4 Sessions"
  and parts("dashboard").day.values.gold.text:find("|cfff27272", 1, true) == 1,
  "a change of the gold is recorded at once and shown on the day card, a loss red: the looted coins apart from sales and spending")
goldOf["Omny Bonk"] = SECRET
fireEvent("PLAYER_MONEY")
check(kept("Omny Bonk").days[firstDay] == 940000 and has(gd("debug"), "Ledger: gold = NOT READ (secret)"),
  "secret gold is not stored, without an error; /gd debug says so")
goldOf["Omny Bonk"] = 940000

-- Two days later the other character logs in and earns.
goldOf["Hunty Bonk"] = 300000 -- it got mail while away
relog(2 * 86400, "Hunty Bonk")
check(dayNow() == firstDay + 2 and kept("Hunty Bonk").days[firstDay + 2] == 300000
  and kept("Hunty Bonk").days[firstDay] == 250000 and kept("Omny Bonk").days[firstDay + 2] == nil,
  "two days later the other character's gold is recorded for the new day, its old day kept")
setGold(450000)
gd("")
hub = OmnyForeverHub
check(hero() == "Gold 139g (+20g today, +20g since " .. dateOn(firstDay) .. ")" and who() == "Omny Bonk 94g, *Hunty Bonk 45g",
  "today counts against the day before, a character not logged in keeps its last gold; the mark moved")
check(#chartDays() == 3 and dayTooltip(2):find("%a%a%a " .. dateOn(firstDay + 1):gsub("%.", "%%.") .. " | Gold 119g %(0c%) | Stock not noted yet$")
  and dayTooltip(3) == "Today | Gold 139g (+20g) | Stock not noted yet", "every day has its place in the chart, played or not")
chartDays()[1]:Click()
check(dayCard():find(dateOn(firstDay) .. " | -6g | +1g 3s | -7g 3s", 1, true) ~= nil, "a click on a day shows it on the day card")
parts("dashboard").day.newer:Click()
check(dayCard():find(dateOn(firstDay + 1) .. " | 0c | none | 0c | not noted yet | no Session", 1, true) ~= nil, "> goes a day on")
parts("dashboard").day.newer:Click()
parts("dashboard").day.newer:Click()
check(dayCard():find("Today | +20g | none | +20g", 1, true) == 1, "up to today, no further")
parts("dashboard").day.older:Click()
check(dayCard():find(dateOn(firstDay + 1), 1, true) ~= nil, "< goes back")

-- Nine days without a login, then the first character again, richer.
goldOf["Omny Bonk"] = 1500000
relog(9 * 86400, "Omny Bonk")
gd("")
hub = OmnyForeverHub
check(hero() == "Gold 195g (+56g today, +56g in 7 days)" and who() == "*Omny Bonk 150g, Hunty Bonk 45g",
  "after days without a login today and the 7 days count against the last value before them")
local function span(i) return parts("dashboard").spans[parts("dashboard").spanList[i]] end
check(#chartDays() == 12 and span(3).label.text == "All 12" and span(3).mark:IsShown(), "the chart shows all twelve days")
span(1):Click()
check(#chartDays() == 7 and span(1).mark:IsShown() and not span(3).mark:IsShown(), "or the last seven")
theTab().OmnyResize(1200, 700)
check(theTab().pages.dashboard.chart.sizeW == 548 + 362 and parts("dashboard").live.points[1][2] == 580 + 362, "on a larger page the chart gets the room")
theTab().OmnyResize(600, 300)
check(theTab().pages.dashboard.chart.sizeW == 548, "never smaller than the Core's page")
reload()
gd("")
hub = OmnyForeverHub
dump = gd("debug")
check(has(dump, "Ledger: gold = 1500000 copper, character = Omny Bonk, day = " .. (firstDay + 11))
  and has(dump, "recorded for the character = 1500000 copper, total = 195g, characters = 2")
  and hero():find("Gold 195g (+56g today", 1, true) == 1, "the Ledger survives a /reload; /gd debug prints the gold read")

-- A client that does not know the gold yet when the character enters the world says 0.
goldOf["Cid Bonk"] = 0
relog(0, "Cid Bonk")
check(kept("Cid Bonk") == nil, "a 0 right after entering the world is not recorded")
goldOf["Cid Bonk"] = 70000
runTimers()
check(kept("Cid Bonk").first == 70000 and kept("Cid Bonk").days[firstDay + 11] == 70000,
  "the gold is read once more a moment later and recorded then")
-- More characters than there is room for (3): the poorest are summed in the last one.
for i = 1, 10 do
  GoldDiggerDB.ledger.characters["Alt" .. i .. " Bonk"] = { first = i * 1000, days = { [firstDay] = i * 1000 } }
end
gd("")
hub = OmnyForeverHub
check(who() == "Omny Bonk 150g, Hunty Bonk 45g, 11 more 12g 50s", "13 characters: the two richest, the others summed")
for i = 1, 10 do GoldDiggerDB.ledger.characters["Alt" .. i .. " Bonk"] = nil end
tick(1)
check(who() == "Omny Bonk 150g, Hunty Bonk 45g, *Cid Bonk 7g", "fewer characters again: each its own")

-- The saved Sessions in the tab: newest first, of every character.
relog(0, "Hunty Bonk")
local huntyStart = current().startedAt
gd("resume")
lootItem(20520, 1, "Dunkle Rune") -- the client does not know it: it waits for its prices
wallClock = wallClock + 600
gd("stop")
check(#GoldDiggerDB.saved == 4 and GoldDiggerDB.saved[4].character == "Hunty Bonk", "the second character stops its Session: four are saved")
gd("")
hub = OmnyForeverHub
local function dateOf(t) return os.date("%Y-%m-%d %H:%M", t) end
local function shortDate(t) return os.date("%d.%m. %H:%M", t) end -- this year: no year
-- The page Sessions: its table's rows of saved Sessions, a row's texts, what is shown at the right.
local function tableRows()
  local rows = {}
  for _, row in ipairs(parts("sessions").rows) do if row:IsVisible() then rows[#rows + 1] = row end end
  return rows
end
local function rowText(row)
  local t = row.texts
  return plain(table.concat({ row.farm.text, t.date.text, t.time.text, t.haul.text, t.rate.text }, " | "))
end
local function farmsOf(rows)
  local names = {}
  for i, row in ipairs(rows) do names[i] = plain(row.farm.text) .. "/" .. row.texts.time.text end
  return table.concat(names, ", ")
end
local function detail() return parts("sessions").detail end
local function detailLines()
  local lines = {}
  for _, line in ipairs(detail().lines) do
    if line:IsVisible() then lines[#lines + 1] = plain(line.name.text .. " | " .. line.mid.text .. " | " .. line.value.text) end
  end
  return lines
end
-- The items of a grid: "id xcount value".
local function gridText(grid)
  local list = {}
  for _, cell in ipairs(grid.cells) do
    if cell:IsVisible() then list[#list + 1] = cell.item.id .. " x" .. cell.item.count .. " " .. plain(cell.value.text) end
  end
  return table.concat(list, ", ")
end
local function itemsShown() return gridText(detail().grid) end
local function header(by) return parts("sessions").headers[by] end
local function tiles()
  local list = {}
  for _, tile in ipairs(parts("sessions").tiles.list) do
    if tile:IsVisible() then list[#list + 1] = (tile.chosen and "*" or "") .. plain(tile.name.text .. " " .. tile.sub.text) end
  end
  return table.concat(list, ", ")
end

-- Four saved Sessions: S1 Felwood (Omny, the first, 32:00), the empty one
-- (Omny, Tanaris), the long one (Omny, Tanaris, started at the same second
-- as the empty one, saved after it) and Hunty's (Tanaris, started between).
_G.C_Item = { GetItemIconByID = function(id) return "icon:" .. id end }
openPage("sessions")
local sessionRows = tableRows()
check(#sessionRows == 4 and not has(hubTexts(), "No saved Sessions yet") and header("date").label.text == "Date v"
  and textTint(header("date").label) == ACCENT and textTint(header("haul").label) == DIM and header("rate").label.text == "Rate / h",
  "the page lists the four saved Sessions under a header; Date is the active order (accent, v)")
check(farmsOf(sessionRows) == "Tanaris/0:00, Tanaris/0:00, Tanaris/10:00, Felwood/32:00"
  and sessionRows[1].session == GoldDiggerDB.saved[3] and sessionRows[2].session == GoldDiggerDB.saved[2],
  "sorted by date, the latest started on top (of two started in the same second the one saved later)")
check(rowText(sessionRows[4]) == "Felwood | " .. shortDate(1765270800) .. " | 32:00 | 1g 36s | 2g 55s"
  and rowText(sessionRows[3]) == "Tanaris | " .. shortDate(huntyStart) .. " | 10:00 | 70c | 4s",
  "a row: the Farm, date (no year in this year), time, Haul, Rate")
check(sessionRows[1].chosen and sessionRows[1].stripe:IsShown() and not sessionRows[2].chosen and detail().session == GoldDiggerDB.saved[3]
  and hubButton("Delete") and not hubButton("Pause"), "the first one is chosen and shown at the right, with what can be done with it")
check(tiles() == "*All farms 4 Sessions, Tanaris 53g 58s / h, Felwood 2g 55s / h", "the Farms as tiles with their usual Rate, the best first")

-- The headers sort; a second click turns the order round; the order is kept.
header("haul"):Click()
sessionRows = tableRows()
check(farmsOf(sessionRows) == "Tanaris/0:00, Felwood/32:00, Tanaris/10:00, Tanaris/0:00" and sessionRows[1].session == GoldDiggerDB.saved[3]
  and header("haul").label.text == "Haul v" and header("date").label.text == "Date" and textTint(header("haul").label) == ACCENT,
  "a click on Haul sorts by it, the biggest first")
header("haul"):Click()
check(farmsOf(tableRows()) == "Tanaris/0:00, Tanaris/10:00, Felwood/32:00, Tanaris/0:00" and header("haul").label.text == "Haul ^",
  "a second click turns the order round (^)")
header("farm"):Click()
check(farmsOf(tableRows()):find("^Felwood/32:00, Tanaris") and header("farm").label.text == "Farm ^", "a click on Farm sorts by its name from A on")
header("rate"):Click()
reload()
gd("sessions")
hub = OmnyForeverHub
check(GoldDiggerDB.sort.by == "rate" and GoldDiggerDB.sort.reversed == false and header("rate").label.text == "Rate / h v"
  and farmsOf(tableRows()) == "Felwood/32:00, Tanaris/10:00, Tanaris/0:00, Tanaris/0:00",
  "the order is kept in GoldDiggerDB.sort and is the same after a /reload; /gd sessions opens the page")
header("date"):Click()

-- The chosen Session: what it is made of, its items, Places and Sources.
sessionRows = tableRows()
sessionRows[4]:Click()
local split = detail().split
check(detail().name.text == "Felwood" and detail().sub.text == shortDate(1765270800) .. ", 32:00, Omny Bonk" and plain(detail().haul.text) == "1g 36s"
  and plain(detail().rate.text) == "2g 55s / h" and split.widths.money == 229 and split.widths.vendor == 74 and split.widths.auction == 0,
  "a click shows a Session at the right: Farm, date, time, character, Haul, Rate and the split bar")
check(itemsShown() == "14047 x6 24s, 8846 x2 5s, 13463 x1 3s, 12365 x1 1s, 7074 x1 7c, 11078 x1 0c",
  "its items as icons with count and value, the most valuable first")
local cell = detail().grid.cells[1]
local tooltipLink
GameTooltip.SetHyperlink = function(_, link) tooltipLink = link; tooltip = { lines = {} } end
check(cell.slot.icon.texture == "icon:14047", "with the item's icon")
cell.slot.scripts.OnEnter(cell.slot)
check(tooltipLink == itemLink(14047) and tooltip.lines[1] == "24s (6 at 4s), vendor price", "the mouse over one shows the item's tooltip and how it is valued")
detail().views.places:Click()
check(table.concat(detailLines(), ", ") == "Felwood | 31:00 | 1g 35s, On the way, 1 place | 1:00 | 47c" and itemsShown() == "",
  "Places: time and Haul per Place; the short ones are On the way")
detail().views.loot:Click()
check(table.concat(detailLines(), ", ") == "Other loot |  | 1g 35s, Group money |  | 50c", "Loot from: per Source its Haul, the most valuable first")
detail().views.items:Click()
sessionRows[3]:Click()
check(itemsShown() == "20520 x1 ?" and plain(detail().haul.text) == "70c", "an item the client did not know is shown with a ?")
itemLoaded(20520, { name = "Dunkle Rune", quality = 1, sellPrice = 50 })
check(itemsShown() == "20520 x1 50c" and rowText(tableRows()[3]):find("| 1s |", 1, true) ~= nil, "and valued in the saved Session once the client knows it")
sessionRows[1]:Click()
check(itemsShown() == "12803 x2 8g, 14047 x3 50s, 16802 x1 25s, 8170 x2 10s, 14047 x1 4s, 13463 x1 3s, 7074 x1 30c, 7074 x1 7c, 11078 x1 0c",
  "the same item at both price sources is there twice")

-- The items by rarity: the button beside the views switches, for every Session, and it is kept.
do
  local links = {}
  for _, e in ipairs(GoldDiggerDB.saved[3].items) do
    links[e] = e.link
    e.link = e.link:gsub("^|cffffffff", ({ [16802] = "|cnIQ4:", [8170] = "|cnIQ2:", [7074] = "|cnIQ0:" })[e.id] or "|cnIQ1:")
  end
  local order = detail().order
  check(order:IsVisible() and order.label.text == "By value", "the Items view says how it is sorted: by value")
  order:Click()
  check(order.label.text == "By rarity" and itemsShown() == "16802 x1 25s, 8170 x2 10s, 12803 x2 8g, 14047 x3 50s, 14047 x1 4s, 13463 x1 3s, 11078 x1 0c, 7074 x1 30c, 7074 x1 7c",
    "a click sorts by rarity, the most valuable first within one")
  detail().views.places:Click()
  check(not detail().order:IsVisible(), "Places has no such button")
  reload()
  gd("sessions")
  hub = OmnyForeverHub
  check(GoldDiggerDB.itemSort == "rarity" and detail().order.label.text == "By rarity" and itemsShown():find("^16802") ~= nil,
    "the order is kept after a /reload")
  detail().order:Click()
  check(GoldDiggerDB.itemSort == "value" and itemsShown():find("^12803") ~= nil, "a second click is back to value")
  for e, link in pairs(links) do e.link = link end
end

-- A tile shows one Farm alone.
parts("sessions").tiles.list[3]:Click()
check(tiles():find("*Felwood", 1, true) ~= nil and farmsOf(tableRows()) == "Felwood/32:00" and detail().name.text == "Felwood", "a click on a Farm shows its Sessions alone")
parts("sessions").tiles.list[1]:Click()
check(#tableRows() == 4, "All farms shows all again")

-- Change farm: a place, a name of one's own, alone or in a group; and back.
do
  local hunty = GoldDiggerDB.saved[4]
  tableRows()[3]:Click()
  hubButton("Change farm"):Click()
  local picker = theTab().farmPicker
  check(picker:IsVisible() and has(hubTexts(), "What did you farm?") and picker.places[1].label.text == "Tanaris" and picker.places[1].chosen
    and picker.places[2].label.text == "Felwood" and picker.alone.chosen and not picker.back:IsVisible(),
    "Change farm offers what it is read as and the other Farms")
  picker.places[2]:Click()
  picker.grouped:Click()
  picker.cancel:Click()
  check(not picker:IsVisible() and hunty.farm == nil, "Cancel changes nothing")
  hubButton("Change farm"):Click()
  picker.places[2]:Click()
  picker.grouped:Click()
  picker.done:Click()
  check(hunty.farm.name == "Felwood" and hunty.farm.group == true and rowText(tableRows()[3]):find("^Felwood  group | ")
    and tiles():find("Felwood 7s / h  group", 1, true) ~= nil, "Done keeps it: the row, the tiles and the Session follow")
  hubButton("Change farm"):Click()
  picker.own:SetText("My spot")
  picker.own.GetText = function(self) return self.text end
  picker.own.scripts.OnTextChanged(picker.own)
  picker.own:SetText("")
  picker.own.scripts.OnTextChanged(picker.own, true)
  check(picker.places[1].chosen, "erased again it is what it was read as")
  picker.own:SetText("My spot")
  picker.own.scripts.OnTextChanged(picker.own, true)
  picker.alone:Click()
  picker.done:Click()
  check(hunty.farm.name == "My spot" and hunty.farm.group == false and rowText(tableRows()[3]):find("^My spot | "), "a name of one's own")
  hubButton("Change farm"):Click()
  check(picker.back:IsVisible(), "what the player chose can be taken back")
  picker.back:Click()
  check(hunty.farm == nil and rowText(tableRows()[3]):find("^Tanaris | "), "As recorded reads it from the loot again")
end

-- More than fit: the wheel scrolls the table; a larger page has more rows.
do
  local real = GoldDiggerDB.saved
  local measure = gdNs.SessionsView.Measure()
  for i = 1, 30 do
    table.insert(real, 1, { state = "stopped", character = "Omny Bonk", zone = "Zone " .. i, startedAt = 1000 * i, stoppedAt = 1000 * i + 600, banked = 600,
      money = i * 100, items = {} })
  end
  gdNs.App.FixFarm(real[1]) -- the saved ones changed behind its back: read anew
  header("haul"):Click()
  check(measure.listW == 478 and measure.detailW == 304 and #tableRows() == measure.rows, "as many rows as fit")
  local list = parts("sessions").list
  list.scripts.OnMouseWheel(list, -1)
  check(gdNs.SessionsView.Measure().offset == 2, "the mouse wheel scrolls the table")
  tableRows()[1].scripts.OnMouseWheel(tableRows()[1], -1)
  for _ = 1, 30 do list.scripts.OnMouseWheel(list, -1) end
  check(gdNs.SessionsView.Measure().offset == 34 - measure.rows and tableRows()[#tableRows()].session.zone == "Tanaris", "over a row too, to its last row and no further")
  drag(parts("sessions").bar, "top")
  check(gdNs.SessionsView.Measure().offset == 0, "the bar dragged up shows the first row")
  drag(parts("sessions").bar, "bottom")
  check(gdNs.SessionsView.Measure().offset == 34 - measure.rows, "and dragged down the last one")
  check(tiles():find("+%d+ more$"), "more Farms than fit: the last tile says how many")
  for _, tile in ipairs(parts("sessions").tiles.list) do if tile:IsVisible() and tile.page then tile:Click() break end end
  check(tiles():find("*All farms", 1, true) == 1 and not tiles():find("Felwood", 1, true), "and turns to the next ones")
  theTab().OmnyResize(1200, 700)
  local wide = gdNs.SessionsView.Measure()
  check(wide.rows > measure.rows and wide.listW == 478 + 217 and wide.detailW == 304 + 145 and tableRows()[1].sizeW == wide.listW,
    "1200 x 700: more rows, the table takes three fifths of the width, the loot the rest")
  theTab().OmnyResize(838, 489)
  for _ = 1, 30 do table.remove(real, 1) end
  gdNs.App.FixFarm(real[1])
  header("date"):Click()
  check(#tableRows() == 4 and tiles() == "*All farms 4 Sessions, Tanaris 53g 61s / h, Felwood 2g 55s / h", "back to the four")
end

-- Dragging the Hub's corner: each step draws the page shown from what was read
-- before, without reading or writing anything again; once the size stands it is read anew.
do
  local reads, drawn = 0, {}
  local App, kept = gdNs.App, {}
  for _, name in ipairs({ "Days", "LiveReading", "Sorted", "NewestFirst", "Hoard" }) do
    kept[name] = App[name]
    App[name] = function(...) reads = reads + 1 return kept[name](...) end
  end
  local views = { dashboard = "Dashboard", sessions = "SessionsView", stock = "StockView", settings = "SettingsView" }
  local layouts = {}
  for key, view in pairs(views) do
    layouts[key] = gdNs[view].Layout
    gdNs[view].Layout = function(...) drawn[key] = (drawn[key] or 0) + 1 return layouts[key](...) end
  end
  for _, key in ipairs({ "dashboard", "sessions", "stock", "settings" }) do
    openPage(key)
    reads, drawn = 0, {}
    for i = 1, 5 do theTab().OmnyResize(838 + i * 60, 489 + i * 40) end
    local others = 0
    for k in pairs(drawn) do if k ~= key then others = others + 1 end end
    check(reads == 0 and drawn[key] == 5 and others == 0, key .. ": a new size reads nothing and lays out this page alone")
    local onUpdate = theTab().scripts.OnUpdate
    onUpdate(theTab(), 0.1)
    check(reads == 0, "... nor does it while the corner may still move")
    onUpdate(theTab(), 0.15)
    check(key == "settings" or key == "stock" or reads > 0, "... and is read again once the size stands")
    theTab().OmnyResize(838, 489)
    onUpdate(theTab(), 1)
  end
  for name, fn in pairs(kept) do App[name] = fn end
  for key, view in pairs(views) do gdNs[view].Layout = layouts[key] end
  openPage("sessions")
end

-- The Dashboard's last Sessions open the page on the one clicked.
openPage("dashboard")
local lastRows = parts("dashboard").last.rows
check(#lastRows == 4 and lastRows[1].session == GoldDiggerDB.saved[4], "the Dashboard lists the last Sessions, the one stopped last on top")
lastRows[1].scripts.OnEnter(lastRows[1])
check(tooltip.title == "Tanaris" and table.concat(tooltip.lines, " | ") == "Hunty Bonk | Started " .. dateOf(huntyStart)
  .. " | Time 10:00 | Haul 1s 20c | Rate 7s 20c / h", "the mouse over one names character, start, time, Haul and Rate")
lastRows[4]:Click()
check(theTab().pages.sessions:IsShown() and detail().session == GoldDiggerDB.saved[1], "a click opens it on the page Sessions")

-- What is stopped while it is shown stays shown, whatever the order; "All" on the Dashboard shows every Farm.
do
  header("haul"):Click()
  gd("start")
  parts("sessions").live:Click()
  loot("Ihr erhaltet Beute: 5 Kupfer")
  hubButton("Stop"):Click()
  local newest = GoldDiggerDB.saved[#GoldDiggerDB.saved]
  check(#GoldDiggerDB.saved == 5 and detail().session == newest and not tableRows()[1].chosen, "the Session just stopped stays the one shown")
  gdNs.App.Delete(newest)
  header("date"):Click()
  parts("sessions").tiles.list[3]:Click()
  openPage("dashboard")
  parts("dashboard").last.all:Click()
  check(#tableRows() == 4 and tiles():find("*All farms", 1, true) == 1, "All on the Dashboard opens every saved Session, not the Farm chosen last")
end

-- Delete: asks first.
do
  local confirm = theTab().confirm
  check(not confirm:IsVisible(), "no question before a delete is asked for")
  tableRows()[2]:Click()
  hubButton("Delete"):Click()
  check(confirm:IsVisible() and has(hubTexts(), "Delete this saved Session?") and #GoldDiggerDB.saved == 4
    and plain(confirm.note.text):find("Tanaris: Omny Bonk, .-, Time 0:00, Haul 0c") ~= nil, "Delete asks before it deletes, naming the Session")
  confirm.cancel:Click()
  check(not confirm:IsVisible() and #GoldDiggerDB.saved == 4 and #tableRows() == 4, "Cancel deletes nothing")
  hubButton("Delete"):Click()
  confirm.ok:Click()
  check(not confirm:IsVisible() and #GoldDiggerDB.saved == 3 and #tableRows() == 3
    and GoldDiggerDB.saved[1].zone == "Felwood" and #GoldDiggerDB.saved[2].items == 9 and GoldDiggerDB.saved[3].character == "Hunty Bonk",
    "Delete deletes that Session and no other")
  check(detail().session == GoldDiggerDB.saved[2] and tableRows()[1].chosen, "and the first one is shown")
  hubButton("Delete"):Click()
  confirm.ok:Click()
end
reload()
gd("sessions")
hub = OmnyForeverHub
check(#GoldDiggerDB.saved == 2 and farmsOf(tableRows()) == "Tanaris/10:00, Felwood/32:00", "after a /reload the page lists what is left")
_G.C_Item = nil

-- Places, Away and the Sources of the loot: a client that has the map,
-- the subzone, the AFK flag and the loot window's sources.
local subzone, afk = "Irontree Woods", false
_G.C_Map = { GetBestMapForUnit = function() return 1448 end }
_G.GetSubZoneText = function() return subzone end
_G.UnitIsAFK = function() return afk end
_G.IsInGroup = function() return false end
local SATYR = "Creature-0-3110-1-1234-7105-0000ABCDEF"
local lootSlots = {}
_G.GetNumLootItems = function() return #lootSlots end
_G.GetLootSlotType = function(i) return lootSlots[i].money and 2 or 1 end
_G.GetLootSlotLink = function(i) return lootSlots[i].id and itemLink(lootSlots[i].id, "x") end
_G.GetLootSourceInfo = function(i) return lootSlots[i].guid, lootSlots[i].q end
_G.IsFishingLoot = function() return false end
_G.UnitGUID = function(unit) return unit == "target" and SATYR or nil end
_G.UnitName = function(unit) if unit == "target" then return "Jadefire Satyr" end return characterName end
-- A loot window on `slots` opens (both open events, as Forever fires them) and closes.
local function lootWindow(slots)
  lootSlots = slots
  fireEvent("LOOT_READY", false)
  fireEvent("LOOT_OPENED", false)
  fireEvent("LOOT_READY", false)
  fireEvent("LOOT_CLOSED")
  lootSlots = {}
end
for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_FLAGS_CHANGED", "LOOT_READY",
  "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UNIT_SPELLCAST_SUCCEEDED" }) do
  KNOWN_EVENTS[event] = true
end
gd("stop")
reload()
gd("start")
s = current()
check(s and s.place and s.place.mapID == 1448 and s.place.subzone == "Irontree Woods",
  "a Session starts at the Place the client says: map ID, zone and subzone")
wallClock = wallClock + 60
lootWindow({ { id = 14047, guid = SATYR, q = 2 }, { money = true, guid = SATYR, q = 172 } })
lootItem(14047, 2)
loot("Ihr erhaltet Beute: 1 Silber, 72 Kupfer")
lootWindow({ { id = 8170, guid = SATYR, q = 1 } }) -- skinned: the same corpse again
lootItem(8170, 1, "Unbekannt")
local mob, gather = s.sources[1], s.sources[2]
check(#s.sources == 2 and mob.kind == "mob" and mob.id == 7105 and mob.name == "Jadefire Satyr" and mob.looted == 1
  and mob.money == 172 and mob.items[14047] == 2 and mob.subzone == "Irontree Woods" and mob.group == false
  and gather.kind == "gather" and gather.id == 7105 and gather.items[8170] == 1,
  "loot is credited to its Source: the corpse once, its items and money; the same corpse again is gathered")
check(type(GoldDiggerDB.names) == "table" and GoldDiggerDB.names[7105] == "Jadefire Satyr",
  "the name book (per account) learns the name of an NPC looted while targeted")
lootItem(14047, 1)
check(s.sources[3] and s.sources[3].kind == "other" and s.sources[3].items[14047] == 1,
  "loot no loot window explains comes from \"other\"")
-- A client that reports cleared slots: a corpse opened again with loot left in it.
local SATYR2 = "Creature-0-3110-1-1234-7105-0000ABCDF0"
local function lootWindowCleared(slots, cleared)
  lootSlots = slots
  fireEvent("LOOT_OPENED", false)
  for _, i in ipairs(cleared) do fireEvent("LOOT_SLOT_CLEARED", i) end
  fireEvent("LOOT_CLOSED")
  lootSlots = {}
end
lootWindowCleared({ { id = 14047, guid = SATYR2, q = 1 }, { id = 8170, guid = SATYR2, q = 1 } }, { 1 })
lootItem(14047, 1)
lootWindowCleared({ { id = 8170, guid = SATYR2, q = 1 } }, { 1 }) -- opened again: the leather left in it
lootItem(8170, 1, "Unbekannt")
check(#s.sources == 3 and mob.looted == 2 and mob.items[14047] == 3 and mob.items[8170] == 1 and gather.items[8170] == 1,
  "a corpse opened again with loot left in it is the same mob, counted once, not gathered")
-- Disenchanting one of the looted items (0.15.2): its window comes from the
-- item's GUID; the mats are counted and the item leaves the Haul.
local DE = "Item-3110-0-40000000DE01"
_G.C_Item = { GetItemIDByGUID = function(guid) return guid == DE and 14047 or nil end }
local function heldCount(id) local n = 0 for _, e in ipairs(s.items) do if e.id == id then n = n + e.count end end return n end
local before = heldCount(14047)
local function haul() local n = s.money for _, e in ipairs(s.items) do n = n + (e.value or 0) end return n end
local haulBefore = haul()
fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 13262) -- Disenchant
lootWindow({ { id = 10940, guid = DE, q = 2 } })
lootItem(10940, 2, "Seltsamer Staub")
local function usedEntry() for _, e in ipairs(s.items) do if e.source == "disenchanted" then return e end end end
local de = usedEntry()
check(de and de.id == 14047 and de.count == 1 and de.value == 0 and de.was == 400 and heldCount(14047) == before
  and heldCount(10940) == 2 and haul() == haulBefore - 400 + (s.items[#s.items].value or 0) -- the dust, looted last
  and mob.items[14047] == 3 and s.sources[3].items[14047] == nil,
  "a disenchanted item stays among the items marked disenchanted, worth 0; its mats are counted")
check(has(gd("debug"), "last item used up = item 14047 (from GUID), disenchanted, left the Haul = 1"), "/gd debug shows the item used up")
-- Loot InstaYoink's Boss mail leaves in a boss (0.25.0): the game mails it,
-- so it counts when the loot window closes.
do
  local LEFT1, LEFT2 = "Creature-0-3110-1-1234-8127-0000ABCE01", "Creature-0-3110-1-1234-8127-0000ABCE02"
  local function boss() for _, e in ipairs(s.sources) do if e.kind == "mob" and e.id == 8127 then return e end end end
  local function bossItems(id) local b = boss() return b and b.items[id] or 0 end
  local left = {}
  _G.OmnyForever_InstaYoink = { LeftBehind = function() return left end }
  local held, credited = heldCount(14047), mob.items[14047]
  local function mailRow() return GoldDiggerSessionWindow.mail end
  for _, reason in ipairs({ "never", "bop", "master", "full" }) do
    left = { { slot = 2, id = 14047, reason = reason } }
    lootWindowCleared({ { id = 8170, guid = LEFT1, q = 1 }, { id = 14047, guid = LEFT1, q = 1 } }, { 1 })
  end
  lootItem(8170, 1, "Unbekannt")
  check(heldCount(14047) == held and bossItems(14047) == 0 and not mailRow():IsShown(),
    "what InstaYoink left for another reason than the mail is not counted")
  left = { { slot = 2, id = 14047, reason = "mail" } }
  lootWindowCleared({ { id = 8170, guid = LEFT2, q = 1 }, { id = 14047, guid = LEFT2, q = 1 } }, { 1 })
  lootItem(8170, 1, "Unbekannt")
  check(heldCount(14047) == held + 1 and bossItems(14047) == 1 and boss().looted == 2 and bossItems(8170) == 2
    and mob.items[14047] == credited,
    "an item left for the mail counts when the window closes, credited to the boss")
  check(s.mailed[14047] == 1 and gdNs.App.MailValue() > 0 and mailRow():IsShown(),
    "the Session window has a row with what of the Haul was left for the mail")
  check(has(gd("debug"), "loot left for the mail: InstaYoink = says what it leaves, last window = 1 left by InstaYoink, 1 counted"),
    "/gd debug shows what was counted")
  lootWindowCleared({ { id = 14047, guid = LEFT2, q = 1 } }, {}) -- the corpse opened again and closed
  left = { { slot = 1, id = 14047, reason = "mail" } }
  lootWindowCleared({ { id = 14047, guid = LEFT2, q = 1 } }, {})
  check(heldCount(14047) == held + 1 and s.mailed[14047] == 1, "the same corpse opened again does not count it twice")
  check(GoldDiggerDB.leftForMail[LEFT2][14047] == true, "the corpse is kept over a /reload")
  left = {}
  lootWindowCleared({ { id = 14047, guid = LEFT2, q = 1 } }, { 1 }) -- taken by hand after all
  lootItem(14047, 1)
  check(heldCount(14047) == held + 1 and bossItems(14047) == 1 and s.sources[3].items[14047] == nil,
    "taken by hand later, it is not counted again")
  check(s.mailed[14047] == nil and gdNs.App.MailValue() == nil and not mailRow():IsShown(), "and is no longer among what was left for the mail")
  _G.OmnyForever_InstaYoink = nil
end
-- Closed with loot left in it (full bags) and opened again: the same item,
-- Used up once; after it was emptied the next one of the stack counts.
do
  local BAG = "Item-3110-0-40000000DE02"
  _G.C_Item.GetItemIDByGUID = function(guid) return guid == BAG and 8170 or nil end
  lootItem(8170, 3, "Unbekannt")
  local function opened() local n = 0 for _, e in ipairs(s.items) do if e.id == 8170 and e.source == "opened" then n = n + e.count end end return n end
  fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 1)
  lootWindowCleared({ { id = 10940, guid = BAG, q = 1 }, { id = 10940, guid = BAG, q = 1 } }, { 1 })
  local first = opened()
  lootWindowCleared({ { id = 10940, guid = BAG, q = 1 } }, { 1 })
  local again = opened()
  lootWindowCleared({ { id = 10940, guid = BAG, q = 1 } }, { 1 })
  check(first == 1 and again == 1 and opened() == 2, "a container opened again for loot left in it is Used up once, the next one again")
end
_G.C_Item = nil
subzone = "Jadefire Glen"
fireEvent("ZONE_CHANGED")
wallClock = wallClock + 30
fireEvent("PLAYER_STOPPED_MOVING")
afk = true
fireEvent("PLAYER_FLAGS_CHANGED", "player")
local w = GoldDiggerSessionWindow
local awayState = w.normal:IsShown() and w.strip or w.compact.state
local awayText = w.normal:IsShown() and w.strip.word.text or w.compact.state.text
check(awayState:IsShown() and awayText:find("^AWAY") ~= nil,
  "while the character is Away the window says AWAY (the strip, or the compact bar's state)")
check(hubStatus() == "Session away", "... and so does the Hub's status")
wallClock = wallClock + 100
afk = false
fireEvent("PLAYER_FLAGS_CHANGED", "player")
check(hubStatus() == "Session running", "back from Away the Hub's status says running again")
check(not awayState:IsShown(), "back from Away it goes")
wallClock = wallClock + 10
check(has(gd("debug"), "Places = 2, Away 1:40, Sources = 5") and has(chat, "last loot window = 1 slots, 1 Sources"),
  "/gd debug shows the Place, the Places, the Away time and the Sources")
-- In an instance: the client hides the loot's origin and gives only the continent's map.
_G.C_Map.GetMapInfo = function(id) return { mapType = id == 1414 and 2 or 3 } end
lootWindow({ { id = 14047, guid = SECRET, q = 1 }, { money = true, guid = SECRET, q = 50 } })
lootItem(14047, 1)
loot("Euer Anteil an der Beute: 50 Kupfer")
loot("Euer Anteil an der Beute: 30 Kupfer") -- someone else looted it: no window of the player's own
local function sourceOf(kind) for _, e in ipairs(s.sources) do if e.kind == kind then return e end end end
check(sourceOf("hidden") and sourceOf("hidden").looted == 1 and sourceOf("hidden").items[14047] == 1
  and sourceOf("hidden").money == 50 and sourceOf("share") and sourceOf("share").money == 30,
  "loot from a hidden origin counts as \"hidden\", a share of money looted by someone else as \"share\"")
-- In an instance the target's GUID is secret: a dead target may be another
-- corpse, so it names nothing (the client is asked outside).
do
  local UKORZ = "Creature-0-3110-209-1234-7267-0000ABCDE2"
  _G.UnitGUID = function(unit) return unit == "target" and SECRET or nil end
  _G.UnitIsDead = function(unit) return unit == "target" end
  _G.UnitName = function(unit) if unit == "target" then return "Sandfury Shadowhunter" end return characterName end
  lootWindow({ { id = 14047, guid = UKORZ, q = 1 } })
  lootItem(14047, 1)
  check(GoldDiggerDB.names[7267] == nil and s.sources[#s.sources].id == 7267 and s.sources[#s.sources].name == nil,
    "a dead target whose GUID is hidden does not name the corpse of the loot window")
  lootWindow({ { id = 8170, guid = "Creature-0-3110-209-1234-7286-0000ABCDE3", q = 1 } })
  lootItem(8170, 1, "Unbekannt")
  _G.UnitIsDead = nil
  _G.UnitGUID = function(unit) return unit == "target" and SATYR or nil end
  _G.UnitName = function(unit) if unit == "target" then return "Jadefire Satyr" end return characterName end
end
-- A roll: an item the group rolled on (START_LOOT_ROLL) or the player won
-- ("You won: ..."), then received without a window of the player's own.
KNOWN_EVENTS.START_LOOT_ROLL = true
reload()
s = current()
_G.GetLootRollItemLink = function(rollID) return rollID == 42 and itemLink(7717, "Ravager") or nil end
fireEvent("START_LOOT_ROLL", 42, 60000)
_G.LOOT_ROLL_YOU_WON = "Ihr habt gewonnen: %s"
lootItem(7717, 1, "Ravager")
fireEvent("CHAT_MSG_LOOT", "Ihr habt gewonnen: " .. itemLink(4500, "Traveler's Backpack"))
lootItem(4500, 1, "Traveler's Backpack")
lootItem(14047, 1)
local function sourcesOf(kind) local n, items = 0, {} for _, e in ipairs(s.sources) do if e.kind == kind then n = n + 1; for id, c in pairs(e.items or {}) do items[id] = (items[id] or 0) + c end end end return n, items end
local _, rolled = sourcesOf("roll")
local _, others = sourcesOf("other")
check(rolled[7717] == 1 and rolled[4500] == 1 and not rolled[14047] and others[14047],
  "an item rolled on (START_LOOT_ROLL) or won (\"You won\") and received without a window counts as \"roll\"")
check(has(gd("debug"), "rolls waiting = 0"), "/gd debug shows the rolls waiting for their item")
_G.GetLootRollItemLink, _G.LOOT_ROLL_YOU_WON = nil, nil
_G.C_Map.GetBestMapForUnit = function() return 1414 end
fireEvent("ZONE_CHANGED")
check(s.place.mapID == 1448 and s.place.subzone == "Jadefire Glen",
  "a continent map is no map of the Place: the same zone and subzone stay the same Place")
_G.C_Map.GetBestMapForUnit = function() return 1448 end
gd("stop")
s = GoldDiggerDB.saved[#GoldDiggerDB.saved]
check(#s.places == 2 and s.places[1].subzone == "Irontree Woods" and s.places[1].seconds == 60
  and s.places[2].subzone == "Jadefire Glen" and s.places[2].seconds == 40 and s.away == 100 and s.banked == 100,
  "the saved Session keeps its running time per Place and its Away time, left out of the running time")
-- With QuestieDB (its public API, contract 6) an NPC the book has no name for is named by it.
local questieAsks = {}
_G.GetLibQuestieDB = function(contract, addon)
  questieAsks[#questieAsks + 1] = tostring(contract) .. " " .. tostring(addon)
  if contract ~= 6 then return nil, "contract mismatch" end
  return { Npc = { Get = function(id, key)
    if key ~= "name" then error("only the name is asked") end
    if id == 7286 then return "Zul'Farrak Zombie" end
    if id == 7105 then return "Questie Satyr" end
  end } }
end
reload()
gd("")
hub = OmnyForeverHub
s = GoldDiggerDB.saved[#GoldDiggerDB.saved]
gdNs.SessionsView.Open(s)
detail().views.loot:Click()
local lootTexts = {}
for _, line in ipairs(detailLines()) do lootTexts[#lootTexts + 1] = line end
check(has(lootTexts, "Zul'Farrak Zombie") and has(lootTexts, "Jadefire Satyr") and not has(lootTexts, "Questie Satyr")
  and questieAsks[1] == "6 OmnyForever_GoldDigger",
  "with QuestieDB an NPC without a name in the Session or the book is named by QuestieDB; a known name stays")
check(has(gd("debug"), "QuestieDB = NPC names"), "/gd debug says whether QuestieDB names NPCs")
_G.GetLibQuestieDB = function() error("broken") end
check(has(gd("debug"), "QuestieDB = not there"), "a QuestieDB that errors names nothing, without an error")
_G.GetLibQuestieDB = nil

-- The client asked for names by NPC ID (its tooltip of a creature link), as
-- tried in game: nothing at first, the name later, everything hidden in an
-- instance.
do
  local instance, combat, asks, slow, broken = "none", false, {}, {}, false
  local CLIENT = { [7286] = "Zul'Farrak Zombie", [417] = "Felhunter", [9097] = "Scarshield Legionnaire" }
  _G.GetInstanceInfo = function() return "Somewhere", instance end
  _G.InCombatLockdown = function() return combat end
  _G.GetLocale = function() return "deDE" end
  _G.C_TooltipInfo = { GetHyperlink = function(link)
    local id = tonumber(link:match("^unit:Creature%-0%-0%-0%-0%-(%d+)%-0000000000$"))
    asks[#asks + 1] = id
    if broken then error("broken") end
    if instance ~= "none" then return { lines = { { leftText = SECRET } } } end
    if not slow[id] then slow[id] = true return nil end
    return CLIENT[id] and { lines = { { leftText = CLIENT[id] } } } or nil
  end }
  local function pass(seconds)
    for _ = 1, seconds * 2 do wallClock = wallClock + 0.5; tick(0.5) end
  end
  GoldDiggerDB.names, GoldDiggerDB.namesLocale = { [417] = "Fluffy", [7105] = "Jadefire Satyr" }, nil -- a book of 0.22.0, with a pet's name
  instance = "party"
  reload()
  pass(10)
  check(#asks == 0 and GoldDiggerDB.names[417] == "Fluffy", "inside an instance the client is not asked for names")
  instance, combat = "none", true
  pass(10)
  check(#asks == 0, "nor in combat")
  combat = false
  pass(1)
  check(#asks == 2, "outside it is asked for one NPC every half second")
  pass(60)
  check(GoldDiggerDB.names[7286] == "Zul'Farrak Zombie" and GoldDiggerDB.names[417] == "Felhunter",
    "a looted NPC without a name gets the client's, an old book's pet name is put right")
  check(GoldDiggerDB.names[7105] == "Jadefire Satyr" and GoldDiggerDB.namesLocale == "deDE" and GoldDiggerDB.namesStale[7105],
    "a name the client does not answer for stays, to be asked for at the next login")
  local n = #asks
  pass(60)
  check(#asks == n, "an NPC without an answer is given up until then")
  check(has(gd("debug"), "Name Book = 3 names (deDE), waiting = 0"), "/gd debug shows the Name Book")

  -- A loot window: asked for at once, the open page shows the name when it comes.
  local saved = GoldDiggerDB.saved
  gd("start")
  _G.UnitGUID = nil
  lootWindow({ { id = 14047, guid = "Creature-0-3110-1-1234-9097-0000ABCDF7", q = 1 } })
  lootItem(14047, 1)
  gd("stop")
  gd("")
  hub = OmnyForeverHub
  gdNs.SessionsView.Open(saved[#saved])
  detail().views.loot:Click()
  local function lootShown() local t = {} for _, line in ipairs(detailLines()) do t[#t + 1] = line end return t end
  check(has(lootShown(), "Unknown mob 9097"), "until the client answers it is an unknown mob with its ID")
  pass(20)
  check(GoldDiggerDB.names[9097] == "Scarshield Legionnaire" and has(lootShown(), "Scarshield Legionnaire")
    and not has(lootShown(), "Unknown mob 9097"), "the open page shows the name once it came")

  _G.GetLocale = function() return "enUS" end
  GoldDiggerDB.names = {}

  -- A unit a player controls teaches the book nothing.
  KNOWN_EVENTS.PLAYER_TARGET_CHANGED = true
  reload()
  local controlled = true
  _G.UnitGUID = function() return "Pet-0-3110-1-1234-9999901-0000ABCDF8" end
  _G.UnitName = function(unit) if unit == "target" then return "Rex" end return characterName end
  _G.UnitPlayerControlled = function() return controlled end
  fireEvent("PLAYER_TARGET_CHANGED")
  check(GoldDiggerDB.names[9999901] == nil, "a player's pet is not learned")
  controlled = SECRET
  fireEvent("PLAYER_TARGET_CHANGED")
  check(GoldDiggerDB.names[9999901] == nil, "nor a unit whose controller is hidden")
  controlled = false
  fireEvent("PLAYER_TARGET_CHANGED")
  check(GoldDiggerDB.names[9999901] == "Rex", "an NPC of its own is")

  -- A client that errors, and one without the function.
  instance, broken = "none", true
  GoldDiggerDB.names, GoldDiggerDB.namesLocale = { [9999901] = "Rex" }, nil
  reload()
  pass(60)
  _G.C_TooltipInfo = nil
  reload()
  pass(60)
  check(GoldDiggerDB.names[9999901] == "Rex", "a client that errors or cannot be asked changes nothing")
  _G.GetInstanceInfo, _G.InCombatLockdown, _G.GetLocale, _G.UnitPlayerControlled = nil, nil, nil, nil
  _G.UnitGUID = function(unit) return unit == "target" and SATYR or nil end
  _G.UnitName = function(unit) if unit == "target" then return "Jadefire Satyr" end return characterName end
  reload()
  gd("")
  hub = OmnyForeverHub
end
_G.UnitIsAFK = nil

-- Auto-start (off unless turned on): the first loot starts a Session, which
-- stops after the idle minutes without loot, its time ending at the last loot.
reload()
gd("")
hub = OmnyForeverHub
check(option("loot").on == false and not GoldDiggerDB.auto, "the Settings have the Auto-start switch, off")
gd("auto")
check(GoldDiggerDB.auto == true and has(chat, "Auto-start on: your first loot starts a Session, which stops after 10 min without loot."),
  "/gd auto turns it on")
local lootAt = wallClock
loot("Ihr erhaltet Beute: 5 Silber")
local auto = current()
check(auto and auto.auto == true and auto.state == "running" and auto.money == 500 and has(chat, "Session started automatically"),
  "with Auto-start the first loot starts a Session, and counts")
wallClock = wallClock + 120
loot("Ihr erhaltet Beute: 5 Silber")
wallClock = wallClock + 9 * 60
tick(5)
check(current() == auto and auto.money == 1000, "it keeps running while the idle minutes have not passed")
wallClock = wallClock + 60
tick(5)
local stopped = GoldDiggerDB.saved[#GoldDiggerDB.saved]
check(current() == nil and stopped.auto == true and stopped.money == 1000 and stopped.banked == 120
  and stopped.stoppedAt == lootAt + 120 and has(chat, "Session stopped after 10 min without loot and saved"),
  "after 10 min without loot it stops and is saved, its time ending at the last loot")
gd("start")
wallClock = wallClock + 3600
tick(5)
check(current() and not current().auto, "a Session started by hand does not stop by itself")
gd("stop")
loot("Ihr erhaltet Beute: 5 Silber")
wallClock = wallClock + 60
loot("Ihr erhaltet Beute: 5 Silber")
wallClock = wallClock + 30
relog(3600)
stopped = GoldDiggerDB.saved[#GoldDiggerDB.saved]
check(current() == nil and stopped.auto == true and stopped.banked == 60 and stopped.money == 1000,
  "an Auto-start Session running at a logout is saved at the next login, ending at its last loot")
local mainName = characterName
loot("Ihr erhaltet Beute: 5 Silber")
local left = current()
wallClock = wallClock + 60
loot("Ihr erhaltet Beute: 5 Silber")
relog(60, "Hunty Bonk")
local last = GoldDiggerDB.saved[#GoldDiggerDB.saved]
check(GoldDiggerDB.current[mainName] == nil and last.auto and last.character == left.character
  and last.startedAt == left.startedAt and last.state == "stopped",
  "logging in on another character saves the first one's Auto-start Session too")
relog(60, mainName)
gd("auto 15")
check(GoldDiggerDB.autoIdle == 15 and has(chat, "stops after 15 min without loot"), "/gd auto <minutes> sets the idle minutes")
gd("auto 0")
check(GoldDiggerDB.autoIdle == 15 and has(chat, "Minutes without loot: 1 to 120."), "idle minutes out of range are refused")
check(has(gd("debug"), "Auto-start = on, stops after 15 min without loot"), "/gd debug shows Auto-start")
lootWindow({ { money = true, guid = "Creature-0-3110-1-1234-7106-0000ABCDE1", q = 50 } })
loot("Ihr erhaltet Beute: 50 Kupfer")
local first = current() and current().sources[1]
check(first and first.kind == "mob" and first.id == 7106 and first.looted == 1 and first.money == 50,
  "the loot window that Auto-start began a Session for counts its Source as looted")
gd("stop")
lootWindow({ { money = true, guid = "Item-3110-0-4000000ABCDEF", q = 1333 } })
loot("Ihr erhaltet Beute: 13 Silber, 33 Kupfer")
check(current() == nil, "a pouch opened from the bags (at the mailbox) starts no Session")
loot("Ihr erhaltet Beute: 5 Silber")
check(current() and current().auto, "loot after it does (the pouch's coin no longer waits)")
wallClock = wallClock + 16 * 60
tick(5)
check(current() == nil and GoldDiggerDB.saved[#GoldDiggerDB.saved].money ~= 500
  and has(chat, "dropped: less than 60 s up to its last loot"),
  "an Auto-start Session with less than a minute up to its last loot is dropped, not saved")
gd("auto off")
loot("Ihr erhaltet Beute: 5 Silber")
check(GoldDiggerDB.auto == false and current() == nil and has(chat, "Auto-start off"), "/gd auto off: loot starts nothing")

-- Repricing: Auctionator's last price can be a lone listing far above the
-- market (a Scroll of Spirit III at 39g after days at 1s 34c to 2s 19c);
-- saved Sessions are valued again at today's prices, all of them or one.
-- Auctionator's price history (Auctionator.Database:GetPriceHistory, not its
-- stable API) gives each day's lowest price as minSeen, newest first.
local SPIRIT, UNKNOWN = 4424, 20999
ITEMS[SPIRIT] = { name = "Scroll of Spirit III", quality = 1, sellPrice = 100 }
local AH = { [SPIRIT] = 390000, [14047] = 1500 }
-- Per day, newest first: its lowest price and how many were listed.
local HISTORY = { [tostring(SPIRIT)] = { { 390000, 1 }, { 134, 184 }, { 219, 324 } }, ["14047"] = { { 1500, 40 }, { 1400, 35 } } }
local historyThere = false
_G.Auctionator = {
  API = { v1 = { GetAuctionPriceByItemID = function(_, itemID) return AH[itemID] end } },
  Database = { GetPriceHistory = function(self, dbKey)
    if not historyThere then error("no database yet") end
    if type(dbKey) ~= "string" then error("dbKey must be a string") end
    local days = {}
    for i, d in ipairs(HISTORY[dbKey] or {}) do days[i] = { rawDay = 2537 - i, minSeen = d[1], maxSeen = d[1], available = d[2] } end
    return self == Auctionator.Database and days or {}
  end },
}
-- Without the history the lone listing counts as it is (as up to 0.10.1).
gd("start")
lootItem(SPIRIT, 2)
check(held(current(), SPIRIT).value == 780000 and held(current(), SPIRIT).source == "auction",
  "without Auctionator's price history its last price is used as it is")
gd("stop")
historyThere = true
gd("start")
lootItem(SPIRIT, 2)
check(held(current(), SPIRIT).value == 268 and held(current(), SPIRIT).source == "auction"
  and has(gd("debug"), "auction 1s 34c (Auctionator's last 39g is a lone listing far above the usual price), price source auction"),
  "with it, a lone listing far above the usual price of the last days is valued at the usual price; /gd debug says so")
gd("stop")

-- Two saved Sessions as an older GoldDigger valued them.
leave()
GoldDiggerDB.saved = {
  { state = "stopped", character = "Omny Bonk", zone = "Zul'Farrak", startedAt = wallClock - 7200, stoppedAt = wallClock - 3600,
    banked = 3600, money = 500, items = {
      { id = SPIRIT, link = itemLink(SPIRIT), count = 2, value = 780000, source = "auction" },
      { id = 14047, link = itemLink(14047), count = 3, value = 1200, source = "vendor" } } },
  { state = "stopped", character = "Omny Bonk", zone = "Tanaris", startedAt = wallClock - 3000, stoppedAt = wallClock - 1200,
    banked = 1800, money = 0, items = {
      { id = 14047, link = itemLink(14047), count = 5, value = 7500, source = "auction" },
      { id = UNKNOWN, link = itemLink(UNKNOWN, "Fremdes Ding"), count = 1, value = 300, source = "vendor" } } },
}
enter(false)
gd("")
hub = OmnyForeverHub
local zulFarrak, tanaris = GoldDiggerDB.saved[1], GoldDiggerDB.saved[2]
openPage("settings")
local confirm = theTab().confirm
hubButton("Reprice all"):Click()
check(confirm:IsVisible() and has(hubTexts(), "Reprice all saved Sessions?")
  and plain(confirm.note.text) == "2 Sessions, Haul 78g 95s. Every item is valued again at today's Auctionator and vendor prices; the old values are replaced."
  and confirm.ok.label.text == "Reprice", "Reprice all asks first, naming how many Sessions and their Haul")
confirm.cancel:Click()
check(not confirm:IsVisible() and zulFarrak.items[1].value == 780000, "Cancel reprices nothing")
hubButton("Reprice all"):Click()
chat = {}
confirm.ok:Click()
check(not confirm:IsVisible() and zulFarrak.items[1].value == 268 and zulFarrak.items[2].value == 4500
  and zulFarrak.items[2].source == "auction" and tanaris.items[1].value == 7500 and tanaris.items[2].value == 300,
  "Reprice values every item of every saved Session at today's prices; an item the client does not know keeps its value")
check(has(chat, "Repriced 2 Sessions at today's prices: Haul 78g 95s -> 1g 30s 68c. 1 item the client does not know yet kept its old value.")
  , "chat tells the Haul before and after")
openPage("sessions")
check(rowText(tableRows()[2]):find("^Zul'Farrak | .- | 1:00:00 | 52s | 52s$") ~= nil, "the row's Haul and Rate follow")
ITEMS[UNKNOWN] = { name = "Fremdes Ding", quality = 1, sellPrice = 50 }
chat = {}
runTimers()
check(tanaris.items[2].value == 50 and has(chat, "Repriced 2 Sessions at today's prices: Haul 1g 30s 68c -> 1g 28s 18c."),
  "2 seconds later the items the client knows by then are repriced too")
do
  local _, about = gdNs.SessionsView.Tooltip(zulFarrak)
  check(about[#about] == "Repriced " .. dateOf(wallClock), "what is said about the Session has when it was repriced")
end

-- One Session alone: the Reprice of the opened one.
AH[14047] = 2000
HISTORY["14047"] = { { 2000, 30 }, { 1500, 40 }, { 1400, 35 } }
tableRows()[2]:Click()
check(hubButton("Reprice"), "the chosen Session has its own Reprice")
chat = {}
hubButton("Reprice"):Click()
check(zulFarrak.items[2].value == 6000 and tanaris.items[1].value == 7500
  and has(chat, "Repriced 1 Session at today's prices: Haul 52s 68c -> 67s 68c."),
  "it reprices that Session and no other, without asking")
check(itemsShown():find("^14047 x3 60s, ") ~= nil, "its items show the new values")
reload()
check(GoldDiggerDB.saved[1].items[2].value == 6000 and GoldDiggerDB.saved[1].repricedAt == wallClock,
  "the new values are kept across a /reload")
chat = {}
check(has(gd("reprice"), "Repriced 2 Sessions at today's prices: Haul 1g 43s 18c -> 1g 68s 18c."),
  "/gd reprice reprices every saved Session too")
_G.Auctionator = nil

-- The Stock (the Hoard): what every character holds in bags, bank and mail (Syndicator).
do
  gd("hoard")
  hub = OmnyForeverHub
  check(theTab().pages.stock:IsShown() and theTab().subTabs.stock.mark:IsShown() and has(hubTexts(), "Stock needs Syndicator"),
    "/gd hoard (or stock) opens the page Stock; without Syndicator it says what is needed")
  check(has(gd("debug"), "Hoard = Syndicator is MISSING"), "/gd debug says so too")

  -- Syndicator's data as it looked on Forever on 2026-12-21: bags as lists of
  -- slots, the bank as tabs with slots, an empty slot an empty table.
  local function slot(id, count, bound, name)
    return { itemID = id, itemCount = count, itemLink = itemLink(id, name), isBound = bound == true, quality = 1 }
  end
  local synData, callbacks = {}, {}
  _G.Syndicator = {
    API = {
      GetAllCharacters = function()
        local names = {}
        for name in pairs(synData) do names[#names + 1] = name end
        table.sort(names)
        return names
      end,
      GetByCharacterFullName = function(name) return synData[name] end,
    },
    CallbackRegistry = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end },
  }
  _G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return ({ [14047] = 2000 })[id] end } } }
  reload()
  gd("stock")
  hub = OmnyForeverHub
  check(has(hubTexts(), "Nothing recorded yet"), "Syndicator without a character: nothing recorded yet")
  synData["Omny Bonk-PvE"] = { details = { character = "Omny Bonk" }, bank = {},
    bags = { { slot(14047, 20), {}, slot(7074, 3) }, { slot(14047, 5, true), slot(11078, 1) } },
    bankTabs = { { name = "Tab 1", slots = { slot(14047, 40), {} } }, { name = "Tab 2", slots = { slot(4242, 2, false, "Neues Ding") } } } }
  synData["Hunty Bonk-PvE"] = { details = { character = "Hunty Bonk" }, bank = {}, bankTabs = {}, bags = { { slot(7074, 10) } },
    mail = { slot(14047, 1), { itemID = 14047, itemCount = 9, itemLink = itemLink(14047), expirationTime = wallClock - 1 } } }
  callbacks.BagCacheUpdate()
  tick(1)
  -- The lines at the left: name and worth, the chosen one marked; one by its number among the visible ones.
  local function stockRows()
    local list = {}
    for _, row in ipairs(parts("stock").rows) do if row:IsVisible() then list[#list + 1] = row end end
    return list
  end
  local function stockLines()
    local list = {}
    for i, row in ipairs(stockRows()) do list[i] = (row.chosen and "*" or "") .. plain(row.name.text .. " " .. row.value.text) end
    return table.concat(list, ", ")
  end
  local function items() return gridText(parts("stock").grid) end
  -- Bags: 20 x 20s, 5 soulbound x 4s, 3 x 7c; bank 40 x 20s and an item not known yet.
  check(stockLines() == "*Everyone 12g 40s, Bags 4g 20s, Bank 8g, Mail 20s, Omny Bonk 12g 20s, Bags 4g 20s, Bank 8g, Hunty Bonk 20s, Bags 70c, Bank not seen, Mail 20s"
    and has(hubTexts(), "loading prices..."),
    "once Syndicator tells of a change: bags, bank and mail apart, together and per character; a bank never opened is not seen, expired mail is gone")
  check(next(GoldDiggerDB.hoard.characters) == nil, "while an item is not known nothing is kept for the day")
  check(items() == "14047 x61 12g, 14047 x5 20s, 7074 x13 91c" and has(hubTexts(), "1 item without a price is not counted."),
    "the items, the most valuable first, of bags, bank and mail together; soulbound ones at the vendor price; the quest item has no price")
  ITEMS[4242] = { name = "Neues Ding", quality = 1, sellPrice = 10000 }
  tick(1)
  check(stockLines():find("*Everyone 14g 40s, Bags 4g 20s, Bank 10g, Mail 20s", 1, true) == 1 and not has(hubTexts(), "loading prices"),
    "an item the client did not know is valued at the next look")
  -- The worth is kept per character and day, as the gold.
  local function keptHoard(name) return GoldDiggerDB.hoard.characters[name].days[dayNow()] end
  check(keptHoard("Omny Bonk") == 142021 and keptHoard("Hunty Bonk") == 2070, "a whole valuing is kept as each character's worth of today")
  local gold = gdNs.App.Days()[#gdNs.App.Days()].gold
  local function owned()
    local h = parts("dashboard").hero
    return tonumber((plain(h.net.number.text):gsub("g$", ""))), tonumber((plain(h.gold.number.text):gsub("g$", ""))), plain(h.stock.number.text)
  end
  openPage("dashboard")
  local net, goldShown, stockShown = owned()
  check(hero():find("Net Worth", 1, true) == 1 and gold > 0 and net == math.floor((gold + 144091) / 10000) and goldShown == math.floor(gold / 10000)
    and stockShown == (net - goldShown) .. "g" and has(hubTexts(), "4 items") and dayCard():find("| 14g 40s first note |", 1, true) ~= nil,
    "the Dashboard's Net Worth is gold plus Stock, in whole gold adding up as shown; on its first day the Stock has no change")
  -- An Item Exception while the Dashboard is open: no wait for the next look.
  gdNs.App.SetException(14047, "ignore", itemLink(14047))
  local less = select(3, owned())
  check(keptHoard("Omny Bonk") < 142021 and less ~= stockShown and gdNs.App.Days()[#gdNs.App.Days()].gold == gold, "an ignored item leaves today's Net Worth at once")
  gdNs.App.SetException(14047, nil)
  check(keptHoard("Omny Bonk") == 142021 and select(3, owned()) == stockShown, "... and is back at once")
  wallClock = wallClock + 86400
  _G.Auctionator.API.v1.GetAuctionPriceByItemID = function(_, id) return ({ [14047] = 3000 })[id] end
  OmnyForeverHub:Hide()
  Syndicator.API.IsReady = function() return true end
  local pending = true
  Syndicator.API.IsBagEventPending = function() return pending end
  tick(300)
  check(keptHoard("Omny Bonk") == nil, "while Syndicator reads the bags again nothing is kept")
  pending = false
  tick(300)
  check(keptHoard("Omny Bonk") == 202021, "with the tab closed the worth is kept by itself, the next day at its prices")
  gd("")
  hub = OmnyForeverHub
  tick(1)
  check(dayCard():find("Today | 0c | none | 0c | +6g 10s | no Session", 1, true) == 1 and hero():find("(+6g 10s today)", 1, true) ~= nil,
    "the risen price is today's change of the Stock and of the Net Worth, not of the gold")
  parts("dashboard").hero.stock.button:Click()
  check(theTab().pages.stock:IsShown(), "a click on the Stock's figure opens its page")
  _G.Auctionator.API.v1.GetAuctionPriceByItemID = function(_, id) return ({ [14047] = 2000 })[id] end
  callbacks.BagCacheUpdate()
  tick(1)
  parts("stock").grid.cells[1].slot.scripts.OnEnter(parts("stock").grid.cells[1].slot)
  check(tooltip.lines[1] == "20 in bags, 40 in the bank, 1 in the mail" and tooltip.lines[2] == "12g 20s (61 at 20s), auction price",
    "the mouse over an item says where how many lie and how they are valued")
  -- The lines filter.
  stockRows()[7]:Click()
  check(items() == "14047 x40 8g, 4242 x2 2g" and not has(hubTexts(), "without a price") and stockRows()[7].chosen
    and stockLines():find("Everyone 14g 40s", 1, true) == 1, "a click on a character's bank shows what lies there; the totals stay the account's")
  stockRows()[10]:Click()
  check(items():find("4242", 1, true) ~= nil, "a bank not seen cannot be chosen")
  stockRows()[10].scripts.OnEnter(stockRows()[10])
  check(tooltip.title == "Bank not seen" and tooltip.lines[1] == "Open the bank on Hunty Bonk once and it is counted.", "its tooltip says what to do")
  stockRows()[3].scripts.OnEnter(stockRows()[3])
  check(tooltip.lines[2] == "Not seen yet: Hunty Bonk", "the bank of everyone names the ones missing")
  stockRows()[11]:Click()
  check(items() == "14047 x1 20s", "its mail shows what lies in the mailbox")
  stockRows()[8]:Click()
  check(items() == "14047 x1 20s, 7074 x10 70c", "a character shows all it holds")
  stockRows()[8]:Click()
  check(stockRows()[1].chosen, "a second click on the chosen line shows everything again")
  -- The search.
  local stock = parts("stock")
  local function type(text)
    stock.search:SetText(text)
    stock.search.scripts.OnTextChanged(stock.search)
  end
  check(stock.search:IsVisible() and stock.search.hint:IsShown() and not stock.search.clear:IsShown() and plain(stock.totalNote.text) == "in 4 items",
    "the Stock has a search box, empty at first")
  type("DING neu")
  check(items() == "4242 x2 2g" and plain(stock.total.text) == "14g 40s" and plain(stock.totalNote.text) == "1 of 4, worth 2g"
    and stock.search.clear:IsShown() and not stock.search.hint:IsShown(), "it finds by name; the total stays, the matches and their worth are said")
  stockRows()[8]:Click()
  check(items() == "" and stock.none:IsVisible() and stock.none.text == "No match here." and stock.search:GetText() == "DING neu",
    "it is kept for another character; no match is said")
  stockRows()[8]:Click()
  gdNs.App.SetException(4242, "ignore", itemLink(4242))
  check(items() == "" and stock.none.text == "No match here. 1 in Ignored.", "a match in the other view is told")
  stock.views.ignored:Click()
  check(stock.grid.cells[1]:IsVisible() and stock.grid.cells[1].item.id == 4242 and plain(stock.totalNote.text) == "1 of 1" and not stock.none:IsVisible(),
    "the search holds for the ignored items, too")
  stock.views.items:Click()
  gdNs.App.SetException(4242)
  stock.search.clear:Click()
  stock.search.scripts.OnTextChanged(stock.search)
  check(stock.search:GetText() == "" and items():find("^14047") ~= nil and not stock.none:IsVisible(), "the x empties it")
  type("ding")
  stock.search.scripts.OnEscapePressed(stock.search)
  stock.search.scripts.OnTextChanged(stock.search)
  check(plain(stock.totalNote.text) == "in 4 items", "so does Escape")
  type("ding")
  openPage("dashboard")
  openPage("stock")
  check(stock.search:GetText() == "" and plain(stock.totalNote.text) == "in 4 items", "leaving the Stock empties it")
  -- By rarity.
  local links = {}
  local grade = { [7074] = 0, [4242] = 3 }
  local function regrade(of)
    for _, bag in ipairs(of) do
      for _, s in ipairs(bag.slots or bag) do
        if s.itemLink then links[s] = s.itemLink; s.itemLink = s.itemLink:gsub("^|cffffffff", "|cnIQ" .. (grade[s.itemID] or 1) .. ":") end
      end
    end
  end
  regrade(synData["Omny Bonk-PvE"].bags); regrade(synData["Omny Bonk-PvE"].bankTabs); regrade(synData["Hunty Bonk-PvE"].bags)
  regrade({ synData["Hunty Bonk-PvE"].mail })
  callbacks.BagCacheUpdate()
  tick(1)
  local byValue = items()
  check(stock.order:IsVisible() and stock.order.label.text == "By value" and byValue:find("^14047 x61") ~= nil, "the Stock names its order: by value at first")
  stock.order:Click()
  check(stock.order.label.text == "By rarity" and items() == "4242 x2 2g, 14047 x61 12g, 14047 x5 20s, 7074 x13 91c" and GoldDiggerDB.stockSort == "rarity"
    and gdNs.App.ItemSort() == "value", "a click sorts by rarity, the most valuable first within one; the Sessions keep their own order")
  type("ue")
  check(items() == "4242 x2 2g, 7074 x13 91c", "the search keeps the order")
  stock.search.clear:Click()
  stock.search.scripts.OnTextChanged(stock.search)
  stock.order:Click()
  check(items() == byValue, "a second click is back to value")
  gdNs.App.SetException(7074, "ignore", itemLink(7074))
  stock.views.ignored:Click()
  check(stock.order.label.text == "By name", "the ignored items are by name")
  stock.views.items:Click()
  gdNs.App.SetException(7074)
  for s, link in pairs(links) do s.itemLink = link end
  callbacks.BagCacheUpdate()
  tick(1)
  stockRows()[8]:Click()
  synData["Hunty Bonk-PvE"] = nil
  callbacks.CharacterDeleted()
  tick(1)
  check(stockLines():find("*Everyone 14g 20s", 1, true) == 1 and items():find("4242", 1, true) ~= nil, "the chosen character deleted: everything is shown again")
  check(keptHoard("Hunty Bonk") == 0 and keptHoard("Omny Bonk") == 142021, "and it counts no more in the Net Worth")
  -- Many characters and items: both scroll.
  for i = 1, 8 do
    local bag = {}
    for k = 1, 12 do bag[k] = slot(100 * i + k, 1, false, "Klaue") ; ITEMS[100 * i + k] = { name = "Klaue", quality = 0, sellPrice = 100 * i + k } end
    synData["Alt" .. i .. "-PvE"] = { details = { character = "Alt" .. i }, bankTabs = {}, bags = { bag } }
  end
  callbacks.BagCacheUpdate()
  tick(1)
  local fits = #stockRows()
  for _ = 1, 40 do parts("stock").list.scripts.OnMouseWheel(parts("stock").list, -1) end
  check(stockRows()[1].name.text ~= "Everyone" and stockLines():find("Alt1 12s, Bags 12s, Bank not seen$") ~= nil and #stockRows() >= fits - 3,
    "the wheel over the lines scrolls to the last character")
  local atEnd = stockLines()
  drag(parts("stock").bar, "top")
  check(stockRows()[1].name.text == "Everyone", "the bar dragged up shows everyone")
  drag(parts("stock").bar, "bottom")
  check(stockLines() == atEnd, "and dragged down the last character, as far as the wheel")
  local grid = parts("stock").grid
  check(not items():find("101 x1", 1, true), "more items than fit")
  for _ = 1, 40 do grid.frame.scripts.OnMouseWheel(grid.frame, -1) end
  check(items():find("101 x1 1s, 7074 x3 21c$"), "the wheel over them scrolls to the last one")
  drag(grid.bar, "top")
  check(not items():find("101 x1", 1, true), "the items' bar dragged up shows the first ones")
  drag(grid.bar, "bottom")
  check(items():find("101 x1 1s, 7074 x3 21c$"), "and dragged down the last one")
  local before = #grid.cells
  theTab().OmnyResize(1200, 700)
  check(#grid.cells > before and items():find("101 x1", 1, true) ~= nil, "a larger page shows more of them")
  -- Broken data of Syndicator does not stop it.
  synData = { ["X-PvE"] = "broken", ["Y-PvE"] = { bags = { 7, { "x", { itemID = SECRET, itemCount = 1 }, { itemID = 7074 } } } } }
  callbacks.BagCacheUpdate()
  tick(1)
  check(stockLines() == "*Everyone 0c, Bags 0c, Bank 0c, Mail 0c, Y-PvE 0c, Bank not seen" and has(hubTexts(), "Nothing with a price here."),
    "data that looks different is left out, without an error")
  Syndicator.API.GetAllCharacters = function() error("changed") end
  callbacks.BagCacheUpdate()
  tick(1)
  check(has(hubTexts(), "Nothing recorded yet"), "an API that errors is no Stock")
  _G.Syndicator, _G.Auctionator = nil, nil
end
-- The Dungeon Reset: the switch "Auto reset instance" in both windows (alone,
-- in a group), a dungeon left alive, the countdown and its setting, a death,
-- what the game answers.
do
  for _, e in ipairs({ "CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE" }) do KNOWN_EVENTS[e] = true end
  local OUTSIDE, ZF = { "Kalimdor", "none" }, { "Zul'Farrak", "party" }
  local here, ghost, grouped, leads, resets = OUTSIDE, false, false, false, 0
  _G.GetInstanceInfo = function() return unpack(here) end
  _G.UnitIsDeadOrGhost = function() return ghost end
  _G.IsInGroup = function() return grouped end
  _G.UnitIsGroupLeader = function() return leads end
  _G.ResetInstances = function() resets = resets + 1 end
  _G.INSTANCE_RESET_SUCCESS = "%s wurde zurückgesetzt."
  reload()
  GoldDiggerDB.compact = nil
  if gdNs.App.Session() then gd("stop") end
  local function pass(seconds) for _ = 1, seconds do wallClock = wallClock + 1; tick(1) end end
  local function go(place)
    here = place
    fireEvent("PLAYER_ENTERING_WORLD", false, false)
  end
  local function group(is, lead)
    grouped, leads = is, lead == true
    fireEvent("GROUP_ROSTER_UPDATE")
  end
  local function click(text)
    for _, w in ipairs(widgets) do
      if w.kind == "Button" and w.label and w.label.text == text and w:IsVisible() and isInside(w, GoldDiggerSessionWindow) then
        w:Click()
        return true
      end
    end
    return false
  end
  local LABEL, COUNT = "Auto reset instance", "Reset in 8 s"

  gd("start")
  local win = GoldDiggerSessionWindow
  local plain = win.sizeH
  local sw = win.autoReset
  check(not has(windowTexts(), LABEL), "outside a dungeon the window has no switch")
  go(ZF)
  check(has(windowTexts(), LABEL) and win.sizeH == plain + 22 and sw.on == false, "in a dungeon it has Auto reset instance, off at first")
  go(OUTSIDE)
  check(win.sizeH == plain, "off: leaving does nothing")
  go(ZF)
  sw:Click()
  check(sw.on == true and GoldDiggerDB.autoReset == true, "switched on, kept for the next Session")
  go(OUTSIDE)
  check(has(windowTexts(), COUNT) and win.sizeH == plain + 52 and not has(windowTexts(), LABEL) and not has(windowTexts(), "free"),
    "leaving counts down below the title bar; no Free Slots without LockedOut")
  _G.OmnyForever_LockedOut = { FreeSlots = function() return 3, 5 end }
  pass(5)
  check(has(windowTexts(), "Reset in 3 s") and win.resetStrip.right.text == "3/5 free" and resets == 0, "with LockedOut its Free Slots stand beside it")
  go(ZF)
  pass(10)
  check(resets == 0, "walking back in stops it")
  go(OUTSIDE)
  check(click("Keep") and resets == 0 and win.sizeH == plain, "Keep resets nothing")
  go(ZF); go(OUTSIDE)
  check(click("Reset now") and resets == 1 and has(windowTexts(), "Resetting...") and win.sizeH == plain + 20, "Reset now resets, once; the strip is one line")
  fireEvent("CHAT_MSG_SYSTEM", SECRET)
  fireEvent("CHAT_MSG_SYSTEM", "Zul'Farrak wurde zurückgesetzt.")
  check(has(windowTexts(), "Zul'Farrak has been reset"), "the game's yes, in the client's language")
  pass(5)
  check(win.sizeH == plain, "gone after 5 seconds")
  go(ZF); go(OUTSIDE); pass(8)
  check(resets == 2, "it resets by itself after 8 seconds")
  fireEvent("UI_ERROR_MESSAGE", 1, "Cannot reset Zul'Farrak.  There are players still inside the instance.")
  pass(3)
  check(has(windowTexts(), "Someone inside, likely reset") and not has(windowTexts(), "3/5") and resets == 2, "someone inside: likely reset, no second try")
  click("OK")

  -- In a group.
  group(true, true)
  go(ZF)
  check(sw:IsVisible() and sw.on == false and GoldDiggerDB.autoReset == true, "in a group it is off, the choice alone stays")
  go(OUTSIDE); pass(10)
  check(resets == 2, "a run with others is not reset")
  go(ZF)
  sw:Click()
  check(sw.on == true, "switched on for this group")
  reload()
  win = GoldDiggerSessionWindow
  sw = win.autoReset
  check(sw:IsVisible() and sw.on == true, "... also after a /reload")
  go(OUTSIDE)
  check(has(windowTexts(), COUNT), "farming together counts down too")
  click("Keep")
  go(ZF)
  group(true, false)
  check(not sw:IsVisible(), "who does not lead has no switch")
  group(false)
  go(OUTSIDE); go(ZF)
  group(true, true)
  check(sw.on == false and GoldDiggerDB.autoResetGroup == nil, "the next group starts with it off")
  group(false)
  check(sw.on == false, "a group that breaks up inside leaves the run as it was")
  go(OUTSIDE); pass(10)
  check(resets == 2, "... it is not reset")

  -- A death.
  go(ZF)
  ghost = true; go(OUTSIDE); pass(10)
  check(resets == 2 and win.sizeH == plain, "nothing as a ghost")
  ghost = false; pass(1)
  check(has(windowTexts(), "Reset Zul'Farrak?"), "alive again outside: only asked")
  pass(60)
  check(resets == 2 and click("Reset") and resets == 3, "... until the click")
  fireEvent("CHAT_MSG_SYSTEM", "Zul'Farrak wurde zurückgesetzt.")
  pass(5)

  -- The client says late that the dungeon was left; long names; no Free Slot.
  _G.OmnyForever_LockedOut = { FreeSlots = function() return 0, 5 end }
  gd("pause"); gd("resume")
  go({ "Ragefire", "party" })
  here = OUTSIDE
  fireEvent("ZONE_CHANGED_NEW_AREA")
  local strip = win.resetStrip
  check(strip.text.text == "Reset in 8 s" and strip.right.text == "0/5 free" and strip.right.textColor[1] > 0.9,
    "the new zone says the dungeon was left too; no Free Slot is red")
  local length = strip.left.sizeW
  check(strip.track:IsShown() and length == 188, "the countdown's line starts full, inside the border")
  strip.scripts.OnUpdate(strip, 0.5)
  local half = strip.left.sizeW
  strip.scripts.OnUpdate(strip, 5)
  check(half == 188 - 188 / 16 and strip.left.sizeW == 188 - 188 / 8, "it glides through a second, no further than the next one")
  click("Keep")
  go({ "Ragefire", "party" }); go(OUTSIDE)
  check(strip.left.sizeW == 188, "the next countdown starts full again")
  click("Keep")
  go({ "The Temple of Atal'Hakkar", "party" }); go(OUTSIDE)
  gd("pause"); pass(1)
  check(strip.text.text == "Reset The Temple of Atal'Hakkar?" and strip.right.text == "0/5" and not strip.track:IsShown(),
    "beside a long name the Free Slots are short; a question has no line")
  click("Keep")
  gd("resume")

  -- The compact bar.
  gd("compact")
  local before = win.sizeW
  go(ZF)
  local r = win.compact.autoReset
  check(r:IsVisible() and r.paint:IsShown() and win.sizeW == before + 22 and win.sizeH == 26, "the compact bar has an R, filled while it is on")
  r:Click()
  check(not r.paint:IsShown() and GoldDiggerDB.autoReset == false, "a click on it switches off")
  r:Click()
  go(OUTSIDE)
  check(win.sizeH == 26 + 24 and not r:IsVisible() and has(windowTexts(), COUNT), "outside it carries the strip below it")
  pass(8)
  check(resets == 4, "and resets")
  _G.ResetInstances = function() error("blocked") end
  pass(3)
  check(click("Retry") and has(windowTexts(), "Resetting..."), "no answer offers Retry")
  pass(3)
  check(has(windowTexts(), "No answer from the game"), "a client that refuses the call: no answer, no error")
  click("OK")
  check(win.sizeH == 26, "the bar alone again")

  -- The countdown's setting on the tab's card, /gd reset, /gd debug.
  gd("")
  hub = OmnyForeverHub
  openPage("settings")
  local set = option("delay")
  check(set.value.text == "8 s", "the tab's card shows the countdown")
  set.more:Click()
  check(set.value.text == "10 s" and GoldDiggerDB.autoResetDelay == 10, "+ makes it longer")
  for _ = 1, 9 do set.less:Click() end
  check(set.value.text == "0 s" and GoldDiggerDB.autoResetDelay == 0, "- shorter, down to 0")
  check(has(gd("reset 5"), "after 5 s") and GoldDiggerDB.autoResetDelay == 5 and GoldDiggerDB.autoReset == true, "/gd reset 5 sets it")
  check(has(gd("reset 61"), "0 to 60") and GoldDiggerDB.autoResetDelay == 5, "/gd reset 61 is refused")
  check(has(gd("reset off"), "Auto reset instance is off") and GoldDiggerDB.autoReset == false
    and has(gd("reset"), "Auto reset instance is off") and GoldDiggerDB.autoReset == false, "/gd reset off switches off, /gd reset only says it")
  check(has(gd("reset on"), "Auto reset instance is on"), "/gd reset on")
  group(true, true)
  check(has(gd("reset"), "is off for this group"), "in a group it speaks of the group")
  group(true, false)
  check(has(gd("reset on"), "Only the group's leader"), "... and of its leader")
  group(false)
  check(has(gd("debug"), "Auto reset instance = on, alone on, group off, after 5 s, place = none, ghost = false, may reset = true"), "/gd debug says what it goes by")
  here = { SECRET, SECRET }
  fireEvent("PLAYER_ENTERING_WORLD", false, false)
  gd("stop")
  gd("compact")
  _G.OmnyForever_LockedOut, _G.GetInstanceInfo, _G.ResetInstances, _G.INSTANCE_RESET_SUCCESS = nil, nil, nil, nil
  _G.IsInGroup, _G.UnitIsGroupLeader, _G.UnitIsDeadOrGhost = nil, nil, nil
end

-- LockedOut's count in the Session window: from the Session's first dungeon
-- on, in both windows; nothing without LockedOut or with an older one.
do
  local OUTSIDE, ZF = { "Kalimdor", "none" }, { "Zul'Farrak", "party" }
  local here = OUTSIDE
  _G.GetInstanceInfo = function() return unpack(here) end
  _G.UnitIsDeadOrGhost = function() return false end
  _G.IsInGroup = function() return false end
  reload()
  GoldDiggerDB.compact, GoldDiggerDB.autoDungeon, GoldDiggerDB.auto = nil, nil, nil
  if gdNs.App.Session() then gd("stop") end
  local function go(place) here = place; fireEvent("PLAYER_ENTERING_WORLD", false, false) end
  local count, nextIn = 3, 754
  local STATUS = { FreeSlots = function() return 5 - count, 5 end, Status = function() return count, 5, nextIn end }
  _G.OmnyForever_LockedOut = STATUS
  gd("start")
  gd("reset off") -- no Dungeon Reset strip in the way
  local win = GoldDiggerSessionWindow
  local plain = win.sizeH
  check(not has(windowTexts(), "Instances 3/5") and not win.limit:IsShown(), "a Session that saw no dungeon has no count of LockedOut")
  go(ZF)
  check(has(windowTexts(), "Instances 3/5") and has(windowTexts(), "next free in 12:34") and win.sizeH == plain + 22 + 16
    and current().dungeon == true, "in a dungeon the window has LockedOut's count and when the next slot frees up, above the switch")
  go(OUTSIDE)
  check(has(windowTexts(), "Instances 3/5") and win.sizeH == plain + 16, "it stays outside, where the switch is gone")
  count, nextIn = 5, 0.5
  tick(1)
  check(win.limit.left.text == "Instances 5/5" and win.limit.right.text == "next free in 0:01" and win.limit.left.textColor[1] > 0.9
    and win.limit.right.textColor[1] > 0.9, "at the Limit it is red")
  count, nextIn = 1, nil
  tick(1)
  check(win.limit.left.text == "Instances 1/5" and win.limit.right.text == "" and win.limit.left.textColor[1] < 0.9,
    "no slot counting down: the count alone, dim again")
  reload()
  win = GoldDiggerSessionWindow
  check(has(windowTexts(), "Instances 1/5"), "a /reload keeps it")
  _G.OmnyForever_LockedOut = { FreeSlots = STATUS.FreeSlots }
  tick(1)
  check(not win.limit:IsShown() and win.sizeH == plain, "a LockedOut from before Status: no row")
  _G.OmnyForever_LockedOut = nil
  tick(1)
  check(not win.limit:IsShown() and win.sizeH == plain, "without LockedOut: no row, no error")

  -- The compact bar: "3/5" behind the Rate, the rest in its tooltip.
  gd("compact")
  local bar = win.compact
  local narrow = win.sizeW
  check(not bar.limit:IsShown(), "the compact bar has none either")
  count, nextIn = 3, 754
  _G.OmnyForever_LockedOut = STATUS
  tick(1)
  check(bar.limit:IsShown() and bar.limit.text.text == "3/5" and win.sizeW == narrow + 10 + 15, "the compact bar has 3/5 and is wider by it")
  bar.limit.scripts.OnEnter(bar.limit)
  check(tooltip.title == "Instances 3/5" and tooltip.lines[1] == "next free in 12:34" and #tooltip.lines == 2,
    "its tooltip says the rest")
  count, nextIn = 5, 60
  tick(1)
  check(bar.limit.text.textColor[1] > 0.9, "red at the Limit")
  gd("stop")
  gd("start")
  check(not bar.limit:IsShown(), "the next Session starts without it")
  gd("stop")
  gd("compact")
  _G.OmnyForever_LockedOut, _G.GetInstanceInfo, _G.IsInGroup, _G.UnitIsDeadOrGhost = nil, nil, nil, nil
end

-- Auto-start on dungeon entry (off unless turned on): one Session from the
-- first step in, over resets and deaths, until the minutes outside are over.
do
  local OUTSIDE, ZF, MOLTEN = { "Kalimdor", "none" }, { "Zul'Farrak", "party" }, { "Molten Core", "raid" }
  local here, ghost, resets = OUTSIDE, false, 0
  _G.GetInstanceInfo = function() return unpack(here) end
  _G.UnitIsDeadOrGhost = function() return ghost end
  _G.IsInGroup = function() return false end
  _G.ResetInstances = function() resets = resets + 1 end
  reload()
  GoldDiggerDB.auto, GoldDiggerDB.autoDungeon, GoldDiggerDB.autoIdle = nil, nil, nil
  local function pass(seconds) for _ = 1, math.floor(seconds / 5) do wallClock = wallClock + 5; tick(5) end end
  local function go(place) here = place; fireEvent("PLAYER_ENTERING_WORLD", false, false) end
  local COINS = "Ihr erhaltet Beute: 5 Silber"
  local function savedCount() return #GoldDiggerDB.saved end
  local function newest() return GoldDiggerDB.saved[#GoldDiggerDB.saved] end

  go(ZF)
  check(current() == nil, "off at first: entering a dungeon starts nothing")
  go(OUTSIDE); pass(5)
  gd("")
  hub = OmnyForeverHub
  openPage("settings")
  check(option("dungeon").on == false and option("loot").on == false and option("idle").value.text == "10 min",
    "the Settings have both switches, off, and the minutes until it stops")
  chat = {}
  option("dungeon"):Click()
  check(GoldDiggerDB.autoDungeon == true and not GoldDiggerDB.auto and option("dungeon").on and has(chat,
    "Auto-start on: entering a dungeon starts a Session, which stops after 10 min without loot, but never in a dungeon."), "switched on, loot stays off")
  option("idle").more:Click()
  check(GoldDiggerDB.autoIdle == 15 and option("idle").value.text == "15 min", "+ makes the minutes more")
  option("idle").less:Click()
  loot(COINS)
  check(current() == nil, "loot outside starts none")
  go(MOLTEN); pass(5)
  check(current() == nil, "nor does a raid")
  go(OUTSIDE); pass(5)

  chat = {}
  local before, start = savedCount(), wallClock
  go(ZF)
  local run = current()
  check(run and run.auto and run.state == "running" and run.zone == "Zul'Farrak" and has(chat, "Session started automatically on entering Zul'Farrak.")
    and windowShown() and GoldDiggerSessionWindow.autoReset:IsVisible(), "entering a dungeon starts one, with the switch of the Dungeon Reset at once")
  go(ZF)
  pass(1800)
  check(current() == run, "half an hour without loot inside does not stop it")
  loot(COINS)
  GoldDiggerSessionWindow.autoReset:Click()
  if not GoldDiggerSessionWindow.autoReset.on then GoldDiggerSessionWindow.autoReset:Click() end
  gd("reset 5")
  local had = resets
  go(OUTSIDE); pass(20)
  check(resets == had + 1 and current() == run, "left alive the dungeon is reset, the Session runs")
  go(ZF); pass(300)
  ghost = true
  go(OUTSIDE); pass(1200)
  check(current() == run, "a long ghost run does not stop it")
  go(ZF); ghost = false; pass(60)
  check(current() == run and savedCount() == before, "one Session over the reset and the death")
  gd("reset off")
  local out = wallClock
  go(OUTSIDE); pass(595)
  check(current() == run, "outside it waits its minutes")
  chat = {}
  pass(10)
  check(current() == nil and newest() == run and run.stoppedAt == out and run.banked == out - start and run.heldAt == nil
    and has(chat, "Session stopped after 10 min without loot and saved"), "then it is saved, its time ending at the exit")

  -- The countdown of a reset longer than Auto-stop's minutes.
  gd("auto 1"); gd("reset 60"); gd("reset on")
  go(ZF); loot(COINS); pass(90)
  had = resets
  go(OUTSIDE); pass(55)
  check(current() ~= nil and resets == had, "it waits for the countdown")
  pass(40)
  check(resets == had + 1 and current() == nil, "... the dungeon is reset before the Session stops")
  gd("reset off"); gd("auto 10")

  -- Without loot; stopped by hand; both switches on.
  before = savedCount()
  chat = {}
  go(ZF); pass(300); go(OUTSIDE); pass(605)
  check(current() == nil and savedCount() == before and has(chat, "dropped: nothing looted"), "a dungeon only looked into leaves no saved Session")
  gd("auto loot on")
  check(GoldDiggerDB.auto == true and has(chat, "your first loot or entering a dungeon starts a Session"), "/gd auto loot on")
  go(ZF); loot(COINS); pass(60)
  gd("stop")
  loot(COINS); pass(10)
  check(current() == nil, "stopped inside it stays stopped, loot or not")
  reload(); pass(10); loot(COINS)
  check(current() == nil, "... also after a /reload")
  check(has(gd("debug"), "on dungeon entry = on, visit = Zul'Farrak (stopped)"), "/gd debug shows the visit")
  gd("auto dungeon on")
  check(current() ~= nil, "switched on again inside it starts one")
  gd("stop")
  go(OUTSIDE); pass(5); go(ZF)
  check(current() ~= nil, "the next visit starts one again")
  gd("stop")
  go(OUTSIDE); pass(5)
  loot(COINS)
  run = current()
  go(ZF); pass(1200)
  check(run and current() == run, "a Session that loot began outside goes on inside, held")

  -- By hand and paused; a disconnect inside.
  gd("stop"); go(OUTSIDE); pass(5)
  gd("start"); gd("pause")
  run = current()
  go(ZF); pass(1200)
  check(current() == run and run.state == "paused" and not run.auto, "a paused Session by hand is left as it is")
  gd("stop"); go(OUTSIDE); pass(5); go(ZF); loot(COINS); pass(120)
  local ran = gdNs.Session.RunningTime(current(), wallClock)
  chat = {}
  relog(180)
  run = current()
  check(run and run.state == "running" and gdNs.Session.RunningTime(run, wallClock) == ran and has(chat, "the time offline does not count"),
    "back from a disconnect inside, the Session goes on without the time offline")
  pass(60)
  before = savedCount()
  relog(1200)
  check(savedCount() == before + 1 and newest().banked == ran + 60 and current() and current().startedAt == wallClock,
    "back after more than the minutes, it is saved and a new one starts")
  gd("stop"); go(OUTSIDE); pass(5)

  -- The commands, and the old behaviour with the switch off.
  gd("auto dungeon")
  check(GoldDiggerDB.autoDungeon == false and GoldDiggerDB.auto == true, "/gd auto dungeon switches only that one")
  check(has(gd("auto dungoen"), "/gd auto dungeon [on | off]") and GoldDiggerDB.auto == true, "a mistyped word switches nothing")
  go(ZF); loot(COINS); pass(90); loot(COINS)
  run = current()
  pass(605)
  check(run.stoppedAt and run.banked == 90 and current() == nil, "with it off a loot Session stops inside after its minutes, as before")
  gd("auto off"); go(OUTSIDE); pass(5)
  gd("reset 8")
  _G.GetInstanceInfo, _G.ResetInstances, _G.IsInGroup, _G.UnitIsDeadOrGhost = nil, nil, nil, nil
end

-- Item Exceptions and Drop Rates: from the loot window and a right-click to
-- what is stored and what the tab shows.
do
  local MOB = "Creature-0-3110-1-1234-7246-"
  local gnoll = 0
  _G.C_Item = { GetItemInfoInstant = function(id) return id, "", "", "", 1, id == 8170 and 7 or 4, id == 8170 and 6 or 1 end }
  _G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return ({ [14047] = 2000 })[id] end } } }
  _G.IsInGroup = function() return false end
  local choices
  _G.MenuUtil = { CreateContextMenu = function(_, build)
    choices = {}
    build(nil, { CreateRadio = function(_, text, isOn, set) choices[#choices + 1] = { text = text, isOn = isOn, set = set } end })
  end }
  local function pick(cell, n) cell.slot:MouseUp("RightButton"); choices[n].set() end
  local function cellOf(id)
    for _, cell in ipairs(detail().grid.cells) do if cell:IsVisible() and cell.item.id == id then return cell end end
  end
  local function corpse(id, count)
    gnoll = gnoll + 1
    lootWindow({ { id = id, guid = MOB .. gnoll, q = count } })
    lootItem(id, count)
  end
  reload()
  gd("start")
  local s = current()
  for _ = 1, 11 do corpse(14047, 2) end
  corpse(7074, 1)
  -- The client's name for a rank it gives another ID: Skinning by its name.
  _G.C_Spell = { GetSpellName = function(id) return ({ [8613] = "Kürschnerei", [99001] = "Kürschnerei", [99002] = "Blutung" })[id] end }
  fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 99001)
  corpse(8170, 1) -- someone else emptied it: skinned
  check(has(gd("debug"), "1 Sources, skinned"), "/gd debug says the last window was skinning")
  check(s.sources[2].looted == 1, "(one skinned)")
  corpse(8170, 1) -- the cast is taken: a mob that drops nothing but a scale
  fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-4", 99002)
  corpse(8170, 1) -- after another spell, too
  check(s.sources[1].looted == 14 and s.sources[1].drops[8170] == 2 and s.sources[2].looted == 1,
    "leather alone is no skinning without the cast: the mob dropped it")
  fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-5", SECRET)
  corpse(8170, 1)
  check(s.sources[2].looted == 2, "a cast the client hides: by the leather, as skinning")
  _G.C_Spell = nil
  wallClock = wallClock + 600
  local e = s.sources[1]
  check(e.kind == "mob" and e.looted == 14 and e.items[14047] == 22 and e.drops[14047] == 11 and s.sources[2].kind == "gather",
    "a mob keeps on how many corpses an item was")
  gd("sessions")
  hub = OmnyForeverHub
  local before = gdNs.Session.Haul(s)
  cellOf(14047).slot:MouseUp("LeftButton")
  check(choices == nil, "a left click on an item opens no menu")
  check(cellOf(14047).slot.lines[1]:find("auction price") ~= nil, "(the item is at its auction price)")
  chat = {}
  pick(cellOf(14047), 3)
  check(#chat == 1 and plain(chat[1]):find("^GoldDigger: .+: Ignored$") ~= nil, "one short chat line says what was chosen")
  check(choices[1].text == "Best price" and choices[2].text == "Always vendor price" and choices[3].isOn() and not choices[1].isOn(),
    "a right-click opens the menu, the choice it has is marked")
  local cell = cellOf(14047)
  check(before - gdNs.Session.Haul(s) == 22 * 2000 and gdNs.Session.ItemCount(s) == 27 and plain(cell.value.text) == "ignored"
    and cell.alpha == 0.45 and itemsShown():match("(%d+) x%d+ ignored$") == "14047",
    "ignored: worth nothing at once in the running Session, still looted, dim and at the end")
  corpse(14047, 1)
  check(held(s, 14047).count == 23 and held(s, 14047).value == 0, "loot from now on goes by it, too")
  pick(cellOf(14047), 2)
  check(held(s, 14047).source == "vendor" and cellOf(14047).slot.lines[1]:find("vendor price %(always%)$") ~= nil,
    "always vendor price: valued again, the tooltip says always")
  reload()
  gd("stop")
  check(GoldDiggerDB.exceptions[14047].rule == "vendor", "an exception is kept per account over a /reload")
  s = GoldDiggerDB.saved[#GoldDiggerDB.saved]
  local kept = gdNs.Session.Haul(s)

  -- The list in the Settings.
  hub = OmnyForeverHub
  gd("")
  hub = OmnyForeverHub
  openPage("settings")
  check(plain(theTab().pages.settings.options.exceptions.label.text) == "Item exceptions  1 item", "the Settings say how many there are")
  option("exceptions"):Click()
  local list = theTab().exceptionList
  check(list:IsVisible() and list.rows[1]:IsVisible() and not list.rows[2]:IsVisible() and list.views.vendor.mark:IsShown()
    and list.views.vendor.label.text == "Vendor price 1" and list.views.ignore.label.text == "Ignored 0"
    and list.note.text == "Saved Sessions keep their values until you reprice them.", "Show lists them, a view for each rule, on the one that has any")
  list.views.ignore:Click()
  check(not list.rows[1]:IsVisible() and list.views.ignore.mark:IsShown(), "the ignored ones are in the other view")
  list.views.vendor:Click()
  list.rows[1].remove:Click()
  check(next(GoldDiggerDB.exceptions) == nil and not list.rows[1]:IsVisible() and gdNs.Session.Haul(s) == kept,
    "Remove takes one back; a saved Session keeps its values")
  list.close:Click()
  check(not list:IsVisible(), "Close closes the list")
  gdNs.App.Reprice(s)
  check(gdNs.Session.Haul(s) > kept, "a Reprice brings the saved Session up to date")

  -- The drops of a mob, from "Loot from".
  gdNs.SessionsView.Open(s)
  detail().views.loot:Click()
  local function lineOf(text)
    for _, line in ipairs(detail().lines) do if line:IsVisible() and plain(line.name.text):find(text, 1, true) then return line end end
  end
  local row
  for _, line in ipairs(detail().lines) do if line:IsVisible() and line.click then row = row or line end end
  check(row ~= nil and row.wash:IsShown(), "a mob's row in Loot from can be clicked")
  row:Click()
  local lines = table.concat(detailLines(), "\n")
  check(lines:find("< Loot from", 1, true) == 1 and lines:find("15 corpses", 1, true) and lines:find("looted alone, in all Sessions (15 in this one)", 1, true)
    and lines:find("| 23 | ~153%", 1, true) and lines:find("| 1 | ~7%", 1, true) and lines:find("| 2 | ~13%", 1, true),
    "its drops in percent of the corpses looted, unsure with few corpses; the scales it dropped, not the skinned leather")
  lineOf("< Loot from"):Click()
  check(not lineOf("< Loot from") and lineOf("Unknown mob") ~= nil, "and back to every Source")

  -- Who dropped an item, for other Modules (InstaYoink's List editor).
  local by = OmnyForever_GoldDigger.DroppedBy(14047)
  check(#by == 1 and by[1].npc == 7246 and by[1].name == "Unknown mob 7246" and by[1].boss == false and by[1].count == 23
    and by[1].rate == "~153%", "OmnyForever_GoldDigger.DroppedBy names the mob that dropped an item, how many and its rate")
  check(#OmnyForever_GoldDigger.DroppedBy(8170) == 0 and #OmnyForever_GoldDigger.DroppedBy(424242) == 0
    and #OmnyForever_GoldDigger.DroppedBy("odd") == 0 and #OmnyForever_GoldDigger.DroppedBy() == 0,
    "nobody for a skin, an item never found or no item ID, without an error")

  -- The Stock's last line.
  _G.Syndicator = { API = { GetAllCharacters = function() return { "Omny Bonk-PvE" } end,
    GetByCharacterFullName = function() return { details = { character = "Omny Bonk" }, bank = {}, bankTabs = {},
      bags = { { { itemID = 14047, itemCount = 2, itemLink = itemLink(14047), quality = 1 }, { itemID = 7074, itemCount = 1, itemLink = itemLink(7074), quality = 1 } } } } end },
    CallbackRegistry = { RegisterCallback = function() end } }
  gd("stock")
  local stock = parts("stock")
  check(stock.grid.cells[1].item.id == 14047 and not stock.noteButton:IsVisible(), "(the Stock shows it)")
  pick(stock.grid.cells[1], 3)
  check(plain(stock.note.text) == "1 ignored item is not counted." and stock.grid.cells[1].item.id == 7074 and stock.noteButton:IsVisible(),
    "ignored in the Stock: left out at once, the last line says so")
  stock.noteButton:Click()
  check(not theTab().exceptionList:IsVisible() and stock.views.ignored.mark:IsShown() and stock.views.ignored.label.text == "Ignored 1"
    and plain(stock.total.text) == "1 ignored" and stock.grid.cells[1].item.id == 14047 and not stock.grid.cells[2]:IsVisible()
    and stock.grid.cells[1].value.text == "" and stock.grid.cells[1].slot.lines[1] == "2 in bags" and not stock.noteButton:IsVisible(),
    "a click on that line shows the ignored items in place of the others")
  stock.views.items:Click()
  check(stock.grid.cells[1].item.id == 7074 and stock.noteButton:IsVisible(), "Items is back to those with a price")
  stock.views.ignored:Click()
  pick(stock.grid.cells[1], 1)
  check(not stock.grid.cells[1]:IsVisible() and plain(stock.total.text) == "0 ignored" and stock.views.items:IsVisible(),
    "the last one taken back: the view is empty, Items still there")
  stock.views.items:Click()
  check(plain(stock.note.text) == "" and stock.grid.cells[1].item.id == 14047 and not stock.views.items:IsVisible(),
    "it is in the Stock again; nothing ignored: no views")

  -- The menu of a Session: a right-click on its row.
  local menu
  _G.MenuUtil = { CreateContextMenu = function(_, build)
    menu = { texts = {}, run = {} }
    build(nil, { CreateTitle = function(_, text) menu.title = text end, CreateButton = function(_, text, run)
      menu.texts[#menu.texts + 1], menu.run[text] = text, run
    end })
  end }
  gd("sessions")
  local function rowOf(session)
    for _, row in ipairs(tableRows()) do if row.session == session then return row end end
  end
  local other
  for _, row in ipairs(tableRows()) do if row.session ~= s and #gdNs.App.Reading(row.session).legs == 1 then other = other or row.session end end
  rowOf(other):Click()
  rowOf(s):MouseUp("LeftButton")
  check(menu == nil and detail().session == other, "a left button opens no menu")
  rowOf(s):MouseUp("RightButton")
  check(detail().session == s and rowOf(s).chosen and menu.title:find(gdNs.App.Reading(s).name, 1, true) == 1
    and table.concat(menu.texts, ", ") == (#gdNs.App.Reading(s).legs == 1 and "Change farm, " or "") .. "Reprice, Delete",
    "a right-click on a row chooses its Session and opens its menu")
  rowOf(other):MouseUp("RightButton")
  check(table.concat(menu.texts, ", ") == "Change farm, Reprice, Delete", "Change farm for a Session of one place")
  menu.run["Change farm"]()
  check(theTab().farmPicker:IsVisible(), "it asks what was farmed")
  gdNs.FarmPicker.Hide()
  chat = {}
  menu.run.Reprice()
  check(has(chat, "Repriced 1 Session") and other.repricedAt ~= nil, "Reprice reprices that one")
  rowOf(s):MouseUp("RightButton")
  local count, asked = #GoldDiggerDB.saved, menu
  menu.run.Delete()
  check(theTab().confirm:IsVisible() and #GoldDiggerDB.saved == count, "Delete asks first")
  theTab().confirm.ok:Click()
  check(#GoldDiggerDB.saved == count - 1 and rowOf(s) == nil, "then the Session is gone")
  chat = {}
  asked.run.Reprice(); asked.run.Delete()
  check(#chat == 0 and not theTab().confirm:IsVisible() and #GoldDiggerDB.saved == count - 1, "the menu of a Session that is gone does nothing")
  gd("start")
  local live = current()
  parts("sessions").live:MouseUp("RightButton")
  check(menu.title:find(", now$") and table.concat(menu.texts, ", ") == "Pause, Stop", "the running Session has Pause and Stop")
  menu.run.Pause()
  check(live.state == "paused", "Pause pauses it")
  parts("sessions").live:MouseUp("RightButton")
  check(table.concat(menu.texts, ", ") == "Resume, Stop", "a paused one has Resume")
  menu.run.Resume()
  check(live.state == "running", "Resume goes on")
  asked = menu
  menu.run.Stop()
  check(current() == nil, "Stop ends it")
  gd("start")
  asked.run.Stop()
  check(current() ~= nil and current() ~= live, "its old menu does not stop the next one")
  gd("stop")
  _G.Syndicator, _G.Auctionator, _G.C_Item, _G.MenuUtil = nil, nil, nil, nil
end

-- A client that gives no name, and broken saved variables.
leave()
GoldDiggerDB = "broken"
_G.UnitName = function() error("no unit") end
enter(false)
gd("start")
check(type(GoldDiggerDB) == "table" and GoldDiggerDB.current["?"] and windowShown(),
  "broken saved variables and a client without a character name do not stop the Module")
setGold(5)
gd("")
hub = OmnyForeverHub
check(next(GoldDiggerDB.ledger.characters) == nil and has(hubTexts(), "No gold recorded yet. It is noted from your next login on."),
  "without a character name no gold is recorded, and the Dashboard says so")
_G.date = function() error("no date") end
_G.UnitName = function() return "Omny Bonk" end
setGold(6)
tick(1)
check(next(GoldDiggerDB.ledger.characters) == nil and has(hubTexts(), "No gold recorded yet."),
  "a client without a date records nothing, without an error")

gd("stop")
gd("")
openPage("sessions")
check(rowText(tableRows()[1]) == "Tanaris | no date | 0:00 | 0c | 0c",
  "a Session saved without a character name on a client without a date is listed all the same")

-- Edit layout: the Session window as an anchor of the Core's layout editor.
do
  local SW = gdNs.SessionWindow
  local d = anchorOf(SW.ANCHOR)
  check(d ~= false and (d == nil or (d.module == "GoldDigger" and d.label == "Session window" and d.save == SW.AnchorSave)),
    "the Session window is registered as anchor GoldDigger.Session (when the Core has RegisterAnchor)")
  check(gdNs.App.Session() == nil and not windowShown(), "(no Session now)")
  GoldDiggerDB.compact = nil
  local w, h = SW.AnchorSize()
  check(w == 190 and h == 108 + 10 + 4 * 14, "without a Session its size is the normal window with the whole ticker")
  GoldDiggerDB.compact = true
  w, h = SW.AnchorSize()
  check(w == 190 and h == 26, "... or the compact bar")
  GoldDiggerDB.compact = nil
  check(gdNs.App.Session() == nil and not windowShown(), "asking its size starts no Session and opens no window")
  GoldDiggerDB.window = nil
  local def = SW.AnchorDefault()
  check(SW.AnchorRead() == nil and def.point == "LEFT" and def.x == 40 and def.y == 120, "no saved place: read is nil, the default at the left")
  SW.AnchorSave({ point = "TOP", relPoint = "TOP", x = 12, y = -34 })
  local point, _, relPoint, x, y = GoldDiggerSessionWindow:GetPoint(1)
  check(GoldDiggerDB.window.point == "TOP" and GoldDiggerDB.window.y == -34 and point == "TOP" and relPoint == "TOP"
    and x == 12 and y == -34 and SW.AnchorRead().x == 12, "save keeps the place per account and moves the window at once")
  SW.AnchorSave(nil)
  check(GoldDiggerDB.window == nil and GoldDiggerSessionWindow:GetPoint(1) == "LEFT", "save nil: the default place")
end

io.write("\nsmoke passed\n")
