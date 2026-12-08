-- Smoke test: loads the Core and NeedyGreedy in TOC order against a stubbed
-- WoW API with a fake loot history (C_LootHistory, shaped as EllesmereUI's
-- Loot Rolls and ForeverDungeonJournal's RunLog read it on Forever) and drives
-- /ng, /ng debug, the Board from the first Pick of a Drop to its Winner, the
-- History across a /reload and the Module Tab (History list, close delay,
-- Preview, Clear History). Catches wiring errors the pure tests cannot see.
-- Run from the Module folder: luajit tests/smoke.lua
local THUNDERFURY = "|cffff8000|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"
local BINDINGS = "|cffff8000|Hitem:18563::::::::60:::::|h[Bindings of the Windseeker]|h|r"

-- WoW API ----------------------------------------------------------------------

local chat = {}
-- The item tooltip: who owns it and which link it shows.
_G.GameTooltip = {
  SetOwner = function(self, owner) self.owner, self.link = owner, nil end,
  SetHyperlink = function(self, link) self.link = link end,
  SetText = function(self, text) self.text = text end,
  AddLine = function() end,
  Show = function(self) self.shown = true end,
  Hide = function(self) self.shown = false end,
}
-- The game's clock (GetTime), moved on by the test, and the wall clock (time()).
local clock = 1000
_G.GetTime = function() return clock end
local wallClock = 1764964440 -- 2025-12-05 21:14 UTC
_G.time = function() return wallClock end
_G.date = os.date
-- Shift held (the close delay steps by 5).
local shift = false
_G.IsShiftKeyDown = function() return shift end
-- The player's character.
_G.UnitName = function() return "Omny" end
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.GetRealmName = function() return "Die Aldor" end
-- NeedyGreedy only shows: rolling for the player would be a bug.
_G.RollOnLoot = function() error("NeedyGreedy must never roll") end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}
_G.C_Timer = { After = function() end }

-- Events this client knows; registering any other one errors, as in WoW.
local KNOWN_EVENTS = { PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, ADDON_LOADED = true, LOOT_HISTORY_UPDATE_DROP = true,
  START_LOOT_ROLL = true, CANCEL_LOOT_ROLL = true, CANCEL_ALL_LOOT_ROLLS = true, LOOT_HISTORY_FULL_UPDATE = true }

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
-- Layout the Board reads back: points, height, scroll offset, the mouse.
function Widget:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
function Widget:ClearAllPoints() self.points = {} end
function Widget:GetPoint(i) return unpack((self.points or {})[i or 1] or {}) end
function Widget:SetHeight(h) self.height = h end
function Widget:GetHeight() return self.height end
function Widget:SetVerticalScroll(offset) self.scrollOffset = offset end
function Widget:GetVerticalScroll() return self.scrollOffset or 0 end
function Widget:IsMouseOver() return self.mouseOver == true end
function Widget:SetTexture(texture) self.texture = texture end
function Widget:CreateFontString() return newWidget("FontString", self) end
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

-- Class colours and item icons.
_G.RAID_CLASS_COLORS = { WARRIOR = { colorStr = "ffc69b6d" }, MAGE = { colorStr = "ff3fc7eb" },
  ROGUE = { colorStr = "fffff468" }, PALADIN = { colorStr = "fff48cba" }, PRIEST = { colorStr = "ffffffff" } }
_G.C_Item = { GetItemIconByID = function(itemID) return "icon:" .. itemID end }
-- Roll toast art: this client has only the Need atlas, so Greed and Pass use the classic files.
_G.C_Texture = { GetAtlasInfo = function(atlas)
  if atlas == "lootroll-toast-icon-need-up" then return { width = 32, height = 32 } end
end }
function Widget:SetAtlas(atlas) self.atlas, self.texture = atlas, nil end
function Widget:SetTexture(texture) self.texture, self.atlas = texture, nil end

-- Where the player is (moved by the test).
local instance, zoneText = "Molten Core", "Molten Core"
_G.GetInstanceInfo = function()
  if instance then return instance, "raid", 9, "40 Player", 40, 0, false, 409 end
  return "Kalimdor", "none", 0, "", 0, 0, false, 1
end
_G.GetRealZoneText = function() return zoneText end

-- Secret values: the client hides them from AddOns; reading them as a string
-- or comparing them errors, so only issecretvalue may look at them.
local SECRET = setmetatable({}, {
  __tostring = function() error("attempt to read a secret value") end,
  __concat = function() error("attempt to concatenate a secret value") end,
  __eq = function() error("attempt to compare a secret value") end,
})
_G.issecretvalue = function(v) return rawequal(v, SECRET) end

-- The loot history. Enum values as on retail; Forever names the loot list
-- entry lootListKey on some drops (EllesmereUI reads lootListID or lootListKey).
_G.Enum = { EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4,
  Pass = 5 } }
local S = Enum.EncounterLootDropRollState
local function roller(name, class, state, roll, isWinner)
  return { playerName = name, playerClass = class, state = state, roll = roll, isWinner = isWinner, isSelf = false }
end
-- What the loot history reports; the Board scenarios below replace both.
local ENCOUNTERS = {
  { encounterID = 672, encounterName = "Garr", startTime = 100, duration = 0 },
  { encounterID = 663, encounterName = "Lucifron" },
}
local DROPS = {
  [672] = {
    { lootListID = 1, itemHyperlink = BINDINGS, allPassed = false,
      winner = roller("Bonk", "WARRIOR", S.NeedMainSpec, 87, true),
      rollInfos = { roller("Ann", "MAGE", S.Greed, 99), roller("Bonk", "WARRIOR", S.NeedMainSpec, 87, true),
        roller("Cid", "ROGUE", S.Pass) } },
    { lootListKey = 1, itemHyperlink = BINDINGS, allPassed = false,
      rollInfos = { roller("Ann", "MAGE", S.NeedOffSpec, 12), roller("Dee", "PRIEST", S.NoRoll) } },
  },
  [663] = {
    { lootListID = 2, itemHyperlink = THUNDERFURY, allPassed = true,
      rollInfos = { roller("Ann", "MAGE", S.Pass), roller(SECRET, "ROGUE", SECRET, SECRET) } },
  },
}
_G.C_LootHistory = {
  GetAllEncounterInfos = function() return ENCOUNTERS end,
  GetSortedDropsForEncounter = function(encounterID) return DROPS[encounterID] end,
  GetSortedInfoForDrop = function(encounterID, lootListID)
    for _, d in ipairs(DROPS[encounterID] or {}) do if d.lootListID == lootListID then return d end end
  end,
}
_G.C_EventUtils = { IsEventValid = function(event) return KNOWN_EVENTS[event] == true end }

