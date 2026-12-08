-- Smoke test: loads the whole AddOn against a stubbed WoW API and drives a few
-- events (login, mount, combat, dismount, combat end). Catches wiring errors
-- that the pure core tests cannot see. Run: luajit tests/smoke.lua
local CARROT, A, B = 11122, 1001, 1002

-- Permissive widget stub: every method exists and returns nothing useful.
local function widget()
  local w = { scripts = {}, shown = false, checked = false }
  return setmetatable(w, { __index = function(t, k)
    if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
    if k == "GetScript" then return function(self, name) return self.scripts[name] end end
    if k == "Show" then return function(self) self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end end
    if k == "Hide" then return function(self) self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end end
    if k == "IsShown" then return function(self) return self.shown end end
    if k == "IsVisible" then return function(self) return self.shown end end
    if k == "SetShown" then return function(self, on) if on then self:Show() else self:Hide() end end end
    if k == "SetText" then return function(self, t) self.text = t end end
    if k == "GetText" then return function(self) return self.text end end
    if k == "SetChecked" then return function(self, v) self.checked = v end end
    if k == "GetChecked" then return function(self) return self.checked end end
    if k == "CreateTexture" or k == "CreateFontString" then return function() return widget() end end
    if k == "SetSize" then return function(self, w, h) self.w, self.h = w, h end end
    if k == "SetWidth" then return function(self, w) self.w = w end end
    if k == "GetCenter" then return function() return 0, 0 end end
    if k == "GetEffectiveScale" then return function() return 1 end end
    return function() end
  end })
end

local frames = {}
local state = {
  mounted = false, combat = false, cursor = false,
  inv = { [13] = A, [14] = B },
  bags = { [0] = { CARROT } },
}
local timers = {}

