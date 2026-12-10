-- GoldDigger: wiring. GoldDiggerDB, the loot events (money and items, each
-- item with its Item Value from the vendor and the auction house price), the
-- Session and its window, the Ledger, /gd.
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

-- The same in the order the tab's headers chose (Sessions:Sorted), and that
-- order: what they are sorted by ("date", "haul", "rate") and whether reversed.
function App.Sorted()
  return sessions and sessions:Sorted() or {}
end

function App.Sort()
  if sessions then return sessions:Sort() end
  return "date", false
end

-- A click on the tab's header `by`: sorts by it, or turns the order round.
function App.SortBy(by)
  if not sessions then return end
  sessions:SortBy(by)
  ns.Tab.Refresh()
end

-- The Hauls of the saved Sessions added up (copper).
function App.TotalHaul()
  return sessions and sessions:TotalHaul() or 0
end

-- The best saved Session of the account and its Rate (Sessions:Best), nothing when there is none.
function App.Best()
  if sessions then return sessions:Best() end
end

-- Deletes the saved Session `session` (one of App.Sorted), for good.
function App.Delete(session)
  if sessions and sessions:Delete(session) then refresh() end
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

-- Whether the Session window is the compact bar (D3) instead of the normal
-- window; kept per account in GoldDiggerDB.compact (anything but true is normal).
function App.Compact()
  return type(GoldDiggerDB) == "table" and GoldDiggerDB.compact == true
end

-- Switches the Session window between normal and compact (a right-click on
-- its title bar or bar, /gd compact); returns whether it is compact now.
function App.ToggleCompact()
  if type(GoldDiggerDB) ~= "table" then return false end
  GoldDiggerDB.compact = not App.Compact()
  ns.SessionWindow.Refresh()
  return GoldDiggerDB.compact
end

-- /gd compact: the same, said in chat (the window may not be shown).
local function toggleCompact()
  App.Print(App.ToggleCompact() and "Session window: compact (right-click it for the normal window)."
    or "Session window: normal (right-click its title bar for the compact bar).")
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

-- What the tab's Ledger shows: { total, characters (Ledger:Characters),
-- current (the logged-in character, under the name the Ledger keeps it as;
-- nil when the client gives none), days (Ledger:DailyChanges over the last
-- `days` days, today last; nil when the client gives no date) }; nil before
-- login.
function App.Ledger(days)
  if not ledger then return nil end
  local day = today()
  return { total = ledger:Total(), characters = ledger:Characters(), current = (ns.Game.Character()),
    days = day and ledger:DailyChanges(day, days) }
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
-- the last item message of the player's own and what each was read as.
local seen = {}
local lastMoney, lastItem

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

-- Looted items -----------------------------------------------------------------

-- The IDs of the items some Session holds without a value, because the
-- client did not know the item when it was looted: { [id] = true }.
local waiting = {}

-- The prices of item `id` for Core/ItemValue.lua: what the client knows of it
-- (Game.ItemPrices: nil and why while it cannot say yet) plus its auction
-- house price, when Auctionator has one (third result: why it has none).
local function itemPrices(id)
  local prices, noPrice = ns.Game.ItemPrices(id)
  local noAuction
  if prices then prices.auction, noAuction = ns.Auction.Price(id) end
  return prices, noPrice, noAuction
end

-- Values what the Sessions hold of item `id` without a value, if the client
-- knows the item by now (asking makes it load it). An item the client never
-- comes to know keeps waiting, at 0, and is asked for again at every load.
local function valueWaiting(id)
  if not (sessions and waiting[id]) then return end
  local prices, noPrice, noAuction = itemPrices(id)
  if not prices then return end
  waiting[id] = nil
  -- /gd debug shows the prices of the last item also when it was valued late.
  if lastItem and lastItem.id == id and not lastItem.prices then
    lastItem.prices, lastItem.noPrice, lastItem.noAuction = prices, noPrice, noAuction
    lastItem.value, lastItem.source = ns.ItemValue.Of(prices, lastItem.count)
  end
  if sessions:Value(id, prices) then refresh() end
end

-- An item message arrived. Counted is the player's own loot only ("loot":
-- enemies, chests, herbs, ore, skinning), in a running Session; not what the
-- client calls pushed (quest rewards, bought items) or created (crafted).
-- Returns what was read and done, for /gd debug: { kind, link, id, count,
-- value, source, prices (as valued: vendor, auction, bind), noPrice (why
-- the client gave no vendor price), noAuction (why there is no auction
-- price), counted, why (it was not counted) }; nil when the message is no
-- item of the player's own.
local function lootItem(message)
  local read = ns.Game.LootedItem(message)
  if not read then return nil end
  local prices
  if read.id then
    prices, read.noPrice, read.noAuction = itemPrices(read.id)
    if prices then read.value, read.source = ns.ItemValue.Of(prices, read.count) end
  end
  read.prices = prices
  local s = App.Session()
  if read.kind ~= "loot" then read.why = "no loot (" .. tostring(read.kind) .. ")"
  elseif not read.id then read.why = "no item ID in the message"
  elseif not s then read.why = "no Session"
  elseif s.state ~= "running" then read.why = "Session " .. s.state
  elseif not sessions:AddItem(character, read, prices, ns.Game.Now()) then read.why = "no count"
  else
    read.counted = true
    -- The client knows the item now: also value what waited of it (a client
    -- that never sends ITEM_INFO_EVENT).
    if prices then valueWaiting(read.id) else waiting[read.id] = true end
    refresh()
  end
  return read
end

