-- The Entry store: what counts as an Entry against the Limit, per character.
local H = require("harness")
local ns = H.loadCore()
local Entries = ns.Entries

local OMNY, ALT = "Omny Bonk", "Twink Bonk"
local STRAT = { name = "Stratholme", type = "party", mapID = 329 }
local BRD = { name = "Blackrock Depths", type = "party", mapID = 230 }
local T0 = 1800000000

-- The Entry the character entered at `entered`, as the store lists it (nil when it lists none).
local function listed(store, character, entered)
  for _, entry in ipairs(store:List(character, entered)) do
    if entry.entered == entered then return entry end
  end
end

print("Entries")

H.test("a new instance is an Entry", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  H.eq(store:Count(OMNY, T0 + 10), 1)
  H.eq(db.characters[OMNY].entries, { { name = "Stratholme", mapID = 329, entered = T0 } })
end)

H.test("walking out and back into the same instance is the same Entry", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, STRAT, T0 + 660)
  H.eq(store:Count(OMNY, T0 + 700), 1)
end)

H.test("another instance is a new Entry", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, BRD, T0 + 900)
  H.eq(store:Count(OMNY, T0 + 900), 2)
end)

H.test("the time last left is stored with the Entry", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, STRAT, T0 + 660)
  store:Leave(OMNY, T0 + 900)
  H.eq(db.characters[OMNY].entries[1].left, T0 + 900)
end)

H.test("entering after a reset is a new Entry, even in the same dungeon", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Reset(OMNY)
  store:Enter(OMNY, STRAT, T0 + 660)
  H.eq(store:Count(OMNY, T0 + 700), 2)
  -- the reset is used up: out and in again is the same Entry
  store:Leave(OMNY, T0 + 800)
  store:Enter(OMNY, STRAT, T0 + 860)
  H.eq(store:Count(OMNY, T0 + 900), 2)
end)

H.test("a reset is remembered across a reload", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Reset(OMNY)
  store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0 + 660)
  H.eq(store:Count(OMNY, T0 + 700), 2)
end)

H.test("a reload inside the instance is the same Entry", function()
  local db = {}
  Entries.Open(db):Enter(OMNY, STRAT, T0)
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0 + 300)
  H.eq(store:Count(OMNY, T0 + 300), 1)
end)

H.test("battlegrounds, arenas and the open world are not Entries", function()
  local store = Entries.Open({})
  store:Enter(OMNY, { name = "Warsong Gulch", type = "pvp", mapID = 489 }, T0)
  store:Enter(OMNY, { name = "Nagrand Arena", type = "arena", mapID = 559 }, T0 + 1)
  store:Enter(OMNY, { name = "Eastern Kingdoms", type = "none", mapID = 0 }, T0 + 2)
  H.eq(store:Count(OMNY, T0 + 3), 0)
end)

H.test("raids count", function()
  local store = Entries.Open({})
  store:Enter(OMNY, { name = "Molten Core", type = "raid", mapID = 409 }, T0)
  H.eq(store:Count(OMNY, T0), 1)
end)

H.test("a battleground between two visits does not make the dungeon new", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Enter(OMNY, { name = "Warsong Gulch", type = "pvp", mapID = 489 }, T0 + 600)
  store:Enter(OMNY, STRAT, T0 + 1200)
  H.eq(store:Count(OMNY, T0 + 1200), 1)
end)

H.test("each character has its own Entries", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Enter(ALT, STRAT, T0 + 10)
  store:Leave(ALT, T0 + 20)
  store:Enter(ALT, BRD, T0 + 30)
  H.eq({ store:Count(OMNY, T0 + 40), store:Count(ALT, T0 + 40) }, { 1, 2 })
end)

