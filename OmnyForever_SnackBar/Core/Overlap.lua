-- SnackBar: Snacks whose Buff does not stack with something on you (pure).
-- A Scroll of Stamina or an Intellect elixir does nothing while the class Buff
-- of its stat is on you, so the Bar shows it as Covered; with no such Buff on
-- you but a class that casts it in the group (or you), it shows who to ask.
-- Of two elixirs or scrolls of one stat only the stronger counts: the weaker is Covered.
-- Rules: Wowhead "How Consumables Stack in WoW: Forever" (Dec 2026); amounts
-- and elixirs of two stats from Forever's client data.
local _, ns = ...

local Overlap = {}
ns.Overlap = Overlap

-- Each Kind: the scrolls (item IDs, all ranks), the class Buffs that
-- replace them (one spell ID per Buff: every rank has the same name, so an
-- Aura is matched by name or spell ID) and the classes that cast them.
-- On Forever an elixir does not stack with the class Buff of its stat either
-- (unlike Classic): the elixirs are in STATS, their stat names the Kind.
Overlap.KINDS = {
  {
    key = "stamina", label = "Stamina", stat = "Sta",
    snacks = { 1180, 1711, 4422, 10307 }, -- Scroll of Stamina I-IV (no single-Stamina elixir on Forever)
    buffs = { 1243, 21562 }, -- Power Word: Fortitude, Prayer of Fortitude
    classes = { PRIEST = "Power Word: Fortitude" },
  },
  {
    key = "intellect", label = "Intellect", stat = "Int",
    snacks = { 955, 2290, 4419, 10308 }, -- Scroll of Intellect I-IV
    buffs = { 1459, 23028 }, -- Arcane Intellect, Arcane Brilliance
    classes = { MAGE = "Arcane Intellect" },
  },
  {
    key = "spirit", label = "Spirit", stat = "Spi",
    snacks = { 1181, 1712, 4424, 10306 }, -- Scroll of Spirit I-IV
    buffs = { 14752, 27681 }, -- Divine Spirit, Prayer of Spirit
    -- Divine Spirit is a Discipline talent: not every Priest has it.
    classes = { PRIEST = "Divine Spirit (if they have the talent)" },
  },
}

