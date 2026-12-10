-- Smoke test: loads the Core and GoldDigger in TOC order against a stubbed
-- WoW API with fake loot messages, item info and (for a part) a fake
-- Auctionator API and drives /gd, a Session
-- (start, looted money, looted items, pause, resume, a /reload, a logout and login, a second character,
-- stop), the Session window (its loot ticker of the Loot Burst, the compact bar), the Module Tab with the saved Sessions (list,
-- open, scroll, delete), the Ledger (two characters over several days: the
-- tiles, the 30-day chart and its tooltips, the share bars, the logged-in
-- character, the "N more" row) and /gd debug. Catches wiring
-- errors the pure tests cannot see.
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
local KNOWN_EVENTS = { PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, PLAYER_LOGOUT = true, ADDON_LOADED = true,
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
function Widget:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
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
for _, font in ipairs({ "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontHighlight",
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
local function enter(isReload)
  loadAddOn("../OmnyForever/", "OmnyForever") -- the Core first (## Dependencies)
  loadAddOn("", "OmnyForever_GoldDigger")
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
  for _, w in ipairs(widgets) do w.events = {} end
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
check(hub and hub:IsShown() and has(visibleTexts(hub), "NO SESSION") and has(visibleTexts(hub), "Ready to farm?")
  and not has(visibleTexts(hub), "Best Rate so far")
  and has(visibleTexts(hub), "/gd start \194\183 /gd pause \194\183 /gd resume \194\183 /gd stop")
  and has(visibleTexts(hub), "No saved Sessions yet. Stop a Session and it is listed here."),
  "/gd opens the Hub on the GoldDigger tab: the card says there is no Session (no best Rate: none saved), the commands")
local function hubButton(text)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.label and w.label.text == text and w:IsVisible() and isInside(w, hub) then return w end
  end
end
-- The Session card of the open tab; the first part of a texture's or a text's colour.
local function theCard()
  for _, w in ipairs(widgets) do
    if rawget(w, "card") and isInside(w, hub) then return w.card end
  end
end
local ACCENT, DIM, TRACK, ON_ACCENT = 0.722, 0.541, 0.208, 0.067
local function tint(w) return w.color and w.color[1] end
local function textTint(w) return w.textColor and w.textColor[1] end
check(tint(theCard().stripe) == TRACK and tint(theCard().dot) == DIM and textTint(theCard().state) == DIM
  and textTint(hubButton("Start Session").label) == ON_ACCENT and not hubButton("Pause") and not hubButton("Stop"),
  "without a Session the card's stripe and square are grey, Start Session is filled (dark label), no Pause or Stop")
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
    if line:IsVisible() then shown[#shown + 1] = { name = line.name.text, value = line.value.text, alpha = line:GetAlpha() } end
  end
  return shown
end
check(#ticker() == 0 and not window.rule:IsShown() and window.sizeW == 190 and window.sizeH == 108,
  "no Haul yet: the ticker's rule and lines are hidden, the window is as tall as D1 (190 x 108)")
check(not hubButton("Start Session") and not has(visibleTexts(hub), "Ready to farm?")
  and has(visibleTexts(hub), "SESSION RUNNING \194\183 Felwood") and theCard().rate.text == "0|cffeda55fc|r"
  and has(visibleTexts(hub), "TIME") and has(visibleTexts(hub), "HAUL") and has(visibleTexts(hub), "ITEMS")
  and theCard().items.text == "0" and hubButton("Pause") and hubButton("Stop")
  and tint(theCard().stripe) == ACCENT and tint(theCard().dot) == ACCENT and textTint(theCard().state) == ACCENT,
  "the tab's card shows the running Session instead of Start: accent stripe, state line, Rate, Time / Haul / Items, Pause, Stop")
check(theCard().rate.template == "GameFontHighlightHuge" and window.rate.template == "GameFontHighlightLarge",
  "the Rate is the big number: GameFontHighlightHuge on the card, GameFontHighlightLarge in the window")
check(has(gd("start"), "already exists") and current() == s, "/gd start with a Session says one exists")

loot("Ihr erhaltet Beute: 1 Gold, 2 Silber, 3 Kupfer")
check(s.money == 10203, "the player's looted money goes into the Haul")
loot("Euer Anteil an der Beute: 50 Kupfer")
check(s.money == 10253, "the player's share of a group's money goes into the Haul")
local lines = ticker()
check(#lines == 1 and lines[1].name == "Money" and lines[1].value == "+1|cffffd100g|r 2|cffc7c7cfs|r 53|cffeda55fc|r"
  and textTint(window.ticker[1].name) == DIM and window.rule:IsShown() and window.sizeH == 108 + 10 + 14,
  "money looted within seconds is one Loot Burst: one \"Money\" line (dim) with the sum below the rule; the window grows by it")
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
check(s.state == "paused" and tint(window.dot) == DIM and textTint(window.zone) == DIM and has(windowTexts(), "Resume"),
  "the window's Pause button pauses the Session (square and zone dim) and becomes Resume")
loot("Ihr erhaltet Beute: 9 Gold")
wallClock = wallClock + 600
tick(1)
check(s.money == 10253 and has(windowTexts(), "30:00"), "while paused neither money nor time counts")
GoldDiggerSessionWindow.pause:Click()
check(s.state == "running" and has(windowTexts(), "Pause"), "the Resume button resumes it")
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
  and window.sizeH == 108 + 10 + 3 * 14 and #s.recent == 3,
  "loot after a pause is a new Loot Burst: one line per item (\"x5\" for both stacks), the most valuable first, lower lines fainter")
tick(1)
check(has(windowTexts(), "1|cffffd100g|r 22|cffc7c7cfs|r 60|cffeda55fc|r"),
  "the window's Haul is the looted money plus the Item Values")
-- 1g 2s 53c money and 20s 7c of vendor-valued items: two parts, 1px apart.
check(window.split.widths.money == 144 and window.split.widths.vendor == 29 and window.split.widths.auction == 0
  and window.split.parts.money:IsShown() and not window.split.parts.auction:IsShown() and not window.split.track:IsShown(),
  "the window's split bar (174 px) shows money and vendor-valued items by their share, no auction part")
check(theCard().haul.text == "1|cffffd100g|r 22|cffc7c7cfs|r 60|cffeda55fc|r" and theCard().items.text == "7"
  and theCard().time.text == "30:00" and theCard().split.widths.money == 390 and theCard().split.widths.vendor == 77
  and theCard().split.legend.money.text == "Money 1|cffffd100g|r 2|cffc7c7cfs|r 53|cffeda55fc|r"
  and theCard().split.legend.vendor.text == "Vendor 20|cffc7c7cfs|r 7|cffeda55fc|r"
  and theCard().split.legend.auction.text == "Auction 0|cffeda55fc|r",
  "the card shows Time, Haul and the item count (every looted item), the split bar (468 px) and its legend")
hubButton("Pause"):Click()
check(s.state == "paused" and has(visibleTexts(hub), "SESSION PAUSED \194\183 Felwood") and tint(theCard().stripe) == TRACK
  and tint(theCard().dot) == DIM and textTint(theCard().state) == DIM and hubButton("Resume") and has(windowTexts(), "Resume"),
  "the card's Pause button pauses the Session: grey stripe, dim state line, Resume (in the window too)")
hubButton("Resume"):Click()
check(s.state == "running" and hubButton("Pause") and tint(theCard().stripe) == ACCENT, "the card's Resume button resumes it")
fireEvent("CHAT_MSG_LOOT", "Bonk bekommt Beute: " .. itemLink(14047) .. "x20.")
fireEvent("CHAT_MSG_LOOT", "Ihr bekommt den Gegenstand: " .. itemLink(14047) .. "x20.") -- a quest reward, a bought item
fireEvent("CHAT_MSG_LOOT", "Ihr stellt her: " .. itemLink(14047) .. ".") -- crafted
fireEvent("CHAT_MSG_LOOT", SECRET)
check(#s.items == 3 and held(s, 14047).count == 5,
  "another player's loot, a quest reward or bought item, a crafted item and a secret message are not counted")
check(has(gd("debug"), "last own item message = " .. itemLink(14047) .. " x1, item 14047, created, value 4s (vendor), not counted: no loot (created)"),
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
check(has(gd("debug"), "last own item message = " .. itemLink(14047) .. " x1, item 14047, loot, value 4s (vendor), counted")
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
check(s.state == "paused" and tint(bar.stripe) == TRACK and tint(bar.dot) == DIM and bar.pause.label.text == ">",
  "the bar's II pauses the Session: stripe and square grey, the button says >")
bar.pause:Click()
check(s.state == "running" and tint(bar.stripe) == ACCENT and bar.pause.label.text == "II", "> resumes it")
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
check(has(visibleTexts(hub), "1 \194\183 total 1|cffffd100g|r 36|cffc7c7cfs|r 7|cffeda55fc|r") and hubButton("Start Session") ~= nil,
  "the tab counts the saved Session with the total of the Hauls and offers Start again")
check(has(visibleTexts(hub), "Best Rate so far: 2|cffffd100g|r 55|cffc7c7cfs|r 13|cffeda55fc|r / h in Felwood"),
  "the card names the best Rate of the saved Sessions and its zone")
gd("start")
check(#ticker() == 0 and GoldDiggerSessionWindow.sizeH == 108 and GoldDiggerDB.saved[1].recent == nil,
  "a new Session's window has no ticker; the saved Session keeps no Haul events")
GoldDiggerSessionWindow.stop:Click()
check(#GoldDiggerDB.saved == 2 and current() == nil and not windowShown(), "the window's Stop button stops and saves too")
check(has(visibleTexts(hub), "Best Rate so far: 2|cffffd100g|r 55|cffc7c7cfs|r 13|cffeda55fc|r / h in Felwood"),
  "a saved Session without a Rate does not change the best Rate")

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

-- A text without colour codes and links (as the player reads it).
local function plain(text)
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))
end
-- What the game's tooltip was last given: its title and lines.
local tooltip = {}
GameTooltip.SetText = function(_, text) tooltip = { title = text, lines = {} } end
GameTooltip.AddLine = function(_, text) tooltip.lines[#tooltip.lines + 1] = plain(text) end

-- The Ledger: each character's gold per day, in the tab's right column.
-- The Ledger column of the open tab, and its texts top to bottom, without colours.
local function theLedger()
  local panel
  for _, w in ipairs(widgets) do
    if rawget(w, "ledger") and isInside(w, hub) then panel = w.ledger end
  end
  return panel
end
local function ledgerTexts()
  local texts = visibleTexts(theLedger())
  for i, text in ipairs(texts) do texts[i] = text:gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "") end
  return table.concat(texts, " | ")
end
-- The chart's bars as "day:height" for those shown (day 30 is today), and a bar's colour.
local function chartBars()
  local shown = {}
  for i, bar in ipairs(theLedger().bars) do
    if bar:IsShown() then shown[#shown + 1] = i .. ":" .. bar.height end
  end
  return table.concat(shown, " ")
end
local function barTint(i) return tint(theLedger().bars[i]) end
-- The mouse over the chart's day i: the tooltip's title and lines.
local function dayTooltip(i)
  tooltip = {}
  local hit = theLedger().bars[i].hit
  hit.scripts.OnEnter(hit)
  return (tooltip.title or "") .. " | " .. table.concat(tooltip.lines or {}, " | ")
end
-- The character rows shown: name, its colour's first part and its share bar's width.
local function characterRows()
  local rows = {}
  for _, row in ipairs(theLedger().characters) do
    if row:IsShown() then rows[#rows + 1] = row.name.text .. "/" .. textTint(row.name) .. "/" .. row.shareWidth end
  end
  return table.concat(rows, ", ")
end
local GAIN, LOSS, DOWN = 0.243, 0.353, 0.95 -- muted accent, muted red, the full loss red
local TEXT = 0.937
local function dateOn(day) return os.date("%Y-%m-%d", wallClock - (dayNow() - day) * 86400) end

local firstDay = dayNow()
check(GoldDiggerDB.ledger.version == 1 and kept("Omny Bonk").first == 1000000
  and kept("Omny Bonk").days[firstDay] == 1000000 and kept("Hunty Bonk").days[firstDay] == 250000,
  "each character's gold was recorded for the day at its login (the Ledger is versioned)")
gd("")
check(ledgerTexts() == "Ledger | TOTAL \194\183 2 CHARACTERS | 125g | Today | 0c | 7 days | 0c | 30 days | 0c"
  .. " | 30 days ago | today | Characters | Omny Bonk | 100g | Hunty Bonk | 25g"
  and theLedger().total.template == "GameFontHighlightHuge",
  "the tab shows the Ledger: the total big, the three tiles with no change yet, the chart's axis, the characters by gold")
check(chartBars() == "" and characterRows() == "Omny Bonk/" .. ACCENT .. "/258, Hunty Bonk/" .. TEXT .. "/65",
  "no bar for a day without change; the logged-in character is accent, the share bars follow the richest one's gold")
local left, fits = 0, true
for _, bar in ipairs(theLedger().bars) do
  fits = fits and bar.left >= left and (bar.width == 6 or bar.width == 7)
  left = bar.left + bar.width + 2
end
check(#theLedger().bars == 30 and fits and left - 2 == 258, "30 bars of 6 or 7 px, 2 px apart, fill the column's 258 px")
setGold(940000)
check(kept("Omny Bonk").days[firstDay] == 940000 and kept("Omny Bonk").first == 1000000
  and ledgerTexts():find("125g", 1, true) == nil and theLedger().total.text:find("119", 1, true) == 1
  and ledgerTexts():find("Today | -6g | 7 days | -6g | 30 days | -6g", 1, true) ~= nil
  and textTint(theLedger().changes[1]) == DOWN and characterRows() == "Omny Bonk/" .. ACCENT .. "/258, Hunty Bonk/" .. TEXT .. "/69",
  "a change of the gold is recorded at once (the last value of the day) and shown in the tiles, a loss red")
check(chartBars() == "30:46" and barTint(30) == DOWN and dayTooltip(30) == dateOn(firstDay) .. "  (today) | -6g",
  "today's loss is the chart's full-height bar in the full red; its tooltip names the date and the change")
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
check(ledgerTexts():find("Today | +20g | 7 days | +14g | 30 days | +14g", 1, true) ~= nil
  and theLedger().total.text:find("139", 1, true) == 1
  and characterRows() == "Omny Bonk/" .. TEXT .. "/258, Hunty Bonk/" .. ACCENT .. "/124",
  "today counts against the last value before today, a character not logged in keeps its last gold; the mark moved")
check(chartBars() == "28:14 30:46" and barTint(28) == LOSS and barTint(30) == ACCENT
  and dayTooltip(29) == dateOn(firstDay + 1) .. " | No character played"
  and dayTooltip(28) == dateOn(firstDay) .. " | -6g",
  "the chart: today's gain in the accent, the loss two days ago muted red and smaller, nothing on the day between")

-- Nine days without a login, then the first character again, richer.
goldOf["Omny Bonk"] = 1500000
relog(9 * 86400, "Omny Bonk")
gd("")
hub = OmnyForeverHub
check(ledgerTexts():find("Today | +56g | 7 days | +56g | 30 days | +70g", 1, true) ~= nil
  and theLedger().total.text:find("195", 1, true) == 1
  and characterRows() == "Omny Bonk/" .. ACCENT .. "/258, Hunty Bonk/" .. TEXT .. "/77",
  "after days without a login: 7 days count against the last value before them, 30 days from the first values")
check(chartBars() == "19:5 21:16 30:46" and barTint(19) == LOSS and barTint(21) == GAIN and barTint(30) == ACCENT
  and dayTooltip(21) == dateOn(firstDay + 2) .. " | +20g" and dayTooltip(25) == dateOn(firstDay + 6) .. " | No character played",
  "the chart over 30 days: gains and losses scaled to the largest, empty days without a bar, a tooltip on every day")
GameFontHighlightHuge = nil -- a client without that font: the tab is built anew after the /reload
reload()
gd("")
hub = OmnyForeverHub
check(theCard().rate.template == "GameFontHighlightLarge" and theLedger().total.template == "GameFontHighlightLarge",
  "without GameFontHighlightHuge the card's Rate and the Ledger's total fall back to GameFontHighlightLarge")
GameFontHighlightHuge = {}
dump = gd("debug")
check(has(dump, "Ledger: gold = 1500000 copper, character = Omny Bonk, day = " .. (firstDay + 11))
  and has(dump, "recorded for the character = 1500000 copper, total = 195g, characters = 2")
  and ledgerTexts():find("195g | Today | +56g", 1, true) ~= nil, "the Ledger survives a /reload; /gd debug prints the gold read")

-- A client that does not know the gold yet when the character enters the world says 0.
goldOf["Cid Bonk"] = 0
relog(0, "Cid Bonk")
check(kept("Cid Bonk") == nil, "a 0 right after entering the world is not recorded")
goldOf["Cid Bonk"] = 70000
runTimers()
check(kept("Cid Bonk").first == 70000 and kept("Cid Bonk").days[firstDay + 11] == 70000,
  "the gold is read once more a moment later and recorded then")
-- More characters than the Ledger column has rows for (10): the poorest are summed in the last one.
for i = 1, 10 do
  GoldDiggerDB.ledger.characters["Alt" .. i .. " Bonk"] = { first = i * 1000, days = { [firstDay] = i * 1000 } }
end
gd("")
hub = OmnyForeverHub
check(characterRows() == "Omny Bonk/" .. TEXT .. "/258, Hunty Bonk/" .. TEXT .. "/77, Cid Bonk/" .. ACCENT .. "/12"
  .. ", Alt10 Bonk/" .. TEXT .. "/2, Alt9 Bonk/" .. TEXT .. "/2, Alt8 Bonk/" .. TEXT .. "/2"
  .. ", Alt7 Bonk/" .. TEXT .. "/2, Alt6 Bonk/" .. TEXT .. "/2, Alt5 Bonk/" .. TEXT .. "/2, 4 more/" .. DIM .. "/0"
  and ledgerTexts():find("TOTAL \194\183 13 CHARACTERS", 1, true) ~= nil and ledgerTexts():find("4 more | 1g", 1, true) ~= nil,
  "13 characters: nine rows and the four poorest summed in a dim tenth row without a share bar")
for i = 1, 10 do GoldDiggerDB.ledger.characters["Alt" .. i .. " Bonk"] = nil end
tick(1)
check(characterRows() == "Omny Bonk/" .. TEXT .. "/258, Hunty Bonk/" .. TEXT .. "/77, Cid Bonk/" .. ACCENT .. "/12",
  "fewer characters again: the rows left over are hidden")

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
-- The visible rows of the list that have the field `field` ("date": a
-- Session's row, "haulSplit": the opened one's split bar, "count": an item's row), top to bottom, and a row's texts.
local function listRows(field)
  local rows = {}
  for _, w in ipairs(widgets) do
    if rawget(w, field) ~= nil and w.kind ~= "FontString" and w:IsVisible() and isInside(w, hub) then rows[#rows + 1] = w end
  end
  return rows
end
local function rowText(row)
  local texts = visibleTexts(row)
  for i, text in ipairs(texts) do texts[i] = plain(text) end
  return table.concat(texts, " | ")
end
local function hubTexts()
  local texts = visibleTexts(hub)
  for i, text in ipairs(texts) do texts[i] = plain(text) end
  return texts
end
local function dateOf(t) return os.date("%Y-%m-%d %H:%M", t) end
local function shortDate(t) return os.date("%d.%m. %H:%M", t) end -- this year: no year
-- The header's sortable labels ("date", "haul", "rate") of the open tab.
local function theHeaders()
  for _, w in ipairs(widgets) do
    if rawget(w, "headers") and isInside(w, hub) then return w.headers end
  end
end
local function headerText(by) return theHeaders()[by].label.text end
local function zonesOf(rows)
  local names = {}
  for i, row in ipairs(rows) do names[i] = row.zone.text .. "/" .. row.time.text end
  return table.concat(names, ", ")
end

-- Four saved Sessions: S1 Felwood (Omny, the first, 32:00), the empty one
-- (Omny, Tanaris), the long one (Omny, Tanaris, started at the same second
-- as the empty one, saved after it) and Hunty's (Tanaris, started between).
local sessionRows = listRows("date")
check(#sessionRows == 4 and has(hubTexts(), "4 \194\183 total 10g 29s 14c") and not has(hubTexts(), "No saved Sessions yet"),
  "the tab lists the four saved Sessions; the heading counts them and adds up their Hauls")
check(has(hubTexts(), "ZONE") and headerText("date") == "DATE v" and headerText("haul") == "HAUL" and has(hubTexts(), "TIME")
  and headerText("rate") == "RATE / H" and textTint(theHeaders().date.label) == ACCENT and textTint(theHeaders().haul.label) == 0.361,
  "a header names the columns; Date is the active order (accent, v), the others faint")
check(zonesOf(sessionRows) == "Tanaris/0:00, Tanaris/0:00, Tanaris/10:00, Felwood/32:00"
  and sessionRows[1].entry.session == GoldDiggerDB.saved[3] and sessionRows[2].entry.session == GoldDiggerDB.saved[2],
  "sorted by date, the latest started on top (of two started in the same second the one saved later)")
check(rowText(sessionRows[4]) == "+ | Best | Felwood | " .. shortDate(1765270800) .. " | 32:00 | 1g 36s 7c | 2g 55s 13c | x",
  "a row is one line: mark, the Best tag, zone, date (no year in this year), time, Haul, Rate, x")
check(rowText(sessionRows[3]) == "+ | Tanaris | " .. shortDate(huntyStart) .. " | 10:00 | 70c | 4s 20c | x"
  and not sessionRows[3].best:IsShown() and not sessionRows[1].best:IsShown(),
  "the character is no column; only the best Session has the Best tag")
check(sessionRows[4].rateWidth == 96 and sessionRows[3].rateWidth == 2 and sessionRows[1].rateWidth == 0
  and sessionRows[4].rateBar:IsShown() and not sessionRows[1].rateBar:IsShown(),
  "the Rate's bar is as wide as its share of the best Rate (none without a Rate)")
check(tint(sessionRows[1].fill) == 0.063 and tint(sessionRows[2].fill) == 0.078 and tint(sessionRows[3].fill) == 0.063
  and not sessionRows[1].stripe:IsShown(), "even rows are a little lighter")
sessionRows[3].scripts.OnEnter(sessionRows[3])
check(tooltip.title == "Tanaris" and table.concat(tooltip.lines, " | ") == "Hunty Bonk | Started " .. dateOf(huntyStart)
  .. " | Time 10:00 | Haul 70c | Rate 4s 20c / h", "the mouse over a row names character, start, time, Haul and Rate")
check(#listRows("count") == 0, "no Session is open at first")

-- The headers sort; a second click turns the order round; the order is kept.
theHeaders().haul:Click()
sessionRows = listRows("date")
check(zonesOf(sessionRows) == "Tanaris/0:00, Felwood/32:00, Tanaris/10:00, Tanaris/0:00" and sessionRows[1].entry.session == GoldDiggerDB.saved[3]
  and headerText("haul") == "HAUL v" and headerText("date") == "DATE" and textTint(theHeaders().haul.label) == ACCENT
  and textTint(theHeaders().date.label) == 0.361, "a click on Haul sorts by it, the biggest first")
theHeaders().haul:Click()
sessionRows = listRows("date")
check(zonesOf(sessionRows) == "Tanaris/0:00, Tanaris/10:00, Felwood/32:00, Tanaris/0:00" and sessionRows[1].entry.session == GoldDiggerDB.saved[2]
  and headerText("haul") == "HAUL ^", "a second click turns the order round (^)")
theHeaders().rate:Click()
sessionRows = listRows("date")
check(zonesOf(sessionRows) == "Felwood/32:00, Tanaris/10:00, Tanaris/0:00, Tanaris/0:00" and sessionRows[3].entry.session == GoldDiggerDB.saved[3]
  and headerText("rate") == "RATE / H v" and headerText("haul") == "HAUL", "a click on Rate sorts by it, the highest first")
check(tint(sessionRows[2].fill) == 0.078, "the zebra follows the rows' order")
reload()
gd("")
hub = OmnyForeverHub
sessionRows = listRows("date")
check(GoldDiggerDB.sort.by == "rate" and GoldDiggerDB.sort.reversed == false and headerText("rate") == "RATE / H v"
  and zonesOf(sessionRows) == "Felwood/32:00, Tanaris/10:00, Tanaris/0:00, Tanaris/0:00",
  "the order is kept in GoldDiggerDB.sort and is the same after a /reload")
theHeaders().date:Click()
sessionRows = listRows("date")
check(headerText("date") == "DATE v" and zonesOf(sessionRows) == "Tanaris/0:00, Tanaris/0:00, Tanaris/10:00, Felwood/32:00",
  "a click on Date sorts by date again, the latest first")

-- A click opens a Session: the split bar of its Haul and its items, the most valuable first.
-- The list is 269 px high below the header: four Session rows (26 px each
-- with the gap), the split bar (36) and six item rows (20) fit.
_G.C_Item = { GetItemIconByID = function(id) return "icon:" .. id end }
local list
for _, w in ipairs(widgets) do if rawget(w, "list") and isInside(w, hub) then list = w.list end end
sessionRows[4]:Click()
-- The split bar of the open Session, as the tab shows it: its legend and widths.
local function theSplit()
  local rows = listRows("haulSplit")
  if #rows ~= 1 then return nil end
  local bar = rows[1].haulSplit
  return plain(bar.legend.money.text) .. ", " .. plain(bar.legend.vendor.text) .. ", " .. plain(bar.legend.auction.text), bar.widths
end
local legend, widths = theSplit()
check(legend == "Money 1g 3s, Vendor 33s 7c, Auction 0c" and widths.money == 335 and widths.vendor == 108 and widths.auction == 0,
  "an opened Session shows its Haul as the split bar with its legend (444 px)")
local itemRows = listRows("count")
check(#itemRows == 6 and not has(hubTexts(), "scroll for more") and rowText(itemRows[1]) == "[Runenstoff] | x6 | Vendor | 24s"
  and rowText(itemRows[2]) == "[Gromsblut] | x2 | Vendor | 5s" and rowText(itemRows[5]) == "[Angeschlagene Klaue] | x1 | Vendor | 7c"
  and rowText(itemRows[6]) == "[Reliktkastenschl\195\188ssel] | x1 | Vendor | 0c",
  "and its items: name, count, price source tag, Item Value, sorted by value")
check(itemRows[1].name.text:find("|cffffffff", 1, true) == 1 and itemRows[1].icon.icon.texture == "icon:14047"
  and textTint(itemRows[1].source.text) == 0.78,
  "each item row has the item's icon, its name in the link's quality colour, a grey Vendor tag")
local tooltipLink
GameTooltip.SetHyperlink = function(_, link) tooltipLink = link end
itemRows[1].scripts.OnEnter(itemRows[1])
check(tooltipLink == itemLink(14047), "the mouse over an item row shows the item's tooltip")
check(rowText(sessionRows[4]):sub(1, 1) == "-" and sessionRows[4].stripe:IsShown() and tint(sessionRows[4].fill) == 0.110
  and textTint(sessionRows[4].zone) == ACCENT, "the open Session's row is marked, tinted, with the accent stripe and zone")
sessionRows[4]:Click()
check(#listRows("count") == 0 and rowText(sessionRows[4]):sub(1, 1) == "+" and not sessionRows[4].stripe:IsShown(),
  "a second click closes it")
sessionRows[3]:Click()
itemRows = listRows("count")
check(#itemRows == 1 and rowText(itemRows[1]) == "[Dunkle Rune] | x1 | ? | ?" and textTint(itemRows[1].value) == 0.361
  and theSplit() == "Money 70c, Vendor 0c, Auction 0c",
  "an item the client did not know is listed with a faint ? as tag and value")
itemLoaded(20520, { name = "Dunkle Rune", quality = 1, sellPrice = 50 })
check(rowText(listRows("count")[1]) == "[Dunkle Rune] | x1 | Vendor | 50c" and rowText(sessionRows[3]):find("| 1s 20c |", 1, true) ~= nil,
  "and valued in the saved Session once the client knows it")

-- The Session with items at both price sources is longer than the list: the mouse wheel scrolls.
sessionRows[1]:Click()
itemRows = listRows("count")
check(#itemRows == 9 and #listRows("date") == 3 and rowText(itemRows[1]) == "[Lebende Essenz] | x2 | AH | 8g"
  and textTint(itemRows[1].source.text) == 0.549, "opening another Session closes the first; its nine items are in view")
legend = theSplit()
check(legend == "Money 0c, Vendor 42s 7c, Auction 8g 50s 30c"
  and rowText(itemRows[2]) == "[Runenstoff] | x3 | AH | 50s" and rowText(itemRows[3]) == "[Arkanistengurt] | x1 | Vendor | 25s"
  and rowText(itemRows[5]) == "[Runenstoff] | x1 | Vendor | 4s" and rowText(itemRows[7]) == "[Angeschlagene Klaue] | x1 | AH | 30c"
  and rowText(itemRows[8]) == "[Angeschlagene Klaue] | x1 | Vendor | 7c",
  "the same item at both price sources has two rows; the split adds each to its part")
check(has(hubTexts(), "4 \194\183 total 10g 29s 64c  -  scroll for more"), "a list longer than the page says so")
list.scripts.OnMouseWheel(list, -1)
check(#listRows("date") == 3 and #listRows("count") == 9 and #listRows("haulSplit") == 0
  and listRows("date")[3].entry.session == GoldDiggerDB.saved[1], "the mouse wheel scrolls the list down, to its last row")
itemRows = listRows("count")
itemRows[1].scripts.OnMouseWheel(itemRows[1], -1)
check(#listRows("date") == 3 and #listRows("count") == 9 and #listRows("haulSplit") == 0,
  "over a row too; at the end it scrolls no further")
itemRows[1].scripts.OnMouseWheel(itemRows[1], 1)
check(#listRows("haulSplit") == 1 and listRows("date")[1].entry.session == GoldDiggerDB.saved[3], "and back up")

-- Scrolled down, another Session is opened: the clicked row stays in view,
-- though the long one above it closes.
list.scripts.OnMouseWheel(list, -1)
listRows("date")[1]:Click() -- the empty one, the long one's row is scrolled away
sessionRows = listRows("date")
check(#sessionRows == 4 and rowText(sessionRows[2]):sub(1, 1) == "-" and has(hubTexts(), "No items looted.")
  and #listRows("count") == 0 and not has(hubTexts(), "scroll for more"),
  "opening a Session while scrolled keeps it in view; one without items says so")
sessionRows[1]:Click()
check(#listRows("count") == 9, "the long one is open again")

-- Delete: asks first.
local confirm
for _, w in ipairs(widgets) do if rawget(w, "confirm") and isInside(w, hub) then confirm = w.confirm end end
check(not confirm:IsVisible(), "no question before a delete is asked for")
list.scripts.OnMouseWheel(list, -1) -- the Sessions below the long one in view
sessionRows = listRows("date")
check(#sessionRows == 3 and sessionRows[1].entry.session == GoldDiggerDB.saved[2], "scrolled to the older Sessions")
sessionRows[1].delete:Click()
check(confirm:IsVisible() and has(hubTexts(), "Delete this saved Session?") and #GoldDiggerDB.saved == 4
  and plain(confirm.note.text):find("Tanaris: Omny Bonk, .-, Time 0:00, Haul 0c") ~= nil,
  "the x of a row asks before deleting, naming the Session")
confirm.cancel:Click()
check(not confirm:IsVisible() and #GoldDiggerDB.saved == 4 and #listRows("date") == 3, "Cancel deletes nothing")
sessionRows[1].delete:Click()
confirm.delete:Click()
check(not confirm:IsVisible() and #GoldDiggerDB.saved == 3 and #listRows("date") == 2 and has(hubTexts(), "3 \194\183 total 10g 29s 64c")
  and GoldDiggerDB.saved[1].zone == "Felwood" and #GoldDiggerDB.saved[2].items == 9 and GoldDiggerDB.saved[3].character == "Hunty Bonk",
  "Delete deletes that Session and no other")
check(#listRows("count") == 9, "the open Session stays open")
list.scripts.OnMouseWheel(list, 1)
listRows("date")[1].delete:Click()
confirm.delete:Click()
check(#GoldDiggerDB.saved == 2 and #listRows("date") == 2 and #listRows("count") == 0 and not has(hubTexts(), "scroll for more"),
  "deleting the open Session takes its items from the list")
reload()
gd("")
hub = OmnyForeverHub
sessionRows = listRows("date")
check(#sessionRows == 2 and sessionRows[1].zone.text == "Tanaris" and rowText(sessionRows[2]):find("| Best | Felwood |", 1, true) ~= nil
  and #listRows("count") == 0, "after a /reload the list shows what is left, closed")
_G.C_Item = nil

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
check(next(GoldDiggerDB.ledger.characters) == nil and ledgerTexts():find("No gold recorded yet.", 1, true) ~= nil,
  "without a character name no gold is recorded, and the Ledger says it is empty")
_G.date = function() error("no date") end
_G.UnitName = function() return "Omny Bonk" end
setGold(6)
tick(1)
check(next(GoldDiggerDB.ledger.characters) == nil and ledgerTexts():find("Today | - | 7 days | -", 1, true) ~= nil
  and chartBars() == "" and dayTooltip(30) == " | ",
  "a client without a date records nothing and shows no change, without an error")

gd("stop")
gd("")
check(rowText(listRows("date")[1]):find("Tanaris | no date | 0:00", 1, true) ~= nil,
  "a Session saved without a character name on a client without a date is listed all the same")

io.write("\nsmoke passed\n")
