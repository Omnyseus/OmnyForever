-- Checks the TOCs of the Core and every Module against docs/SPEC.md (## TOCs) and that every file a
-- TOC lists exists: the client ignores a mistyped field and only complains
-- about a missing file in game. Run from the repo root: luajit tests/tocs.lua
local ICON = [[Interface\AddOns\OmnyForever\Media\Icon]]
local EXPECTED = {
  OmnyForever = {
    Title = "Omny Forever |cff8cd3f5[Core]|r", SavedVariables = "OmnyForeverDB",
  },
  OmnyForever_BetaCarrot = {
    Title = "Omny Forever |cffff8a2a[BetaCarrot]|r", Dependencies = "OmnyForever",
    SavedVariablesPerCharacter = "BetaCarrotDB",
  },
  OmnyForever_UwUnravelator = {
    Title = "Omny Forever |cffff66cc[UwUnravelator]|r", Dependencies = "OmnyForever, AtlasLootClassic, Auctionator",
    SavedVariables = "UwUnravelatorDB",
  },
  OmnyForever_NeedyGreedy = {
    Title = "Omny Forever |cffffd24a[NeedyGreedy]|r", Dependencies = "OmnyForever", SavedVariables = "NeedyGreedyDB",
  },
  OmnyForever_Arcade = {
    Title = "Omny Forever |cffb98cf5[Arcade]|r |cff808080(experimental)|r", Dependencies = "OmnyForever", SavedVariables = "OmnyArcadeDB",
  },
  OmnyForever_GoldDigger = {
    Title = "Omny Forever |cffb8e04a[GoldDigger]|r", Dependencies = "OmnyForever", OptionalDeps = "Auctionator",
    SavedVariables = "GoldDiggerDB",
  },
  OmnyForever_DustBuster = {
    Title = "Omny Forever |cffa335ee[DustBuster]|r", Dependencies = "OmnyForever", OptionalDeps = "Auctionator",
    SavedVariables = "DustBusterDB",
  },
  OmnyForever_LockedOut = {
    Title = "Omny Forever |cfff25f5c[LockedOut]|r", Dependencies = "OmnyForever", SavedVariables = "LockedOutDB",
  },
  OmnyForever_LootBoss = {
    Title = "Omny Forever |cff5fd38d[LootBoss]|r", Dependencies = "OmnyForever", SavedVariables = "LootBossDB",
  },
}
local SHARED = { Interface = "16001", Group = "OmnyForever", Category = "Omny Forever", IconTexture = ICON }
local CHECKED = { "Title", "Interface", "Group", "Category", "IconTexture", "Dependencies", "OptionalDeps", "SavedVariables",
  "SavedVariablesPerCharacter", "LoadOnDemand" }

local failed = 0
local function check(cond, msg)
  if cond then io.write("  ok   ", msg, "\n") else failed = failed + 1; io.write("  FAIL ", msg, "\n") end
end

local function exists(path)
  local f = io.open(path, "r")
  if f then f:close() end
  return f ~= nil
end

io.write("TOCs\n")
local folders = {}
for folder in pairs(EXPECTED) do folders[#folders + 1] = folder end
table.sort(folders)
for _, folder in ipairs(folders) do
  local fields, files = {}, {}
  for line in io.lines(folder .. "/" .. folder .. ".toc") do
    local key, value = line:match("^##%s*([%w%-]+):%s*(.-)%s*$")
    if key then fields[key] = value
    elseif line:match("%.lua%s*$") then files[#files + 1] = (line:gsub("\\", "/"):gsub("%s+$", "")) end
  end
  local want = {}
  for k, v in pairs(SHARED) do want[k] = v end
  for k, v in pairs(EXPECTED[folder]) do want[k] = v end
  for _, key in ipairs(CHECKED) do
    check(fields[key] == want[key], string.format("%s: %s = %s", folder, key, tostring(want[key])))
  end
  local missing = {}
  for _, f in ipairs(files) do if not exists(folder .. "/" .. f) then missing[#missing + 1] = f end end
  check(#files > 0 and #missing == 0, folder .. ": every listed file exists" ..
    (#missing > 0 and (" (missing: " .. table.concat(missing, ", ") .. ")") or ""))
end

io.write(string.format("\n%s\n", failed == 0 and "tocs passed" or (failed .. " failed")))
os.exit(failed == 0 and 0 or 1)
