-- Smoke test: loads the whole AddOn in TOC order against a stubbed WoW API,
-- AtlasLoot and Auctionator (stubbed against their real signatures) and drives
-- the /uwu slash command. Catches wiring errors that the pure core tests
-- cannot see. Run from the repo root: luajit tests/smoke.lua
local IMPERIAL_PLATE_BRACERS, THORIUM_BAR, STAR_RUBY, THORIUM_ORE = 12425, 12359, 7910, 10620
local BRONZE_BAR, COPPER_BAR, TIN_BAR = 2841, 2840, 3576
local LINEN_CLOTH = 2589

local NAMES = {
  [IMPERIAL_PLATE_BRACERS] = "Imperial Plate Bracers", [THORIUM_BAR] = "Thorium Bar",
  [STAR_RUBY] = "Star Ruby", [THORIUM_ORE] = "Thorium Ore", [BRONZE_BAR] = "Bronze Bar",
  [COPPER_BAR] = "Copper Bar", [TIN_BAR] = "Tin Bar", [LINEN_CLOTH] = "Linen Cloth",
}
local function link(itemID)
  return "|cffffffff|Hitem:" .. itemID .. "::::::::60:::::|h[" .. NAMES[itemID] .. "]|h|r"
end

-- WoW API ----------------------------------------------------------------------

local timers, chat = {}, {}
_G.GameTooltip = {}
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }

-- Tooltips: TooltipDataProcessor post-calls (verified in game; OnTooltipSetItem
-- does not exist on WoW Forever), the Shift key and event frames.
_G.Enum = { TooltipDataType = { Item = 0, Spell = 1 } }
local postCalls = {}
_G.TooltipDataProcessor = { AddTooltipPostCall = function(dataType, fn)
  postCalls[#postCalls + 1] = { dataType = dataType, fn = fn }
end }
local shiftDown = false
_G.IsShiftKeyDown = function() return shiftDown end
-- Frames, textures and font strings: every widget remembers its parent, shown
-- state, text and scripts; unknown methods (layout, colours) do nothing. New
-- frames are shown, like in WoW.
local widgets = {}
local Widget = {}
local function newWidget(kind, parent)
  local w = { kind = kind, parent = parent, shown = true, scripts = {}, events = {} }
  widgets[#widgets + 1] = w
  return setmetatable(w, { __index = function(_, k)
    if Widget[k] then return Widget[k] end
    if type(k) == "string" and k:match("^%u") then return function() end end -- layout, colours
  end })
end
function Widget:RegisterEvent(event) self.events[event] = true end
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
function Widget:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
_G.UIParent = newWidget("Frame")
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
_G.hooksecurefunc = function(tbl, name, hook)
  local original = tbl[name]
  tbl[name] = function(...)
    local r = { original(...) }
    hook(...)
    return unpack(r)
  end
end

-- Texts of all visible font strings that are inside `root`.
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
-- texts without colour codes (coin letters, Price Source markers).
local function plain(texts)
  local out = {}
  for i, t in ipairs(texts) do out[i] = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
  return out
end
-- The visible button inside `root` that shows a text containing `text`.
local function buttonWith(root, text)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w.text and w.text:find(text, 1, true) and w:IsVisible() and isInside(w, root) then
      local b = w.parent
      while b and b.kind ~= "Button" do b = b.parent end
      if b then return b end
    end
  end
end

-- Item info: names of items in `uncached` are unknown until requested and a
-- timer has run (the client loads them asynchronously).
local uncached, requested = {}, {}
_G.C_Item = {
  GetItemInfo = function(id)
    if uncached[id] then return nil end
    return NAMES[id], link(id)
  end,
  RequestLoadItemDataByID = function(id) requested[id] = true end,
}

-- AtlasLoot (AtlasLootClassic\Data\Profession.lua): PROFESSION[spellID] =
-- { createdItemID, prof, minSkill, low, high, {reagentIDs}, {reagentCounts}, numCreated? }
local PROFESSION = {
  [16649] = { IMPERIAL_PLATE_BRACERS, 2, 270, 290, 310, { THORIUM_BAR, STAR_RUBY }, { 20, 1 } },
  [16153] = { THORIUM_BAR, 7, 250, 250, 250, { THORIUM_ORE }, { 1 } },
  [2659] = { BRONZE_BAR, 7, 65, 65, 115, { COPPER_BAR, TIN_BAR }, { 1, 1 }, 2 },
}
local Profession = {}
function Profession.GetProfessionData(spellID) return PROFESSION[spellID or 0] end
function Profession.GetCraftSpellForCreatedItem(itemID)
  for spellID, data in pairs(PROFESSION) do if data[1] == itemID then return spellID end end
end
_G.AtlasLoot = { Data = { Profession = Profession } }

-- Auctionator (Auctionator\Source\API\v1): callerID first, errors like the original.
local AH = { [THORIUM_BAR] = 1500, [THORIUM_ORE] = 900, [STAR_RUBY] = 30000, [IMPERIAL_PLATE_BRACERS] = 400000,
  [COPPER_BAR] = 100, [TIN_BAR] = 120, [BRONZE_BAR] = 300 }
local AGE = { [STAR_RUBY] = 4 }
local VENDOR = {}
local callers = {}
local function verify(callerID, itemID, usage)
  if type(callerID) ~= "string" or callerID == "" then error("Invalid callerID. Use the name of your add-on.") end
  callers[callerID] = true
  if type(itemID) ~= "number" then error("Contact the maintainer of " .. callerID .. " Details: Usage " .. usage) end
end
_G.Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(callerID, itemID)
    verify(callerID, itemID, "GetAuctionPriceByItemID(string, number)"); return AH[itemID]
  end,
  GetAuctionAgeByItemID = function(callerID, itemID)
    verify(callerID, itemID, "GetAuctionAgeByItemID(string, number)"); return AGE[itemID]
  end,
  GetVendorPriceByItemID = function(callerID, itemID)
    verify(callerID, itemID, "GetVendorPriceByItemID(string, number)"); return VENDOR[tostring(itemID)]
  end,
} } }
-- MultiSearch / MultiSearchExact (Source\API\v1\MultiSearch.lua): a list of
-- strings, only while the auction house is shown; the last search is recorded.
local lastSearch
local function multiSearch(kind)
  return function(callerID, terms)
    verify(callerID, 0, "")
    for _, term in ipairs(terms) do
      if type(term) ~= "string" then error("Usage Auctionator.API.v1.MultiSearch(string, string[])") end
    end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then error("Auction house is not open") end
    lastSearch = { kind = kind, terms = table.concat(terms, ", ") }
  end
