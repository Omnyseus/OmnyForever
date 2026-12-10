-- DustBuster: the account's Enchanters. Each character's enchanting skill,
-- remembered when the Module sees it (login, skill changes), so a character
-- who cannot disenchant an item knows who of the account can.
-- The store is a plain table: { [name with surname] = { skill, seen } }.
local _, ns = ...

local Enchanters = {}
ns.Enchanters = Enchanters

-- Remembers character `name`'s skill (nil: it has no enchanting, and is no
-- Enchanter any more) at time `now`.
function Enchanters.Note(db, name, skill, now)
  if type(db) ~= "table" or type(name) ~= "string" then return end
  if type(skill) == "number" and skill > 0 then
    db[name] = { skill = skill, seen = now }
  else
    db[name] = nil
  end
end

-- The Enchanters { { name, skill }, ... }, highest skill first, then by name.
function Enchanters.List(db)
  local out = {}
  if type(db) ~= "table" then return out end
  for name, e in pairs(db) do
    if type(name) == "string" and type(e) == "table" and type(e.skill) == "number" then
      out[#out + 1] = { name = name, skill = e.skill }
    end
  end
  table.sort(out, function(a, b)
    if a.skill ~= b.skill then return a.skill > b.skill end
    return a.name < b.name
  end)
  return out
end

-- The Enchanters other than character `name`.
function Enchanters.Others(db, name)
  local out = {}
  for _, e in ipairs(Enchanters.List(db)) do
    if e.name ~= name then out[#out + 1] = e end
  end
  return out
end
