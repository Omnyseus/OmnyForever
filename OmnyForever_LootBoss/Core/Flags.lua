-- LootBoss: the Quest Flags, the quest IDs the game counts as completed for
-- a character. Hidden ones may be how the game remembers that a boss paid
-- its Real today; comparing two reads shows which flags a kill set and which
-- the daily reset cleared.
local _, ns = ...

local Flags = {}
ns.Flags = Flags

-- A set { [id] = true } of the numbers in list (anything else is skipped).
function Flags.Set(list)
  local set = {}
  for _, id in ipairs(list or {}) do
    if type(id) == "number" then set[id] = true end
  end
  return set
end

-- The ids of set, sorted (as LootBossDB stores them).
function Flags.List(set)
  local list = {}
  for id in pairs(set or {}) do list[#list + 1] = id end
  table.sort(list)
  return list
end

-- What changed from set `before` to set `after`: the added and the removed
-- ids, each sorted.
function Flags.Diff(before, after)
  local added, removed = {}, {}
  for id in pairs(after) do if not before[id] then added[#added + 1] = id end end
  for id in pairs(before) do if not after[id] then removed[#removed + 1] = id end end
  table.sort(added)
  table.sort(removed)
  return added, removed
end
