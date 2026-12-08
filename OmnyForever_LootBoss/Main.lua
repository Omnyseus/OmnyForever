-- LootBoss: wiring. LootBossDB, the Boss Book (Core/BossBook.lua) fed by
-- dungeon kills and arriving Reals, the Reminder (Core/Reminder.lua: the
-- Hint after a kill, the Alert 30 s later), the events it logs, /lootboss.
-- The Log (v0.1, exported from the Module Tab) collects what boss kills,
-- loot windows, Reals and Quest Flags look like on WoW Forever, but only
-- while Collecting ("Collect data", off by default); the events feed the
-- Boss Book either way.
local _, ns = ...

local Text, Game = ns.Text, ns.Game

local App = {}
ns.App = App

App.VERSION = "0.2.6"
App.Print = OmnyForever.Printer("LootBoss", "5fd38d")

OmnyForever.RegisterModule({
  key = "LootBoss", name = "LootBoss", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build, tooltip = ns.Tab.Tooltip,
})

-- The events handled (registered only where the client has them); all
-- but PLAYER_REGEN_ENABLED (the end of combat, for the Hint) are logged.
App.EVENTS = {
  "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED",
  "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "PLAYER_TARGET_CHANGED",
  "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED",
  "CHAT_MSG_LOOT", "CHAT_MSG_CURRENCY", "CHAT_MSG_MONEY", "CURRENCY_DISPLAY_UPDATE", "BAG_UPDATE_DELAYED",
}

-- Seconds after a kill / after closing a loot window before the Quest Flags are read again.
App.KILL_DELAY, App.LOOT_DELAY = 3, 1

-- The Real: the currency ID of the Tarnished Undermine Real.
App.REAL = 3469
-- Seconds after a loot window closed during which an arriving Real is still
-- taken as from that window's corpse.
App.REAL_GRACE = 5

local log -- the Log (Core/Log.lua), from login on
local pending = {} -- Lines logged before login

