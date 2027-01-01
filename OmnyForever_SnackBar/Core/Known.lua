-- SnackBar: the Known Buffs (pure): which Buff a Snack gives when that Buff
-- comes from another spell than the item casts (food casts "Food", the Buff is
-- "Well Fed"), shipped with SnackBar so a Snack is matched before the account
-- has learned it. What the account learns itself wins (Store:Learned); Forget
-- goes back to this list. On Forever every food of one stat gives one shared
-- "Well Fed" spell (Stamina 1248406, Agility 1248420, Intellect 1248421,
-- Strength 1248422, Attack Power 1249519, Spell Damage 1249520, Crit 1249523,
-- Spirit 1249926, Healing 1249927, ...). Item and spell IDs from Forever's
-- client data (build 1.60.1.71309), checked against Buffs learned in game
-- (Dec 2026).
local _, ns = ...

local Known = {}
ns.Known = Known

-- [itemID] = { spells = { [spellID] = "Buff name" }, duration = full seconds }
Known.BUFFS = {
  -- Low-level food, seen in game on Forever (Dec 2026, /snack debug)
  [2681] = { spells = { [1248422] = "Well Fed" } }, -- Roasted Boar Meat (+1 Strength)
  [2682] = { spells = { [1248421] = "Well Fed" } }, -- Cooked Crab Claw (+1 Intellect)
  [1082] = { spells = { [1248421] = "Well Fed" } }, -- Redridge Goulash (+3 Intellect)
  [5525] = { spells = { [1248406] = "Well Fed" } }, -- Boiled Clams (+1 Stamina)
  [5095] = { spells = { [1249520] = "Well Fed" } }, -- Rainbow Fin Albacore (+1 Spell Damage)
  -- Agility
  [12212] = { spells = { [1248420] = "Well Fed" } }, -- Jungle Stew (+15 Agility)
  [18045] = { spells = { [1248420] = "Well Fed" } }, -- Tender Wolf Steak (+15 Agility)
  [250069] = { spells = { [1248420] = "Well Fed" } }, -- Flank au Poivre (+20 Agility)
  [250072] = { spells = { [1248420] = "Well Fed" } }, -- Swiftstrike Steak (+20 Agility)
  -- Armor
  [286152] = { spells = { [1319310] = "Well Fed" } }, -- Plated Armorfish (+150 Armor)
  -- Attack Power
  [13927] = { spells = { [1249519] = "Well Fed" } }, -- Cooked Glossy Mightfish (+30 Attack Power)
  [13932] = { spells = { [1249519] = "Well Fed" } }, -- Poached Sunscale Salmon (+40 Attack Power)
  [13934] = { spells = { [1249519] = "Well Fed" } }, -- Mightfish Steak (+40 Attack Power)
  -- Crit
  [13928] = { spells = { [1249523] = "Well Fed" } }, -- Grilled Squid (+1% Crit)
  [13929] = { spells = { [1249523] = "Well Fed" } }, -- Hot Smoked Bass (+1% Crit)
  -- Fishing
  [8957] = { spells = { [1249521] = "Well Fed" } }, -- Spinefin Halibut (+18 Fishing Skill)
  [13930] = { spells = { [1249521] = "Well Fed" } }, -- Filet of Redgill (+18 Fishing Skill)
  -- Healing
  [249869] = { spells = { [1249927] = "Well Fed" } }, -- Sunny Tea (+33 Healing)
  [249870] = { spells = { [1249927] = "Well Fed" } }, -- Sage's Tea (+44 Healing)
  -- Intellect
  [12216] = { spells = { [1248421] = "Well Fed" } }, -- Spiced Chili Crab (+10 Intellect)
  [18254] = { spells = { [1248421] = "Well Fed" } }, -- Runn Tum Tuber Surprise (+15 Intellect)
  [250066] = { spells = { [1248421] = "Well Fed" } }, -- Soaring Pamplona (+20 Intellect)
  [250067] = { spells = { [1248421] = "Well Fed" } }, -- Bat Hachee (+20 Intellect)
  [250075] = { spells = { [1248421] = "Well Fed" } }, -- Prehistoric Pulled Raptor (+20 Intellect)
  [250076] = { spells = { [1248421] = "Well Fed" } }, -- Raptor Rouladen (+15 Intellect)
  -- Speed in Hyjal
  [267341] = { spells = { [1294007] = "Well Fed" } }, -- Sweetpaw Jam (+15% movement speed while in Hyjal)
  -- Spell Damage
  [6887] = { spells = { [1249520] = "Well Fed" } }, -- Spotted Yellowtail (+22 Spell Damage)
  [13931] = { spells = { [1249520] = "Well Fed" } }, -- Nightfin Soup (+22 Spell Damage)
  [13933] = { spells = { [1249520] = "Well Fed" } }, -- Lobster Stew (+28 Spell Damage)
  [13935] = { spells = { [1249520] = "Well Fed" } }, -- Baked Salmon (+28 Spell Damage)
  [21217] = { spells = { [1249520] = "Well Fed" } }, -- Sagefish Delight (+7 Spell Damage)
  -- Spirit
  [249875] = { spells = { [1249926] = "Well Fed" } }, -- Spicy Smoothie (+15 Spirit)
  [249876] = { spells = { [1249926] = "Well Fed" } }, -- Wicked Smoothie (+20 Spirit)
  -- Stamina
  [3663] = { spells = { [1248406] = "Well Fed" } }, -- Murloc Fin Soup (learned in game)
  [12215] = { spells = { [1248406] = "Well Fed" } }, -- Heavy Kodo Stew (+10 Stamina)
  [12218] = { spells = { [1248406] = "Well Fed" } }, -- Monster Omelet (+15 Stamina)
  [16766] = { spells = { [1248406] = "Well Fed" } }, -- Undermine Clam Chowder (+15 Stamina)
  [17222] = { spells = { [1248406] = "Well Fed" } }, -- Spider Sausage (+15 Stamina)
  [250068] = { spells = { [1248406] = "Well Fed" } }, -- Savory Turtle Stew (+20 Stamina)
  [250081] = { spells = { [1248406] = "Well Fed" } }, -- Clam Linguine (+20 Stamina)
  -- Strength
  [20452] = { spells = { [1248422] = "Well Fed" } }, -- Smoked Desert Dumplings (+20 Strength)
  [250065] = { spells = { [1248422] = "Well Fed" } }, -- Savory Stag Sliders (+15 Strength)
  [250070] = { spells = { [1248422] = "Well Fed" } }, -- Bear Bruscitti (+20 Strength)
  [250071] = { spells = { [1248422] = "Well Fed" } }, -- Steaming Stag Steak (+20 Strength)
}

