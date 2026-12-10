-- Smoke test: loads the Core and DustBuster in TOC order against a stubbed WoW
-- API (with a fake Auctionator of the real signatures, then without it) and
-- checks the wiring the pure tests cannot see: the tooltip lines of items in
-- bags and from links, a character with and without enchanting, /dust,
-- /dust debug and /dust <item link>, the Module Tab.
-- Run from the Module folder: luajit tests/smoke.lua
local chat = {}
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}

local SECRET = setmetatable({}, {
  __tostring = function() error("attempt to read a secret value") end,
  __concat = function() error("attempt to concatenate a secret value") end,
  __eq = function() error("attempt to compare a secret value") end,
  __index = function() error("attempt to index a secret value") end,
})
_G.issecretvalue = function(v) return rawequal(v, SECRET) end

local KNOWN_EVENTS = {}
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED",
  "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
  "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "GET_ITEM_INFO_RECEIVED" }) do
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
function Widget:HookScript(name, fn) self.scripts[name] = fn end
function Widget:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Widget:Hide() self.shown = false end
function Widget:IsShown() return self.shown end
function Widget:IsVisible() return self.shown and (self.parent == nil or self.parent:IsVisible()) end
function Widget:SetText(text) self.text = text end
function Widget:GetText() return self.text end
function Widget:CreateTexture() return newWidget("Texture", self) end
function Widget:CreateFontString() return newWidget("FontString", self) end
function Widget:GetParent() return self.parent end
function Widget:GetID() return self.id or 0 end
function Widget:GetFrameLevel() return 1 end
_G.UIParent = newWidget("Frame")
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent)
  local w = newWidget(kind, parent, name)
  if name then _G[name] = w end
  return w
end
_G.UISpecialFrames, _G.tinsert = {}, table.insert
_G.GameTooltip = { SetOwner = function() end, AddLine = function() end, Show = function() end, Hide = function() end }
_G.C_Timer = { After = function() end }
_G.hooksecurefunc = function(a, b, c)
  local t, name, fn = a, b, c
  if type(a) == "string" then t, name, fn = _G, a, b end
  local orig = t[name]
  t[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
_G.C_AddOns = {
  GetNumAddOns = function() return 0 end,
  GetAddOnInfo = function() end, IsAddOnLoaded = function() end, GetAddOnDependencies = function() end,
}
local function fireEvent(event, ...)
  for _, f in ipairs(widgets) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end

-- Tooltips: the post call DustBuster hooks, and a tooltip collecting lines.
_G.Enum = { TooltipDataType = { Item = 0 } }
local postCalls = {}
_G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) postCalls[#postCalls + 1] = fn end }
local function hover(data, owner)
  local lines = {}
  local tip = {
    GetOwner = function() return owner end,
    AddLine = function(_, text) lines[#lines + 1] = text end,
    AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. " | " .. r end,
  }
  for _, fn in ipairs(postCalls) do fn(tip, data) end
  return lines
end

-- The world ----------------------------------------------------------------------------

local playerName, surname = "Omny", "Bonk"
_G.UnitName = function(unit) if unit == "player" then return playerName, surname end end
_G.time = function() return 1765000000 end
_G.ITEM_SOULBOUND = "Soulbound"

-- Items: name, link, quality, level, minLevel, type, subType, stack, equipLoc, texture, vendor, class, subclass, bind.
local ITEMS = {
  [9881] = { "Sorcerer Mantle", "|cff1eff00|Hitem:9881::::::::|h[Sorcerer Mantle]|h|r", 2, 41, 36, "Armor", "Cloth", 1,
    "INVTYPE_SHOULDER", 1, 3464, 4, 1, 2 },
  [12927] = { "Truestrike Shoulders", "|cff0070dd|Hitem:12927::::::::|h[Truestrike Shoulders]|h|r", 3, 61, 56, "Armor",
    "Leather", 1, "INVTYPE_SHOULDER", 1, 9000, 4, 2, 1 },
  [2589] = { "Linen Cloth", "|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r", 1, 5, 0, "Trade Goods", "Cloth", 20, "", 1,
    13, 7, 5, 0 },
  [777] = { "Secret Thing", SECRET, SECRET, SECRET, 1, "", "", 1, "", 1, SECRET, SECRET, 1, SECRET },
}
_G.C_Item = {
  GetItemInfo = function(item)
    local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
    local i = ITEMS[id]
    if i then return unpack(i, 1, 14) end
  end,
}

local skill = nil
_G.C_SkillInfo = { GetSkillLineInfoByID = function(id)
  if id == 333 and skill then return { name = "Enchanting", rank = skill, maxRank = 225, skillID = 333 } end
end }

-- Auctionator, with its real signatures (callerID first, errors on wrong types).
local PRICES = { [11137] = 1500, [11174] = 2500, [11177] = 1500, [14344] = 30000, [20725] = 200000 }
local AGES = { [11137] = 1, [11174] = 3, [11177] = 0, [14344] = 2, [20725] = 9 }
local callers = {}
local dbUpdate -- what DustBuster asked Auctionator to call after a scan
local auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(caller, id)
    assert(type(caller) == "string" and type(id) == "number", "usage")
    callers[caller] = true
    return PRICES[id]
  end,
  GetAuctionAgeByItemID = function(caller, id)
    assert(type(caller) == "string" and type(id) == "number", "usage")
    return AGES[id]
  end,
  RegisterForDBUpdate = function(caller, fn) assert(type(fn) == "function"); dbUpdate = fn end,
} } }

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
local function login()
  widgets, postCalls = {}, {}
  _G.OmnyForever = nil
  loadAddOn("../OmnyForever/", "OmnyForever")
  loadAddOn("", "OmnyForever_DustBuster")
  fireEvent("PLAYER_LOGIN")
  fireEvent("PLAYER_ENTERING_WORLD", true, false)
