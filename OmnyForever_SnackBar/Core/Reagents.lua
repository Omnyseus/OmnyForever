-- SnackBar: Reagents (pure): the items a class's spells use up (Ankh, Symbol
-- of Kings, candles ...), which of them a character follows, and which are
-- low enough to show. A Reagent is no Snack: it has no Buff and is not
-- clicked, it only shows once the bags hold Low at or fewer of it.
-- Data from Forever's client tables (wow-data tools/snackbar_reagents.py):
-- SpellReagents joined with the spells a class learns (SkillLineAbility).
local _, ns = ...

local Reagents = {}
ns.Reagents = Reagents

-- [class] = { { id = itemID, stack = a full stack, make = true when only the
-- rogue's poison recipes use it, uses = { { spellID, spell name, rank among
-- the spells of that name, amount per cast } } } }.
Reagents.LIST = {
  -- BEGIN generated
  -- generated: wow-data tools/snackbar_reagents.py, build 1.60.1.71619, 33 reagents
  PALADIN = {
    { id = 17033, stack = 5, -- Symbol of Divinity
      uses = { { 19752, "Divine Intervention", 1, 1 } } },
    { id = 21177, stack = 100, -- Symbol of Kings
      uses = { { 25898, "Greater Blessing of Kings", 1, 1 }, { 25782, "Greater Blessing of Might", 1, 1 }, { 25916, "Greater Blessing of Might", 2, 1 }, { 25894, "Greater Blessing of Wisdom", 1, 1 }, { 25918, "Greater Blessing of Wisdom", 2, 1 } } },
  },
  ROGUE = {
    { id = 2928, stack = 20, make = true, -- Dust of Decay
      uses = { { 8681, "Instant Poison", 1, 1 }, { 8687, "Instant Poison II", 1, 3 }, { 5763, "Mind-numbing Poison", 1, 1 }, { 8694, "Mind-numbing Poison II", 1, 4 } } },
    { id = 2930, stack = 20, make = true, -- Essence of Pain
      uses = { { 3420, "Crippling Poison", 1, 1 }, { 5763, "Mind-numbing Poison", 1, 1 }, { 8694, "Mind-numbing Poison II", 1, 4 }, { 13220, "Wound Poison", 1, 1 }, { 13228, "Wound Poison II", 1, 1 } } },
    { id = 3371, stack = 20, make = true, -- Empty Vial
      uses = { { 3420, "Crippling Poison", 1, 1 }, { 8681, "Instant Poison", 1, 1 }, { 5763, "Mind-numbing Poison", 1, 1 } } },
    { id = 3372, stack = 20, make = true, -- Leaded Vial
      uses = { { 2835, "Deadly Poison", 1, 1 }, { 2837, "Deadly Poison II", 1, 1 }, { 8687, "Instant Poison II", 1, 1 }, { 8691, "Instant Poison III", 1, 1 }, { 8694, "Mind-numbing Poison II", 1, 1 }, { 13220, "Wound Poison", 1, 1 }, { 13228, "Wound Poison II", 1, 1 } } },
    { id = 3818, stack = 20, make = true, -- Fadeleaf
      uses = { { 6510, "Blinding Powder", 1, 1 } } },
    { id = 5140, stack = 20, -- Flash Powder
      uses = { { 1856, "Vanish", 1, 1 }, { 1857, "Vanish", 2, 1 } } },
    { id = 5173, stack = 20, make = true, -- Deathweed
      uses = { { 2835, "Deadly Poison", 1, 1 }, { 2837, "Deadly Poison II", 1, 2 }, { 11357, "Deadly Poison III", 1, 3 }, { 11358, "Deadly Poison IV", 1, 5 }, { 25347, "Deadly Poison V", 1, 7 }, { 458822, "Occult Poison I", 1, 5 }, { 1214168, "Occult Poison II", 1, 7 }, { 13220, "Wound Poison", 1, 1 }, { 13228, "Wound Poison II", 1, 2 }, { 13229, "Wound Poison III", 1, 2 }, { 13230, "Wound Poison IV", 1, 2 } } },
    { id = 5530, stack = 20, -- Blinding Powder
      uses = { { 2094, "Blind", 1, 1 } } },
    { id = 8923, stack = 20, make = true, -- Essence of Agony
      uses = { { 3421, "Crippling Poison II", 1, 3 }, { 11400, "Mind-numbing Poison III", 1, 2 }, { 439505, "Numbing Poison", 1, 1 }, { 458822, "Occult Poison I", 1, 5 }, { 439500, "Sebacious Poison", 1, 4 }, { 13229, "Wound Poison III", 1, 1 }, { 13230, "Wound Poison IV", 1, 2 } } },
    { id = 8924, stack = 20, make = true, -- Dust of Deterioration
      uses = { { 439503, "Atrophic Poison", 1, 7 }, { 8691, "Instant Poison III", 1, 1 }, { 11341, "Instant Poison IV", 1, 2 }, { 11342, "Instant Poison V", 1, 3 }, { 11343, "Instant Poison VI", 1, 4 }, { 11400, "Mind-numbing Poison III", 1, 2 }, { 439505, "Numbing Poison", 1, 3 } } },
    { id = 8925, stack = 20, make = true, -- Crystal Vial
      uses = { { 439503, "Atrophic Poison", 1, 1 }, { 3421, "Crippling Poison II", 1, 1 }, { 11357, "Deadly Poison III", 1, 1 }, { 11358, "Deadly Poison IV", 1, 1 }, { 25347, "Deadly Poison V", 1, 1 }, { 11341, "Instant Poison IV", 1, 1 }, { 11342, "Instant Poison V", 1, 1 }, { 11343, "Instant Poison VI", 1, 1 }, { 11400, "Mind-numbing Poison III", 1, 1 }, { 439505, "Numbing Poison", 1, 1 }, { 458822, "Occult Poison I", 1, 1 }, { 1214168, "Occult Poison II", 1, 1 }, { 439500, "Sebacious Poison", 1, 1 }, { 13229, "Wound Poison III", 1, 1 }, { 13230, "Wound Poison IV", 1, 1 } } },
  },
  PRIEST = {
    { id = 17028, stack = 20, -- Holy Candle
      uses = { { 21562, "Prayer of Fortitude", 1, 1 } } },
    { id = 17029, stack = 20, -- Sacred Candle
      uses = { { 21564, "Prayer of Fortitude", 2, 1 }, { 27683, "Prayer of Shadow Protection", 1, 1 }, { 27681, "Prayer of Spirit", 1, 1 } } },
    { id = 17056, stack = 20, -- Light Feather
      uses = { { 1706, "Levitate", 1, 1 } } },
  },
  SHAMAN = {
    { id = 17030, stack = 5, -- Ankh
      uses = { { 20608, "Reincarnation", 1, 1 }, { 21169, "Reincarnation", 2, 1 } } },
    { id = 17057, stack = 20, -- Shiny Fish Scales
      uses = { { 131, "Water Breathing", 1, 1 } } },
    { id = 17058, stack = 20, -- Fish Oil
      uses = { { 546, "Water Walking", 1, 1 } } },
  },
  MAGE = {
    { id = 17020, stack = 20, -- Arcane Powder
      uses = { { 23028, "Arcane Brilliance", 1, 1 } } },
    { id = 17031, stack = 10, -- Rune of Teleportation
      uses = { { 1297659, "Teleport: Dalaran", 1, 1 }, { 3565, "Teleport: Darnassus", 1, 1 }, { 3562, "Teleport: Ironforge", 1, 1 }, { 3567, "Teleport: Orgrimmar", 1, 1 }, { 3561, "Teleport: Stormwind", 1, 1 }, { 3566, "Teleport: Thunder Bluff", 1, 1 }, { 3563, "Teleport: Undercity", 1, 1 } } },
    { id = 17032, stack = 10, -- Rune of Portals
      uses = { { 11419, "Portal: Darnassus", 1, 1 }, { 11416, "Portal: Ironforge", 1, 1 }, { 11417, "Portal: Orgrimmar", 1, 1 }, { 10059, "Portal: Stormwind", 1, 1 }, { 11420, "Portal: Thunder Bluff", 1, 1 }, { 11418, "Portal: Undercity", 1, 1 } } },
    { id = 17056, stack = 20, -- Light Feather
      uses = { { 130, "Slow Fall", 1, 1 }, { 1302508, "Study", 1, 1 } } },
  },
  WARLOCK = {
    { id = 5565, stack = 5, -- Infernal Stone
      uses = { { 1122, "Inferno", 1, 1 } } },
    { id = 6265, stack = 1, -- Soul Shard
      uses = { { 6366, "Create Firestone", 1, 1 }, { 17951, "Create Firestone", 2, 1 }, { 17952, "Create Firestone", 3, 1 }, { 17953, "Create Firestone", 4, 1 }, { 5699, "Create Healthstone", 1, 1 }, { 6201, "Create Healthstone", 2, 1 }, { 6202, "Create Healthstone", 3, 1 }, { 11729, "Create Healthstone", 4, 1 }, { 11730, "Create Healthstone", 5, 1 }, { 693, "Create Soulstone", 1, 1 }, { 20752, "Create Soulstone", 2, 1 }, { 20755, "Create Soulstone", 3, 1 }, { 20756, "Create Soulstone", 4, 1 }, { 20757, "Create Soulstone", 5, 1 }, { 2362, "Create Spellstone", 1, 1 }, { 17727, "Create Spellstone", 2, 1 }, { 17728, "Create Spellstone", 3, 1 }, { 437169, "Portal of Summoning", 1, 5 }, { 698, "Ritual of Summoning", 1, 1 }, { 17877, "Shadowburn", 1, 1 }, { 18867, "Shadowburn", 2, 1 }, { 18868, "Shadowburn", 3, 1 }, { 18869, "Shadowburn", 4, 1 }, { 18870, "Shadowburn", 5, 1 }, { 18871, "Shadowburn", 6, 1 }, { 6353, "Soul Fire", 1, 1 }, { 17924, "Soul Fire", 2, 1 }, { 1098, "Subjugate Demon", 1, 1 }, { 11725, "Subjugate Demon", 2, 1 }, { 11726, "Subjugate Demon", 3, 1 }, { 691, "Summon Felhunter", 1, 1 }, { 713, "Summon Incubus", 1, 1 }, { 712, "Summon Succubus", 1, 1 }, { 697, "Summon Voidwalker", 1, 1 } } },
    { id = 16583, stack = 5, -- Demonic Figurine
      uses = { { 18540, "Ritual of Doom", 1, 1 } } },
  },
  DRUID = {
    { id = 17021, stack = 20, -- Wild Berries
      uses = { { 21849, "Gift of the Wild", 1, 1 } } },
    { id = 17026, stack = 20, -- Wild Thornroot
      uses = { { 21850, "Gift of the Wild", 2, 1 } } },
    { id = 17034, stack = 20, -- Maple Seed
      uses = { { 20484, "Rebirth", 1, 1 } } },
    { id = 17035, stack = 20, -- Stranglethorn Seed
      uses = { { 20739, "Rebirth", 2, 1 } } },
    { id = 17036, stack = 20, -- Ashwood Seed
      uses = { { 20742, "Rebirth", 3, 1 } } },
    { id = 17037, stack = 20, -- Hornbeam Seed
      uses = { { 20747, "Rebirth", 4, 1 } } },
    { id = 17038, stack = 20, -- Ironwood Seed
      uses = { { 20748, "Rebirth", 5, 1 } } },
  },
  -- END generated
}