_G.CreateFrame = function(_, name)
  local f = widget()
  frames[#frames + 1] = f
  f.events = {}
  f.RegisterEvent = function(self, e) self.events[e] = true end
  if name then _G[name] = f end
  return f
end
_G.Minimap, _G.UIParent, _G.GameTooltip, _G.UIErrorsFrame = widget(), widget(), widget(), widget()
_G.UISpecialFrames = {}
_G.tinsert = table.insert
local chat = {}
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}
_G.UnitName = function() return "Snowy" end
-- The Hub's Overview reads the AddOn list; this test only needs it to work.
_G.C_AddOns = {
  GetNumAddOns = function() return 0 end,
  GetAddOnInfo = function() end, IsAddOnLoaded = function() end, GetAddOnDependencies = function() end,
}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
_G.GetTime = function() return os.clock() * 1000 end
_G.IsMounted = function() return state.mounted end
_G.UnitOnTaxi = function() return false end
_G.InCombatLockdown = function() return state.combat end
_G.UnitAffectingCombat = function() return state.combat end
_G.GetInstanceInfo = function() return "Eastern Kingdoms", "none", 0, "", 5, 0, false, 0 end
_G.C_Map = { GetBestMapForUnit = function() return 1429 end }
_G.GetRealZoneText = function() return "Elwynn Forest" end
_G.GetSubZoneText = function() return "Goldshire" end
_G.IsShiftKeyDown = function() return false end
_G.GetCursorPosition = function() return 0, 0 end
_G.GetInventoryItemID = function(_, slot) return state.inv[slot] end
_G.IsInventoryItemLocked = function() return false end
_G.CursorHasItem = function() return state.cursor end
_G.ClearCursor = function() state.cursor = false end
-- WoW Forever 1.60: item functions exist only under C_Item (no globals).
_G.C_Item = {
  GetItemInfo = function(id) return "Item" .. id, "|Hitem:" .. id .. "|h[Item" .. id .. "]|h" end,
  -- itemID, type, subType, equipLoc, icon, classID, subClassID
  GetItemInfoInstant = function(id)
    if id == 6256 then return id, "Weapon", "Fishing Poles", "INVTYPE_2HWEAPON", 1, 2, 20 end
    if id == 19972 then return id, "Armor", "Cloth", "INVTYPE_HEAD", 1, 4, 1 end
    if id == 2002 or id == 3001 then return id, "Armor", "Leather", "INVTYPE_HAND", 1, 4, 2 end
    if id == 2001 then return id, "Weapon", "Swords", "INVTYPE_WEAPON", 1, 2, 7 end
    return id, "Armor", "Misc", "INVTYPE_TRINKET", 134400, 4, 0
  end,
}
-- Tooltip: remembers hooks and serves the lines set by the test; what an
-- AddOn writes into it is kept in `written`.
local tooltipLines, written = {}, {}
_G.GameTooltip.AddLine = function(_, text) written[#written + 1] = text end
_G.GameTooltip.AddDoubleLine = function(_, left, right) written[#written + 1] = left .. " = " .. right end
_G.GameTooltip.hooks = {}
_G.GameTooltip.HookScript = function(self, name, fn) self.hooks[name] = fn end
_G.GameTooltip.GetOwner = function() return _G.UIParent end
_G.GameTooltip.GetItem = function() return nil end
_G.GameTooltip.NumLines = function() return #tooltipLines end
_G.UnitExists = function() return false end
_G.UnitIsDead = function() return false end
setmetatable(_G, { __index = function(_, k)
  local i = type(k) == "string" and tonumber(k:match("^GameTooltipTextLeft(%d+)$"))
  if i then return { GetText = function() return tooltipLines[i] end } end
end })
_G.C_Container = {
  GetContainerNumSlots = function(bag) return state.bags[bag] and 16 or 0 end,
  GetContainerItemID = function(bag, slot) return state.bags[bag] and state.bags[bag][slot] end,
  PickupContainerItem = function() end,
}
local function bagRemove(id)
  for _, bag in pairs(state.bags) do for i = 1, 16 do if bag[i] == id then bag[i] = nil; return end end end
end
local function bagAdd(id)
  if not id then return end
  for i = 1, 16 do if state.bags[0][i] == nil then state.bags[0][i] = id; return end end
end
_G.C_Item.EquipItemByName = function(id, slot)
  assert(not state.combat, "equip attempted in combat")
  bagRemove(id); bagAdd(state.inv[slot]); state.inv[slot] = id
end
_G.PickupInventoryItem = function(slot)
  if not state.cursor then state.cursor = slot
  else state.inv[state.cursor], state.inv[slot] = state.inv[slot], state.inv[state.cursor]; state.cursor = false end
end

-- Loads an AddOn's files in TOC order, each receiving (addonName, ns).
local function loadAddOn(dir, addonName)
  local ns = {}
  for line in io.lines(dir .. addonName .. ".toc") do
    if line:match("%.lua%s*$") then
      assert(loadfile(dir .. (line:gsub("\\", "/"):gsub("%s+$", ""))))(addonName, ns)
    end
  end
  return ns
end
loadAddOn("../OmnyForever/", "OmnyForever") -- the Core first (## Dependencies)
local ns = loadAddOn("", "OmnyForever_BetaCarrot")

local function fire(event, ...)
  for _, f in ipairs(frames) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
  local pending = timers; timers = {}
  for _, fn in ipairs(pending) do fn() end
end

local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end

io.write("Smoke\n")

fire("PLAYER_LOGIN")
check(_G.BetaCarrotDB and _G.BetaCarrotDB.assignments.OpenWorld[13] == A, "login creates settings with Open World = current trinkets")

state.mounted = true
fire("PLAYER_MOUNT_DISPLAY_CHANGED")
check(state.inv[13] == CARROT, "mounting equips the Carrot into slot 13")

state.combat = true
state.mounted = false
fire("PLAYER_REGEN_DISABLED")
fire("PLAYER_MOUNT_DISPLAY_CHANGED")
check(state.inv[13] == CARROT, "dismounting in combat keeps the Carrot (Pending Swap)")
local sawPending = false
for _, m in ipairs(chat) do if m:find("Pending Swap") then sawPending = true end end
check(sawPending, "a Pending Swap notice is shown")
local PREFIX, prefixed = "|cffff9933BetaCarrot|r: ", true
for _, m in ipairs(chat) do
  if m:find("Pending Swap") and m:sub(1, #PREFIX) ~= PREFIX then prefixed = false end
end
check(prefixed, "chat lines keep BetaCarrot's orange prefix (Core Printer)")
check(_G.BetaCarrotPendingNotice:IsShown(), "the on-screen Pending Swap notice stays up during combat")

state.combat = false
fire("PLAYER_REGEN_ENABLED")
check(state.inv[13] == A, "combat end carries out the Pending Swap")
check(not _G.BetaCarrotPendingNotice:IsShown(), "the on-screen notice disappears after combat")

check(_G.BetaCarrotMinimapButton == nil and _G.BetaCarrotSettingsFrame == nil,
  "BetaCarrot has no minimap button and no window of its own")
local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "BetaCarrot" and registered[1].name == "BetaCarrot"
  and #registered[1].accent == 3 and registered[1].tab and registered[1].tooltip,
  "BetaCarrot registers itself with the Omny Forever Core, with a Module Tab and a tooltip section")

local function hover()
  written = {}
  _G.OmnyForeverMinimapButton.scripts.OnEnter(_G.OmnyForeverMinimapButton)
  return written
end
-- Where `line` stands in the tooltip lines (nil if absent), and how often.
local function find(lines, line)
  for i, l in ipairs(lines) do if l == line then return i end end
end
local function count(lines, line)
  local n = 0
  for _, l in ipairs(lines) do if l == line then n = n + 1 end end
  return n
end
local tip = hover()
local heading = find(tip, "BetaCarrot")
check(count(tip, "BetaCarrot") == 1 and tip[heading + 1] == "Running"
  and tip[heading + 2] == "Active Situations: Open World" and find(tip, "Trinket 1 = Item1001"),
  "the Omny Minimap Button tooltip has BetaCarrot's section once: Running, Active Situations, the slots")

SlashCmdList.BETACARROT("debug")
SlashCmdList.BETACARROT("")
local page = ns.UI.page
check(_G.OmnyForeverHub:IsShown() and page and page:IsShown(), "/carrot opens the Hub on the BetaCarrot tab")
check(_G.OmnyForeverHub.w == 840 and _G.OmnyForeverHub.h == 560 and page.hint.w == 598,
  "the tab stretches over the Core's page (840x560 Hub): the hint spans 838 - 200 list - 2 * 20 = 598")
check(page.heading.text == "Mounted" and not page.pausedSwitch.on and page.activeText.text:find("Active now:", 1, true),
  "the tab shows the selected Situation, the Paused switch off and the active Situations")
page.slots[13].button.scripts.OnClick(page.slots[13].button, "LeftButton")
check(_G.BetaCarrotItemPicker:IsShown(), "a click on a slot opens the item picker")
OmnyForever.OpenHub()
check(not page:IsShown() and not _G.BetaCarrotItemPicker:IsShown(), "switching to the Overview hides the tab and the picker")
SlashCmdList.BETACARROT("")
check(page:IsShown(), "/carrot switches the open Hub back to the BetaCarrot tab")
check(not page.resetOrder:IsShown(), "Reset is hidden while the Priority is the default")
page.moveUp.scripts.OnClick(page.moveUp)
check(_G.BetaCarrotDB.order[6] == "Mounted" and _G.BetaCarrotDB.order[7] == "Desert" and page.resetOrder:IsShown(),
  "Up moves the selected Situation (Mounted) one place higher and shows Reset")
page.resetOrder.scripts.OnClick(page.resetOrder)
check(_G.BetaCarrotDB.order[6] == "Desert" and _G.BetaCarrotDB.order[7] == "Mounted" and not page.resetOrder:IsShown(),
  "Reset brings back the default Priority")

chat = {}
SlashCmdList.BETACARROT("off")
check(_G.BetaCarrotDB.paused == true and chat[1]:find("Paused", 1, true), "/carrot off pauses BetaCarrot")
check(page.pausedSwitch.on and page.activeText.text:find("Paused", 1, true)
  and page.activeText.text:find("Active now:", 1, true), "the tab shows Paused at once, the active Situations still in view")
tip = hover()
check(tip[find(tip, "BetaCarrot") + 1] == "Paused - nothing is swapped (/carrot on resumes)"
  and not find(tip, "Trinket 1 = Item1001"), "the tooltip section shows Paused and no Equipment Slots")
state.mounted = true
fire("PLAYER_MOUNT_DISPLAY_CHANGED")
check(state.inv[13] == A, "nothing is swapped while Paused")
page.pausedSwitch.scripts.OnClick(page.pausedSwitch)
check(_G.BetaCarrotDB.paused == false and state.inv[13] == CARROT and not page.pausedSwitch.on,
  "the Paused switch resumes and the Carrot goes on at once, without a reload")
SlashCmdList.BETACARROT("off")
SlashCmdList.BETACARROT("on")
check(_G.BetaCarrotDB.paused == false and state.inv[13] == CARROT, "/carrot on resumes")
-- Carrot sits in the lower slot: mounting exchanges the slots instead of equipping twice.
state.mounted = false
fire("PLAYER_MOUNT_DISPLAY_CHANGED")
bagRemove(CARROT)
state.inv[13], state.inv[14] = A, CARROT
bagAdd(B)
state.mounted = true
fire("PLAYER_MOUNT_DISPLAY_CHANGED")
-- Exchange moves the Carrot up; slot 2 then follows Open World (B) from the bags.
local aInBags = false
for i = 1, 16 do if state.bags[0][i] == A then aInBags = true end end
check(state.inv[13] == CARROT and state.inv[14] == B and aInBags,
  "mounting with the Carrot in slot 14 exchanges the slots, then slot 2 follows Open World")

-- Fishing: the player puts the pole in hand, BetaCarrot adds the fishing hat.
local POLE, HAT, HELM, SWORD, GLOVES, MINING_GLOVES = 6256, 19972, 2003, 2001, 2002, 3001
state.mounted = false
state.inv[1], state.inv[10], state.inv[16] = HELM, GLOVES, SWORD
fire("PLAYER_EQUIPMENT_CHANGED") -- adopted into Open World (put on by hand)
local ow = _G.BetaCarrotDB.assignments.OpenWorld
check(ow[1] == HELM and ow[10] == GLOVES and ow[16] == SWORD, "items put on by hand are adopted into Open World")
_G.BetaCarrotDB.assignments.Fishing[1] = HAT
_G.BetaCarrotDB.assignments.Mining[10] = MINING_GLOVES
bagAdd(HAT); bagAdd(MINING_GLOVES); bagRemove(POLE)
state.inv[16] = POLE; bagAdd(SWORD)
fire("PLAYER_EQUIPMENT_CHANGED")
check(state.inv[1] == HAT and state.inv[16] == POLE, "a fishing pole in hand adds the fishing hat")
check(_G.BetaCarrotDB.assignments.OpenWorld[16] == SWORD, "the fishing pole is not adopted")
bagRemove(SWORD); state.inv[16] = SWORD; bagAdd(POLE)
fire("PLAYER_EQUIPMENT_CHANGED")
check(state.inv[1] == HELM, "taking the pole off brings the helmet back")

-- Gathering: mouseover of an ore vein puts on the mining gloves at once.
tooltipLines = { "Copper Vein", "Mining" }
_G.GameTooltip.shown = true
_G.GameTooltip.hooks.OnShow(_G.GameTooltip)
local pendingTimers = timers; timers = {}
for _, fn in ipairs(pendingTimers) do fn() end
check(state.inv[10] == MINING_GLOVES, "an ore vein mouseover puts on the mining gloves")
check(_G.BetaCarrotDB.assignments.OpenWorld[10] == GLOVES, "the mining gloves are not adopted")

-- Battleground: entering Warsong Gulch makes it active; tooltip, tab and /carrot debug show it.
-- The clock is moved past the Gathering Hold of the ore vein above, so Mining is over.
local later = GetTime() + 60
_G.GetTime = function() return later end
local function sideRow(label)
  for _, row in ipairs(ns.UI.sideRows) do
    if row.shown and row.label.text == label then return row end
  end
end
_G.GetInstanceInfo = function() return "Warsong Gulch", "pvp", 0, "", 20, 0, false, 489 end
fire("ZONE_CHANGED_NEW_AREA")
tip = hover()
check(tip[find(tip, "BetaCarrot") + 2] == "Active Situations: Battleground, Open World",
  "in a battleground the tooltip section lists Battleground")
local bgRow = sideRow("Battleground")
check(bgRow ~= nil, "the tab's Situation list has a Battleground row")
bgRow.scripts.OnClick(bgRow)
check(page.heading.text == "Battleground" and page.hint.text == "Active when in a battleground.",
  "selecting Battleground shows when it is active (the hint is generated from its Conditions)")
chat = {}
SlashCmdList.BETACARROT("debug")
local debugText = table.concat(chat, "\n")
check(debugText:find("Active Situations: Battleground > Open World", 1, true) and debugText:find("type=pvp", 1, true),
  "/carrot debug shows Battleground active and the instance type pvp")
check(debugText:find("Place: map ID 1429, instance ID 489, zone Elwynn Forest, subzone Goldshire", 1, true),
  "/carrot debug prints the map ID, instance ID, zone and subzone (for Place Conditions)")
check(debugText:find("Zone List: Warsong Gulch, instance ID 489 matches", 1, true),
  "/carrot debug says which Zone List entry the place is and whether its ID matches")
_G.GetInstanceInfo = function() return "Eastern Kingdoms", "none", 0, "", 5, 0, false, 0 end
fire("ZONE_CHANGED_NEW_AREA")

-- Situations from Conditions (version 4): the Plaguelands switch is gone, names come from the settings.
check(_G.BetaCarrotDB.version == 4 and _G.BetaCarrotDB.situations.UndeadArea and _G.BetaCarrotDB.plaguelands == nil,
  "the settings are version 4 with the Situations as data and no Plaguelands switch")
check(rawget(page, "plaguelandsSwitch") == nil, "the tab's footer has no Plaguelands switch any more")
check(ns.WoW.World().subZoneText == "Goldshire", "the world snapshot carries the subzone")
ns.Settings.RenameSituation(_G.BetaCarrotDB, "Mounted", "Riding")
state.mounted = true
fire("PLAYER_MOUNT_DISPLAY_CHANGED")
ns.UI.RefreshTab()
tip = hover()
check(sideRow("Riding") ~= nil and page.activeText.text:find("Riding", 1, true)
  and tip[find(tip, "BetaCarrot") + 2] == "Active Situations: Riding, Open World",
  "a renamed Situation shows its name in the list, the footer and the tooltip")

-- Ticket 06: the Gear / Conditions sub-views, the Conditions editor and the zone picker.
local db = _G.BetaCarrotDB
local grid, zp = ns.UI.conditions, _G.BetaCarrotZonePicker
local bar = page.conditionsView.bar
local function click(b, ...) b.scripts.OnClick(b, ...) end
local function select(label) click(assert(sideRow(label), "no list row " .. label)) end
local function isActiveNow(key)
  for _, k in ipairs(ns.App.result.active) do if k == key then return true end end
  return false
end
local function pickerRow(pred)
  for _, row in ipairs(zp.rows) do
    if row.shown and row.data and pred(row.data) then return row end
  end
end
local function places(key) return db.situations[key].conditions.Place.values end
local function hasPlace(key, pred)
  for _, entry in ipairs(places(key)) do if pred(entry) then return true end end
  return false
end
local function typeIn(box, text)
  box:SetText(text)
  if box.scripts.OnTextChanged then box.scripts.OnTextChanged(box, true) end
end

select("Desert")
check(page.gear.shown and not page.conditionsView.shown and page.subTabs.gear.underline.shown,
  "the Gear sub-view (today's slot view) is shown first")
click(page.subTabs.conditions)
check(page.conditionsView.shown and not page.gear.shown and page.subTabs.conditions.badge.text == 2
  and page.subTabs.gear.badge.text == 1, "the Conditions sub-view opens; the tabs count Conditions (2) and items (1)")
check(page.hint.text == "Active when mounted and in Durotar, The Barrens, Thousand Needles +6.",
  "the hint under the heading is generated from the Conditions")
check(grid.Mounted.state == "is" and grid.InstanceType.state == "ignore" and grid.Place.state == "is"
  and grid.FishingPole.state == "ignore" and grid.Gathering.state == "ignore",
  "all five building blocks are shown with Ignore / Is / Is not")
check(bar.tag.text.text == "PRESET" and not bar.reset.shown, "an unchanged Preset: tag PRESET, no Reset to Preset")
check(grid.Place.chips[1].label.text == "Durotar" and grid.Place.chips[9].shown and not grid.Place.more.shown
  and grid.Place.zones.shown, "Desert's nine Places are chips, with a Zones... button")

select("Undead Area")
check(page.conditionsView.shown and page.heading.text == "Undead Area", "the chosen sub-view stays when switching Situations")
click(grid.Place.zones)
check(zp:IsShown() and zp.title.text == "Place: Undead Area" and pickerRow(function(d) return d.kind == "group" end),
  "Zones... opens the zone picker window with the Zone List's groups")
typeIn(zp.search, "pest")
local western = pickerRow(function(d) return d.kind == "entry" and d.entry.mapID == 1422 end)
check(western and not western.data.ticked and western.other:GetText() == "Westliche Pestländer",
  "the search finds the Plaguelands by their deDE name")
click(western)
check(hasPlace("UndeadArea", function(e) return e.kind == "zone" and e.mapID == 1422 end)
  and pickerRow(function(d) return d.kind == "entry" and d.entry.mapID == 1422 end).data.ticked,
  "a click on a list entry adds the Place and ticks it")
check(page.hint.text == "Active when in Stratholme, Scholomance, Naxxramas, Western Plaguelands." and bar.tag.text.text == "PRESET, CHANGED"
  and bar.reset.shown, "the hint follows; the Preset is marked changed and offers Reset to Preset")
typeIn(zp.search, "")
check(not isActiveNow("UndeadArea"), "Undead Area is not active in Elwynn Forest")
click(zp.addCurrent)
check(hasPlace("UndeadArea", function(e) return e.kind == "zone" and e.mapID == 1429 end)
  and zp.message.text == "Elwynn Forest is in the Zone List: ticked there." and isActiveNow("UndeadArea"),
  "Add current zone ticks the list entry where you stand, and the Situation is active at once")
check(zp.here.text == "You are in Elwynn Forest (Goldshire)", "the picker says where you stand")
_G.C_Map.GetBestMapForUnit = function() return 9001 end
_G.GetRealZoneText = function() return "Forever Isle" end
fire("ZONE_CHANGED_NEW_AREA")
click(zp.addCurrent)
check(hasPlace("UndeadArea", function(e) return e.kind == "current" and e.mapID == 9001 and e.name == "Forever Isle" end)
  and zp.message.text == "Added Forever Isle (map ID 9001) from where you stand."
  and pickerRow(function(d) return d.kind == "own" and d.tag == "HERE" end),
  "Add current zone in a zone the list does not know adds a HERE entry under Your entries")
typeIn(zp.manual, "Booty Bay")
zp.manual.scripts.OnEnterPressed(zp.manual)
check(hasPlace("UndeadArea", function(e) return e.kind == "name" and e.text == "Booty Bay" end)
  and zp.message.text == "Added the name \"Booty Bay\" (zone or subzone, any case)." and zp.manual:GetText() == "",
  "a typed name (Enter) becomes a NAME entry")
local hereChip
for _, chip in ipairs(grid.Place.chips) do
  if chip.shown and chip.label.text == "Forever Isle" and chip.tag.text == "HERE" then hereChip = chip end
end
check(hereChip ~= nil, "the current entry is a chip with a HERE tag")
click(hereChip.remove)
check(not hasPlace("UndeadArea", function(e) return e.kind == "current" end), "the chip's x removes it")
typeIn(zp.manual, "12345")
click(zp.addTyped)
check(hasPlace("UndeadArea", function(e) return e.kind == "id" and e.id == 12345 end),
  "a typed number (Add) becomes an ID entry")
typeIn(zp.manual, "Tausend Nadeln")
click(zp.addTyped)
check(hasPlace("UndeadArea", function(e) return e.kind == "zone" and e.mapID == 1441 end)
  and zp.message.text == "\"Tausend Nadeln\" is Thousand Needles in the Zone List: ticked there.",
  "a typed name that is in the Zone List ticks that entry")
typeIn(zp.manual, "1446")
click(zp.addTyped)
check(hasPlace("UndeadArea", function(e) return e.kind == "zone" and e.mapID == 1446 end), "so does a typed list ID")
local count = #places("UndeadArea")
click(grid.Place.segments.isnot)
check(db.situations.UndeadArea.conditions.Place.negated and #places("UndeadArea") == count and grid.Place.state == "isnot"
  and page.hint.text:find("Active when not in ", 1, true), "Is not negates the Place Condition and keeps its values")
click(grid.Place.segments.is)
click(pickerRow(function(d) return d.kind == "own" and d.tag == "ID" end))
click(pickerRow(function(d) return d.kind == "own" and d.label == "\"Booty Bay\"" end))
check(not hasPlace("UndeadArea", function(e) return e.kind == "id" or e.kind == "name" end),
  "a click in Your entries removes a typed entry too")
zp.search.scripts.OnEscapePressed(zp.search)
check(not zp:IsShown(), "Esc in the picker's search box closes it")
click(grid.Place.zones)
click(zp.close)
check(not zp:IsShown(), "x closes the picker")
click(grid.Place.zones)
click(bar.reset)
local undead = db.situations.UndeadArea.conditions.Place
check(#undead.values == 3 and not undead.negated and not bar.reset.shown and bar.tag.text.text == "PRESET"
  and not zp:IsShown(), "Reset to Preset puts the Preset's Conditions back and closes the picker")
click(grid.Place.zones)
select("Raid")
check(not zp:IsShown(), "selecting another Situation closes the picker")

local dungeon
for _, option in ipairs(grid.InstanceType.options) do if option.value == "Dungeon" then dungeon = option end end
click(dungeon)
check(#db.situations.Raid.conditions.InstanceType.values == 2 and page.hint.text == "Active when in a raid or a dungeon.",
  "a click on a value option ticks it")
for _, option in ipairs(grid.InstanceType.options) do
  if option.value == "Dungeon" or option.value == "Raid" then click(option) end
end
check(grid.InstanceType.empty and grid.InstanceType.warn.shown and page.hint.text == "Never active until Instance Type has a value.",
  "an empty Condition is red (Pick at least one) and the hint says the Situation is never active")
click(grid.Gathering.segments.is)
check(db.situations.Raid.conditions.Gathering and grid.Gathering.empty, "Is on an ignored value block starts it empty (red)")
click(grid.Gathering.segments.ignore)
check(db.situations.Raid.conditions.Gathering == nil and not grid.Gathering.empty, "Ignore removes the Condition")

check(isActiveNow("Mounted"), "Riding (Mounted) is active while mounted")
select("Riding")
click(grid.Mounted.segments.isnot)
check(not isActiveNow("Mounted") and state.inv[13] ~= CARROT, "Is not takes effect at once: the Carrot comes off")
click(grid.Mounted.segments.is)
check(isActiveNow("Mounted") and state.inv[13] == CARROT, "Is brings it back")

local own = ns.Settings.CreateSituation(db)
ns.UI.RefreshTab()
select("New Situation")
check(page.hint.text == "No Conditions yet: never active." and bar.tag.text.text == "OWN SITUATION",
  "an own Situation shows in the list, tagged OWN SITUATION, never active without Conditions")
click(grid.Place.segments.is)
check(zp:IsShown() and zp.title.text == "Place: New Situation" and page.hint.text == "Never active until Place has a value.",
  "Is on Place opens the picker at once")
click(grid.Place.segments.ignore)
check(not zp:IsShown() and db.situations[own].conditions.Place == nil, "Ignore on Place closes it")
local eastern = {}
for _, entry in ipairs(ns.ZoneList.ENTRIES) do
  if ns.ZoneList.GroupOf(entry) == "EasternKingdoms" then eastern[#eastern + 1] = entry end
end
ns.Settings.SetCondition(db, own, "Place", { negated = false, values = eastern })
ns.UI.RefreshTab()
local more = grid.Place.more.label.text
local hidden = tonumber(more and more:match("^%+(%d+) more$") or "")
local chipsShown = 0
for _, chip in ipairs(grid.Place.chips) do if chip.shown then chipsShown = chipsShown + 1 end end
check(grid.Place.more.shown and hidden and chipsShown + hidden == 25 and chipsShown > 0,
  "Places that do not fit in three lines are summed up as '+n more'")
click(grid.Place.segments.ignore)
click(grid.Place.segments.isnot)
check(#db.situations[own].conditions.Place.values == 25 and db.situations[own].conditions.Place.negated and not zp:IsShown(),
  "a misclick on Ignore loses nothing: Is not brings the 25 Places back (no picker)")

select("Open World")
check(page.conditionsView.openWorld.shown and not grid.Mounted.shown and not bar.shown
  and page.hint.text == "Always active; base equipment, adopts items you put on by hand.",
  "Open World shows a short text instead of the Conditions")
click(page.subTabs.gear)
check(page.gear.shown and not page.conditionsView.shown, "back to the Gear sub-view")

for _ = 1, 5 do ns.Settings.CreateSituation(db) end
ns.UI.RefreshTab()
local rowsShown = 0
for _, row in ipairs(ns.UI.sideRows) do if row.shown then rowsShown = rowsShown + 1 end end
check(#db.order == 17 and rowsShown == 15 and not sideRow("Open World"), "the list shows 15 of 17 Situations")
ns.UI.sideRows[1].scripts.OnMouseWheel(ns.UI.sideRows[1], -1)
ns.UI.sideRows[1].scripts.OnMouseWheel(ns.UI.sideRows[1], -1)
check(ns.UI.sideRows[1].number.text == 3 and sideRow("Open World") ~= nil, "the mouse wheel scrolls the list")
select("Raid")
for _ = 1, 3 do click(page.moveDown) end
check(db.order[17] == "OpenWorld" and db.order[16] == "Raid" and sideRow("Raid") ~= nil, "Down moves Raid to 16, still in view")
for _ = 1, 15 do click(page.moveUp) end
check(db.order[1] == "Raid" and ns.UI.sideRows[1].label.text == "Raid" and ns.UI.sideRows[1].selectedBg.shown,
  "Up to the top scrolls the list along, so the selected Situation stays in view")

-- Ticket 07: + New, rename, move, delete, + Preset, and a reload.
local function orderOf(key) for i, k in ipairs(db.order) do if k == key then return i end end end
local function enter(box, text) typeIn(box, text); box.scripts.OnEnterPressed(box) end
local box, confirm, menu = page.renameBox, _G.BetaCarrotDeleteConfirm, page.presetMenu
check(page.presetButton.label.text == "+ Preset", "+ Preset is plain while no Preset is deleted")

click(page.newButton)
local new = db.order[1]
check(db.situations[new] and db.situations[new].name == "New Situation 7" and page.heading.text == "New Situation 7",
  "+ New puts a numbered 'New Situation' on top and selects it")
check(page.conditionsView.shown and box.shown and box.text == "New Situation 7" and not page.heading.shown
  and page.hint.text == "No Conditions yet: never active." and page.conditionsView.bar.tag.text.text == "OWN SITUATION",
  "it opens the Conditions sub-view with the name in the rename box; never active until it has a Condition")
enter(box, "  Riding in Tanaris  ")
check(db.situations[new].name == "Riding in Tanaris" and page.heading.shown and not box.shown
  and sideRow("Riding in Tanaris") ~= nil, "Enter saves the name (trimmed); list and heading follow")
click(page.headingButton)
check(box.shown and box.text == "Riding in Tanaris", "a click on the name opens the rename box")
typeIn(box, "Something else")
box.scripts.OnEscapePressed(box)
check(db.situations[new].name == "Riding in Tanaris" and not box.shown, "Esc cancels")
click(page.renameButton)
enter(box, "riding")
check(db.situations[new].name == "Riding in Tanaris", "a taken name (any case) keeps the old one")
click(page.renameButton)
enter(box, "   ")
check(db.situations[new].name == "Riding in Tanaris", "an empty name keeps the old one")
click(page.renameButton)
enter(box, string.rep("x", 29))
check(db.situations[new].name == "Riding in Tanaris", "a name over 28 characters keeps the old one")
click(page.renameButton)
typeIn(box, "Tanaris Ride")
click(page.moveDown)
check(db.situations[new].name == "Tanaris Ride" and not box.shown and orderOf(new) == 2,
  "Down while renaming saves the name, then moves it one place lower")

ns.Settings.SetSlot(db, new, 13, A)
click(page.deleteButton)
check(confirm:IsShown() and confirm.question.text == "Delete Tanaris Ride?"
  and confirm.detail.text == "Its gear (1 item) is forgotten. This cannot be undone.",
  "Delete asks in a popup, naming the gear that is forgotten")
click(confirm.cancel)
check(not confirm:IsShown() and db.situations[new], "Cancel keeps it")
local below = db.order[3]
click(page.deleteButton)
click(confirm.delete)
check(not confirm:IsShown() and db.situations[new] == nil and db.assignments[new] == nil and orderOf(new) == nil,
  "Delete removes the Situation, its Assignment and its place in the Priority")
check(page.heading.text == db.situations[below].name and db.order[2] == below,
  "the Situation that takes its place is selected")

select("Desert")
click(page.deleteButton)
check(confirm.detail.text == "Its gear (1 item) is forgotten. You can add the Preset again with + Preset (with empty gear).",
  "deleting a Preset says it can come back")
click(confirm.delete)
check(db.situations.Desert == nil and page.presetButton.label.text == "+ Preset (1)",
  "+ Preset counts the deleted Preset")
click(page.presetButton)
check(menu.catcher:IsShown() and menu.rows[1].shown and menu.rows[1].name.text == "Desert"
  and (menu.rows[2] == nil or not menu.rows[2].shown), "+ Preset opens a menu of the deleted Presets")
click(menu.catcher)
check(not menu.catcher:IsShown(), "a click beside the menu closes it")
click(page.presetButton)
click(menu.rows[1])
check(db.situations.Desert and #db.situations.Desert.conditions.Place.values == 9
  and next(db.assignments.Desert) == nil and db.order[orderOf("Desert") + 1] == "Mounted"
  and page.heading.text == "Desert" and not menu.catcher:IsShown() and page.presetButton.label.text == "+ Preset",
  "a re-added Preset comes with its Preset Conditions, empty gear, at its default place, selected")

for _ = 1, 5 do ns.UI.sideRows[1].scripts.OnMouseWheel(ns.UI.sideRows[1], -1) end -- 17 Situations: scroll to the end
select("Open World")
check(page.fixedTag.shown and not page.renameButton.shown and not page.deleteButton.shown and not page.headingButton.shown,
  "Open World shows FIXED instead of Rename / Delete")
click(page.headingButton)
check(not box.shown, "Open World's name cannot be clicked to rename")
click(page.newButton)
local kept = db.order[1]
enter(box, "Fishing in Tanaris")
ns.Settings.SetSlot(db, kept, 1, HAT)
click(page.moveDown)
ns.Settings.SetBlockState(db, kept, "Mounted", "is")

-- A reload: the saved table comes back as a copy (SavedVariables) and goes through PLAYER_LOGIN.
local function copy(v)
  if type(v) ~= "table" then return v end
  local c = {}
  for k, x in pairs(v) do c[k] = copy(x) end
  return c
end
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
local function nameUsed(saved, name)
  for _, situation in pairs(saved.situations) do if situation.name == name then return true end end
  return false
end
local before = copy(db)
_G.BetaCarrotDB = copy(db)
fire("PLAYER_LOGIN")
local after = _G.BetaCarrotDB
check(after ~= db and same(after.order, before.order) and same(after.situations, before.situations)
  and same(after.assignments, before.assignments) and after.situations[kept].name == "Fishing in Tanaris"
  and after.order[2] == kept and after.assignments[kept][1] == HAT and after.situations[kept].conditions.Mounted
  and after.situations.Desert and not nameUsed(after, "Tanaris Ride"),
  "a reload keeps names, order, gear, Conditions and deletions")

-- Hand Override: in Scholomance the player swaps the Undead Area trinket for another by hand.
local SEAL, MARK = 13209, 23206
state.mounted = false
_G.BetaCarrotDB.assignments.UndeadArea[13] = SEAL
bagAdd(SEAL); bagAdd(MARK)
_G.GetInstanceInfo = function() return "Scholomance", "party", 1, "", 5, 0, false, 289 end
fire("ZONE_CHANGED_NEW_AREA")
check(state.inv[13] == SEAL, "entering Scholomance equips the Undead Area trinket")
bagRemove(MARK); bagAdd(state.inv[13]); state.inv[13] = MARK
chat = {}
fire("PLAYER_EQUIPMENT_CHANGED")
check(state.inv[13] == MARK and table.concat(chat, "\n"):find("put on by hand", 1, true),
  "a trinket swapped in by hand in Scholomance stays (Hand Override) and the chat says so")
SlashCmdList.BETACARROT("reset")
check(state.inv[13] == SEAL, "/carrot reset brings the Undead Area trinket back")
_G.GetInstanceInfo = function() return "Eastern Kingdoms", "none", 0, "", 5, 0, false, 0 end

io.write("\nsmoke passed\n")