-- The player's own rolls.
local ROLLS = { [41] = { link = THUNDERFURY, ms = 45500 } }
_G.GetLootRollItemLink = function(rollID) return ROLLS[rollID] and ROLLS[rollID].link end
_G.GetLootRollTimeLeft = function(rollID) return ROLLS[rollID] and ROLLS[rollID].ms or 0 end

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
local function login(isInitialLogin)
  loadAddOn("../OmnyForever/", "OmnyForever") -- the Core first (## Dependencies)
  loadAddOn("", "OmnyForever_NeedyGreedy")
  fireEvent("PLAYER_LOGIN")
  fireEvent("PLAYER_ENTERING_WORLD", isInitialLogin, not isInitialLogin)
end
login(true)
local function boardShown() return NeedyGreedyBoard ~= nil and NeedyGreedyBoard:IsShown() end

local function ng(msg)
  chat = {}
  SlashCmdList.NEEDYGREEDY(msg)
  return chat
end
local function has(lines, text)
  for _, l in ipairs(lines) do if l:find(text, 1, true) then return true end end
  return false
end
local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end

io.write("Smoke\n")

local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "NeedyGreedy" and registered[1].name == "NeedyGreedy"
  and registered[1].accent[1] == 1 and registered[1].accent[2] == 0.82 and registered[1].accent[3] == 0.29
  and registered[1].tab and not registered[1].tooltip,
  "NeedyGreedy registers with the Core: gold accent, a Module Tab, no Minimap Button tooltip section")
check(type(NeedyGreedyDB) == "table", "NeedyGreedyDB exists after login")
check(not boardShown(), "the Drops already in the loot history at login (one still running) do not open the Board")

-- The History: the finished Drops in NeedyGreedyDB.
local function stored(key)
  for _, d in ipairs(NeedyGreedyDB.history or {}) do if d.key == key then return d end end
end
local function storedCount(key)
  local n = 0
  for _, d in ipairs(NeedyGreedyDB.history or {}) do if not key or d.key == key then n = n + 1 end end
  return n
end
local bindings = stored("672:1:18563")
check(NeedyGreedyDB.version == 1 and storedCount() == 2 and bindings and not stored("672:1:18563#2"),
  "at login the finished Drops of the loot history go into the History (versioned), the running one not")
check(bindings.itemLink == BINDINGS and bindings.itemID == 18563 and bindings.time == wallClock
  and bindings.zone == "Molten Core" and bindings.boss == "Garr" and bindings.character == "Omny-DieAldor"
  and bindings.encounterID == 672 and bindings.encounterStart == 100
  and bindings.winner.name == "Bonk" and bindings.winner.class == "WARRIOR" and not bindings.allPassed
  and #bindings.players == 3 and bindings.players[1].name == "Bonk" and bindings.players[1].class == "WARRIOR"
  and bindings.players[1].pick == "Need" and bindings.players[1].roll == 87 and bindings.players[1].isWinner
  and bindings.players[2].name == "Ann" and bindings.players[2].pick == "Greed" and bindings.players[2].roll == 99,
  "a stored Drop has its item, time, zone, boss kill, character, players with class, Pick and Roll, and the Winner")
local thunderfury = stored("663:2:19019")
local hidden = thunderfury and thunderfury.players[2]
check(thunderfury.allPassed and thunderfury.winner == nil and hidden and hidden.class == "ROGUE"
  and hidden.name == nil and hidden.pick == nil and hidden.roll == nil,
  "an All Passed Drop is stored without a Winner; the name, Pick and Roll the game hides are not stored")

ng("")
local hub = _G.OmnyForeverHub
check(hub and hub:IsShown() and has(visibleTexts(hub), "Close the Board") and has(visibleTexts(hub), "History")
  and has(visibleTexts(hub), "Stats"), "/ng opens the Hub on the NeedyGreedy tab, with the History | Stats switch")
-- The page size: the tab fills its 838x489 page in the 840x560 Hub: the top
-- row 16 px below the tab row, the History list 806x407 (16 px from the edges).
local centred, historyScroll, closeLabel
for _, w in ipairs(widgets) do
  if w.sizeW == 598 and w.sizeH == 333 then centred = w end
  if w.kind == "ScrollFrame" and w.scripts.OnMouseWheel and isInside(w, OmnyForeverHub) then historyScroll = w end
  if w.kind == "FontString" and w.text == "Close the Board" then closeLabel = w end
end
local _, listX, listY = historyScroll:GetPoint()
local _, labelX, labelY = closeLabel:GetPoint()
check(OmnyForeverHub.sizeW == 840 and OmnyForeverHub.sizeH == 560 and not centred and historyScroll.sizeW == 806
  and historyScroll.sizeH == 407 and listX == 16 and listY == -74 and labelX == 16 and labelY == -19,
  "the 840x560 Hub: the tab fills the page, the top row at its top edge, the History list 806x407")

local out = ng("debug")
check(has(out, "C_LootHistory.GetAllEncounterInfos = yes") and has(out, "GetLootRollTimeLeft = yes")
  and has(out, "C_LootHistory.GetNumItems = MISSING") and has(out, "C_EventUtils.IsEventValid = yes")
  and has(out, "issecretvalue = yes") and has(out, "Greed=3") and has(out, "NeedMainSpec=0"),
  "/ng debug lists the loot history functions and Pick states the client has")
check(has(out, "LOOT_HISTORY_UPDATE_DROP = registered, not seen yet")
  and has(out, "LOOT_HISTORY_ROLL_CHANGED = NOT REGISTERED"),
  "/ng debug lists which events took; an event the client does not know is skipped without an error")
check(has(out, "Encounter fields = duration, encounterID, encounterName, startTime")
  and has(out, "Drop fields = allPassed, itemHyperlink, lootListID, rollInfos, winner")
  and has(out, "Roll info fields = isSelf, playerClass, playerName, roll, state"),
  "/ng debug names the fields the game sends for an encounter, a drop and a roll info")
check(has(out, "Zone = Molten Core"), "/ng debug names the zone")
check(has(out, "Drops = 3"), "/ng debug counts every Drop the loot history reports")
check(has(out, "672:1:18563 " .. BINDINGS .. " - boss Garr, zone Molten Core - Winner Bonk (finished)")
  and has(out, "Need: Bonk/WARRIOR 87* | Greed: Ann/MAGE 99 | Pass: Cid/ROGUE"),
  "a finished Drop prints its key, item, boss, zone, Winner and Picks")
check(has(out, "672:1:18563#2 " .. BINDINGS .. " - boss Garr, zone Molten Core - running")
  and has(out, "Need: Ann/MAGE 12 | Waiting: Dee/PRIEST"),
  "a second copy of the item under the same loot list entry (lootListKey) is its own running Drop")
