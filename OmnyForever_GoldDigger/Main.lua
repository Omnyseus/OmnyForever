-- GoldDigger: wiring. GoldDiggerDB, the loot events, the Session and its
-- window, /gd.
local _, ns = ...

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("GoldDigger", "b8e04a")

-- A Loaded Module of Omny Forever with its Module Tab (UI/Tab.lua). No
-- Minimap Button tooltip section.
OmnyForever.RegisterModule({
  key = "GoldDigger", name = "GoldDigger", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build,
})

-- Session -----------------------------------------------------------------------

-- Set at login (open, below): the Sessions kept in GoldDiggerDB and the player's character
-- (a Session belongs to one character; "?" when the client gives no name).
local sessions, character

local function refresh()
  ns.SessionWindow.Refresh()
  ns.Tab.Refresh()
end

local function summary(s)
  local now = ns.Game.Now()
  return string.format("%s, Haul %s, Rate %s / h", ns.Format.Duration(ns.Session.RunningTime(s, now)),
    ns.Format.Money(ns.Session.Haul(s)), ns.Format.Money(ns.Session.Rate(s, now)))
end

-- The character's Session (running or paused), nil when it has none.
function App.Session()
  return sessions and sessions:Current(character)
end

-- The stopped Sessions of the account, oldest first.
function App.Saved()
  return sessions and sessions:Saved() or {}
end

function App.Start()
  if not sessions then return end
  local zone = ns.Game.Zone()
  if not sessions:Start(character, zone, ns.Game.Now()) then
    App.Print("A Session already exists. /gd stop ends it.")
    return
  end
  App.Print("Session started" .. (zone and (" in " .. zone) or "") .. ".")
  refresh()
end

function App.Pause()
  if not App.Session() then App.Print("No Session. /gd start begins one."); return end
  App.Print(sessions:Pause(character, ns.Game.Now()) and "Session paused." or "The Session is already paused.")
  refresh()
end

function App.Resume()
  if not App.Session() then App.Print("No Session. /gd start begins one."); return end
  App.Print(sessions:Resume(character, ns.Game.Now()) and "Session resumed." or "The Session is already running.")
  refresh()
end

-- The window's Pause / Resume button.
function App.TogglePause()
  local s = App.Session()
  if s and s.state == "paused" then App.Resume() else App.Pause() end
end

function App.Stop()
  local s = sessions and sessions:Stop(character, ns.Game.Now())
  if not s then App.Print("No Session. /gd start begins one."); return end
  App.Print("Session stopped and saved: " .. summary(s) .. ".")
  refresh()
end

-- Events ------------------------------------------------------------------------

-- What arrived since load, for /gd debug: per event its count, its last
-- arguments and whether any of them was secret; the last money message and
-- what it was read as.
local seen = {}
local lastMoney

local function note(event, ...)
  local parts, secret = {}, false
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if ns.Game.IsSecret(v) then parts[i], secret = "<secret>", true else parts[i] = tostring(v) end
  end
  local s = seen[event] or { count = 0 }
  s.count, s.args, s.secret = s.count + 1, table.concat(parts, ", "), secret
  seen[event] = s
end

-- Per account: the Sessions (Core/Sessions.lua) and the window's position
-- (UI/SessionWindow.lua). Opened once, at the first event of a load.
local function open()
  if sessions then return end
  if type(GoldDiggerDB) ~= "table" then GoldDiggerDB = {} end
  sessions = ns.Sessions.Open(GoldDiggerDB)
  character = ns.Game.Character() or "?"
end

local frame = CreateFrame("Frame")
local registered = ns.Game.Watch(frame)
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_LOGOUT")
local returned = false -- the first PLAYER_ENTERING_WORLD after load was handled
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    open()
    return
  end
  if event == "PLAYER_ENTERING_WORLD" then
    -- Once per load: a Session that was running when the character left goes
    -- on after a reload and is paused after anything else (a logout, a
    -- disconnect). Later loading screens change nothing.
    if not returned then
      returned = true
      open()
      local _, isReloadingUi = ...
      sessions:Return(character, isReloadingUi ~= true)
      refresh()
    end
    return
  end
  if event == "PLAYER_LOGOUT" then
    -- Fires before a reload too; which it was shows at the next PLAYER_ENTERING_WORLD.
    if sessions then sessions:Leave(character, ns.Game.Now()) end
    return
  end
  note(event, ...)
  if event == ns.Game.MONEY_EVENT then
    local message = ...
    local copper = ns.Game.LootedMoney(message)
    local counted = copper ~= nil and sessions ~= nil and sessions:AddMoney(character, copper)
    lastMoney = { copper = copper, counted = counted }
    if counted then refresh() end
  end
end)

-- /gd debug ---------------------------------------------------------------------

local SESSION_FIELDS = { "state", "character", "zone", "startedAt", "banked", "resumedAt", "leftAt", "stoppedAt", "money" }

local function debugDump()
  App.Print("debug")
  print("  character = " .. tostring(character) .. ", zone = " .. tostring(ns.Game.Zone()) .. ", now = " .. ns.Game.Now())
  for _, event in ipairs(ns.Game.EVENTS) do
    local s = seen[event]
    print(string.format("  %s = %s%s", event, registered[event] and "registered" or "NOT REGISTERED",
      s and string.format(", seen %dx, %s (last: %s)", s.count, s.secret and "SECRET" or "not secret", s.args)
        or ", not seen yet"))
  end
  local texts = ns.Game.MoneyTexts()
  print("  money texts = " .. table.concat(texts.own, " | ") .. " | " .. tostring(texts.gold) .. " | "
    .. tostring(texts.silver) .. " | " .. tostring(texts.copper))
  print("  last money message = " .. (lastMoney and string.format("%s, %s",
    lastMoney.copper and (lastMoney.copper .. " copper") or "not read as the player's own money",
    lastMoney.counted and "counted" or "not counted") or "none yet"))
  local s = App.Session()
  if s then
    local parts = {}
    for _, field in ipairs(SESSION_FIELDS) do
      if s[field] ~= nil then parts[#parts + 1] = field .. "=" .. tostring(s[field]) end
    end
    print("  Session = " .. table.concat(parts, ", "))
    print("    " .. summary(s))
  else
    print("  Session = none")
  end
  print("  saved Sessions = " .. #App.Saved())
end

-- Slash command -----------------------------------------------------------------

local COMMANDS = { start = App.Start, pause = App.Pause, resume = App.Resume, stop = App.Stop, debug = debugDump }

SLASH_GOLDDIGGER1 = "/gd"
SlashCmdList.GOLDDIGGER = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "" then OmnyForever.OpenHub("GoldDigger")
  elseif COMMANDS[cmd] then COMMANDS[cmd]()
  else App.Print("/gd - open the GoldDigger tab, /gd start | pause | resume | stop - the Session, /gd debug - loot event checks") end
end
