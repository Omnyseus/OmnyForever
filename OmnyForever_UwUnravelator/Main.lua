-- UwUnravelator: wiring. Adapters -> Breakdown.build -> BreakdownText -> chat.
local _, ns = ...

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("UwUnravelator", "ff66cc")

-- Known to the Omny Forever Core as a Loaded Module, with its Module Tab
-- (UI/Tab.lua). No Minimap Button tooltip section: UwUnravelator has no state
-- worth a glance there.
OmnyForever.RegisterModule({
  key = "UwUnravelator", name = "UwUnravelator", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build,
})

-- Craft Choices: Intermediates the player chose to Craft instead of buying,
-- per account in UwUnravelatorDB.craft[itemID] = true. Off by default.
function App.CraftChoice(itemID)
  local db = UwUnravelatorDB
  return db ~= nil and db.craft ~= nil and db.craft[itemID] == true
end

-- Saves a Craft Choice (made or removed); the Breakdown Panel and the Module
-- Tab follow at once, each only while it is shown (UI/, loaded after this file).
function App.SetCraftChoice(itemID, wantsCraft)
  UwUnravelatorDB = UwUnravelatorDB or {}
  UwUnravelatorDB.craft = UwUnravelatorDB.craft or {}
  UwUnravelatorDB.craft[itemID] = wantsCraft or nil
  ns.Panel.Refresh()
  ns.Tab.Refresh()
end

-- All Craft Choices: { [itemID] = true }, nil before the first one.
function App.CraftChoices()
  return UwUnravelatorDB and UwUnravelatorDB.craft
end

-- The lookups Breakdown.build needs, served by the adapters.
App.lookups = {
  recipeFor = ns.Recipes.For,
  ahPrice = ns.Prices.AH,
  ahAge = ns.Prices.AHAge,
  vendorPrice = ns.Prices.Vendor,
  craftChoice = App.CraftChoice,
}

local function nameOf(itemID)
  return (ns.Items.Info(itemID)) or ("item:" .. itemID)
end

local NAME_LOAD_DELAY = 1

-- Prints { left, right } rows indented below an App.Print header.
local function printRows(rows, separator)
  for _, row in ipairs(rows) do DEFAULT_CHAT_FRAME:AddMessage("  " .. row[1] .. separator .. row[2]) end
end

-- Requests every item of the Breakdown whose name the client has not cached
-- yet; true if there was one.
local function requestMissingNames(itemID, b)
  local ids = { itemID }
  for _, r in ipairs(b and b.reagents or {}) do
    ids[#ids + 1] = r.itemID
    for _, viaID in ipairs(r.via or {}) do ids[#ids + 1] = viaID end
  end
  local missing = false
  for _, id in ipairs(ids) do
    if not ns.Items.Info(id) then ns.Items.Request(id); missing = true end
  end
  return missing
end

-- Prints the Breakdown of itemID to chat. Uncached item names are requested
-- first and the Breakdown printed once a moment later (names that still have
-- not loaded then show as "item:<id>").
function App.PrintBreakdown(itemID, isRetry)
  local b = ns.Breakdown.build(itemID, App.lookups)
  if not isRetry and requestMissingNames(itemID, b) then
    C_Timer.After(NAME_LOAD_DELAY, function() App.PrintBreakdown(itemID, true) end)
    return
  end
  local _, itemLink = ns.Items.Info(itemID)
  local item = itemLink or nameOf(itemID)
  if not b then
    App.Print(item .. " is not a Crafted Item (no AtlasLoot Recipe creates it).")
    return
  end
  App.Print("Breakdown of " .. item)
  printRows(ns.BreakdownText.reagents(b, nameOf), "   ")
  printRows(ns.BreakdownText.summary(b), ": ")
end

-- /uwu without an argument: shows or hides the Breakdown Panel (UI/Panel.lua,
-- loaded after this file).
function App.TogglePanel()
  local shown = ns.Panel.Toggle()
  if shown == nil then
    App.Print("The Breakdown Panel lives at the auction house - open it first.")
  elseif shown and not AuctionHouseFrame:IsShown() then
    App.Print("Breakdown Panel shown - it opens with the auction house.")
  else
    App.Print("Breakdown Panel " .. (shown and "shown" or "hidden") .. ".")
  end
end

-- /uwu debug ------------------------------------------------------------------

-- Sorted names of the methods of obj whose name contains one of the patterns.
local function methodNames(obj, patterns)
  if type(obj) ~= "table" then return "frame missing" end
  local names = {}
  for k, v in pairs(obj) do
    if type(k) == "string" and type(v) == "function" then
      for _, p in ipairs(patterns) do
        if k:find(p) then names[#names + 1] = k; break end
      end
    end
  end
  table.sort(names)
  return #names > 0 and table.concat(names, ", ") or "none"
end

local function eventValid(event)
  if not (C_EventUtils and C_EventUtils.IsEventValid) then return "C_EventUtils.IsEventValid missing" end
  return tostring(C_EventUtils.IsEventValid(event))
end

-- The APIs the tooltip (Slice 3) and the Breakdown Panel (Slice 4) will need
-- and that are not verified on WoW Forever yet.
local function uiDebugRows()
  local rows = {
    { "TooltipDataProcessor.AddTooltipPostCall", tostring(TooltipDataProcessor ~= nil and TooltipDataProcessor.AddTooltipPostCall ~= nil) },
    { "GameTooltip OnTooltipSetItem script", tostring(GameTooltip.HasScript ~= nil and GameTooltip:HasScript("OnTooltipSetItem") or false) },
    { "GameTooltip:RefreshData / :GetItem (Shift switch)", tostring(GameTooltip.RefreshData ~= nil) .. " / " .. tostring(GameTooltip.GetItem ~= nil) },
    { "MODIFIER_STATE_CHANGED", eventValid("MODIFIER_STATE_CHANGED") },
    { "C_AuctionHouse", tostring(C_AuctionHouse ~= nil) },
    { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", eventValid("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") },
  }
  local ahFrame = AuctionHouseFrame
  if not ahFrame then
    rows[#rows + 1] = { "AuctionHouseFrame", "not loaded - open the auction house and run /uwu debug again" }
    return rows
  end
  local browse = ahFrame.BrowseResultsFrame
  local patterns = { "Select", "ItemKey", "Browse" }
  rows[#rows + 1] = { "AuctionHouseFrame", "loaded, methods: " .. methodNames(ahFrame, patterns) }
  rows[#rows + 1] = { "AuctionHouseFrame.BrowseResultsFrame", methodNames(browse, patterns) }
  rows[#rows + 1] = { "AuctionHouseFrame.BrowseResultsFrame.ItemList", methodNames(browse and browse.ItemList, patterns) }
  return rows
end

local function debugDump()
  App.Print("debug")
  for _, source in ipairs({ ns.Recipes.DebugRows(), ns.Prices.DebugRows(), ns.Items.DebugRows(), uiDebugRows() }) do
    printRows(source, " = ")
  end
end

-- Slash commands --------------------------------------------------------------

SLASH_UWUNRAVELATOR1 = "/uwu"
SlashCmdList.UWUNRAVELATOR = function(msg)
  msg = msg or ""
  if msg:lower():match("^%s*debug%s*$") then debugDump(); return end
  if msg:match("^%s*$") then App.TogglePanel(); return end
  local itemID = ns.Items.IDFrom(msg)
  if itemID then App.PrintBreakdown(itemID); return end
  App.Print("/uwu - toggle the Breakdown Panel, /uwu <itemlink> - print the Breakdown of a Crafted Item, "
    .. "/uwu debug - API checks")
end
