-- UwUnravelator: Item Tooltip. Adds the Summary of a Crafted Item to every
-- item tooltip, the whole Breakdown while Shift is held. Hooked through
-- TooltipDataProcessor (WoW Forever has no OnTooltipSetItem script, verified
-- with /uwu debug).
local _, ns = ...

local LABEL_R, LABEL_G, LABEL_B = 1, 0.82, 0     -- gold, like Blizzard's labels
local VALUE_R, VALUE_G, VALUE_B = 1, 1, 1

local function addRows(tooltip, rows)
  for _, row in ipairs(rows) do
    tooltip:AddDoubleLine(row[1], row[2], LABEL_R, LABEL_G, LABEL_B, VALUE_R, VALUE_G, VALUE_B)
  end
end

-- Name of a Reagent; an uncached one is requested so the next hover shows it.
local function nameOf(itemID)
  local name = ns.Items.Info(itemID)
  if name then return name end
  ns.Items.Request(itemID)
  return "item:" .. itemID
end

-- Tooltips that currently show a Summary or Breakdown block -> the itemID of
-- the Crafted Item it belongs to.
local craftedItemOf = setmetatable({}, { __mode = "k" })

local function onItemTooltip(tooltip, data)
  if tooltip.IsForbidden and tooltip:IsForbidden() then return end
  craftedItemOf[tooltip] = nil
  local itemID = data and data.id
  if not itemID then return end
  local b = ns.Breakdown.build(itemID, ns.App.lookups)
  if not b then return end
  craftedItemOf[tooltip] = itemID
  if IsShiftKeyDown() then addRows(tooltip, ns.BreakdownText.reagents(b, nameOf)) end
  addRows(tooltip, ns.BreakdownText.summary(b))
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItemTooltip)

-- True if tooltip is open and still shows itemID (it may show a spell or unit
-- since it got its block).
local function stillShows(tooltip, itemID)
  if not (tooltip:IsShown() and tooltip.GetItem) then return false end
  local _, itemLink = tooltip:GetItem()
  return itemLink ~= nil and ns.Items.IDFrom(itemLink) == itemID
end

-- Shift pressed or released: rebuild the open tooltips with a Summary or
-- Breakdown block, so they switch between the two without moving the mouse.
local SHIFT_KEYS = { LSHIFT = true, RSHIFT = true }
local shiftWatcher = CreateFrame("Frame")
shiftWatcher:RegisterEvent("MODIFIER_STATE_CHANGED")
shiftWatcher:SetScript("OnEvent", function(_, _, key)
  if not SHIFT_KEYS[key] then return end
  -- Collected first: RefreshData re-runs onItemTooltip, which rewrites craftedItemOf.
  local open = {}
  for tooltip, itemID in pairs(craftedItemOf) do
    if stillShows(tooltip, itemID) and tooltip.RefreshData then open[#open + 1] = tooltip end
  end
  for _, tooltip in ipairs(open) do tooltip:RefreshData() end
end)
