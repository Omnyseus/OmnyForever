-- DustBuster: the Verdict in every item tooltip (Core/Lines.lua), hooked
-- through TooltipDataProcessor (WoW Forever has no OnTooltipSetItem script,
-- verified by UwUnravelator).
local _, ns = ...

local COLORS = ns.Style.VERDICT
local WHITE = { 1, 1, 1 }
local LABEL = { 0.8, 0.8, 0.8 }

-- Whether the bag slot a tooltip belongs to holds a bound item: the slot's
-- own isBound, for a tooltip owned by a bag item button (its ID the slot,
-- its parent's ID the bag); nil for any other tooltip.
local function slotBound(tooltip)
  local ok, owner = pcall(tooltip.GetOwner, tooltip)
  if not (ok and type(owner) == "table" and owner.GetID and owner.GetParent) then return nil end
  local okSlot, slot = pcall(owner.GetID, owner)
  local okParent, parent = pcall(owner.GetParent, owner)
  if not (okSlot and okParent and type(slot) == "number" and slot > 0 and type(parent) == "table" and parent.GetID) then
    return nil
  end
  local okBag, bag = pcall(parent.GetID, parent)
  if okBag and type(bag) == "number" and bag >= 0 and bag <= 4 then
    local _, bound = ns.Game.Slot(bag, slot)
    return bound
  end
end

local function onItemTooltip(tooltip, data)
  if tooltip.IsForbidden and tooltip:IsForbidden() then return end
  local id = type(data) == "table" and data.id
  if type(id) ~= "number" or ns.Game.IsSecret(id) then return end
  local bound = slotBound(tooltip)
  if bound == nil then bound = ns.Game.TooltipBound(data) end
  local lines = ns.App.TooltipLines(id, bound)
  if not lines then return end
  for _, line in ipairs(lines) do
    local c = COLORS[line.color] or LABEL
    if line.right then
      tooltip:AddDoubleLine(line.left, line.right, c[1], c[2], c[3], WHITE[1], WHITE[2], WHITE[3])
    else
      tooltip:AddLine(line.left, c[1], c[2], c[3])
    end
  end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItemTooltip)
end
