-- LockedOut: wiring. LockedOutDB, the events that tell where the player is,
-- the game's reset and refusal messages, /lo.
local _, ns = ...

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("LockedOut", "f25f5c")

-- A Loaded Module of Omny Forever with its Module Tab and its section in
-- the Minimap Button tooltip (UI/Tab.lua).
OmnyForever.RegisterModule({
  key = "LockedOut", name = "LockedOut", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build, tooltip = ns.Tab.Tooltip,
})

local Entries, Game = ns.Entries, ns.Game

-- What was seen since load, for /lo debug: the last reset and refusal
-- message ({ text, event, at, count }), the newest other messages about
-- instances, and the creature GUIDs read during this stay.
local lastReset, lastRefusal
local otherMessages, stayGUIDs = {}, {}
local NEWEST = 5

-- Adds item to list, which holds its NEWEST newest.
local function remember(list, item)
  list[#list + 1] = item
  if #list > NEWEST then table.remove(list, 1) end
end

-- The store, the player's character and the time, when all three are there
-- (the store from login on).
local function state()
  local character, now = Game.Character(), Game.Now()
  if App.store and character and now then return App.store, character, now end
end

-- { "Instances 3/5", "next free in 12:34" } for the player's character, as
-- it is now (Core/Status.lua).
function App.StatusLines()
  local store, character, now = state()
  if not store then return ns.Status.Lines(nil) end
  return ns.Status.Lines(store:Count(character, now), store:NextFreeIn(character, now))
end

-- "Instances 3/5, next free in 12:34" for the player's character.
function App.StatusText()
  return table.concat(App.StatusLines(), ", ")
end

-- Runs `change`, something that may count a new Entry for the character or
-- take one back, and says in chat what that did to the count: the warning
-- when it rose to one below the Limit or to the Limit, the correction when a
-- warned Entry was taken back. Add Entry in the tab does not go through
-- here: the player sees the count there.
local function announceCount(store, character, now, change)
  local before = store:Count(character, now)
  change()
  local after = store:Count(character, now)
  local line = ns.Status.Warning(before, after, store:NextFreeIn(character, now)) or ns.Status.Correction(before, after)
  if line then App.Print(line) end
end

-- What the Module Tab shows for the player's character: { now, entries (the
-- store's List), others (the store's Others) }; nil while the character or
-- the time cannot be read.
function App.View()
  local store, character, now = state()
  if not store then return nil end
  return { now = now, entries = store:List(character, now), others = store:Others(character, now) }
end

-- The name of an Entry added by hand.
local ADDED = "Added by hand"

-- Add Entry in the tab: an Entry the Module missed, as entered now.
function App.AddEntry()
  local store, character, now = state()
  if not store then return end
  if not store:Add(character, ADDED, now) then
    App.Print("No Entry added: the Limit of " .. Entries.LIMIT .. " is reached.")
  end
  ns.Tab.Refresh()
end

-- Remove in the tab: `entry` (one of View's entries) does not count.
function App.RemoveEntry(entry)
  local store, character = state()
  if store then store:Remove(character, entry) end
  ns.Tab.Refresh()
end

-- Where the player is now: a new instance becomes an Entry, the open world
-- or a battleground ends the stay.
local function readInstance()
  local store, character, now = state()
  local info = Game.Instance()
  if not store or not info then return end
  announceCount(store, character, now, function() store:Enter(character, info, now) end)
  ns.Tab.Refresh()
end

-- Reads unit's GUID while the stay still needs its instance ID.
local function identify(unit)
  local store, character, now = state()
  if not store or not store:NeedsID(character) then return end
  local guid = Game.GUID(unit)
  local id = Entries.ParseGUID(guid)
  if not id then return end
  remember(stayGUIDs, unit .. " " .. guid)
  announceCount(store, character, now, function() store:Identify(character, id) end)
  ns.Tab.Refresh()
end

-- A message of the game: a reset makes the next instance new, a refusal is
-- kept with the count at that moment (in LockedOutDB, to check the counting
-- rule against; the first one under the Limit is said in chat).
local function message(event, ...)
  local text = Game.MessageText(...)
  local kind = ns.Messages.Kind(text, Game.Formats())
  if not kind then return end
  local store, character, now = state()
  local seen = { text = text, event = event, at = now, count = store and store:Count(character, now) }
  if kind == "reset" then
    lastReset = seen
    if store then store:Reset(character) end
  elseif kind == "refusal" then
    lastRefusal = seen
    if store and store:Refused(character, now) then App.Print(ns.Status.Refusal(seen.count)) end
  else
    remember(otherMessages, seen)
  end
end

local frame = CreateFrame("Frame")
local registered = Game.Watch(frame)
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    -- Per account, the Entries of every character (Core/Entries.lua).
    if type(LockedOutDB) ~= "table" then LockedOutDB = {} end
    App.store = Entries.Open(LockedOutDB)
  elseif event == "PLAYER_LOGOUT" then
    -- Logging out inside empties the instance for this character: the time
    -- last left decides whether coming back is the same Entry.
    local store, character, now = state()
    if store then store:Leave(character, now) end
  elseif event == "PLAYER_ENTERING_WORLD" then
    stayGUIDs = {}
    readInstance()
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    readInstance()
  elseif event == "PLAYER_TARGET_CHANGED" then
    identify("target")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    identify("mouseover")
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    local unit = ...
    if not Game.IsSecret(unit) and type(unit) == "string" then identify(unit) end
  elseif Game.MESSAGE_EVENTS[event] then
    message(event, ...)
  end
end)

