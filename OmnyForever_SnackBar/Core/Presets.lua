-- SnackBar: Presets (pure): a ready list of Snacks per class and spec, picked
-- in the tab (Presets) to start a new Setup. Optional: nothing is set up by
-- default. Item IDs only, from the "best consumables" table of Icy Veins' WoW
-- Forever consumables guide for the spec (read 2026-12-25). Those tables hold
-- more than one line of the Bar does (12), so a Raid list is trimmed by one rule.
-- Kept, in this order: flask, the main potion, the elixirs that stack (of
-- "A or B" the first), Blasted Lands buff, weapon buff, food, chili, drink,
-- rune, Sapper; ammo and poisons first. Left out: what is for one kind of
-- enemy or fight (slaying, protection and AoE potions, Holy Water), elixirs
-- the guide calls defensive or optional, second choices (also a second food,
-- as one Well Fed replaces the other), bandages, grenades;
-- then from the end of the elixirs until it fits.
-- "dungeon" is that guide's cheap list where it has one, else SnackBar's own
-- cheap picks (OWN_DUNGEON below).
-- The guides change: the lists are a start to trim, not a rule.
local _, ns = ...

local Presets = {}
ns.Presets = Presets

Presets.SOURCE = "Icy Veins WoW Forever consumables guides (25 Dec 2026)"

-- Shared rows of many guides.
local SAPPER, MANA_POT, SPELLBLAST = 10646, 13444, 250937

