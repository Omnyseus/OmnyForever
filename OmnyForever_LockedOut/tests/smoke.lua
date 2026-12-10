-- Smoke test: loads the Core and LockedOut in TOC order against a stubbed WoW
-- API and plays an evening: Stratholme entered (an Entry), a secret GUID, a
-- creature's GUID giving the instance ID, dying and walking back in (the same
-- Entry), a /reload inside, a reset and the same dungeon again (a new Entry), a
-- battleground (no Entry), an alt with its own count, the game's refusal,
-- time passing until the slots are free again, a client restart, /lo,
-- /lo debug and logging out inside. Then the Module Tab in the Hub: the empty
-- state, the list of Entries with its countdowns, Add Entry, Remove, the
-- other characters. Along the way the Minimap Button tooltip section (at 0, 3
-- and 5 Entries) and the chat warnings at 4/5 and 5/5, once per reached count,
-- with the correction when a warned Entry is taken back. Catches
-- wiring errors the pure tests cannot see.
-- Run from the Module folder: luajit tests/smoke.lua
-- `chat` is emptied before a check that reads it, `said` keeps every line.
local chat, said = {}, {}
local function say(line)
  chat[#chat + 1] = line
  said[#said + 1] = line
end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) say(m) end }
_G.print = function(...) say(table.concat({ ... }, " ")) end
_G.SlashCmdList = {}

-- The clock: 21:00 (UTC, as the stubbed date writes it). The server's clock
-- is the one read; the local one is off by a day to show it.
local clock = 20000 * 86400 + 21 * 3600
local T0 = clock
_G.GetServerTime = function() return clock end
_G.time = function() return clock + 86400 end
_G.date = function(_, t) return string.format("%02d:%02d", math.floor(t / 3600) % 24, math.floor(t / 60) % 60) end
_G.INSTANCE_RESET_SUCCESS = "%s has been reset."
_G.TRANSFER_ABORT_TOO_MANY_INSTANCES = "You have entered too many instances recently."

-- Secret values: reading them as a string or comparing them errors.
local SECRET = setmetatable({}, {
  __tostring = function() error("attempt to read a secret value") end,
  __concat = function() error("attempt to concatenate a secret value") end,
  __eq = function() error("attempt to compare a secret value") end,
  __index = function() error("attempt to index a secret value") end,
})
_G.issecretvalue = function(v) return rawequal(v, SECRET) end

-- Events this client knows: UI_INFO_MESSAGE is missing on purpose.
local KNOWN_EVENTS = {}
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
  "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE" }) do
  KNOWN_EVENTS[e] = true
end

-- Widgets ---------------------------------------------------------------------------

local widgets = {}
local Widget = {}
local function newWidget(kind, parent, name)
  local w = { kind = kind, parent = parent, name = name, shown = true, scripts = {}, events = {} }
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
local function inside(w, root)
  repeat w = w.parent until w == nil or w == root
  return w == root
end
-- Showing a frame shows its shown children too: their OnShow runs as in the client.
function Widget:Show()
  if self.shown then return end
  self.shown = true
  if self.scripts.OnShow then self.scripts.OnShow(self) end
  if not self:IsVisible() then return end
  for _, w in ipairs(widgets) do
    if w.scripts.OnShow and inside(w, self) and w:IsVisible() then w.scripts.OnShow(w) end
  end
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
function Widget:SetPoint(...) self.point = { ... } end
function Widget:ClearAllPoints() self.point = nil end
function Widget:GetPoint() if self.point then return unpack(self.point) end end
function Widget:CreateTexture() return newWidget("Texture", self) end
function Widget:CreateFontString() return newWidget("FontString", self) end
_G.UIParent = newWidget("Frame")
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent)
  local w = newWidget(kind, parent, name)
  if name then _G[name] = w end
  return w