-- Per account: the Sessions (Core/Sessions.lua), the Ledger (Core/Ledger.lua)
-- and the window's position (UI/SessionWindow.lua). Opened once, at the first event of a load.
local function open()
  if sessions then return end
  if type(GoldDiggerDB) ~= "table" then GoldDiggerDB = {} end
  sessions = ns.Sessions.Open(GoldDiggerDB)
  ledger = ns.Ledger.Open(GoldDiggerDB)
  local name, firstName = ns.Game.Character()
  character = name or "?"
  -- Up to 0.5.0 a character was kept under its first name alone.
  if name and firstName then
    sessions:Rename(firstName, name)
    ledger:Rename(firstName, name)
  end
  -- Items looted before the client knew them: ask again.
  waiting = sessions:Pending()
  for id in pairs(waiting) do valueWaiting(id) end
end

local frame = CreateFrame("Frame")
local registered = ns.Game.Watch(frame)
local itemInfoRegistered = ns.Game.Register(frame, ns.Game.ITEM_INFO_EVENT)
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
  if event == ns.Game.ITEM_INFO_EVENT then
    local id = ...
    if not ns.Game.IsSecret(id) then valueWaiting(id) end
    return
  end
  note(event, ...)
  if event == ns.Game.ITEM_EVENT then
    local message = ...
    lastItem = lootItem(message) or lastItem -- other players' loot arrives here too
  elseif event == ns.Game.MONEY_EVENT then
    local message = ...
    local copper = ns.Game.LootedMoney(message)
    local counted = copper ~= nil and sessions ~= nil and sessions:AddMoney(character, copper, ns.Game.Now())
    lastMoney = { copper = copper, counted = counted }
    if counted then refresh() end
  elseif event == ns.Game.GOLD_EVENT then
    recordGold()
  end
end)

-- /gd debug ---------------------------------------------------------------------

local SESSION_FIELDS = { "state", "character", "zone", "startedAt", "banked", "resumedAt", "leftAt", "stoppedAt", "money" }

-- What the last item message was read as.
local function lastItemLine()
  if not lastItem then return "none read as an item of the player's own yet" end
  local value = lastItem.value and string.format("value %s (%s)", ns.Format.Money(lastItem.value), lastItem.source)
    or lastItem.id and ("value unknown (" .. tostring(lastItem.noPrice) .. ")") or "no value"
  if lastItem.value and lastItem.noPrice then value = value .. ", no vendor price (" .. lastItem.noPrice .. ")" end
  return string.format("%s x%d, item %s, %s, %s, %s", lastItem.link, lastItem.count, tostring(lastItem.id), lastItem.kind,
    value, lastItem.counted and (lastItem.value and "counted" or "counted, valued once the client knows the item")
      or ("not counted: " .. lastItem.why))
end

-- The prices the last item message was valued from: the item's bind type
-- (how "can be traded" is read), its vendor and auction price for one, and
-- the price source chosen.
local BIND = { [0] = "none", "when picked up", "when equipped", "when used", "quest" }
local function lastPricesLine()
  if not lastItem then return "no item yet" end
  local p = lastItem.prices
  if not p then return "not read (" .. tostring(lastItem.noPrice or "no item ID") .. ")" end
  return string.format("bind type %s, %s, vendor %s, auction %s, price source %s",
    p.bind and string.format("%s (%s)", tostring(p.bind), BIND[p.bind] or "unknown") or "not given",
    p.bind == nil and "taken as tradable" or ns.ItemValue.CanTrade(p.bind) and "can be traded" or "cannot be traded",
    p.vendor and ns.Format.Money(p.vendor) or ("none (" .. tostring(lastItem.noPrice) .. ")"),
    p.auction and ns.Format.Money(p.auction) or ("none (" .. tostring(lastItem.noAuction) .. ")"),
    tostring(lastItem.source))
end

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
  local itemTexts = {}
  for i, t in ipairs(ns.Game.LootTexts()) do itemTexts[i] = t.kind .. ": " .. t.text end
  print("  item texts = " .. table.concat(itemTexts, " | "))
  print("  last own item message = " .. lastItemLine())
  print("  last own item's prices = " .. lastPricesLine())
  print("  Auctionator.API.v1 = " .. (ns.Auction.Available() and "present" or "MISSING (every item at its vendor price)"))
  local ids = {}
  for id in pairs(waiting) do ids[#ids + 1] = tostring(id) end
  table.sort(ids)
  print(string.format("  %s = %s, items waiting for their prices = %s", ns.Game.ITEM_INFO_EVENT,
    itemInfoRegistered and "registered" or "NOT REGISTERED", #ids > 0 and table.concat(ids, ", ") or "none"))
  local s = App.Session()
  if s then
    local parts = {}
    for _, field in ipairs(SESSION_FIELDS) do
      if s[field] ~= nil then parts[#parts + 1] = field .. "=" .. tostring(s[field]) end
    end
    print("  Session = " .. table.concat(parts, ", "))
    print(string.format("    items = %d (value %s), Loot Burst lines = %d", #s.items, ns.Format.Money(ns.Session.ItemsValue(s)),
      #ns.Session.Recent(s)))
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

local COMMANDS = { start = App.Start, pause = App.Pause, resume = App.Resume, stop = App.Stop, compact = toggleCompact,
  debug = debugDump }

SLASH_GOLDDIGGER1 = "/gd"
SlashCmdList.GOLDDIGGER = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "" then OmnyForever.OpenHub("GoldDigger")
  elseif COMMANDS[cmd] then COMMANDS[cmd]()
  else App.Print("/gd - open the GoldDigger tab, /gd start | pause | resume | stop - the Session, /gd compact - the Session window as one line or normal, /gd debug - loot event and Ledger checks") end
end
