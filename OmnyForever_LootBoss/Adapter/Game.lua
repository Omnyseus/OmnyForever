-- LootBoss: everything it reads from the client. Every call is guarded: a
-- function may be missing on WoW Forever, it may error, a value may be secret.
-- Each reader returns a list of { key, value } fields for a Log Line.
local _, ns = ...

local Game = {}
ns.Game = Game

-- Item and currency names holding this (lower case) are watched: the Reals.
Game.WATCH = "undermine"
Game.BOSS_UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5" }

-- The function at a dotted path of globals ("C_Map.GetBestMapForUnit"), or nil.
local function lookup(path)
  local v = _G
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    v = v[part]
  end
  return type(v) == "function" and v or nil
end

-- Calls the function at path: true and all its results, false when it is
-- missing or errors.
local function call(path, ...)
  local fn = lookup(path)
  if not fn then return false end
  return pcall(fn, ...)
end

-- The first result of the function at path, nil when missing or erroring.
local function first(path, ...)
  local results = { call(path, ...) }
  if results[1] then return results[2] end
end

function Game.Has(path) return lookup(path) ~= nil end

function Game.IsSecret(v)
  local isSecret = lookup("issecretvalue")
  if not isSecret then return false end
  local ok, secret = pcall(isSecret, v)
  return ok and secret == true
end

-- v when it is a readable value of type kind, else nil.
local function plain(v, kind)
  if Game.IsSecret(v) or type(v) ~= kind then return nil end
  return v
end
Game.Plain = plain

-- "12-07 21:14:05" in local time.
function Game.Stamp()
  local ok, text = pcall(date, "%m-%d %H:%M:%S")
  return ok and type(text) == "string" and text or "?"
end

-- The player's character: first name and surname (WoW Forever has no realms).
function Game.Character()
  local ok, name, surname = pcall(UnitName, "player")
  name, surname = ok and plain(name, "string"), ok and plain(surname, "string")
  if name and surname and surname ~= "" then return name .. " " .. surname end
  return name or "?"
end

function Game.Client()
  local ok, version, build, buildDate, interface = pcall(GetBuildInfo)
  if not ok then return {} end
  return { { "version", version }, { "build", build }, { "date", buildDate }, { "interface", interface } }
end

function Game.Player()
  local ok, _, classFile = pcall(UnitClass, "player")
  if not ok then classFile = nil end
  return {
    { "char", Game.Character() }, { "class", classFile }, { "level", first("UnitLevel", "player") },
    { "group", first("GetNumGroupMembers") }, { "resetIn", Game.SecondsToDailyReset() },
  }
end

-- Seconds until the daily reset, nil when the client does not say.
function Game.SecondsToDailyReset()
  return plain(first("C_DateAndTime.GetSecondsUntilDailyReset"), "number") or plain(first("GetQuestResetTime"), "number")
end

