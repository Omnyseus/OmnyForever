-- Arcade: wiring. OmnyArcadeDB, the player's Session and the Training Dummy's,
-- the AddOn messages, the lobby, the Stats, sounds and emotes, /oa.
-- (/arcade is Polestar Arcade's, so Omny Arcade uses /oa and /omnyarcade.)
local _, ns = ...

local Rules, Session, Practice, Protocol = ns.Rules, ns.Session, ns.Practice, ns.Protocol
local Game, Comm = ns.Game, ns.Comm

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("Arcade", "b98cf5")

OmnyForever.RegisterModule({ key = "Arcade", name = "Arcade", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build })

App.lobby = ns.Lobby.New()

-- Settings (OmnyArcadeDB.settings, per account) -------------------------------------------------

local DEFAULTS = { dnd = false, sounds = true, emotes = false }

function App.Setting(key)
  local s = type(OmnyArcadeDB) == "table" and type(OmnyArcadeDB.settings) == "table" and OmnyArcadeDB.settings
  if s and s[key] ~= nil then return s[key] == true end
  return DEFAULTS[key]
end

function App.SetSetting(key, on)
  if type(OmnyArcadeDB) ~= "table" then return end
  if type(OmnyArcadeDB.settings) ~= "table" then OmnyArcadeDB.settings = {} end
  OmnyArcadeDB.settings[key] = on == true
end

function App.Sound(what)
  if App.Setting("sounds") then Game.Sound(what) end
end

-- Texts -------------------------------------------------------------------------------------

local short = ns.Style.Short
local FINISH_FIRST = "Finish or close the current Duel first."

local DECLINED = {
  declined = "%s declined.", busy = "%s is busy right now.", dnd = "%s does not want to be disturbed.",
  combat = "%s is in combat.", instance = "%s is in an instance.", timeout = "%s did not answer.",
  wait = "%s asked you to wait a minute before the next Challenge.",
  version = "%s has another Omny Arcade version: both need the same one.",
  noanswer = "No answer from %s (offline, or no Omny Arcade?).",
}

-- A typed name as the game writes it: "un  ravell" -> "Un Ravell" (each
-- word capitalised, single spaces; a "-Realm" dropped: Forever has none).
local function properName(name)
  local words = {}
  for word in ((name or ""):match("^([^%-]*)") or ""):gmatch("%S+") do
    words[#words + 1] = word:sub(1, 1):upper() .. word:sub(2)
  end
  return table.concat(words, " ")
end

-- Sessions ------------------------------------------------------------------------------------

local bot, dummy -- the Training Dummy's Session and its driver (Practice)

local function busyReason()
  if App.Setting("dnd") then return "dnd" end
  if Game.InCombat() then return "combat" end
  if Game.InInstance() then return "instance" end
end

-- The local line between the player and the Training Dummy: a short delay
-- as a whisper would have, and like whispers strictly in sending order
-- (C_Timer does not keep the order of timers that fall due together).
local line = {} -- { at, target, from, text }, oldest first

local function later(target, from, text)
  line[#line + 1] = { at = Game.Now() + 0.15, target = target, from = from, text = text }
end

local function deliverLine()
  while line[1] and line[1].at <= Game.Now() do
    local m = table.remove(line, 1)
    if m.target then m.target:Receive(m.from, m.text) end
  end
end

local function sendFromPlayer(target, text)
  if target == Practice.BOT then
    later(bot, App.me, text)
  else
    Comm.Whisper(target, text)
  end
end

local function refreshAll()
  ns.Duel.Refresh()
  ns.Popup.Refresh()
  ns.Tab.Refresh()
end

local function onEnded(data)
  local practice = data.opponent == Practice.BOT
  if data.result == "win" then App.Sound("win") elseif data.result == "loss" then App.Sound("loss") end
  if practice then return end
  if App.stats then
    App.stats:Record({ result = data.result, opponent = data.opponent, myClass = data.myClass,
      theirClass = data.theirClass, rounds = data.rounds, time = Game.Time() })
  end
  if App.Setting("emotes") then
    if data.result == "win" then Game.Emote("CHEER") elseif data.result == "loss" then Game.Emote("BOW") end
  end
end

local function notify(kind, data)
  if kind == "challenged" then
    ns.Popup.Refresh()
  elseif kind == "declined" then
    App.Print(string.format(DECLINED[data.reason] or "%s declined.", short(data.from)))
  elseif kind == "challengeGone" and data.reason == "cancelled" then
    App.Print(short(data.from) .. " withdrew the Challenge.")
  elseif kind == "theyLocked" then
    if App.session.phase == "round" and not App.session.mine.lock then App.Sound("lock") end
  elseif kind == "started" then
    ns.Duel.Show()
  elseif kind == "revealed" then
    App.Sound("reveal")
    -- Someone was stunned (a stun also makes them immune; Vanish does not).
    local after = App.session.duel
    for seat = 1, 2 do
      if after and after.players[seat].stunImmune and not data.before.players[seat].stunImmune then App.Sound("stun") break end
    end
  elseif kind == "ended" then
    onEnded(data)
  end
  refreshAll()
end

local function newPlayerSession()
  App.me = Game.Me()
  App.session = Session.New({
    me = App.me, send = sendFromPlayer, now = Game.Now, random = Game.Random,
    busyReason = busyReason, notify = notify,
    defaultClass = Rules.IsClass(Game.Class()) and Game.Class() or "WARRIOR",
  })
end

-- Practice vs Bot: a fresh Training Dummy, challenged at once.
function App.Practice()
  local s = App.session
  if not s:IsFree() then
    App.Print(FINISH_FIRST)
    return
  end
  bot = Session.New({
    me = Practice.BOT, now = Game.Now, random = Game.Random,
    send = function(_, text) later(App.session, Practice.BOT, text) end,
  })
  dummy = Practice.New(bot, Game.Random)
  s:Challenge(Practice.BOT)
end

-- Challenges a player by name. true when sent.
function App.Challenge(name)
  name = properName(name)
  if name == "" then return false end
  local ok, why = App.session:Challenge(name)
  if ok then
    if App.session.phase == "challenging" then App.Print("Challenge sent to " .. short(name) .. ".") end
  elseif why == "busy" then
    App.Print(FINISH_FIRST)
  elseif why == "self" then
    App.Print("You cannot challenge yourself (try /oa ping to test the line).")
  end
  return ok
end

function App.AcceptChallenge()
  if not App.session:AcceptChallenge() then App.Print(FINISH_FIRST) end
end

function App.Rematch()
  local s = App.session
  if s.opponent == Practice.BOT then return App.Practice() end
  s:Rematch()
end

-- After the Duel window closed: a waiting Challenge shows in the popup.
function App.AfterClose() refreshAll() end

-- Lobby: asks the party or raid who has Omny Arcade (at most every 3 s).
local lastAsk = -100
function App.AskGroup()
  local now = Game.Now()
  if now - lastAsk < 3 then return end
  lastAsk = now
  if Comm.Group(Protocol.Encode("PING")) then App.lobby:Asked(now) end
end

local function myStatus()
  local s = App.session
  if s and (s:InDuel() or s.phase == "challenging") then return "busy" end
  if App.Setting("dnd") then return "dnd" end
  return "ready"
end

-- /oa ping: the time a ping went to each name.
local pings = {}

local function onMessage(channel, from, text)
  local msg = Protocol.Decode(text)
  if not msg then return end
  if msg.type == "PING" then
    if Session.SameName(from, App.me) and channel ~= "WHISPER" then return end -- our own group ping
    Comm.Whisper(from, Protocol.Encode("PONG", myStatus()))
  elseif msg.type == "PONG" then
    local now = Game.Now()
    App.lobby:Heard(from, msg.fields[1], msg.version, now)
    if pings[from] then
      App.Print(string.format("Pong from %s after %.2f s (status %s, version %s).", short(from), now - pings[from],
        tostring(msg.fields[1]), tostring(msg.version)))
      pings[from] = nil
    end
    ns.Tab.Refresh()
  elseif channel == "WHISPER" then
    App.session:Receive(from, text)
  end
end

-- Events and timers -----------------------------------------------------------------------------

local ticker = CreateFrame("Frame")
local elapsed = 0
ticker:SetScript("OnUpdate", function(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.2 or not App.session then return end
  elapsed = 0
  deliverLine()
  App.session:Tick()
  if bot then
    bot:Tick()
    dummy:Tick(Game.Now())
  end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    -- Per account: settings, Stats, the Duel window's and the popup's positions.
    if type(OmnyArcadeDB) ~= "table" then OmnyArcadeDB = {} end
    App.stats = ns.Stats.Open(OmnyArcadeDB)
    newPlayerSession()
    Comm.Init(onMessage)
  elseif event == "PLAYER_LOGOUT" then
    -- A reload or logout ends a running Duel without a result and answers
    -- what waits for an answer.
    local s = App.session
    if not s then return end
    if s:InDuel() then s:CallOff("left") end
    s:CancelChallenge()
    s:DeclineChallenge("declined")
  elseif event == "GROUP_ROSTER_UPDATE" then
    ns.Tab.Refresh()
  end
end)

-- /oa debug -----------------------------------------------------------------------------------------

local function debugDump()
  App.Print("debug")
  print("  prefix " .. Protocol.PREFIX .. " registered = " .. tostring(Comm.registered) .. ", protocol version " .. Protocol.VERSION)
  local s = App.session
  print(string.format("  me = %s, phase = %s, opponent = %s, seat = %s, round = %s", tostring(App.me), s.phase,
    tostring(s.opponent), tostring(s.seat), tostring(s.round)))
  print(string.format("  busy reason = %s, in group = %s", tostring((busyReason())), tostring(Game.InGroup())))
  local sounds = {}
  for what, key in pairs(Game.SOUNDS) do
    sounds[#sounds + 1] = what .. "=" .. (Game.SoundKey(what) or (key[1] .. " (missing)"))
  end
  table.sort(sounds)
  print("  sounds: " .. table.concat(sounds, ", "))
  print("  emotes possible = " .. tostring(Game.CanEmote()))
  print("  last messages (newest first):")
  for _, line in ipairs(Comm.log) do print("    " .. line) end
end

local HELP = "/oa - open the Arcade tab, /oa duel [name] - challenge a player (or your target), "
  .. "/oa practice - Practice vs Bot, /oa show - show the Duel window, /oa ping [name] - test the line (yourself by default), "
  .. "/oa debug - checks"

SLASH_OMNYARCADE1 = "/oa"
SLASH_OMNYARCADE2 = "/omnyarcade"
SlashCmdList.OMNYARCADE = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then OmnyForever.OpenHub("Arcade")
  elseif cmd == "duel" then
    local name = rest ~= "" and rest or Game.TargetPlayer()
    if not name then App.Print("/oa duel <name>, or target a player first.") return end
    App.Challenge(name)
  elseif cmd == "practice" then App.Practice()
  elseif cmd == "show" then
    if App.session.phase == "idle" or App.session.phase == "challenging" then App.Print("No Duel to show.")
    else ns.Duel.Show() end
  elseif cmd == "ping" then
    local name = rest ~= "" and properName(rest) or App.me
    pings[name] = Game.Now()
    Comm.Whisper(name, Protocol.Encode("PING"))
    App.Print("Ping sent to " .. short(name) .. "...")
    Game.After(5, function()
      if pings[name] then
        pings[name] = nil
        App.Print("No pong from " .. short(name) .. " within 5 s.")
      end
    end)
  elseif cmd == "debug" then debugDump()
  else App.Print(HELP) end
end
