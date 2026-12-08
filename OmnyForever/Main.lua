-- Omny Forever: wiring. OmnyForeverDB, the Minimap Button at login, /omny.
local _, ns = ...

local Core = OmnyForever
local Print = Core.Printer("Omny Forever", "8cd3f5")

local DEFAULT_ANGLE = 225 -- lower left

-- OmnyForeverDB (per account): { minimap = { angle }, hub = { point, relPoint, x, y } }
local function loadDB(db)
  if type(db) ~= "table" then db = {} end
  if type(db.minimap) ~= "table" then db.minimap = {} end
  db.minimap.angle = tonumber(db.minimap.angle) or DEFAULT_ANGLE
  return db
end

-- SavedVariables are in place by PLAYER_LOGIN; the Hub cannot open before.
local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function()
  OmnyForeverDB = loadDB(OmnyForeverDB)
  ns.MinimapButton.Init()
end)
frame:RegisterEvent("PLAYER_LOGIN")

-- /omny debug: what the client's AddOn API offers and answers for the group.
local function debugDump()
  Print("debug")
  local installed = ns.AddOns.Installed()
  local rows = ns.Status.Overview(installed, Core.Modules())
  -- The Modules and every requirement they name, in full.
  local names, seen = {}, {}
  local function add(name)
    if not seen[name:lower()] then seen[name:lower()] = true; names[#names + 1] = name end
  end
  for _, row in ipairs(rows) do add(row.name) end
  for _, addOn in ipairs(installed) do
    if seen[addOn.name:lower()] then
      for _, dep in ipairs(addOn.deps) do add(dep) end
    end
  end
  for _, row in ipairs(ns.AddOns.DebugRows(names)) do print("  " .. row[1] .. " = " .. row[2]) end
  for _, row in ipairs(rows) do
    print(string.format("  Overview: %s = %s%s, tick %s", row.label, row.status,
      row.detail and (" (" .. row.detail .. ")") or "", row.ticked and "on" or "off"))
  end
  local registered = {}
  for _, m in ipairs(Core.Modules()) do
    registered[#registered + 1] = string.format("%s (tab %s, tooltip %s)", m.key, m.tab and "yes" or "no",
      m.tooltip and "yes" or "no")
  end
  print("  Registered Modules = " .. (#registered > 0 and table.concat(registered, ", ") or "none"))
end

SLASH_OMNYFOREVER1 = "/omny"
SlashCmdList.OMNYFOREVER = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "" then Core.OpenHub()
  elseif cmd == "debug" then debugDump()
  else Print("/omny - open the Hub, /omny debug - AddOn API checks") end
end