check(has(out, "663:2:19019 " .. THUNDERFURY .. " - boss Lucifron, zone Molten Core - All Passed (finished)")
  and has(out, "Pass: Ann/MAGE | ?: ?/ROGUE ?"),
  "an All Passed Drop prints so; secret names, Picks and Rolls print as \"?\"")
check(has(out, "Drops you may roll on = none"), "/ng debug before any roll says there is no Drop the player may roll on")
check(has(out, "History = 2 Drops stored (last: 663:2:19019 " .. THUNDERFURY .. ", zone Molten Core, Omny-DieAldor)"),
  "/ng debug counts the stored Drops and names the last one")

fireEvent("START_LOOT_ROLL", 41, 60000)
fireEvent("LOOT_HISTORY_UPDATE_DROP", 672, 1)
fireEvent("LOOT_HISTORY_UPDATE_DROP", SECRET, 1)
out = ng("debug")
check(has(out, "Drops you may roll on = 1") and has(out, "rollID 41: " .. THUNDERFURY .. ", 45 s left"),
  "a Drop the player may roll on shows with its item and the time left to pick")
check(has(out, "LOOT_HISTORY_UPDATE_DROP = registered, seen 2x (last: ?, 1)")
  and has(out, "START_LOOT_ROLL = registered, seen 1x (last: 41, 60000)"),
  "/ng debug counts the events seen and their last arguments, a secret one as \"?\"")
fireEvent("CANCEL_LOOT_ROLL", 41)
check(has(ng("debug"), "Drops you may roll on = none"), "a cancelled roll takes the Drop off that list")

-- A client without the loot history, the Enum or issecretvalue: nothing errors.
local saved = { C_LootHistory, Enum, issecretvalue, GetLootRollItemLink }
_G.C_LootHistory, _G.Enum, _G.issecretvalue, _G.GetLootRollItemLink = nil, nil, nil, nil
fireEvent("START_LOOT_ROLL", 42, 60000)
out = ng("debug")
check(has(out, "C_LootHistory.GetAllEncounterInfos = MISSING") and has(out, "Drops = none")
  and has(out, "Enum.EncounterLootDropRollState = MISSING") and has(out, "Encounter fields = none")
  and has(out, "rollID 42: nil, 0 s left"),
  "without the loot history /ng debug says what is missing instead of erroring")
_G.C_LootHistory, _G.Enum, _G.issecretvalue, _G.GetLootRollItemLink = saved[1], saved[2], saved[3], saved[4]

-- C_LootHistory functions that error (e.g. called with a bad encounter): guarded.
local savedDrops = C_LootHistory.GetSortedDropsForEncounter
C_LootHistory.GetSortedDropsForEncounter = function() error("bad encounter") end
check(has(ng("debug"), "Drops = none"), "a loot history call that errors reads as no drops")
C_LootHistory.GetSortedDropsForEncounter = savedDrops

