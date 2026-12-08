-- NeedyGreedy: wiring. NeedyGreedyDB, the loot history events, the Board, the History, /ng.
local _, ns = ...

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("NeedyGreedy", "ffd24a")

-- A Loaded Module of Omny Forever with its Module Tab (UI/Tab.lua). No Minimap
-- Button tooltip section: the game already reports Winners.
OmnyForever.RegisterModule({
  key = "NeedyGreedy", name = "NeedyGreedy", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build,
})

-- Board -------------------------------------------------------------------------

-- Seconds the Board stays open after the last Drop ended: the one place the
-- close delay comes from, the setting of the Module Tab (per account,
-- NeedyGreedyDB.closeDelay), 0 to 60, 10 when not set.
function App.CloseDelay()
  return ns.BoardTiming.CloseDelay(type(NeedyGreedyDB) == "table" and NeedyGreedyDB.closeDelay or nil)
end

-- Sets the close delay (kept as CloseDelay reads it); the Board follows at once.
function App.SetCloseDelay(seconds)
  if type(NeedyGreedyDB) ~= "table" then return end
  NeedyGreedyDB.closeDelay = ns.BoardTiming.CloseDelay(seconds)
end

App.boardTiming = ns.BoardTiming.New(App.CloseDelay)
ns.Board.Init(App.boardTiming)

-- Events -------------------------------------------------------------------------

-- What arrived since load, for /ng debug: per event its count and last
-- arguments; the Drops the player may roll on, by rollID.
local seen, ownDrops = {}, {}

local function argsText(...)
  local parts = {}
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    parts[i] = ns.LootHistory.IsSecret(v) and ns.Drop.SECRET or tostring(v)
  end
  return table.concat(parts, ", ")
end

-- The Drops the player may roll on as the Board timing reads them:
-- { [rollID] = { itemLink, timeLeft } }.
local function ownDropInfos()
  local infos = {}
  for rollID in pairs(ownDrops) do
    local link, timeLeft = ns.LootHistory.OwnDrop(rollID)
    infos[rollID] = { itemLink = link, timeLeft = timeLeft }
  end
  return infos
end

-- Reads the loot history and the Drops the player may roll on again, shows
-- the Board as the Board timing says and stores the finished Drops in the
-- History (from login on, once NeedyGreedyDB is there), which the Module Tab
-- shows when open.
local function refresh()
  local drops = ns.LootHistory.Drops()
  App.boardTiming:Read(drops, ownDropInfos(), ns.Game.Now())
  ns.Board.Refresh()
  if App.history then
    local before = #App.history:Drops()
    App.history:Read(drops, { now = ns.Game.Time(), character = ns.Game.Character() })
    if #App.history:Drops() ~= before then ns.Tab.Refresh() end
  end
end

-- Module Tab ---------------------------------------------------------------------------

-- The view the Module Tab shows, "History" or "Stats": the last one chosen,
-- per account (NeedyGreedyDB.view), "History" when none was.
function App.View()
  return type(NeedyGreedyDB) == "table" and NeedyGreedyDB.view == "Stats" and "Stats" or "History"
end

function App.SetView(view)
  if type(NeedyGreedyDB) ~= "table" then return end
  NeedyGreedyDB.view = view == "Stats" and "Stats" or "History"
end

-- The stored Drops (oldest first), none before login.
function App.Drops()
  return App.history and App.history:Drops() or {}
end

-- Clear History (the Module Tab asks first).
function App.ClearHistory()
  if App.history then App.history:Clear() end
end

