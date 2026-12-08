-- Omny Forever: the Overview's status logic (pure Lua, no client calls).
-- Input: the installed AddOns as Adapter/AddOns.lua reports them
--   { name, title, notes, group, loaded, enabled, loadable, reason, deps }
-- (`loaded` since the last reload, `enabled` = the client's enable state,
-- which on WoW Forever only changes with a reload). Every Module is shown as
-- it is since the last reload; a tick switches it with a reload at once.
local _, ns = ...

local Status = {}
ns.Status = Status

local CORE, GROUP, PREFIX = "OmnyForever", "OmnyForever", "OmnyForever_"

-- The Module key of an AddOn folder name: "OmnyForever_BetaCarrot" ->
-- "BetaCarrot"; nil for a name outside the OmnyForever_ prefix.
local function keyOf(name)
  if name:sub(1, #PREFIX) == PREFIX then return name:sub(#PREFIX + 1) end
end

-- In the group by its TOC Group, or (if the client does not report the Group)
-- by its folder name OmnyForever_<Module> (ADR 0001).
local function isModule(addOn)
  if addOn.name == CORE then return false end
  return addOn.group == GROUP or keyOf(addOn.name) ~= nil
end

-- The client's own reason not to load a ticked AddOn, as text; nil for
-- DISABLED (classify treats it as unticked), DEMAND_LOADED (not a failure)
-- and the DEP_* reasons (they would only say "a requirement"; whyNot looks
-- at the requirements themselves and names them).
local function ownReason(addOn)
  local reason = addOn.reason
  if addOn.loadable or not reason or reason == "DISABLED" or reason == "DEMAND_LOADED"
    or reason:sub(1, 4) == "DEP_" then
    return nil
  end
  if reason == "INTERFACE_VERSION" then return "out of date" end
  return (reason:lower():gsub("_", " "))
end

local MAX_DEPTH = 5 -- requirements of requirements; guards against cycles

-- What kept a ticked AddOn from loading at the last reload:
-- "missing: A; unticked: B; cannot load: C (out of date)", or nil if nothing
-- did (then it was unticked at the last reload).
local function whyNot(addOn, byName, depth)
  local missing, unticked, broken = {}, {}, {}
  for _, dep in ipairs(addOn.deps or {}) do
    local found = byName[dep:lower()]
    if not found then
      missing[#missing + 1] = dep
    elseif not found.loaded then
      -- Not running since the last reload: blocked itself, else unticked then.
      if not found.enabled then
        unticked[#unticked + 1] = dep
      elseif depth >= MAX_DEPTH then
        broken[#broken + 1] = dep
      else
        local why = whyNot(found, byName, depth + 1)
        if why then broken[#broken + 1] = dep .. " (" .. why .. ")" else unticked[#unticked + 1] = dep end
      end
    end
  end
  local parts = {}
  if #missing > 0 then parts[#parts + 1] = "missing: " .. table.concat(missing, ", ") end
  if #unticked > 0 then parts[#parts + 1] = "unticked: " .. table.concat(unticked, ", ") end
  if #broken > 0 then parts[#parts + 1] = "cannot load: " .. table.concat(broken, ", ") end
  if #parts > 0 then return table.concat(parts, "; ") end
  return ownReason(addOn)
end

-- status ("loaded" | "disabled" | "unavailable") and detail text.
local function classify(addOn, byName)
  if addOn.loaded then return "loaded" end
  -- Unticked by the enable state or by the client's load reason (either may
  -- lag behind the other, e.g. after a per-character switch that did not stick).
  if not addOn.enabled or addOn.reason == "DISABLED" then return "disabled" end
  local why = whyNot(addOn, byName, 1)
  if why then return "unavailable", why end
  -- Reported ticked, nothing blocks it, yet not running: the enable state is
  -- ahead of the last reload, so it counts as Disabled.
  return "disabled"
end

-- Display name and accent: the registered ones of a Loaded Module, else the
-- coloured bracket of the TOC Title ("Omny Forever |cffff8a2a[BetaCarrot]|r"),
-- else the folder name without OmnyForever_ and no accent.
local function labelAndAccent(addOn, registered)
  local key = keyOf(addOn.name) or addOn.name
  for _, m in ipairs(registered) do
    if m.key == key then return m.name, m.accent end
  end
  local hex, label = (addOn.title or ""):match("|c%x%x(%x%x%x%x%x%x)%[(.-)%]")
  if not hex then return key, nil end
  local function byte(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
  return label, { byte(1), byte(3), byte(5) }
end

-- One row per Module of the group (also Disabled and Unavailable ones),
-- sorted by name:
--   { name, label, accent, notes, status, detail, ticked }
-- ticked: the Module is switched on (Loaded, or Unavailable while ticked).
-- registered: OmnyForever.Modules().
function Status.Overview(installed, registered)
  local byName = {}
  for _, addOn in ipairs(installed) do byName[addOn.name:lower()] = addOn end
  local rows = {}
  for _, addOn in ipairs(installed) do
    if isModule(addOn) then
      local status, detail = classify(addOn, byName)
      local label, accent = labelAndAccent(addOn, registered)
      rows[#rows + 1] = {
        name = addOn.name, label = label, accent = accent, notes = addOn.notes,
        status = status, detail = detail, ticked = status ~= "disabled",
      }
    end
  end
  table.sort(rows, function(a, b) return a.name:lower() < b.name:lower() end)
  return rows
end