end

local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end
local function has(lines, text)
  for _, l in ipairs(lines) do if l:find(text, 1, true) then return true end end
end
local function chatHas(text) return has(chat, text) end

print = _G.print
io.write("Smoke\n")

-- An Enchanter with 150 skill, Auctionator installed.
_G.Auctionator = auctionator
skill = 150
login()
check(DustBusterDB and DustBusterDB.version == 1, "DustBusterDB is created at login")
check(#postCalls == 1, "one item tooltip post call is hooked")

local mantle = hover({ id = 9881, guid = nil, lines = { { leftText = "Sorcerer Mantle" }, { leftText = "Soulbound" } } })
check(mantle[1] == "DustBuster: Disenchant | +10s 60c", "Sorcerer Mantle: Disenchant by 10s 60c (" .. tostring(mantle[1]) .. ")")
check(has(mantle, "Disenchant | 45s 24c") and has(mantle, "Vendor | 34s 64c"), "its Disenchant Value and vendor price")
check(not has(mantle, "Auction |"), "soulbound: no Auction Value")
check(has(mantle, "default table, verified · prices up to 3 days old"), "basis and price age")
check(callers.DustBuster, "Auctionator is asked as DustBuster")

local blue = hover({ id = 12927, lines = {} })
check(#blue == 0, "a blue item above the character's skill that is bound when picked up: no Verdict")
-- A bag item button: its ID the slot, its parent's ID the bag; the slot says whether it is bound.
local slots = { ["0:3"] = { isBound = false }, ["0:4"] = { isBound = true } }
_G.C_Container = { GetContainerItemInfo = function(bag, slot) return slots[bag .. ":" .. slot] end }
local bagFrame = newWidget("Frame"); bagFrame.id = 0
local button3 = newWidget("Button", bagFrame); button3.id = 3
local button4 = newWidget("Button", bagFrame); button4.id = 4
skill = 100
fireEvent("SKILL_LINES_CHANGED")
check(hover({ id = 9881, lines = { { leftText = "Soulbound" } } }, button3)[1] ~= nil,
  "a bag slot's isBound wins over the tooltip's lines (unbound slot: a Verdict)")
check(#hover({ id = 9881, lines = {} }, button4) == 0, "a bound bag slot on a character without the skill: no Verdict")
skill = 150
fireEvent("SKILL_LINES_CHANGED")

check(#hover({ id = 2589 }) == 0, "Linen Cloth: no Verdict")
check(#hover({ id = 777 }) == 0, "an item with secret info: no Verdict, no error")
check(#hover({ id = SECRET }) == 0, "a secret item ID: no Verdict, no error")
check(#hover({ id = 4242 }) == 0, "an item the client does not know yet: no Verdict")

-- A character without enchanting.
skill = nil
fireEvent("SKILL_LINES_CHANGED")
check(#hover({ id = 9881, lines = { { leftText = "Soulbound" } } }) == 0, "no enchanting: a soulbound Mantle gets no Verdict")
local boe = hover({ id = 9881, lines = { { leftText = "Binds when equipped" } } })
check(boe[1] and boe[1]:find("DustBuster: ", 1, true) and has(boe, "no enchanter known"),
  "no enchanting: an unbound Mantle gets a Verdict, no enchanter known")
local link = hover({ id = 9881 })
check(link[1] ~= nil, "no enchanting: a Mantle link (bind type when equipped) gets a Verdict")

-- /dust
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("enchanting skill = nil (C_SkillInfo.GetSkillLineInfoByID: no rank)") or chatHas("enchanting skill = nil"),
  "/dust debug: the skill")
check(chatHas("Auctionator.API.v1 = present"), "/dust debug: Auctionator present")
check(chatHas("character = Omny Bonk"), "/dust debug: the character with surname")
chat = {}
skill = 150
fireEvent("SKILL_LINES_CHANGED")
SlashCmdList.DUSTBUSTER(ITEMS[9881][2])
check(chatHas("item 9881: class 4, quality 2, item level 41") and chatHas("DustBuster: Disenchant  +10s 60c"),
  "/dust <item link>: the item and its Verdict")
chat = {}
SlashCmdList.DUSTBUSTER("nonsense")
check(chatHas("/dust debug"), "/dust with an unknown word prints the help")
SlashCmdList.DUSTBUSTER("")
check(true, "/dust opens the Hub without error")

-- Without Auctionator.
_G.Auctionator = nil
login()
local unknown = hover({ id = 9881, lines = { { leftText = "Soulbound" } } })
check(unknown[1] == "DustBuster: ?", "without Auctionator: ? (" .. tostring(unknown[1]) .. ")")
check(has(unknown, "no prices (Auctionator missing)"), "without Auctionator: says Auctionator is missing")
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("Auctionator.API.v1 = MISSING"), "/dust debug: Auctionator missing")

-- An Auctionator that errors.
_G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function() error("boom") end } } }
local erroring = hover({ id = 9881, lines = {} })
check(erroring[1] == "DustBuster: ?" and has(erroring, "no price: Vision Dust, Lesser Nether Essence"),
  "an erroring Auctionator: ?, names the unpriced Materials, no error")

-- Enchanters of the account (ticket 02): Auctionator back, the Enchanter logs in, then an alt.
_G.Auctionator = auctionator
playerName, surname, skill = "Ench", "Smith", 160
login()
check(DustBusterDB.enchanters["Ench Smith"].skill == 160, "the Enchanter's skill is remembered at login")
playerName, surname, skill = "Omny", "Bonk", nil
login()
check(DustBusterDB.enchanters["Omny Bonk"] == nil, "a character without enchanting is no Enchanter")
local sent = hover({ id = 9881, lines = { { leftText = "Binds when equipped" } } })
check(has(sent, "Ench Smith can disenchant it"), "an alt's unbound Mantle names the Enchanter")
check(#hover({ id = 9881, lines = { { leftText = "Soulbound" } } }) == 0, "an alt's soulbound Mantle: still no Verdict")
ITEMS[5000] = { "Big Green", "|cff1eff00|Hitem:5000::::::::|h[Big Green]|h|r", 2, 58, 50, "Armor", "Plate", 1,
  "INVTYPE_CHEST", 1, 5000, 4, 4, 2 }
check(has(hover({ id = 5000, lines = {} }), "no enchanter has skill 200 yet"), "an item above the Enchanter's skill says so")
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("Enchanters = Ench Smith 160"), "/dust debug lists the Enchanters")

-- Skills the client cannot read (e.g. not loaded yet) forget nobody.
local savedSkillInfo = C_SkillInfo
_G.C_SkillInfo = nil
playerName, surname = "Ench", "Smith"
fireEvent("SKILL_LINES_CHANGED")
check(DustBusterDB.enchanters["Ench Smith"].skill == 160, "skills the client cannot read do not forget a remembered Enchanter")
_G.C_SkillInfo = savedSkillInfo
playerName, surname = "Omny", "Bonk"
skill = 30
fireEvent("SKILL_LINES_CHANGED")
check(DustBusterDB.enchanters["Omny Bonk"].skill == 30, "learning enchanting makes the alt an Enchanter at once")

-- The Module Tab: built when shown, lists the Enchanters.
OmnyForever.OpenHub("DustBuster")
local shown = {}
for _, w in ipairs(widgets) do if w.kind == "FontString" and w.text then shown[#shown + 1] = w.text end end
check(has(shown, "Ench Smith") and has(shown, "160") and has(shown, "Enchanting 30"), "the tab lists the Enchanters and the skill")

-- Badges (ticket 03): EllesmereUIBags' overlay API and Blizzard's bags, both
-- there at login.
local painters = {}
_G.EUI_Bags = { RegisterItemOverlayIcon = function(name, fn) painters[name] = fn end }
local bagSlots = {}
_G.C_Container = { GetContainerItemInfo = function(bag, slot) return bagSlots[bag .. ":" .. slot] end }
local blizzBag = newWidget("Frame"); blizzBag.id = 0
local blizzButton = newWidget("Button", blizzBag); blizzButton.id = 7
_G.ContainerFrame1 = { Items = { blizzButton }, UpdateItems = function() end }
playerName, surname, skill = "Ench", "Smith", 160
login()
check(type(painters.DustBuster) == "function", "Badges: registered with EllesmereUIBags' overlay API")
-- The Badge of a button: its text widget on the host (EllesmereUI: the text overlay), or nil.
local function badgeOf(host)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w.parent == host then return w.shown and w.text or nil end
  end
end
local eBtn = newWidget("Button"); eBtn._textOverlay = newWidget("Frame", eBtn)
painters.DustBuster(eBtn, { bag = 0, slot = 1, info = { itemID = 9881, isBound = true }, itemLink = ITEMS[9881][2] })
check(badgeOf(eBtn._textOverlay) == "DE", "EllesmereUIBags: Sorcerer Mantle shows DE on the text overlay")
painters.DustBuster(eBtn, { bag = 0, slot = 1, info = { itemID = 2589, isBound = false } })
check(badgeOf(eBtn._textOverlay) == nil, "the slot now holds Linen Cloth: no Badge")
painters.DustBuster(eBtn, { bag = 0, slot = 0 })
check(badgeOf(eBtn._textOverlay) == nil, "a placeholder slot: no Badge")
local bankBtn = newWidget("Button"); bankBtn._textOverlay = newWidget("Frame", bankBtn)
painters.DustBuster(bankBtn, { bag = -1, slot = 3, info = { itemID = 9881, isBound = true } })
check(badgeOf(bankBtn._textOverlay) == nil, "the bank: no Badge")
painters.DustBuster(bankBtn, { bag = 0, slot = 3, info = { itemID = SECRET, isBound = SECRET } })
check(badgeOf(bankBtn._textOverlay) == nil, "a secret item ID from EllesmereUI: no Badge, no error")
painters.DustBuster(eBtn, { bag = 2, slot = 4, info = { itemID = 9881, isBound = true } })
_G.Auctionator = nil
dbUpdate()
check(badgeOf(eBtn._textOverlay) == "?", "prices gone and Auctionator's update called: the Badge repaints to ?")
_G.Auctionator = auctionator
PRICES[9881] = 90000
dbUpdate()
check(badgeOf(eBtn._textOverlay) == "DE", "a soulbound item is never AH, whatever its price")
painters.DustBuster(eBtn, { bag = 2, slot = 4, info = { itemID = 9881, isBound = false } })
check(badgeOf(eBtn._textOverlay) == "AH", "the same item unbound and worth more as it is: AH")
PRICES[9881] = nil
skill = nil
playerName, surname = "Omny", "Bonk"
fireEvent("SKILL_LINES_CHANGED")
painters.DustBuster(eBtn, { bag = 2, slot = 4, info = { itemID = 9881, isBound = true } })
check(badgeOf(eBtn._textOverlay) == nil, "a character who cannot disenchant it: no Badge on a soulbound item")
-- An item the client does not know yet gets its Badge when its data arrives.
local late = ITEMS[12927]; ITEMS[12927] = nil
painters.DustBuster(eBtn, { bag = 1, slot = 2, info = { itemID = 12927, isBound = false } })
check(badgeOf(eBtn._textOverlay) == nil, "an item not loaded yet: no Badge yet")
ITEMS[12927] = late
fireEvent("GET_ITEM_INFO_RECEIVED", 12927, true)
check(badgeOf(eBtn._textOverlay) == "DE", "its data arrives: the Badge shows")
-- Blizzard's bags.
bagSlots["0:7"] = { itemID = 9881, isBound = false }
ContainerFrame1:UpdateItems()
check(badgeOf(blizzButton) == "DE", "Blizzard's bags: the Badge on the item button")
bagSlots["0:7"] = nil
ContainerFrame1:UpdateItems()
check(badgeOf(blizzButton) == nil, "Blizzard's bags: emptied slot, no Badge")
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("Badges on: EllesmereUIBags = true, Blizzard bags = true"), "/dust debug: which bags have Badges")
_G.EUI_Bags, _G.ContainerFrame1 = nil, nil

-- Disenchants and Gain (ticket 04). The Enchanter disenchants the Mantle in bag 1 slot 3.
local gameClock = 1000
_G.GetTime = function() return gameClock end
local today = "2026-12-10"
_G.date = function(fmt) if fmt == "%Y-%m-%d" then return today end return "" end
local clockNow = 1765000000
_G.time = function() return clockNow end
local bagItems = { ["1:3"] = { itemID = 9881, isBound = true } }
_G.C_Container = {
  GetContainerNumSlots = function(bag) return bag <= 4 and 16 or 0 end,
  GetContainerItemInfo = function(bag, slot) return bagItems[bag .. ":" .. slot] end,
}
local loot = {}
_G.GetNumLootItems = function() return #loot end
_G.GetLootSlotLink = function(i) return loot[i] and "|Hitem:" .. loot[i].id .. "::|h[x]|h" end
_G.GetLootSlotInfo = function(i) return 1, "x", loot[i] and loot[i].count end
local function disenchant(opts)
  bagItems["1:3"].isLocked = true
  fireEvent("UNIT_SPELLCAST_START", "player", "cast-1", opts.spell or 13262)
  gameClock = gameClock + 3
  if opts.interrupt then
    fireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "cast-1", 13262)
  else
    fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", opts.spell or 13262)
  end
  bagItems["1:3"].isLocked = nil
  gameClock = gameClock + (opts.lootAfter or 0.5)
  loot = opts.loot
  fireEvent("LOOT_READY")
  fireEvent("LOOT_OPENED")
  loot = {}
end

playerName, surname, skill = "Ench", "Smith", 160
_G.Auctionator = auctionator
login()
check(DustBusterDB.sessions["Ench Smith"] == clockNow, "the Session starts at login")
disenchant({ loot = { { id = 11137, count = 3 }, { id = 11174, count = 1 } } })
local logged = DustBusterDB.disenchants
check(#logged == 1, "a Disenchant is logged once, though both loot events fire")
-- 0.95 × (3 × 1500 + 2500) = 6650; minus the vendor price 3464 = 3186
check(logged[1].gain == 3186 and logged[1].itemID == 9881 and logged[1].bucket == "2:armor:41-45"
  and logged[1].character == "Ench Smith" and logged[1].day == today, "its item, Bucket, character, day and Gain (+31s 86c)")
check(logged[1].materials[1].price == 1500, "its Materials with the prices at that moment")
disenchant({ interrupt = true, loot = { { id = 11137, count = 2 } } })
check(#logged == 1, "an interrupted cast logs nothing")
disenchant({ spell = 7411, loot = { { id = 11137, count = 2 } } })
check(#logged == 1, "another spell logs nothing")
disenchant({ lootAfter = 9, loot = { { id = 11137, count = 2 } } })
check(#logged == 1, "loot long after the cast logs nothing")
gameClock = gameClock + 1
loot = { { id = 2589, count = 4 } }
fireEvent("LOOT_OPENED")
loot = {}
check(#logged == 1, "a corpse's loot window logs nothing")
disenchant({ loot = { { id = 11137, count = 1 } } })
check(#logged == 2 and logged[2].gain == math.floor(0.95 * 1500) - 3464, "a second Disenchant, at a loss")
-- The loot window before the cast's success.
bagItems["1:3"].isLocked = true
fireEvent("UNIT_SPELLCAST_START", "player", "cast-2", 13262)
bagItems["1:3"].isLocked = nil
loot = { { id = 11137, count = 2 } }
fireEvent("LOOT_READY")
loot = {}
fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 13262)
check(#logged == 3, "loot before the cast's success: logged at the success")
table.remove(logged)
fireEvent("UNIT_SPELLCAST_START", SECRET, "cast-3", SECRET)
check(true, "a secret unit or spell: ignored, no error")

chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("last cast on item 9881, logged, Gain -6s 14c") and chatHas("last loot window = 2x 11137"),
  "/dust debug: the last cast's item and outcome, the last loot window")

-- The totals: a reload keeps the Session, a new login starts a new one; today and total stay.
fireEvent("PLAYER_LOGOUT")
login()
_G.GameTooltip.AddLine = nil
local tipLines = {}
_G.GameTooltip.AddLine = function(_, text) tipLines[#tipLines + 1] = text end
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("Gain: Session +11s 47c (2), today +11s 47c (2), total +11s 47c (2)"), "/dust debug: the Gain totals")
clockNow = clockNow + 3600
widgets, postCalls = {}, {}
_G.OmnyForever = nil
loadAddOn("../OmnyForever/", "OmnyForever")
loadAddOn("", "OmnyForever_DustBuster")
fireEvent("PLAYER_LOGIN")
fireEvent("PLAYER_ENTERING_WORLD", true, false)
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("Gain: Session 0c (0), today +11s 47c (2)"), "a new login: the Session starts at 0, today stays")
today = "2026-12-11"
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("today 0c (0), total +11s 47c (2)"), "the next day: today starts at 0, the total stays")
today = "2026-12-10"

-- The Minimap Button tooltip section and the tab.
if OmnyForeverMinimapButton and OmnyForeverMinimapButton.scripts.OnEnter then
  OmnyForeverMinimapButton.scripts.OnEnter(OmnyForeverMinimapButton)
  check(has(tipLines, "Today +11s 47c (2 disenchants)"), "the Minimap Button tooltip: today's Gain")
end
OmnyForever.OpenHub("DustBuster")
local texts = {}
for _, w in ipairs(widgets) do if w.kind == "FontString" and w.text then texts[#texts + 1] = w.text end end
check(has(texts, "3x Vision Dust, Lesser Nether Essence") and has(texts, "+31s 86c") and has(texts, ITEMS[9881][2]),
  "the tab lists the newest Disenchants with their Materials and Gain")
check(has(texts, "2 disenchants"), "the tab's Gain cards")

-- Own Rates (ticket 05), through the tab's own controls.
local function button(label)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w.label and w.label.text == label and w.scripts.OnClick then return w end
  end
end
local function shownTexts()
  local out = {}
  for _, w in ipairs(widgets) do if w.kind == "FontString" and w.text then out[#out + 1] = w.text end end
  return out
end
check(DustBusterDB.settings.useOwn == true and DustBusterDB.settings.sampleSize == 30, "Own Rates: on, Sample Size 30 by default")
for _ = 1, 8 do button("-").scripts.OnClick(button("-")) end
check(DustBusterDB.settings.sampleSize == 5, "the Sample Size goes down in steps of 5, not below 5")
local mantleTip = hover({ id = 9881, lines = {} })
check(has(mantleTip, "default table, verified"), "2 Disenchants of the Bucket: still the Default Table")
for _ = 1, 3 do disenchant({ loot = { { id = 11137, count = 4 } } }) end
mantleTip = hover({ id = 9881, lines = {} })
check(has(mantleTip, "own rates, n=5"), "5 Disenchants of the Bucket: its Own Rates, n=5 (" .. tostring(mantleTip[5]) .. ")")
-- Vision Dust in all 5 (3, 1, 4, 4, 4: avg 3.2), Lesser Nether Essence in 1 of 5.
check(mantleTip[1] == "DustBuster: Disenchant | +15s 71c",
  "valued by them: 0.95 × (1 × 3.2 × 15s + 0.2 × 25s) - 34s 64c (" .. tostring(mantleTip[1]) .. ")")
local switch = button("Use own rates")
switch.scripts.OnClick(switch)
check(DustBusterDB.settings.useOwn == false and has(hover({ id = 9881, lines = {} }), "default table, verified"),
  "Use own rates off: back to the Default Table")
switch.scripts.OnClick(switch)
chat = {}
disenchant({ loot = { { id = 11176, count = 1 } } })
check(chatHas("Dream Dust from Green armor 41-45 is not in the Default Table"), "a surprising Material is said in chat at once")
button("Own Rates").scripts.OnClick(button("Own Rates"))
local rateTexts = shownTexts()
check(has(rateTexts, "Green armor 41-45") and has(rateTexts, "n=6, used"), "the Own Rates view lists the Bucket, n and used")
check(has(rateTexts, "table may be wrong (Dream Dust)"), "Dream Dust from green armor 41-45: table may be wrong, naming it")
chat = {}
SlashCmdList.DUSTBUSTER("debug")
check(chatHas("Own Rates: on, Sample Size 5, 1 Buckets with Disenchants"), "/dust debug: the Own Rates settings")

io.write("\nsmoke passed\n")
