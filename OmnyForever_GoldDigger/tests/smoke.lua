-- Smoke test: loads the Core and GoldDigger in TOC order against a stubbed
-- WoW API with fake loot messages, item info and (for a part) a fake
-- Auctionator API and drives /gd, a Session
-- (start, looted money, looted items, pause, resume, a /reload, a logout and login, a second character,
-- stop), the Session window, the Module Tab, the Ledger (two characters over
-- several days) and /gd debug. Catches wiring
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
function Widget:SetText(text) self.text = text end
function Widget:GetText() return self.text end
function Widget:CreateTexture() return newWidget("Texture", self) end
function Widget:CreateFontString() return newWidget("FontString", self) end
function Widget:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
function Widget:ClearAllPoints() self.points = {} end
function Widget:GetPoint(i) return unpack((self.points or {})[i or 1] or {}) end
function Widget:SetHeight(h) self.height = h end
function Widget:GetHeight() return self.height end
function Widget:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
_G.UIParent = newWidget("Frame")
UIParent:SetHeight(768)
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent)
  local w = newWidget(kind, parent)
  if name then _G[name] = w end
  return w
end
_G.UISpecialFrames, _G.tinsert = {}, table.insert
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
check(hub and hub:IsShown() and has(visibleTexts(hub), "No Session") and has(visibleTexts(hub), "0 saved Sessions"),
  "/gd opens the Hub on the GoldDigger tab: no Session, none saved")
local function hubButton(text)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.label and w.label.text == text and w:IsVisible() and isInside(w, hub) then return w end
  end
end
check(has(gd("nonsense"), "/gd start"), "an unknown /gd command prints the commands")
check(has(gd("pause"), "No Session") and has(gd("stop"), "No Session") and next(GoldDiggerDB.current) == nil,
  "/gd pause and /gd stop without a Session say so")