-- Kept by hand, not generated ----------------------------------------------------------

Reagents.SOUL_SHARD = 6265

-- Ammunition has a row for each kind. This key holds what goes for all of them:
-- fill (Fill ammo bag). Older builds kept the numbers of the one row here.
Reagents.AMMO = 0
Reagents.AMMO_SHOW_AT, Reagents.AMMO_STACK = 200, 200
-- Weapons that shoot it: item class Weapon, subclass Bow, Gun, Crossbow.
Reagents.WEAPON_CLASS = 2
Reagents.SHOOTS = { [2] = true, [3] = true, [18] = true }
-- Ammunition: { the damage per second it adds, the level it needs } (wow-data
-- forever/FACTS.md): arrows for bows and crossbows, bullets for guns.
Reagents.GUN = 3
Reagents.ARROWS = {
  [2512] = { 1.5, 1 }, -- Rough Arrow
  [2515] = { 3.5, 10 }, -- Sharp Arrow
  [3030] = { 7.5, 25 }, -- Razor Arrow
  [3464] = { 9.5, 0 }, -- Feathered Arrow
  [9399] = { 11.5, 35 }, -- Precision Arrow
  [11285] = { 13, 40 }, -- Jagged Arrow
  [10579] = { 14.5, 37 }, -- Explosive Arrow
  [19316] = { 16.5, 51 }, -- Ice Threaded Arrow
  [18042] = { 17.5, 52 }, -- Thorium Headed Arrow
  [12654] = { 20, 54 }, -- Doomshot
  [274387] = { 24.5, 60 }, -- Swiftfeather Arrow
}
Reagents.BULLETS = {
  [2516] = { 1.5, 1 }, -- Light Shot
  [4960] = { 2.14, 0 }, -- Flash Pellet
  [8067] = { 2.31, 5 }, -- Crafted Light Shot
  [2519] = { 3.5, 10 }, -- Heavy Shot
  [5568] = { 4, 13 }, -- Smooth Pebble
  [8068] = { 4.5, 15 }, -- Crafted Heavy Shot
  [3033] = { 7.5, 25 }, -- Solid Shot
  [8069] = { 8.5, 30 }, -- Crafted Solid Shot
  [3465] = { 9.5, 0 }, -- Exploding Shot
  [10512] = { 12.5, 37 }, -- Hi-Impact Mithril Slugs
  [11284] = { 13, 40 }, -- Accurate Slugs
  [10513] = { 15, 44 }, -- Mithril Gyro-Shot
  [19317] = { 16.5, 51 }, -- Ice Threaded Bullet
  [15997] = { 17.5, 52 }, -- Thorium Shells
  [11630] = { 18, 47 }, -- Rockshard Pellets
  [13377] = { 20.5, 56 }, -- Miniature Cannon Balls
  [274388] = { 24.5, 60 }, -- Swiftstrike Shot
}
-- In the client but not known to be obtainable: listed only when carried.
Reagents.RARE_AMMO = { [10579] = true }
-- The kinds vendors sell; the others are made, looted or quest rewards (partly
-- from web sources, so Auto-buy still buys one that a vendor does sell).
Reagents.SOLD_AMMO = {
  [2512] = true, [2515] = true, [3030] = true, [11285] = true, -- Rough, Sharp, Razor, Jagged Arrow
  [2516] = true, [2519] = true, [3033] = true, [11284] = true, -- Light, Heavy, Solid Shot, Accurate Slugs
}
-- Binds when picked up, so it is not in the auction house either: Ice Threaded
-- Arrow and Bullet, Doomshot, Miniature Cannon Balls.
Reagents.BOUND_AMMO = { [19316] = true, [19317] = true, [12654] = true, [13377] = true }
-- Classes that follow it from the start; others often wear a bow for its stats.
Reagents.AMMO_CLASS = { HUNTER = true }