-- Elixirs, scrolls and Juju Power per stat: one
-- of a stat counts, the strongest ("only the highest counts", wow-data
-- forever/FACTS.md "Consumable stacking"; seen in game with Scroll of Intellect IV
-- under Greater Intellect: "a more powerful spell is active"). [itemID] = { spell = its use
-- spell, which is its Buff, [stat] = amount }; crit in %. Amounts and spells
-- from Forever's client data (wow-data forever/data/consumables.csv, build
-- 71427). An amount of true is not in that data: it counts as at least as
-- strong as any other, both ways (it covers and is covered).
-- Each stat is replaced on its own: a two-stat elixir is Covered only when
-- both its stats are, else the tooltip names the part lost ("partial").
-- Whether the game drops such an elixir whole is not known (FACTS).
Overlap.STATS = {
  -- Strength
  [2454] = { spell = 2367, Str = 4 }, -- Elixir of Minor Strength
  [3391] = { spell = 3164, Str = 8 }, -- Elixir of Ogre Strength
  [250349] = { spell = 1250984, Str = 10 }, -- Elixir of Strength
  [9206] = { spell = 11405, Str = 25 }, -- Elixir of Greater Strength (Giants in Classic)
  [954] = { spell = 8118, Str = 5 }, -- Scroll of Strength I
  [2289] = { spell = 8119, Str = 9 }, -- Scroll of Strength II
  [4426] = { spell = 8120, Str = 13 }, -- Scroll of Strength III
  [10310] = { spell = 12179, Str = 17 }, -- Scroll of Strength IV
  [12451] = { spell = 16323, Str = 30 }, -- Juju Power (a quest item, not in the csv: SpellEffect of build 71542)
  [13453] = { spell = 17537, Str = 18, Sta = 18 }, -- Elixir of Brute Force
  [250350] = { spell = 1250985, Str = 18, Agi = 18 }, -- Elixir of Ferocity
  [250351] = { spell = 1250986, Str = 25, crit = 2 }, -- Elixir of the Grizzly
  -- Agility
  [2457] = { spell = 2374, Agi = 4 }, -- Elixir of Minor Agility
  [3390] = { spell = 3160, Agi = 8 }, -- Elixir of Lesser Agility
  [8949] = { spell = 11328, Agi = 15 }, -- Elixir of Agility
  [9187] = { spell = 11334, Agi = 25 }, -- Elixir of Greater Agility
  [3012] = { spell = 8115, Agi = 5 }, -- Scroll of Agility I
  [1477] = { spell = 8116, Agi = 9 }, -- Scroll of Agility II
  [4425] = { spell = 8117, Agi = 13 }, -- Scroll of Agility III
  [10309] = { spell = 12174, Agi = 17 }, -- Scroll of Agility IV
  [13452] = { spell = 17538, Agi = 25, crit = 2 }, -- Elixir of the Mongoose
  [250328] = { spell = 1250918, Agi = 25, Int = 25 }, -- Elixir of Cunning
  -- Stamina
  [1180] = { spell = 8099, Sta = 4 }, -- Scroll of Stamina I
  [1711] = { spell = 8100, Sta = 8 }, -- Scroll of Stamina II
  [4422] = { spell = 8101, Sta = 12 }, -- Scroll of Stamina III
  [10307] = { spell = 12178, Sta = 16 }, -- Scroll of Stamina IV
  -- Intellect
  [955] = { spell = 8096, Int = 4 }, -- Scroll of Intellect I
  [2290] = { spell = 8097, Int = 8 }, -- Scroll of Intellect II
  [4419] = { spell = 8098, Int = 12 }, -- Scroll of Intellect III
  [10308] = { spell = 12176, Int = 16 }, -- Scroll of Intellect IV
  [3383] = { spell = 3166, Int = 3 }, -- Elixir of Wisdom
  [250353] = { spell = 1250988, Int = 6 }, -- Elixir of Lesser Intellect
  [250354] = { spell = 1250989, Int = 10 }, -- Elixir of Intellect
  [9179] = { spell = 11396, Int = 25 }, -- Elixir of Greater Intellect
  [289082] = { spell = 1327736, Int = 2 }, -- Elixir of Endless Intellect
  [13447] = { spell = 17535, Int = 18, Spi = 18 }, -- Elixir of the Sages
  [250337] = { spell = 1250940, Int = 25, crit = 2 }, -- Elixir of the Owl
  -- Spirit
  [1181] = { spell = 8112, Spi = 3 }, -- Scroll of Spirit I
  [1712] = { spell = 8113, Spi = 7 }, -- Scroll of Spirit II
  [4424] = { spell = 8114, Spi = 11 }, -- Scroll of Spirit III
  [10306] = { spell = 12177, Spi = 15 }, -- Scroll of Spirit IV
  [250344] = { spell = 1250974, Spi = 3 }, -- Elixir of Minor Spirit
  [250345] = { spell = 1250976, Spi = 6 }, -- Elixir of Lesser Spirit
  [250346] = { spell = 1250978, Spi = 10 }, -- Elixir of Spirit
  [250347] = { spell = 1250979, Spi = 18 }, -- Elixir of Greater Spirit
  [250338] = { spell = 1250941, Spi = 25, crit = 2 }, -- Elixir of Sages
  [250348] = { spell = 1250981, Spi = 25, crit = 2 }, -- Elixir of the Whale
  -- crit only
  [289087] = { spell = 1327753, crit = 4 }, -- Elixir of Endless Opportunity
}

-- The order stats are named in, and their names.
local STAT_ORDER = { "Str", "Agi", "Sta", "Int", "Spi", "crit" }
local STAT_LABEL = { Str = "Strength", Agi = "Agility", Sta = "Stamina", Int = "Intellect", Spi = "Spirit" }
local function statLabel(stat, amount)
  if stat == "crit" then return (type(amount) == "number" and amount .. "% " or "") .. "crit" end
  return STAT_LABEL[stat]
end

-- Snacks that don't stack with each other whatever their stat (Icy Veins'
-- Forever consumables guides, Dec 2026): while one's Buff is on you, the
-- others are Covered.
Overlap.GROUPS = {
  { label = "attack power", items = {
    12460, -- Juju Might
    12820, -- Winterfall Firewater
    246948, -- Distilled Firewater
  } },
  -- Only one Blasted Lands buff at a time on Forever.
  { label = "Blasted Lands buff", items = {
    8410, -- R.O.I.D.S.
    8411, -- Lung Juice Cocktail
    8412, -- Ground Scorpok Assay
    8423, -- Cerebral Cortex Compound
    8424, -- Gizzard Gum
  } },
}

local CLASS_NAMES = { PRIEST = "Priest", MAGE = "Mage" }

local byItem, byStat = {}, {}
for _, kind in ipairs(Overlap.KINDS) do
  byStat[kind.stat] = kind
  for _, id in ipairs(kind.snacks) do byItem[id] = kind end
end