check(has(ng("nonsense"), "/ng debug"), "/ng with an unknown argument prints the usage")
local PREFIX = "|cffffd24aNeedyGreedy|r: "
check(ng("nonsense")[1]:sub(1, #PREFIX) == PREFIX, "chat lines carry NeedyGreedy's gold prefix (Core Printer)")

-- Board ---------------------------------------------------------------------------

local SULFURAS = "|cffff8000|Hitem:17182::::::::60:::::|h[Sulfuras, Hand of Ragnaros]|h|r"
local PANTS = "|cffa335ee|Hitem:16922::::::::60:::::|h[Leggings of Transcendence]|h|r"
local HELM = "|cffa335ee|Hitem:16921::::::::60:::::|h[Halo of Transcendence]|h|r"
local STAR = "UI-RaidTargetingIcon_1"

-- The Board after the debug checks above: closed, nothing running, a new boss.
fireEvent("CANCEL_ALL_LOOT_ROLLS")
if boardShown() then NeedyGreedyBoard.close:Click() end
ENCOUNTERS = { { encounterID = 700, encounterName = "Ragnaros" } }
DROPS = { [700] = {} }
ROLLS = {}
fireEvent("LOOT_HISTORY_FULL_UPDATE")

-- Lets the Board's OnUpdate run (it checks the mouse and the close delay).
local function at(t)
  clock = t
  NeedyGreedyBoard.scripts.OnUpdate(NeedyGreedyBoard, 1)
end
local function boardTexts() return visibleTexts(NeedyGreedyBoard) end
local function boardHas(text) return has(boardTexts(), text) end
-- The Pick labels on the Board, top to bottom.
local function pickLabels()
  local labels = {}
  for _, t in ipairs(boardTexts()) do
    if t == "Need" or t == "Greed" or t == "Pass" or t == "Waiting" or t == "?" then labels[#labels + 1] = t end
  end
  return table.concat(labels, " ")
end
-- The art next to each visible Pick label on the Board: label -> atlas or file.
local function pickIcons()
  local icons, art = {}, nil
  for _, w in ipairs(widgets) do
    if w:IsVisible() and isInside(w, NeedyGreedyBoard) then
      local look = w.kind == "Texture" and (w.atlas or w.texture)
      if type(look) == "string" and (look:find("GroupLoot", 1, true) or look:find("lootroll", 1, true)
        or look:find("ReadyCheck", 1, true)) then
        art = look
      elseif w.kind == "FontString" and art and (w.text == "Need" or w.text == "Greed" or w.text == "Pass"
        or w.text == "Waiting") then
        icons[w.text], art = art, nil
      end
    end
  end
  return icons
end
-- The rows of the players who rolled on the Board, top to bottom: name, Roll
-- text and the Roll column's x (every Roll of a card shares one column).
local function rolledRows()
  local rows = {}
  for i, w in ipairs(widgets) do
    if w.kind == "FontString" and type(w.text) == "string" and w.text:match("^|cffffffff%d")
      and w:IsVisible() and isInside(w, NeedyGreedyBoard) then
      local _, x = w:GetPoint(1)
      rows[#rows + 1] = { name = widgets[i - 1].text, roll = w.text, x = x }
    end
  end
  return rows
end
local function update(encounterID, listID)
  fireEvent("LOOT_HISTORY_UPDATE_DROP", encounterID, listID)
end

-- A whole Drop: Sulfuras drops, the player may roll on it.
clock = 2000
local sulfuras = { lootListID = 1, itemHyperlink = SULFURAS, allPassed = false, rollInfos = {
  roller("Bonk", "WARRIOR", S.NoRoll), roller("Ann", "MAGE", S.NoRoll), roller("Cid", "ROGUE", S.NoRoll),
  roller("Omny", "PALADIN", S.NoRoll) } }
DROPS[700] = { sulfuras }
update(700, 1)
check(not boardShown(), "a Drop shows up in the loot history: no Board before the game lets the player roll on it")
ROLLS[50] = { link = SULFURAS, ms = 60000 }
fireEvent("START_LOOT_ROLL", 50, 60000)
check(boardShown(), "the player may roll on a new Drop: the Board opens by itself")
check(boardHas("|cffff8000Sulfuras, Hand of Ragnaros|r") and boardHas("60 s") and pickLabels() == "Waiting"
  and boardHas("|cffc69b6dBonk|r"),
  "its card: the item's name in quality colour, the time left, everyone Waiting in class colour")
local card
for _, w in ipairs(widgets) do if w.texture == "icon:17182" then card = w end end
check(card and card:IsVisible(), "the card shows the item's icon")
local itemButton
for _, w in ipairs(widgets) do
  if w.scripts.OnEnter and w.link == SULFURAS then itemButton = w end
end
itemButton.scripts.OnEnter(itemButton)
check(GameTooltip.owner == itemButton and GameTooltip.link == SULFURAS and GameTooltip.shown,
  "hovering the item shows its item tooltip")
itemButton.scripts.OnLeave(itemButton)

clock = 2005
sulfuras.rollInfos[1] = roller("Bonk", "WARRIOR", S.NeedMainSpec, 87)
update(700, 1)
local rows = rolledRows()
check(pickLabels() == "Need Waiting" and #rows == 1 and rows[1].name == "|cffc69b6dBonk|r"
  and rows[1].roll == "|cffffffff87|r",
  "a Pick comes in: the card updates, the player on a row of their own with the Roll in white")
clock = 2010
sulfuras.rollInfos[2] = roller("Ann", "MAGE", S.Greed, 99)
sulfuras.rollInfos[3] = roller("Cid", "ROGUE", S.Pass)
sulfuras.rollInfos[4] = roller("Omny", "PALADIN", S.NeedOffSpec, 91)
ROLLS[50] = nil
fireEvent("CANCEL_LOOT_ROLL", 50)
update(700, 1)
rows = rolledRows()
check(pickLabels() == "Need Greed Pass" and #rows == 3
  and rows[1].name == "|cfff48cbaOmny|r" and rows[1].roll == "|cffffffff91|r"
  and rows[2].name == "|cffc69b6dBonk|r" and rows[2].roll == "|cffffffff87|r"
  and rows[3].name == "|cff3fc7ebAnn|r" and rows[3].roll == "|cffffffff99|r"
  and boardHas("|cfffff468Cid|r"),
  "groups in the order Need, Greed, Pass; within one the highest Roll first, one row per player who rolled")
check(rows[1].x == rows[2].x and rows[2].x == rows[3].x, "all Rolls of a card stand in one column")
local icons = pickIcons()
check(icons["Need"] == "lootroll-toast-icon-need-up" and icons["Greed"] == "Interface\\Buttons\\UI-GroupLoot-Coin-Up"
  and icons["Pass"] == "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
  "each Pick line shows its roll-button art (the atlas where the client has it, else the classic file)")
check(boardShown() and boardHas("50 s"), "after the player picked the Board stays open with the time left")
clock = 2020
sulfuras.winner = roller("Omny", "PALADIN", S.NeedOffSpec, 91, true)
sulfuras.rollInfos[4].isWinner = true
update(700, 1)
check(boardHas(STAR) and rolledRows()[1].roll:find("|cffffffff91|r |T", 1, true) == 1 and not boardHas("40 s"),
  "the Winner: starred on the card instead of the time left")
at(2029)
check(boardShown(), "the Board stays open after the last Winner")
at(2030)
check(not boardShown(), "and closes by itself 10 s after it")

-- Hover: two Drops, one All Passed; the mouse holds the Board open.
clock = 3000
local pants = { lootListID = 2, itemHyperlink = PANTS, allPassed = false,
  rollInfos = { roller("Ann", "MAGE", S.NoRoll), roller("Dee", "PRIEST", S.NoRoll) } }
local helm = { lootListID = 3, itemHyperlink = HELM, allPassed = false,
  rollInfos = { roller("Ann", "MAGE", S.NoRoll), roller("Dee", "PRIEST", S.NoRoll) } }
DROPS[700] = { sulfuras, pants, helm }
ROLLS[51] = { link = PANTS, ms = 60000 }
fireEvent("START_LOOT_ROLL", 51, 60000)
check(boardShown() and not boardHas("Sulfuras"), "the next Drop the player may roll on opens the Board, without the Drop that ended before")
pants.rollInfos = { roller("Ann", "MAGE", S.Pass), roller("Dee", "PRIEST", S.Pass) }
pants.allPassed = true
update(700, 2)
check(boardHas("All Passed") and boardShown(), "a Drop everyone passed on says All Passed; the other one still runs")
helm.rollInfos = { roller("Ann", "MAGE", S.Greed, 40, true), roller("Dee", "PRIEST", S.Pass) }
helm.winner = roller("Ann", "MAGE", S.Greed, 40, true)
clock = 3010
update(700, 3)
NeedyGreedyBoard.mouseOver = true
at(3011)
at(3060)
check(boardShown(), "the mouse on the Board holds it open past the delay")
NeedyGreedyBoard.mouseOver = false
at(3070)
at(3079.5)
check(boardShown(), "leaving it starts the delay again")
at(3080)
check(not boardShown(), "and it closes the delay after the mouse left")

-- A Drop the player may not roll on never opens the Board.
clock = 4000
local ring = { lootListID = 4, itemHyperlink = HELM, allPassed = false,
  rollInfos = { roller("Ann", "MAGE", S.NoRoll) } }
DROPS[700] = { sulfuras, pants, helm, ring }
update(700, 4)
ring.rollInfos = { roller("Ann", "MAGE", S.Greed, 3, true) }
ring.winner = roller("Ann", "MAGE", S.Greed, 3, true)
update(700, 4)
check(not boardShown(), "a Drop the player may not roll on does not open the Board")
check(storedCount("700:4:16921") == 1 and stored("700:4:16921").winner.name == "Ann",
  "but it is stored in the History")
check(storedCount("700:1:17182") == 1 and storedCount("700:2:16922") == 1 and stored("700:2:16922").allPassed
  and storedCount("700:3:16921") == 1 and storedCount() == 6,
  "every Drop that finished on the Board is stored once, however many updates it got")

-- The X closes at once until the next new Drop the player may roll on.
clock = 5000
local boots = { lootListID = 5, itemHyperlink = PANTS, allPassed = false, rollInfos = { roller("Ann", "MAGE", S.NoRoll) } }
DROPS[700] = { sulfuras, pants, helm, ring, boots }
ROLLS[52] = { link = PANTS, ms = 60000 }
fireEvent("START_LOOT_ROLL", 52, 60000)
check(boardShown() and NeedyGreedyBoard.points[1][1] == "RIGHT" and NeedyGreedyBoard.points[1][2] == UIParent,
  "the Board starts on the right side of the screen, vertically centred")
NeedyGreedyBoard.close:Click()
check(not boardShown(), "the X closes the Board at once, while the Drop still runs")
boots.rollInfos = { roller("Ann", "MAGE", S.Greed, 30) }
update(700, 5)
check(not boardShown(), "further Picks keep it closed")

-- Position: dragged by the title bar, kept in NeedyGreedyDB.
local title
for _, w in ipairs(widgets) do if w.scripts.OnDragStop and isInside(w, NeedyGreedyBoard) then title = w end end
NeedyGreedyBoard.points = { { "TOPLEFT", UIParent, "TOPLEFT", 120, -200 } }
title.scripts.OnDragStop(title)
check(NeedyGreedyDB.board and NeedyGreedyDB.board.point == "TOPLEFT" and NeedyGreedyDB.board.x == 120
  and NeedyGreedyDB.board.y == -200, "dragging the title bar saves the position in NeedyGreedyDB")
NeedyGreedyDB.board = { point = "LEFT", relPoint = "LEFT", x = 30, y = 40 } -- as loaded after a reload
local many = {}
for i = 1, 12 do
  many[i] = { lootListID = 10 + i, itemHyperlink = HELM, allPassed = false,
    rollInfos = { roller("Ann", "MAGE", S.NoRoll), roller("Dee", "PRIEST", S.Greed, i) } }
end
DROPS[700] = many
ROLLS[53] = { link = HELM, ms = 60000 }
fireEvent("START_LOOT_ROLL", 53, 60000)
local p = NeedyGreedyBoard.points[1]
check(boardShown() and p[1] == "LEFT" and p[2] == UIParent and p[3] == "LEFT" and p[4] == 30 and p[5] == 40,
  "the next new Drop opens the Board again, at the saved position")

-- Many Drops: the Board grows to 60 % of the screen, then scrolls.
check(math.abs(NeedyGreedyBoard:GetHeight() - 768 * 0.6) < 0.01, "12 Drops: the Board is 60 % of the screen high")
local scroller
for _, w in ipairs(widgets) do if w.scripts.OnMouseWheel and isInside(w, NeedyGreedyBoard) then scroller = w end end
scroller.scripts.OnMouseWheel(scroller, -1)
check(scroller:GetVerticalScroll() > 0, "the mouse wheel scrolls it")
for _ = 1, 50 do scroller.scripts.OnMouseWheel(scroller, -1) end
local bottom = scroller:GetVerticalScroll()
scroller.scripts.OnMouseWheel(scroller, -1)
check(scroller:GetVerticalScroll() == bottom, "not past the last card")
for _ = 1, 51 do scroller.scripts.OnMouseWheel(scroller, 1) end
check(scroller:GetVerticalScroll() == 0, "nor above the first")

-- Secret values on a card: "?" instead of an error.
local secretDrop = { lootListID = 30, itemHyperlink = SECRET, allPassed = false,
  rollInfos = { roller(SECRET, SECRET, SECRET, SECRET) } }
DROPS[700] = { secretDrop }
update(700, 30)
check(boardShown() and table.concat(boardTexts(), "|"):find("|?|?|?|", 1, true) and boardHas("|cffffffff?|r"),
  "a Drop with secret values shows \"?\" for its item, the Pick, the name and the Roll")

-- Item name colours: the newer "|cnIQ4:" quality tag is kept; a link without a
-- colour takes the colour of the item's quality.
C_Item.GetItemQualityByID = function(itemID) if itemID == 2 then return 3 end end
_G.ITEM_QUALITY_COLORS = { [3] = { hex = "|cff0070dd", r = 0, g = 0.44, b = 0.87 } }
DROPS[700] = {
  { lootListID = 31, itemHyperlink = "|cnIQ4:|Hitem:1::::::::60:::::|h[Epic Thing]|h|r", allPassed = false, rollInfos = {} },
  { lootListID = 32, itemHyperlink = "|Hitem:2::::::::60:::::|h[Plain Thing]|h", allPassed = false, rollInfos = {} },
}
update(700, 31)
update(700, 32)
check(boardHas("|cnIQ4:Epic Thing|r") and boardHas("|cff0070ddPlain Thing|r"),
  "item names keep their quality colour, also with the newer link format or none in the link")
DROPS[700] = { secretDrop }
update(700, 30)

-- A client with item icons only as the global GetItemIcon.
local savedItem = C_Item
_G.C_Item, _G.GetItemIcon = nil, function(itemID) return "global:" .. itemID end
secretDrop.itemHyperlink = PANTS
update(700, 30)
local globalIcon = false
for _, w in ipairs(widgets) do if w.texture == "global:16922" and w:IsVisible() then globalIcon = true end end
check(globalIcon, "without C_Item the card takes the item's icon from GetItemIcon")
_G.C_Item, _G.GetItemIcon = savedItem, nil

-- History across a /reload ----------------------------------------------------------

-- /reload: NeedyGreedyDB comes back as saved, the AddOns load again.
local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end
local function reload(isInitialLogin)
  for _, w in ipairs(widgets) do w.events = {} end -- the old UI is gone
  NeedyGreedyDB = copy(NeedyGreedyDB)
  login(isInitialLogin == true)
end

instance, zoneText = "Molten Core", "Molten Core"
local before = storedCount()
ENCOUNTERS = { { encounterID = 800, encounterName = "Majordomo Executus" } }
local cloak = { lootListID = 1, itemHyperlink = SULFURAS, allPassed = false,
  winner = roller("Dee", "PRIEST", S.Greed, 70, true), rollInfos = { roller("Dee", "PRIEST", S.Greed, 70, true) } }
local helm2 = { lootListID = 2, itemHyperlink = HELM, allPassed = false, rollInfos = { roller("Dee", "PRIEST", S.NoRoll) } }
DROPS = { [800] = { cloak, helm2 } }
update(800, 1)
update(800, 1)
update(800, 2)
check(storedCount() == before + 1 and storedCount("800:1:17182") == 1, "repeated updates store a Drop only once")
-- The helm's Drop finishes during the reload, and the player is in Orgrimmar afterwards.
helm2.rollInfos = { roller("Dee", "PRIEST", S.Pass) }
helm2.allPassed = true
instance, zoneText = nil, "Orgrimmar"
wallClock = wallClock + 60
reload()
check(storedCount() == before + 2 and storedCount("800:1:17182") == 1 and storedCount("800:2:16921") == 1,
  "after a /reload the History is still there and the Drop that finished during it is added, nothing twice")
check(stored("800:2:16921").zone == "Molten Core" and stored("800:2:16921").time == wallClock,
  "the Drop caught up after the reload keeps its boss kill's zone, and the time it was stored at")
reload()
check(storedCount() == before + 2, "another /reload adds nothing")

-- The next week (the player in Orgrimmar): a fresh login with an empty loot history, the same boss drops the same item first.
ENCOUNTERS, DROPS = {}, {}
wallClock = wallClock + 7 * 86400
reload(true)
ENCOUNTERS = { { encounterID = 800, encounterName = "Majordomo Executus" } }
DROPS = { [800] = { cloak } }
update(800, 1)
check(storedCount("800:1:17182") == 2, "after a fresh login the same Drop key from a new kill is a new Drop")

-- Module Tab ----------------------------------------------------------------------

ng("")
hub = OmnyForeverHub
local function tabTexts() return visibleTexts(OmnyForeverHub) end
local function tabHas(text) return has(tabTexts(), text) end
-- The close delay the tab shows (the text between - and +).
local function delayShown()
  local texts = tabTexts()
  for i, t in ipairs(texts) do if t == "-" then return texts[i + 1] end end
end
-- The visible button of the Hub labelled text.
local function button(text)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.label and w.label.text == text and w:IsVisible() and isInside(w, OmnyForeverHub) then
      return w
    end
  end
end
-- The History's header lines on the tab (they hold " · "), top first.
local function headers()
  local list = {}
  for _, t in ipairs(tabTexts()) do if t:find(" · ", 1, true) then list[#list + 1] = t end end
  return list
end
local function historyList()
  for _, w in ipairs(widgets) do
    if w.kind == "ScrollFrame" and w.scripts.OnMouseWheel and isInside(w, OmnyForeverHub) then return w end
  end
end
local function wheel(delta, times)
  local list = historyList()
  for _ = 1, times or 1 do list.scripts.OnMouseWheel(list, delta) end
end

local majordomo = "Majordomo Executus · Orgrimmar · " .. os.date("%d.%m. %H:%M", wallClock) .. " · Omny-DieAldor"
check(headers()[1] == majordomo and tabHas("|cffff8000Sulfuras, Hand of Ragnaros|r"),
  "the History in the tab: the newest boss kill first, its header \"Boss · Zone · date time · character\", its Drops as cards")
check(tabHas(storedCount() .. " Drops  -  scroll for more") and not tabHas("No Drops yet"),
  "the tab counts the stored Drops and says the list scrolls")
local cardWidths = {}
for _, w in ipairs(widgets) do
  if w.look and w.width and w:IsVisible() and isInside(w, OmnyForeverHub) then cardWidths[w.width] = true end
end
check(cardWidths[806] and next(cardWidths, next(cardWidths)) == nil, "the History's cards are as wide as the list (806)")
local top = table.concat(tabTexts(), "|")
wheel(1)
check(table.concat(tabTexts(), "|") == top, "the mouse wheel does not scroll above the newest kill")
wheel(-1, 60)
local bottomTexts = table.concat(tabTexts(), "|")
wheel(-1)
check(table.concat(tabTexts(), "|") == bottomTexts, "nor past the oldest one")
local seenHeaders = table.concat(headers(), "|")
check(seenHeaders:find("Lucifron · Molten Core", 1, true) and tabHas("|cfffff468?|r"),
  "scrolled down: the oldest kills; a name the game hid shows as \"?\"")
wheel(1, 60)
check(headers()[1] == majordomo, "and back up to the newest kill")

-- The close delay: -/+ (Shift: 5), 0 to 60, saved per account, read by the Board at once.
check(tabHas("Close the Board") and tabHas("s after the last Winner") and delayShown() == "10", "the close delay shows 10 s by default")
for _ = 1, 7 do button("-"):Click() end
check(NeedyGreedyDB.closeDelay == 3 and delayShown() == "3", "- lowers it a second at a time")
shift = true
button("+"):Click()
shift = false
check(NeedyGreedyDB.closeDelay == 8, "Shift-click on + raises it by 5")
for _ = 1, 20 do button("-"):Click() end
check(NeedyGreedyDB.closeDelay == 0, "not below 0")
for _ = 1, 70 do button("+"):Click() end
check(NeedyGreedyDB.closeDelay == 60, "not above 60")
shift = true
for _ = 1, 11 do button("-"):Click() end
shift = false
for _ = 1, 2 do button("-"):Click() end
check(NeedyGreedyDB.closeDelay == 3 and delayShown() == "3", "set to 3 s")

-- A real Drop with the delay at 3 s; the open tab lists it once it is finished.
clock = 9000
local GOLEMAGG = "|cffa335ee|Hitem:17203::::::::60:::::|h[Sulfuron Ingot]|h|r"
ENCOUNTERS = { { encounterID = 900, encounterName = "Golemagg the Incinerator", startTime = 8990 } }
local ingot = { lootListID = 1, itemHyperlink = GOLEMAGG, allPassed = false, rollInfos = { roller("Ann", "MAGE", S.NoRoll) } }
DROPS = { [900] = { ingot } }
ROLLS = { [60] = { link = GOLEMAGG, ms = 60000 } }
fireEvent("START_LOOT_ROLL", 60, 60000)
check(boardShown(), "a new Drop opens the Board")
ingot.rollInfos = { roller("Ann", "MAGE", S.Greed, 55, true) }
ingot.winner = roller("Ann", "MAGE", S.Greed, 55, true)
ROLLS = {}
fireEvent("CANCEL_LOOT_ROLL", 60)
update(900, 1)
at(9002.9)
check(boardShown(), "with the delay at 3 s the Board is still open 2.9 s after the Winner")
at(9003)
check(not boardShown(), "and closes 3 s after it")
check(headers()[1]:find("^Golemagg the Incinerator · ") ~= nil and tabHas("|cffa335eeSulfuron Ingot|r"),
  "the open tab lists the new Drop at the top by itself")

-- Preview: sample Drops solo; a real Drop replaces them.
button("Preview"):Click()
check(boardShown() and boardHas("Leggings of Transcendence") and boardHas("42 s") and pickLabels():find("Waiting", 1, true)
  and boardHas("Bindings of the Windseeker") and boardHas(STAR) and boardHas("All Passed"),
  "Preview opens the Board with samples: one running with Picks and Waiting, one with a Winner, one All Passed")
at(9100)
check(boardShown() and boardHas("Arcanist Belt"), "the Preview stays open past the close delay")
local zg = { lootListID = 2, itemHyperlink = HELM, allPassed = false, rollInfos = { roller("Ann", "MAGE", S.NoRoll) } }
DROPS[900] = { ingot, zg }
ROLLS = { [61] = { link = HELM, ms = 60000 } }
fireEvent("START_LOOT_ROLL", 61, 60000)
check(boardShown() and boardHas("Halo of Transcendence") and not boardHas("Arcanist Belt")
  and not boardHas("Leggings of Transcendence"), "a real Drop replaces the samples")
NeedyGreedyBoard.close:Click()
ROLLS = {}
fireEvent("CANCEL_ALL_LOOT_ROLLS")

-- The close delay survives a /reload.
reload()
ng("")
check(NeedyGreedyDB.closeDelay == 3 and delayShown() == "3", "the close delay survives a /reload")

-- Clear History: asks first.
local count = storedCount()
button("Clear History"):Click()
check(tabHas("Clear the whole History?") and button("Clear") and button("Cancel"), "Clear History asks first")
button("Cancel"):Click()
check(not tabHas("Clear the whole History?") and storedCount() == count and #headers() > 0, "Cancel keeps the History")
button("Clear History"):Click()
button("Clear"):Click()
check(storedCount() == 0 and #headers() == 0 and not tabHas("Clear the whole History?"),
  "Clear empties the History and the list")
check(tabHas("No Drops yet. The Board opens by itself when your group rolls on loot."),
  "the empty History says the Board opens by itself")
update(900, 1)
check(storedCount() == 0, "the Drops the loot history still reports do not come back")

-- Stats ----------------------------------------------------------------------------

-- The tab's texts without colour codes.
local function plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function tabShows(text)
  for _, t in ipairs(tabTexts()) do if plain(t):find(text, 1, true) then return true end end
  return false
end

check(NeedyGreedyDB.view == nil and tabHas("No Drops yet. The Board opens by itself") and not tabShows("YOU"),
  "the tab shows the History until the Stats are chosen")
button("Stats"):Click()
check(NeedyGreedyDB.view == "Stats" and tabShows("YOU") and not tabHas("No Drops yet. The Board opens by itself"),
  "the switch shows the Stats instead of the History and keeps the choice")
check(tabHas("Close the Board") and button("Preview") and button("Clear History") and button("History"),
  "the settings row and the switch stay above the Stats")
check(tabHas("|cfff48cbaOmny|r") and tabShows("No Drops yet for Omny") and not tabShows("Need Win Rate"),
  "the You card of a character without Drops: the name in class colour and \"No Drops yet for Omny\"")
reload()
ng("")
check(tabShows("YOU") and tabShows("No Drops yet for Omny"), "after a /reload the tab opens on the Stats again")

-- Four Drops of one boss kill; the open Stats follow each one.
clock, wallClock = 9500, wallClock + 3600
ENCOUNTERS = { { encounterID = 950, encounterName = "Ragnaros", startTime = 9490 } }
local function finished(listID, rollInfos, winner)
  return { lootListID = listID, itemHyperlink = HELM, allPassed = winner == nil, winner = winner, rollInfos = rollInfos }
end
local function won(name, class, state, roll) return roller(name, class, state, roll, true) end
DROPS = { [950] = {
  finished(1, { won("Omny", "PALADIN", S.NeedMainSpec, 91), roller("Ann", "MAGE", S.Greed, 40) },
    won("Omny", "PALADIN", S.NeedMainSpec, 91)),
} }
update(950, 1)
check(tabShows("Drops 1") and tabShows("Wins 1") and not tabShows("No Drops yet for Omny"),
  "a new Drop shows in the open You card at once")
table.insert(DROPS[950], finished(2, { won("Ann", "MAGE", S.NeedMainSpec, 80), roller("Omny", "PALADIN", S.NeedOffSpec, 12) },
  won("Ann", "MAGE", S.NeedMainSpec, 80)))
table.insert(DROPS[950], finished(3, { won("Ann", "MAGE", S.Greed, 55), roller("Omny", "PALADIN", S.Pass) },
  won("Ann", "MAGE", S.Greed, 55)))
table.insert(DROPS[950], finished(4, { won("Dee", "PRIEST", S.NeedMainSpec, 70), roller("Omny", "PALADIN", S.NeedMainSpec, 30) },
  won("Dee", "PRIEST", S.NeedMainSpec, 70)))
update(950, 4)
check(tabShows("Drops 4") and tabShows("Wins 1") and tabShows("Need 75%") and tabShows("Greed 0%") and tabShows("Pass 25%"),
  "the You card: Drops, Wins and the Need, Greed and Pass Rate")
check(tabShows("Need Win Rate 33%") and tabShows("Average Roll 44.3 (fair 50.5)") and tabShows("Dry Streak 2 (longest 2)"),
  "the You card: Need Win Rate, Average Roll next to the fair 50.5, the Dry Streak now and the longest")

-- The player table: its rows top first, each "name|Drops|Wins|Need %|Need Win %|Ø Roll" (raw text).
local function tableRows()
  local list = {}
  for _, w in ipairs(widgets) do
    if w.cells and w:IsVisible() and isInside(w, OmnyForeverHub) then list[#list + 1] = w end
  end
  table.sort(list, function(a, b) return a.points[1][3] > b.points[1][3] end)
  for i, r in ipairs(list) do
    local texts = {}
    for c, fs in ipairs(r.cells) do texts[c] = fs.text end
    list[i] = table.concat(texts, "|")
  end
  return list
end
-- The names of the table's rows, top first, without colour codes.
local function tableNames()
  local list = {}
  for i, r in ipairs(tableRows()) do list[i] = plain(r):match("^[^|]*") end
  return table.concat(list, " ")
end
-- The table's header labelled title (with or without the sort arrow).
local function columnHeader(title)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.label and type(w.label.text) == "string" and w:IsVisible() and isInside(w, OmnyForeverHub)
      and (w.label.text == title or w.label.text:sub(1, #title + 3) == title .. " |T") then
      return w
    end
  end
end
local GREY = "|cff5c6370" -- the Style's faint colour
-- The visible row of the table showing player name.
local function rowOf(name)
  for _, w in ipairs(widgets) do
    if w.cells and w:IsVisible() and isInside(w, OmnyForeverHub) and plain(w.cells[1].text) == name then return w end
  end
end
local tableFrame = columnHeader("Player").parent
local rollHeader = columnHeader("Ø Roll")
local _, rollX = rollHeader:GetPoint()
check(tableFrame.sizeW == 806 and tableFrame.sizeH == 341 and rollX + rollHeader.sizeW > 780
  and rollX + rollHeader.sizeW <= 806, "the Stats table fills the page: 806x341, its columns spread to the right edge")

-- Pinned Players: the logged-in character was pinned by itself at login.
check(NeedyGreedyDB.pins.pinned.Omny == true and tableNames() == "Omny Ann Dee" and rowOf("Omny").pin.pinned
  and not rowOf("Ann").pin.pinned, "the own character is pinned by itself and stands on top of the table")
check(tableFrame.pinnedLine:IsVisible() and tableFrame.pinnedLine.points[1][3] == rowOf("Ann").points[1][3],
  "a thin line separates the Pinned Players from the rest")
rowOf("Omny").pin.scripts.OnEnter(rowOf("Omny").pin)
check(GameTooltip.shown and GameTooltip.text == "Unpin Omny", "hovering a pin says what a click does")
rowOf("Omny").pin.scripts.OnLeave(rowOf("Omny").pin)
rowOf("Omny").pin:Click()
check(NeedyGreedyDB.pins.pinned.Omny == nil and not rowOf("Omny").pin.pinned and not tableFrame.pinnedLine:IsVisible(),
  "a click on the pin unpins the own character; without Pinned Players there is no line")

check(tableNames() == "Ann Dee Omny",
  "the table lists every player of the History, most Wins first, ties by name")
check(tableRows()[1] == "|cff3fc7ebAnn|r|3|2|" .. GREY .. "33%|r|" .. GREY .. "100%|r|58.3",
  "a row: the name in class colour, Drops, Wins, Need %, Need Win % (grey under 5 Drops) and Ø Roll")
check(columnHeader("Wins").label.text:find("Arrow-Down", 1, true) ~= nil and columnHeader("Drops").label.text == "Drops",
  "the Wins header carries the sort arrow")

-- Cid only passes: no Need Win % and no Ø Roll.
table.insert(DROPS[950], finished(5, { won("Omny", "PALADIN", S.Greed, 61), roller("Cid", "ROGUE", S.Pass) },
  won("Omny", "PALADIN", S.Greed, 61)))
update(950, 5)
check(tableNames() == "Ann Omny Dee Cid" and tableRows()[4] == "|cfffff468Cid|r|1|0|" .. GREY .. "0%|r|" .. GREY .. "–|r|–",
  "the open table follows a new Drop; a player who never rolled shows \"–\" as Ø Roll")
check(tableRows()[2] == "|cfff48cbaOmny|r|5|2|60%|33%|48.5", "from 5 Drops on the percentages are not grey")

columnHeader("Drops"):Click()
check(tableNames() == "Omny Ann Cid Dee" and columnHeader("Drops").label.text:find("Arrow-Down", 1, true)
  and columnHeader("Wins").label.text == "Wins", "a click on a header sorts by that column, most first")
columnHeader("Drops"):Click()
check(tableNames() == "Cid Dee Ann Omny" and columnHeader("Drops").label.text:find("Arrow-Up", 1, true),
  "a second click reverses it")
columnHeader("Ø Roll"):Click()
check(tableNames() == "Dee Ann Omny Cid", "by Ø Roll: the highest first, a player without a Roll last")
columnHeader("Player"):Click()
check(tableNames() == "Ann Cid Dee Omny", "by Player: A to Z")

-- Many players: the table scrolls with the mouse wheel.
local crowd = {}
for i = 1, 24 do crowd[i] = roller(string.format("Zed%02d", i), "WARRIOR", S.Pass) end
table.insert(DROPS[950], finished(6, crowd))
update(950, 6)
local rowsShown = #tableRows()
check(rowsShown == 21 and tableNames():find("^Ann Cid Dee Omny Zed01"),
  "28 players: the table shows the first 21, as many as fit")
tableFrame.scripts.OnMouseWheel(tableFrame, -1)
check(tableNames():find("^Cid Dee Omny Zed01") and #tableRows() == rowsShown, "the mouse wheel scrolls it a row at a time")
for _ = 1, 30 do tableFrame.scripts.OnMouseWheel(tableFrame, -1) end
check(tableNames():find("Zed24$") and #tableRows() == rowsShown, "down to the last player, not past it")
for _ = 1, 30 do tableFrame.scripts.OnMouseWheel(tableFrame, 1) end
check(tableNames():find("^Ann Cid"), "and back up to the first")

-- Pinning friends by hand; "Pinned only".
rowOf("Zed03").pin:Click()
rowOf("Dee").pin:Click()
check(tableNames():find("^Dee Zed03 Ann Cid Omny Zed01 Zed02 Zed04") and NeedyGreedyDB.pins.pinned.Dee
  and tableFrame.pinnedLine.points[1][3] == rowOf("Ann").points[1][3],
  "pinned by hand: Dee and Zed03 on top, sorted by Player within the pinned block and within the rest")
check(button("Pinned only") and not button("Pinned only").on, "\"Pinned only\" is off at first")
button("Pinned only"):Click()
check(tableNames() == "Dee Zed03" and NeedyGreedyDB.pins.pinnedOnly == true and not tableFrame.pinnedLine:IsVisible(),
  "\"Pinned only\" hides everybody else")

-- After a /reload: the pins and "Pinned only" are still there; the unpinned own character is not pinned again.
reload()
ng("")
tableFrame = columnHeader("Player").parent
check(button("Pinned only").on and tableNames() == "Dee Zed03" and NeedyGreedyDB.pins.pinned.Omny == nil,
  "after a /reload the pins and \"Pinned only\" stay, the own character the player unpinned stays unpinned")
button("Pinned only"):Click()
check(tableNames():find("^Dee Zed03 Ann Omny Cid") and NeedyGreedyDB.pins.pinnedOnly == nil,
  "\"Pinned only\" off shows everybody again, sorted by Wins after the reload")
rowOf("Dee").pin:Click()
rowOf("Zed03").pin:Click()
button("Pinned only"):Click()
check(tableNames() == "" and tabHas("No Pinned Players yet. Pin one with the pin in front of the name."),
  "\"Pinned only\" without Pinned Players says how to pin one")
button("Pinned only"):Click()

button("Clear History"):Click()
button("Clear"):Click()
check(tabShows("No Drops yet for Omny") and not tabShows("Drops 4") and #tableRows() == 0 and tabHas("No players yet."),
  "Clear History clears the Stats at once: the You card and the table")
button("History"):Click()
check(NeedyGreedyDB.view == "History" and tabHas("No Drops yet. The Board opens by itself") and not tabShows("YOU"),
  "the switch goes back to the History")

io.write("\nsmoke passed\n")
