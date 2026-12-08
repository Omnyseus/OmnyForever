-- BetaCarrot: the lines of its section in the Omny Forever Minimap Button
-- tooltip (pure Lua, no WoW API; the Omny Forever Core AddOn writes the
-- "BetaCarrot" heading above them).
--
-- TooltipSection.Lines(paused, result, itemName, settings) -> list of lines
--   paused    true while BetaCarrot is Paused
--   result    the last Engine result, or nil before the first evaluation
--   itemName  function(itemID) -> display name
--   settings  the per-character settings (the Situations' names)
-- Each line is { kind, text } (kind "running", "paused", "active", "pending", "handOverride")
-- or { kind = "slot", left = Equipment Slot, right = item name }.
local _, ns = ...

local TooltipSection = {}
ns.TooltipSection = TooltipSection

function TooltipSection.Lines(paused, result, itemName, settings)
  local lines = {}
  if paused then
    lines[1] = { kind = "paused", text = "Paused - nothing is swapped (/carrot on resumes)" }
  else
    lines[1] = { kind = "running", text = "Running" }
  end
  if not result then return lines end
  lines[#lines + 1] = { kind = "active",
    text = "Active Situations: " .. table.concat(ns.Situations.Labels(result.active, settings), ", ") }
  if not paused then
    for _, slot in ipairs(ns.Slots.ORDER) do
      local itemID = result.resolved[slot]
      if itemID then
        local byHand = result.handOverrides and result.handOverrides[slot] and " (by hand)" or ""
        lines[#lines + 1] = { kind = "slot", left = ns.Slots.LABEL[slot], right = itemName(itemID) .. byHand }
      end
    end
  end
  if result.pending then lines[#lines + 1] = { kind = "pending", text = "Pending Swap after combat" } end
  if not paused and result.handOverrides and next(result.handOverrides) then
    lines[#lines + 1] = { kind = "handOverride", text = "Kept by hand - /carrot reset undoes it" }
  end
  return lines
end
