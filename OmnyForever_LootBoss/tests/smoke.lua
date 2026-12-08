-- Smoke test: loads the Core and LootBoss in TOC order against a stubbed WoW
-- API. A fresh install collects nothing: an alt's Blackrock Depths kill only
-- feeds the Boss Book, /lootboss note says collecting is off; "Collect data"
-- switched on shows Bosses | Log. Then, collecting, a Blackrock Depths run
-- on the main: entering the dungeon, the pull, the
-- kill, the boss corpse targeted and looted (a Tarnished Undermine Real,
-- credited by its corpse's NPC ID), a kill whose corpse is unreadable
-- (credited as the last kill), the Emperor's two Reals, the Quest Flag a kill
-- sets, the boss list in the Module Tab (✗ toggle, mouse wheel), a /reload,
-- a new dungeon's ? bosses, collapsible dungeons (a click on the header,
-- the dungeon the player is in expanding by itself, the choice across a
-- reload), the daily reset, the Minimap Button tooltip, and
-- the v0.1 Log view (note, Export, Clear log), and collecting switched
-- off (the Log kept, nothing added, across a reload) and on again. Then the
-- Reminder: a kill in combat, the Hint once out of combat (chat line and
-- banner, until the Alert), the Alert 30 s later with a sound, the Real
-- taking it away, an ignored Alert going by itself after 90 s, "No Real
-- from this boss", Close, quiet ✗ and paid bosses, the switch and the
-- Alert's position across a reload. Catches wiring errors the pure tests
-- cannot see.
-- Run from the Module folder: luajit tests/smoke.lua
local REAL_ITEM = "|cff1eff00|Hitem:213168::::::::60:::::|h[Tarnished Undermine Real]|h|r"
local REAL_LINK = "|cff1eff00|Hcurrency:3469:0|h[Tarnished Undermine Real]|h|r"
local FINEOUS_GUID = "Creature-0-1-230-1-9056-0000AAAA"
local FINEOUS_PAT = FINEOUS_GUID:gsub("%-", "%%-") -- as a Lua pattern
local EMPEROR_GUID = "Creature-0-1-230-1-9019-0000BBBB"
local MAGMUS_GUID = "Creature-0-1-230-1-9938-0000CCCC"

local chat = {}
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}

-- The clock: 21:00 (UTC, as the stubbed date writes it), the daily reset one hour later.
local DAY = 86400
local clock = 20000 * DAY + 21 * 3600
local resetAt = clock + 3600
_G.time = function() return clock end
_G.date = function(fmt, t)
  if fmt == "%H:%M" then return string.format("%02d:%02d", math.floor(t / 3600) % 24, math.floor(t / 60) % 60) end
  return "12-07 21:14:05"
