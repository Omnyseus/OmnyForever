-- Smoke test: loads the Core and Arcade in TOC order against a stubbed WoW
-- API and drives them like a player would: the Module Tab, Practice vs Bot to
-- the end, Play again and Surrender, then real Duels over (fake) whispers
-- against "Bob", a second client running Arcade's pure Session with the
-- Practice driver: Bob's Challenge with the popup, /oa duel, declining,
-- Do not disturb, the lobby (party PING/PONG), /oa ping to oneself, /oa debug
-- and a logout during a Duel. Catches wiring errors the pure tests cannot see.
-- Run from the Module folder: luajit tests/smoke.lua

-- WoW API ----------------------------------------------------------------------

local chat = {}
local clock = 1000
_G.GetTime = function() return clock end
_G.time = function() return 1764964440 + math.floor(clock) end
_G.date = os.date
-- WoW Forever: UnitName gives the first name and the surname; whispers and
-- AddOn message senders use "First Surname" (no realms).
_G.UnitName = function(unit)
  if unit == "player" then return "Omny", "Bonk" end
  if unit == "party1" or unit == "target" then return "Bob", "Stone" end
end
_G.UnitNameUnmodified = UnitName
_G.UnitClass = function(unit)
  if unit == "player" then return "Paladin", "PALADIN", 2 end
  return "Mage", "MAGE", 8
