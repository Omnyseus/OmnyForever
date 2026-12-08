-- NeedyGreedy: the Drop model. Pure Lua, no WoW API: reads one game drop of
-- the loot history (C_LootHistory) into a Drop with its Picks grouped.
local _, ns = ...

local Drop = {}
ns.Drop = Drop

-- What a value the client hides from AddOns (a secret value) reads as. Also
-- the Pick of a player whose Pick is secret or a state the Module does not
-- know (listed after Waiting), and a key part the game hides or leaves out.
Drop.SECRET = "?"

-- The Picks in the order the Board lists them; "?" last.
Drop.PICKS = { "Need", "Greed", "Pass", "Waiting", Drop.SECRET }

-- Enum.EncounterLootDropRollState names -> Pick. Transmog does not happen on
-- Forever's vanilla content; should it ever show, it is a Greed.
local PICK_OF_STATE = { NeedMainSpec = "Need", NeedOffSpec = "Need", Greed = "Greed", Transmog = "Greed",
  Pass = "Pass", NoRoll = "Waiting" }

-- v when it is a readable value of type kind, else nil (secret or missing).
local function plain(v, kind, ctx)
  if ctx.isSecret(v) or type(v) ~= kind then return nil end
  return v
end

-- Like plain, but a secret value reads as "?".
local function shown(v, kind, ctx)
  if ctx.isSecret(v) then return Drop.SECRET end
  return plain(v, kind, ctx)
end

local function pickOf(state, ctx)
  state = plain(state, "number", ctx)
  for name, value in pairs(ctx.states) do
    if value == state then return PICK_OF_STATE[name] or Drop.SECRET end
  end
  return Drop.SECRET
end

-- Highest Roll first, players without a Roll (or with a secret one) last,
-- then by name.
local function rollValue(p) return type(p.roll) == "number" and p.roll or 0 end
local function before(a, b)
  if rollValue(a) ~= rollValue(b) then return rollValue(a) > rollValue(b) end
  return a.name < b.name
end

-- The itemID in an item link, nil for anything else (e.g. "?").
function Drop.ItemID(link)
  return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- A game drop -> Drop:
--   itemLink   the item's link ("?" when secret), itemID (nil when unknown)
--   groups     { { pick, players = { { name, class?, roll?, isWinner } } } }: only
--              the Picks someone made, in Drop.PICKS order, highest Roll first
--   winner     { name, class? } or nil; allPassed; finished (Winner or All Passed)
-- Secret names and Rolls read as "?", a secret class as nil.
-- ctx: { states = Enum.EncounterLootDropRollState, isSecret(v) }.
function Drop.Read(gameDrop, ctx)
  local winner
  local gameWinner = plain(gameDrop.winner, "table", ctx)
  if gameWinner then
    winner = { name = shown(gameWinner.playerName, "string", ctx) or Drop.SECRET,
      class = plain(gameWinner.playerClass, "string", ctx) }
  end
  local byPick = {}
  for _, info in ipairs(plain(gameDrop.rollInfos, "table", ctx) or {}) do
    if plain(info, "table", ctx) then
      local pick = pickOf(info.state, ctx)
      local name = shown(info.playerName, "string", ctx) or Drop.SECRET
      byPick[pick] = byPick[pick] or {}
      table.insert(byPick[pick], {
        name = name, class = plain(info.playerClass, "string", ctx), roll = shown(info.roll, "number", ctx),
        isWinner = plain(info.isWinner, "boolean", ctx) == true
          or (winner ~= nil and winner.name ~= Drop.SECRET and name == winner.name),
      })
    end
  end
  local groups = {}
  for _, pick in ipairs(Drop.PICKS) do
    if byPick[pick] then
      table.sort(byPick[pick], before)
      groups[#groups + 1] = { pick = pick, players = byPick[pick] }
    end
  end
  local itemLink = shown(gameDrop.itemHyperlink, "string", ctx) or Drop.SECRET
  local allPassed = winner == nil and plain(gameDrop.allPassed, "boolean", ctx) == true
  return {
    itemLink = itemLink, itemID = Drop.ItemID(itemLink),
    groups = groups, winner = winner, allPassed = allPassed, finished = winner ~= nil or allPassed,
  }
end

local function keyPart(v, ctx)
  if ctx.isSecret(v) or type(v) ~= "number" then return Drop.SECRET end
  return tostring(v)
end

-- Every drop of one loot history encounter -> Drops, in the game's order, each
-- also with:
--   key        "encounterID:lootListID:itemID" (secret or missing parts "?").
--              WoW Forever can file two drops under one loot list entry, so
--              the item is part of the key; a second copy of the same item
--              under the same entry gets "#2" (a third "#3", ...)
--   boss       the encounter's name, nil when the game names none
--   encounterID, encounterStart   the boss kill it came from: the encounter's
--              ID and start time (startTime) as the game gives them, nil when hidden or missing
--   zone       ctx.zone (where the player is when the Drop is read)
-- encounter: a C_LootHistory.GetAllEncounterInfos() entry; drops: its
-- C_LootHistory.GetSortedDropsForEncounter() list (nil = none).
-- ctx: as Drop.Read, plus zone.
function Drop.ReadEncounter(encounter, drops, ctx)
  local boss = plain(encounter.encounterName, "string", ctx)
  if boss == "" then boss = nil end
  local encounterID, encounterStart = plain(encounter.encounterID, "number", ctx), plain(encounter.startTime, "number", ctx)
  local encounterPart = keyPart(encounter.encounterID, ctx)
  local list, copies = {}, {}
  for _, gameDrop in ipairs(plain(drops, "table", ctx) or {}) do
    if plain(gameDrop, "table", ctx) then
      local d = Drop.Read(gameDrop, ctx)
      local listID = gameDrop.lootListID
      -- WoW Forever's name for it (a secret lootListID is not compared, only read as "?").
      if not ctx.isSecret(listID) and listID == nil then listID = gameDrop.lootListKey end
      local key = encounterPart .. ":" .. keyPart(listID, ctx) .. ":"
        .. (d.itemID and tostring(d.itemID) or Drop.SECRET)
      copies[key] = (copies[key] or 0) + 1
      d.key = copies[key] > 1 and (key .. "#" .. copies[key]) or key
      d.boss, d.zone, d.encounterID, d.encounterStart = boss, ctx.zone, encounterID, encounterStart
      list[#list + 1] = d
    end
  end
  return list
end