H.test("the same dungeon 30 minutes after leaving is a new Entry: the game has reset the empty instance", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, STRAT, T0 + 600 + 1799)
  H.eq(store:Count(OMNY, T0 + 2400), 1)
  store:Leave(OMNY, T0 + 2500)
  store:Enter(OMNY, STRAT, T0 + 2500 + 1800)
  H.eq(store:Count(OMNY, T0 + 4300), 2) -- the first one, left at T0 + 2500, and the new one
  H.eq(store:List(OMNY, T0 + 4300)[2].entered, T0 + 4300)
end)

H.test("going straight from one instance into another leaves the first", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Enter(OMNY, BRD, T0 + 600)
  H.eq(db.characters[OMNY].entries[1].left, T0 + 600)
end)

H.test("without a readable instance map the instance name tells dungeons apart", function()
  local store = Entries.Open({})
  store:Enter(OMNY, { name = "Stratholme", type = "party" }, T0)
  store:Leave(OMNY, T0 + 300)
  store:Enter(OMNY, { name = "Stratholme", type = "party" }, T0 + 360)
  H.eq(store:Count(OMNY, T0 + 360), 1)
  store:Enter(OMNY, { name = "Blackrock Depths", type = "party" }, T0 + 600)
  H.eq(store:Count(OMNY, T0 + 600), 2)
end)

H.test("a session that ended inside without leaving (a crash) does not make the instance new", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 100)
  store:Enter(OMNY, STRAT, T0 + 200)
  H.eq(store:List(OMNY, T0 + 200)[1].left, nil) -- inside again: not left
  store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0 + 2500)
  H.eq(store:Count(OMNY, T0 + 2500), 1)
end)

-- The window --------------------------------------------------------------------------

H.test("an Entry frees its slot 60 minutes after leaving", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 300)
  store:Enter(OMNY, BRD, T0 + 600)
  store:Leave(OMNY, T0 + 1500)
  H.eq(store:Count(OMNY, T0 + 3899), 2)
  H.eq(store:Count(OMNY, T0 + 3900), 1)
  H.eq(store:Count(OMNY, T0 + 5099), 1)
  H.eq(store:Count(OMNY, T0 + 5100), 0)
end)

H.test("the instance the character stands in never frees its slot", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  H.eq(store:Count(OMNY, T0 + 7200), 1)
  H.eq(store:NextFreeIn(OMNY, T0 + 7200), 3600) -- 60 minutes once it is left
end)

H.test("an instance a crashed session ended inside counts as left when next seen outside", function()
  local db = {}
  Entries.Open(db):Enter(OMNY, STRAT, T0) -- no Leave: the client crashed
  local store = Entries.Open(db)
  store:Enter(OMNY, { name = "Eastern Kingdoms", type = "none" }, T0 + 5000)
  H.eq(store:Count(OMNY, T0 + 8599), 1)
  H.eq(store:Count(OMNY, T0 + 8600), 0)
end)

H.test("an instance a crashed session ended inside counts as left when another one is entered", function()
  local db = {}
  Entries.Open(db):Enter(OMNY, STRAT, T0)
  local store = Entries.Open(db)
  store:Enter(OMNY, BRD, T0 + 5000)
  H.eq(listed(store, OMNY, T0).left, T0 + 5000)
end)

-- In game 2026-12-10: five runs back to back, each left, reset and entered
-- again within seconds; the game refused at 06:20 although the first run
-- was entered 61 minutes before. It was left at 05:31:41.
H.test("five runs back to back: still 5/5 61 minutes after the first was entered", function()
  local store = Entries.Open({})
  local runs = { { 0, 767 }, { 778, 1520 }, { 1531, 2227 }, { 2237, 2953 }, { 2964, 3574 } }
  for _, run in ipairs(runs) do
    store:Reset(OMNY)
    store:Enter(OMNY, { name = "Krol'dok Stronghold", type = "party", mapID = 3039 }, T0 + run[1])
    store:Leave(OMNY, T0 + run[2])
  end
  H.eq(store:Count(OMNY, T0 + 3688), 5) -- 06:20:22, the refusal
  H.eq(store:NextFreeIn(OMNY, T0 + 3688), 767 + 3600 - 3688) -- 06:31:41
end)