end
Auctionator.API.v1.MultiSearch = multiSearch("MultiSearch")
Auctionator.API.v1.MultiSearchExact = multiSearch("MultiSearchExact")

-- Load the Core, then the AddOn ---------------------------------------------------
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
local ns = loadAddOn("", "OmnyForever_UwUnravelator")

local function runTimers()
  local pending = timers; timers = {}
  for _, fn in ipairs(pending) do fn() end
end

-- Runs /uwu <msg> and returns the chat lines it printed.
local function uwu(msg)
  chat = {}
  SlashCmdList.UWUNRAVELATOR(msg)
  return chat
end

local function has(lines, text)
  for _, l in ipairs(lines) do if l:find(text, 1, true) then return true end end
  return false
end

local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end

io.write("Smoke\n")

local out = uwu(link(IMPERIAL_PLATE_BRACERS))
check(has(out, "20x Thorium Bar   15s each   3g 00s") and not has(out, "via"),
  "an Intermediate is bought by default (no Craft Choice saved yet)")

ns.App.SetCraftChoice(THORIUM_BAR, true)
check(UwUnravelatorDB.craft[THORIUM_BAR] == true, "a Craft Choice is saved in UwUnravelatorDB")
out = uwu(link(IMPERIAL_PLATE_BRACERS))
check(has(out, "20x Thorium Bar") and has(out, "9s each   1g 80s  via Thorium Ore"),
  "/uwu <itemlink> prints a Reagent row, an Intermediate the player chose to Craft priced via Craft")
check(has(out, "1x Star Ruby   3g 00s each   3g 00s  |cff808080(4d)|r"), "a Stale AH Unit Price shows its age")
check(has(out, "Craft cost: 4g 80s") and has(out, "AH price: 40g 00s") and has(out, "Margin: |cff00ff0035g 20s|r"),
  "the Summary follows the Reagent rows")
