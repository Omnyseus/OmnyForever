-- LockedOut: what it says about a character's count (pure): the lines of
-- the Minimap Button tooltip section and the chat warnings near the Limit.
-- Counts and times come from the Entry store (Count, NextFreeIn).
local _, ns = ...

local Status = {}
ns.Status = Status

local Entries = ns.Entries

-- { "Instances 3/5", "next free in 12:34" } for `count` Entries, the next
-- of them freeing its slot in `nextFreeIn` seconds (nil without Entries);
-- { "Instances ?/5" } while the count cannot be read (`count` nil).
function Status.Lines(count, nextFreeIn)
  local lines = { string.format("Instances %s/%d", count or "?", Entries.LIMIT) }
  if count and nextFreeIn then lines[2] = "next free in " .. Entries.Duration(nextFreeIn) end
  return lines
end

-- The chat warning when the character's count went from `before` to `after`
-- Entries, the next of them freeing its slot in `nextFreeIn` seconds; nil
-- when none is due. Due is a count that rose to one below the Limit or to
-- the Limit: so each reached count is warned of once, and a reload, the
-- same instance again or an Entry freeing its slot (no rise) never are.
function Status.Warning(before, after, nextFreeIn)
  if not before or not after or after <= before or after < Entries.LIMIT - 1 then return nil end
  local head = string.format("Instances %d/%d: ", after, Entries.LIMIT)
  if after < Entries.LIMIT then return head .. "one Free Slot left." end
  local text = head .. "the Limit is reached."
  return nextFreeIn and (text .. " Next Free Slot in " .. Entries.Duration(nextFreeIn) .. ".") or text
end

-- The chat line when the count fell from `before` to `after` because an
-- Entry counted in doubt turned out to be an instance counted already (the
-- store's Identify); nil when that Entry was not warned of.
function Status.Correction(before, after)
  if not before or not after or after >= before or before < Entries.LIMIT - 1 then return nil end
  return string.format("Instances %d/%d: this instance was counted already, it is not a new Entry.", after, Entries.LIMIT)
end

-- The chat line when the game refused a new instance while the count was
-- `count`, below the Limit: the game counts more than the Module.
function Status.Refusal(count)
  return string.format("The game refused a new instance at %d/%d: it counts more than LockedOut. /lo debug keeps the times.",
    count, Entries.LIMIT)
end
