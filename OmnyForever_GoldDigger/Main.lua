-- GoldDigger: wiring. GoldDiggerDB, the loot events, the Session and its
-- window, the Ledger, /gd.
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

-- Ledger ------------------------------------------------------------------------

-- Set at login (open, below): the Ledger kept in GoldDiggerDB.ledger.
local ledger
local SETTLE = 3 -- seconds after entering the world until the gold is read once more

-- Today as the Ledger's day number, nil when the client gives no date.
local function today()
  local year, month, day = ns.Game.Today()
  return year and ns.Ledger.Day(year, month, day)
end

-- What the client says now: the character's name, the day and its gold
-- (`copper`; nil and `why` when it cannot be read).
local function readGold()
  local copper, why = ns.Game.Gold()
  return { name = ns.Game.Character(), day = today(), copper = copper, why = why }
end

-- Notes the character's gold of today in the Ledger. Nothing is stored when
-- the gold is secret or the client names no character or no date. `unsure`:
-- right after entering the world the client may not know the gold yet and
-- say 0; such a 0 is not believed (the read after SETTLE is).
local function recordGold(unsure)
  if not ledger then return end
  local g = readGold()
  if not (g.name and g.day and g.copper) or (unsure and g.copper == 0) then return end
  if ledger:Record(g.name, g.day, g.copper) then ns.Tab.Refresh() end
end

-- What the tab's Ledger shows: { total, characters (Ledger:Characters) };
-- nil before login.
function App.Ledger()
  return ledger and { total = ledger:Total(), characters = ledger:Characters() }
end

-- The account's change over the last `days` days (1 = today); nil before
-- login and when the client gives no date.
function App.Change(days)
  local day = ledger and today()
  return day and ledger:Change(day, days)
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

-- Per account: the Sessions (Core/Sessions.lua), the Ledger (Core/Ledger.lua)
-- and the window's position (UI/SessionWindow.lua). Opened once, at the first event of a load.
local function open()
  if sessions then return end
  if type(GoldDiggerDB) ~= "table" then GoldDiggerDB = {} end
  sessions = ns.Sessions.Open(GoldDiggerDB)
  ledger = ns.Ledger.Open(GoldDiggerDB)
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
    end
    -- At login, and again after every loading screen.
    recordGold(true)
    ns.Game.After(SETTLE, function() recordGold() end)
    refresh()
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
  elseif event == ns.Game.GOLD_EVENT then
    recordGold()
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
  if ledger then
    local g = readGold()
    print(string.format("  Ledger: gold = %s, character = %s, day = %s", g.copper and (g.copper .. " copper")
      or ("NOT READ (" .. tostring(g.why) .. ")"), tostring(g.name), tostring(g.day)))
    local recorded = g.name and ledger:Gold(g.name)
    print(string.format("  Ledger: recorded for the character = %s, total = %s, characters = %d",
      recorded and (recorded .. " copper") or "nothing", ns.Format.Money(ledger:Total()), #ledger:Characters()))
  end
end

-- Slash command -----------------------------------------------------------------

local COMMANDS = { start = App.Start, pause = App.Pause, resume = App.Resume, stop = App.Stop, debug = debugDump }

SLASH_GOLDDIGGER1 = "/gd"
SlashCmdList.GOLDDIGGER = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "" then OmnyForever.OpenHub("GoldDigger")
  elseif COMMANDS[cmd] then COMMANDS[cmd]()
  else App.Print("/gd - open the GoldDigger tab, /gd start | pause | resume | stop - the Session, /gd debug - loot event and Ledger checks") end
end
