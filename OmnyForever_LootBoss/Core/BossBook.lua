-- LootBoss: the Boss Book, the dungeon Bosses learned from kills and Reals
-- (per account in LootBossDB.bosses) and each character's Paid Today (in
-- LootBossDB.paid). Pure: time comes in as `now` (seconds, as time() gives)
-- and `resetIn` (seconds until the daily reset).
local _, ns = ...

local BossBook = {}
ns.BossBook = BossBook

-- The Bosses the Exports settled, per dungeon in route order:
-- { encounterID, name, status, npcID }. Blackrock Depths from the first
-- Export (the ten that paid a Real; their NPC IDs were not written down;
-- the Bosses killed without one are left out, unsettled), Stratholme from the
-- second (the nine that paid, and the Black Guard Swordsmith, whose corpse
-- held no Real in a run where all others paid), with the NPC ID of the
-- corpse, so a Real looted after a later kill still finds its Boss.
BossBook.SEED = {
  { dungeon = "Blackrock Depths", bosses = {
    { 234, "Fineous Darkvire", "yes" }, { 232, "Lord Incendius", "yes" }, { 235, "Bael'Gar", "yes" },
    { 236, "General Angerforge", "yes" }, { 237, "Golem Lord Argelmach", "yes" }, { 238, "Hurley Blackbreath", "yes" },
    { 239, "Phalanx", "yes" }, { 242, "Ambassador Flamelash", "yes" }, { 244, "Magmus", "yes" },
    { 2790, "Emperor Dagran Thaurissan", "yes" },
  } },
  { dungeon = "Stratholme", bosses = {
    { 477, "Archivist Galford", "yes", 10811 }, { 478, "Balnazzar", "yes", 10812 },
    { 472, "The Unforgiven", "yes", 10516 }, { 482, "Magistrate Barthilas", "yes", 10435 },
    { 480, "Nerub'enkan", "yes", 10437 }, { 2795, "Black Guard Swordsmith", "no", 11121 },
    { 479, "Baroness Anastari", "yes", 10436 }, { 481, "Maleki the Pallid", "yes", 10438 },
    { 483, "Ramstein the Gorger", "yes", 10439 }, { 484, "Baron Rivendare", "yes", 10440 },
  } },
}

local Book = {}
Book.__index = Book

-- The Boss Book kept in db (LootBossDB) for character ("First Surname"; nil
-- when unreadable: then no Paid Today is read or recorded, so characters
-- never mix under one key).
function BossBook.Open(db, character)
  if type(db.bosses) ~= "table" then db.bosses = {} end
  if type(db.paid) ~= "table" then db.paid = {} end
  if character and type(db.paid[character]) ~= "table" then db.paid[character] = {} end
  -- kills: this session's kills, oldest first ({ id, dungeon, at }).
  return setmetatable({ db = db, character = character, kills = {} }, Book)
end

local DAY = 86400

-- The NPC ID in a loot source GUID ("Creature-0-<server>-<instance>-<zone>-<npcID>-<spawn>"),
-- nil for any other GUID.
function BossBook.NpcID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, npcID = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)")
  if kind == "Creature" or kind == "Vehicle" then return tonumber(npcID) end
end

-- When today began: the last daily reset (24 hours ago when the client
-- does not say when the next one is).
local function dayStart(now, resetIn)
  if type(resetIn) ~= "number" then return now - DAY end
  return now + resetIn - DAY
end

-- When Boss id paid the character today, nil when it has not.
function Book:PaidAt(id, now, resetIn)
  if not self.character then return nil end
  local paidAt = self.db.paid[self.character][id]
  if type(paidAt) == "number" and paidAt >= dayStart(now, resetIn) then return paidAt end
end

-- The Boss that has learned NPC npcID (its id), nil when none has.
local function npcOwner(bosses, npcID)
  for id, boss in pairs(bosses) do
    if type(boss.npcs) == "table" and boss.npcs[npcID] then return id end
  end
end

local function nextOrder(bosses)
  local max = 0
  for _, boss in pairs(bosses) do
    if type(boss.order) == "number" and boss.order > max then max = boss.order end
  end
  return max + 1
end

