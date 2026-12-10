-- LockedOut: the Entry store (pure). Per character the Entries counted
-- against the Limit, kept in LockedOutDB:
--   db = { version = 1, characters = { ["Omny Bonk"] = { entries = { Entry, ... }, reset = true|nil,
--     refusals = { { at, count, admitted? }, ... } } } }
--   Entry = { name, mapID?, instanceID?, entered, left?, manual?, removed? }   (times in seconds since 1970)
-- `manual` = added by hand (Add): it counts, but is no instance the character
-- was seen in. `removed` = taken out by hand (Remove): it does not count, but
-- still says which instance the character was in.
-- `instanceID` tells one instance of a map from the next (from a creature's
-- GUID, ParseGUID); until one is seen, the map and `reset` decide.
-- `reset` = a reset was seen since the character last entered an instance.
local _, ns = ...

local Entries = {}
ns.Entries = Entries

-- The Limit: 5 new instances within 60 minutes.
Entries.LIMIT = 5
Entries.WINDOW = 3600
-- The game resets an instance by itself once it has stood empty this long
-- (assumed: 30 minutes); walking in after that is a new instance.
Entries.EMPTY_RESET = 1800
local VERSION = 1

-- The counting rule: the moment, seen at `now`, an Entry frees its slot.
-- The game's hour runs from leaving (in game 2026-12-10: refused 61 minutes
-- after the oldest run was entered, 49 after it was left). The instance the
-- character stands in (not left) frees its slot 60 minutes after `now` at the
-- earliest. An Entry added by hand was never left: from its time entered.
function Entries.FreesAt(entry, now)
  if entry.manual then return entry.entered + Entries.WINDOW end
  return (entry.left or now) + Entries.WINDOW
end

-- What a creature's GUID says about the instance it stands in:
-- "Creature-0-<server>-<map>-<zone UID>-<npc>-<spawn>" gives
-- { mapID = <map>, instanceID = "<server>-<zone UID>" }, a Vehicle's the same;
-- nil for players, pets and anything else.
function Entries.ParseGUID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, server, map, zone = guid:match("^(%a+)%-%d+%-(%d+)%-(%d+)%-(%d+)%-%d+%-%x+$")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return { mapID = tonumber(map), instanceID = server .. "-" .. zone }
end

-- The instance types (GetInstanceInfo) that count against the Limit.
local COUNTED = { party = true, raid = true }

local Store = {}
Store.__index = Store

-- The store kept in db (LockedOutDB).
function Entries.Open(db)
  if db.version ~= VERSION or type(db.characters) ~= "table" then
    db.version, db.characters = VERSION, {}
  end
  -- inside[character] = the stay in an instance (this session): { entry, since
  -- (when the character came in), created (the Entry was made for this stay),
  -- leftBefore (the Entry's time last left before this stay), identified (an
  -- instance ID was seen) }.
  return setmetatable({ db = db, inside = {} }, Store)
end

function Store:char(character)
  local char = self.db.characters[character]
  if not char then
    char = { entries = {} }
    self.db.characters[character] = char
  end
  return char
end

-- Whether `info` (Enter) is on the map of `entry`: by the instance map ID,
-- by the name where the client gave no map ID.
local function sameMap(entry, info)
  if entry.mapID and info.mapID then return entry.mapID == info.mapID end
  return entry.name == info.name
end

-- Whether `entry` counts against the Limit at `now`.
local function counts(entry, now)
  return not entry.removed and Entries.FreesAt(entry, now) > now
end

-- The newest Entry the character was seen entering (none added by hand): it
-- says which instance the character was in last.
local function lastSeen(entries)
  for i = #entries, 1, -1 do
    if not entries[i].manual then return entries[i] end
  end
end