loot("Ihr erhaltet Beute: 5 Silber")
check(next(GoldDiggerDB.current) == nil and #GoldDiggerDB.saved == 0, "money looted without a Session is not counted")

-- Start (the tab's button), looted money.
hubButton("Start Session"):Click()
local s = current()
check(s and s.state == "running" and s.character == "Omny Bonk" and s.zone == "Felwood" and s.startedAt == wallClock
  and s.money == 0, "Start Session starts the character's Session: running, with character, zone and start")
check(windowShown() and has(windowTexts(), "running") and has(windowTexts(), "0:00") and has(windowTexts(), "Pause"),
  "the Session window shows by itself: running, 0:00, a Pause button")
check(not hubButton("Start Session") and has(visibleTexts(hub), "Session running (Felwood)"),
  "the tab shows the running Session instead of the Start button")
check(has(gd("start"), "already exists") and current() == s, "/gd start with a Session says one exists")

loot("Ihr erhaltet Beute: 1 Gold, 2 Silber, 3 Kupfer")
check(s.money == 10203, "the player's looted money goes into the Haul")
loot("Euer Anteil an der Beute: 50 Kupfer")
check(s.money == 10253, "the player's share of a group's money goes into the Haul")
loot("Bonk erhält Beute: 9 Gold")
loot(SECRET)
check(s.money == 10253, "another player's money and a secret message are not counted, without an error")
wallClock = wallClock + 1800
tick(1)
check(has(windowTexts(), "30:00") and has(windowTexts(), "1|cffffd100g|r 2|cffc7c7cfs|r 53|cffeda55fc|r")
  and has(windowTexts(), "2|cffffd100g|r 5|cffc7c7cfs|r 6|cffeda55fc|r / h"),
  "half an hour later the window shows 30:00, the Haul and the Rate per hour")

-- Pause and resume (the window's button, /gd).
GoldDiggerSessionWindow.pause:Click()
check(s.state == "paused" and has(windowTexts(), "paused") and has(windowTexts(), "Resume"),
  "the window's Pause button pauses the Session and becomes Resume")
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
tick(1)
check(has(windowTexts(), "1|cffffd100g|r 22|cffc7c7cfs|r 60|cffeda55fc|r"),
  "the window's Haul is the looted money plus the Item Values")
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
check(held(s, 8846).count == 2 and held(s, 8846).value == nil
  and has(gd("debug"), "item 8846, loot, value unknown (not loaded), counted, valued once the client knows the item")
  and has(chat, "GET_ITEM_INFO_RECEIVED = registered, items waiting for their prices = 8846"),
  "an item the client does not know yet is held without a value; /gd debug says it waits")
fireEvent("GET_ITEM_INFO_RECEIVED", 14047, true) -- some other item loaded
check(held(s, 8846).value == nil, "another item's info changes nothing")
itemLoaded(8846, { name = "Gromsblut", quality = 1, sellPrice = 250 })
check(held(s, 8846).value == 500 and held(s, 8846).source == "vendor"
  and has(gd("debug"), "items waiting for their prices = none"), "it is valued once the client knows it")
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
itemLoaded(13463, { name = "Traumblatt", quality = 1, sellPrice = 300 })
check(held(s, 13463).value == 300, "and is valued once the client knows it")
check(GoldDiggerSessionWindow.points[1][1] == "TOPLEFT" and GoldDiggerSessionWindow.points[1][4] == 300,
  "the window is where it was dragged to")
fireEvent("PLAYER_ENTERING_WORLD", false, false) -- a loading screen (an instance portal)
check(s.state == "running", "a loading screen does not pause the Session")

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
check(s.state == "paused" and windowShown() and has(windowTexts(), "paused") and has(windowTexts(), "31:00")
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
check(has(visibleTexts(hub), "1 saved Session") and hubButton("Start Session") ~= nil,
  "the tab counts the saved Session and offers Start again")
gd("start")
GoldDiggerSessionWindow.stop:Click()
check(#GoldDiggerDB.saved == 2 and current() == nil and not windowShown(), "the window's Stop button stops and saves too")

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
_G.Auctionator = nil
gd("stop")
check(#GoldDiggerDB.saved == 3 and #GoldDiggerDB.saved[3].items == 9, "the Session is saved with its items at both price sources")

-- The Ledger: each character's gold per day, in the tab's right column.
-- The Ledger column's texts in the open tab, top to bottom, without colours.
local function ledgerTexts()
  local panel
  for _, w in ipairs(widgets) do
    if rawget(w, "ledger") and isInside(w, hub) then panel = w.ledger end
  end
  local texts = visibleTexts(panel)
  for i, text in ipairs(texts) do texts[i] = text:gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "") end
  return table.concat(texts, " | ")
end
local firstDay = dayNow()
check(GoldDiggerDB.ledger.version == 1 and kept("Omny Bonk").first == 1000000
  and kept("Omny Bonk").days[firstDay] == 1000000 and kept("Hunty Bonk").days[firstDay] == 250000,
  "each character's gold was recorded for the day at its login (the Ledger is versioned)")
gd("")
check(ledgerTexts() == "Ledger | Total | 125g | Today | 0c | 7 days | 0c | 30 days | 0c | Characters"
  .. " | Omny Bonk | 100g | Hunty Bonk | 25g",
  "the tab shows the Ledger: the total, no change yet, the characters by gold")
setGold(940000)
check(kept("Omny Bonk").days[firstDay] == 940000 and kept("Omny Bonk").first == 1000000
  and ledgerTexts() == "Ledger | Total | 119g | Today | -6g | 7 days | -6g | 30 days | -6g | Characters"
  .. " | Omny Bonk | 94g | Hunty Bonk | 25g",
  "a change of the gold is recorded at once (the last value of the day) and shown as the change")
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
check(ledgerTexts() == "Ledger | Total | 139g | Today | +20g | 7 days | +14g | 30 days | +14g | Characters"
  .. " | Omny Bonk | 94g | Hunty Bonk | 45g",
  "today counts against the last value before today, a character not logged in keeps its last gold")

-- Nine days without a login, then the first character again, richer.
goldOf["Omny Bonk"] = 1500000
relog(9 * 86400, "Omny Bonk")
gd("")
hub = OmnyForeverHub
check(ledgerTexts() == "Ledger | Total | 195g | Today | +56g | 7 days | +56g | 30 days | +70g | Characters"
  .. " | Omny Bonk | 150g | Hunty Bonk | 45g",
  "after days without a login: 7 days count against the last value before them, 30 days from the first values")
reload()
gd("")
hub = OmnyForeverHub
dump = gd("debug")
check(has(dump, "Ledger: gold = 1500000 copper, character = Omny Bonk, day = " .. (firstDay + 11))
  and has(dump, "recorded for the character = 1500000 copper, total = 195g, characters = 2")
  and ledgerTexts():find("Total | 195g | Today | +56g", 1, true) ~= nil, "the Ledger survives a /reload; /gd debug prints the gold read")

-- A client that does not know the gold yet when the character enters the world says 0.
goldOf["Cid Bonk"] = 0
relog(0, "Cid Bonk")
check(kept("Cid Bonk") == nil, "a 0 right after entering the world is not recorded")
goldOf["Cid Bonk"] = 70000
runTimers()
check(kept("Cid Bonk").first == 70000 and kept("Cid Bonk").days[firstDay + 11] == 70000,
  "the gold is read once more a moment later and recorded then")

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
check(next(GoldDiggerDB.ledger.characters) == nil and ledgerTexts():find("Today | - | 7 days | -", 1, true) ~= nil,
  "a client without a date records nothing and shows no change, without an error")

io.write("\nsmoke passed\n")