-- The full time of the Buff of consumables whose own use spell is their Buff:
-- every potion, elixir, flask and scroll of Forever with a Buff longer than a
-- minute, and the other consumables SnackBar lists (Blasted Lands buffs, Zanza,
-- rum, Dragonbreath Chili ...). Lets a Snack be marked as a Missing Buff and
-- get an Estimate before the account has seen its Buff once (one fresh from
-- the mail). From Forever's client data (wow-data forever/data/consumables.csv,
-- build 1.60.1.71427, Dec 2026). The server may run a Buff longer than the
-- client data says (Elixir of the Mongoose: 1800 here, 3600 seen in game): the
-- time SnackBar sees itself replaces this one (Store:Learned).
Known.TIMES = {
  -- Potions
  [3384] = 180, -- Minor Magic Resistance Potion (Resistance, spell 2380)
  [4623] = 90, -- Lesser Stoneshield Potion (Stoneshield, spell 4941)
  [6048] = 120, -- Shadow Protection Potion (Shadow Protection, spell 7242)
  [6049] = 120, -- Fire Protection Potion (Fire Protection, spell 7233)
  [6050] = 120, -- Frost Protection Potion (Frost Protection, spell 7239)
  [6051] = 120, -- Holy Protection Potion (Holy Protection, spell 7245)
  [6052] = 120, -- Nature Protection Potion (Nature Protection, spell 7254)
  [9036] = 180, -- Magic Resistance Potion (Resistance, spell 11364)
  [13455] = 120, -- Greater Stoneshield Potion (Greater Stoneshield, spell 17540)
  [13456] = 120, -- Greater Frost Protection Potion (Frost Protection, spell 17544)
  [13457] = 120, -- Greater Fire Protection Potion (Fire Protection, spell 17543)
  [13458] = 120, -- Greater Nature Protection Potion (Nature Protection, spell 17546)
  [13459] = 120, -- Greater Shadow Protection Potion (Shadow Protection, spell 17548)
  [13460] = 120, -- Greater Holy Protection Potion (Holy Protection, spell 17545)
  [13461] = 120, -- Greater Arcane Protection Potion (Arcane Protection, spell 17549)
  [250954] = 300, -- Potion of Elemental Purging (Potion of Elemental Purging, spell 1252558)
  [250955] = 300, -- Potion of Beast Slaying (Potion of Beast Slaying, spell 1252559)
  [281234] = 600, -- Potion of Winterspring Shrouding (Winterspring Shroud, spell 1310655)
  -- Elixirs
  [2454] = 3600, -- Elixir of Minor Strength (Lesser Strength, spell 2367)
  [2457] = 3600, -- Elixir of Minor Agility (Lesser Agility, spell 2374)
  [2458] = 3600, -- Elixir of Minor Fortitude (Health, spell 2378)
  [3382] = 3600, -- Minor Troll's Blood Elixir (Minor Troll's Blood Elixir, spell 3219)
  [3383] = 1800, -- Elixir of Wisdom (Lesser Intellect, spell 3166)
  [3388] = 3600, -- Lesser Troll's Blood Elixir (Lesser Troll's Blood Elixir, spell 3222)
  [3389] = 3600, -- Elixir of Lesser Defense (Armor, spell 3220)
  [3390] = 3600, -- Elixir of Lesser Agility (Agility, spell 3160)
  [3391] = 3600, -- Elixir of Ogre Strength (Strength, spell 3164)
  [3825] = 3600, -- Elixir of Lesser Fortitude (Health II, spell 3593)
  [3826] = 3600, -- Troll's Blood Elixir (Troll's Blood Elixir, spell 3223)
  [3828] = 600, -- Draught of Detect Lesser Invisibility (Detect Lesser Invisibility, spell 6512)
  [5996] = 1800, -- Draught of Water Breathing (Water Breathing, spell 7178)
  [5997] = 3600, -- Elixir of Minor Defense (Elixir of Minor Defense, spell 673)
  [6373] = 1800, -- Elixir of Fire Power (Fire Power, spell 7844)
  [6662] = 120, -- Elixir of Giant Growth (Enlarge, spell 8212)
  [8827] = 1800, -- Draught of Water Walking (Water Walking, spell 11319)
  [8949] = 3600, -- Elixir of Agility (Agility, spell 11328)
  [8951] = 3600, -- Elixir of Defense (Armor, spell 11349)
  [9088] = 1800, -- Gift of Arthas (Gift of Arthas, spell 11371)
  [9154] = 3600, -- Draught of Detect Undead (Detect Undead, spell 11389)
  [9155] = 1800, -- Arcane Elixir (Arcane Elixir, spell 11390)
  [9179] = 3600, -- Elixir of Greater Intellect (Greater Intellect, spell 11396)
  [9187] = 3600, -- Elixir of Greater Agility (Greater Agility, spell 11334)
  [9197] = 120, -- Draught of Dream Vision (Dream Vision, spell 11403)
  [9206] = 3600, -- Elixir of Greater Strength (Greater Strength, spell 11405)
  [9224] = 300, -- Potion of Demon Slaying (Potion of Demon Slaying, spell 11406)
  [9233] = 3600, -- Draught of Detect Demon (Detect Demon, spell 11407)
  [9264] = 1800, -- Elixir of Shadow Power (Shadow Power, spell 11474)
  [10592] = 600, -- Catseye Draught (Stealth Detection, spell 12608)
  [12820] = 1200, -- Winterfall Firewater (Winterfall Firewater, spell 17038)
  [13445] = 3600, -- Elixir of Greater Defense (Greater Armor, spell 11348)
  [13447] = 3600, -- Elixir of the Sages (Elixir of the Sages, spell 17535)
  [13452] = 1800, -- Elixir of the Mongoose (Elixir of the Mongoose, spell 17538)
  [13453] = 3600, -- Elixir of Brute Force (Elixir of Brute Force, spell 17537)
  [13454] = 3600, -- Greater Arcane Elixir (Greater Arcane Elixir, spell 17539)
  [17708] = 1800, -- Elixir of Frost Power (Frost Power, spell 21920)
  [18294] = 3600, -- Draught of Greater Water Breathing (Greater Water Breathing, spell 22807)
  [20004] = 3600, -- Major Troll's Blood Elixir (Major Troll's Blood Elixir, spell 24361)
  [20007] = 3600, -- Mageblood Elixir (Mana Regeneration, spell 24363)
  [21546] = 1800, -- Elixir of Holy Power (Holy Power, spell 1310077)
  [217398] = 1800, -- Lesser Arcane Elixir (Lesser Arcane Elixir, spell 439959)
  [246948] = 1200, -- Distilled Firewater (Winterfall Firewater, spell 17038)
  [247754] = 1800, -- Minor Arcane Elixir (Minor Arcane Elixir, spell 1245244)
  [247755] = 1800, -- Elixir of Minor Force (Elixir of Minor Force, spell 1245249)
  [250327] = 90, -- Potion of Predatory Senses (Potion of Predatory Senses, spell 1250889)
  [250328] = 1800, -- Elixir of Cunning (Elixir of Cunning, spell 1250918)
  [250329] = 1800, -- Elixir of the Phalanx (Elixir of the Phalanx, spell 1250920)
  [250330] = 1800, -- Minor Cleric's Elixir (Minor Cleric's Elixir, spell 1250922)
  [250331] = 1800, -- Lesser Cleric's Elixir (Lesser Cleric's Elixir, spell 1250924)
  [250332] = 1800, -- Cleric's Elixir (Cleric's Elixir, spell 1250925)
  [250333] = 1800, -- Greater Cleric's Elixir (Greater Cleric's Elixir, spell 1250926)
  [250334] = 1800, -- Elixir of Fortitude (Elixir of Fortitude, spell 1250928)
  [250335] = 1800, -- Elixir of Greater Fortitude (Elixir of Greater Fortitude, spell 1250931)
  [250336] = 1800, -- Elixir of Wicked Regeneration (Elixir of Wicked Regeneration, spell 1250932)
  [250337] = 1800, -- Elixir of the Owl (Elixir of the Owl, spell 1250940)
  [250338] = 1800, -- Elixir of Sages (Elixir of Sages, spell 1250941)
  [250339] = 1800, -- Minor Mageblood Elixir (Minor Mageblood Elixir, spell 1250942)
  [250340] = 1800, -- Lesser Mageblood Elixir (Lesser Mageblood Elixir, spell 1250944)
  [250341] = 1800, -- Greater Mageblood Elixir (Greater Mageblood Elixir, spell 1250948)
  [250342] = 1800, -- Lesser Arcane Elixir (Lesser Arcane Elixir, spell 1250971)
  [250343] = 1800, -- Elixir of Nature Power (Elixir of Nature Power, spell 1250972)
  [250344] = 1800, -- Elixir of Minor Spirit (Elixir of Minor Spirit, spell 1250974)
  [250345] = 1800, -- Elixir of Lesser Spirit (Elixir of Lesser Spirit, spell 1250976)
  [250346] = 1800, -- Elixir of Spirit (Elixir of Spirit, spell 1250978)
  [250347] = 1800, -- Elixir of Greater Spirit (Elixir of Greater Spirit, spell 1250979)
  [250348] = 1800, -- Elixir of the Whale (Elixir of the Whale, spell 1250981)
  [250349] = 1800, -- Elixir of Strength (Elixir of Strength, spell 1250984)
  [250350] = 1800, -- Elixir of Ferocity (Elixir of Ferocity, spell 1250985)
  [250351] = 1800, -- Elixir of the Grizzly (Elixir of the Grizzly, spell 1250986)
  [250353] = 1800, -- Elixir of Lesser Intellect (Elixir of Lesser Intellect, spell 1250988)
  [250354] = 1800, -- Elixir of Intellect (Elixir of Intellect, spell 1250989)
  [289082] = 3600, -- Elixir of Endless Intellect (Elixir of Endless Intellect, spell 1327736)
  [289083] = 3600, -- Elixir of Endless Power (Elixir of Endless Power, spell 1327737)
  [289084] = 3600, -- Elixir of Endless Healing (Elixir of Endless Healing, spell 1327738)
  [289086] = 3600, -- Elixir of Endless Rapidity (Elixir of Endless Rapidity, spell 1327751)
  [289087] = 3600, -- Elixir of Endless Opportunity (Elixir of Endless Opportunity, spell 1327753)
  [289321] = 3600, -- Elixir of Endless Mana (Elixir of Endless Mana, spell 1328032)
  [289329] = 600, -- Elixir of Endless Growth (Elixir of Endless Growth, spell 1328118)
  [289334] = 3600, -- Elixir of Endless Experience (Elixir of Endless Experience, spell 1328127)
  -- Flasks
  [13510] = 7200, -- Flask of the Titans (Flask of the Titans, spell 17626)
  [13511] = 7200, -- Flask of Distilled Wisdom (Distilled Wisdom, spell 17627)
  [13512] = 7200, -- Flask of Supreme Power (Supreme Power, spell 17628)
  [13513] = 7200, -- Flask of Chromatic Resistance (Chromatic Resistance, spell 17629)
  [274273] = 7200, -- Flask of Natural Accuracy (Flask of Natural Accuracy, spell 1293740)
  [274274] = 7200, -- Flask of Natural Aggression (Flask of Natural Aggression, spell 1293741)
  [274275] = 7200, -- Flask of Natural Precision (Flask of Natural Precision, spell 1293742)
  [274276] = 7200, -- Flask of Natural Swiftness (Flask of Natural Accuracy, spell 1293743)
  -- Scrolls
  [954] = 1800, -- Scroll of Strength (Strength, spell 8118)
  [955] = 1800, -- Scroll of Intellect (Intellect, spell 8096)
  [1180] = 1800, -- Scroll of Stamina (Stamina, spell 8099)
  [1181] = 1800, -- Scroll of Spirit (Spirit, spell 8112)
  [1477] = 1800, -- Scroll of Agility II (Agility, spell 8116)
  [1478] = 1800, -- Scroll of Protection II (Armor, spell 8094)
  [1711] = 1800, -- Scroll of Stamina II (Stamina, spell 8100)
  [1712] = 1800, -- Scroll of Spirit II (Spirit, spell 8113)
  [2289] = 1800, -- Scroll of Strength II (Strength, spell 8119)
  [2290] = 1800, -- Scroll of Intellect II (Intellect, spell 8097)
  [3012] = 1800, -- Scroll of Agility (Agility, spell 8115)
  [3013] = 1800, -- Scroll of Protection (Armor, spell 8091)
  [4419] = 1800, -- Scroll of Intellect III (Intellect, spell 8098)
  [4421] = 1800, -- Scroll of Protection III (Armor, spell 8095)
  [4422] = 1800, -- Scroll of Stamina III (Stamina, spell 8101)
  [4424] = 1800, -- Scroll of Spirit III (Spirit, spell 8114)
  [4425] = 1800, -- Scroll of Agility III (Agility, spell 8117)
  [4426] = 1800, -- Scroll of Strength III (Strength, spell 8120)
  [10305] = 1800, -- Scroll of Protection IV (Armor, spell 12175)
  [10306] = 1800, -- Scroll of Spirit IV (Spirit, spell 12177)
  [10307] = 1800, -- Scroll of Stamina IV (Stamina, spell 12178)
  [10308] = 1800, -- Scroll of Intellect IV (Intellect, spell 12176)
  [10309] = 1800, -- Scroll of Agility IV (Agility, spell 12174)
  [10310] = 1800, -- Scroll of Strength IV (Strength, spell 12179)
  [215257] = 3600, -- Scroll of Comprehension (Comprehension, spell 435563)
  [275069] = 3600, -- Scroll of Rat Familiar (Rat Familiar, spell 1296202)
  [277483] = 3600, -- Scroll of Frog Familiar (Frog Familiar, spell 1302285)
  [277493] = 3600, -- Scroll of Cat Familiar (Cat Familiar, spell 1302303)
  [289088] = 3600, -- Scroll of Endless Fortitude (Scroll of Endless Fortitude, spell 1327754)
  -- Other consumables SnackBar lists
  [5206] = 600, -- Bogling Root (Fury of the Bogling, spell 5665; subclass 8)
  [5342] = 300, -- Raptor Punch (Raptor Punch, spell 6114; subclass 5)
  [6657] = 3600, -- Savory Deviate Delight (Savory Deviate Delight, spell 8213; subclass 5)
  [8410] = 3600, -- R.O.I.D.S. (Rage of Ages, spell 10667; subclass 8)
  [8411] = 3600, -- Lung Juice Cocktail (Spirit of Boar, spell 10668; subclass 8)
  [8412] = 3600, -- Ground Scorpok Assay (Strike of the Scorpok, spell 10669; subclass 8)
  [8423] = 3600, -- Cerebral Cortex Compound (Infallible Mind, spell 10692; subclass 8)
  [8424] = 3600, -- Gizzard Gum (Spiritual Domination, spell 10693; subclass 8)
  [12217] = 600, -- Dragonbreath Chili (Dragonbreath Chili, spell 15852; subclass 5)
  -- Listed Snacks outside ClassID 0, so not in consumables.csv (wow-data tools/db2.py item,
  -- build 1.60.1.71542): the Jujus are quest items, Frozen Rune a trade good. Juju Flurry
  -- (20 s) is under a minute.
  [12451] = 1800, -- Juju Power (Juju Power, spell 16323; class 12)
  [12460] = 600, -- Juju Might (Juju Might, spell 16329; class 12)
  [12455] = 600, -- Juju Ember (Juju Ember, spell 16326; class 12)
  [12457] = 600, -- Juju Chill (Juju Chill, spell 16325; class 12)
  [22682] = 3600, -- Frozen Rune (Fire Protection, spell 29432; class 7)
  [17048] = 900, -- Rumsey Rum (Rumsey Rum, spell 20875; subclass 8)
  [18269] = 900, -- Gordok Green Grog (Gordok Green Grog, spell 22789; subclass 8)
  [18284] = 900, -- Kreeg's Stout Beatdown (Kreeg's Stout Beatdown, spell 22790; subclass 8)
  [20079] = 7200, -- Spirit of Zanza (Spirit of Zanza, spell 24382; subclass 8)
  [20080] = 7200, -- Sheen of Zanza (Sheen of Zanza, spell 24417; subclass 8)
  [20081] = 7200, -- Swiftness of Zanza (Swiftness of Zanza, spell 24383; subclass 8)
  [21114] = 900, -- Rumsey Rum Dark (Rumsey Rum Dark, spell 25722; subclass 5)
  [21151] = 900, -- Rumsey Rum Black Label (Rumsey Rum Black Label, spell 25804; subclass 5)
  [22236] = 3600, -- Buttermilk Delight (Buttermilk Delight, spell 27720; subclass 8)
  [22237] = 3600, -- Dark Desire (Dark Desire, spell 27723; subclass 8)
  [22238] = 3600, -- Very Berry Cream (Very Berry Cream, spell 27721; subclass 8)
  [22239] = 3600, -- Sweet Surprise (Sweet Surprise, spell 27722; subclass 8)
  [23196] = 3600, -- Greater Mark of the Dawn (Greater Mark of the Dawn, spell 30090; subclass 8)
  [23211] = 3600, -- Toasted Smorc (Toasted Smorc, spell 29334; subclass 8)
  [23326] = 3600, -- Midsummer Sausage (Midsummer Sausage, spell 29333; subclass 8)
  [23327] = 3600, -- Fire-toasted Bun (Fire-toasted Bun, spell 29332; subclass 8)
  [23435] = 3600, -- Elderberry Pie (Elderberry Pie, spell 29335; subclass 8)
}

