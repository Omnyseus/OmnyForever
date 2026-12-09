-- GoldDigger: everything it needs from the client: the clock and the
-- calendar day, the player's character, zone and gold, and the loot events
-- with the money in them. Every call
-- is guarded: a function may be missing on WoW Forever, an event may not
-- exist (registering it would error) and a value may be secret
-- (issecretvalue).
local _, ns = ...

local Game = {}
ns.Game = Game

-- The event that carries the player's looted money.
Game.MONEY_EVENT = "CHAT_MSG_MONEY"

-- The event that says the player's gold changed (for the Ledger).
Game.GOLD_EVENT = "PLAYER_MONEY"

-- The events the Module listens to. MONEY_EVENT is counted and GOLD_EVENT
-- has the Ledger read the gold; the others are only watched for /gd debug, to see in game what the client sends for
-- looted items (existence on Forever not certain for all).
Game.EVENTS = {
  "CHAT_MSG_MONEY", "CHAT_MSG_LOOT", "CHAT_MSG_CURRENCY", "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED",
  "LOOT_CLOSED", "PLAYER_MONEY",
}

-- The client's texts the money message is read with (Core/MoneyText.lua):
-- the global's name and what it says on an English client, used when the
-- client does not have the global.
local OWN_TEXTS = {
  { "YOU_LOOT_MONEY", "You loot %s" },
  { "LOOT_MONEY_SPLIT", "Your share of the loot is %s." },
  { "YOU_LOOT_MONEY_GUILD", "You loot %s (%s deposited to guild bank)" },
  { "LOOT_MONEY_SPLIT_GUILD", "Your share of the loot is %s. (%s deposited to guild bank)" },
}
local COIN_TEXTS = {
  gold = { "GOLD_AMOUNT", "%d Gold" }, silver = { "SILVER_AMOUNT", "%d Silver" },
  copper = { "COPPER_AMOUNT", "%d Copper" },
}

-- Whether the client hides v from AddOns.
function Game.IsSecret(v)
  if type(issecretvalue) ~= "function" then return false end
  local ok, secret = pcall(issecretvalue, v)
  return ok and secret == true
end

-- v when it is a readable, non-empty text, else nil.
local function text(v)
  if not Game.IsSecret(v) and type(v) == "string" and v ~= "" then return v end
end

-- The first result of the global function `name` as text; nil when it is
-- missing, errors, or gives no readable text.
local function callText(name, ...)
  local fn = _G[name]
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, ...)
  if ok then return text(v) end
end

-- Seconds since 1970 (time()), the clock of a Session; 0 when the client gives none.
function Game.Now()
  local ok, now = pcall(time)
  if ok and not Game.IsSecret(now) and type(now) == "number" then return now end
  return 0
end

-- The local calendar date as year, month, day (for Ledger.Day); nil when the
-- client gives none.
function Game.Today()
  local ok, t = pcall(date, "*t")
  if not ok or Game.IsSecret(t) or type(t) ~= "table" then return nil end
  local function number(v) return not Game.IsSecret(v) and type(v) == "number" end
  if number(t.year) and number(t.month) and number(t.day) then return t.year, t.month, t.day end
end

-- Calls fn after `seconds`; never, when the client has no timers.
function Game.After(seconds, fn)
  local after = C_Timer and C_Timer.After
  if type(after) == "function" then pcall(after, seconds, fn) end
end

-- The copper in the player's bags (not mail, auctions or a bank); nil and
-- why ("missing", "error", "secret", "no number") when the client gives none.
function Game.Gold()
  if type(GetMoney) ~= "function" then return nil, "missing" end
  local ok, copper = pcall(GetMoney)
  if not ok then return nil, "error" end
  if Game.IsSecret(copper) then return nil, "secret" end
  if type(copper) ~= "number" then return nil, "no number" end
  return copper
end

-- The player's character: first name and surname as the game gives them
-- (WoW Forever has no realms); nil when the client gives no name.
function Game.Character()
  return callText("UnitName", "player")
end

-- The zone the player is in, nil when the game names none.
function Game.Zone()
  return callText("GetRealZoneText") or callText("GetZoneText")
end

-- Registers every event of Game.EVENTS this client knows on `frame`; returns
-- { [event] = true } for those registered.
function Game.Watch(frame)
  local isValid = C_EventUtils and C_EventUtils.IsEventValid
  local registered = {}
  for _, event in ipairs(Game.EVENTS) do
    local known = true
    if type(isValid) == "function" then
      local ok, valid = pcall(isValid, event)
      known = not ok or valid == true
    end
    if known and pcall(frame.RegisterEvent, frame, event) then registered[event] = true end
  end
  return registered
end

-- The texts the money message is read with, in the client's language (the
-- guild bank ones for a client that has them).
function Game.MoneyTexts()
  local texts = { own = {} }
  for i, t in ipairs(OWN_TEXTS) do texts.own[i] = text(_G[t[1]]) or t[2] end
  for coin, t in pairs(COIN_TEXTS) do texts[coin] = text(_G[t[1]]) or t[2] end
  return texts
end

-- The copper of the player's own looted money in a MONEY_EVENT message; nil
-- when the message is secret or not about the player's own money.
function Game.LootedMoney(message)
  local m = text(message)
  if m then return ns.MoneyText.Copper(m, Game.MoneyTexts()) end
end
