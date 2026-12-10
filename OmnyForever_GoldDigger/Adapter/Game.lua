-- GoldDigger: everything it needs from the client: the clock and the
-- calendar day, the player's character, zone and gold, the loot events
-- with the money and the items in them, and an item's vendor price and bind
-- type (its auction house price: Adapter/Auctionator.lua). Every call
-- is guarded: a function may be missing on WoW Forever, an event may not
-- exist (registering it would error) and a value may be secret
-- (issecretvalue).
local _, ns = ...

local Game = {}
ns.Game = Game

-- The event that carries the player's looted money.
Game.MONEY_EVENT = "CHAT_MSG_MONEY"

-- The event that carries the player's looted items. Unverified on Forever:
-- if it sends them another way, this and Game.LootedItem are what changes.
Game.ITEM_EVENT = "CHAT_MSG_LOOT"

-- The event that says the client now knows an item it was asked about
-- (arguments: item ID, success). Not in Game.EVENTS: it fires for every item
-- any AddOn asks about, and is registered on its own (Game.Register).
Game.ITEM_INFO_EVENT = "GET_ITEM_INFO_RECEIVED"

-- The event that says the player's gold changed (for the Ledger).
Game.GOLD_EVENT = "PLAYER_MONEY"

-- The events the Module listens to. MONEY_EVENT and ITEM_EVENT are counted
-- and GOLD_EVENT has the Ledger read the gold; the others are only watched
-- for /gd debug, to see in game what the client sends for looted items
-- (existence on Forever not certain for all).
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

-- The client's texts the item message is read with (Core/LootText.lua):
-- what the text means, the global's name and what it says on an English
-- client. Only "loot" is counted (Main.lua): "pushed" is what the client
-- says for an item handed to the player (a quest reward, a bought item) and
-- "created" for a crafted one, both left out of the Haul; they are read so
-- that /gd debug can say why a message was not counted.
local ITEM_TEXTS = {
  { "loot", "LOOT_ITEM_SELF", "You receive loot: %s." },
  { "loot", "LOOT_ITEM_SELF_MULTIPLE", "You receive loot: %sx%d." },
  { "pushed", "LOOT_ITEM_PUSHED_SELF", "You receive item: %s." },
  { "pushed", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "You receive item: %sx%d." },
  { "created", "LOOT_ITEM_CREATED_SELF", "You create: %s." },
  { "created", "LOOT_ITEM_CREATED_SELF_MULTIPLE", "You create: %sx%d." },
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

-- The player's character: first name and surname (WoW Forever has no realms
-- and gives the surname as UnitName's second result, seen in game
-- 2026-12-09); nil when the client gives no name or hides the surname (half
-- a name would be another character). Second result: the first name alone,
-- when there is a surname (what versions up to 0.5.0 kept the character under).
function Game.Character()
  if type(UnitName) ~= "function" then return nil end
  local ok, name, surname = pcall(UnitName, "player")
  if not ok or Game.IsSecret(surname) then return nil end
  name, surname = text(name), text(surname)
  if name and surname then return name .. " " .. surname, name end
  return name
end

-- The zone the player is in, nil when the game names none.
function Game.Zone()
  return callText("GetRealZoneText") or callText("GetZoneText")
end

-- Registers `event` on `frame` when this client knows it; returns whether it did.
function Game.Register(frame, event)
  local isValid = C_EventUtils and C_EventUtils.IsEventValid
  if type(isValid) == "function" then
    local ok, valid = pcall(isValid, event)
    if ok and valid ~= true then return false end
  end
  return (pcall(frame.RegisterEvent, frame, event))
end

-- Registers every event of Game.EVENTS this client knows on `frame`; returns
-- { [event] = true } for those registered.
function Game.Watch(frame)
  local registered = {}
  for _, event in ipairs(Game.EVENTS) do
    if Game.Register(frame, event) then registered[event] = true end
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

-- The texts the item message is read with, in the client's language:
-- { { kind, text }, ... } (Core/LootText.lua).
function Game.LootTexts()
  local texts = {}
  for i, t in ipairs(ITEM_TEXTS) do texts[i] = { kind = t[1], text = text(_G[t[2]]) or t[3] } end
  return texts