local function concat(a, b)
  local all = {}
  for _, f in ipairs(a) do all[#all + 1] = f end
  for _, f in ipairs(b or {}) do all[#all + 1] = f end
  return all
end

-- Adds a Log Line: tag and fields ({ key, value } pairs). Nothing while not
-- collecting (Lines from before login wait for the Log, which drops them then).
function App.Add(tag, fields)
  if log and not log:Collecting() then return end
  local line = Text.Line(Game.Stamp(), tag, fields, Game.IsSecret)
  if log then log:Add(line) else pending[#pending + 1] = line end
  ns.Tab.Refresh()
end

local function after(seconds, fn)
  if C_Timer and C_Timer.After then C_Timer.After(seconds, fn) else fn() end
end

-- Boss units ------------------------------------------------------------------------

-- The readable GUIDs of the current encounter's boss units ({ [guid] = true })
-- and the boss units logged already in it.
local bosses, loggedUnits = {}, {}

local function readBosses()
  for _, unit in ipairs(Game.BOSS_UNITS) do
    if Game.Exists(unit) then
      local guid = Game.GUID(unit)
      local key = unit .. "@" .. tostring(guid)
      if not loggedUnits[key] then
        loggedUnits[key] = true
        App.Add("BOSS_UNIT", Game.Unit(unit))
      end
      if guid then bosses[guid] = true end
    end
  end
end

local function checkBossCorpses(name)
  for guid in pairs(bosses) do
    local hasLoot, canLoot = Game.CanLoot(guid)
    App.Add("BOSS_CORPSE", { { "boss", name }, { "guid", guid }, { "hasLoot", hasLoot }, { "canLoot", canLoot } })
  end
end

-- Quest Flags ------------------------------------------------------------------------

local flags -- the Quest Flags last read (a set), nil before login

local function checkFlags(reason)
  local list = Game.CompletedQuests()
  if not list then return end
  local now = ns.Flags.Set(list)
  if flags then
    local added, removed = ns.Flags.Diff(flags, now)
    if #added > 0 or #removed > 0 then
      App.Add("FLAGS", { { "after", reason }, { "added", Text.Numbers(added, 80) }, { "removed", Text.Numbers(removed, 80) } })
    end
  end
  flags = now
end

-- Watched items (the Reals in the bags) -------------------------------------------------

local watched -- { [itemID] = { name, count } } last read, nil before login

local function checkWatched(reason)
  local now = Game.WatchedItems()
  if watched then
    local ids = {}
    for id in pairs(now) do ids[id] = true end
    for id in pairs(watched) do ids[id] = true end
    for id in pairs(ids) do
      local old, new = watched[id], now[id]
      local from, to = old and old.count or 0, new and new.count or 0
      if from ~= to then
        App.Add("WATCHED_ITEM", { { "item", id }, { "name", (new or old).name }, { "from", from }, { "to", to },
          { "after", reason } })
      end
    end
  end
  watched = now
end

-- Boss Book -----------------------------------------------------------------------------

local book -- the Boss Book (Core/BossBook.lua), from login on
local fold -- which dungeons the Bosses view shows expanded (Core/Fold.lua), from login on

-- The time in seconds (0 when the client does not say).
local function timeNow() return Game.Now() or 0 end

-- now and the seconds until the daily reset, for the Boss Book.
local function clock()
  return timeNow(), Game.SecondsToDailyReset()
end

-- The dungeon the player is in (a 5-player instance), nil elsewhere.
local function dungeon()
  local name, kind = Game.Instance()
  if kind == "party" then return name end
end

-- The Real slot's corpse in the loot window opened last: { npc = NPC ID
-- or nil, closedAt = time the window closed or nil }; nil when that window
-- held no Real.
local realSource

local function realLootOpened()
  local guid = Game.CurrencySource(App.REAL)
  realSource = guid and { npc = ns.BossBook.NpcID(guid) } or nil
end

local function realLootClosed()
  if realSource and not realSource.closedAt then realSource.closedAt = timeNow() end
end

-- The NPC ID the arriving Real comes from: the Real slot's corpse of the
-- loot window open now (or closed a moment ago), nil when unknown.
local function realNpc()
  local source = realSource
  if not source then return nil end
  if source.closedAt and timeNow() - source.closedAt > App.REAL_GRACE then return nil end
  return source.npc
end

-- Reminder ------------------------------------------------------------------------------

local reminder -- the Reminder (Core/Reminder.lua), from login on

-- The Alert's sound: the first SOUNDKIT key the client has.
App.ALERT_SOUNDS = { "RAID_WARNING", "READY_CHECK", "IG_PLAYER_INVITE" }

-- The banner and the Alert window as the Reminder has them now.
local function refreshAlert()
  ns.Hint.Refresh(reminder and reminder:Hinted() or {})
  ns.Alert.Refresh(reminder and reminder:Alert(timeNow()) or {})
end

-- The Hint for Bosses ({ { name }, … }) just hinted: a chat line each, and
-- the banner (which keeps every Boss hinted and not yet in the Alert).
local function hint(bosses)
  if #bosses == 0 then return end
  local real = Game.CurrencyLink(App.REAL) or "[Tarnished Undermine Real]"
  for _, boss in ipairs(bosses) do App.Print(ns.Reminder.HintText({ boss.name }, real)) end
  refreshAlert()
end

-- After a Boss left the Reminder (Real, No Real, Close, switched off): the
-- banner and the Alert as they are now.
local function reminderChanged()
  refreshAlert()
end

-- Time passes (the ticker): the Hint once out of combat (also when the end
-- of combat came without PLAYER_REGEN_ENABLED), Bosses joining (out of
-- combat) and leaving the Alert. Always asks the Reminder with the time now,
-- so timers firing late or out of order change nothing. Idle (nothing
-- pending, so the Alert is hidden): nothing, no client call.
local function remind()
  if not reminder or reminder:IsIdle() then return end
  local now, inCombat = timeNow(), Game.InCombat()
  if not inCombat then hint(reminder:OutOfCombat(now)) end
  if #reminder:Tick(now, inCombat) > 0 then Game.Sound(App.ALERT_SOUNDS) end
  refreshAlert()
end

-- A boss killed (ENCOUNTER_END with success 1): a Boss when in a party
-- instance; it becomes pending for the Reminder (which decides whether it
-- reminds: not for ✗, Paid Today or while switched off).
local function bossKilled(encounterID, name)
  if not book then return end
  local id, where = Game.Plain(encounterID, "number"), dungeon()
  if not (id and where) then return end
  book:Kill(id, Game.Plain(name, "string"), where, timeNow())
  local boss = book:Boss(id, clock())
  if reminder and boss then hint(reminder:Kill(boss, timeNow(), Game.InCombat())) end
  ns.Tab.Refresh()
end

-- CURRENCY_DISPLAY_UPDATE: a positive change of the Real is one arrival
-- (the Emperor's two at once too), credited to one Boss.
local function currencyChanged(currencyType, change)
  if not book or Game.Plain(currencyType, "number") ~= App.REAL then return end
  local amount = Game.Plain(change, "number")
  if not (amount and amount > 0) then return end
  -- realSource stays until the next loot window: a second arrival from the
  -- same corpse (should the Emperor's two come one by one) finds the same Boss.
  local id = book:Real(realNpc(), dungeon(), clock())
  if id and reminder then
    reminder:Real(id)
    reminderChanged()
  end
  ns.Tab.Refresh()
end

-- Session ------------------------------------------------------------------------------

local missingEvents = {}

local function startSession()
  if type(LootBossDB) ~= "table" then LootBossDB = {} end
  log = ns.Log.Open(LootBossDB)
  -- An unreadable character ("?") records no Paid Today rather than mixing characters.
  local character = Game.Character()
  book = ns.BossBook.Open(LootBossDB, character ~= "?" and character or nil)
  book:Seed()
  fold = ns.Fold.Open(LootBossDB)
  reminder = ns.Reminder.Open(LootBossDB)
  for _, line in ipairs(pending) do log:Add(line) end
  pending = {}
  App.Add("SESSION", concat({ { "addon", App.VERSION } }, concat(Game.Client(), Game.Player())))
  App.Add("WHERE", Game.Where())
  if #missingEvents > 0 then App.Add("EVENTS_MISSING", { { "events", table.concat(missingEvents, ",") } }) end
  for _, c in ipairs(Game.Currencies()) do
    if c.watched then App.Add("CURRENCY", { { "id", c.id }, { "name", c.name }, { "qty", c.quantity } }) end
  end
  checkWatched("login")
  for id, item in pairs(watched) do App.Add("WATCHED_ITEM", { { "item", id }, { "name", item.name }, { "count", item.count } }) end
  -- The Quest Flags since the last session of this character (the daily reset clears some).
  LootBossDB.flags = type(LootBossDB.flags) == "table" and LootBossDB.flags or {}
  local saved = LootBossDB.flags[Game.Character()]
  local list = Game.CompletedQuests()
  if list then
    if type(saved) == "table" then
      flags = ns.Flags.Set(saved)
      checkFlags("last session")
    else
      flags = ns.Flags.Set(list)
      App.Add("FLAGS_FIRST", { { "count", #list } })
    end
  else
    App.Add("FLAGS_UNKNOWN", {})
  end
end

local function endSession()
  if type(LootBossDB) == "table" and flags then
    LootBossDB.flags = type(LootBossDB.flags) == "table" and LootBossDB.flags or {}
    LootBossDB.flags[Game.Character()] = ns.Flags.List(flags)
  end
end

-- Events -------------------------------------------------------------------------------

local lastDeadTarget

local function lootOpened(event, ...)
  local count, slots = Game.LootSlots()
  App.Add(event, { { "autoLoot", (...) }, { "fromItem", select(2, ...) }, { "slots", count } })
  for _, fields in ipairs(slots) do
    local fromBoss = false
    for _, guid in ipairs(Game.LootSources(fields[1][2])) do if bosses[guid] then fromBoss = true end end
    App.Add("LOOT_SLOT", concat(fields, { { "fromBoss", fromBoss } }))
  end
  if Game.Exists("target") and Game.IsDead("target") then App.Add("LOOT_TARGET", Game.Unit("target")) end
  realLootOpened()
end

-- A loading screen or a new zone: a dungeon just entered shows expanded.
local function entered()
  if not fold then return end
  fold:Entered(dungeon())
  ns.Tab.Refresh()
end

local handlers = {
  PLAYER_LOGIN = startSession,
  PLAYER_LOGOUT = endSession,
  PLAYER_ENTERING_WORLD = function(isInitialLogin, isReload)
    App.Add("WHERE", concat({ { "login", isInitialLogin }, { "reload", isReload } }, Game.Where()))
    entered()
  end,
  ZONE_CHANGED_NEW_AREA = function()
    App.Add("WHERE", Game.Where())
    entered()
  end,
  PLAYER_REGEN_ENABLED = function()
    if reminder then hint(reminder:OutOfCombat(timeNow())) end
  end,
  ENCOUNTER_START = function(encounterID, name, difficultyID, groupSize)
    bosses, loggedUnits = {}, {}
    App.Add("ENCOUNTER_START", { { "id", encounterID }, { "name", name }, { "difficulty", difficultyID }, { "size", groupSize } })
    readBosses()
  end,
  INSTANCE_ENCOUNTER_ENGAGE_UNIT = readBosses,
  ENCOUNTER_END = function(encounterID, name, difficultyID, groupSize, success)
    App.Add("ENCOUNTER_END", concat({ { "id", encounterID }, { "name", name }, { "difficulty", difficultyID },
      { "size", groupSize }, { "success", success }, { "lootMethod", Game.LootMethod() } }, concat(Game.Player(), Game.Where())))
    readBosses()
    local killed = Game.Plain(success, "number") == 1
    if killed then bossKilled(encounterID, name) end
    local bossName = Game.Plain(name, "string") or "boss"
    if killed and App.Collecting() then
      App.Print(bossName .. " killed - logged (" .. App.Count() .. " lines). Loot it as usual.")
    end
    after(App.KILL_DELAY, function()
      checkFlags("kill " .. bossName)
      checkBossCorpses(bossName)
    end)
  end,
  BOSS_KILL = function(encounterID, name) App.Add("BOSS_KILL", { { "id", encounterID }, { "name", name } }) end,
  PLAYER_TARGET_CHANGED = function()
    if not (Game.Exists("target") and Game.IsDead("target")) then return end
    local guid = Game.GUID("target")
    if guid and guid == lastDeadTarget then return end
    lastDeadTarget = guid
    App.Add("TARGET_DEAD", Game.Unit("target"))
  end,
  LOOT_READY = function(autoLoot) App.Add("LOOT_READY", { { "autoLoot", autoLoot } }) end,
  LOOT_OPENED = function(...) lootOpened("LOOT_OPENED", ...) end,
  LOOT_SLOT_CLEARED = function(slot) App.Add("LOOT_SLOT_CLEARED", { { "slot", slot } }) end,
  LOOT_CLOSED = function()
    realLootClosed()
    App.Add("LOOT_CLOSED", {})
    after(App.LOOT_DELAY, function() checkFlags("loot") end)
  end,
  CHAT_MSG_LOOT = function(text) App.Add("CHAT_LOOT", { { "text", text } }) end,
  CHAT_MSG_CURRENCY = function(text) App.Add("CHAT_CURRENCY", { { "text", text } }) end,
  CHAT_MSG_MONEY = function(text) App.Add("CHAT_MONEY", { { "text", text } }) end,
  CURRENCY_DISPLAY_UPDATE = function(currencyType, quantity, change, gainSource, lostSource)
    if not Game.IsSecret(currencyType) and currencyType == nil then return end
    currencyChanged(currencyType, change)
    local name = not Game.IsSecret(currencyType) and Game.Currency(currencyType) or nil
    App.Add("CURRENCY_UPDATE", { { "id", currencyType }, { "name", name }, { "qty", quantity }, { "change", change },
      { "gain", gainSource }, { "lost", lostSource } })
  end,
  BAG_UPDATE_DELAYED = function() if watched then checkWatched("bags") end end,
}

local frame = CreateFrame("Frame")
for _, event in ipairs(App.EVENTS) do
  local ok = Game.EventValid(event) ~= false and pcall(frame.RegisterEvent, frame, event)
  if not ok then missingEvents[#missingEvents + 1] = event end
end
frame:SetScript("OnEvent", function(_, event, ...)
  local ok, err = pcall(handlers[event], ...)
  if not ok then
    App.Add("ERROR", { { "event", event }, { "error", tostring(err) } })
  end
end)

-- The Reminder's ticker: every TICK seconds (each distinct error of a
-- failing tick is logged once).
App.TICK = 0.5
local ticker, sinceTick, tickErrors = CreateFrame("Frame"), 0, {}
ticker:SetScript("OnUpdate", function(_, elapsed)
  sinceTick = sinceTick + (elapsed or 0)
  if sinceTick < App.TICK then return end
  sinceTick = 0
  local ok, err = pcall(remind)
  if not ok then
    err = tostring(err)
    if not tickErrors[err] then
      tickErrors[err] = true
      App.Add("ERROR", { { "event", "TICK" }, { "error", err } })
    end
  end
end)

-- The Module Tab's calls -------------------------------------------------------------------

function App.Count() return log and log:Count() or #pending end

-- Whether the Log collects ("Collect data", kept per account; off by default).
function App.Collecting() return log ~= nil and log:Collecting() end

-- Switches collecting on or off. A COLLECT Line marks where it started and
-- stopped, so an Export shows its gaps. The Log stays until Clear log.
function App.SetCollecting(on)
  if not log then return end
  if not on then App.Add("COLLECT", { { "on", false } }) end
  log:SetCollecting(on)
  if on then App.Add("COLLECT", concat({ { "on", true } }, concat(Game.Player(), Game.Where()))) end
  ns.Tab.Refresh()
end

function App.First() return log and log:First() end

-- The Export: a header Line, then the Log.
function App.ExportText()
  if not log then return "" end
  local header = Text.Line(Game.Stamp(), "EXPORT", concat({ { "addon", App.VERSION }, { "lines", log:Count() } },
    concat(Game.Client(), Game.Player())), Game.IsSecret)
  return log:Export({ header })
end

-- The Boss Book's answers for the Module Tab and the tooltip (empty before login).

-- The Bosses per dungeon (BossBook Dungeons).
function App.Dungeons() return book and book:Dungeons(clock()) or {} end

-- The lines of the Bosses view: per dungeon its header ({ header, expanded })
-- and, while it is expanded, its Bosses ({ boss }) (Fold Lines).
function App.BossLines() return fold and fold:Lines(App.Dungeons()) or {} end

-- The Module Tab opens: the dungeon the player is in shows expanded.
function App.TabShown()
  if fold then fold:Opened(dungeon()) end
end

-- A click on a dungeon's header: expands or collapses it (kept per account).
function App.ToggleDungeon(name)
  if fold then fold:Toggle(name) end
  ns.Tab.Refresh()
end

-- Marks Boss id "no" (unless it is already) and takes it out of the Reminder.
local function markNo(id)
  local boss = book and book:Boss(id, clock())
  if boss and boss.status ~= "no" then book:Toggle(id) end
  if reminder then
    reminder:NoReal(id)
    reminderChanged()
  end
  ns.Tab.Refresh()
end

-- "No Real from this boss" in the Alert.
App.NoReal = markNo

-- The Real pill: marks Boss id "no", or puts a "no" Boss back (BossBook Toggle).
function App.Toggle(id)
  local boss = book and book:Boss(id, clock())
  if boss and boss.status == "no" then
    book:Toggle(id)
    ns.Tab.Refresh()
  else
    markNo(id)
  end
end

-- The "x" of Boss id's line in the banner: that kill is silenced (no Alert for it).
function App.DismissHint(id)
  if reminder then reminder:Dismiss(id) end
  reminderChanged()
end

-- Close in the Alert: the Bosses in it are silenced (kills not in it yet stay).
function App.CloseReminder()
  if reminder then reminder:Close() end
  reminderChanged()
end

-- Whether the Reminder is switched on (per account, on by default).
function App.ReminderOn() return reminder == nil or reminder:IsOn() end

-- Switches the Reminder on or off (off hides the banner and the Alert at once).
function App.SetReminder(on)
  if reminder then reminder:SetOn(on) end
  reminderChanged()
  ns.Tab.Refresh()
end

function App.RealsToday() return book and book:RealsToday(clock()) or 0 end

-- The dungeon the player is in and its open Bosses; nil outside a dungeon.
function App.OpenHere()
  local where = dungeon()
  if book and where then return where, book:OpenIn(where, clock()) end
end

-- The Module Tab's view, "Bosses" or "Log" (the last choice kept per
-- account); always "Bosses" while not collecting.
function App.View()
  return App.Collecting() and type(LootBossDB) == "table" and LootBossDB.view == "Log" and "Log" or "Bosses"
end

function App.SetView(view)
  if type(LootBossDB) == "table" then LootBossDB.view = view end
end

function App.Clear()
  if log then log:Clear() end
  ns.Tab.Refresh()
end

-- A NOTE Line with the player's own words (only while collecting).
function App.Note(text)
  text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" or not App.Collecting() then return false end
  App.Add("NOTE", { { "char", Game.Character() }, { "text", text } })
  return true
end

-- /lootboss ------------------------------------------------------------------------------

SLASH_LOOTBOSS1, SLASH_LOOTBOSS2 = "/lootboss", "/lboss"
SlashCmdList.LOOTBOSS = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then OmnyForever.OpenHub("LootBoss")
  elseif cmd == "note" then
    if not App.Collecting() then
      App.Print("collecting is off - turn on \"Collect data\" in the LootBoss tab to log notes.")
    elseif App.Note(rest) then App.Print("note logged.")
    else App.Print("/lootboss note <text>") end
  else
    App.Print("/lootboss - open the LootBoss tab, /lootboss note <text> - add a note to the log (while collecting)")
  end
end