-- { class (UnitClass file name), className, spec, raid = { item IDs }, dungeon = { item IDs } or nil }
Presets.LIST = {
  { class = "WARRIOR", spec = "Arms", raid = {
    274275, -- Flask of Natural Precision
    13442, -- Mighty Rage Potion
    13452, -- Elixir of the Mongoose
    12451, -- Juju Power
    12460, -- Juju Might
    8412, -- Ground Scorpok Assay
    18262, -- Elemental Sharpening Stone
    20452, -- Smoked Desert Dumplings
    12217, -- Dragonbreath Chili
    21151, -- Rumsey Rum Black Label
    5052, -- Unconscious Dig Rat
    SAPPER,
  } },
  { class = "WARRIOR", spec = "Fury", raid = {
    274275, -- Flask of Natural Precision
    13442, -- Mighty Rage Potion
    13452, -- Elixir of the Mongoose
    12451, -- Juju Power
    12460, -- Juju Might
    8412, -- Ground Scorpok Assay
    18262, -- Elemental Sharpening Stone
    20452, -- Smoked Desert Dumplings
    12217, -- Dragonbreath Chili
    21151, -- Rumsey Rum Black Label
    5052, -- Unconscious Dig Rat
    SAPPER,
  } },
  { class = "WARRIOR", spec = "Protection", raid = {
    13510, -- Flask of the Titans
    13455, -- Greater Stoneshield Potion
    250329, -- Elixir of the Phalanx
    13452, -- Elixir of the Mongoose
    12451, -- Juju Power
    12460, -- Juju Might
    9088, -- Gift of Arthas
    8411, -- Lung Juice Cocktail
    18262, -- Elemental Sharpening Stone
    250068, -- Savory Turtle Stew
    12217, -- Dragonbreath Chili
    SAPPER,
  } },
  { class = "PALADIN", spec = "Holy", raid = {
    274274, -- Flask of Natural Aggression
    MANA_POT,
    250341, -- Greater Mageblood Elixir
    250333, -- Greater Cleric's Elixir
    250337, -- Elixir of the Owl
    20747, -- Lesser Mana Oil
    13928, -- Grilled Squid
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "PALADIN", spec = "Protection", raid = {
    13510, -- Flask of the Titans
    MANA_POT,
    250329, -- Elixir of the Phalanx
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "PALADIN", spec = "Retribution", raid = {
    13512, -- Flask of Supreme Power
    SPELLBLAST,
    13452, -- Elixir of the Mongoose
    21546, -- Elixir of Holy Power
    13454, -- Greater Arcane Elixir
    9206, -- Elixir of Greater Strength
    8410, -- R.O.I.D.S.
    3824, -- Shadow Oil
    13933, -- Lobster Stew
    12217, -- Dragonbreath Chili
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "HUNTER", spec = "Beast Mastery", raid = {
    274388, -- Swiftstrike Shot
    MANA_POT,
    250943, -- Major Frenzy Potion
    274274, -- Flask of Natural Aggression
    13452, -- Elixir of the Mongoose
    250350, -- Elixir of Ferocity
    8412, -- Ground Scorpok Assay
    3824, -- Shadow Oil
    250072, -- Swiftstrike Steak
    12217, -- Dragonbreath Chili
    12662, -- Demonic Rune
    SAPPER,
  }, dungeon = {
    18042, -- Thorium Headed Arrow
    6149, -- Greater Mana Potion
    9187, -- Elixir of Greater Agility
    9179, -- Elixir of Greater Intellect
    250340, -- Lesser Mageblood Elixir
    250072, -- Swiftstrike Steak
    3824, -- Shadow Oil
  } },
  { class = "HUNTER", spec = "Marksmanship", raid = {
    274388, -- Swiftstrike Shot
    MANA_POT,
    250943, -- Major Frenzy Potion
    274274, -- Flask of Natural Aggression
    13452, -- Elixir of the Mongoose
    250350, -- Elixir of Ferocity
    9179, -- Elixir of Greater Intellect
    8412, -- Ground Scorpok Assay
    20748, -- Brilliant Mana Oil
    250072, -- Swiftstrike Steak
    12662, -- Demonic Rune
    SAPPER,
  }, dungeon = {
    18042, -- Thorium Headed Arrow
    6149, -- Greater Mana Potion
    9187, -- Elixir of Greater Agility
    9179, -- Elixir of Greater Intellect
    250340, -- Lesser Mageblood Elixir
    250072, -- Swiftstrike Steak
    12404, -- Dense Sharpening Stone
  } },
  { class = "HUNTER", spec = "Survival", raid = {
    274388, -- Swiftstrike Shot
    MANA_POT,
    250943, -- Major Frenzy Potion
    274276, -- Flask of Natural Swiftness
    13452, -- Elixir of the Mongoose
    250350, -- Elixir of Ferocity
    8412, -- Ground Scorpok Assay
    3824, -- Shadow Oil
    250072, -- Swiftstrike Steak
    12217, -- Dragonbreath Chili
    12662, -- Demonic Rune
    SAPPER,
  }, dungeon = {
    18042, -- Thorium Headed Arrow
    6149, -- Greater Mana Potion
    9187, -- Elixir of Greater Agility
    9179, -- Elixir of Greater Intellect
    250340, -- Lesser Mageblood Elixir
    250072, -- Swiftstrike Steak
    12404, -- Dense Sharpening Stone
  } },
  { class = "ROGUE", spec = "Assassination", raid = {
    8928, -- Instant Poison VI (main hand)
    8985, -- Deadly Poison IV (off hand, as the guide names it)
    274275, -- Flask of Natural Precision
    250943, -- Major Frenzy Potion
    7676, -- Thistle Tea
    13452, -- Elixir of the Mongoose
    12451, -- Juju Power
    12460, -- Juju Might
    8412, -- Ground Scorpok Assay
    18262, -- Elemental Sharpening Stone
    250072, -- Swiftstrike Steak
    SAPPER,
  } },
  { class = "ROGUE", spec = "Combat", raid = {
    8928, -- Instant Poison VI (main hand)
    8985, -- Deadly Poison IV (off hand, as the guide names it)
    274275, -- Flask of Natural Precision
    250943, -- Major Frenzy Potion
    7676, -- Thistle Tea
    13452, -- Elixir of the Mongoose
    12451, -- Juju Power
    12460, -- Juju Might
    8412, -- Ground Scorpok Assay
    18262, -- Elemental Sharpening Stone
    250072, -- Swiftstrike Steak
    SAPPER,
  } },
  { class = "ROGUE", spec = "Subtlety", raid = {
    8928, -- Instant Poison VI
    7676, -- Thistle Tea
    274275, -- Flask of Natural Precision
    12451, -- Juju Power
    13452, -- Elixir of the Mongoose
    250329, -- Elixir of the Phalanx
    12460, -- Juju Might
    8412, -- Ground Scorpok Assay
    12404, -- Dense Sharpening Stone
    13932, -- Poached Sunscale Salmon
    12217, -- Dragonbreath Chili
    SAPPER,
  } },
  { class = "PRIEST", spec = "Discipline", raid = {
    13511, -- Flask of Distilled Wisdom
    MANA_POT,
    250341, -- Greater Mageblood Elixir
    250333, -- Greater Cleric's Elixir
    250337, -- Elixir of the Owl
    8424, -- Gizzard Gum
    20747, -- Lesser Mana Oil
    250075, -- Prehistoric Pulled Raptor
    20520, -- Dark Rune
    18284, -- Kreeg's Stout Beatdown
    19440, -- Powerful Anti-Venom
  } },
  { class = "PRIEST", spec = "Holy", raid = {
    13511, -- Flask of Distilled Wisdom
    MANA_POT,
    250341, -- Greater Mageblood Elixir
    250333, -- Greater Cleric's Elixir
    250337, -- Elixir of the Owl
    8424, -- Gizzard Gum
    20747, -- Lesser Mana Oil
    250075, -- Prehistoric Pulled Raptor
    20520, -- Dark Rune
    18284, -- Kreeg's Stout Beatdown
    19440, -- Powerful Anti-Venom
  } },
  { class = "PRIEST", spec = "Shadow", raid = {
    SPELLBLAST, MANA_POT,
    12662, -- Demonic Rune
    13512, -- Flask of Supreme Power
    13454, -- Greater Arcane Elixir
    9264, -- Elixir of Shadow Power
    250337, -- Elixir of the Owl
    250341, -- Greater Mageblood Elixir
    13935, -- Baked Salmon
    20750, -- Wizard Oil
  } },
  { class = "SHAMAN", spec = "Elemental", raid = {
    13512, -- Flask of Supreme Power
    MANA_POT,
    250343, -- Elixir of Nature Power
    13454, -- Greater Arcane Elixir
    250341, -- Greater Mageblood Elixir
    250337, -- Elixir of the Owl
    8423, -- Cerebral Cortex Compound
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    18284, -- Kreeg's Stout Beatdown
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "SHAMAN", spec = "Enhancement", raid = {
    MANA_POT,
    13512, -- Flask of Supreme Power
    12451, -- Juju Power
    13452, -- Elixir of the Mongoose
    250341, -- Greater Mageblood Elixir
    13454, -- Greater Arcane Elixir
    250343, -- Elixir of Nature Power
    12460, -- Juju Might
    8410, -- R.O.I.D.S.
    3824, -- Shadow Oil
    250075, -- Prehistoric Pulled Raptor
    12217, -- Dragonbreath Chili
  }, dungeon = {
    6149, -- Greater Mana Potion
    9206, -- Elixir of Greater Strength
    13452, -- Elixir of the Mongoose
    250340, -- Lesser Mageblood Elixir
    13928, -- Grilled Squid
    3824, -- Shadow Oil
  } },
  { class = "SHAMAN", spec = "Restoration", raid = {
    274274, -- Flask of Natural Aggression
    MANA_POT,
    250333, -- Greater Cleric's Elixir
    250341, -- Greater Mageblood Elixir
    250337, -- Elixir of the Owl
    8423, -- Cerebral Cortex Compound
    20747, -- Lesser Mana Oil
    249870, -- Sage's Tea
    18284, -- Kreeg's Stout Beatdown
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "MAGE", spec = "Arcane", raid = {
    13512, -- Flask of Supreme Power
    SPELLBLAST,
    MANA_POT,
    250341, -- Greater Mageblood Elixir
    13454, -- Greater Arcane Elixir
    6373, -- Elixir of Firepower (the guide has one table for Arcane and Fire)
    250337, -- Elixir of the Owl
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "MAGE", spec = "Fire", raid = {
    13512, -- Flask of Supreme Power
    SPELLBLAST,
    MANA_POT,
    250341, -- Greater Mageblood Elixir
    13454, -- Greater Arcane Elixir
    6373, -- Elixir of Firepower
    250337, -- Elixir of the Owl
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "MAGE", spec = "Frost", raid = {
    13512, -- Flask of Supreme Power
    250338, -- Elixir of Sages
    13933, -- Lobster Stew
    20750, -- Wizard Oil
    277501, -- Scroll of Imbue Greater Frost
    MANA_POT,
    8008, -- Mana Ruby
    SAPPER,
  } },
  { class = "WARLOCK", spec = "Affliction", raid = {
    13512, -- Flask of Supreme Power
    SPELLBLAST,
    13454, -- Greater Arcane Elixir
    9264, -- Elixir of Shadow Power
    250337, -- Elixir of the Owl
    250341, -- Greater Mageblood Elixir
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    21151, -- Rumsey Rum Black Label
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "WARLOCK", spec = "Demonology", raid = {
    13512, -- Flask of Supreme Power
    SPELLBLAST,
    13454, -- Greater Arcane Elixir
    9264, -- Elixir of Shadow Power
    250337, -- Elixir of the Owl
    250341, -- Greater Mageblood Elixir
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    21151, -- Rumsey Rum Black Label
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "WARLOCK", spec = "Destruction", raid = {
    13512, -- Flask of Supreme Power
    SPELLBLAST,
    13454, -- Greater Arcane Elixir
    6373, -- Elixir of Firepower
    9264, -- Elixir of Shadow Power
    250337, -- Elixir of the Owl
    250341, -- Greater Mageblood Elixir
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    21151, -- Rumsey Rum Black Label
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "DRUID", spec = "Balance", raid = {
    13512, -- Flask of Supreme Power
    13454, -- Greater Arcane Elixir
    250337, -- Elixir of the Owl
    SPELLBLAST,
    20750, -- Wizard Oil
    13935, -- Baked Salmon
    18284, -- Kreeg's Stout Beatdown
    SAPPER,
  } },
  { class = "DRUID", spec = "Feral DPS", raid = {
    274274, -- Flask of Natural Aggression
    13442, -- Mighty Rage Potion
    13452, -- Elixir of the Mongoose
    9206, -- Elixir of Greater Strength
    246948, -- Distilled Firewater
    250341, -- Greater Mageblood Elixir
    8410, -- R.O.I.D.S.
    12404, -- Dense Sharpening Stone
    250072, -- Swiftstrike Steak
    7676, -- Thistle Tea
    20520, -- Dark Rune
    SAPPER,
  } },
  { class = "DRUID", spec = "Feral Tank", raid = {
    274275, -- Flask of Natural Precision
    13455, -- Greater Stoneshield Potion
    13452, -- Elixir of the Mongoose
    250329, -- Elixir of the Phalanx
    9206, -- Elixir of Greater Strength
    246948, -- Distilled Firewater
    9088, -- Gift of Arthas
    8410, -- R.O.I.D.S.
    18262, -- Elemental Sharpening Stone
    250070, -- Bear Bruscitti
    SAPPER,
  } },
  { class = "DRUID", spec = "Restoration", raid = {
    13511, -- Flask of Distilled Wisdom
    250341, -- Greater Mageblood Elixir
    250337, -- Elixir of the Owl
    MANA_POT,
    20747, -- Lesser Mana Oil
    249870, -- Sage's Tea
    18284, -- Kreeg's Stout Beatdown
    8424, -- Gizzard Gum
    SAPPER,
  } },
}

-- Dungeon lists for the specs whose guide has no cheap list: SnackBar's own
-- picks, by one rule modelled on the guides' cheap lists (no flasks, Juju,
-- Blasted Lands buffs, runes, explosives; the cheaper elixir and potion; the
-- same food, weapon buff, ammo and poison). Shown like the guides' lists.
local GREATER_MANA, MAJOR_HEAL, LESSER_MAGEBLOOD, ARCANE = 6149, 13446, 250340, 9155
local OWN_DUNGEON = {
  WARRIOR = {
    Arms = { 13442, MAJOR_HEAL, 9206, 9187, 12404, 13928 },
    Fury = { 13442, MAJOR_HEAL, 9206, 9187, 12404, 13928 },
    Protection = { MAJOR_HEAL, 8951, 250334, 9206, 12404, 250068 },
  },
  PALADIN = {
    Holy = { GREATER_MANA, LESSER_MAGEBLOOD, 20747, 249870 },
    Protection = { GREATER_MANA, MAJOR_HEAL, 8951, 250334, 20750, 13935 },
    Retribution = { GREATER_MANA, 9206, 9187, 3824, 13928 },
  },
  ROGUE = {
    Assassination = { 8928, MAJOR_HEAL, 9187, 7676, 12404, 250072 },
    Combat = { 8928, MAJOR_HEAL, 9187, 7676, 12404, 250072 },
    Subtlety = { 8928, MAJOR_HEAL, 9187, 7676, 12404, 250072 },
  },
  PRIEST = {
    Discipline = { GREATER_MANA, LESSER_MAGEBLOOD, 20747, 250075 },
    Holy = { GREATER_MANA, LESSER_MAGEBLOOD, 20747, 250075 },
    Shadow = { GREATER_MANA, 9264, ARCANE, LESSER_MAGEBLOOD, 20750, 13935 },
  },
  SHAMAN = {
    Elemental = { GREATER_MANA, ARCANE, LESSER_MAGEBLOOD, 20750, 13935 },
    Restoration = { GREATER_MANA, LESSER_MAGEBLOOD, 20747, 249870 },
  },
  MAGE = {
    Arcane = { GREATER_MANA, LESSER_MAGEBLOOD, ARCANE, 20750, 13935 },
    Fire = { GREATER_MANA, LESSER_MAGEBLOOD, ARCANE, 6373, 20750, 13935 },
    Frost = { GREATER_MANA, 17708, ARCANE, 20750, 13933, 8008 },
  },
  WARLOCK = {
    Affliction = { MAJOR_HEAL, 9264, ARCANE, 20750, 13935 },
    Demonology = { MAJOR_HEAL, 9264, ARCANE, 20750, 13935 },
    Destruction = { MAJOR_HEAL, 9264, ARCANE, 20750, 13935 },
  },
  DRUID = {
    Balance = { GREATER_MANA, ARCANE, LESSER_MAGEBLOOD, 20750, 13935 },
    ["Feral DPS"] = { MAJOR_HEAL, 9187, 9206, 7676, 12404, 250072 },
    ["Feral Tank"] = { MAJOR_HEAL, 8951, 250334, 9187, 12404, 250070 },
    Restoration = { GREATER_MANA, LESSER_MAGEBLOOD, 20747, 249870 },
  },
}
for _, p in ipairs(Presets.LIST) do
  local own = OWN_DUNGEON[p.class] and OWN_DUNGEON[p.class][p.spec]
  if own and not p.dungeon then p.dungeon = own end
end

Presets.CLASS_NAMES = {
  WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
Presets.CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- The classes in menu order, `own` (the player's class) first.
function Presets.Classes(own)
  local list = {}
  if Presets.CLASS_NAMES[own] then list[1] = own end
  for _, c in ipairs(Presets.CLASS_ORDER) do if c ~= own then list[#list + 1] = c end end
  return list
end

-- The Presets of a class, in order.
function Presets.ForClass(class)
  local list = {}
  for _, p in ipairs(Presets.LIST) do if p.class == class then list[#list + 1] = p end end
  return list
end

-- The Preset of class and spec (case and spaces ignored), or nil.
function Presets.Find(class, spec)
  local function key(s) return (tostring(s or "")):lower():gsub("[%s_%-]", "") end
  for _, p in ipairs(Presets.LIST) do
    if key(p.class) == key(class) and key(p.spec) == key(spec) then return p end
  end
end

-- A Preset's list: kind "raid" or "dungeon" (nil when it has none), and the
-- name of the Setup it starts ("Fury Raid").
function Presets.Items(p, kind)
  local list
  if kind == "dungeon" then list = p.dungeon else list = p.raid end
  if not list then return nil end
  local copy = {}
  for i, id in ipairs(list) do copy[i] = id end
  return copy, p.spec .. (kind == "dungeon" and " Dungeon" or " Raid")
end
