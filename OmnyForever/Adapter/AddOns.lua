-- Omny Forever: the client's AddOn list (C_AddOns.*, or the older globals on
-- clients without it). Everything the Overview needs from the client, and
-- the rows of /omny debug that show what the client offers.
local _, ns = ...

local AddOns = {}
ns.AddOns = AddOns

local CORE = "OmnyForever"

-- The client function `name`: from C_AddOns if there, else the global.
local function api(name)
  return (C_AddOns and C_AddOns[name]) or _G[name]
end

local function character()
  return UnitName("player")
end

-- C_AddOns.GetAddOnEnableState takes (name, character) on newer clients and
-- (character, name) on older ones; asking for the Core, which is running and
-- so ticked, tells which. nil until first asked.
local nameFirst

local function cEnableState(name, char)
  local get = C_AddOns.GetAddOnEnableState
  if nameFirst == nil then
    local ok, state = pcall(get, CORE, char)
    nameFirst = ok and (tonumber(state) or 0) > 0
  end
  if nameFirst then return get(name, char) end
  return get(char, name)
end

-- This character's enable state of `name` (0 = unticked, else ticked; nil if
-- the client cannot tell). The old global takes (character, name).
local function enableState(name)
  local ok, state
  if C_AddOns and C_AddOns.GetAddOnEnableState then
    ok, state = pcall(cEnableState, name, character())
  elseif GetAddOnEnableState then
    ok, state = pcall(GetAddOnEnableState, character(), name)
  end
  return ok and state or nil
end

local function metadata(name, field)
  local get = api("GetAddOnMetadata")
  if not get then return nil end
  local ok, value = pcall(get, name, field)
  return ok and value or nil
end

-- Every installed AddOn (also unticked ones) as Logic/Status.lua takes it:
--   { name, title, notes, group, loaded, enabled, loadable, reason, deps }
function AddOns.Installed()
  local info, isLoaded, getDeps = api("GetAddOnInfo"), api("IsAddOnLoaded"), api("GetAddOnDependencies")
  local list = {}
  for i = 1, api("GetNumAddOns")() do
    local name, title, notes, loadable, reason = info(i)
    if name then
      list[#list + 1] = {
        name = name, title = title, notes = notes,
        group = metadata(name, "Group"),
        loaded = isLoaded(name) and true or false,
        enabled = (tonumber(enableState(name)) or 0) > 0,
        loadable = loadable and true or false, reason = reason,
        deps = { getDeps(name) },
      }
    end
  end
  return list
end

-- Ticks or unticks `name` for all characters, saves the AddOn list and
-- reloads at once. On WoW Forever a per-character switch does not stick over
-- a reload and the enable state shows no change before the reload, so the
-- switch only counts with the reload (the way EllesmereUI does it).
-- Forever lets addon code reload only inside a click or keypress and only
-- when asked for first thing (C_UI.Reload is blocked, a late ReloadUI too,
-- see EllesmereUI_Popups.lua RequestReload). The client reloads once the
-- click's code has finished, so the switch below still happens and is saved.
-- Must be the first thing the click does.
function AddOns.SwitchAndReload(name, enabled)
  ReloadUI()
  api(enabled and "EnableAddOn" or "DisableAddOn")(name)
  local save = api("SaveAddOns")
  if save then save() end
end

-- /omny debug ----------------------------------------------------------------

local API = {
  "GetNumAddOns", "GetAddOnInfo", "IsAddOnLoaded", "GetAddOnEnableState", "EnableAddOn", "DisableAddOn",
  "GetAddOnDependencies", "GetAddOnMetadata", "SaveAddOns",
}

local function foundIn(name)
  local inC = C_AddOns ~= nil and C_AddOns[name] ~= nil
  local inG = _G[name] ~= nil
  if inC and inG then return "C_AddOns + global" end
  return inC and "C_AddOns" or inG and "global" or "|cffff4040missing|r"
end

-- Every value a pcall returned, as text ("error: ..." if it failed).
local function answers(fn, ...)
  if not fn then return "-" end
  local result = { pcall(fn, ...) }
  if not result[1] then return "error: " .. tostring(result[2]) end
  local parts = {}
  for i = 2, #result do parts[#parts + 1] = tostring(result[i]) end
  return #parts > 0 and table.concat(parts, ", ") or "nothing"
end

-- Raw client answers for one AddOn.
local function addOnRow(name)
  local char = character()
  local get = C_AddOns and C_AddOns.GetAddOnEnableState
  local state = "C_AddOns(name, char) " .. answers(get, name, char)
    .. " | C_AddOns(char, name) " .. answers(get, char, name)
    .. " | C_AddOns(name) " .. answers(get, name)
    .. " | global(char, name) " .. answers(GetAddOnEnableState, char, name)
  return {
    name,
    "info " .. answers(api("GetAddOnInfo"), name)
      .. " | Group " .. tostring(metadata(name, "Group"))
      .. " | loaded " .. answers(api("IsAddOnLoaded"), name)
      .. " | enable state " .. state
      .. " | deps " .. answers(api("GetAddOnDependencies"), name),
  }
end

-- names: the AddOns to show in full (the Modules and their requirements).
function AddOns.DebugRows(names)
  local rows = { { "C_AddOns", C_AddOns and "present" or "|cffff4040missing|r" } }
  for _, name in ipairs(API) do rows[#rows + 1] = { name, foundIn(name) } end
  rows[#rows + 1] = { "Reload", ReloadUI and "ReloadUI (first thing in a click)" or "|cffff4040missing|r" }
  rows[#rows + 1] = { "Character", tostring(character()) }
  if C_AddOns and C_AddOns.GetAddOnEnableState then
    enableState(CORE)
    rows[#rows + 1] = { "C_AddOns.GetAddOnEnableState order", nameFirst and "(name, character)" or "(character, name)" }
  end
  rows[#rows + 1] = { "Installed AddOns", answers(api("GetNumAddOns")) }
  for _, name in ipairs(names) do rows[#rows + 1] = addOnRow(name) end
  return rows
end