-- Forever's Well Fed spells, one per stat: a short label for the Bar, its
-- colour and the stat's name for tooltips.
Known.STATS = {
  [1248406] = { short = "Sta", name = "Stamina", color = { 0.95, 0.95, 0.95 } }, -- white
  [1248420] = { short = "Agi", name = "Agility", color = { 0.40, 0.85, 0.30 } }, -- green
  [1248421] = { short = "Int", name = "Intellect", color = { 0.40, 0.65, 1.00 } }, -- blue
  [1248422] = { short = "Str", name = "Strength", color = { 0.95, 0.30, 0.25 } }, -- red
  [1249519] = { short = "AP", name = "Attack Power", color = { 1.00, 0.60, 0.20 } }, -- orange
  [1249520] = { short = "SpD", name = "Spell Damage", color = { 1.00, 0.50, 0.80 } }, -- pink
  [1249521] = { short = "Fish", name = "Fishing", color = { 0.75, 0.65, 0.45 } }, -- tan
  [1249523] = { short = "Crit", name = "Crit", color = { 1.00, 0.90, 0.30 } }, -- yellow
  [1249926] = { short = "Spi", name = "Spirit", color = { 0.75, 0.60, 1.00 } }, -- lilac
  [1249927] = { short = "Heal", name = "Healing", color = { 0.55, 1.00, 0.75 } }, -- mint
  [1319310] = { short = "Arm", name = "Armor", color = { 0.65, 0.65, 0.65 } }, -- grey
  [1294007] = { short = "Run", name = "Speed in Hyjal", color = { 0.75, 0.65, 0.45 } }, -- tan
}