H.test("Free Slots are what the Limit of 5 leaves", function()
  local store = Entries.Open({})
  H.eq(store:FreeSlots(OMNY, T0), 5)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 300)
  store:Enter(OMNY, BRD, T0 + 600)
  H.eq(store:FreeSlots(OMNY, T0 + 700), 3)
  H.eq(store:FreeSlots(OMNY, T0 + 3900), 4)
end)

H.test("Free Slots never go below zero", function()
  local store = Entries.Open({})
  for i = 1, 6 do
    store:Reset(OMNY)
    store:Enter(OMNY, STRAT, T0 + i)
    store:Leave(OMNY, T0 + i)
  end
  H.eq({ store:Count(OMNY, T0 + 10), store:FreeSlots(OMNY, T0 + 10) }, { 6, 0 })
end)

H.test("the next Free Slot comes 60 minutes after the Entry left first", function()
  local store = Entries.Open({})
  H.eq(store:NextFreeIn(OMNY, T0), nil)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 300)
  store:Enter(OMNY, BRD, T0 + 600)
  store:Leave(OMNY, T0 + 900)
  H.eq(store:NextFreeIn(OMNY, T0 + 1000), 2900)
  H.eq(store:NextFreeIn(OMNY, T0 + 4000), 500)
  H.eq(store:NextFreeIn(OMNY, T0 + 4500), nil)
end)

H.test("the Entries of a character are listed oldest first with the time each frees its slot", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 300)
  store:Enter(OMNY, BRD, T0 + 600)
  store:Leave(OMNY, T0 + 900)
  H.eq(store:List(OMNY, T0 + 1000), {
    { name = "Stratholme", mapID = 329, entered = T0, left = T0 + 300, freesAt = T0 + 3900 },
    { name = "Blackrock Depths", mapID = 230, entered = T0 + 600, left = T0 + 900, freesAt = T0 + 4500 },
  })
  H.eq(store:List(OMNY, T0 + 3900), {
    { name = "Blackrock Depths", mapID = 230, entered = T0 + 600, left = T0 + 900, freesAt = T0 + 4500 },
  })
end)

H.test("an instance the character was in for over 60 minutes is one Entry when walking back in", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 4000)
  H.eq(store:Count(OMNY, T0 + 4000), 1)
  store:Enter(OMNY, STRAT, T0 + 4060)
  H.eq(store:Count(OMNY, T0 + 4060), 1)
end)

H.test("Entries older than the window are dropped from the store", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 300)
  store:Enter(OMNY, BRD, T0 + 600)
  store:Leave(OMNY, T0 + 900)
  store:Reset(OMNY)
  store:Enter(OMNY, BRD, T0 + 5000)
  -- the newest one before this is kept: its instance ID may still show the new Entry to be the same instance
  H.eq(#db.characters[OMNY].entries, 2)
  store:Leave(OMNY, T0 + 5100)
  store:Enter(OMNY, STRAT, T0 + 5200)
  H.eq(#db.characters[OMNY].entries, 2)
end)

H.test("the store carries its format version; an unknown format starts empty", function()
  local db = {}
  Entries.Open(db):Enter(OMNY, STRAT, T0)
  H.eq(db.version, 1)
  db.version = 99
  local store = Entries.Open(db)
  H.eq({ db.version, store:Count(OMNY, T0) }, { 1, 0 })
end)

-- The instance ID (from a creature's GUID) ----------------------------------------------

H.test("a creature GUID gives the instance map and the instance ID", function()
  H.eq(Entries.ParseGUID("Creature-0-4170-329-14253-10440-00006B2F5A"), { mapID = 329, instanceID = "4170-14253" })
  H.eq(Entries.ParseGUID("Vehicle-0-4170-329-14253-10440-00006B2F5A"), { mapID = 329, instanceID = "4170-14253" })
end)

H.test("players, pets and anything unreadable give no instance ID", function()
  H.eq(Entries.ParseGUID("Player-4170-0123ABCD"), nil)
  H.eq(Entries.ParseGUID("Pet-0-4170-329-14253-417-0100ABCDEF"), nil)
  H.eq(Entries.ParseGUID("Creature-0-4170"), nil)
  H.eq(Entries.ParseGUID(nil), nil)
  H.eq(Entries.ParseGUID(42), nil)
end)

H.test("the instance ID seen inside is stored with the Entry", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-14253" })
  H.eq(db.characters[OMNY].entries[1].instanceID, "4170-14253")
end)

H.test("a creature of another map (a target kept from outside) says nothing", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 0, instanceID = "4170-1" })
  H.eq(db.characters[OMNY].entries[1].instanceID, nil)
end)

