-- LockedOut: everything it reads from the client. Every call is guarded: a
-- function may be missing on WoW Forever, it may error, a value may be secret.
local _, ns = ...

local Game = {}
ns.Game = Game

-- The events LockedOut listens to (Watch registers those the client knows).
Game.EVENTS = { "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED",
  "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE", "UI_INFO_MESSAGE" }
-- The events that carry a message of the game.
Game.MESSAGE_EVENTS = { CHAT_MSG_SYSTEM = true, UI_ERROR_MESSAGE = true, UI_INFO_MESSAGE = true }
-- The units /lo debug reads a GUID from, to see what the client gives.
Game.DEBUG_UNITS = { "target", "mouseover", "nameplate1", "nameplate2", "nameplate3", "boss1" }
-- How a secret or missing value is written in /lo debug.
Game.SECRET, Game.NONE = "<secret>", "<none>"

-- Calls the global function `name`: true and all its results, false when it
-- is missing or errors.
local function call(name, ...)
  local fn = _G[name]
  if type(fn) ~= "function" then return false end
  return pcall(fn, ...)
end

function Game.IsSecret(v)
  local ok, secret = call("issecretvalue", v)
  return ok and secret == true
end

-- v when it is a readable value of type kind, else nil.
local function plain(v, kind)
  if Game.IsSecret(v) or type(v) ~= kind then return nil end
  return v
end

-- Any value as debug text (a secret one is never read).
function Game.Text(v)
  if Game.IsSecret(v) then return Game.SECRET end
  if v == nil then return Game.NONE end
  return tostring(v)
end

-- The real clock in seconds since 1970 (the server's where the client has
-- it), so Entries outlive a client restart; nil when the client gives none.
function Game.Now()
  for _, name in ipairs({ "GetServerTime", "time" }) do
    local ok, now = call(name)
    now = ok and plain(now, "number")
    if now then return now end
  end
end

-- "21:32": the local time of t (seconds since 1970), "?" when unreadable.
function Game.Clock(t)
  local ok, text = call("date", "%H:%M", t)
  return ok and plain(text, "string") or "?"
end

-- The player's character: first name and surname (WoW Forever has no
-- realms); nil when the client gives no name or hides the surname (half a
-- name would count as another character).
function Game.Character()
  local ok, name, surname = call("UnitName", "player")
  if not ok or Game.IsSecret(surname) then return nil end
  name, surname = plain(name, "string"), plain(surname, "string")
  if name and surname and surname ~= "" then return name .. " " .. surname end
  return name
end

-- Where the player is, as the Entry store reads it: { name, type, mapID }
-- (GetInstanceInfo's name, instance type and instance map ID; mapID nil when
-- unreadable, the name then tells instances apart); nil when the client does
-- not say.
function Game.Instance()
  local r = { call("GetInstanceInfo") }
  if not r[1] then return nil end
  local name, kind, mapID = plain(r[2], "string"), plain(r[3], "string"), plain(r[9], "number")
  if not kind then return nil end
  return { name = name or "?", type = kind, mapID = mapID }
end

-- GetInstanceInfo as read, for /lo debug.
function Game.InstanceText()
  local r = { call("GetInstanceInfo") }
  if not r[1] then return "not available" end
  local keys = { "name", "type", "difficulty", "difficultyName", "maxPlayers", "dynDifficulty", "isDynamic", "mapID" }
  local parts = {}
  for i, key in ipairs(keys) do parts[i] = key .. "=" .. Game.Text(r[i + 1]) end
  return table.concat(parts, ", ")
end

-- A unit's GUID: the GUID, or nil and why not ("secret", "no unit", "no UnitGUID").
function Game.GUID(unit)
  local ok, guid = call("UnitGUID", unit)
  if not ok then return nil, "no UnitGUID" end
  if Game.IsSecret(guid) then return nil, "secret" end
  if type(guid) ~= "string" then return nil, "no unit" end
  return guid
end

-- The client's own wording of the reset message and of the refusal at the
-- portal (format strings), for Messages.Kind; a missing one stays nil.
function Game.Formats()
  return {
    reset = plain(_G.INSTANCE_RESET_SUCCESS, "string"),
    refusal = plain(_G.TRANSFER_ABORT_TOO_MANY_INSTANCES, "string"),
  }
end

-- The text of a message event: the first readable text among its first two
-- arguments (UI_ERROR_MESSAGE carries a number first on newer clients).
function Game.MessageText(...)
  for i = 1, 2 do
    local text = plain((select(i, ...)), "string")
    if text then return text end
  end
end

-- Registers EVENTS on frame; returns { [event] = true } for those the client
-- knows (registering an unknown event is an error).
function Game.Watch(frame)
  local registered = {}
  for _, event in ipairs(Game.EVENTS) do
    if pcall(frame.RegisterEvent, frame, event) then registered[event] = true end
  end
  return registered
end