-- Drops the Entries that do not count any more, but never the instance the
-- character was in last.
function Store:prune(char, now)
  local kept, last = {}, lastSeen(char.entries)
  for _, entry in ipairs(char.entries) do
    if entry == last or counts(entry, now) then kept[#kept + 1] = entry end
  end
  char.entries = kept
end

-- The character is at `now` in `info` = { name, type, mapID } (GetInstanceInfo
-- after a loading screen). A new instance becomes an Entry: one that is not
-- the instance the character was in last (another map, a reset in between, or left
-- so long ago that the game has reset it). Where in doubt it counts: one
-- Entry too many is better than being refused at the portal by surprise.
-- Anything but a dungeon or raid means the character left (Leave).
function Store:Enter(character, info, now)
  if not COUNTED[info.type] then return self:Leave(character, now) end
  local stay = self.inside[character]
  if stay and sameMap(stay.entry, info) then return end -- seen again during the same stay
  self:Leave(character, now)
  local char = self:char(character)
  -- Before the new Entry is added: the newest one so far is kept, its
  -- instance ID may still show the new Entry to be the same instance (Identify).
  self:prune(char, now)
  local entries = char.entries
  local entry = lastSeen(entries)
  local same = entry and sameMap(entry, info) and not char.reset
    and not (entry.left and now - entry.left >= Entries.EMPTY_RESET)
  local created = not same
  if created then
    entry = { name = info.name, mapID = info.mapID, entered = now }
    entries[#entries + 1] = entry
    local refusal = char.refusals and char.refusals[#char.refusals]
    if refusal and not refusal.admitted then refusal.admitted = now end
  end
  char.reset = nil
  -- Inside again, so not left: a session ending here without a logout (a
  -- crash) must not leave an old time behind.
  self.inside[character] = { entry = entry, since = now, created = created, leftBefore = entry.left }
  entry.left = nil
end

-- A creature inside told the instance apart: `id` = { mapID, instanceID }
-- (ParseGUID). It corrects what the map and the reset made of this stay: an
-- instance ID an Entry already has makes the stay that Entry, an unknown one
-- next to an Entry with another ID makes it a new Entry. Only the first ID
-- of this map seen during a stay is used. The count can fall here, and only
-- here apart from Remove: when an Entry made in doubt is taken back.
function Store:Identify(character, id)
  local stay = self.inside[character]
  if not stay or stay.identified or id.mapID ~= stay.entry.mapID then return end
  stay.identified = true
  if stay.entry.instanceID == id.instanceID then return end
  local entries = self:char(character).entries
  local known
  for _, entry in ipairs(entries) do
    if entry.mapID == id.mapID and entry.instanceID == id.instanceID then known = entry end
  end
  if not stay.created then stay.entry.left = stay.leftBefore end -- the stay was not in that Entry after all
  if known then
    -- The known Entry becomes the newest stored one: it is the instance the
    -- character was in last, so a reload inside finds it again.
    for i = #entries, 1, -1 do
      if entries[i] == known or (stay.created and entries[i] == stay.entry) then table.remove(entries, i) end
    end
    entries[#entries + 1] = known
    stay.entry, stay.created = known, false
    known.left = nil
  elseif not stay.entry.instanceID then
    stay.entry.instanceID = id.instanceID
  else
    stay.entry = { name = stay.entry.name, mapID = id.mapID, instanceID = id.instanceID, entered = stay.since }
    stay.created = true
    entries[#entries + 1] = stay.entry
  end
end

-- Whether the character is in an instance whose instance ID was not seen yet
-- during this stay (Identify is still worth a call).
function Store:NeedsID(character)
  local stay = self.inside[character]
  return stay ~= nil and not stay.identified
end

-- The character is outside at `now`: the Entry it was in keeps the time.
-- Without a stay this session, an Entry never left is one a session ended
-- inside without a logout (a crash): it is taken as left now, the latest
-- possible time, so it frees its slot late rather than early.
function Store:Leave(character, now)
  local stay = self.inside[character]
  if stay then
    stay.entry.left = now
  else
    local char = self.db.characters[character]
    for _, entry in ipairs(char and char.entries or {}) do
      if not entry.left and not entry.manual then entry.left = now end
    end
  end
  self.inside[character] = nil
end

-- The game reset instances of the character: whatever it enters next is
-- new. Not while it is inside: the instance it stands in cannot be reset.
function Store:Reset(character)
  if not self.inside[character] then self:char(character).reset = true end
end

-- Whether a reset was seen since the character last entered an instance.
function Store:ResetSeen(character)
  local char = self.db.characters[character]
  return char ~= nil and char.reset == true
end

-- The character's Entries at `now`, the one that frees its slot first on
-- top, each a copy with `freesAt` (the time it frees its slot). Empty for an
-- unknown character.
function Store:List(character, now)
  local list = {}
  local char = self.db.characters[character]
  for _, entry in ipairs(char and char.entries or {}) do
    if counts(entry, now) then
      local copy = { freesAt = Entries.FreesAt(entry, now) }
      for k, v in pairs(entry) do copy[k] = v end
      list[#list + 1] = copy
    end
  end
  -- Entries freeing together stay in the order they are stored in.
  local stored = {}
  for i, entry in ipairs(list) do stored[entry] = i end
  table.sort(list, function(a, b)
    if a.freesAt ~= b.freesAt then return a.freesAt < b.freesAt end
    return stored[a] < stored[b]
  end)
  return list
end

-- The player says `listed`, one of the character's Entries as List gave it,
-- does not count. True when it was still there.
function Store:Remove(character, listed)
  local char = self.db.characters[character]
  for _, entry in ipairs(char and char.entries or {}) do
    if not entry.removed and entry.entered == listed.entered and entry.name == listed.name
      and entry.manual == listed.manual and entry.instanceID == listed.instanceID then
      entry.removed = true
      return true
    end
  end
  return false
end

-- The player adds an Entry the Module missed, as entered at `now` (the real
-- time is not known; the latest possible one frees the slot last). False
-- without a Free Slot.
function Store:Add(character, name, now)
  if self:FreeSlots(character, now) == 0 then return false end
  local entries = self:char(character).entries
  entries[#entries + 1] = { name = name, entered = now, manual = true }
  return true
end

-- The game's refusals at the portal, to check the counting rule against: how
-- many are kept per character.
Entries.REFUSALS = 10

-- The game refused the character a new instance at `now`: kept with the
-- count at that moment; a new Entry made next marks it `admitted` (the time
-- the game let a new instance in again). True when this is the first refusal
-- under the Limit since the game last let a new instance in: the count is
-- lower than the game's, worth saying once.
function Store:Refused(character, now)
  local char = self:char(character)
  char.refusals = char.refusals or {}
  local refusals = char.refusals
  local previous = refusals[#refusals]
  local count = self:Count(character, now)
  refusals[#refusals + 1] = { at = now, count = count }
  while #refusals > Entries.REFUSALS do table.remove(refusals, 1) end
  return count < Entries.LIMIT
    and not (previous and not previous.admitted and previous.count < Entries.LIMIT)
end

-- The character's kept refusals, oldest first: { { at, count, admitted? }, ... }.
function Store:Refusals(character)
  local char = self.db.characters[character]
  return char and char.refusals or {}
end

-- How many Entries the character has against the Limit at `now`.
function Store:Count(character, now)
  return #self:List(character, now)
end

-- How many Free Slots the character has at `now`.
function Store:FreeSlots(character, now)
  return math.max(0, Entries.LIMIT - self:Count(character, now))
end

-- Seconds from `now` until the next Entry frees its slot, nil without Entries.
function Store:NextFreeIn(character, now)
  local soonest
  for _, entry in ipairs(self:List(character, now)) do
    if not soonest or entry.freesAt < soonest then soonest = entry.freesAt end
  end
  return soonest and soonest - now or nil
end

-- The account's other characters that have an Entry at `now`, by name:
-- { { character, count, nextFreeIn }, ... }. A character not among them has
-- every Free Slot.
function Store:Others(character, now)
  local others = {}
  for other in pairs(self.db.characters) do
    local count = other ~= character and self:Count(other, now) or 0
    if count > 0 then
      others[#others + 1] = { character = other, count = count, nextFreeIn = self:NextFreeIn(other, now) }
    end
  end
  table.sort(others, function(a, b) return a.character < b.character end)
  return others
end

-- A time span in seconds as "12:34" (minutes and seconds, rounded up, so a
-- countdown reaches 0:00 only when the time is over).
function Entries.Duration(seconds)
  seconds = math.max(0, math.ceil(seconds))
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- When `listed` (one of List's Entries) frees its slot, seen at `now`:
-- "free in 12:34", or "free 60:00 after leaving" for the instance the
-- character stands in (its time only starts when it is left).
function Entries.FreeText(listed, now)
  if not listed.left and not listed.manual then
    return "free " .. Entries.Duration(Entries.WINDOW) .. " after leaving"
  end
  return "free in " .. Entries.Duration(listed.freesAt - now)
end