local frame = CreateFrame("Frame")
local registered = ns.LootHistory.Watch(frame)
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    -- Per account: the Board's position (UI/Board.lua), the close delay, the
    -- Module Tab's view, the History (Core/History.lua) and the Pinned
    -- Players (Core/Pins.lua).
    if type(NeedyGreedyDB) ~= "table" then NeedyGreedyDB = {} end
    App.history = ns.History.Open(NeedyGreedyDB)
    -- The own characters (those of the History and this one) are pinned the first time they show up.
    App.pins = ns.Pins.Open(NeedyGreedyDB)
    App.pins:AutoPin(ns.Pins.OwnCharacters(App.history:Drops(), ns.Game.Character()))
    -- The Drops already in the loot history (e.g. after a reload) do not open
    -- the Board; the finished ones the History does not have yet are stored (catch-up).
    refresh()
    return
  end
  if event == "PLAYER_ENTERING_WORLD" then
    -- A fresh login (not a reload or a loading screen): the game's loot history may have started over.
    local isInitialLogin = ...
    if isInitialLogin == true and App.history then App.history:FreshLogin(ns.LootHistory.Drops()) end
    return
  end
  local s = seen[event] or { count = 0 }
  s.count, s.args = s.count + 1, argsText(...)
  seen[event] = s
  local rollID = ...
  if ns.LootHistory.IsSecret(rollID) then rollID = nil end
  if event == "START_LOOT_ROLL" and rollID then ownDrops[rollID] = true
  elseif event == "CANCEL_LOOT_ROLL" and rollID then ownDrops[rollID] = nil
  elseif event == "CANCEL_ALL_LOOT_ROLLS" then ownDrops = {} end
  refresh()
end)

-- /ng debug -------------------------------------------------------------------------

-- "Need: Bob/WARRIOR 50*, Ann/MAGE 10 | Waiting: Cid/ROGUE" (* = Winner).
local function picksText(d)
  local groups = {}
  for _, group in ipairs(d.groups) do
    local players = {}
    for _, p in ipairs(group.players) do
      players[#players + 1] = p.name .. "/" .. tostring(p.class) .. (p.roll and (" " .. p.roll) or "")
        .. (p.isWinner and "*" or "")
    end
    groups[#groups + 1] = group.pick .. ": " .. table.concat(players, ", ")
  end
  return #groups > 0 and table.concat(groups, " | ") or "no players"
end

local function resultText(d)
  if d.winner then return "Winner " .. d.winner.name end
  if d.allPassed then return "All Passed" end
  return "running"
end

local function debugDump()
  App.Print("debug")
  for _, row in ipairs(ns.LootHistory.DebugRows()) do print("  " .. row[1] .. " = " .. row[2]) end
  for _, event in ipairs(ns.LootHistory.EVENTS) do
    local s = seen[event]
    print(string.format("  %s = %s%s", event, registered[event] and "registered" or "NOT REGISTERED",
      s and string.format(", seen %dx (last: %s)", s.count, s.args) or ", not seen yet"))
  end
  local rollIDs = {}
  for rollID in pairs(ownDrops) do rollIDs[#rollIDs + 1] = rollID end
  table.sort(rollIDs)
  print("  Drops you may roll on = " .. (#rollIDs > 0 and #rollIDs or "none"))
  for _, rollID in ipairs(rollIDs) do
    local link, timeLeft = ns.LootHistory.OwnDrop(rollID)
    print(string.format("    rollID %s: %s, %s s left", tostring(rollID), tostring(link), tostring(timeLeft)))
  end
  local drops = ns.LootHistory.Drops()
  print("  Drops = " .. (#drops > 0 and #drops or "none"))
  for _, d in ipairs(drops) do
    print(string.format("    %s %s - boss %s, zone %s - %s%s", d.key, d.itemLink, tostring(d.boss), tostring(d.zone),
      resultText(d), d.finished and " (finished)" or ""))
    print("      " .. picksText(d))
  end
  local history = App.history and App.history:Drops() or {}
  local last = history[#history]
  print("  History = " .. #history .. " Drops stored" .. (last and string.format(" (last: %s %s, zone %s, %s)",
    last.key, tostring(last.itemLink), tostring(last.zone), tostring(last.character)) or ""))
end

-- Slash command -------------------------------------------------------------------

SLASH_NEEDYGREEDY1 = "/ng"
SlashCmdList.NEEDYGREEDY = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "" then OmnyForever.OpenHub("NeedyGreedy")
  elseif cmd == "debug" then debugDump()
  else App.Print("/ng - open the NeedyGreedy tab, /ng debug - loot history checks") end
end