-- Where the player is: GetInstanceInfo, the zone texts and the map.
function Game.Where()
  local fields = {}
  local results = { call("GetInstanceInfo") }
  if results[1] then
    local keys = { "instance", "type", "difficulty", "difficultyName", "maxPlayers", "dynDifficulty", "isDynamic", "instanceID" }
    for i, key in ipairs(keys) do fields[#fields + 1] = { key, results[i + 1] } end
  end
  fields[#fields + 1] = { "zone", first("GetRealZoneText") }
  fields[#fields + 1] = { "subzone", first("GetSubZoneText") }
  fields[#fields + 1] = { "map", first("C_Map.GetBestMapForUnit", "player") }
  return fields
end

-- Whether the client says v is true (false for a secret or missing value).
local function yes(v) return not Game.IsSecret(v) and v == true end

-- A unit's GUID when readable, else nil.
function Game.GUID(unit)
  return plain(first("UnitGUID", unit), "string")
end

-- Whether the player can loot the corpse with this GUID: hasLoot, canLoot
-- (as CanLootUnit says; nil, nil when the client cannot tell).
function Game.CanLoot(guid)
  local results = { call("CanLootUnit", guid) }
  if results[1] then return results[2], results[3] end
end

-- A unit as fields: name, GUID, level, classification, dead, lootable.
function Game.Unit(unit)
  -- No "ok and name or nil": testing a secret value as true or false errors.
  local ok, name, surname = pcall(UnitName, unit)
  if not ok then name, surname = nil, nil end
  local guid = first("UnitGUID", unit)
  local hasLoot, canLoot
  if plain(guid, "string") then hasLoot, canLoot = Game.CanLoot(guid) end
  return {
    { "unit", unit }, { "name", name }, { "name2", surname }, { "guid", guid },
    { "level", first("UnitLevel", unit) }, { "class", first("UnitClassification", unit) },
    { "dead", first("UnitIsDead", unit) }, { "hasLoot", hasLoot }, { "canLoot", canLoot },
  }
end

function Game.Exists(unit) return yes(first("UnitExists", unit)) end
function Game.IsDead(unit) return yes(first("UnitIsDead", unit)) end

-- The open loot window: its number of slots and per slot a list of fields
-- (type, link, GetLootSlotInfo's values, the sources GetLootSourceInfo names
-- as "guid*quantity").
function Game.LootSlots()
  local count = plain(first("GetNumLootItems"), "number") or 0
  local slots = {}
  for slot = 1, count do
    local fields = { { "slot", slot }, { "type", first("GetLootSlotType", slot) }, { "link", first("GetLootSlotLink", slot) } }
    local info = { call("GetLootSlotInfo", slot) }
    if info[1] then
      local keys = { "icon", "name", "qty", "currencyID", "quality", "locked", "isQuest", "questID", "isActive" }
      for i, key in ipairs(keys) do if key ~= "icon" then fields[#fields + 1] = { key, info[i + 1] } end end
    end
    local sources = { call("GetLootSourceInfo", slot) }
    if sources[1] then
      local parts = {}
      for i = 2, #sources, 2 do
        parts[#parts + 1] = ns.Text.Value(sources[i], Game.IsSecret) .. "*" .. ns.Text.Value(sources[i + 1], Game.IsSecret)
      end
      fields[#fields + 1] = { "sources", #parts > 0 and table.concat(parts, ";") or "none" }
    end
    slots[#slots + 1] = fields
  end
  return count, slots
end

-- The GUIDs GetLootSourceInfo names for slot (readable ones only).
function Game.LootSources(slot)
  local sources, guids = { call("GetLootSourceInfo", slot) }, {}
  if sources[1] then
    for i = 2, #sources, 2 do
      local guid = plain(sources[i], "string")
      if guid then guids[#guids + 1] = guid end
    end
  end
  return guids
end

-- The currencies of the currency list: { name, id, quantity, watched }
-- (watched = the name holds WATCH). Old and new list APIs.
function Game.Currencies()
  local list = {}
  local size = plain(first("C_CurrencyInfo.GetCurrencyListSize"), "number")
    or plain(first("GetCurrencyListSize"), "number") or 0
  for i = 1, size do
    local name, isHeader, quantity
    local info = first("C_CurrencyInfo.GetCurrencyListInfo", i)
    if type(info) == "table" then
      name, isHeader, quantity = plain(info.name, "string"), info.isHeader, plain(info.quantity, "number")
    else
      local results = { call("GetCurrencyListInfo", i) }
      if results[1] then name, isHeader, quantity = plain(results[2], "string"), results[3], plain(results[7], "number") end
    end
    if name and not yes(isHeader) then
      local link = plain(first("C_CurrencyInfo.GetCurrencyListLink", i), "string")
        or plain(first("GetCurrencyListLink", i), "string")
      local id = link and tonumber(link:match("currency:(%d+)"))
      list[#list + 1] = { name = name, id = id, quantity = quantity, watched = name:lower():find(Game.WATCH, 1, true) ~= nil }
    end
  end
  return list
end

-- A currency's name and quantity by id (nil when unknown).
function Game.Currency(id)
  local info = first("C_CurrencyInfo.GetCurrencyInfo", id)
  if type(info) == "table" then return plain(info.name, "string"), plain(info.quantity, "number") end
end

local function containerSlots(bag)
  return plain(first("C_Container.GetContainerNumSlots", bag), "number")
    or plain(first("GetContainerNumSlots", bag), "number") or 0
end

-- link, count and itemID of a bag slot (nil when empty or unreadable).
local function containerItem(bag, slot)
  local info = first("C_Container.GetContainerItemInfo", bag, slot)
  if type(info) == "table" then
    return plain(info.hyperlink, "string"), plain(info.stackCount, "number"), plain(info.itemID, "number")
  end
  local results = { call("GetContainerItemInfo", bag, slot) }
  if results[1] then
    local link = plain(results[8], "string")
    return link, plain(results[3], "number"), link and tonumber(link:match("item:(%d+)"))
  end
end

-- The watched items in the bags (backpack, four bags, reagent bag):
-- { [itemID] = { name, count } }.
function Game.WatchedItems()
  local items = {}
  for bag = 0, 5 do
    for slot = 1, containerSlots(bag) do
      local link, count, itemID = containerItem(bag, slot)
      local name = link and link:match("|h%[(.-)%]|h")
      if itemID and name and name:lower():find(Game.WATCH, 1, true) then
        local item = items[itemID] or { name = name, count = 0 }
        item.count = item.count + (count or 1)
        items[itemID] = item
      end
    end
  end
  return items
end

-- The completed quest IDs (the Quest Flags) as a list; nil when the client gives none.
function Game.CompletedQuests()
  local list = first("C_QuestLog.GetAllCompletedQuestIDs")
  if type(list) == "table" then return list end
  local keyed = first("GetQuestsCompleted")
  if type(keyed) == "table" then
    local ids = {}
    for id, done in pairs(keyed) do if done then ids[#ids + 1] = id end end
    return ids
  end
end

-- The group's loot method ("personalloot", "group", …), nil when the client does not say.
function Game.LootMethod()
  local method = first("C_PartyInfo.GetLootMethod")
  if method == nil then method = first("GetLootMethod") end
  return method
end

-- Whether event exists on this client (nil when it cannot tell).
function Game.EventValid(event)
  local fn = lookup("C_EventUtils.IsEventValid")
  if not fn then return nil end
  local ok, valid = pcall(fn, event)
  if ok then return valid == true end
end

-- Boss Book ---------------------------------------------------------------------------

-- The time in seconds (as time() gives), nil when the client does not say.
function Game.Now()
  return plain(first("time"), "number")
end

-- "21:32": the local time of t (seconds), "?" when unreadable.
function Game.Clock(t)
  local ok, text = pcall(date, "%H:%M", t)
  return ok and type(text) == "string" and text or "?"
end

-- The instance the player is in: its name and type ("party", "raid", "none", …),
-- each nil when unreadable.
function Game.Instance()
  local results = { call("GetInstanceInfo") }
  if results[1] then return plain(results[2], "string"), plain(results[3], "string") end
end

-- The first readable source GUID of the open loot window's slot holding
-- currency currencyID (the Real), nil when there is none.
function Game.CurrencySource(currencyID)
  local count = plain(first("GetNumLootItems"), "number") or 0
  for slot = 1, count do
    local info = { call("GetLootSlotInfo", slot) }
    if info[1] and plain(info[5], "number") == currencyID then
      return Game.LootSources(slot)[1]
    end
  end
end

-- Reminder ------------------------------------------------------------------------------

-- Whether the player is in combat (false when the client cannot tell).
function Game.InCombat()
  return yes(first("InCombatLockdown")) or yes(first("UnitAffectingCombat", "player"))
end

-- The chat link of currency id ("[Tarnished Undermine Real]" to click), nil when unreadable.
function Game.CurrencyLink(id)
  return plain(first("C_CurrencyInfo.GetCurrencyLink", id, 0), "string")
end

-- Plays the first of the SOUNDKIT keys this client has (Forever lacks some,
-- IG_QUEST_FAILED among them); silent when it has none. Returns the key played.
function Game.Sound(keys)
  local kit = _G.SOUNDKIT
  if type(kit) ~= "table" then return nil end
  for _, key in ipairs(keys) do
    local id = kit[key]
    if not Game.IsSecret(id) and type(id) == "number" then
      call("PlaySound", id)
      return key
    end
  end
end