end

-- What an ITEM_EVENT message says of the player's own item: { kind, link,
-- id, count } (Core/LootText.lua); nil when the message is secret or not
-- about an item of the player's own.
function Game.LootedItem(message)
  local m = text(message)
  if m then return ns.LootText.Read(m, Game.LootTexts()) end
end

-- What the client knows of item `id` for Core/ItemValue.lua: { vendor = what
-- a vendor pays for one, in copper, bind = its bind type (0 none, 1 when
-- picked up, 2 when equipped, 3 when used, 4 quest; nil when the client
-- does not say) }; without `vendor` when the client has no way to say or
-- gives no price ("missing", "no number"): no vendor price for good. nil when
-- it may say later: it does not know the item yet (asking makes it load;
-- ITEM_INFO_EVENT says when), the call failed or the price is secret ("not
-- loaded", "error", "secret"). Second result: that reason.
function Game.ItemPrices(id)
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(info) ~= "function" then return {}, "missing" end
  local results = { pcall(info, id) }
  if not results[1] then return nil, "error" end
  local name, vendor, bind = results[2], results[12], results[15] -- GetItemInfo's 1st, 11th and 14th result
  if not Game.IsSecret(name) and name == nil then return nil, "not loaded" end
  if Game.IsSecret(vendor) then return nil, "secret" end
  if Game.IsSecret(bind) or type(bind) ~= "number" then bind = nil end
  if type(vendor) ~= "number" then return { bind = bind }, "no number" end
  return { vendor = vendor, bind = bind }
end

-- The time `t` (seconds since 1970) as local date and time, "2026-12-09
-- 21:14"; nil when the client cannot say.
function Game.DateText(t)
  if type(t) ~= "number" then return nil end
  local ok, v = pcall(date, "%Y-%m-%d %H:%M", t)
  if ok then return text(v) end
end

-- The time `t` (seconds since 1970) as local { year, month, day, hour, min }
-- (Format.ShortDate); nil when the client cannot say.
function Game.DateParts(t)
  if type(t) ~= "number" then return nil end
  local ok, v = pcall(date, "*t", t)
  if not ok or Game.IsSecret(v) or type(v) ~= "table" then return nil end
  for _, field in ipairs({ "year", "month", "day", "hour", "min" }) do
    if Game.IsSecret(v[field]) or type(v[field]) ~= "number" then return nil end
  end
  return { year = v.year, month = v.month, day = v.day, hour = v.hour, min = v.min }
end

-- The icon of item `id` (the client knows it before the item is loaded); a
-- question mark when it gives none.
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"
function Game.ItemIcon(id)
  if type(id) ~= "number" then return QUESTION_MARK end
  -- WoW Forever has it under C_Item, older clients as a global.
  for _, fn in ipairs({ C_Item and C_Item.GetItemIconByID or false, GetItemIcon or false }) do
    if type(fn) == "function" then
      local ok, icon = pcall(fn, id)
      if ok and icon ~= nil and not Game.IsSecret(icon) then return icon end
    end
  end
  return QUESTION_MARK
end

-- Shows the game's tooltip of the item `link` at `owner`; nothing when the
-- client cannot.
function Game.ShowItemTooltip(owner, link)
  if type(link) ~= "string" or type(GameTooltip) ~= "table" then return end
  pcall(function()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(link)
    GameTooltip:Show()
  end)
end

-- Shows the game's tooltip at `owner` with `title` and below it `lines`
-- (texts); nothing when the client cannot.
function Game.ShowTextTooltip(owner, title, lines)
  if type(GameTooltip) ~= "table" then return end
  pcall(function()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1)
    for _, line in ipairs(lines) do GameTooltip:AddLine(line, 0.8, 0.82, 0.85) end
    GameTooltip:Show()
  end)
end

-- Hides the game's tooltip again.
function Game.HideTooltip()
  if type(GameTooltip) == "table" then pcall(function() GameTooltip:Hide() end) end
end
