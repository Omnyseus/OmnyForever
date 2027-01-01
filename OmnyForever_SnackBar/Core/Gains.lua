-- SnackBar: what a Setup is worth (pure): the Gains, the stats the Buffs of
-- its Snacks give together, and the Wipe Cost, what it costs to buff up again
-- after a death. Data from Forever's client tables (wow-data
-- tools/snackbar_gains.py): the amounts of each Buff longer than a minute
-- (SpellEffect), of each oil and stone (SpellItemEnchantment), and whether
-- the Buff stays through death (SpellMisc, the "persists through death"
-- attribute). By that attribute every Well Fed of Forever would stay, too, but
-- in the game it is lost (Gains.Keeps).
local _, ns = ...

local Gains = {}
ns.Gains = Gains

-- [itemID] = { [stat] = amount, keeps = true when its Buff stays through
-- death, one = a slot only one Snack fills at a time ("flask", "food" for
-- Well Fed, "alcohol") }. Crit and hit in %. A stat the client data gives as
-- 0 (the Natural flasks' hit and crit) is left out: the server sets it.
Gains.BUFFS = {
  -- generated: wow-data tools/snackbar_gains.py, build 1.60.1.71542, 305 items
  [724] = { Str = 3, keeps = true, one = "food" }, -- Goretusk Liver Pie
  [733] = { keeps = true }, -- Westfall Stew
  [787] = { ap = 6, keeps = true, one = "food" }, -- Slitherskin Mackerel
  [954] = { Str = 5 }, -- Scroll of Strength
  [955] = { Int = 4 }, -- Scroll of Intellect
  [1017] = { Agi = 5, keeps = true, one = "food" }, -- Seasoned Wolf Kabob
  [1082] = { Int = 3, keeps = true, one = "food" }, -- Redridge Goulash
  [1177] = { armor = 50 }, -- Oil of Olaf
  [1180] = { Sta = 4 }, -- Scroll of Stamina
  [1181] = { Spi = 3 }, -- Scroll of Spirit
  [1262] = { Sta = 3 }, -- Keg of Thunderbrew
  [1477] = { Agi = 9 }, -- Scroll of Agility II
  [1478] = { armor = 120 }, -- Scroll of Protection II
  [1711] = { Sta = 8 }, -- Scroll of Stamina II
  [1712] = { Spi = 7 }, -- Scroll of Spirit II
  [2289] = { Str = 9 }, -- Scroll of Strength II
  [2290] = { Int = 8 }, -- Scroll of Intellect II
  [2454] = { Str = 4 }, -- Elixir of Minor Strength
  [2457] = { Agi = 4 }, -- Elixir of Minor Agility
  [2458] = { hp = 27 }, -- Elixir of Minor Fortitude
  [2680] = { Agi = 1, keeps = true, one = "food" }, -- Spiced Wolf Meat
  [2681] = { Str = 1, keeps = true, one = "food" }, -- Roasted Boar Meat
  [2682] = { Int = 1, keeps = true, one = "food" }, -- Cooked Crab Claw
  [2683] = { Int = 3, keeps = true, one = "food" }, -- Crab Cake
  [2684] = { Agi = 3, keeps = true, one = "food" }, -- Coyote Steak
  [2685] = { Str = 5, keeps = true, one = "food" }, -- Succulent Pork Ribs
  [2687] = { Str = 3, keeps = true, one = "food" }, -- Dry Pork Ribs
  [2862] = { wdmg = 2 }, -- Rough Sharpening Stone
  [2863] = { wdmg = 3 }, -- Coarse Sharpening Stone
  [2871] = { wdmg = 4 }, -- Heavy Sharpening Stone
  [2888] = { Str = 1, keeps = true, one = "food" }, -- Beer Basted Boar Ribs
  [3012] = { Agi = 5 }, -- Scroll of Agility
  [3013] = { armor = 60 }, -- Scroll of Protection
  [3220] = { Str = 3, keeps = true, one = "food" }, -- Blood Sausage
  [3239] = { wdmg = 2 }, -- Rough Weightstone
  [3240] = { wdmg = 3 }, -- Coarse Weightstone
  [3241] = { wdmg = 4 }, -- Heavy Weightstone
  [3382] = { hp5 = 2 }, -- Minor Troll's Blood Elixir
  [3383] = { Int = 3 }, -- Elixir of Wisdom
  [3384] = { res = 25 }, -- Minor Magic Resistance Potion
  [3388] = { hp5 = 6 }, -- Lesser Troll's Blood Elixir
  [3389] = { armor = 150 }, -- Elixir of Lesser Defense
  [3390] = { Agi = 8 }, -- Elixir of Lesser Agility
  [3391] = { Str = 8 }, -- Elixir of Ogre Strength
  [3662] = { Agi = 3, keeps = true, one = "food" }, -- Crocolisk Steak
  [3663] = { Sta = 3, keeps = true, one = "food" }, -- Murloc Fin Soup
  [3664] = { Agi = 5, keeps = true, one = "food" }, -- Crocolisk Gumbo
  [3665] = { Sta = 5, keeps = true, one = "food" }, -- Curiously Tasty Omelet
  [3666] = { Sta = 5, keeps = true, one = "food" }, -- Gooey Spider Cake
  [3726] = { Str = 3, keeps = true, one = "food" }, -- Big Bear Steak
  [3727] = { Agi = 5, keeps = true, one = "food" }, -- Hot Lion Chops
  [3728] = { Agi = 10, keeps = true, one = "food" }, -- Tasty Lion Steak
  [3729] = { Sta = 5, keeps = true, one = "food" }, -- Soothing Turtle Bisque
  [3825] = { hp = 120 }, -- Elixir of Lesser Fortitude
  [3826] = { hp5 = 12 }, -- Troll's Blood Elixir
  [4419] = { Int = 12 }, -- Scroll of Intellect III
  [4421] = { armor = 180 }, -- Scroll of Protection III
  [4422] = { Sta = 12 }, -- Scroll of Stamina III
  [4424] = { Spi = 11 }, -- Scroll of Spirit III
  [4425] = { Agi = 13 }, -- Scroll of Agility III
  [4426] = { Str = 13 }, -- Scroll of Strength III
  [4457] = { Int = 10, keeps = true, one = "food" }, -- Barbecued Buzzard Wing
  [4546] = { Agi = 12 }, -- Call of the Raptor
  [4592] = { ap = 10, keeps = true, one = "food" }, -- Longjaw Mud Snapper
  [4593] = { keeps = true }, -- Bristle Whisker Catfish
  [4594] = { keeps = true }, -- Rockscale Cod
  [4623] = { armor = 1000 }, -- Lesser Stoneshield Potion
  [4952] = { Str = 4 }, -- Stormstout
  [4953] = { hp = 30 }, -- Trogg Brew
  [5095] = { sp = 1, keeps = true, one = "food" }, -- Rainbow Fin Albacore
  [5265] = { Spi = 1, one = "alcohol" }, -- Watered-down Beer
  [5342] = { Int = 4, one = "alcohol" }, -- Raptor Punch
  [5472] = { Sta = 1, keeps = true, one = "food" }, -- Kaldorei Spider Kabob
  [5474] = { Sta = 1, keeps = true, one = "food" }, -- Roasted Kodo Meat
  [5476] = { keeps = true }, -- Fillet of Frenzy
  [5477] = { Int = 1, keeps = true, one = "food" }, -- Strider Stew
  [5479] = { Sta = 3, keeps = true, one = "food" }, -- Crispy Lizard Tail
  [5480] = { Str = 5, keeps = true, one = "food" }, -- Lean Venison
  [5525] = { Sta = 1, keeps = true, one = "food" }, -- Boiled Clams
  [5526] = { Sta = 3, keeps = true, one = "food" }, -- Clam Chowder
  [5527] = { Sta = 5, keeps = true, one = "food" }, -- Goblin Deviled Clams
  [5997] = { armor = 50 }, -- Elixir of Minor Defense
  [6038] = { Sta = 10, keeps = true, one = "food" }, -- Giant Clam Scorcho
  [6290] = { ap = 2, keeps = true, one = "food" }, -- Brilliant Smallfish
  [6316] = { keeps = true }, -- Loch Frenzy Delight
  [6373] = { fire = 10 }, -- Elixir of Fire Power
  [6662] = { Str = 8 }, -- Elixir of Giant Growth
  [6887] = { sp = 22, keeps = true, one = "food" }, -- Spotted Yellowtail
  [6888] = { Sta = 1, keeps = true, one = "food" }, -- Herb Baked Egg
  [6890] = { Str = 1, keeps = true, one = "food" }, -- Smoked Bear Meat
  [7806] = { Sta = 2, Spi = 2, keeps = true, one = "food" }, -- Lollipop
  [7807] = { Sta = 2, Spi = 2, keeps = true, one = "food" }, -- Candy Bar
  [7808] = { Sta = 2, Spi = 2, keeps = true, one = "food" }, -- Chocolate Square
  [7964] = { wdmg = 6 }, -- Solid Sharpening Stone
  [7965] = { wdmg = 6 }, -- Solid Weightstone
  [8364] = { ap = 20, keeps = true, one = "food" }, -- Mithril Head Trout
  [8410] = { Str = 25 }, -- R.O.I.D.S.
  [8411] = { Sta = 25 }, -- Lung Juice Cocktail
  [8412] = { Agi = 25 }, -- Ground Scorpok Assay
  [8423] = { Int = 25 }, -- Cerebral Cortex Compound
  [8424] = { Spi = 25 }, -- Gizzard Gum
  [8949] = { Agi = 15 }, -- Elixir of Agility
  [8951] = { armor = 250 }, -- Elixir of Defense
  [8957] = { keeps = true }, -- Spinefin Halibut
  [9036] = { res = 50 }, -- Magic Resistance Potion
  [9088] = { shadowres = 10 }, -- Gift of Arthas
  [9155] = { sp = 20 }, -- Arcane Elixir
  [9179] = { Int = 25 }, -- Elixir of Greater Intellect
  [9187] = { Agi = 25 }, -- Elixir of Greater Agility
  [9206] = { Str = 25 }, -- Elixir of Greater Strength
  [9264] = { shadow = 40 }, -- Elixir of Shadow Power
  [10305] = { armor = 240 }, -- Scroll of Protection IV
  [10306] = { Spi = 15 }, -- Scroll of Spirit IV
  [10307] = { Sta = 16 }, -- Scroll of Stamina IV
  [10308] = { Int = 16 }, -- Scroll of Intellect IV
  [10309] = { Agi = 17 }, -- Scroll of Agility IV
  [10310] = { Str = 17 }, -- Scroll of Strength IV
  [10841] = { keeps = true }, -- Goldthorn Tea
  [11584] = { Sta = 2, Spi = 2, keeps = true, one = "food" }, -- Cactus Apple Surprise
  [11950] = { Sta = 10 }, -- Windblossom Berries
  [12209] = { Agi = 5, keeps = true, one = "food" }, -- Lean Wolf Steak
  [12210] = { Int = 5, keeps = true, one = "food" }, -- Roast Raptor
  [12212] = { Agi = 15, keeps = true, one = "food" }, -- Jungle Stew
  [12213] = { Sta = 3, keeps = true, one = "food" }, -- Carrion Surprise
  [12214] = { Sta = 5, keeps = true, one = "food" }, -- Mystery Stew
  [12215] = { Sta = 10, keeps = true, one = "food" }, -- Heavy Kodo Stew
  [12216] = { Int = 10, keeps = true, one = "food" }, -- Spiced Chili Crab
  [12224] = { Int = 1, keeps = true, one = "food" }, -- Crispy Bat Wing
  [12404] = { wdmg = 8 }, -- Dense Sharpening Stone
  [12451] = { Str = 30 }, -- Juju Power
  [12455] = { fireres = 15 }, -- Juju Ember
  [12457] = { frostres = 15 }, -- Juju Chill
  [12460] = { ap = 40 }, -- Juju Might
  [12643] = { wdmg = 8 }, -- Dense Weightstone
  [12820] = { ap = 35 }, -- Winterfall Firewater
  [13445] = { armor = 450 }, -- Elixir of Greater Defense
  [13447] = { Int = 18, Spi = 18 }, -- Elixir of the Sages
  [13452] = { Agi = 25, crit = 2 }, -- Elixir of the Mongoose
  [13453] = { Str = 18, Sta = 18 }, -- Elixir of Brute Force
  [13454] = { sp = 35 }, -- Greater Arcane Elixir
  [13455] = { armor = 2000 }, -- Greater Stoneshield Potion
  [13510] = { hp = 1200, keeps = true, one = "flask" }, -- Flask of the Titans
  [13511] = { mana = 2000, keeps = true, one = "flask" }, -- Flask of Distilled Wisdom
  [13512] = { sp = 150, keeps = true, one = "flask" }, -- Flask of Supreme Power
  [13513] = { res = 25, keeps = true, one = "flask" }, -- Flask of Chromatic Resistance
  [13810] = { Str = 10, one = "food" }, -- Blessed Sunfruit
  [13813] = { Spi = 10 }, -- Blessed Sunfruit Juice
  [13851] = { Agi = 10, keeps = true, one = "food" }, -- Hot Wolf Ribs
  [13927] = { ap = 30, keeps = true, one = "food" }, -- Cooked Glossy Mightfish
  [13928] = { crit = 1, keeps = true, one = "food" }, -- Grilled Squid
  [13929] = { crit = 1, keeps = true, one = "food" }, -- Hot Smoked Bass
  [13930] = { keeps = true }, -- Filet of Redgill
  [13931] = { sp = 22, keeps = true, one = "food" }, -- Nightfin Soup
  [13932] = { ap = 40, keeps = true, one = "food" }, -- Poached Sunscale Salmon
  [13933] = { sp = 28, keeps = true, one = "food" }, -- Lobster Stew
  [13934] = { ap = 40, keeps = true, one = "food" }, -- Mightfish Steak
  [13935] = { sp = 28, keeps = true, one = "food" }, -- Baked Salmon
  [16766] = { Sta = 15, keeps = true, one = "food" }, -- Undermine Clam Chowder
  [16971] = { Sta = 12, Spi = 12, keeps = true, one = "food" }, -- Clamlette Surprise
  [17048] = { Sta = 10 }, -- Rumsey Rum
  [17197] = { Sta = 2, Spi = 2, keeps = true, one = "food" }, -- Gingerbread Cookie
  [17198] = { Sta = 2, Spi = 2, keeps = true, one = "food" }, -- Egg Nog
  [17222] = { Sta = 15, keeps = true, one = "food" }, -- Spider Sausage
  [17708] = { frost = 15 }, -- Elixir of Frost Power
  [18045] = { Agi = 15, keeps = true, one = "food" }, -- Tender Wolf Steak
  [18254] = { Int = 15, keeps = true, one = "food" }, -- Runn Tum Tuber Surprise
  [18269] = { Sta = 10 }, -- Gordok Green Grog
  [18284] = { Spi = 25 }, -- Kreeg's Stout Beatdown
  [19318] = { Spi = 10 }, -- Bottled Alterac Spring Water
  [20004] = { hp5 = 20 }, -- Major Troll's Blood Elixir
  [20007] = { mp5 = 12 }, -- Mageblood Elixir
  [20074] = { Agi = 10, keeps = true, one = "food" }, -- Heavy Crocolisk Stew
  [20079] = { Sta = 50, Spi = 50 }, -- Spirit of Zanza
  [20452] = { Str = 20, keeps = true, one = "food" }, -- Smoked Desert Dumplings
  [20709] = { Sta = 5, one = "alcohol" }, -- Rumsey Rum Light
  [20744] = { sp = 8, heal = 8 }, -- Minor Wizard Oil
  [20745] = { heal = 10, mp5 = 5 }, -- Minor Mana Oil
  [20746] = { sp = 16, heal = 16 }, -- Lesser Wizard Oil
  [20747] = { heal = 20, mp5 = 10 }, -- Lesser Mana Oil
  [20748] = { heal = 30, mp5 = 15 }, -- Brilliant Mana Oil
  [20749] = { sp = 36, heal = 36, spcrit = 1 }, -- Brilliant Wizard Oil
  [20750] = { sp = 24, heal = 24 }, -- Wizard Oil
  [21023] = { Sta = 25, one = "food" }, -- Dirge's Kickin' Chimaerok Chops
  [21072] = { sp = 4, keeps = true, one = "food" }, -- Smoked Sagefish
  [21114] = { Sta = 10, one = "alcohol" }, -- Rumsey Rum Dark
  [21151] = { Sta = 15, one = "alcohol" }, -- Rumsey Rum Black Label
  [21217] = { sp = 7, keeps = true, one = "food" }, -- Sagefish Delight
  [21546] = { holy = 40 }, -- Elixir of Holy Power
  [22193] = { res = 15 }, -- Bloodkelp Elixir of Resistance
  [22237] = { hit = 2 }, -- Dark Desire
  [22238] = { sp = 23 }, -- Very Berry Cream
  [22239] = { heal = 44 }, -- Sweet Surprise
  [23164] = { Sta = 10 }, -- Bubbly Beverage
  [23194] = { Sta = 1 }, -- Lesser Mark of the Dawn
  [23195] = { Sta = 2 }, -- Mark of the Dawn
  [23196] = { Sta = 3 }, -- Greater Mark of the Dawn
  [23211] = { heal = 44 }, -- Toasted Smorc
  [23326] = { sp = 23 }, -- Midsummer Sausage
  [23327] = { hit = 2 }, -- Fire-toasted Bun
  [23795] = { Sta = 50, Spi = 50 }, -- Permanent Spirit of Zanza
  [206177] = { Sta = 2, Spi = 2, keeps = true, one = "food" }, -- Pine Nut Butter
  [210708] = { Str = 1, Agi = 1, Sta = 1, Int = 1, Spi = 1, keeps = true }, -- Elixir of Coalesced Regret
  [211845] = { hit = 2 }, -- Blackfathom Sharpening Stone
  [211953] = { mp5 = 8 }, -- Scroll of Arcane Recovery I
  [211954] = { sphit = 1 }, -- Scroll of Arcane Accuracy I
  [211955] = { fireres = 20 }, -- Scroll of Arcane Protection - Fire I
  [211956] = { frostres = 20 }, -- Scroll of Arcane Protection - Frost I
  [211957] = { spcrit = 1 }, -- Scroll of Arcane Power I
  [217308] = { ap = 20, sp = 20, heal = 20 }, -- Enchanted Sigil: Innovation
  [217398] = { sp = 14 }, -- Lesser Arcane Elixir
  [227286] = { Sta = 15, Spi = 10 }, -- Warmed Rumsey Rum with Cream
  [228227] = { ap = 140, spcrit = 10, hp = 600, mp5 = 20, keeps = true }, -- Scroll of Overwhelming Power
  [228978] = { ap = 30, sp = 30, heal = 30 }, -- Enchanted Sigil: Flowing Waters
  [228980] = { sp = 24, heal = 24 }, -- Conductive Shield Coating
  [232436] = { sp = 12 }, -- Darkclaw Bisque
  [232438] = { heal = 22 }, -- Smoked Redgill
  [232611] = { sp = 36, heal = 36, spcrit = 1 }, -- Magnificent Trollshine
  [238637] = { Str = 25, Sta = 10, keeps = true, one = "food" }, -- Prowler Steak
  [238638] = { Agi = 25, Sta = 10, keeps = true, one = "food" }, -- Filet o' Flank
  [238639] = { Sta = 10, sp = 25, heal = 55, keeps = true, one = "food" }, -- Sunrise Omelette
  [246948] = { ap = 35 }, -- Distilled Firewater
  [247754] = { sp = 5 }, -- Minor Arcane Elixir
  [249865] = { heal = 2, keeps = true, one = "food" }, -- Peace Tea
  [249866] = { heal = 7, keeps = true, one = "food" }, -- Royal Tea
  [249867] = { heal = 11, keeps = true, one = "food" }, -- Root Tea
  [249868] = { heal = 22, keeps = true, one = "food" }, -- Triage Tea
  [249869] = { heal = 33, keeps = true, one = "food" }, -- Sunny Tea
  [249870] = { heal = 44, keeps = true, one = "food" }, -- Sage's Tea
  [249871] = { Spi = 1, keeps = true, one = "food" }, -- Venomous Smoothie
  [249872] = { Spi = 3, keeps = true, one = "food" }, -- Slimy Smoothie
  [249873] = { Spi = 5, keeps = true, one = "food" }, -- Mrrggl Smrrthle
  [249874] = { Spi = 10, keeps = true, one = "food" }, -- Calcified Smoothie
  [249875] = { Spi = 15, keeps = true, one = "food" }, -- Spicy Smoothie
  [249876] = { Spi = 20, keeps = true, one = "food" }, -- Wicked Smoothie
  [250065] = { Str = 15, keeps = true, one = "food" }, -- Savory Stag Sliders
  [250066] = { Int = 20, keeps = true, one = "food" }, -- Soaring Pamplona
  [250067] = { Int = 20, keeps = true, one = "food" }, -- Bat Hachee
  [250068] = { Sta = 20, keeps = true, one = "food" }, -- Savory Turtle Stew
  [250069] = { Agi = 20, keeps = true, one = "food" }, -- Flank au Poivre
  [250070] = { Str = 20, keeps = true, one = "food" }, -- Bear Bruscitti
  [250071] = { Str = 20, keeps = true, one = "food" }, -- Steaming Stag Steak
  [250072] = { Agi = 20, keeps = true, one = "food" }, -- Swiftstrike Steak
  [250073] = { Int = 10, keeps = true, one = "food" }, -- Raging Raptor Ribs
  [250074] = { Str = 10, keeps = true, one = "food" }, -- Bear Brisket
  [250075] = { Int = 20, keeps = true, one = "food" }, -- Prehistoric Pulled Raptor
  [250076] = { Int = 15, keeps = true, one = "food" }, -- Raptor Rouladen
  [250077] = { Int = 3, keeps = true, one = "food" }, -- Twice-Spiced Raptor Slice
  [250078] = { Sta = 10, keeps = true, one = "food" }, -- Giant Scrambled Eggs
  [250079] = { Int = 1, keeps = true, one = "food" }, -- Tasty Raptor Bites
  [250080] = { Sta = 3, keeps = true, one = "food" }, -- Breakfast Omelette
  [250081] = { Sta = 20, keeps = true, one = "food" }, -- Clam Linguine
  [250328] = { Agi = 25, Int = 25 }, -- Elixir of Cunning
  [250329] = { hp = 400, armor = 500 }, -- Elixir of the Phalanx
  [250330] = { heal = 10 }, -- Minor Cleric's Elixir
  [250331] = { heal = 20 }, -- Lesser Cleric's Elixir
  [250332] = { heal = 30 }, -- Cleric's Elixir
  [250333] = { heal = 40 }, -- Greater Cleric's Elixir
  [250334] = { hp = 200 }, -- Elixir of Fortitude
  [250335] = { hp = 400 }, -- Elixir of Greater Fortitude
  [250336] = { mp5 = 10, hp5 = 9 }, -- Elixir of Wicked Regeneration
  [250337] = { Int = 25, crit = 2 }, -- Elixir of the Owl
  [250338] = { Spi = 25, crit = 2 }, -- Elixir of Sages
  [250339] = { mp5 = 3 }, -- Minor Mageblood Elixir
  [250340] = { mp5 = 6 }, -- Lesser Mageblood Elixir
  [250341] = { mp5 = 20 }, -- Greater Mageblood Elixir
  [250342] = { sp = 15 }, -- Lesser Arcane Elixir
  [250343] = { nature = 40 }, -- Elixir of Nature Power
  [250344] = { Spi = 3 }, -- Elixir of Minor Spirit
  [250345] = { Spi = 6 }, -- Elixir of Lesser Spirit
  [250346] = { Spi = 10 }, -- Elixir of Spirit
  [250347] = { Spi = 18 }, -- Elixir of Greater Spirit
  [250348] = { Spi = 25, crit = 2 }, -- Elixir of the Whale
  [250349] = { Str = 10 }, -- Elixir of Strength
  [250350] = { Str = 18, Agi = 18 }, -- Elixir of Ferocity
  [250351] = { Str = 25, crit = 2 }, -- Elixir of the Grizzly
  [250353] = { Int = 6 }, -- Elixir of Lesser Intellect
  [250354] = { Int = 10 }, -- Elixir of Intellect
  [263509] = { Sta = 1, keeps = true, one = "food" }, -- Skywall Souffle
  [263512] = { Int = 1, keeps = true, one = "food" }, -- Pincer Bites
  [267341] = { keeps = true }, -- Sweetpaw Jam
  [268912] = { Sta = 3, keeps = true, one = "food" }, -- Expiring Crab Cake
  [268913] = { Sta = 3, keeps = true, one = "food" }, -- Expiring Crocolisk Steak
  [269902] = { keeps = true }, -- Hoof-Shaped Foot Pedal
  [271871] = { keeps = true }, -- Gift of Galloping
  [274273] = { Sta = 30, keeps = true, one = "flask" }, -- Flask of Natural Accuracy
  [274274] = { Sta = 30, keeps = true, one = "flask" }, -- Flask of Natural Aggression
  [274275] = { Sta = 30, keeps = true, one = "flask" }, -- Flask of Natural Precision
  [274276] = { Sta = 30, keeps = true, one = "flask" }, -- Flask of Natural Swiftness
  [274971] = { sp = 14, keeps = true, one = "food" }, -- Briny Seafood Stew
  [274976] = { Str = 10, keeps = true, one = "food" }, -- Plain Ol' Paletusk
  [275069] = { Int = 2 }, -- Scroll of Rat Familiar
  [277483] = { Int = 6 }, -- Scroll of Frog Familiar
  [277485] = { frost = 8 }, -- Scroll of Imbue Frost
  [277493] = { Int = 12 }, -- Scroll of Cat Familiar
  [277497] = { fire = 12 }, -- Scroll of Imbue Flame
  [277500] = { fire = 20 }, -- Scroll of Imbue Greater Flame
  [277501] = { frost = 20 }, -- Scroll of Imbue Greater Frost
  [286152] = { armor = 150, keeps = true, one = "food" }, -- Plated Armorfish
  [287972] = { Sta = 10, one = "alcohol" }, -- Rumsey Rum Dark
  [287973] = { Agi = 15, keeps = true, one = "food" }, -- Tender Wolf Steak
  [287974] = { crit = 1, keeps = true, one = "food" }, -- Grilled Squid
  [287978] = { wdmg = 2 }, -- Rough Sharpening Stone
  [287979] = { sp = 16, heal = 16 }, -- Lesser Wizard Oil
  [289082] = { Int = 2 }, -- Elixir of Endless Intellect
  [289087] = { crit = 4 }, -- Elixir of Endless Opportunity
}

-- Potions whose Buff is longer than a minute (so the data above lists them):
-- they are drunk in the fight, on the potion cooldown, not to buff up, and so
-- count for neither sum nor for the Gains. Kept by hand, not generated.
Gains.POTIONS = {}
for _, id in ipairs({
  3384, 9036, -- Magic Resistance
  4623, 13455, -- Stoneshield
  6048, 6049, 6050, 6051, 6052, -- Shadow, Fire, Frost, Holy, Nature Protection
  13456, 13457, 13458, 13459, 13460, 13461, -- Greater Frost, Fire, Nature, Shadow, Holy, Arcane Protection
  9224, 250954, 250955, -- Demon Slaying, Elemental Purging, Beast Slaying
  250327, 281234, -- Predatory Senses, Winterspring Shrouding
}) do Gains.POTIONS[id] = true end

-- Kept by hand, too: what the generated table lacks.
for _, id in ipairs({ 18262, 287980 }) do -- the stones "Critical +2%" (enchant 2506)
  Gains.BUFFS[id] = { crit = 2 }
end
-- Well Fed foods whose Buff has no stat in the data: they fill the slot all the same.
for _, id in ipairs({ 733, 4593, 4594, 5476, 6316, 8957, 10841, 13930, 267341 }) do
  Gains.BUFFS[id].one = "food"
end

-- The order stats are named in, and their names ("%": the amount is in %).
Gains.ORDER = { "Str", "Agi", "Sta", "Int", "Spi", "ap", "crit", "hit", "wdmg", "sp", "holy", "fire", "nature", "frost",
  "shadow", "arcane", "heal", "spcrit", "sphit", "hp", "mana", "mp5", "hp5", "armor", "res",
  "holyres", "fireres", "natureres", "frostres", "shadowres", "arcaneres" }
Gains.LABELS = {
  Str = "Strength", Agi = "Agility", Sta = "Stamina", Int = "Intellect", Spi = "Spirit",
  ap = "attack power", crit = "% crit", hit = "% hit", wdmg = "weapon damage",
  sp = "spell damage", holy = "holy damage", fire = "fire damage", nature = "nature damage", frost = "frost damage",
  shadow = "shadow damage", arcane = "arcane damage", heal = "healing", spcrit = "% spell crit", sphit = "% spell hit",
  hp = "health", mana = "mana", mp5 = "mana per 5 s", hp5 = "health per 5 s", armor = "armor", res = "all resistances",
  holyres = "holy resistance", fireres = "fire resistance", natureres = "nature resistance",
  frostres = "frost resistance", shadowres = "shadow resistance", arcaneres = "arcane resistance",
}

-- Why a Snack fills a slot that takes one at a time.
local SLOT = { flask = "one flask at a time", food = "one Well Fed at a time", alcohol = "one alcohol at a time",
  imbue = "one imbue on a weapon", temporary = "one oil or stone on a weapon" }

-- The stats of the item's Buff: { [stat] = amount }, nil when SnackBar knows none.
function Gains.Of(itemID)
  local b = Gains.BUFFS[itemID]
  if not b then return nil end
  local stats
  for _, key in ipairs(Gains.ORDER) do
    if b[key] then stats = stats or {}; stats[key] = b[key] end
  end
  return stats
end

-- The Twins of a food: the other foods whose Well Fed gives the very same
-- stats (Flank au Poivre for Swiftstrike Steak, both +20 Agility), so one can
-- be eaten for the other. Item IDs, lowest first; none for an item that is
-- no food or gives no stat SnackBar knows. Only food: the flasks that look
-- alike in the client data (the Natural ones) differ in what the server adds.
local twins
function Gains.Twins(itemID)
  if not twins then
    local groups = {}
    twins = {}
    for id, b in pairs(Gains.BUFFS) do
      local parts = {}
      for _, key in ipairs(Gains.ORDER) do
        if b[key] then parts[#parts + 1] = key .. "=" .. b[key] end
      end
      if b.one == "food" and #parts > 0 then
        local stats = table.concat(parts, ",")
        groups[stats] = groups[stats] or {}
        table.insert(groups[stats], id)
        twins[id] = groups[stats]
      end
    end
    for _, group in pairs(groups) do table.sort(group) end
  end
  local others = {}
  for _, id in ipairs(twins[itemID] or {}) do
    if id ~= itemID then others[#others + 1] = id end
  end
  return others
end

-- The food with its Twins, as one list of item IDs (lowest first), or nil for
-- an item without a Twin. With "Twins count as one" a Snack stands for all of
-- them; the list is shared, not to be changed.
function Gains.Group(itemID)
  if not twins then Gains.Twins(itemID) end
  local group = twins[itemID]
  return group and #group > 1 and group or nil
end

-- One ID for the Snack and its Twins alike (the lowest of them); the item's
-- own for one without a Twin.
function Gains.Key(itemID)
  local group = Gains.Group(itemID)
  return group and group[1] or itemID
end

-- Whether the item's Buff stays through death. Not Well Fed, though its spells
-- have the attribute: it is lost in the game (the user, 2026-12-26).
function Gains.Keeps(itemID)
  local b = Gains.BUFFS[itemID]
  return b ~= nil and b.keeps == true and b.one ~= "food"
end

-- Short names, for one line of many stats (those not listed keep their name).
Gains.SHORT = {
  Str = "Str", Agi = "Agi", Sta = "Sta", Int = "Int", Spi = "Spi", ap = "AP", wdmg = "weapon dmg",
  sp = "SP", holy = "holy dmg", fire = "fire dmg", nature = "nature dmg", frost = "frost dmg", shadow = "shadow dmg",
  arcane = "arcane dmg", heal = "heal", hp = "HP", mp5 = "MP5", hp5 = "HP5", res = "all res",
  holyres = "holy res", fireres = "fire res", natureres = "nature res", frostres = "frost res",
  shadowres = "shadow res", arcaneres = "arcane res",
}

-- "+25 Agility, +2% crit, +35 spell damage" of { [stat] = amount }, with
-- short: "+25 Agi, +2% crit, +35 SP"; "" for none.
function Gains.Text(stats, short)
  local parts = {}
  for _, key in ipairs(Gains.ORDER) do
    local amount = stats and stats[key]
    if amount and amount > 0 then
      local label = short and Gains.SHORT[key] or Gains.LABELS[key]
      parts[#parts + 1] = "+" .. amount .. (label:sub(1, 1) == "%" and label or (" " .. label))
    end
  end
  return table.concat(parts, ", ")
end

-- The slot a Snack fills that takes only one at a time: its key and why, or nil.
local function slotOf(itemID)
  local b = Gains.BUFFS[itemID]
  if b and b.one then return b.one, SLOT[b.one] end
  local weapon = ns.Weapons and ns.Weapons.Info(itemID)
  if weapon then
    local layer = ns.Weapons.LayerOf(weapon)
    return layer, SLOT[layer]
  end
  for _, group in ipairs(ns.Overlap and ns.Overlap.GROUPS or {}) do
    for _, id in ipairs(group.items) do
      if id == itemID then return group.label, "one " .. group.label .. " at a time" end
    end
  end
end

-- The Snacks of which only the strongest of a stat counts: those of
-- Overlap.STATS and every scroll of one stat.
local perStat = { [954] = true, [2289] = true, [3012] = true, [1477] = true } -- Scrolls of Strength and Agility I, II
for id in pairs(ns.Overlap and ns.Overlap.STATS or {}) do perStat[id] = true end
for _, kind in ipairs(ns.Overlap and ns.Overlap.KINDS or {}) do
  for _, id in ipairs(kind.snacks) do perStat[id] = true end
end

-- Shares the weapons out among the weapon Snacks of one layer: a weapon takes
-- one enchant of a layer. Each Snack gets a weapon it fits, in the Setup's
-- order, then those before it take the weapons left over (one stone in the
-- Setup goes on both weapons). list = { { i, slots } }; writes uses[i], how
-- many weapons Snack i goes on (nil: none left for it).
local function shareWeapons(list, uses)
  local on = {} -- [slot] = the entry on it
  local function place(entry, seen)
    for _, slot in ipairs(entry.slots) do
      if not on[slot] then on[slot] = entry return true end
    end
    for _, slot in ipairs(entry.slots) do -- else the one there may go on another weapon
      if not seen[slot] then
        seen[slot] = true
        if place(on[slot], seen) then on[slot] = entry return true end
      end
    end
    return false
  end
  for _, entry in ipairs(list) do place(entry, {}) end
  for _, entry in ipairs(list) do
    local placed = false
    for _, other in pairs(on) do if other == entry then placed = true end end
    if placed then
      for _, slot in ipairs(entry.slots) do on[slot] = on[slot] or entry end
    end
  end
  for _, entry in pairs(on) do uses[entry.i] = (uses[entry.i] or 0) + 1 end
end

-- Works out the Snacks of a Setup, in their order: rows = { { itemID, price =
-- of one in copper (nil unknown), buff = true when it is known to give a Buff,
-- slots = the weapons held that it fits (nil or empty: as if one was) } }. A
-- weapon takes one enchant of a layer: a poison for each hand of a rogue, the
-- one stone of the Setup twice for two weapons, one oil for a staff. Returns {
--   lines = one per row: { itemID, stats, price = of one use (an oil's charge),
--     uses = how many it takes (a weapon Snack: one per weapon it goes on),
--     part = "wipe" (its Buff ends when you die), "kept" (it stays through
--     death: flasks, weapon enchants), "off" (it does not count:
--     another Snack of the Setup fills its slot; why says which) or "none" (no
--     Buff to renew: a potion), why },
--   stats = the Gains: the lines that count added up; of two elixirs or
--     scrolls of one stat only the stronger (perStat),
--   wipe, full = { cost, count = Snacks, unpriced = of those without a price }:
--     what each "wipe" Snack takes; what each "wipe" and "kept" Snack }.
-- Class Buffs are not looked at: an Intellect elixir counts though Arcane
-- Intellect would replace it.
function Gains.Work(rows)
  local result = { lines = {}, stats = {}, wipe = { cost = 0, count = 0, unpriced = 0 }, full = { cost = 0, count = 0, unpriced = 0 } }
  local taken, best, uses, layers = {}, {}, {}, { imbue = {}, temporary = {} }
  local function add(sum, line)
    sum.count = sum.count + 1
    if line.price then sum.cost = sum.cost + line.price * line.uses else sum.unpriced = sum.unpriced + 1 end
  end
  for i, row in ipairs(rows) do
    local weapon = ns.Weapons and ns.Weapons.Info(row.itemID)
    if weapon then
      local list = layers[ns.Weapons.LayerOf(weapon)]
      list[#list + 1] = { i = i, slots = row.slots and #row.slots > 0 and row.slots or { ns.Weapons.MAIN } }
    end
  end
  for _, list in pairs(layers) do shareWeapons(list, uses) end
  for i, row in ipairs(rows) do
    local id = row.itemID
    local weapon = ns.Weapons and ns.Weapons.Info(id)
    local line = { itemID = id, stats = Gains.Of(id), uses = weapon and uses[i] or 1 }
    line.price = row.price and row.price / (weapon and weapon.charges or 1) or nil
    local slot, why = slotOf(id)
    local full = weapon and not uses[i] or not weapon and slot and taken[slot]
    if Gains.POTIONS[id] or not (weapon or row.buff or line.stats or Gains.BUFFS[id]) then line.part = "none"
    elseif full then line.part, line.why = "off", why
    else
      if slot and not weapon then taken[slot] = true end
      line.part = (weapon or Gains.Keeps(id)) and "kept" or "wipe"
      if line.part == "wipe" then add(result.wipe, line) end
      add(result.full, line)
      for key, amount in pairs(line.stats or {}) do
        if perStat[id] then best[key] = math.max(best[key] or 0, amount)
        elseif key == "wdmg" then result.stats[key] = math.max(result.stats[key] or 0, amount) -- each weapon has its own
        else result.stats[key] = (result.stats[key] or 0) + amount * line.uses end
      end
    end
    result.lines[i] = line
  end
  for key, amount in pairs(best) do result.stats[key] = (result.stats[key] or 0) + amount end
  return result
end