end
_G.C_DateAndTime = { GetSecondsUntilDailyReset = function()
  local left = resetAt - clock
  while left <= 0 do left = left + DAY end
  return left
end }
_G.GetBuildInfo = function() return "1.16.0", "60123", "Dec 1 2026", 16001 end
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.GetNumGroupMembers = function() return 5 end
_G.C_PartyInfo = { GetLootMethod = function() return "personalloot" end }
_G.GameTooltip = { lines = {}, AddLine = function(self, l) self.lines[#self.lines + 1] = l end }

-- Combat and sounds: Forever has no SOUNDKIT.IG_QUEST_FAILED.
local inCombat = false
local combatAsked = 0
_G.InCombatLockdown = function() combatAsked = combatAsked + 1; return inCombat end
local sounds = {}
_G.SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960 }
_G.PlaySound = function(id) sounds[#sounds + 1] = id end

-- Timers wait until the test lets them run.
local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function runTimers()
  local due = timers
  timers = {}
  for _, fn in ipairs(due) do fn() end
end

-- Secret values: reading them as a string or comparing them errors.
local SECRET = setmetatable({}, {
  __tostring = function() error("attempt to read a secret value") end,
  __concat = function() error("attempt to concatenate a secret value") end,
  __eq = function() error("attempt to compare a secret value") end,
  __lt = function() error("attempt to compare a secret value") end,
})
_G.issecretvalue = function(v) return rawequal(v, SECRET) end

-- Events this client knows: BOSS_KILL is missing on purpose.
local KNOWN_EVENTS = {}
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ENCOUNTER_START",
  "ENCOUNTER_END", "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "PLAYER_TARGET_CHANGED", "LOOT_READY", "LOOT_OPENED",
  "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "CHAT_MSG_LOOT", "CHAT_MSG_CURRENCY", "CHAT_MSG_MONEY", "CURRENCY_DISPLAY_UPDATE",
  "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }) do KNOWN_EVENTS[e] = true end
_G.C_EventUtils = { IsEventValid = function(e) return KNOWN_EVENTS[e] == true end }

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
function Widget:SetPoint(...) self.point = { ... } end
function Widget:ClearAllPoints() self.point = nil end
function Widget:GetPoint() if self.point then return unpack(self.point) end end
function Widget:GetText() return self.text end
function Widget:SetTexture(texture) self.texture = texture end
function Widget:SetTexCoord(...) self.texCoord = { ... } end
function Widget:CreateTexture() return newWidget("Texture", self) end
function Widget:CreateFontString() return newWidget("FontString", self) end
function Widget:Click() if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
function Widget:SetFocus() self.focused = true end
function Widget:HighlightText() self.highlighted = true end
function Widget:GetVerticalScroll() return self.scrollOffset or 0 end
function Widget:SetVerticalScroll(o) self.scrollOffset = o end
_G.UIParent = newWidget("Frame")
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent)
  local w = newWidget(kind, parent, name)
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

-- The world ----------------------------------------------------------------------------

local playerName = "Omny"
_G.UnitName = function(unit)
  if unit == "player" then return playerName, "Bonk" end
  if unit == "boss1" or unit == "target" then return "Fineous Darkvire", nil end
end
local units = {} -- unit -> { guid, dead }
_G.UnitExists = function(unit) return units[unit] ~= nil end
_G.UnitGUID = function(unit) return units[unit] and units[unit].guid end
_G.UnitIsDead = function(unit) return units[unit] and units[unit].dead or false end
_G.UnitLevel = function(unit) return unit == "player" and 60 or 60 end
_G.UnitClassification = function() return "elite" end
local corpseLoot = true
_G.CanLootUnit = function(guid) if guid == FINEOUS_GUID then return corpseLoot, corpseLoot end end

local instance, instanceType = nil, "party"
_G.GetInstanceInfo = function()
  if instance then return instance, instanceType, 1, "Normal", 5, 0, false, 230 end
  return "Eastern Kingdoms", "none", 0, "", 0, 0, false, 0
end
_G.GetRealZoneText = function() return instance or "Burning Steppes" end
_G.GetSubZoneText = function() return "" end
_G.C_Map = { GetBestMapForUnit = function() return 1428 end }

-- The bags: an old Real item in bag 0 slot 3 (the watched items of v0.1).
local reals = 2
_G.C_Container = {
  GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
  GetContainerItemInfo = function(bag, slot)
    if bag == 0 and slot == 3 and reals > 0 then return { hyperlink = REAL_ITEM, stackCount = reals, itemID = 213168 } end
  end,
}
_G.C_CurrencyInfo = {
  GetCurrencyListSize = function() return 2 end,
  GetCurrencyListInfo = function(i)
    return ({ { name = "Dungeon and Raid", isHeader = true }, { name = "Undermine Marks", isHeader = false, quantity = 7 } })[i]
  end,
  GetCurrencyListLink = function(i) return i == 2 and "|Hcurrency:3008:0|h[Undermine Marks]|h" or nil end,
  GetCurrencyLink = function(id) if id == 3469 then return REAL_LINK end end,
  GetCurrencyInfo = function(id)
    if id == 3008 then return { name = "Undermine Marks", quantity = 8 } end
    if id == 3469 then return { name = "Tarnished Undermine Real", quantity = 1 } end
  end,
}

-- The Quest Flags: 100 and 200 done; the kill sets 900.
local quests = { 100, 200 }
_G.C_QuestLog = { GetAllCompletedQuestIDs = function() return quests end }

-- The loot window: a corpse's Real (currency 3469, a slot of type 3) and gold.
local function realSlot(source, qty)
  return { type = 3, link = REAL_LINK, name = "Tarnished Undermine Real", qty = qty or 1, currencyID = 3469, quality = 2,
    sources = { source, qty or 1 } }
end
local function fineousLoot()
  return { realSlot(FINEOUS_GUID), { type = 2, name = "12 Silver", qty = 0, sources = { SECRET, 1 } } }
end
local loot = fineousLoot()
_G.GetNumLootItems = function() return #loot end
_G.GetLootSlotType = function(i) return loot[i].type end
_G.GetLootSlotLink = function(i) return loot[i].link end
_G.GetLootSlotInfo = function(i)
  local l = loot[i]
  return "icon", l.name, l.qty, l.currencyID, l.quality, false, false, nil, false
end
_G.GetLootSourceInfo = function(i) return unpack(loot[i].sources) end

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
  -- A reload throws the old UI away: the old instance's late timers draw into nothing shown.
  for _, w in ipairs(widgets) do if w ~= UIParent and w ~= Minimap then w.shown = false end end
  widgets = {}
  loadAddOn("../OmnyForever/", "OmnyForever")
  loadAddOn("", "OmnyForever_LootBoss")
  fireEvent("PLAYER_LOGIN")
  fireEvent("PLAYER_ENTERING_WORLD", isInitialLogin, not isInitialLogin)
end
local function reload()
  fireEvent("PLAYER_LOGOUT")
  login(false)
end

local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end
local function logged(pattern)
  for _, line in ipairs(LootBossDB.log) do if line:find(pattern) then return line end end
end
local function count(pattern)
  local n = 0
  for _, line in ipairs(LootBossDB.log) do if line:find(pattern) then n = n + 1 end end
  return n
end
local function chatHas(text)
  for _, l in ipairs(chat) do if l:find(text, 1, true) then return true end end
end

-- A boss kill: the encounter's end, then the Quest Flag read 3 s later.
local function kill(id, name)
  fireEvent("ENCOUNTER_START", id, name, 1, 5)
  fireEvent("ENCOUNTER_END", id, name, 1, 5, 1)
  runTimers()
end
-- A corpse looted: its loot window, the Real arriving (change), the window closing.
local function lootReal(slots, change)
  loot = slots
  fireEvent("LOOT_READY", true)
  fireEvent("LOOT_OPENED", true, false)
  fireEvent("CURRENCY_DISPLAY_UPDATE", 3469, 1, change or 1, 9, nil)
  fireEvent("LOOT_CLOSED")
  runTimers()
end

-- The Module Tab -----------------------------------------------------------------------

local function find(kind, text)
  for _, w in ipairs(widgets) do
    if w.kind == kind and w:IsVisible() and (text == nil or (w.label and w.label.text == text) or w.text == text) then return w end
  end
end
local function plain(text) return (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
local function pillText(pill)
  if pill.icon.shown and pill.icon.texture and pill.icon.texture:find("NotReady$") then return "✗" end
  if pill.icon.shown and pill.icon.texture and pill.icon.texture:find("Ready$") then return "✓" end
  return pill.label.text
end
-- A dungeon header's arrow: ▾ (turned a quarter, expanded) or ▸ (collapsed).
local function arrowText(arrow)
  if not (arrow and arrow:IsVisible() and arrow.texture and arrow.texture:find("ExpandArrow$")) then return "?" end
  return arrow.texCoord and #arrow.texCoord == 8 and "▾" or "▸"
end
-- The boss list's lines as shown, top first: "▾ Dungeon | N / M Reals today" or "Boss | ✓ | looted 21:00".
local function bossLines()
  local list = {}
  for _, w in ipairs(widgets) do
    if w.kind == "Frame" and w.pill and w:IsVisible() then
      if w.sum.shown then list[#list + 1] = arrowText(w.arrow) .. " " .. w.name.text .. " | " .. plain(w.sum.text)
      else list[#list + 1] = w.name.text .. " | " .. pillText(w.pill) .. " | " .. w.today.text end
    end
  end
  return list
end
local function lineOf(name)
  for _, l in ipairs(bossLines()) do if l:find(name, 1, true) == 1 then return l end end
end
local function header(name)
  for _, w in ipairs(widgets) do
    if w.kind == "Frame" and w.pill and w:IsVisible() and w.sum.shown and w.name.text == name then return w end
  end
end
-- A click on the header line of dungeon name (the Button covering the whole line).
local function clickHeader(name)
  local line = header(name)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.parent == line and w:IsVisible() then return w:Click() end
  end
  error("no header to click: " .. name)
end
local function pillOf(name)
  for _, w in ipairs(widgets) do
    if w.kind == "Frame" and w.pill and w:IsVisible() and w.name.text == name then return w.pill end
  end
end
local function list()
  for _, w in ipairs(widgets) do
    if w.kind == "Frame" and w:IsVisible() and w.scripts.OnMouseWheel and not w.scripts.OnTextChanged then return w end
  end
end
local function tooltip()
  GameTooltip.lines = {}
  OmnyForever.Modules()[1].tooltip(GameTooltip)
  return table.concat(GameTooltip.lines, "\n")
end

io.write("Smoke\n")

-- A fresh install: collecting is off. An alt kills Magmus in Blackrock Depths and loots his Real.
playerName, instance = "Twink", "Blackrock Depths"
login(true)
check(type(LootBossDB) == "table" and LootBossDB.collect == nil and #LootBossDB.log == 0,
  "a fresh install does not collect: not even the session is logged")
kill(244, "Magmus")
lootReal({ realSlot(MAGMUS_GUID) })
check(#LootBossDB.log == 0 and LootBossDB.bosses[244].npcs[9938] and LootBossDB.paid["Twink Bonk"][244] == clock,
  "while not collecting a kill and its Real add no Log Line, but the Boss Book learns them")
check(not chatHas("logged"), "no \"killed - logged\" chat line while not collecting")
SlashCmdList.LOOTBOSS("note forgot nothing")
check(#LootBossDB.log == 0 and chatHas("collecting is off"), "/lootboss note logs nothing and says collecting is off")
SlashCmdList.LOOTBOSS("")
local collect = find("Button", "Collect data")
check(collect and not collect.on and find("Button", "Reminder").on and not find("Button", "Bosses") and not find("Button", "Log")
  and not find("Button", "Select all") and lineOf("Magmus") == "Magmus | ✓ | looted 21:00",
  "the tab shows \"Reminder\" on, \"Collect data\" off, no Bosses | Log switch, the boss list filling the tab")
check(not tooltip():find("Collecting", 1, true), "the tooltip has no Collecting line while not collecting")
collect:Click()
check(LootBossDB.collect == true and collect.on and find("Button", "Bosses") and find("Button", "Log")
  and #bossLines() > 0 and logged('COLLECT on=true char="Twink Bonk"'),
  "\"Collect data\" switched on: the Bosses | Log switch appears and a COLLECT Line starts the Log")
check(tooltip():find("Collecting: 1 lines logged", 1, true), "the tooltip counts the Log Lines while collecting")

-- The main logs in (outside the dungeon): collecting stays on, per account.
fireEvent("PLAYER_LOGOUT")
playerName, instance, loot = "Omny", nil, fineousLoot()
login(true)
check(LootBossDB.collect == true, "the switch is kept across a relog")

local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "LootBoss" and registered[1].tab and registered[1].tooltip,
  "LootBoss registers with the Core: a Module Tab and a Minimap Button tooltip section")
check(type(LootBossDB) == "table" and logged("SESSION addon=0.2.6 version=1.16.0 build=60123")
  and logged('char="Omny Bonk" class=PALADIN level=60 group=5 resetIn=3600'),
  "the session is logged: AddOn, client build, character with surname, group, daily reset")
check(logged("EVENTS_MISSING events=BOSS_KILL"), "events the client does not have are named, not registered")
check(logged('CURRENCY id=3008 name="Undermine Marks" qty=7') and not logged("Dungeon and Raid"),
  "currencies named Undermine are logged with their id, headers not")
check(logged('WATCHED_ITEM item=213168 name="Tarnished Undermine Real" count=2'), "the Reals in the bags are logged")
check(logged("FLAGS_FIRST count=2") and LootBossDB.flags["Omny Bonk"] == nil,
  "the first session only counts the Quest Flags")

-- The boss list on a fresh install: the seeded dungeons, Blackrock Depths
-- (ten Real bosses) and Stratholme (nine, and the Black Guard Swordsmith ✗).
-- Several dungeons, so both start collapsed; the player expands Blackrock Depths.
local STRAT_HEAD = "▸ Stratholme | 0 / 9 Reals today"
SlashCmdList.LOOTBOSS("")
check(table.concat(bossLines(), " / ") == "▸ Blackrock Depths | 0 / 10 Reals today / " .. STRAT_HEAD,
  "the Module Tab opens on the boss list: the two seeded dungeons, collapsed")
clickHeader("Stratholme")
check(lineOf("Archivist Galford") == "Archivist Galford | ✓ | open" and lineOf("Black Guard Swordsmith")
  == "Black Guard Swordsmith | ✗ | –" and lineOf("Baron Rivendare") == "Baron Rivendare | ✓ | open" and #bossLines() == 12,
  "Stratholme's seeded bosses: nine ✓ and open, the Black Guard Swordsmith ✗")
clickHeader("Stratholme")
clickHeader("Blackrock Depths")
check(bossLines()[1] == "▾ Blackrock Depths | 0 / 10 Reals today" and bossLines()[2] == "Fineous Darkvire | ✓ | open"
  and bossLines()[11] == "Emperor Dagran Thaurissan | ✓ | open" and bossLines()[12] == STRAT_HEAD and #bossLines() == 12,
  "expanded: the ten seeded Blackrock Depths bosses, all ✓ and open")
-- The page size: the tab fills its 838x489 page in the 840x560 Hub. The list
-- runs from below the column heads (y -58) to above the scroll hint, 806 wide
-- (16 px from both edges); 20 lines of 20 px fit in it.
local bossList, hint = list(), nil
for _, w in ipairs(widgets) do if w.kind == "FontString" and w.text == "scroll for more" then hint = w end end
local _, _, _, _, hintY = hint:GetPoint()
local centred
for _, w in ipairs(widgets) do
  if w.sizeW == 598 and w.sizeH == 333 then centred = w end
end
check(OmnyForeverHub.sizeW == 840 and OmnyForeverHub.sizeH == 560 and not centred and inside(bossList, OmnyForeverHub)
  and bossList.sizeW == 806 and bossList.sizeH == 407 and bossList.point[2] == 16 and bossList.point[3] == -58
  and hintY <= -58 - 407,
  "the 840x560 Hub: the boss list fills the page (806x407), the scroll hint below it, not over the column heads")
check(tooltip():find("^Reals today: 0") and not tooltip():find("Open in"),
  "the Minimap Button tooltip says the Reals today; outside a dungeon no open bosses")

-- Into the dungeon, the pull, the kill.
instance = "Blackrock Depths"
fireEvent("ZONE_CHANGED_NEW_AREA")
check(logged('WHERE instance="Blackrock Depths" type=party difficulty=1'), "entering a dungeon is logged")
units.boss1 = { guid = FINEOUS_GUID }
fireEvent("ENCOUNTER_START", 234, "Fineous Darkvire", 1, 5)
fireEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
check(logged('ENCOUNTER_START id=234 name="Fineous Darkvire"') and count("BOSS_UNIT unit=boss1") == 1
  and logged("BOSS_UNIT unit=boss1 name=\"Fineous Darkvire\" name2=nil guid=" .. FINEOUS_PAT .. " level=60 class=elite"),
  "the pull and the boss unit (once) are logged with GUID, level and classification")
units.boss1.dead = true
quests = { 100, 200, 900 }
chat = {}
fireEvent("ENCOUNTER_END", 234, "Fineous Darkvire", 1, 5, 1)
check(logged("ENCOUNTER_END id=234 .* success=1 lootMethod=personalloot char=\"Omny Bonk\".* instance=\"Blackrock Depths\""),
  "the kill is logged with success, loot method, character and instance")
check(chatHas("Fineous Darkvire killed - logged"), "the kill is confirmed in the chat")
runTimers()
check(logged('FLAGS after="kill Fineous Darkvire" added=900 removed='), "the Quest Flag the kill set is logged")
check(logged("BOSS_CORPSE boss=\"Fineous Darkvire\" guid=" .. FINEOUS_PAT .. " hasLoot=true canLoot=true"),
  "whether the boss corpse has loot is logged")
check(tooltip():find("Open in Blackrock Depths:\n  Fineous Darkvire\n", 1, true),
  "inside the dungeon the tooltip names its bosses still open today")

-- The corpse targeted and looted: the Real comes from Fineous (NPC 9056).
units.target = { guid = FINEOUS_GUID, dead = true }
fireEvent("PLAYER_TARGET_CHANGED")
fireEvent("PLAYER_TARGET_CHANGED")
check(count("TARGET_DEAD") == 1 and logged("TARGET_DEAD unit=target .* hasLoot=true"), "a dead target is logged once")
fireEvent("LOOT_READY", true)
fireEvent("LOOT_OPENED", true, false)
check(logged("LOOT_OPENED autoLoot=true fromItem=false slots=2"), "the loot window is logged")
check(logged('LOOT_SLOT slot=1 type=3 link="%[Tarnished Undermine Real%]{currency:3469}" name="Tarnished Undermine Real" '
  .. "qty=1 currencyID=3469 .*sources=" .. FINEOUS_PAT .. "%*1 fromBoss=true"),
  "a slot is logged with its currency, source GUID and fromBoss")
check(logged("LOOT_SLOT slot=2 .*sources=<secret>%*1 fromBoss=false"), "a secret source is logged as <secret>")
fireEvent("LOOT_SLOT_CLEARED", 1)
fireEvent("CHAT_MSG_CURRENCY", "You receive currency: " .. REAL_LINK .. ".")
fireEvent("CURRENCY_DISPLAY_UPDATE", 3469, 1, 1, 9, nil)
check(logged('CHAT_CURRENCY text="You receive currency: %[Tarnished Undermine Real%]{currency:3469}."'),
  "the currency message is logged as plain text")
check(logged('CURRENCY_UPDATE id=3469 name="Tarnished Undermine Real" qty=1 change=1 gain=9'), "the Real arriving is logged")
check(lineOf("Fineous Darkvire") == "Fineous Darkvire | ✓ | looted 21:00" and bossLines()[1] == "▾ Blackrock Depths | 1 / 10 Reals today",
  "the Real is credited to Fineous by its corpse's NPC ID: looted 21:00, 1 / 10 Reals today")
check(LootBossDB.bosses[234].npcs[9056] and LootBossDB.paid["Omny Bonk"][234] == clock,
  "the Boss Book keeps the NPC ID and the character's paid time")
reals = 3
fireEvent("BAG_UPDATE_DELAYED")
check(logged('WATCHED_ITEM item=213168 name="Tarnished Undermine Real" from=2 to=3 after=bags'),
  "a watched item arriving in the bags is logged")
fireEvent("BAG_UPDATE_DELAYED")
check(count("from=2 to=3") == 1, "bags without a change log nothing")
fireEvent("CURRENCY_DISPLAY_UPDATE")
fireEvent("CURRENCY_DISPLAY_UPDATE", 3008, 8, 1, 4, nil)
check(count("CURRENCY_UPDATE") == 2 and logged('CURRENCY_UPDATE id=3008 name="Undermine Marks" qty=8 change=1'),
  "a currency change is logged, an update without a currency not")
check(lineOf("Fineous Darkvire") == "Fineous Darkvire | ✓ | looted 21:00" and bossLines()[1]:find("1 / 10", 1, true),
  "another currency credits no Boss")
fireEvent("LOOT_CLOSED")
runTimers()
check(logged("LOOT_CLOSED"), "closing the loot window is logged")

-- A new boss (?), then a Real boss whose corpse's GUID is unreadable: the Real goes to the last kill.
clock = clock + 600
kill(227, "High Interrogator Gerstahn")
clock = clock + 300
kill(232, "Lord Incendius")
clock = clock + 20
lootReal({ realSlot(SECRET) })
check(lineOf("Lord Incendius") == "Lord Incendius | ✓ | looted 21:15" and lineOf("High Interrogator Gerstahn")
  == "High Interrogator Gerstahn | ? | open" and bossLines()[12] == "High Interrogator Gerstahn | ? | open",
  "a Real from an unreadable corpse goes to the last kill; a new boss is added as ? and open at the end")

-- The Emperor pays two Reals at once: one arrival.
clock = clock + 600
kill(2790, "Emperor Dagran Thaurissan")
lootReal({ realSlot(EMPEROR_GUID, 2) }, 2)
check(lineOf("Emperor Dagran Thaurissan") == "Emperor Dagran Thaurissan | ✓ | looted 21:25"
  and bossLines()[1] == "▾ Blackrock Depths | 3 / 10 Reals today" and tooltip():find("^Reals today: 3"),
  "the Emperor's two Reals are one arrival: 3 / 10 Reals today")

-- ✗: a click on the Real pill marks the boss as paying no Real, a second click undoes it.
pillOf("High Interrogator Gerstahn"):Click()
check(lineOf("High Interrogator Gerstahn") == "High Interrogator Gerstahn | ✗ | –" and LootBossDB.bosses[227].status == "no",
  "clicking the Real pill marks the boss ✗, Today \"–\"")
check(not tooltip():find("Gerstahn", 1, true), "a ✗ boss is not open in the tooltip")
pillOf("Lord Incendius"):Click()
check(lineOf("Lord Incendius") == "Lord Incendius | ✗ | –" and bossLines()[1] == "▾ Blackrock Depths | 2 / 9 Reals today",
  "a ✓ boss that paid today and is marked ✗ shows \"–\" and no longer counts as a Real boss")
pillOf("Lord Incendius"):Click()
check(lineOf("Lord Incendius") == "Lord Incendius | ✓ | looted 21:15", "a second click puts it back to ✓")

-- A kill outside a 5-player dungeon is no Boss.
instanceType = "raid"
kill(663, "Lucifron")
check(LootBossDB.bosses[663] == nil and not lineOf("Lucifron"), "a raid boss kill adds no Boss")
instanceType = "party"
kill(229, "Secret Boss")
fireEvent("ENCOUNTER_END", SECRET, SECRET, 1, 5, SECRET)
check(LootBossDB.bosses[229] and not logged("ERROR"), "secret kill values are skipped without an error")

-- A client function that is missing.
_G.GetNumLootItems = nil
fireEvent("LOOT_OPENED", false, false)
check(logged("LOOT_OPENED autoLoot=false fromItem=false slots=0"), "a missing client function is read as nothing")
_G.GetNumLootItems = function() return #loot end

-- After a /reload: the Log, the boss list and the paid times stay; the Quest
-- Flags are compared with the last session.
local before = #LootBossDB.log
quests = { 100, 900 } -- the daily reset cleared 200
reload()
check(#LootBossDB.log > before and logged('FLAGS after="last session" added= removed=200'),
  "after a reload the Log goes on and the Quest Flags cleared since the last session are logged")
SlashCmdList.LOOTBOSS("")
check(lineOf("Fineous Darkvire") == "Fineous Darkvire | ✓ | looted 21:00" and lineOf("High Interrogator Gerstahn")
  == "High Interrogator Gerstahn | ✗ | –" and bossLines()[1] == "▾ Blackrock Depths | 3 / 10 Reals today",
  "after a reload the boss list, the ✗ marks and the paid times are still there")
check(LootBossDB.bosses[234].npcs[9056], "the learned NPC IDs stay")

-- A new dungeon: its bosses come in as ?. With them the list is longer than
-- its 20 lines (13 of Blackrock Depths, Stratholme's header, 9 of Lower Blackrock Spire).
instance = "Lower Blackrock Spire"
fireEvent("ZONE_CHANGED_NEW_AREA")
local LBRS = { "Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb", "Urok Doomhowl",
  "Quartermaster Zigris", "Halycon", "Overlord Wyrmthalak" }
for i, name in ipairs(LBRS) do kill(266 + i, name) end
local function from(name)
  local lines, found = {}, false
  for _, l in ipairs(bossLines()) do
    if l:find(name, 1, true) == 1 then found = true end
    if found then lines[#lines + 1] = l end
  end
  return table.concat(lines, "\n")
end
check(#bossLines() == 20 and bossLines()[1] == "▾ Blackrock Depths | 3 / 10 Reals today"
  and find("FontString", "scroll for more"), "the boss list shows 20 lines and says there is more")
local wheel = list()
wheel.scripts.OnMouseWheel(wheel, -1)
wheel.scripts.OnMouseWheel(wheel, -1)
check(from("▾ Lower Blackrock Spire") == "▾ Lower Blackrock Spire | 0 / 0 Reals today\nHighlord Omokk | ? | open\n"
  .. "Shadow Hunter Vosh'gajin | ? | open\nWar Master Voone | ? | open\nMother Smolderweb | ? | open\n"
  .. "Urok Doomhowl | ? | open\nQuartermaster Zigris | ? | open\nHalycon | ? | open\nOverlord Wyrmthalak | ? | open"
  and #bossLines() == 20,
  "a new dungeon's bosses are listed as ? under their own header; the mouse wheel scrolls the list down to them")
wheel.scripts.OnMouseWheel(wheel, 5)
check(bossLines()[1] == "▾ Blackrock Depths | 3 / 10 Reals today", "the mouse wheel scrolls back up")
check(tooltip() == "Reals today: 3\nOpen in Lower Blackrock Spire:\n  Highlord Omokk (?)\n  Shadow Hunter Vosh'gajin (?)\n"
  .. "  War Master Voone (?)\n  Mother Smolderweb (?)\n  Urok Doomhowl (?)\n  Quartermaster Zigris (?)\n  Halycon (?)\n"
  .. "  Overlord Wyrmthalak (?)\nCollecting: " .. #LootBossDB.log .. " lines logged",
  "the tooltip names the open bosses of the dungeon the player is in, ? ones marked")

-- Collapsible dungeons: a click anywhere on a header folds it to that line
-- (▸) or opens it again (▾); the choice is kept per account. Inside a
-- dungeon that dungeon opens by itself when the Hub opens or the instance
-- changes; outside, the player's own choice applies.
local BRD_HEAD, LBRS_HEAD = "Blackrock Depths | 3 / 10 Reals today", "Lower Blackrock Spire | 0 / 0 Reals today"
local ALL_COLLAPSED = "▸ " .. BRD_HEAD .. " / " .. STRAT_HEAD .. " / ▸ " .. LBRS_HEAD
local function shownAs() return table.concat(bossLines(), " / ") end
clickHeader("Blackrock Depths")
check(bossLines()[1] == "▸ " .. BRD_HEAD and bossLines()[2] == STRAT_HEAD and bossLines()[3] == "▾ " .. LBRS_HEAD
  and #bossLines() == 11
  and not lineOf("Fineous Darkvire") and not find("FontString", "scroll for more"),
  "a click on a dungeon's header collapses it to that line; all of it fits, so no \"scroll for more\"")
clickHeader("Lower Blackrock Spire")
check(shownAs() == ALL_COLLAPSED,
  "the dungeon the player is in collapses on a click too")
fireEvent("ZONE_CHANGED_NEW_AREA")
check(shownAs() == ALL_COLLAPSED,
  "a zone change inside the same dungeon keeps it collapsed")
OmnyForever.ToggleHub() -- closed
OmnyForever.ToggleHub() -- and opened again
check(bossLines()[1] == "▸ " .. BRD_HEAD and bossLines()[2] == STRAT_HEAD and bossLines()[3] == "▾ " .. LBRS_HEAD
  and #bossLines() == 11,
  "the Hub opening inside a dungeon expands that dungeon, the others keep their state")
clickHeader("Lower Blackrock Spire")
instance = nil
fireEvent("ZONE_CHANGED_NEW_AREA")
reload()
SlashCmdList.LOOTBOSS("")
check(shownAs() == ALL_COLLAPSED
  and LootBossDB.expanded["Blackrock Depths"] == false and LootBossDB.expanded["Lower Blackrock Spire"] == false,
  "outside a dungeon the player's own state applies; it is kept in LootBossDB across a reload")
instance = "Blackrock Depths"
fireEvent("ZONE_CHANGED_NEW_AREA")
check(bossLines()[1] == "▾ " .. BRD_HEAD and lineOf("Fineous Darkvire") and bossLines()[#bossLines()] == "▸ " .. LBRS_HEAD,
  "entering a dungeon expands it in the open Hub; the other dungeon stays collapsed")
instance = nil
fireEvent("ZONE_CHANGED_NEW_AREA")
check(shownAs() == ALL_COLLAPSED,
  "leaving it, the dungeon goes back to the player's choice (collapsed)")
clickHeader("Blackrock Depths")
check(bossLines()[1] == "▾ " .. BRD_HEAD and lineOf("Fineous Darkvire") and LootBossDB.expanded["Blackrock Depths"] == true,
  "a click expands a collapsed dungeon again, kept per account")
check(tooltip():find("^Reals today: 3") and not tooltip():find("Open in"), "the tooltip does not change with the fold")
instance = "Lower Blackrock Spire"
fireEvent("PLAYER_ENTERING_WORLD", false, false)
check(bossLines()[1] == "▾ " .. BRD_HEAD and from("▾ Lower Blackrock Spire"):find("▾ " .. LBRS_HEAD .. "\nHighlord Omokk", 1, true) == 1,
  "a loading screen into a dungeon expands it too")
clickHeader("Lower Blackrock Spire")
find("Button", "Log"):Click()
find("Button", "Bosses"):Click()
check(bossLines()[#bossLines()] == "▸ " .. LBRS_HEAD, "switching Bosses | Log does not expand the dungeon again")
clickHeader("Lower Blackrock Spire")

-- After the daily reset nothing has paid today.
clock = resetAt + 60
OmnyForever.ToggleHub() -- closed
OmnyForever.ToggleHub() -- and opened again
check(lineOf("Fineous Darkvire") == "Fineous Darkvire | ✓ | open" and bossLines()[1] == "▾ Blackrock Depths | 0 / 10 Reals today"
  and tooltip():find("^Reals today: 0"), "after the daily reset every boss is open again")

-- The Log view (v0.1): reachable through the Bosses | Log switch.
SlashCmdList.LOOTBOSS("note forgot the last boss")
check(logged('NOTE char="Omny Bonk" text="forgot the last boss"'), "/lootboss note adds a note")
check(not find("Button", "Select all"), "the Log view is hidden while the boss list shows")
find("Button", "Log"):Click()
check(LootBossDB.view == "Log" and #bossLines() == 0, "the Log switch shows the Log view instead of the boss list")
local exportBox
for _, w in ipairs(widgets) do
  if w.kind == "EditBox" and type(w.text) == "string" and w.text:find("EXPORT", 1, true) then exportBox = w end
end
check(exportBox and exportBox:IsVisible() and exportBox.text:find("^12%-07 21:14:05 EXPORT addon=0.2.6 lines=%d+")
  and exportBox.text:find("ENCOUNTER_END id=234", 1, true), "the Log view shows the Export: a header, then the Log")
local exportHolder = exportBox.parent.parent
check(exportHolder.sizeW == 806 and exportHolder.sizeH == 373 and exportHolder.point[2] == 16
  and exportHolder.point[3] == -108, "the Export fills the page below the note row (806x373)")
find("Button", "Select all"):Click()
check(exportBox.focused and exportBox.highlighted, "Select all focuses and selects the Export")
exportBox.scripts.OnTextChanged(exportBox, true)
check(exportBox.text:find("EXPORT", 1, true), "the Export is read-only")
local clear = find("Button", "Clear log")
clear:Click()
check(#LootBossDB.log > 0 and clear.label.text == "Sure? Clear", "Clear log asks with a second click")
clear:Click()
check(#LootBossDB.log == 0 and not exportBox.text:find("ENCOUNTER_END", 1, true), "the second click clears the Log")
reload()
SlashCmdList.LOOTBOSS("")
check(find("Button", "Select all") and #bossLines() == 0, "the chosen view stays across a reload")
find("Button", "Bosses"):Click()
check(LootBossDB.view == "Bosses" and #bossLines() > 0 and not find("Button", "Select all"),
  "the Bosses switch shows the boss list again")

-- Collecting switched off: the Log stays (until Clear log), nothing is added, the Log view goes.
find("Button", "Log"):Click()
SlashCmdList.LOOTBOSS("note last words")
local kept = #LootBossDB.log
find("Button", "Collect data"):Click()
check(LootBossDB.collect == false and #LootBossDB.log == kept + 1 and LootBossDB.log[kept + 1]:find("COLLECT on=false")
  and logged('NOTE .*text="last words"'), "switched off, the Log is kept; a last COLLECT Line marks the end")
check(not find("Button", "Bosses") and not find("Button", "Log") and not find("Button", "Select all") and #bossLines() > 0,
  "switched off, the Bosses | Log switch goes and the boss list fills the tab")
kept = #LootBossDB.log
chat = {}
kill(269, "War Master Voone")
SlashCmdList.LOOTBOSS("note not logged")
check(#LootBossDB.log == kept and LootBossDB.bosses[269] and chatHas("collecting is off"),
  "switched off, a kill and a note add no Log Line; the Boss Book still learns the kill")
check(not tooltip():find("Collecting", 1, true), "switched off, the tooltip drops the Collecting line")
reload()
SlashCmdList.LOOTBOSS("")
check(not find("Button", "Collect data").on and #LootBossDB.log == kept and not find("Button", "Log"),
  "after a reload collecting is still off and the Log still kept")
find("Button", "Collect data"):Click()
check(LootBossDB.collect == true and find("Button", "Select all") and #bossLines() == 0,
  "switched on again, the tab returns to the last view chosen, the Log")


-- The Reminder ------------------------------------------------------------------------

-- Time passes: the clock moves on and every shown frame's OnUpdate runs.
local function tick(seconds)
  clock = clock + seconds
  local all = {}
  for _, w in ipairs(widgets) do all[#all + 1] = w end
  for _, w in ipairs(all) do
    if w.scripts.OnUpdate and w:IsVisible() then w.scripts.OnUpdate(w, seconds) end
  end
end
local function named(name)
  for _, w in ipairs(widgets) do if w.name == name then return w end end
end
-- The banner's lines as shown (one per Boss, joined by newlines), nil while it is hidden.
local function bannerText()
  local banner = named("LootBossHint")
  if not (banner and banner:IsVisible()) then return nil end
  local list = {}
  for _, w in ipairs(widgets) do
    if w.parent and w.parent.parent == banner and w.kind == "FontString" and w.text and w:IsVisible() then
      list[#list + 1] = plain(w.text)
    end
  end
  return table.concat(list, string.char(10))
end
-- A button ("x" or "No Real") on Boss id's line of the banner.
local function hintButton(id, label)
  local banner = named("LootBossHint")
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.bossID == id and w.parent and w.parent.parent == banner and w.label
      and w.label.text == label and w:IsVisible() then return w end
  end
end
-- The Alert's rows as shown ("Bael'Gar: Real not looted! | Blackrock Depths"), nil while it is hidden.
local function alertRows()
  local alert = named("LootBossAlert")
  if not (alert and alert:IsVisible()) then return nil end
  local list = {}
  for _, w in ipairs(widgets) do
    if w.parent == alert and w.noReal and w:IsVisible() then list[#list + 1] = w.name.text .. " | " .. w.dungeon.text end
  end
  return table.concat(list, "\n")
end
local function noRealOf(id)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w:IsVisible() and w.bossID == id then return w end
  end
end
local HINT = " killed - " .. REAL_LINK .. " not looted yet."

instance = "Blackrock Depths"
fireEvent("ZONE_CHANGED_NEW_AREA")
find("Button", "Bosses"):Click()
chat, sounds = {}, {}

-- A kill in combat: the Hint waits for the end of combat.
inCombat = true
kill(235, "Bael'Gar")
check(not chatHas("not looted yet") and not bannerText(), "a kill in combat gives no Hint yet")
inCombat = false
fireEvent("PLAYER_REGEN_ENABLED")
check(chatHas("Bael'Gar" .. HINT) and bannerText() == "Bael'Gar killed - Real not looted yet." and #sounds == 0,
  "out of combat the Hint: a chat line with the Real's link and the banner, no sound")
tick(29)
check(bannerText() and not alertRows(), "the banner stays; no Alert 29 s after the Hint")
tick(1)
check(not bannerText(), "the Hint goes over into the Alert: the banner goes")
check(alertRows() == "Bael'Gar: Real not looted! | Blackrock Depths" and #sounds == 1 and sounds[1] == 8959,
  "30 s after the Hint the Alert: a row for the Boss, a sound (RAID_WARNING, as IG_QUEST_FAILED is missing)")
tick(1)
check(#sounds == 1, "the sound plays once per Boss")

-- The Real arrives: the Boss leaves the Alert, which hides.
lootReal({ realSlot("Creature-0-1-230-1-9033-0000DDDD") })
check(not alertRows() and lineOf("Bael'Gar"):find("looted", 1, true), "the Real takes the Boss out: the Alert hides")
kill(232, "Lord Incendius")
check(bannerText(), "the next kill's banner")
lootReal({ realSlot(SECRET) })
check(not bannerText() and lineOf("Lord Incendius"):find("looted", 1, true), "its Real at once hides the banner too")
combatAsked = 0
tick(10)
check(combatAsked == 0, "with nothing pending the ticker asks the client nothing")

-- The banner's x dismisses the Hint: no Alert for that kill.
kill(231, "Pyromancer Loregrain")
check(bannerText() == "Pyromancer Loregrain killed - Real not looted yet.", "a ? Boss's Hint")
hintButton(231, "x"):Click()
check(not bannerText(), "the banner's x dismisses the Hint")
tick(31)
check(not alertRows(), "a dismissed Hint brings no Alert")

-- Two Hints at once: a line each; "No Real" on one marks it ✗, the other stays.
kill(231, "Pyromancer Loregrain")
kill(233, "Warder Stilgiss")
check(bannerText() == "Pyromancer Loregrain killed - Real not looted yet." .. string.char(10) .. "Warder Stilgiss killed - Real not looted yet.",
  "two Bosses hinted: a line each")
hintButton(233, "No Real"):Click()
check(bannerText() == "Pyromancer Loregrain killed - Real not looted yet." and LootBossDB.bosses[233].status == "no",
  "the banner's No Real marks the Boss ✗ and takes its line away")
hintButton(231, "x"):Click()
check(not bannerText(), "the last line dismissed: the banner goes")

-- An Alert due in combat waits until out of combat; its 90 s count from then.
kill(234, "Fineous Darkvire")
inCombat = true
tick(30)
tick(20)
check(not alertRows() and #sounds == 1, "an Alert due in combat waits")
inCombat = false
tick(1)
check(alertRows() == "Fineous Darkvire: Real not looted! | Blackrock Depths" and #sounds == 2,
  "out of combat it shows, with its sound")
tick(89)
check(alertRows(), "it stays 89 s from when it showed")
tick(1)
check(not alertRows(), "then it goes")

-- An ignored Alert goes by itself 90 s after it came; no further reminder for that kill.
chat = {}
kill(236, "General Angerforge")
check(chatHas("General Angerforge" .. HINT), "out of combat at the kill: the Hint at once")
tick(30)
check(alertRows() == "General Angerforge: Real not looted! | Blackrock Depths", "its Alert after 30 s")
tick(89)
check(alertRows(), "the Alert stays 89 s")
tick(1)
check(not alertRows(), "90 s after the Alert it goes by itself")
chat = {}
tick(200)
check(not alertRows() and not chatHas("not looted yet") and #sounds == 3, "no further Hint or Alert for that kill")

-- "No Real from this boss": the Boss becomes ✗ and leaves the Alert.
kill(237, "Golem Lord Argelmach")
kill(238, "Hurley Blackbreath")
tick(30)
check(alertRows() == "Golem Lord Argelmach: Real not looted! | Blackrock Depths\n"
  .. "Hurley Blackbreath: Real not looted! | Blackrock Depths", "two unlooted Bosses share one Alert")
noRealOf(237):Click()
check(alertRows() == "Hurley Blackbreath: Real not looted! | Blackrock Depths" and LootBossDB.bosses[237].status == "no"
  and lineOf("Golem Lord Argelmach") == "Golem Lord Argelmach | ✗ | –",
  "\"No Real from this boss\" marks it ✗ and takes it out of the Alert")

-- Close silences the Bosses in the Alert; a kill not in it yet still reminds.
inCombat = true
kill(2790, "Emperor Dagran Thaurissan")
find("Button", "Close"):Click()
check(not alertRows(), "Close: the Alert goes")
chat = {}
inCombat = false
fireEvent("PLAYER_REGEN_ENABLED")
check(chatHas("Emperor Dagran Thaurissan" .. HINT), "a kill not yet in the Alert at Close still gets its Hint")
tick(30)
check(alertRows() == "Emperor Dagran Thaurissan: Real not looted! | Blackrock Depths", "and its Alert")
find("Button", "Close"):Click()
local heard = #sounds
tick(200)
check(not alertRows() and #sounds == heard, "Close: the Alert goes and does not come back")

-- ✗ and paid Bosses, kills outside a dungeon stay quiet.
chat = {}
kill(237, "Golem Lord Argelmach")
kill(235, "Bael'Gar")
instanceType = "raid"
kill(663, "Lucifron")
instanceType = "party"
tick(30)
check(not chatHas("not looted yet") and not alertRows(), "no Hint or Alert for a ✗ boss, one that paid today, a raid boss")

-- A ✗ set in the tab while pending also silences it.
kill(239, "Phalanx")
pillOf("Phalanx"):Click()
tick(30)
check(not alertRows() and LootBossDB.bosses[239].status == "no", "a boss marked ✗ in the tab leaves the Reminder")
pillOf("Phalanx"):Click()


-- The Alert moved; a reload drops the Alert and every pending kill.
kill(242, "Ambassador Flamelash")
tick(30)
local alert = named("LootBossAlert")
local title
for _, w in ipairs(widgets) do if w.parent == alert and w.scripts.OnDragStop then title = w end end
alert:ClearAllPoints()
alert:SetPoint("CENTER", UIParent, "CENTER", 120, -40)
title.scripts.OnDragStop(title)
check(LootBossDB.alert and LootBossDB.alert.point == "CENTER" and LootBossDB.alert.x == 120,
  "a moved Alert keeps its position in LootBossDB")
inCombat = true
kill(239, "Phalanx") -- waits for its Hint
inCombat = false
reload()
chat = {}
fireEvent("PLAYER_REGEN_ENABLED")
tick(30)
check(not alertRows() and not chatHas("not looted yet"), "pending kills and the Alert do not survive a reload")

-- The switch off: the Alert empties, kills remind of nothing.
SlashCmdList.LOOTBOSS("")
find("Button", "Bosses"):Click()
kill(239, "Phalanx")
tick(30)
check(alertRows() == "Phalanx: Real not looted! | Blackrock Depths", "an Alert open")
kill(242, "Ambassador Flamelash")
check(bannerText(), "a banner showing")
local reminderSwitch = find("Button", "Reminder")
reminderSwitch:Click()
check(LootBossDB.reminder == false and not reminderSwitch.on and not alertRows() and not bannerText(),
  "the Reminder switched off: the Alert and the banner go at once")
chat, heard = {}, #sounds
kill(239, "Phalanx")
tick(30)
check(not chatHas("not looted yet") and not alertRows() and #sounds == heard, "switched off, a kill reminds of nothing")

-- After a reload: the switch stays off; switched on, the Alert comes where it was moved to.
reload()
SlashCmdList.LOOTBOSS("")
check(not find("Button", "Reminder").on, "the switch stays off across a reload")
find("Button", "Reminder"):Click()
check(LootBossDB.reminder == true, "switched on again")
kill(244, "Magmus")
tick(30)
local point, _, _, x, y = named("LootBossAlert"):GetPoint()
check(alertRows() == "Magmus: Real not looted! | Blackrock Depths" and point == "CENTER" and x == 120 and y == -40,
  "the Alert opens where it was moved to")
check(not logged("ERROR"), "no handler failed")

io.write("\nsmoke passed\n")