end
local inGroup = false
_G.UnitExists = function(unit) return unit == "player" or unit == "target" or (unit == "party1" and inGroup) end
_G.UnitIsUnit = function(a, b) return a == b end
_G.UnitIsPlayer = function() return true end
_G.IsInGroup = function() return inGroup end
_G.IsInRaid = function() return false end
_G.GetNumGroupMembers = function() return inGroup and 2 or 0 end
local inCombat = false
_G.InCombatLockdown = function() return inCombat end
_G.UnitAffectingCombat = function() return inCombat end
_G.IsInInstance = function() return false, "none" end
_G.Ambiguate = function(name) return name end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}
_G.GameFontHighlightSmall = {}
local emotes, sounds = {}, {}
_G.DoEmote = function(token) emotes[#emotes + 1] = token end
_G.SOUNDKIT = { READY_CHECK = 8960, IG_ABILITY_PAGE_TURN = 836, RAID_WARNING = 8959, IG_QUEST_LIST_COMPLETE = 878,
  IG_QUEST_FAILED = 847, IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
_G.PlaySound = function(id) sounds[#sounds + 1] = id end
_G.RAID_CLASS_COLORS = { WARRIOR = { colorStr = "ffc69b6d" }, MAGE = { colorStr = "ff3fc7eb" },
  ROGUE = { colorStr = "fffff468" }, PALADIN = { colorStr = "fff48cba" } }
_G.CLASS_ICON_TCOORDS = { WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, ROGUE = { 0.5, 0.75, 0, 0.25 },
  PALADIN = { 0, 0.25, 0.5, 0.75 } }
_G.GameTooltip = setmetatable({}, { __index = function() return function() end end })

-- Timers (C_Timer.After), run by run(). Timers falling due together fire
-- newest first: the client does not keep their order either.
local timers = {}
_G.C_Timer = { After = function(seconds, fn) timers[#timers + 1] = { at = clock + seconds, fn = fn } end }

-- Events this client knows; registering any other one errors, as in WoW.
local KNOWN_EVENTS = { PLAYER_LOGIN = true, PLAYER_LOGOUT = true, PLAYER_ENTERING_WORLD = true, ADDON_LOADED = true,
  GROUP_ROSTER_UPDATE = true, CHAT_MSG_ADDON = true }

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
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:GetScript(name) return self.scripts[name] end
function Widget:Show()
  if self.shown then return end
  self.shown = true
  if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Widget:Hide() self.shown = false end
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
function Widget:AddMessage(m) self.messages = self.messages or {}; self.messages[#self.messages + 1] = m end
function Widget:Clear() self.messages = {} end
function Widget:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
_G.UIParent = newWidget("Frame")
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent)
  local w = newWidget(kind, parent)
  if name then _G[name] = w end
  return w
end
_G.UISpecialFrames, _G.tinsert = {}, table.insert
_G.C_AddOns = {
  GetNumAddOns = function() return 0 end,
  GetAddOnInfo = function() end, IsAddOnLoaded = function() end, GetAddOnDependencies = function() end,
}
local function fireEvent(event, ...)
  for _, f in ipairs(widgets) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end

-- Bob: a second client (Arcade's pure core in its own namespace) ------------------------

local function rng(seed)
  return function()
    seed = (seed * 1103515245 + 12345) % 2147483648
    return seed / 2147483648
  end
end
local bobNs = {}
for _, f in ipairs({ "Core/Rules.lua", "Core/Bot.lua", "Core/Hash.lua", "Core/Protocol.lua", "Core/Session.lua",
  "Core/Practice.lua" }) do
  assert(loadfile(f))("OmnyForever_Arcade", bobNs)
end
local mail = {} -- messages on their way: { at, fn }
local function deliver(fn) mail[#mail + 1] = { at = clock + 0.1, fn = fn } end
local bobOutbox = {}
local Bob = bobNs.Session.New({
  me = "Bob Stone", now = function() return clock end, random = rng(42), defaultClass = "MAGE",
  send = function(to, text)
    bobOutbox[#bobOutbox + 1] = text
    if to == "Omny Bonk" then deliver(function() fireEvent("CHAT_MSG_ADDON", "OmnyArcade", text, "WHISPER", "Bob Stone") end) end
  end,
})
local bobDriver = bobNs.Practice.New(Bob, rng(7))
local bobDrives = true

-- The client's AddOn messages.
local sent, prefixes = {}, {}
_G.C_ChatInfo = {
  RegisterAddonMessagePrefix = function(prefix) prefixes[prefix] = true; return true end,
  SendAddonMessage = function(prefix, text, channel, target)
    assert(prefixes[prefix], "prefix not registered")
    assert(#text <= 255, "message too long")
    assert(channel ~= "GUILD", "Arcade must never use GUILD")
    sent[#sent + 1] = { text = text, channel = channel, target = target }
    if channel == "WHISPER" and target == "Bob Stone" then
      deliver(function() Bob:Receive("Omny Bonk", text) end)
    elseif channel == "WHISPER" and target == "Omny Bonk" then
      deliver(function() fireEvent("CHAT_MSG_ADDON", prefix, text, "WHISPER", "Omny Bonk") end)
    elseif channel == "PARTY" then
      deliver(function() fireEvent("CHAT_MSG_ADDON", prefix, text, "PARTY", "Omny Bonk") end)
      if text:find("|PING") then
        deliver(function() fireEvent("CHAT_MSG_ADDON", prefix, "1|PONG|" .. (Bob:InDuel() and "busy" or "ready"), "WHISPER", "Bob Stone") end)
      end
    end
    return 0
  end,
}

-- Time: moves the clock in 0.1 s steps; runs timers, mail, OnUpdate scripts and Bob.
local function run(seconds)
  local stop = clock + seconds
  while clock < stop - 1e-9 do
    clock = clock + 0.1
    for _, list in ipairs({ timers, mail }) do
      local due = {}
      for i = #list, 1, -1 do if list[i].at <= clock then table.insert(due, 1, table.remove(list, i)) end end
      if list == timers then
        for i = #due, 1, -1 do due[i].fn() end
      else
        for _, t in ipairs(due) do t.fn() end
      end
    end
    for _, w in ipairs(widgets) do
      if w.scripts.OnUpdate and w:IsVisible() then w.scripts.OnUpdate(w, 0.1) end
    end
    Bob:Tick()
    if bobDrives then bobDriver:Tick(clock) end
  end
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
loadAddOn("../OmnyForever/", "OmnyForever")
local ns = loadAddOn("", "OmnyForever_Arcade")
fireEvent("PLAYER_LOGIN")
local App = ns.App

local function isInside(w, root)
  while w do if w == root then return true end; w = w.parent end
  return false
end
local function visibleTexts(root)
  local texts = {}
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w.text and w:IsVisible() and (not root or isInside(w, root)) then texts[#texts + 1] = w.text end
  end
  return texts
end
local function shows(root, text)
  for _, t in ipairs(visibleTexts(root)) do if t:find(text, 1, true) then return true end end
  return false
end
local function button(root, label)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.label and w.label.text == label and w:IsVisible() and isInside(w, root) then return w end
  end
end
local function check(cond, msg)
  if not cond then
    local said = {}
    for _, l in ipairs(chat) do said[#said + 1] = tostring(l) end
    error(msg .. "\n    visible: " .. table.concat(visibleTexts(nil), " | ") .. "\n    chat: " .. table.concat(said, " | "), 2)
  end
  io.write("  ok   ", msg, "\n")
end
local function said(text)
  for _, l in ipairs(chat) do if tostring(l):find(text, 1, true) then return true end end
  return false
end
local function oa(msg) chat = {}; SlashCmdList.OMNYARCADE(msg) end
local function window() return OmnyArcadeDuelWindow end
local function popup() return OmnyArcadeChallengePopup end

-- Plays the player's side through the Duel window: Ready, then the first
-- playable card of the hand whenever a Pick is due, until the Duel is over.
local function playThrough(maxSeconds)
  local s = App.session
  local spent = 0
  while s.phase ~= "over" and spent < maxSeconds do
    if s.phase == "class" and not s.mine.lock then
      local ready = button(window(), "Ready")
      if ready then ready:Click() end
    elseif s:CanPick() then
      for _, w in ipairs(widgets) do
        if w.playable and w:IsVisible() and isInside(w, window()) then w:Click(); break end
      end
    end
    run(0.5)
    spent = spent + 0.5
  end
end

io.write("Smoke\n")

local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "Arcade" and registered[1].tab and not registered[1].tooltip,
  "Arcade registers with the Core: a Module Tab, no Minimap Button tooltip section")
check(type(OmnyArcadeDB) == "table" and App.session and App.session.me == "Omny Bonk" and App.session.myClass == "PALADIN",
  "OmnyArcadeDB exists after login; the Session is the player's (full name with surname), the own class preselected")
check(prefixes.OmnyArcade, "the AddOn message prefix is registered")

oa("")
check(shows(nil, "CLASS DUEL") and shows(nil, "Join a party or raid to see players here.") and shows(nil, "No Duels yet"),
  "/oa opens the Arcade tab: play column (no group), Stats empty")
-- The page size: the tab fills its 838x489 page in the 840x560 Hub. Two
-- columns of 387 (16 px from the edges, 32 between): left Class Duel and the
-- Group (14 rows of 22, the mouse wheel over all of them), right the Stats
-- (15 rows of 18) and the settings, the last one 30 px above the page bottom.
local centred, groupRows, statsRows, wheels = nil, 0, 0, {}
local fontAt = {}
for _, w in ipairs(widgets) do
  if isInside(w, OmnyForeverHub) then
    if w.sizeW == 598 and w.sizeH == 333 then centred = w end
    if w.status and w.button and w.sizeW == 387 and w.sizeH == 22 then groupRows = groupRows + 1 end
    if w.left and w.right and w.bar and w.sizeW == 387 and w.sizeH == 18 then statsRows = statsRows + 1 end
    if w.scripts.OnMouseWheel then wheels[#wheels + 1] = w.sizeW .. "x" .. w.sizeH end
    if w.kind == "FontString" and w.points then fontAt[tostring(w.text)] = w.points[1] end
  end
end
local lastSwitchY
for _, w in ipairs(widgets) do
  if w.kind ~= "FontString" and w.label and w.label.text == "Auto-emotes (cheer, bow)" then lastSwitchY = w.points[1][3] end
end
check(OmnyForeverHub.sizeW == 840 and OmnyForeverHub.sizeH == 560 and not centred
  and fontAt["CLASS DUEL"][2] == 16 and fontAt["STATS"][2] == 435 and groupRows == 14 and statsRows == 15
  and table.concat(wheels, " ") == "387x308 387x270" and lastSwitchY and lastSwitchY >= -(489 - 30),
  "the 840x560 Hub: the tab fills the page, two columns spread over it, the Group list 14 rows tall")

-- Practice vs Bot ------------------------------------------------------------------------

oa("practice")
run(1)
check(window() and window():IsShown() and shows(window(), "Choose your class") and shows(window(), "Training Dummy"),
  "/oa practice opens the Duel window on the class pick against the Training Dummy")
playThrough(600)
local s = App.session
check(s.phase == "over" and (shows(window(), "VICTORY") or shows(window(), "DEFEAT") or shows(window(), "DRAW")),
  "a Practice Duel runs through the window to its end: " .. tostring(s.result) .. " after " .. tostring(s.duel and s.duel.round - 1) .. " Rounds")
local logBox
for _, w in ipairs(widgets) do if w.kind == "ScrollingMessageFrame" then logBox = w end end
local function logHas(text)
  for _, m in ipairs(logBox and logBox.messages or {}) do if m:find(text, 1, true) then return true end end
  return false
end
check(logHas("Both pick in secret") and logHas("Round 1 - ") and (logHas("hits you for") or logHas("Your ")),
  "the log explains the game and tells every Round in plain words")
check(shows(window(), "LAST ROUND"), "my panel shows the Last Round")
check(App.stats:Totals().games == 0 and #emotes == 0, "Practice does not count in the Stats and does no emotes")
button(window(), "Play again"):Click()
run(1)
check(s.phase == "class" and s.opponent == ns.Practice.BOT, "Play again starts a new Practice")
playThrough(0.5)
run(0.5)
check(shows(window(), "YOUR TURN") and shows(window(), "beats Control"),
  "a Round starts with YOUR TURN in the middle; every card says what it beats")
run(3.5)
check(shows(window(), "LOCKED IN") and shows(window(), "has locked in. Your move."), "the Dummy's hidden Pick shows as LOCKED IN")
button(window(), "Surrender"):Click()
check(shows(window(), "SURRENDER?"), "Surrender asks first")
button(window(), "Yes, surrender"):Click()
check(s.phase == "over" and s.result == "loss" and shows(window(), "DEFEAT") and shows(window(), "surrendered"),
  "Yes gives up: DEFEAT, the window stays to show it")
button(window(), "Close"):Click()
check(not window():IsShown() and s.phase == "idle", "Close closes the window")

-- A real Duel: Bob challenges ------------------------------------------------------------

bobDrives = false
Bob:Challenge("Omny Bonk")
run(0.5)
check(popup() and popup():IsShown() and shows(popup(), "challenges you to a Class Duel"), "Bob's Challenge opens the popup")
check(#sounds > 0, "with a sound")
button(popup(), "Accept"):Click()
run(0.5)
check(not popup():IsShown() and window():IsShown() and s.phase == "class" and s.seat == 2, "Accept: the Duel window, seat 2")
bobDrives = true
playThrough(900)
check(s.phase == "over" and Bob.phase == "over" and ns.Rules.Serialize(s.duel) == bobNs.Rules.Serialize(Bob.duel),
  "the Duel against Bob runs to the end over whispers; both clients agree: " .. tostring(s.result))
check(App.stats:Totals().games == 1 and OmnyArcadeDB.stats.recent[1].opponent == "Bob Stone", "the result goes into the Stats")
local wired = true
for _, m in ipairs(sent) do if m.channel == "WHISPER" and m.target ~= "Bob Stone" then wired = false end end
check(wired, "every Duel message is a whisper to Bob Stone")
button(window(), "Close"):Click()

-- /oa duel, then Surrender -----------------------------------------------------------------

run(Bob.SPAM_WINDOW or 0)
oa("duel bob  stone")
check(said("Challenge sent to Bob Stone."), "/oa duel bob  stone challenges Bob Stone (name written as the game does)")
run(1)
check(window():IsShown() and s.phase == "class" and s.seat == 1, "Bob accepts: the Duel starts, seat 1")
playThrough(3)
button(window(), "Surrender"):Click()
button(window(), "Yes, surrender"):Click()
run(0.5)
check(s.result == "loss" and Bob.result == "win" and App.stats:Totals().games == 2, "Surrender: Bob wins, counted")
button(window(), "Close"):Click()

-- Declining and Do not disturb ----------------------------------------------------------------

bobDrives = false
Bob:Close()
run(ns.Session.REMATCH_WINDOW) -- a fresh Challenge, not a rematch
Bob:Challenge("Omny Bonk")
run(0.5)
button(popup(), "Decline"):Click()
run(0.5)
check(not popup():IsShown() and Bob.phase == "idle", "Decline answers Bob, the popup closes")
run(61)
App.SetSetting("dnd", true)
Bob:Challenge("Omny Bonk")
run(0.5)
check(not popup():IsShown() and Bob.phase == "idle" and bobOutbox[#bobOutbox]:find("CHAL"), "Do not disturb declines at once")
App.SetSetting("dnd", false)

-- Lobby, ping, debug ------------------------------------------------------------------------

inGroup = true
fireEvent("GROUP_ROSTER_UPDATE")
oa("")
run(1)
App.AskGroup()
run(4)
check(shows(nil, "Bob Stone") and shows(nil, "Ready"), "the Arcade tab lists Bob Stone from the party as Ready (PING/PONG)")
oa("ping")
run(1)
check(said("Pong from Omny Bonk"), "/oa ping whispers oneself (full name) and hears the pong")
oa("debug")
check(said("registered = true") and said("last messages"), "/oa debug lists the prefix and the last messages")

-- Logout during a Duel -------------------------------------------------------------------------

bobDrives = true
run(61)
oa("duel")
run(1)
fireEvent("PLAYER_LOGOUT")
check(sent[#sent].text:find("|BYE|", 1, true) and sent[#sent].text:find("left", 1, true), "a logout or reload calls the Duel off")

io.write("\nsmoke passed\n")