-- Reagents of travel and utility spells (Light Feather, Shiny Fish Scales,
-- Fish Oil): off until the player switches them on.
Reagents.MINOR = { [17056] = true, [17057] = true, [17058] = true }

-- Low at where a fifth of a stack does not fit (Soul Shards don't stack; 40
-- arrows are gone in one fight).
Reagents.SHOW_AT = { [Reagents.SOUL_SHARD] = 2 }

-- Made by a spell and bound: no vendor and no auction house has it, so it takes no Want.
Reagents.NO_WANT = { [Reagents.SOUL_SHARD] = true }

-- Reagents of spells no vendor sells, but the auction house can have: Light Feather,
-- Shiny Fish Scales, Fish Oil, Blinding Powder, Fadeleaf (wow-data forever/FACTS.md:
-- in none of 163 vendors' goods; no Horde vendor seen).
Reagents.UNSOLD = { [17056] = true, [17057] = true, [17058] = true, [5530] = true, [3818] = true }

-- What one costs at a vendor in copper, without a discount (client data 1.60.1.71619,
-- ItemSparse: BuyPrice for VendorStackCount). A price seen at a vendor goes before it.
Reagents.VENDOR_PRICE = {
  [2512] = 10 / 200, [2515] = 50 / 200, [3030] = 300 / 200, [11285] = 1000 / 200,
  [2516] = 10 / 200, [2519] = 50 / 200, [3033] = 300 / 200, [11284] = 1000 / 200,
  [2928] = 20, [2930] = 50, [3371] = 20 / 5, [3372] = 200 / 5, [5140] = 25, [5173] = 100,
  [5565] = 5000, [8923] = 200, [8924] = 100, [8925] = 2500 / 5, [16583] = 10000, [17020] = 1000,
  [17021] = 700, [17026] = 1000, [17028] = 700, [17029] = 1000, [17030] = 2000, [17031] = 1000,
  [17032] = 2000, [17033] = 2000, [17034] = 200, [17035] = 400, [17036] = 800, [17037] = 1400,
  [17038] = 2000, [21177] = 3000 / 20,
}

Reagents.MAX = 9999 -- the highest Low at and Want

-- The list ------------------------------------------------------------------------------

-- The Reagents of a class (the shipped entries; read-only), {} for a class
-- without any.
function Reagents.For(class)
  return Reagents.LIST[class] or {}
end

-- The shipped entry of itemID for the class, or nil.
function Reagents.Entry(class, id)
  for _, e in ipairs(Reagents.For(class)) do
    if e.id == id then return e end
  end
end

-- The Low at a Reagent starts with: about a fifth of a full stack, at least 1.
function Reagents.DefaultShowAt(entry)
  return Reagents.SHOW_AT[entry.id] or math.max(1, math.floor((entry.stack or 1) / 5))
end

-- { [itemID] = true } for the Reagents that are on until the player says
-- otherwise: those of the highest rank the character knows of each spell
-- (isKnown(spellID)), but poison materials and the MINOR ones.
function Reagents.DefaultOn(class, isKnown)
  local best = {} -- spell name -> highest known rank
  for _, e in ipairs(Reagents.For(class)) do
    for _, use in ipairs(e.uses) do
      local name, rank = use[2], use[3]
      if isKnown(use[1]) and rank > (best[name] or 0) then best[name] = rank end
    end
  end
  local on = {}
  for _, e in ipairs(Reagents.For(class)) do
    if not e.make and not Reagents.MINOR[e.id] then
      for _, use in ipairs(e.uses) do
        if best[use[2]] == use[3] then on[e.id] = true end
      end
    end
  end
  return on
end

-- Sets unlearned = { name, level (nil unknown) } on each row of a spell's Reagent
-- while the character knows none of the spells that use it, not at any rank:
-- the spell it can learn first. isKnown(spellID) gives nil when the client
-- does not tell: then nothing is marked. level(spellID) = the level it is
-- learned at, or nil. Poison materials are left out: recipes, not spells.
function Reagents.MarkUnlearned(rows, isKnown, level)
  for _, r in ipairs(rows) do
    local first, firstLevel
    if not r.ammo and not r.make then
      for _, use in ipairs(r.uses) do
        if isKnown(use[1]) ~= false then
          first = nil
          break
        end
        local at = level(use[1])
        if not first or at and (not firstLevel or at < firstLevel) then first, firstLevel = use, at end
      end
    end
    r.unlearned = first and { name = first[2], level = firstLevel } or nil
  end
end

-- What the character saved ---------------------------------------------------------------
-- saved = { [itemID] = { on = true/false (shown on the Strip when low: from older
-- builds, where a Setup has not chosen), showAt = n,
-- buy = true/false (Auto-buy), want = n } }, each
-- field only once the player set it. What a Setup shows is its own: on =
-- { [itemID] = true/false } (Store:ReagentsOn). saved[Reagents.AMMO].fill = true: the ammo
-- bag is filled in place of the Want of ammunition.

local function whole(n, low)
  n = tonumber(n)
  if not n or n ~= n then return nil end
  n = math.floor(n)
  if n < low then return nil end
  return math.min(n, Reagents.MAX)
end

-- Repairs saved in place and returns it (a table in any case).
function Reagents.Clean(saved)
  if type(saved) ~= "table" then return {} end
  for id, r in pairs(saved) do
    if type(id) ~= "number" or type(r) ~= "table" then
      saved[id] = nil
    else
      if type(r.on) ~= "boolean" then r.on = nil end
      if type(r.buy) ~= "boolean" then r.buy = nil end
      r.showAt = whole(r.showAt, 0)
      r.want = not Reagents.NO_WANT[id] and whole(r.want, 1) or nil
      r.fill = id == Reagents.AMMO and r.fill == true or nil
      if next(r) == nil then saved[id] = nil end
    end
  end
  return saved
end

local function slot(saved, id)
  if type(saved[id]) ~= "table" then saved[id] = {} end
  return saved[id]
end

-- Switches a Reagent on or off; false for anything but true / false.
function Reagents.SetOn(saved, id, on)
  if type(on) ~= "boolean" then return false end
  slot(saved, id).on = on
  return true
end

-- Auto-buy of a Reagent on or off; false for one that takes no Want.
function Reagents.SetBuy(saved, id, on)
  if type(on) ~= "boolean" or Reagents.NO_WANT[id] then return false end
  slot(saved, id).buy = on
  return true
end

-- Sets Low at (0 and up; 0 shows it only once there is none left). nil or
-- "" goes back to the shipped number.
function Reagents.SetShowAt(saved, id, n)
  if n == nil or n == "" then
    slot(saved, id).showAt = nil
    return true
  end
  n = whole(n, 0)
  if not n then return false end
  slot(saved, id).showAt = n
  return true
end

-- Sets the Want (1 and up); nil, "" or 0 clears it. false for a Reagent
-- that takes none.
function Reagents.SetWant(saved, id, n)
  if Reagents.NO_WANT[id] then return false end
  if n == nil or n == "" or tonumber(n) == 0 then
    slot(saved, id).want = nil
    return true
  end
  n = whole(n, 1)
  if not n then return false end
  slot(saved, id).want = n
  return true
end

-- Fill ammo bag on or off (the number typed as Want stays).
function Reagents.SetFill(saved, on)
  if type(on) ~= "boolean" then return false end
  slot(saved, Reagents.AMMO).fill = on or nil
  return true
end

-- Moves what an older build saved for "the ammunition" to the kind in the slot.
function Reagents.MoveAmmo(saved, slotID)
  local old = saved[Reagents.AMMO]
  if type(old) ~= "table" or not slotID or (old.on == nil and old.showAt == nil and old.want == nil) then return end
  if type(saved[slotID]) ~= "table" then saved[slotID] = { on = old.on, showAt = old.showAt, buy = old.buy, want = old.want } end
  saved[Reagents.AMMO] = old.fill and { fill = true } or nil
end

-- Whether itemID is ammunition this file knows.
function Reagents.IsAmmo(itemID) return (Reagents.ARROWS[itemID] or Reagents.BULLETS[itemID]) ~= nil end

-- Whether no vendor is known to sell it: no Auto-buy, its Want is for the auction house.
function Reagents.IsUnsold(itemID)
  return Reagents.UNSOLD[itemID] == true or Reagents.IsAmmo(itemID) and not Reagents.SOLD_AMMO[itemID]
end

-- What an older build bought with its one Auto-buy switch on (each shown Reagent
-- with a Want, or ammunition to fill the ammo bag) keeps being bought.
function Reagents.MoveAutoBuy(saved, rows)
  local ids = {}
  for id, r in pairs(saved) do
    if type(r) == "table" and r.on == true and r.want then ids[id] = true end
  end
  for _, r in ipairs(rows) do
    if r.on and (r.want or r.fill) then ids[r.id] = true end
  end
  for id in pairs(ids) do
    if not Reagents.IsUnsold(id) and slot(saved, id).buy == nil then Reagents.SetBuy(saved, id, true) end
  end
end

-- The rows that go on the Shopping List: those with a Want that vendors
-- don't sell and that do not bind.
function Reagents.ForAuction(rows)
  local list = {}
  for _, r in ipairs(rows) do
    if r.unsold and r.want and not Reagents.BOUND_AMMO[r.itemID] then list[#list + 1] = r end
  end
  return list
end

-- How many of a row (with bank) are to buy for its Want: where the auction house has it, what
-- bags and bank lack, as of a Snack; where a vendor does, what the bags lack, as that
-- is what Auto-buy fills up. nil: it takes none, or fills the ammo bag.
function Reagents.ToBuy(r)
  if not r.canWant or r.fill and r.buy then return nil end
  return math.max(0, (r.want or 0) - r.count - (r.unsold and r.bank or 0))
end

-- Where a row comes from: "vendor", "auction", or nil when neither has it.
function Reagents.Source(r)
  if Reagents.NO_WANT[r.itemID] or Reagents.BOUND_AMMO[r.itemID] then return nil end
  return r.unsold and "auction" or "vendor"
end

-- What the page says it costs, for `price` of one (nil: unknown): text, and whether that is
-- what is still to pay (Buy times the price) and not just the price of one (ammunition: of
-- 200). money(copper) gives the text of a sum.
function Reagents.CostText(r, price, money)
  if not Reagents.Source(r) then return "-", false end
  if not price then return "no price", false end
  local buy = Reagents.ToBuy(r) or 0
  if buy > 0 then return money(math.ceil(price * buy)), true end
  if r.ammo then return money(math.ceil(price * 200)) .. " per 200", false end
  return money(math.ceil(price)) .. " each", false
end

-- The view ------------------------------------------------------------------------------

-- One row per Reagent of the class, in the shipped order: { id, itemID, stack, make,
-- minor, on, start (on where a Setup has not chosen), showAt, shipped (the shipped Low at), buy (Auto-buy), canBuy, want, canWant, count,
-- low (count is at or below Low at), uses }. counts = { [itemID] = n in the
-- bags }, defaultOn as Reagents.DefaultOn gives it. ammo (only for a character
-- who wears a weapon that shoots) = { list = the kinds to list (Reagents.AmmoList),
-- slot = the one in the ammo slot, loose = the one that should be there but is
-- not (Reagents.BetterAmmo), bag = whether an ammo bag is worn }: a row for each
-- comes first, with ammo = its damage, unsold (no vendor is known to sell it),
-- slotted, loose (always low), canFill and
-- fill (Fill ammo bag). hidden: taken off, not merely never on. setupOn is what the Setup shows (Store:ReagentsOn).
function Reagents.Rows(class, saved, counts, defaultOn, ammo, setupOn)
  saved, counts, defaultOn = saved or {}, counts or {}, defaultOn or {}
  local entries, rows = {}, {}
  local all = ammo and type(saved[Reagents.AMMO]) == "table" and saved[Reagents.AMMO] or {}
  for _, id in ipairs(ammo and ammo.list or {}) do
    entries[#entries + 1] = { id = id, stack = Reagents.AMMO_STACK, uses = {}, ammo = (Reagents.ARROWS[id] or Reagents.BULLETS[id] or { 0 })[1] }
  end
  for _, e in ipairs(Reagents.For(class)) do entries[#entries + 1] = e end
  for i, e in ipairs(entries) do
    local own = type(saved[e.id]) == "table" and saved[e.id] or {}
    local loose = e.ammo ~= nil and ammo.loose == e.id
    local on = own.on
    if on == nil then
      if e.ammo then on = Reagents.AMMO_CLASS[class] == true and e.id == (ammo.loose or ammo.slot)
      else on = defaultOn[e.id] == true end
    end
    local start = on
    if setupOn and type(setupOn[e.id]) == "boolean" then on = setupOn[e.id] end
    local shipped = e.ammo and Reagents.AMMO_SHOW_AT or Reagents.DefaultShowAt(e)
    local showAt = own.showAt or shipped
    local count = counts[e.id] or 0
    local canFill = e.ammo ~= nil and ammo.bag == true
    local unsold = Reagents.IsUnsold(e.id)
    local buy = own.buy == true and not Reagents.NO_WANT[e.id] and not Reagents.UNSOLD[e.id]
    rows[i] = {
      id = e.id, itemID = e.id, ammo = e.ammo, stack = e.stack, make = e.make == true, minor = Reagents.MINOR[e.id] == true,
      on = on, start = start, hidden = not on and (start or setupOn ~= nil and setupOn[e.id] == false), showAt = showAt, shipped = shipped, want = own.want, canWant = not Reagents.NO_WANT[e.id],
      unsold = unsold, buy = buy,
      -- Ammunition that a vendor turned out to sell (Always upgrade) keeps its box.
      canBuy = not Reagents.NO_WANT[e.id] and (not unsold or buy),
      count = count, low = count <= showAt or loose, uses = e.uses,
      loose = loose, slotted = e.ammo ~= nil and ammo.slot == e.id,
      canFill = canFill, fill = canFill and all.fill == true,
    }
  end
  return rows
end

-- The rows the Reagent Strip shows: on, low, of a learned spell and not Dismissed
-- (dismissed = { [itemID] = true }).
function Reagents.Shown(rows, dismissed)
  local shown = {}
  for _, r in ipairs(rows) do
    if r.on and r.low and not r.unlearned and not (dismissed and dismissed[r.id]) then shown[#shown + 1] = r end
  end
  return shown
end

-- What uses a Reagent, for the page and the tooltip.
function Reagents.UseText(row)
  if row.unlearned then
    return "Not learned yet: " .. row.unlearned.name .. (row.unlearned.level and ", level " .. row.unlearned.level or "")
  end
  if row.loose then return "Not in your ammo slot yet" end
  if row.ammo then
    return (row.slotted and "In your ammo slot" or ("+%g damage per second"):format(math.floor(row.ammo * 2) / 2))
      .. (row.unsold and (Reagents.BOUND_AMMO[row.id] and ", not sold" or ", from the auction house") or "")
  end
  return table.concat(Reagents.SpellNames(row), ", ") .. (row.unsold and ". Auction house" or "")
end

-- The spells that use a Reagent, each name once, in the shipped order.
function Reagents.SpellNames(row)
  local names, seen = {}, {}
  for _, use in ipairs(row.uses or {}) do
    if not seen[use[2]] then
      seen[use[2]] = true
      names[#names + 1] = use[2]
    end
  end
  return names
end

-- Ammunition ----------------------------------------------------------------------------

-- The kinds to list, the strongest first: those the character can use at its
-- level, and any other it carries or has in the slot. count(itemID).
function Reagents.AmmoList(gun, level, count, slotID)
  local kinds, list = gun and Reagents.BULLETS or Reagents.ARROWS, {}
  for id, k in pairs(kinds) do
    if id == slotID or k[2] <= level and not Reagents.RARE_AMMO[id] or count(id) > 0 then list[#list + 1] = id end
  end
  if slotID and not kinds[slotID] then list[#list + 1] = slotID end -- one this list does not know
  local function damage(id) return kinds[id] and kinds[id][1] or 0 end
  table.sort(list, function(a, b)
    if damage(a) ~= damage(b) then return damage(a) > damage(b) end
    return a < b
  end)
  return list
end

-- The kinds of a list that the character carries and can use, the strongest first.
function Reagents.CarriedAmmo(gun, level, list, count)
  local kinds, carried = gun and Reagents.BULLETS or Reagents.ARROWS, {}
  for _, id in ipairs(list) do
    if count(id) > 0 and (not kinds[id] or kinds[id][2] <= level) then carried[#carried + 1] = id end
  end
  return carried
end

-- What should be in the ammo slot (slotID with `count` left; nil: empty) but is
-- not: the strongest carried one, if it is stronger or the slot's is used up; or nil.
function Reagents.BetterAmmo(gun, carried, slotID, count)
  local kinds, best = gun and Reagents.BULLETS or Reagents.ARROWS, carried[1]
  if not best or best == slotID then return nil end
  if slotID and count > 0 and (not kinds[slotID] or not kinds[best] or kinds[best][1] <= kinds[slotID][1]) then return nil end
  return best
end

-- The next kind carried after the one in the slot, the strongest after the
-- weakest; nil without another one.
function Reagents.NextAmmo(carried, slotID)
  local at = 0
  for i, id in ipairs(carried) do if id == slotID then at = i end end
  local id = carried[at % math.max(1, #carried) + 1]
  if id ~= slotID then return id end
end

-- Auto-buy ------------------------------------------------------------------------------

-- What the slots of one kind of bag still take of an item without a new slot,
-- and how many slots are empty.
local function room(slots, itemID, stack)
  local started, empty = 0, 0
  for _, s in ipairs(slots or {}) do
    if not s.itemID then empty = empty + 1
    elseif s.itemID == itemID then started = started + math.max(0, stack - s.count) end
  end
  return started, empty
end

-- How much more of the ammunition the ammo bag takes: its empty slots and its
-- started stacks. Other ammunition in it counts as taken.
function Reagents.AmmoBagRoom(slots, ammoID, stack)
  local started, empty = room(slots, ammoID, stack)
  return started + empty * stack
end

-- Which of Vendor.Bags beside the normal ones takes the item: "arrows" (a
-- quiver), "bullets" (an ammo pouch) or nil.
local function ammoBagOf(itemID)
  return Reagents.ARROWS[itemID] and "arrows" or Reagents.BULLETS[itemID] and "bullets" or nil
end

-- What to buy from a vendor. vendor = its rows (Vendor.Rows), rows =
-- Reagents.Rows, money in copper, bags = Vendor.Bags. Returns { buys = the
-- calls in their order, { index, itemID, n, cost }, each at most a full stack;
-- missing = what is wanted and sold here but can't be bought, { itemID, n, why =
-- "money" / "space" / "stock" / "other" / "barred", or "full" (n = 0: the ammo
-- bag has no room for a kind that is not in it) } }. Fill ammo bag goes to the
-- first (strongest) kind with Auto-buy that is sold here. Only rows with buy. A vendor sells part of a
-- bundle too (114 of 200 arrows; wow-data forever/FACTS.md), so exactly the Want.
function Reagents.BuyPlan(vendor, rows, money, bags)
  local plan = { buys = {}, missing = {} }
  local _, free = room(bags.normal)
  local ammoFree = {}
  for _, of in ipairs({ "arrows", "bullets" }) do ammoFree[of] = select(2, room(bags[of])) end
  local filled -- the kind that fills the ammo bag
  for _, r in ipairs(rows) do
    local need, why
    local of = r.ammo and ammoBagOf(r.itemID) or nil
    for _, v in ipairs(vendor) do
      if r.buy and v.itemID == r.itemID and not (r.fill and filled and filled ~= r.itemID) then
        if not need then
          if r.fill then
            filled, need = r.itemID, Reagents.AmmoBagRoom(bags[of], r.itemID, v.stack)
            if need == 0 and r.count == 0 then why = "full" end
          else
            need = r.canWant and r.want and r.want - r.count or 0
          end
        end
        local want = need
        if want > 0 then
          -- The tightest limit is the reason when it is not enough.
          local started = room(bags.normal, r.itemID, v.stack)
          if of then started = started + room(bags[of], r.itemID, v.stack) end
          local slots = free + (of and ammoFree[of] or 0)
          local most = want
          local function limit(n, reason)
            if n < most then most, why = math.max(0, n), reason end
          end
          if v.other then limit(0, "other") elseif v.barred then limit(0, "barred") end
          if v.stock then limit(v.stock, "stock") end
          limit(started + slots * v.stack, "space")
          if v.price > 0 then limit(math.floor(money * v.bundle / v.price), "money") end
          local n = most
          need = need - n
          local used = math.ceil(math.max(0, n - started) / v.stack)
          local inAmmoBag = of and math.min(used, ammoFree[of]) or 0
          if of then ammoFree[of] = ammoFree[of] - inAmmoBag end
          free = free - (used - inAmmoBag)
          -- Started stacks are topped up first: the full stacks after that arrive whole.
          local top = math.min(started, n)
          while n > 0 do
            local now = math.min(v.stack, top > 0 and top or n)
            top = top - now
            local cost = math.ceil(now * v.price / v.bundle)
            plan.buys[#plan.buys + 1] = { index = v.index, itemID = v.itemID, n = now, cost = cost }
            n, money = n - now, math.max(0, money - cost)
          end
          if most == want then why = nil break end
        end
      end
    end
    if why then plan.missing[#plan.missing + 1] = { itemID = r.itemID, n = need, why = why } end
  end
  return plan
end

-- Always upgrade: the strongest ammunition sold here for money that the
-- character can use at its level, when it is stronger than the strongest
-- with Auto-buy and a Want (or to fill the ammo bag); nil otherwise. Returns { from, to
-- (item IDs), showAt, want (what `to` has from then on: its own numbers, else those
-- of `from`), rows = the rows as they are then, for BuyPlan }.
function Reagents.Upgrade(rows, vendor, level)
  local sold, from, to = {}, nil, nil
  for _, v in ipairs(vendor) do
    if not v.other and not v.barred then sold[v.itemID] = true end
  end
  for _, r in ipairs(rows) do -- the strongest first
    local kind = Reagents.ARROWS[r.itemID] or Reagents.BULLETS[r.itemID]
    if r.ammo and r.buy and (r.want or r.fill) then
      from = r
      break
    end
    if not to and r.ammo and kind and kind[2] <= level and sold[r.itemID] then to = r end
  end
  if not from or not to or to.ammo <= from.ammo then return nil end
  local up = { from = from.itemID, to = to.itemID, on = from.start, want = to.want or from.want, rows = {},
    showAt = to.showAt ~= to.shipped and to.showAt or from.showAt }
  for i, r in ipairs(rows) do
    local copy = {}
    for k, v in pairs(r) do copy[k] = v end
    if r == from then copy.buy = false end
    if r == to then copy.buy, copy.want = true, up.want end
    up.rows[i] = copy
  end
  return up
end

-- What a plan made with up.rows does about the stronger kind: "buys" it, "has"
-- enough of it already, or nil: it can't be bought now, so the old one stays.
function Reagents.UpgradeResult(plan, up)
  for _, b in ipairs(plan.buys) do if b.itemID == up.to then return "buys" end end
  for _, m in ipairs(plan.missing) do if m.itemID == up.to then return nil end end
  return "has"
end

-- Saves an upgrade: Auto-buy goes over to the stronger kind, and its place on the
-- Reagent Bar in every Setup that shows the old one (whose numbers stay for when
-- it is shown again). setups: a list of what each shows (Store:AllReagentsOn).
function Reagents.ApplyUpgrade(saved, up, setups)
  Reagents.SetBuy(saved, up.from, false)
  Reagents.SetBuy(saved, up.to, true)
  local shown = up.on
  for _, on in ipairs(setups or {}) do
    local had = on[up.from]
    if had == nil then had = up.on end
    shown = shown or had
    if had then on[up.from], on[up.to] = false, true
    elseif up.on and on[up.to] == nil then on[up.to] = false end
  end
  if up.on then
    Reagents.SetOn(saved, up.from, false)
    Reagents.SetOn(saved, up.to, true)
  end
  if shown then
    Reagents.SetShowAt(saved, up.to, up.showAt ~= Reagents.AMMO_SHOW_AT and up.showAt or nil)
  end
  Reagents.SetWant(saved, up.to, up.want)
end

-- Another addon that buys at vendors by itself ------------------------------------------

-- The Reagents Auto-buy and another addon would both buy. goods = { { key = an item ID
-- or Reagents.AMMO (any ammunition), keep = how many it fills up to } }. Returns
-- { { itemID, want (nil: fills the ammo bag), key, keep } } in the order of the rows.
function Reagents.Clashes(rows, goods)
  local keeps, list = {}, {}
  for _, g in ipairs(goods) do keeps[g.key] = g.keep or 0 end
  for _, r in ipairs(rows) do
    local key = r.ammo and keeps[Reagents.AMMO] and Reagents.AMMO or r.itemID
    if keeps[key] and r.buy and (r.fill or (r.want or 0) > 0) then
      list[#list + 1] = { itemID = r.itemID, want = not r.fill and r.want or nil, key = key, keep = keeps[key] }
    end
  end
  return list
end

-- The rows with Auto-buy off for what clashes, for BuyPlan and Upgrade: nothing of
-- it is bought before the player has chosen who buys it.
function Reagents.HoldClashes(rows, clashes)
  local held, list = {}, {}
  for _, c in ipairs(clashes) do held[c.itemID] = true end
  for i, r in ipairs(rows) do
    list[i] = r
    if held[r.itemID] then
      list[i] = {}
      for k, v in pairs(r) do list[i][k] = v end
      list[i].buy = false
    end
  end
  return list
end

local WHY = {
  money = "not enough money", space = "no room in your bags", stock = "the vendor has no more",
  other = "costs more than money", barred = "not sold to you", failed = "the game did not sell it",
  closed = "the vendor closed", full = "your ammo bag is full",
}

-- The chat line after a plan was run, or nil when there is nothing to say.
-- bought = what Vendor.Buy tells, name(itemID), money(copper) = as text.
function Reagents.BuyText(plan, bought, name, money)
  local order, asked, cost = {}, {}, {}
  for _, b in ipairs(plan.buys) do
    if not asked[b.itemID] then order[#order + 1], asked[b.itemID], cost[b.itemID] = b.itemID, 0, 0 end
    asked[b.itemID], cost[b.itemID] = asked[b.itemID] + b.n, cost[b.itemID] + b.cost
  end
  local got, left, spent = {}, {}, 0
  for _, id in ipairs(order) do
    local n = bought[id] or 0
    if n > 0 then
      got[#got + 1] = n .. " " .. name(id)
      spent = spent + n / asked[id] * cost[id]
    end
    if n < asked[id] then
      left[#left + 1] = (asked[id] - n) .. " " .. name(id) .. " (" .. WHY[bought.closed and "closed" or "failed"] .. ")"
    end
  end
  for _, m in ipairs(plan.missing) do left[#left + 1] = (m.n > 0 and m.n .. " " or "") .. name(m.itemID) .. " (" .. WHY[m.why] .. ")" end
  local parts = {}
  if #got > 0 then parts[1] = "Bought " .. table.concat(got, ", ") .. " for " .. money(spent) .. "." end
  if #left > 0 then parts[#parts + 1] = "Not bought: " .. table.concat(left, ", ") .. "." end
  return #parts > 0 and table.concat(parts, " ") or nil
end