end
_G.UISpecialFrames, _G.tinsert = {}, table.insert
local tooltip = {}
_G.GameTooltip = {
  SetOwner = function() tooltip = {} end, AddLine = function(_, text) tooltip[#tooltip + 1] = text end,
  Show = function() end, Hide = function() end,
}
_G.C_Timer = { After = function() end }
_G.C_AddOns = {
  GetNumAddOns = function() return 0 end,
  GetAddOnInfo = function() end, IsAddOnLoaded = function() end, GetAddOnDependencies = function() end,
}
local function fireEvent(event, ...)
  for _, f in ipairs(widgets) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end

-- The world ----------------------------------------------------------------------------

local playerName = "Omny"
local surname = "Bonk"
_G.UnitName = function(unit) if unit == "player" then return playerName, surname end end
local guids = {} -- unit -> GUID
_G.UnitGUID = function(unit) return guids[unit] end

local WORLD = { "Eastern Kingdoms", "none", 0, "", 0, 0, false, 0 }
local STRAT = { "Stratholme", "party", 1, "Normal", 5, 0, false, 329 }
local BRD = { "Blackrock Depths", "party", 1, "Normal", 5, 0, false, 230 }
local MC = { "Molten Core", "raid", 9, "40 Player", 40, 0, false, 409 }
local WSG = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }
local here = WORLD
_G.GetInstanceInfo = function() return unpack(here) end

-- A loading screen into `place`, `seconds` later.
local function zone(place, seconds)
  clock = clock + (seconds or 60)
  here = place
  guids = {}
  fireEvent("PLAYER_ENTERING_WORLD", false, false)
  fireEvent("ZONE_CHANGED_NEW_AREA")
end

-- Load ---------------------------------------------------------------------------------

local function loadAddOn(dir, addonName)
  local ns = {}
  for line in io.lines(dir .. addonName .. ".toc") do
    if line:match("%.lua%s*$") then
      assert(loadfile(dir .. (line:gsub("\\", "/"):gsub("%s+$", ""))))(addonName, ns)
    end
  end
  return ns
end
local function login(isInitialLogin)
  for _, w in ipairs(widgets) do if w ~= UIParent and w ~= Minimap then w.shown = false end end
  widgets = {}
  loadAddOn("../OmnyForever/", "OmnyForever")
  loadAddOn("", "OmnyForever_LockedOut")
  fireEvent("PLAYER_LOGIN")
  fireEvent("PLAYER_ENTERING_WORLD", isInitialLogin, not isInitialLogin)
end
local function reload()
  fireEvent("PLAYER_LOGOUT")
  login(false)
end

local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end
local function chatHas(text)
  for _, l in ipairs(chat) do if l:find(text, 1, true) then return true end end
end
-- How many chat lines so far hold `text`.
local function saidTimes(text)
  local times = 0
  for _, l in ipairs(said) do if l:find(text, 1, true) then times = times + 1 end end
  return times
end
local ONE_LEFT, LIMIT_REACHED = "one Free Slot left", "the Limit is reached"
-- The Minimap Button tooltip as it opens now, its lines joined by " | ".
local function minimapTooltip()
  OmnyForeverMinimapButton.scripts.OnEnter(OmnyForeverMinimapButton)
  return table.concat(tooltip, " | ")
end
local function debug()
  chat = {}
  SlashCmdList.LOCKEDOUT("debug")
end
local function entries(character) return LockedOutDB.characters[character or "Omny Bonk"].entries end
local function visibleText(text)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w:IsVisible() and w.text == text then return true end
  end
end