H.test("an instance ID seen outside an instance says nothing", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 60)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-9" })
  H.eq(store:List(OMNY, T0 + 90)[1].instanceID, nil)
end)

H.test("same map without a reset seen, but another instance ID: a new Entry from the moment of entering", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Leave(OMNY, T0 + 600)
  -- the group leader reset while the message did not reach us
  store:Enter(OMNY, STRAT, T0 + 700)
  H.eq(store:Count(OMNY, T0 + 710), 1)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-2" })
  H.eq(store:List(OMNY, T0 + 800), {
    { name = "Stratholme", mapID = 329, instanceID = "4170-1", entered = T0, left = T0 + 600, freesAt = T0 + 4200 },
    { name = "Stratholme", mapID = 329, instanceID = "4170-2", entered = T0 + 700, freesAt = T0 + 4400 },
  })
  -- leaving now belongs to the new Entry
  store:Leave(OMNY, T0 + 900)
  H.eq(store:List(OMNY, T0 + 900)[2].left, T0 + 900)
end)

H.test("a reset seen, but the same instance ID as before: still the same Entry", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Leave(OMNY, T0 + 600)
  store:Reset(OMNY) -- another dungeon was reset, this one had someone inside
  store:Enter(OMNY, STRAT, T0 + 700)
  H.eq(store:Count(OMNY, T0 + 710), 2)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  H.eq(store:List(OMNY, T0 + 800), {
    { name = "Stratholme", mapID = 329, instanceID = "4170-1", entered = T0, freesAt = T0 + 4400 },
  })
end)

H.test("back into an earlier instance after another one: the same Entry by its instance ID", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, BRD, T0 + 900)
  store:Identify(OMNY, { mapID = 230, instanceID = "4170-5" })
  store:Leave(OMNY, T0 + 1200)
  store:Enter(OMNY, STRAT, T0 + 1500)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  H.eq(store:Count(OMNY, T0 + 1600), 2)
  store:Leave(OMNY, T0 + 1700)
  H.eq(listed(store, OMNY, T0).left, T0 + 1700)
end)

H.test("a reload inside an earlier instance the character walked back into is still that Entry", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, BRD, T0 + 700)
  store:Leave(OMNY, T0 + 1300)
  store:Enter(OMNY, STRAT, T0 + 1400)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Leave(OMNY, T0 + 1500) -- the reload: out and in at once
  store:Enter(OMNY, STRAT, T0 + 1500)
  H.eq(store:Count(OMNY, T0 + 1500), 2)
end)

H.test("the same instance ID seen again changes nothing", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  H.eq(store:Count(OMNY, T0 + 60), 1)
end)

H.test("only the first instance ID seen during a stay counts", function()
  -- should the IDs turn out not to be stable inside one instance, the count must not run away
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-2" })
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-3" })
  H.eq(store:Count(OMNY, T0 + 60), 1)
  H.eq(store:List(OMNY, T0 + 60)[1].instanceID, "4170-1")
end)

