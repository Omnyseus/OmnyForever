-- NeedyGreedy: the Pinned Players. Pure Lua, no WoW API: the players the
-- account keeps at the top of the Stats, saved in NeedyGreedyDB.pins.
local _, ns = ...

local Pins = {}
ns.Pins = Pins

local Store = {}
Store.__index = Store

-- The Pinned Players kept in db (NeedyGreedyDB, per account): db.pins =
-- { pinned = { [name] = true }, autoPinned = { [name] = true } (the own
-- characters pinned by themselves once) }, by the name without a realm.
function Pins.Open(db)
  db.pins = db.pins or {}
  db.pins.pinned = db.pins.pinned or {}
  db.pins.autoPinned = db.pins.autoPinned or {}
  return setmetatable({ db = db.pins }, Store)
end

-- What a player is pinned by: the name part (Stats.NamePart).
local function keyOf(name)
  return ns.Stats.NamePart(name)
end

-- Whether the player named `name` (with or without a realm) is a Pinned Player.
function Store:IsPinned(name)
  local key = keyOf(name)
  return key ~= nil and self.db.pinned[key] == true
end

-- Pins a player who is not pinned, unpins one who is.
function Store:Toggle(name)
  local key = keyOf(name)
  if not key then return end
  self.db.pinned[key] = not self.db.pinned[key] or nil
end

-- Pins the account's own characters ("Name-Realm") the first time they show
-- up; one the player unpinned since is not pinned again.
function Store:AutoPin(characters)
  for _, character in ipairs(characters) do
    local key = keyOf(character)
    if key and not self.db.autoPinned[key] then
      self.db.autoPinned[key] = true
      self.db.pinned[key] = true
    end
  end
end

-- The account's own characters: every character that saw a stored Drop
-- (the History's, oldest first) and the logged-in one, each once.
function Pins.OwnCharacters(drops, current)
  local list, seen = {}, {}
  local function add(character)
    if type(character) == "string" and not seen[character] then
      seen[character] = true
      list[#list + 1] = character
    end
  end
  for _, d in ipairs(drops) do add(d.character) end
  add(current)
  return list
end

-- "Pinned only": the Stats' table shows the Pinned Players only (db.pins.pinnedOnly).
function Store:PinnedOnly()
  return self.db.pinnedOnly == true
end

-- Switches "Pinned only" on or off for the account.
function Store:SetPinnedOnly(on)
  self.db.pinnedOnly = on == true or nil
end