-- A kill of encounter id in dungeon at time now: adds the Boss when it is
-- new. A known Boss keeps its name and dungeon as first known; only a name
-- that was unreadable (nil) so far is filled in.
function Book:Kill(id, name, dungeon, now)
  local bosses = self.db.bosses
  local boss = bosses[id]
  if boss then
    boss.name, boss.dungeon = boss.name or name, boss.dungeon or dungeon
  else
    bosses[id] = { name = name, dungeon = dungeon, order = nextOrder(bosses), status = "unknown", npcs = {} }
  end
  self.kills[#self.kills + 1] = { id = id, dungeon = dungeon, at = now }
end

-- The Boss a Real from NPC npcID arriving at time now in dungeon goes to:
-- the Boss that has paid from that NPC before, else the last kill in dungeon
-- that has not Paid Today (a kill from before the daily reset does not count).
local function creditedBoss(self, npcID, dungeon, now, resetIn)
  local owner = npcID and npcOwner(self.db.bosses, npcID)
  if owner then return owner end
  for i = #self.kills, 1, -1 do
    local kill = self.kills[i]
    if kill.at < dayStart(now, resetIn) then return nil end -- older kills are from before the daily reset
    if kill.dungeon == dungeon and not self:PaidAt(kill.id, now, resetIn) then return kill.id end
  end
end

-- A Real arrived at time now (one arrival, whatever its quantity), from
-- the corpse of NPC npcID (nil when unknown) while the player is in dungeon
-- (nil outside one). Credits one Boss: it becomes yes, learns npcID and
-- has Paid Today. Returns its id, nil when no Boss fits.
function Book:Real(npcID, dungeon, now, resetIn)
  local id = creditedBoss(self, npcID, dungeon, now, resetIn)
  if not id then return nil end
  local boss = self.db.bosses[id]
  boss.status, boss.before = "yes", nil
  if type(boss.npcs) ~= "table" then boss.npcs = {} end
  if npcID then boss.npcs[npcID] = true end
  if self.character then self.db.paid[self.character][id] = now end
  return id
end

-- Adds the SEED Bosses that are missing, with their seeded status and NPC.
-- A Boss already in the book keeps its name, status and order; it only
-- learns its seeded NPC, unless some Boss has learned that NPC already
-- (an NPC belongs to one Boss).
function Book:Seed()
  local bosses = self.db.bosses
  for _, seed in ipairs(BossBook.SEED) do
    for _, entry in ipairs(seed.bosses) do
      local id, name, status, npcID = entry[1], entry[2], entry[3], entry[4]
      local boss = bosses[id]
      if not boss then
        bosses[id] = { name = name, dungeon = seed.dungeon, order = nextOrder(bosses), status = status,
          npcs = npcID and { [npcID] = true } or {} }
      elseif npcID and not npcOwner(bosses, npcID) then
        if type(boss.npcs) ~= "table" then boss.npcs = {} end
        boss.npcs[npcID] = true
      end
    end
  end
end

-- Marks Boss id "no", or puts a "no" Boss back to the status it had before.
-- Returns the new status (nil for an unknown Boss).
function Book:Toggle(id)
  local boss = self.db.bosses[id]
  if not boss then return nil end
  if boss.status == "no" then
    boss.status, boss.before = boss.before or "unknown", nil
  else
    boss.status, boss.before = "no", boss.status
  end
  return boss.status
end

-- The Bosses per dungeon, each list in order:
-- { { name, paid, reals, bosses = { { id, name, status, paidAt }, … } }, … }
-- (reals = the Bosses with status yes, paid = those of them that paid today;
-- paidAt only when today; a Boss whose name was never readable is
-- "Encounter <id>"). Dungeons in the order their first Boss was seen.
function Book:Dungeons(now, resetIn)
  local list = {}
  for id, boss in pairs(self.db.bosses) do list[#list + 1] = { id = id, boss = boss } end
  table.sort(list, function(a, b) return a.boss.order < b.boss.order end)
  local dungeons, byName = {}, {}
  for _, entry in ipairs(list) do
    local boss = entry.boss
    local group = byName[boss.dungeon]
    if not group then
      group = { name = boss.dungeon, paid = 0, reals = 0, bosses = {} }
      byName[boss.dungeon] = group
      dungeons[#dungeons + 1] = group
    end
    local paidAt = self:PaidAt(entry.id, now, resetIn)
    local name = boss.name or ("Encounter " .. entry.id)
    group.bosses[#group.bosses + 1] = { id = entry.id, name = name, status = boss.status, paidAt = paidAt }
    if boss.status == "yes" then
      group.reals = group.reals + 1
      if paidAt then group.paid = group.paid + 1 end
    end
  end
  return dungeons
end

-- Boss id as the Reminder takes it: { id, name, dungeon, status, paid (Paid
-- Today) }; nil for a Boss not in the book.
function Book:Boss(id, now, resetIn)
  local boss = self.db.bosses[id]
  if not boss then return nil end
  return { id = id, name = boss.name or ("Encounter " .. id), dungeon = boss.dungeon, status = boss.status,
    paid = self:PaidAt(id, now, resetIn) ~= nil }
end

-- How many Bosses paid the character a Real today (one per Boss, the
-- Emperor's two count once).
function Book:RealsToday(now, resetIn)
  local count = 0
  if not self.character then return count end
  for id in pairs(self.db.paid[self.character]) do
    if self.db.bosses[id] and self:PaidAt(id, now, resetIn) then count = count + 1 end
  end
  return count
end

-- The open Bosses of dungeon: status yes or unknown and not Paid Today, in
-- order ({ { id, name, status }, … }).
function Book:OpenIn(dungeon, now, resetIn)
  local open = {}
  for _, group in ipairs(self:Dungeons(now, resetIn)) do
    if group.name == dungeon then
      for _, boss in ipairs(group.bosses) do
        if boss.status ~= "no" and not boss.paidAt then open[#open + 1] = boss end
      end
    end
  end
  return open
end