H.test("the store says whether the character's stay still needs an instance ID", function()
  local store = Entries.Open({})
  H.eq(store:NeedsID(OMNY), false)
  store:Enter(OMNY, STRAT, T0)
  H.eq(store:NeedsID(OMNY), true)
  store:Identify(OMNY, { mapID = 0, instanceID = "4170-7" })
  H.eq(store:NeedsID(OMNY), true)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  H.eq(store:NeedsID(OMNY), false)
  store:Leave(OMNY, T0 + 60)
  store:Enter(OMNY, STRAT, T0 + 90)
  H.eq(store:NeedsID(OMNY), true)
end)

H.test("a zone change inside the instance is still the same stay", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Enter(OMNY, STRAT, T0 + 300)
  H.eq({ store:Count(OMNY, T0 + 300), store:NeedsID(OMNY) }, { 1, false })
end)

H.test("a reset seen while inside cannot concern the instance the character stands in", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Reset(OMNY)
  H.eq(store:ResetSeen(OMNY), false)
  store:Leave(OMNY, T0 + 300)
  store:Enter(OMNY, STRAT, T0 + 360)
  H.eq(store:Count(OMNY, T0 + 360), 1)
end)

H.test("the store says whether a reset was seen since the character last entered an instance", function()
  local store = Entries.Open({})
  H.eq(store:ResetSeen(OMNY), false)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 300)
  store:Reset(OMNY)
  H.eq(store:ResetSeen(OMNY), true)
  store:Enter(OMNY, STRAT, T0 + 360)
  H.eq(store:ResetSeen(OMNY), false)
end)

H.test("back in the same instance after more than 60 minutes inside and 30 away: its instance ID keeps it one Entry", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Leave(OMNY, T0 + 4000)
  store:Enter(OMNY, STRAT, T0 + 6000) -- the group stayed inside
  H.eq(store:Count(OMNY, T0 + 6000), 2)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  H.eq(store:Count(OMNY, T0 + 6000), 1)
end)

H.test("a time span reads as minutes and seconds", function()
  H.eq({ Entries.Duration(2600), Entries.Duration(59), Entries.Duration(3600), Entries.Duration(0.4) },
    { "43:20", "0:59", "60:00", "0:01" })
end)

H.test("when an Entry frees its slot, as the texts say it", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  H.eq(Entries.FreeText(store:List(OMNY, T0 + 300)[1], T0 + 300), "free 60:00 after leaving")
  store:Leave(OMNY, T0 + 600)
  H.eq(Entries.FreeText(store:List(OMNY, T0 + 900)[1], T0 + 900), "free in 55:00")
  store:Add(OMNY, "Added by hand", T0 + 900)
  H.eq(Entries.FreeText(store:List(OMNY, T0 + 1000)[2], T0 + 1000), "free in 58:20")
end)

-- Correcting the count by hand ------------------------------------------------------------

H.test("a removed Entry no longer counts", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, BRD, T0 + 900)
  H.eq(store:Remove(OMNY, listed(store, OMNY, T0)), true)
  H.eq(store:List(OMNY, T0 + 1000), { { name = "Blackrock Depths", mapID = 230, entered = T0 + 900, freesAt = T0 + 4600 } })
  H.eq(store:NextFreeIn(OMNY, T0 + 1000), 3600)
end)

H.test("removing an Entry that is not there changes nothing", function()
  local store = Entries.Open({})
  local entry = { name = "Stratholme", mapID = 329, entered = T0, freesAt = T0 + 3600 }
  H.eq(store:Remove(OMNY, entry), false)
  store:Enter(OMNY, STRAT, T0)
  H.eq(store:Remove(ALT, entry), false)
  H.eq(store:Remove(OMNY, entry), true)
  H.eq(store:Remove(OMNY, entry), false) -- a second click on a row not yet redrawn
  H.eq(store:Count(OMNY, T0 + 10), 0)
end)

H.test("walking back into the instance of a removed Entry does not count it again", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Remove(OMNY, listed(store, OMNY, T0))
  store:Enter(OMNY, STRAT, T0 + 60) -- a zone change inside
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, STRAT, T0 + 660)
  H.eq(store:Count(OMNY, T0 + 700), 0)
  store = Entries.Open(db) -- also after a reload
  store:Enter(OMNY, STRAT, T0 + 720)
  store:Leave(OMNY, T0 + 800)
  store:Enter(OMNY, STRAT, T0 + 860)
  H.eq(store:Count(OMNY, T0 + 900), 0)