local callerIDs = {}
for id in pairs(callers) do callerIDs[#callerIDs + 1] = id end
check(table.concat(callerIDs, ",") == "UwUnravelator", "Auctionator is called with callerID \"UwUnravelator\"")

out = uwu(link(BRONZE_BAR))
check(has(out, "Craft cost (per item, makes 2): 1s 10c"),
  "a Recipe with a Yield ([8] in AtlasLoot) is priced per single Crafted Item")

out = uwu(link(LINEN_CLOTH))
check(#out == 1 and has(out, "[Linen Cloth]") and has(out, "is not a Crafted Item"),
  "an item that no Recipe creates gets a one-line hint instead of a Breakdown")

uncached[THORIUM_ORE] = true
out = uwu(link(IMPERIAL_PLATE_BRACERS))
check(requested[THORIUM_ORE] and not has(out, "Craft cost"), "item names not cached yet are requested first")
uncached[THORIUM_ORE] = nil
chat = {}
runTimers()
check(has(chat, "via Thorium Ore") and has(chat, "Craft cost: 4g 80s"), "the Breakdown is printed once the names are loaded")
uncached[THORIUM_ORE] = true
uwu(link(IMPERIAL_PLATE_BRACERS))
chat = {}
runTimers()
check(has(chat, "via item:10620") and #timers == 0, "a name that never loads falls back to its itemID, without retrying forever")
uncached[THORIUM_ORE] = nil

out = uwu("debug")
check(has(out, "GetCraftSpellForCreatedItem(12425) = 16649") and has(out, "Yield [8] = nil -> 1"),
  "/uwu debug shows what AtlasLoot returns for a Classic Recipe")
check(has(out, "TooltipDataProcessor") and has(out, "OnTooltipSetItem") and has(out, "RefreshData")
  and has(out, "AuctionHouseFrame"),
  "/uwu debug lists the unverified tooltip and auction house APIs")

_G.AuctionHouseFrame = { BrowseResultsFrame = { ItemList = { GetSelectedEntry = function() end },
  OnBrowseResultSelected = function() end, Hide = function() end } }
out = uwu("debug")
check(has(out, "BrowseResultsFrame = OnBrowseResultSelected") and has(out, "ItemList = GetSelectedEntry"),
  "with the auction house open, /uwu debug lists the selection methods of the browse results")
_G.AuctionHouseFrame = nil

-- Item Tooltip -----------------------------------------------------------------

-- A GameTooltip stand-in: SetItem shows an item the way hovering a bag slot or
-- an AH result does (lines cleared, item post-calls run with the tooltip data).
local function newTooltip()
  local t = { lines = {}, shown = false }
  function t:AddLine(text) self.lines[#self.lines + 1] = text end
  function t:AddDoubleLine(left, right) self.lines[#self.lines + 1] = left .. " | " .. right end
  function t:Show() self.shown = true end
  function t:Hide() self.shown = false end
  function t:IsShown() return self.shown end
  function t:GetItem()
    if self.itemID then return NAMES[self.itemID], link(self.itemID) end
  end
  function t:SetItem(itemID)
    self.itemID, self.lines, self.shown = itemID, {}, true
    for _, pc in ipairs(postCalls) do
      if pc.dataType == Enum.TooltipDataType.Item then pc.fn(self, { type = pc.dataType, id = itemID }) end
    end
  end
  function t:RefreshData() self:SetItem(self.itemID) end
  return t
end

local tip = newTooltip()
tip:SetItem(IMPERIAL_PLATE_BRACERS)
check(has(tip.lines, "Craft cost | 4g 80s") and has(tip.lines, "AH price | 40g 00s")
  and has(tip.lines, "Margin | |cff00ff0035g 20s|r") and not has(tip.lines, "Thorium Bar"),
  "a Crafted Item tooltip shows the Summary without Shift")

shiftDown = true
tip:SetItem(IMPERIAL_PLATE_BRACERS)
check(has(tip.lines, "20x Thorium Bar | 9s each   1g 80s  via Thorium Ore") and has(tip.lines, "Craft cost | 4g 80s"),
  "with Shift held, the tooltip shows the whole Breakdown")
shiftDown = false

tip:SetItem(IMPERIAL_PLATE_BRACERS)
shiftDown = true
fireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
check(has(tip.lines, "20x Thorium Bar"), "pressing Shift over an open tooltip switches it to the Breakdown")
shiftDown = false
fireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
check(has(tip.lines, "Craft cost") and not has(tip.lines, "20x Thorium Bar"),
  "releasing Shift switches it back to the Summary")

shiftDown = true
tip:SetItem(LINEN_CLOTH)
check(#tip.lines == 0, "an item that no Recipe creates gets no block, not even with Shift held")
shiftDown = false

tip:SetItem(IMPERIAL_PLATE_BRACERS)
tip.itemID = nil -- the tooltip moved on to a spell or a unit
local before = #tip.lines
fireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
check(#tip.lines == before, "Shift does not rebuild a tooltip that no longer shows the Crafted Item")
shiftDown = false

uncached[STAR_RUBY], requested[STAR_RUBY] = true, nil
shiftDown = true
tip:SetItem(IMPERIAL_PLATE_BRACERS)
check(has(tip.lines, "1x item:7910") and requested[STAR_RUBY],
  "an uncached Reagent name shows as its itemID in the tooltip and is requested for the next hover")
shiftDown, uncached[STAR_RUBY] = false, nil

local forbidden = newTooltip()
function forbidden:IsForbidden() return true end
function forbidden:AddDoubleLine() error("AddDoubleLine on a forbidden tooltip") end
forbidden:SetItem(IMPERIAL_PLATE_BRACERS)
check(#forbidden.lines == 0, "a forbidden tooltip is left alone")

check(has(uwu("nonsense"), "/uwu <itemlink>") and has(uwu("nonsense"), "/uwu debug"),
  "/uwu with an unknown argument prints the usage")
local PREFIX = "|cffff66ccUwUnravelator|r: "
check(uwu("nonsense")[1]:sub(1, #PREFIX) == PREFIX,
  "chat lines keep UwUnravelator's pink prefix (Core Printer)")

-- Breakdown Panel ----------------------------------------------------------------

-- Blizzard_AuctionHouseUI is load-on-demand: AuctionHouseFrame appears with the
-- first visit to the auctioneer. SelectBrowseResult(browseResult) is what a
-- click on a browse result calls (verified with /uwu debug).
local function loadAuctionHouse()
  local ah = newWidget("Frame", UIParent)
  ah.shown = false
  function ah:SelectBrowseResult(browseResult) self.selected = browseResult end
  _G.AuctionHouseFrame = ah
  fireEvent("ADDON_LOADED", "Blizzard_AuctionHouseUI")
  ah:Show()
  fireEvent("AUCTION_HOUSE_SHOW")
  return ah
end
local function selectBrowseResult(itemID)
  AuctionHouseFrame:SelectBrowseResult({ itemKey = { itemID = itemID, itemLevel = 0, itemSuffix = 0 } })
end

out = uwu("")
check(has(out, "auction house"), "/uwu before the auction house was opened says the panel lives there")

local ah = loadAuctionHouse()
check(has(visibleTexts(ah), "Select an item"), "the panel opens with the auction house and asks to select an item")
selectBrowseResult(IMPERIAL_PLATE_BRACERS)
local panel = visibleTexts(ah)
check(has(panel, "[Imperial Plate Bracers]") and has(panel, "2 reagents") and has(panel, "20x Thorium Bar")
  and has(plain(panel), "9s each") and not has(plain(panel), "via") and has(plain(panel), "1g 80s")
  and has(panel, "1|cffffd100g|r 80|cffc7c7cfs|r") and has(plain(panel), "Star Ruby") and has(plain(panel), "(4d)")
  and has(panel, "Craft cost") and has(plain(panel), "4g 80s") and has(panel, "|cff00ff0035g 20s|r"),
  "selecting a Crafted Item in the browse results shows its Breakdown in the panel")

selectBrowseResult(LINEN_CLOTH)
panel = visibleTexts(ah)
check(has(panel, "[Linen Cloth]") and has(panel, "Not a Crafted Item") and not has(panel, "Thorium Bar")
  and not has(panel, "Craft cost") and not buttonWith(ah, "Search all reagents"),
  "selecting an item that no Recipe creates shows a hint instead of the Breakdown")

selectBrowseResult(IMPERIAL_PLATE_BRACERS)
buttonWith(ah, "20x Thorium Bar"):Click()
check(lastSearch and lastSearch.kind == "MultiSearchExact" and lastSearch.terms == "Thorium Bar",
  "clicking a Reagent row searches exactly that Reagent through Auctionator")

buttonWith(ah, "Search all reagents"):Click()
check(lastSearch.kind == "MultiSearchExact" and lastSearch.terms == "Thorium Bar, Star Ruby, Thorium Ore",
  "\"Search all reagents\" searches every Reagent and the Reagents its Intermediates are crafted from")

uncached[STAR_RUBY], requested[STAR_RUBY], lastSearch = true, nil, nil
chat = {}
buttonWith(ah, "Search all reagents"):Click()
check(lastSearch == nil and requested[STAR_RUBY] and has(chat, "try again"),
  "a search with an uncached Reagent name requests it and asks to retry instead of searching \"item:<id>\"")
uncached[STAR_RUBY] = nil

uncached[STAR_RUBY], requested[STAR_RUBY] = true, nil
timers = {}
selectBrowseResult(IMPERIAL_PLATE_BRACERS)
check(has(visibleTexts(ah), "1x item:7910") and requested[STAR_RUBY], "an uncached name shows as its itemID and is requested")
uncached[STAR_RUBY] = nil
runTimers()
check(has(visibleTexts(ah), "1x Star Ruby") and #timers == 0, "the panel shows the name once it has loaded")

AH[STAR_RUBY] = 25000
fireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
runTimers()
check(has(plain(visibleTexts(ah)), "2g 50s each"),
  "new auction house results (e.g. after \"Search all reagents\") refresh the prices in the panel")
AH[STAR_RUBY] = 30000

-- Craft toggle: only on Intermediates, switches buy <-> Craft and is saved.
local toggle = buttonWith(ah, "Craft")
check(toggle ~= nil and toggle.reagent.itemID == THORIUM_BAR, "an Intermediate row has a Craft toggle")
toggle:Click()
check(UwUnravelatorDB.craft[THORIUM_BAR] == nil and has(plain(visibleTexts(ah)), "15s each"),
  "clicking the Craft toggle switches the Intermediate back to buying and saves it")
toggle:Click()
check(UwUnravelatorDB.craft[THORIUM_BAR] == true and has(plain(visibleTexts(ah)), "9s each"),
  "clicking it again crafts it again")
local toggles = 0
for _, w in ipairs(widgets) do
  if w.reagent and w:IsVisible() then toggles = toggles + 1 end
end
check(toggles == 1, "Reagents that no Recipe creates (Star Ruby) have no Craft toggle")

out = uwu("")
check(has(out, "hidden") and not has(visibleTexts(ah), "20x Thorium Bar"), "/uwu hides the panel")
ah:Hide(); ah:Show(); fireEvent("AUCTION_HOUSE_SHOW")
selectBrowseResult(IMPERIAL_PLATE_BRACERS)
check(not has(visibleTexts(ah), "20x Thorium Bar"), "a hidden panel stays hidden on the next auction house visit")
out = uwu("")
check(has(out, "shown") and has(visibleTexts(ah), "20x Thorium Bar"), "/uwu shows it again")
ah:Hide()
uwu("")
out = uwu("")
check(has(out, "with the auction house"), "/uwu with the auction house closed says the panel shows when it opens")
ah:Show()

local hooked = 0
fireEvent("ADDON_LOADED", "Blizzard_AuctionHouseUI")
fireEvent("AUCTION_HOUSE_SHOW")
for _, w in ipairs(widgets) do if w.parent == ah and w.kind == "Frame" then hooked = hooked + 1 end end
check(hooked == 1, "the panel is built once, however often the auction house loads or opens")

local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "UwUnravelator" and registered[1].name == "UwUnravelator"
  and #registered[1].accent == 3 and registered[1].tab and not registered[1].tooltip,
  "UwUnravelator registers itself with the Omny Forever Core, with a Module Tab and no tooltip section")

-- Module Tab -------------------------------------------------------------------------

for _, method in ipairs({ "SetOwner", "SetHyperlink", "AddLine", "Show", "Hide", "IsOwned" }) do
  GameTooltip[method] = GameTooltip[method] or function() end
end

OmnyForever.OpenHub("UwUnravelator")
local hub = _G.OmnyForeverHub
local tab = visibleTexts(hub)
check(hub:IsShown() and has(tab, "Craft Choices") and has(tab, "ITEM TOOLTIP") and has(tab, "BREAKDOWN PANEL")
  and has(plain(tab), "/uwu debug") and has(tab, "Thorium Bar") and not has(tab, "No Craft Choices yet"),
  "the Module Tab tells what UwUnravelator does and lists the Craft Choices")
check(#timers == 0, "a list with every name cached schedules no render")
-- The page size: the list stretches over the Core's 838x489 page of the 840x560 Hub.
local wideRow
for _, w in ipairs(widgets) do
  if w.kind == "Button" and w.sizeW == 544 and w:IsVisible() and isInside(w, OmnyForeverHub) then wideRow = w end
end
check(OmnyForeverHub.sizeW == 840 and OmnyForeverHub.sizeH == 560 and wideRow,
  "the 840x560 Hub: the Craft Choices rows fill the page right of the info column (838 - 262 - 2 * 16 = 544 wide)")

-- The Craft toggle in the Breakdown Panel shows in the open tab at once.
buttonWith(ah, "Craft"):Click()
check(not has(visibleTexts(hub), "Thorium Bar") and has(visibleTexts(hub), "No Craft Choices yet"),
  "a Craft Choice removed with the Breakdown Panel's toggle leaves the list, the empty list says so")
buttonWith(ah, "Craft"):Click()
check(has(visibleTexts(hub), "Thorium Bar"), "one made with the toggle appears in the list")

-- An uncached name is requested and the list shows it once it has loaded.
uncached[BRONZE_BAR], requested[BRONZE_BAR] = true, nil
ns.App.SetCraftChoice(BRONZE_BAR, true)
OmnyForever.OpenHub()
OmnyForever.OpenHub("UwUnravelator") -- back to the tab: it shows the saved choices again
check(has(visibleTexts(hub), "item:2841") and requested[BRONZE_BAR] and #timers == 1,
  "an uncached Craft Choice shows as its itemID and its name is requested")
uncached[BRONZE_BAR] = nil
runTimers()
tab = visibleTexts(hub)
check(has(tab, "Bronze Bar") and not has(tab, "item:2841") and #timers == 0,
  "the list shows the name once it has loaded, without retrying forever")
local bronze, thorium
for i, t in ipairs(tab) do
  if t == "Bronze Bar" then bronze = i elseif t == "Thorium Bar" then thorium = i end
end
check(bronze and thorium and bronze < thorium, "the Craft Choices are listed by name")
uncached[BRONZE_BAR] = true
ns.Tab.Refresh()
runTimers()
check(has(visibleTexts(hub), "item:2841") and #timers == 0, "a name that never loads stays its itemID, no endless renders")
uncached[BRONZE_BAR] = nil
ns.Tab.Refresh()

-- Remove: back to buying, in the open Breakdown Panel too.
local function removeButtonOf(name)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w.text == name and w:IsVisible() and isInside(w, hub) then
      return buttonWith(w.parent, "Remove")
    end
  end
end
removeButtonOf("Thorium Bar"):Click()
check(UwUnravelatorDB.craft[THORIUM_BAR] == nil and not has(visibleTexts(hub), "Thorium Bar")
  and has(visibleTexts(hub), "Bronze Bar"), "Remove drops that Craft Choice from the list and from UwUnravelatorDB")
check(has(plain(visibleTexts(ah)), "15s each") and not has(plain(visibleTexts(ah)), "9s each"),
  "the open Breakdown Panel buys the removed Intermediate at once")
removeButtonOf("Bronze Bar"):Click()
check(has(visibleTexts(hub), "No Craft Choices yet") and not buttonWith(hub, "Remove"),
  "with the last one removed, the list says there are no Craft Choices")

-- More Craft Choices than rows: the mouse wheel scrolls.
for i = 1, 15 do
  NAMES[90000 + i] = string.format("Test Bar %02d", i)
  ns.App.SetCraftChoice(90000 + i, true)
end
ns.Tab.Refresh()
tab = visibleTexts(hub)
check(has(tab, "Test Bar 01") and has(tab, "Test Bar 12") and not has(tab, "Test Bar 13")
  and has(tab, "1-12 of 15  -  scroll for more"), "a list longer than the page shows its first 12 rows and says so")
local list
for _, w in ipairs(widgets) do if w.scripts.OnMouseWheel and isInside(w, hub) then list = w end end
for _ = 1, 5 do list.scripts.OnMouseWheel(list, -1) end
tab = visibleTexts(hub)
check(has(tab, "Test Bar 15") and has(tab, "Test Bar 04") and not has(tab, "Test Bar 03")
  and has(tab, "4-15 of 15  -  scroll for more"), "scrolling down stops at the last row")
removeButtonOf("Test Bar 15"):Click()
check(has(visibleTexts(hub), "3-14 of 14  -  scroll for more"), "removing a row near the end keeps the list full")
list.scripts.OnMouseWheel(list, 10)
check(has(visibleTexts(hub), "Test Bar 01"), "scrolling up stops at the first row")

io.write("\nsmoke passed\n")