-- /lo debug -------------------------------------------------------------------------

-- 'text' (EVENT, 21:32, count 5), or "none seen".
local function seenText(seen)
  if not seen then return "none seen" end
  return string.format("'%s' (%s, %s, count %s)", seen.text, seen.event, seen.at and Game.Clock(seen.at) or "?",
    tostring(seen.count))
end

local function debugDump()
  App.Print("debug")
  local store, character, now = state()
  print("  character = " .. tostring(Game.Character()) .. ", time = " .. tostring(Game.Now()))
  print("  " .. App.StatusText())
  if store then
    print("  reset seen since the last instance = " .. tostring(store:ResetSeen(character))
      .. ", waiting for an instance ID = " .. tostring(store:NeedsID(character)))
    for i, e in ipairs(store:List(character, now)) do
      print(string.format("    %d. %s (map %s, instance ID %s): entered %s, last left %s, %s", i, tostring(e.name),
        tostring(e.mapID), e.instanceID or "unknown", Game.Clock(e.entered), e.left and Game.Clock(e.left) or "-",
        Entries.FreeText(e, now)))
    end
  end
  print("  GetInstanceInfo = " .. Game.InstanceText())
  for _, unit in ipairs(Game.DEBUG_UNITS) do
    local guid, why = Game.GUID(unit)
    local id = Entries.ParseGUID(guid)
    print("  GUID " .. unit .. " = " .. (guid or why)
      .. (id and string.format(" -> map %d, instance ID %s", id.mapID, id.instanceID) or (guid and " -> no creature" or "")))
  end
  print("  GUIDs read during this stay = " .. (#stayGUIDs > 0 and table.concat(stayGUIDs, "; ") or "none"))
  local missing = {}
  for _, event in ipairs(Game.EVENTS) do
    if not registered[event] then missing[#missing + 1] = event end
  end
  print("  events the client does not know = " .. (#missing > 0 and table.concat(missing, ", ") or "none"))
  local formats = Game.Formats()
  print("  client wording: reset = " .. tostring(formats.reset) .. ", refusal = " .. tostring(formats.refusal))
  print("  last reset message = " .. seenText(lastReset))
  print("  last refusal message = " .. seenText(lastRefusal))
  if store then
    for _, r in ipairs(store:Refusals(character)) do
      print(string.format("  refused %s at %d/%d, %s", Game.Clock(r.at), r.count, Entries.LIMIT,
        r.admitted and ("a new instance entered next " .. Game.Clock(r.admitted)) or "no new instance entered since"))
    end
  end
  for _, seen in ipairs(otherMessages) do print("  other message = " .. seenText(seen)) end
end

-- Slash command -------------------------------------------------------------------

SLASH_LOCKEDOUT1 = "/lo"
SlashCmdList.LOCKEDOUT = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "" then OmnyForever.OpenHub("LockedOut")
  elseif cmd == "debug" then debugDump()
  else App.Print("/lo - open the LockedOut tab, /lo debug - the count and what the client says") end
end