-- Forever's Well Fed spell of Stamina: its name in the client's language is
-- the name every Well Fed has (the Tracker learns a food's Buff only by it).
Known.WELL_FED = 1248406

-- The potions that give health or mana back at once, the healthstones and the
-- Demonic and Dark Rune: "health", "mana" or "both" (a Rejuvenation Potion).
-- The Bar shows the game's cooldown numbers on these (UI/Bar.lua). From
-- Forever's client data (wow-data forever/data/consumables.csv, build
-- 1.60.1.71542: the items whose spell is Healing Potion, Healing Draught,
-- Restore Mana or Rejuvenation Potion, and Forever's own Discolored and
-- Restored ones; the healthstones and runes from ItemEffect, build
-- 1.60.1.71619); test items left out. The potions share one cooldown, the
-- healthstones and runes another (spell category 1153). Nothing else on
-- purpose (the user's choice, 2026-12-28): no mana gems, teas, Whipper Root
-- Tuber, nor the Frozen Rune, which gives nothing back.
Known.RESTORES = {}
for kind, ids in pairs({
  health = {
    118, 858, 929, 1710, 3928, 13446, -- Minor to Major Healing Potion
    17348, 17349, -- Major, Superior Healing Draught
    18839, -- Combat Healing Potion
    223913, 223914, -- Major, Greater Healing Potion (Forever)
    4596, 247239, 247240, 247241, 247242, 241650, -- Minor to Major Discolored Healing Potion (Forever)
    268881, 268882, 268883, -- Perishable Minor, Lesser, Healing Potion (Forever)
    282011, -- Restored Healing Potion (Forever)
    287966, 287967, 287977, 288896, -- Minor, Lesser, Greater, Superior Healing Potion (Forever)
    5512, 5511, 5509, 5510, 9421, -- Minor to Major Healthstone
    19004, 19005, 19006, 19007, 19008, 19009, 19010, 19011, 19012, 19013, -- the same, two more of each rank
  },
  mana = {
    2455, 3385, 3827, 6149, 13443, 13444, -- Minor to Major Mana Potion
    17351, 17352, -- Major, Superior Mana Draught
    18841, -- Combat Mana Potion
    282013, -- Restored Mana Potion (Forever)
    287968, 287969, 288897, -- Minor, Lesser, Superior Mana Potion (Forever)
    12662, 20520, -- Demonic Rune, Dark Rune
  },
  both = { 2456, 18253 }, -- Minor, Major Rejuvenation Potion
}) do
  for _, id in ipairs(ids) do Known.RESTORES[id] = kind end
end

-- What the potion, healthstone or rune gives back ("health", "mana", "both"), or nil for any other item.
function Known.Restores(id) return id and Known.RESTORES[id] or nil end

-- The stat of a Well Fed spell ({ short, name }), or nil.
function Known.Stat(spellID) return spellID and Known.STATS[spellID] or nil end

-- The full time of the item's Buff from the shipped list (longer than a
-- minute), or nil.
function Known.Time(id)
  local t = Known.TIMES[id]
  return (type(t) == "number" and t > 60) and t or nil
end

-- A copy of the item's Known Buff ({ spells, duration, known = true }): its
-- Known Buff spells and their time, or only the time of its own Buff
-- (Known.Time, spells empty); nil when SnackBar ships neither.
function Known.Of(id)
  local k = Known.BUFFS[id]
  local spells = {}
  if type(k) == "table" and type(k.spells) == "table" then
    for spellID, name in pairs(k.spells) do spells[spellID] = name end
  end
  local duration = type(k) == "table" and type(k.duration) == "number" and k.duration > 0 and k.duration or nil
  if next(spells) == nil then duration = Known.Time(id) end
  if next(spells) == nil and not duration then return nil end
  return { spells = spells, duration = duration, known = true }
end