-- Whether a shown text starts with `text`.
local function visibleStart(text)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w:IsVisible() and type(w.text) == "string" and w.text:sub(1, #text) == text then
      return true
    end
  end
end
-- The shown buttons labelled `label`, top row first.
local function buttons(label)
  local found = {}
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w:IsVisible() and w.label and w.label.text == label then found[#found + 1] = w end
  end
  return found
end
local function click(button) button.scripts.OnClick(button) end
-- `seconds` pass in front of the open Hub: every shown frame's OnUpdate runs.
local function wait(seconds)
  clock = clock + seconds
  for _, w in ipairs(widgets) do
    if w.scripts.OnUpdate and w:IsVisible() then w.scripts.OnUpdate(w, seconds) end
  end
end

io.write("LockedOut smoke\n")

-- Login in the open world ---------------------------------------------------------------

login(true)
local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "LockedOut" and registered[1].name == "LockedOut"
  and math.abs(registered[1].accent[1] - 0.949) < 0.001 and type(registered[1].tab) == "function",
  "LockedOut registers with the Core: key, name, its coral red, a Module Tab")
check(minimapTooltip():find("| LockedOut | Instances 0/5 |   | Click", 1, true),
  "the Minimap Button tooltip has a LockedOut section; with no Entry it is the count alone")
check(type(LockedOutDB) == "table" and LockedOutDB.version == 1, "LockedOutDB exists after login, with its format version")
debug()
check(chatHas("Instances 0/5") and not chatHas("next free"), "/lo debug in the open world: Instances 0/5")
check(chatHas("character = Omny Bonk"), "/lo debug names the character with its surname")
check(chatHas("events the client does not know = UI_INFO_MESSAGE"),
  "an event the client does not know is not registered and /lo debug names it")

-- Stratholme ---------------------------------------------------------------------------

zone(STRAT)
local enteredAt = clock
check(#entries() == 1 and entries()[1].name == "Stratholme" and entries()[1].mapID == 329
  and entries()[1].entered == enteredAt, "entering Stratholme is an Entry, stored with the server's time")

guids.target = SECRET
fireEvent("PLAYER_TARGET_CHANGED")
check(entries()[1].instanceID == nil, "a secret GUID is not read")
debug()
check(chatHas("GUID target = secret"), "/lo debug says the target's GUID is secret")
check(chatHas("GetInstanceInfo = name=Stratholme, type=party, difficulty=1, difficultyName=Normal, maxPlayers=5,"
  .. " dynDifficulty=0, isDynamic=false, mapID=329"), "/lo debug prints GetInstanceInfo as read")

guids.target = "Player-4170-0123ABCD"
fireEvent("PLAYER_TARGET_CHANGED")
check(entries()[1].instanceID == nil, "a player's GUID says nothing about the instance")

guids.target = nil
guids.nameplate7 = "Creature-0-4170-329-14253-10440-00006B2F5A"
fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate7")
check(entries()[1].instanceID == "4170-14253", "a creature's GUID (a nameplate) gives the Entry its instance ID")
guids.mouseover = "Creature-0-4170-329-99999-10440-00006B2F5B"
fireEvent("UPDATE_MOUSEOVER_UNIT")
check(#entries() == 1 and entries()[1].instanceID == "4170-14253", "a second, different ID during the same stay changes nothing")
debug()
check(chatHas("GUID mouseover = Creature-0-4170-329-99999-10440-00006B2F5B -> map 329, instance ID 4170-99999"),
  "/lo debug prints a readable creature GUID with the instance ID in it")
check(chatHas("GUIDs read during this stay = nameplate7 Creature-0-4170-329-14253-10440-00006B2F5A"),
  "/lo debug lists the GUID the Module read")
check(chatHas("1. Stratholme (map 329, instance ID 4170-14253): entered 21:01, last left -, free 60:00 after leaving"),
  "/lo debug lists the Entry")
check(chatHas("Instances 1/5, next free in 60:00"), "/lo debug: Instances 1/5 and when the slot frees")

-- Death: out and back in --------------------------------------------------------------

zone(WORLD, 600)
check(entries()[1].left == clock, "leaving stores the time last left")
zone(STRAT, 120)
check(#entries() == 1, "walking back into the same instance is the same Entry")
guids.target = "Creature-0-4170-329-14253-10440-00006B2F5C"
fireEvent("PLAYER_TARGET_CHANGED")
check(#entries() == 1, "... and its instance ID confirms it")

reload()
check(#entries() == 1, "a /reload inside the instance does not count again")

-- Reset, in again ------------------------------------------------------------------------

zone(WORLD, 600)
fireEvent("CHAT_MSG_SYSTEM", "Stratholme has been reset.")
debug()
check(chatHas("last reset message = 'Stratholme has been reset.' (CHAT_MSG_SYSTEM, 21:23, count 1)"),
  "/lo debug shows the reset message with its event")
check(chatHas("reset seen since the last instance = true"), "/lo debug says a reset was seen")
reload()
zone(STRAT, 60)
check(#entries() == 2, "entering after a reset is a new Entry (the reset outlives a /reload)")
guids.target = "Creature-0-4170-329-14300-10440-00006B2F5D"
fireEvent("PLAYER_TARGET_CHANGED")
check(#entries() == 2 and entries()[2].instanceID == "4170-14300", "the new Entry has its own instance ID")

-- A reset the Module did not see: the instance ID tells
zone(WORLD, 300)
zone(STRAT, 60)
check(#entries() == 2, "same map, no reset seen: taken for the same Entry at first")
guids.mouseover = "Creature-0-4170-329-14388-10440-00006B2F5E"
fireEvent("UPDATE_MOUSEOVER_UNIT")
check(#entries() == 3 and entries()[3].entered == clock, "another instance ID makes it a new Entry from the moment of entering")
check(minimapTooltip():find("| LockedOut | Instances 3/5 | next free in 53:00 |", 1, true),
  "the tooltip at 3 Entries: the count and the time until the next Free Slot (60 minutes after the first was left)")
clock = clock + 30
check(minimapTooltip():find("| Instances 3/5 | next free in 52:30 |", 1, true), "the countdown is current whenever the tooltip opens")
clock = clock - 30
check(saidTimes(ONE_LEFT) == 0 and saidTimes(LIMIT_REACHED) == 0, "up to 3 Entries nothing is warned of")

-- Battleground, raid --------------------------------------------------------------------

zone(WORLD, 60)
zone(WSG, 60)
check(#entries() == 3, "a battleground is no Entry")
zone(WORLD, 600)
zone(MC, 60)
check(#entries() == 4 and entries()[4].name == "Molten Core", "a raid is an Entry")
check(saidTimes("|cfff25f5cLockedOut|r: Instances 4/5: one Free Slot left.") == 1,
  "the fourth Entry is warned of in chat through the Core's Printer: one Free Slot left")
reload()
check(#entries() == 4 and saidTimes(ONE_LEFT) == 1, "a /reload inside does not warn again")
zone(WORLD, 60)

-- The alt ---------------------------------------------------------------------------------

playerName = "Twink"
login(true)
zone(BRD, 60)
check(#entries("Twink Bonk") == 1 and #entries() == 4, "an alt has its own Entries")
debug()
check(chatHas("character = Twink Bonk") and chatHas("Instances 1/5"), "/lo debug on the alt: Instances 1/5")
zone(WORLD, 60)
playerName = "Omny"
login(true)

-- The fifth Entry and the game's refusal ---------------------------------------------------

zone(BRD, 60)
check(#entries() == 5, "the fifth Entry")
check(saidTimes("Instances 5/5: the Limit is reached. Next Free Slot in 36:00.") == 1 and saidTimes(ONE_LEFT) == 1,
  "the fifth Entry is warned of: the Limit is reached, and when the next Free Slot comes (the alt's Entry warned of nothing)")
check(minimapTooltip():find("| LockedOut | Instances 5/5 | next free in 36:00 |", 1, true), "the tooltip at 5 Entries")
zone(WORLD, 60)
fireEvent("UI_ERROR_MESSAGE", 123, "You have entered too many instances recently.")
fireEvent("UI_ERROR_MESSAGE", 124, "Cannot reset Stratholme.  There are players still inside the instance.")
fireEvent("UI_ERROR_MESSAGE", SECRET, SECRET)
fireEvent("CHAT_MSG_SYSTEM", "Twink has come online.")
debug()
check(chatHas("Instances 5/5, next free in"), "/lo debug: Instances 5/5")
check(chatHas("last refusal message = 'You have entered too many instances recently.' (UI_ERROR_MESSAGE, ")
  and chatHas(", count 5)"), "/lo debug shows the refusal with its event and the count at that moment")
check(chatHas("other message = 'Cannot reset Stratholme.") and not chatHas("come online"),
  "/lo debug keeps other messages about instances, and only those")
check(chatHas("refused 21:") and chatHas("at 5/5, no new instance entered since"),
  "/lo debug lists the refusal kept in LockedOutDB")
check(saidTimes("counts more than LockedOut") == 0, "a refusal at 5/5 is not said in chat: the count agrees")
zone(BRD, 60)
zone(WORLD, 60)
check(#entries() == 5 and saidTimes(LIMIT_REACHED) == 1 and saidTimes(ONE_LEFT) == 1,
  "walking back into the same instance does not warn again")

-- Time passes, a client restart --------------------------------------------------------------

clock = enteredAt + 1320 + 3600 -- the first Entry was last left at enteredAt + 1320
LockedOutDB = loadstring("return " .. (function(v)
  local function ser(x)
    if type(x) ~= "table" then return type(x) == "string" and string.format("%q", x) or tostring(x) end
    local parts = {}
    for k, val in pairs(x) do parts[#parts + 1] = "[" .. ser(k) .. "]=" .. ser(val) end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return ser(v)
end)(LockedOutDB))()
login(true)
debug()
check(chatHas("Instances 4/5"), "60 minutes after leaving the first Entry frees its slot (also across a client restart)")
fireEvent("CHAT_MSG_SYSTEM", "You have entered too many instances recently.")
fireEvent("CHAT_MSG_SYSTEM", "You have entered too many instances recently.")
check(saidTimes("The game refused a new instance at 4/5: it counts more than LockedOut. /lo debug keeps the times.") == 1,
  "a refusal under the Limit is said in chat, once until the game lets a new instance in")
clock = T0 + 86400
debug()
check(chatHas("Instances 0/5") and not chatHas("next free"), "a day later every slot is free")
zone(BRD, 60)
check(#entries() == 2 and entries()[2].entered == clock,
  "the old Entries are dropped from LockedOutDB, but for the newest of them")
debug()
check(chatHas("at 4/5, a new instance entered next "), "/lo debug says when the game let a new instance in after a refusal")

-- /lo --------------------------------------------------------------------------------------

SlashCmdList.LOCKEDOUT("")
check(OmnyForeverHub and OmnyForeverHub:IsShown() and visibleText("Instances 1/5, next free in 60:00"),
  "/lo opens the Hub on the LockedOut tab, which shows the count")
check(SLASH_LOCKEDOUT1 == "/lo", "the slash command is /lo")
chat = {}
SlashCmdList.LOCKEDOUT("what")
check(chatHas("/lo debug"), "an unknown /lo command prints the help")

-- Logging out inside -----------------------------------------------------------------------

fireEvent("PLAYER_LOGOUT")
clock = clock + 1800
login(true)
check(#entries() == 2 and entries()[2].name == "Blackrock Depths" and entries()[1].left == clock - 1800,
  "logged out inside and back half an hour later: the game has reset the empty instance, a new Entry")

-- A hidden surname ---------------------------------------------------------------------------

zone(WORLD, 60)
surname = SECRET
zone(STRAT, 60)
debug()
check(#entries() == 2 and LockedOutDB.characters.Omny == nil and chatHas("Instances ?/5"),
  "with a secret surname nothing is counted (no second character under the first name alone), without an error")
check(minimapTooltip():find("| LockedOut | Instances ?/5 |   | Click", 1, true), "... and the tooltip says the count is not known")

-- The Module Tab ---------------------------------------------------------------------------

-- A fresh account at 21:00: the alt in Blackrock Depths, then Omny opens the tab.
surname = "Bonk"
LockedOutDB = nil
clock = T0 + 7 * 86400
here = WORLD
playerName = "Twink"
login(true)
zone(BRD, 60)
zone(WORLD, 60)
playerName = "Omny"
login(true)
SlashCmdList.LOCKEDOUT("")
check(visibleText("Instances 0/5") and visibleStart("No Entries: this character has all 5 Free Slots.") and #buttons("Remove") == 0,
  "the tab without Entries: 0/5 and what the Module counts")
check(visibleText("Twink Bonk") and visibleText("1/5") and visibleText("next free in 60:00"),
  "the tab lists the other character with its count and next Free Slot")

zone(STRAT, 60)
check(visibleText("Instances 1/5, next free in 60:00") and visibleText("Stratholme") and visibleText("entered 21:03")
  and visibleText("free 60:00 after leaving") and not visibleStart("No Entries") and #buttons("Remove") == 1,
  "entering an instance with the tab open: the Entry shows up with the time entered, free 60 minutes after leaving")
wait(75)
check(visibleText("free 60:00 after leaving") and visibleText("Instances 1/5, next free in 60:00")
  and visibleText("next free in 57:45"), "the countdowns run while the tab is open, the instance the character is in has none yet")

click(buttons("Add Entry")[1])
check(visibleText("Instances 2/5, next free in 60:00") and visibleText("Added by hand") and visibleText("free in 60:00")
  and #entries() == 2 and entries()[2].manual == true, "Add Entry adds an Entry entered now, kept in LockedOutDB")
debug()
check(chatHas("Instances 2/5"), "... and /lo debug counts it")

click(buttons("Remove")[1])
check(visibleText("Instances 1/5, next free in 60:00") and not visibleText("Stratholme") and visibleText("Added by hand")
  and #buttons("Remove") == 1, "Remove takes the Entry out of the list and the count")
zone(WORLD, 60)
zone(STRAT, 60)
check(visibleText("Instances 1/5, next free in 58:00"), "walking back into the instance of the removed Entry does not count it again")

for _ = 1, 4 do click(buttons("Add Entry")[1]) end
chat = {}
check(visibleStart("Instances 5/5") and #buttons("Remove") == 5, "Add Entry up to the Limit")
click(buttons("Add Entry")[1])
check(visibleStart("Instances 5/5") and #buttons("Remove") == 5 and chatHas("No Entry added: the Limit of 5 is reached."),
  "Add Entry without a Free Slot adds nothing and says so")
check(saidTimes(LIMIT_REACHED) == 1 and saidTimes(ONE_LEFT) == 1,
  "Entries added by hand are not warned of: the tab shows the count")

wait(56 * 60)
check(#buttons("Remove") == 5 and not visibleText("Twink Bonk") and visibleStart("None of your other characters has an Entry"),
  "the other character goes from the open tab when its Entry frees its slot")
wait(120)
check(visibleText("Instances 4/5, next free in 2:00") and #buttons("Remove") == 4,
  "an Entry that frees its slot disappears from the open tab")
wait(120)
check(visibleText("Instances 0/5") and visibleStart("No Entries") and #buttons("Remove") == 0,
  "when every Entry is free the tab is empty again")

surname = SECRET
wait(1)
check(visibleText("Instances ?/5") and visibleStart("The client does not give this character's name"),
  "with a secret surname the tab says nothing is counted, without an error")
click(buttons("Add Entry")[1])
check(LockedOutDB.characters.Omny == nil, "... and Add Entry adds nothing")

-- Warnings next to Entries added by hand, and from an instance ID ----------------------------

surname = "Bonk"
LockedOutDB = nil
here = WORLD
login(true)
SlashCmdList.LOCKEDOUT("")
for _ = 1, 2 do click(buttons("Add Entry")[1]) end
zone(STRAT, 60)
guids.target = "Creature-0-4170-329-20001-10440-00006B2F5A"
fireEvent("PLAYER_TARGET_CHANGED")
zone(WORLD, 60)
zone(BRD, 60)
check(#entries() == 4 and saidTimes(ONE_LEFT) == 2, "Entries added by hand count for the warning of the next instance")

-- Back into Stratholme: counted in doubt at the loading screen, until its instance ID is seen.
zone(WORLD, 60)
zone(STRAT, 60)
check(#entries() == 5 and saidTimes(LIMIT_REACHED) == 2, "back into an earlier instance: counted and warned of in doubt")
guids.target = "Creature-0-4170-329-20001-10440-00006B2F5C"
fireEvent("PLAYER_TARGET_CHANGED")
check(#entries() == 4 and saidTimes("Instances 4/5: this instance was counted already, it is not a new Entry.") == 1,
  "its instance ID takes the Entry back, and a chat line corrects the warning")
reload()
check(#entries() == 4 and saidTimes(LIMIT_REACHED) == 2 and saidTimes(ONE_LEFT) == 2,
  "a /reload inside that instance neither counts nor warns again")

zone(WORLD, 60)
zone(STRAT, 60)
check(#entries() == 4 and saidTimes(ONE_LEFT) == 2 and saidTimes(LIMIT_REACHED) == 2, "the same instance again: no warning")
guids.mouseover = "Creature-0-4170-329-20002-10440-00006B2F5B"
fireEvent("UPDATE_MOUSEOVER_UNIT")
check(#entries() == 5 and saidTimes("Instances 5/5: the Limit is reached. Next Free Slot in 53:00.") == 1,
  "an Entry counted from another instance ID is warned of too")

io.write("\nsmoke passed\n")