end)

H.test("a reset after a removed Entry makes the next instance an Entry again", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Remove(OMNY, listed(store, OMNY, T0))
  store:Leave(OMNY, T0 + 600)
  store:Reset(OMNY)
  store:Enter(OMNY, STRAT, T0 + 660)
  H.eq(store:Count(OMNY, T0 + 700), 1)
end)

H.test("a removed Entry is dropped from the store once another instance is the newest", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Remove(OMNY, listed(store, OMNY, T0))
  store:Enter(OMNY, BRD, T0 + 900)
  store:Leave(OMNY, T0 + 1000)
  store:Enter(OMNY, STRAT, T0 + 1100)
  H.eq(#db.characters[OMNY].entries, 2)
  H.eq(store:Count(OMNY, T0 + 1100), 2)
end)

H.test("an Entry added by hand counts for 60 minutes from then", function()
  local db = {}
  local store = Entries.Open(db)
  H.eq(store:Add(OMNY, "Added by hand", T0), true)
  H.eq(store:List(OMNY, T0 + 10), { { name = "Added by hand", manual = true, entered = T0, freesAt = T0 + 3600 } })
  H.eq(Entries.Open(db):Count(OMNY, T0 + 3599), 1)
  H.eq(store:Count(OMNY, T0 + 3600), 0)
end)

H.test("an Entry added by hand does not make the instance the character was in a new one", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Add(OMNY, "Added by hand", T0 + 630)
  store:Enter(OMNY, STRAT, T0 + 660)
  H.eq(store:Count(OMNY, T0 + 700), 2)
end)

H.test("no Entry is added by hand without a Free Slot", function()
  local store = Entries.Open({})
  for i = 1, 5 do H.eq(store:Add(OMNY, "Added by hand", T0 + i), true) end
  H.eq(store:Add(OMNY, "Added by hand", T0 + 10), false)
  H.eq(store:Count(OMNY, T0 + 10), 5)
  H.eq(store:Add(OMNY, "Added by hand", T0 + 3601), true)
end)

H.test("an Entry added by hand can be removed again", function()
  local store = Entries.Open({})
  store:Add(OMNY, "Added by hand", T0)
  H.eq(store:Remove(OMNY, listed(store, OMNY, T0)), true)
  H.eq(store:Count(OMNY, T0 + 10), 0)
end)

H.test("of an instance and an Entry added by hand in the same second, the one chosen is removed", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Add(OMNY, "Added by hand", T0)
  store:Remove(OMNY, store:List(OMNY, T0)[2])
  H.eq(store:List(OMNY, T0 + 10), { { name = "Stratholme", mapID = 329, entered = T0, freesAt = T0 + 3610 } })
end)

H.test("of two Entries added by hand in the same second, removing takes one", function()
  local store = Entries.Open({})
  store:Add(OMNY, "Added by hand", T0)
  store:Add(OMNY, "Added by hand", T0)
  store:Remove(OMNY, listed(store, OMNY, T0))
  H.eq(store:Count(OMNY, T0 + 10), 1)
  store:Remove(OMNY, listed(store, OMNY, T0))
  H.eq(store:Count(OMNY, T0 + 10), 0)
end)

H.test("freed Entries added by hand are dropped from the store", function()
  local db = {}
  local store = Entries.Open(db)
  store:Enter(OMNY, STRAT, T0)
  store:Leave(OMNY, T0 + 600)
  store:Add(OMNY, "Added by hand", T0 + 700)
  store:Enter(OMNY, BRD, T0 + 86400)
  H.eq(#db.characters[OMNY].entries, 2) -- Stratholme (the instance before) and Blackrock Depths
end)

H.test("the Entries are listed with the one that frees first on top", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-1" })
  store:Leave(OMNY, T0 + 600)
  store:Enter(OMNY, STRAT, T0 + 1200) -- taken for the same Entry
  store:Add(OMNY, "Added by hand", T0 + 1205)
  store:Identify(OMNY, { mapID = 329, instanceID = "4170-2" }) -- a new instance after all, entered at T0 + 1200
  local order = {}
  for i, entry in ipairs(store:List(OMNY, T0 + 1300)) do order[i] = entry.entered - T0 end
  H.eq(order, { 0, 1205, 1200 }) -- left T0 + 600; added by hand; still inside
end)

-- The game's refusals ---------------------------------------------------------------------

H.test("a refusal is kept with the count at that moment, and when a new instance was entered next", function()
  local db = {}
  local store = Entries.Open(db)
  for i = 1, 4 do
    store:Reset(OMNY)
    store:Enter(OMNY, STRAT, T0 + i * 100)
    store:Leave(OMNY, T0 + i * 100 + 50)
  end
  store:Refused(OMNY, T0 + 500)
  store:Refused(OMNY, T0 + 600)
  store:Enter(OMNY, STRAT, T0 + 700) -- the same instance: no new Entry, not let in
  store:Leave(OMNY, T0 + 750)
  store:Reset(OMNY)
  store:Enter(OMNY, STRAT, T0 + 800)
  H.eq(Entries.Open(db):Refusals(OMNY), {
    { at = T0 + 500, count = 4 },
    { at = T0 + 600, count = 4, admitted = T0 + 800 },
  })
end)

H.test("only the newest refusals are kept", function()
  local store = Entries.Open({})
  for i = 1, 12 do store:Refused(OMNY, T0 + i) end
  local refusals = store:Refusals(OMNY)
  H.eq({ #refusals, refusals[1].at, refusals[10].at }, { 10, T0 + 3, T0 + 12 })
  H.eq(store:Refusals(ALT), {})
end)

H.test("a refusal says whether it is the first one under the Limit since the game last let a new instance in", function()
  local store = Entries.Open({})
  H.eq(store:Refused(OMNY, T0), true) -- 0/5 and refused
  H.eq(store:Refused(OMNY, T0 + 10), false) -- said already
  store:Enter(OMNY, STRAT, T0 + 20)
  H.eq(store:Refused(OMNY, T0 + 30), true) -- let in since
  for i = 1, 4 do
    store:Leave(OMNY, T0 + 100 + i)
    store:Reset(OMNY)
    store:Enter(OMNY, STRAT, T0 + 100 + i)
  end
  H.eq(store:Refused(OMNY, T0 + 200), false) -- 5/5: the count agrees with the game
end)

-- The account's other characters -------------------------------------------------------------

H.test("the other characters with an Entry, by name, each with its count and next Free Slot", function()
  local store = Entries.Open({})
  store:Enter(OMNY, STRAT, T0)
  store:Enter("Zed Bonk", BRD, T0 + 100)
  store:Enter(ALT, STRAT, T0 + 200)
  store:Leave(ALT, T0 + 300)
  store:Enter(ALT, BRD, T0 + 400)
  H.eq(store:Others(OMNY, T0 + 600), {
    { character = ALT, count = 2, nextFreeIn = 3300 },
    { character = "Zed Bonk", count = 1, nextFreeIn = 3600 },
  })
end)

H.test("a character without a counted Entry is not among the others", function()
  local store = Entries.Open({})
  store:Enter(ALT, STRAT, T0)
  store:Enter("Zed Bonk", BRD, T0 + 100)
  store:Leave(ALT, T0 + 500)
  store:Remove("Zed Bonk", listed(store, "Zed Bonk", T0 + 100))
  H.eq(store:Others(OMNY, T0 + 600), { { character = ALT, count = 1, nextFreeIn = 3500 } })
  H.eq(store:Others(OMNY, T0 + 4100), {})
  H.eq(store:Others(ALT, T0 + 600), {})
end)
