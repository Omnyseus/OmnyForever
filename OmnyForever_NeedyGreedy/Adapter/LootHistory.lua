-- NeedyGreedy: the game's loot history (C_LootHistory, the one behind /loot),
-- the player's own rolls and their events. Every client call is guarded: a
-- function may be missing, an event may not exist on this client (registering
-- it would error) and a value may be secret (issecretvalue).
local _, ns = ...

local LootHistory = {}
ns.LootHistory = LootHistory

-- The events the Module listens to (existence on Forever not certain for all).
LootHistory.EVENTS = {
  "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_FULL_UPDATE", "LOOT_HISTORY_ROLL_CHANGED", "LOOT_HISTORY_ROLL_COMPLETE",
  "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "CANCEL_ALL_LOOT_ROLLS",
}

-- The functions /ng debug looks for: those the Module calls, plus the classic
-- loot history (GetNumItems/GetItem/GetPlayerInfo, which RunLog falls back to)
-- and GetLootRollItemInfo, to see in game which of them Forever has.
local FUNCTIONS = {
  "C_LootHistory.GetAllEncounterInfos", "C_LootHistory.GetSortedDropsForEncounter",
  "C_LootHistory.GetSortedInfoForDrop", "C_LootHistory.GetNumItems", "C_LootHistory.GetItem",
  "C_LootHistory.GetPlayerInfo", "GetLootRollItemLink", "GetLootRollTimeLeft", "GetLootRollItemInfo",
  "issecretvalue", "C_EventUtils.IsEventValid",
}

-- Enum.EncounterLootDropRollState as on retail, for a client without the Enum.
local DEFAULT_STATES = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }

-- The function at a dotted path of globals ("C_LootHistory.GetAllEncounterInfos"), or nil.
local function lookup(path)
  local v = _G
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    v = v[part]
  end
  return type(v) == "function" and v or nil
end

-- Calls the function at path; its first result, nil if it is missing or errors.
local function call(path, ...)
  local fn = lookup(path)
  if not fn then return nil end
  local ok, result = pcall(fn, ...)
  if ok then return result end
end

-- Whether the client hides v from AddOns.
function LootHistory.IsSecret(v)
  local isSecret = lookup("issecretvalue")
  if not isSecret then return false end
  local ok, secret = pcall(isSecret, v)
  return ok and secret == true
end

-- v when it is a readable value of type kind, else nil.
local function plain(v, kind)
  if LootHistory.IsSecret(v) or type(v) ~= kind then return nil end
  return v
end

local function states()
  local S = Enum and Enum.EncounterLootDropRollState
  return type(S) == "table" and S or DEFAULT_STATES
end

-- Where the player is: the instance's name inside one (GetInstanceInfo names
-- the continent outside), else the zone's; nil if the game names none.
local function zone()
  local name
  local getInstance = lookup("GetInstanceInfo")
  if getInstance then
    local ok, instance, instanceType = pcall(getInstance)
    if ok and plain(instanceType, "string") and instanceType ~= "none" then name = plain(instance, "string") end
  end
  name = name or plain(call("GetRealZoneText"), "string")
  if name ~= "" then return name end
end

local function encounters()
  local list = call("C_LootHistory.GetAllEncounterInfos")
  return type(list) == "table" and list or {}
end

local function dropsFor(encounterID)
  return call("C_LootHistory.GetSortedDropsForEncounter", encounterID)
end

-- Every Drop the loot history currently reports (ns.Drop.ReadEncounter), in
-- the game's order of encounters and drops.
function LootHistory.Drops()
  local ctx = { states = states(), isSecret = LootHistory.IsSecret, zone = zone() }
  local all = {}
  for _, encounter in ipairs(encounters()) do
    if type(encounter) == "table" then
      for _, d in ipairs(ns.Drop.ReadEncounter(encounter, dropsFor(plain(encounter.encounterID, "number")), ctx)) do
        all[#all + 1] = d
      end
    end
  end
  return all
end

-- A Drop the player may roll on (rollID from START_LOOT_ROLL): its item link
-- ("?" when secret, nil when unknown) and the time left to pick in seconds
-- (nil when unknown).
function LootHistory.OwnDrop(rollID)
  local link = call("GetLootRollItemLink", rollID)
  local ms = plain(call("GetLootRollTimeLeft", rollID), "number")
  return LootHistory.IsSecret(link) and ns.Drop.SECRET or plain(link, "string"), ms and math.floor(ms / 1000)
end

-- Registers LootHistory.EVENTS on frame, each only if the client has it.
-- Returns { [event] = true } for the ones that took.
function LootHistory.Watch(frame)
  local isValid = lookup("C_EventUtils.IsEventValid")
  local registered = {}
  for _, event in ipairs(LootHistory.EVENTS) do
    local valid = true
    if isValid then
      local ok, v = pcall(isValid, event)
      valid = ok and v == true
    end
    if valid and pcall(frame.RegisterEvent, frame, event) then registered[event] = true end
  end
  return registered
end

-- /ng debug ----------------------------------------------------------------------

-- "a, b, c" of a sorted list, or `empty`.
local function listText(list, empty)
  table.sort(list)
  return #list > 0 and table.concat(list, ", ") or empty
end

-- Sorted field names of a table, for checking the fields the game sends.
local function fields(t)
  local names = {}
  for k in pairs(type(t) == "table" and t or {}) do names[#names + 1] = tostring(k) end
  return listText(names, "none")
end

-- Which functions, Enum values and fields this client has: { { label, value } }.
function LootHistory.DebugRows()
  local rows = {}
  for _, path in ipairs(FUNCTIONS) do rows[#rows + 1] = { path, lookup(path) and "yes" or "MISSING" } end
  local S = states()
  local pairsText = {}
  if S ~= DEFAULT_STATES then
    for name, value in pairs(S) do pairsText[#pairsText + 1] = name .. "=" .. tostring(value) end
  end
  rows[#rows + 1] = { "Enum.EncounterLootDropRollState", listText(pairsText, "MISSING (using retail values)") }
  rows[#rows + 1] = { "Zone", tostring(zone()) }
  local first = encounters()[1]
  rows[#rows + 1] = { "Encounter fields", fields(first) }
  local drops = type(first) == "table" and dropsFor(plain(first.encounterID, "number"))
  local firstDrop = type(drops) == "table" and drops[1] or nil
  rows[#rows + 1] = { "Drop fields", fields(firstDrop) }
  rows[#rows + 1] = { "Roll info fields", fields(type(firstDrop) == "table" and type(firstDrop.rollInfos) == "table"
    and firstDrop.rollInfos[1] or nil) }
  return rows
end