local groupsOf = {}
for _, group in ipairs(Overlap.GROUPS) do
  for _, id in ipairs(group.items) do
    groupsOf[id] = groupsOf[id] or {}
    table.insert(groupsOf[id], group)
  end
end

-- Whether a Snack can be replaced by anything (a class Buff or another
-- Snack): its Kind, or { key, label } of its first stat, or its group.
function Overlap.KindOf(itemID)
  if byItem[itemID] then return byItem[itemID] end
  local own = Overlap.STATS[itemID]
  if own then
    for _, stat in ipairs(STAT_ORDER) do
      if own[stat] then return byStat[stat] or { key = stat:lower(), label = statLabel(stat) } end
    end
  end
  return groupsOf[itemID] and groupsOf[itemID][1]
end

-- The items whose use spells the caller looks up: the GROUPS' and those of
-- STATS with no spell in the client data.
function Overlap.GroupItems()
  local list = {}
  for id in pairs(groupsOf) do list[#list + 1] = id end
  for id, own in pairs(Overlap.STATS) do
    if not own.spell and not groupsOf[id] then list[#list + 1] = id end
  end
  table.sort(list)
  return list
end

-- Whether aura is one of kind's class Buffs. names = { [spellID] = the
-- client's name of that spell } (any rank's Aura has its name).
local function isBuff(kind, aura, names)
  for _, id in ipairs(kind.buffs) do
    if aura.spellId == id then return true end
    local name = names and names[id]
    if name and aura.name == name then return true end
  end
  return false
end

-- What replaces Snack itemID now (Overlap.Check), or nil:
--   { covered = true, by = "Power Word: Fortitude" }: such a Buff is on you
--   (several = by names more than one);
--   { partial = true, by, stats, keeps }: a two-stat elixir loses only some;
--   { ask = "Priest", buff = "Power Word: Fortitude", self = bool }: none is,
--   but a class that casts it is in the group (self: you are that class);
--   { stronger = true, beats = { { by, stat, from, to, unit } } }: a weaker
--   elixir of its stat is on you, which this one replaces.
-- auras = the player's Auras (last readable list, may be nil), names = as
-- above, classes = { [CLASS] = "player" | "group" } of you and your group.
-- itemSpells = { [itemID] = its use spell ID } for the GROUPS' items: the
-- Buff of another Snack of a group is on you when an Aura has its spell ID.
-- The Aura of another Snack of group on you (not itemID's own), or nil.
local function groupAura(group, itemID, auras, itemSpells)
  for _, other in ipairs(group and group.items or {}) do
    local spell = other ~= itemID and itemSpells and itemSpells[other]
    if spell then
      for _, a in ipairs(auras or {}) do
        if a.spellId == spell then return a end
      end
    end
  end
end

local function kindAura(kind, auras, names)
  for _, a in ipairs(auras or {}) do
    if isBuff(kind, a, names) then return a end
  end
end

-- A class in your group (or you) that casts kind's Buff, or nil.
local function askFor(kind, classes)
  local best
  for class, buff in pairs(kind.classes) do
    local who = classes and classes[class]
    if who and (not best or who == "player") then
      best = { ask = CLASS_NAMES[class] or class, buff = buff, self = who == "player" }
    end
  end
  return best
end

-- The Aura on you of another Snack of STATS that gives stat, with its
-- amount, the strongest first; nil if none. Its own Buff is not another's.
local function statAura(stat, itemID, auras, itemSpells)
  local best, bestAmount
  local own = Overlap.STATS[itemID]
  local ownSpell = own and (own.spell or (itemSpells and itemSpells[itemID]))
  for id, other in pairs(Overlap.STATS) do
    local amount = other[stat]
    local spell = amount and id ~= itemID and (other.spell or (itemSpells and itemSpells[id]))
    if spell and spell ~= ownSpell then
      for _, a in ipairs(auras or {}) do
        if a.spellId == spell and (not best or amount == true
          or (bestAmount ~= true and amount > bestAmount)) then
          best, bestAmount = a, amount
        end
      end
    end
  end
  return best, bestAmount
end

-- A Snack of STATS, stat by stat: the class Buff of the stat replaces it;
-- another Snack of the stat on you replaces it when at least as strong, else
-- this one is the stronger and replaces that.
local function checkStats(itemID, own, auras, names, classes, itemSpells)
  local by, stats, keeps, beats, byClass, count = {}, {}, {}, {}, true, 0
  local function name(list, n)
    if not list[n] then list[n] = true; list[#list + 1] = n end
  end
  for _, stat in ipairs(STAT_ORDER) do
    local mine = own[stat]
    if mine then
      count = count + 1
      local label = statLabel(stat, mine)
      local kind = byStat[stat]
      local a = kind and kindAura(kind, auras, names)
      local other, amount
      if not a then other, amount = statAura(stat, itemID, auras, itemSpells) end
      if a then
        name(by, a.name or kind.label)
        stats[#stats + 1] = label
      elseif other and (amount == true or mine == true or amount >= mine) then
        name(by, other.name or label)
        stats[#stats + 1] = label
        byClass = false
      else
        keeps[#keeps + 1] = label
        if other then
          beats[#beats + 1] = { by = other.name or label, stat = statLabel(stat), from = amount, to = mine,
            unit = stat == "crit" and "%" or "" }
        end
      end
    end
  end
  local several = #by > 1 or nil -- by names more than one Aura ("are on you")
  if #by > 0 and #keeps == 0 then
    return { covered = true, byClass = byClass, by = table.concat(by, " and "), several = several }
  end
  if #by > 0 then
    return { partial = true, by = table.concat(by, " and "), several = several, stats = table.concat(stats, " and "),
      keeps = table.concat(keeps, " and ") }
  end
  -- Nothing on you replaces it. A class that casts the Buff of its only stat
  -- in the group: ask (not for a two-stat elixir, whose other stat counts).
  if count == 1 then
    for _, stat in ipairs(STAT_ORDER) do
      local kind = own[stat] and byStat[stat]
      if kind then
        local ask = askFor(kind, classes)
        if ask then return ask end
      end
    end
  end
  if #beats > 0 then return { stronger = true, beats = beats } end
  return nil
end

function Overlap.Check(itemID, auras, names, classes, itemSpells)
  local own = Overlap.STATS[itemID]
  if own then return checkStats(itemID, own, auras, names, classes, itemSpells) end
  for _, group in ipairs(groupsOf[itemID] or {}) do
    local a = groupAura(group, itemID, auras, itemSpells)
    if a then return { covered = true, by = a.name or group.label } end
  end
  local kind = byItem[itemID]
  if not kind then return nil end
  local a = kindAura(kind, auras, names)
  if a then return { covered = true, byClass = true, by = a.name or kind.label } end
  return askFor(kind, classes)
end

-- Another food's Buff of the same name: Well Fed from one food replaces Well
-- Fed from another, so while another Snack's (or any other) "Well Fed" runs,
-- a food whose Learned Buff is "Well Fed" is Covered, not missing.
-- learned = the Snack's Learned Buff ({ spells = { [spellID] = name } }) or
-- nil; auras = the player's Auras. An Aura with one of the Learned spell IDs
-- is the Snack's own Buff (not this); one a minute long or shorter is eating.
function Overlap.SameName(learned, auras)
  if not learned or type(learned.spells) ~= "table" then return nil end
  local names = {}
  for _, name in pairs(learned.spells) do
    if type(name) == "string" then names[name] = true end
  end
  if next(names) == nil then return nil end
  local short = ns.Buffs and ns.Buffs.SHORT or 60
  for _, a in ipairs(auras or {}) do
    if a.name and names[a.name] and not (a.spellId and learned.spells[a.spellId])
      and (tonumber(a.duration) or 0) > short then
      local stat = ns.Known and ns.Known.Stat(a.spellId)
      local amount = type(a.points) == "table" and tonumber(a.points[1]) or nil
      return { covered = true, by = a.name, label = stat and stat.short, color = stat and stat.color,
        stat = stat and stat.name, amount = amount }
    end
  end
  return nil
end

-- The Check in one line for tooltips, or nil.
function Overlap.Text(check)
  if not check then return nil end
  if check.covered and check.stat then
    return string.format("%s (%s%s) is on you: this does not stack with it.", check.by, check.stat,
      check.amount and (" +" .. check.amount) or "")
  end
  local is, it = check.several and " are" or " is", check.several and "them" or "it"
  if check.covered then return check.by .. is .. " on you: this does not stack with " .. it .. "." end
  if check.partial then
    return check.by .. is .. " on you: this elixir's " .. check.stats .. " does not stack with " .. it
      .. (check.keeps and (" (its " .. check.keeps .. " still counts)") or "") .. "."
  end
  if check.stronger then
    local parts = {}
    for _, b in ipairs(check.beats) do
      parts[#parts + 1] = string.format("%s (%s +%s%s) is on you: this one is stronger (+%s%s) and replaces it.",
        b.by, b.stat, tostring(b.from), b.unit, tostring(b.to), b.unit)
    end
    return table.concat(parts, " ")
  end
  if check.self then return "You can cast " .. check.buff .. ": it replaces this." end
  return "A " .. check.ask .. " is in your group: ask for " .. check.buff .. "."
end
