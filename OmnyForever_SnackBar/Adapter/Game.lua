-- SnackBar: everything it reads from the client. Every call is guarded: a
-- function may be missing on WoW Forever, it may error, a value may be secret
-- (the player's Auras are, in combat).
local _, ns = ...

local Game = {}
ns.Game = Game

-- The events SnackBar listens to (Watch registers those the client knows).
Game.EVENTS = { "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UNIT_AURA", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED", "UNIT_SPELLCAST_SUCCEEDED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "SPELL_DATA_LOAD_RESULT",
  "BAG_UPDATE_COOLDOWN", "SPELLS_CHANGED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }
-- The events after which another Setup may hold: the Core's for the shared
-- Conditions, and those of the equipment set worn.
Game.WORLD_EVENTS = { "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED" }
for _, e in ipairs(OmnyForever.WORLD_EVENTS) do Game.WORLD_EVENTS[#Game.WORLD_EVENTS + 1] = e end
for _, e in ipairs(Game.WORLD_EVENTS) do Game.EVENTS[#Game.EVENTS + 1] = e end
-- A weapon's temporary enchant came, went or changed; the game asks to replace one.
Game.WEAPON_EVENTS = { "WEAPON_ENCHANT_CHANGED", "UNIT_INVENTORY_CHANGED", "REPLACE_ENCHANT" }
for _, e in ipairs(Game.WEAPON_EVENTS) do Game.EVENTS[#Game.EVENTS + 1] = e end
-- Of those, the ones only wanted for the player (RegisterUnitEvent where the client has it).
local UNIT_EVENTS = { UNIT_AURA = true, UNIT_SPELLCAST_SUCCEEDED = true, UNIT_INVENTORY_CHANGED = true }
-- The bags searched for consumables: the backpack and the four bags.
local BAGS = { 0, 1, 2, 3, 4 }
local CONSUMABLE = 0 -- Enum.ItemClass.Consumable
local FOOD_AND_DRINK = 5 -- its subclass Food & Drink (wow-data forever/data/consumables.csv: subclass 5)
local MAX_AURAS = 80

-- Looks up a global path such as "C_Item.GetItemCount": the function or nil.
local function lookup(path)
  local v = _G
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    v = v[part]
  end
  return type(v) == "function" and v or nil
end

-- Calls the first of the paths that exists: true and its results, false
-- when none exists or it errors.
local function call(paths, ...)
  for _, path in ipairs(paths) do
    local fn = lookup(path)
    if fn then return pcall(fn, ...) end
  end
  return false
end

function Game.IsSecret(v)
  local fn = lookup("issecretvalue")
  if not fn then return false end
  local ok, secret = pcall(fn, v)
  return ok and secret == true
end

-- v when it is a readable value of type kind, else nil.
local function plain(v, kind)
  if Game.IsSecret(v) or type(v) ~= kind then return nil end
  return v
end

-- The client's clock in seconds (the time base of the Auras).
function Game.Now()
  local ok, now = call({ "GetTime" })
  return ok and plain(now, "number") or 0
end

-- The server's clock (seconds since 1970), or nil.
function Game.ServerTime()
  local ok, now = call({ "GetServerTime", "time" })
  return ok and plain(now, "number") or nil
end

-- The player's character: first name and surname (WoW Forever has no
-- realms); nil when the client gives no name.
function Game.Character()
  local ok, name, surname = call({ "UnitName" }, "player")
  if not ok then return nil end
  name, surname = plain(name, "string"), plain(surname, "string")
  if name and surname and surname ~= "" then return name .. " " .. surname end
  return name
end

-- The Blizzard equipment sets: { { name, equipped } } in the client's order.
function Game.EquipmentSets()
  local sets = {}
  local ok, ids = call({ "C_EquipmentSet.GetEquipmentSetIDs" })
  if not ok or type(ids) ~= "table" then return sets end
  for _, id in ipairs(ids) do
    local okInfo, name, _, _, equipped = call({ "C_EquipmentSet.GetEquipmentSetInfo" }, id)
    name = okInfo and plain(name, "string")
    if name then sets[#sets + 1] = { name = name, equipped = plain(equipped, "boolean") == true } end
  end
  return sets
end

-- The world the Conditions ask about: the Core's (OmnyForever.World), and the
-- equipment sets worn, sets = { [name] = true }.
function Game.World()
  local world = OmnyForever.World()
  world.sets = {}
  for _, set in ipairs(Game.EquipmentSets()) do
    if set.equipped then world.sets[set.name] = true end
  end
  return world
end

-- Whether the player is in combat (no secure frame may change then).
function Game.InCombat()
  local ok, yes = call({ "InCombatLockdown" })
  return ok and yes == true
end

-- The character's level, or nil when the client can't say.
function Game.Level()
  local ok, level = call({ "UnitLevel" }, "player")
  level = ok and plain(level, "number") or nil
  return level and level > 0 and level or nil
end

-- How many of the item are in the bags (not the bank); uses = count the
-- charges left instead (an item with 5 uses counts 5).
function Game.Count(itemID, uses)
  local ok, n = call({ "C_Item.GetItemCount", "GetItemCount" }, itemID, false, uses == true)
  return ok and plain(n, "number") or 0
end

-- Game.Count of the item, or nil when the client can't say (a secret value).
function Game.CountIfKnown(itemID)
  local ok, n = call({ "C_Item.GetItemCount", "GetItemCount" }, itemID, false, false)
  return ok and plain(n, "number") or nil
end

-- Puts the item on (ammunition: into its slot). Only out of combat: in a fight
-- the client blocks it (wow-data forever/FACTS.md).
function Game.Equip(itemID) call({ "C_Item.EquipItemByName", "EquipItemByName" }, itemID) end

-- What the ammo slot holds, for a character who wears a weapon that shoots
-- (shoots(classID, subclassID)): { itemID (nil: empty), known (false: the
-- client hides it), weapon = its item subclass }; nil without such a weapon.
local AMMO_SLOT, RANGED_SLOT = 0, 18
function Game.Ammo(shoots)
  local ok, weapon = call({ "GetInventoryItemID" }, "player", RANGED_SLOT)
  weapon = ok and plain(weapon, "number")
  if not weapon then return nil end
  local okInfo, _, _, _, _, _, classID, subclassID = call({ "C_Item.GetItemInfoInstant", "GetItemInfoInstant" }, weapon)
  if not okInfo or not shoots(plain(classID, "number"), plain(subclassID, "number")) then return nil end
  local okAmmo, id = call({ "GetInventoryItemID" }, "player", AMMO_SLOT)
  local known = okAmmo and not Game.IsSecret(id)
  id = known and plain(id, "number") or nil
  return { itemID = id ~= 0 and id or nil, known = known, weapon = plain(subclassID, "number") }
end

-- How many of the item the character owns: in the bags and in the bank (as the
-- client last saw it). Items, not charges.
function Game.Owned(itemID)
  local ok, n = call({ "C_Item.GetItemCount", "GetItemCount" }, itemID, true, false)
  return ok and plain(n, "number") or 0
end

-- Game.Owned of the item, or nil when the client can't say (a secret value).
function Game.OwnedIfKnown(itemID)
  local ok, n = call({ "C_Item.GetItemCount", "GetItemCount" }, itemID, true, false)
  return ok and plain(n, "number") or nil
end

-- "Alliance" or "Horde", or nil.
function Game.Faction()
  local ok, faction = call({ "UnitFactionGroup" }, "player")
  return ok and plain(faction, "string") or nil
end

-- The item's cooldown as the bags show it (the global cooldown after any
-- use, the shared potion cooldown, a food's own): start (GetTime seconds),
-- duration; nil when none runs or the client can't say. Not secret in combat.
function Game.Cooldown(itemID)
  local ok, start, duration, enable = call({ "C_Container.GetItemCooldown", "GetItemCooldown" }, itemID)
  if not ok then return nil end
  start, duration = plain(start, "number"), plain(duration, "number")
  if not start or not duration or duration <= 0 or enable == 0 or enable == false then return nil end
  return start, duration
end

-- The game's option "Show Numbers for Cooldowns". A Cooldown frame does not follow it by
-- itself: who makes one asks for it. True when the client can't say.
function Game.CooldownNumbers()
  local ok, on = call({ "C_CVar.GetCVarBool", "GetCVarBool" }, "countdownForCooldowns")
  return not (ok and on == false)
end

-- The item as SnackBar needs it: { itemID, name, icon, quality, spellID,
-- spellName, food, bindType, minLevel } (name nil while the client has not loaded the item; it is then
-- asked to, and GET_ITEM_INFO_RECEIVED / ITEM_DATA_LOAD_RESULT follow).
function Game.Item(itemID)
  local item = { itemID = itemID, food = Game.IsFood(itemID) }
  local r = { call({ "C_Item.GetItemInfo", "GetItemInfo" }, itemID) }
  if r[1] then
    item.name, item.quality, item.icon = plain(r[2], "string"), plain(r[4], "number"), r[11]
    item.bindType = plain(r[15], "number")
    item.minLevel = plain(r[6], "number")
  end
  if not item.icon then
    local ok, icon = call({ "C_Item.GetItemIconByID", "GetItemIcon" }, itemID)
    if ok then item.icon = icon end
  end
  local ok, spellName, spellID = call({ "C_Item.GetItemSpell", "GetItemSpell" }, itemID)
  if ok then item.spellName, item.spellID = plain(spellName, "string"), plain(spellID, "number") end
  if not item.name then call({ "C_Item.RequestLoadItemDataByID" }, itemID) end
  return item
end

-- What the spell does, in the client's words ("Increases Agility by 25 ..."),
-- or nil while the client has not loaded it; Game.LoadSpell asks for it, and
-- SPELL_DATA_LOAD_RESULT follows.
function Game.SpellText(spellID)
  local ok, text = call({ "C_Spell.GetSpellDescription", "GetSpellDescription" }, spellID)
  text = ok and plain(text, "string") or nil
  return text ~= "" and text or nil
end

function Game.LoadSpell(spellID) call({ "C_Spell.RequestLoadSpellData" }, spellID) end

-- The item ID of an item the client knows by name (its cache), or nil.
function Game.ItemByName(name)
  local ok, _, link = call({ "C_Item.GetItemInfo", "GetItemInfo" }, name)
  link = ok and plain(link, "string")
  return link and tonumber(link:match("item:(%d+)"))
end

-- The item's class and subclass (numbers), each nil when the client can't say.
function Game.ItemClass(itemID)
  local ok, _, _, _, _, _, classID, subclassID = call({ "C_Item.GetItemInfoInstant", "GetItemInfoInstant" }, itemID)
  return ok and plain(classID, "number") or nil, ok and plain(subclassID, "number") or nil
end

-- Whether the item is Food & Drink (the only consumables that are eaten for
-- their Buff): true, false, or nil when the client can't say.
function Game.IsFood(itemID)
  local classID, subclassID = Game.ItemClass(itemID)
  if not classID or not subclassID then return nil end
  return classID == CONSUMABLE and subclassID == FOOD_AND_DRINK
end

-- What is in the bags, each item once, in bag order: { { itemID, classID,
-- subclassID, consumable = whether its class is Consumable (potion, food, scroll …) } }.
function Game.BagItems()
  local found, seen = {}, {}
  for _, bag in ipairs(BAGS) do
    local ok, slots = call({ "C_Container.GetContainerNumSlots", "GetContainerNumSlots" }, bag)
    slots = ok and plain(slots, "number") or 0
    for slot = 1, slots do
      local okID, id = call({ "C_Container.GetContainerItemID", "GetContainerItemID" }, bag, slot)
      id = okID and plain(id, "number")
      if id and not seen[id] then
        seen[id] = true
        local okInfo, _, _, _, _, _, classID, subclassID = call({ "C_Item.GetItemInfoInstant", "GetItemInfoInstant" }, id)
        classID, subclassID = okInfo and plain(classID, "number") or nil, okInfo and plain(subclassID, "number") or nil
        found[#found + 1] = { itemID = id, classID = classID, subclassID = subclassID, consumable = classID == CONSUMABLE }
      end
    end
  end
  return found
end

-- The windows in which using a bag slot does something else with the item:
-- sells it, puts it in the bank, the mail, a trade, the auction house ...
local HANDS_OVER = { "TradePartner", "Merchant", "Banker", "GuildBanker", "Vendor", "MailInfo", "Auctioneer",
  "VoidStorageBanker", "BlackMarketAuctioneer", "ScrappingMachine", "ItemInteraction", "ItemUpgrade",
  "ProfessionsCustomerOrder", "CharacterBanker", "AccountBanker" }
local HANDS_OVER_FRAMES = { "TradeFrame", "MerchantFrame", "BankFrame", "GuildBankFrame", "MailFrame", "AuctionHouseFrame" }

-- Whether using a bag slot now uses the item. False also when the client can't say.
local function slotUseIsSafe()
  local types = type(Enum) == "table" and Enum.PlayerInteractionType
  if type(types) ~= "table" then return false end
  for _, name in ipairs(HANDS_OVER) do
    if types[name] ~= nil then
      local ok, busy = call({ "C_PlayerInteractionManager.IsInteractingWithNpcOfType" }, types[name])
      if not ok or plain(busy, "boolean") ~= false then return false end
    end
  end
  for _, name in ipairs(HANDS_OVER_FRAMES) do
    local f = _G[name]
    if type(f) == "table" and f.IsShown then
      local ok, shown = pcall(f.IsShown, f)
      if not ok or shown then return false end
    end
  end
  -- A spell waiting for an item would go on the one in the slot.
  local ok, targeting = call({ "SpellIsTargeting" })
  return not (ok and targeting)
end

-- The charges left on the item in a bag slot, from its tooltip (no other
-- function says them per item), or nil.
local function slotCharges(bag, slot)
  local ok, data = call({ "C_TooltipInfo.GetBagItem" }, bag, slot)
  if not ok or type(data) ~= "table" or Game.IsSecret(data) or type(data.lines) ~= "table" then return nil end
  for _, line in ipairs(data.lines) do
    local n = type(line) == "table" and ns.Bags.Charges(plain(line.leftText, "string"), ITEM_SPELL_CHARGES)
    if n then return n end
  end
  return nil
end

-- What a secure button's "item" is set to for the item's place with the
-- fewest charges, or its smallest stack ("bag slot"; Bags.Fewest). Nil: name
-- the item and let the game pick (no difference, or a bag slot must not be used now).
function Game.FewestSlot(itemID)
  if not slotUseIsSafe() then return nil end
  local places = {}
  for _, bag in ipairs(BAGS) do
    local ok, slots = call({ "C_Container.GetContainerNumSlots", "GetContainerNumSlots" }, bag)
    slots = ok and plain(slots, "number") or 0
    for slot = 1, slots do
      local okID, id = call({ "C_Container.GetContainerItemID", "GetContainerItemID" }, bag, slot)
      if okID and plain(id, "number") == itemID then
        local okInfo, info = call({ "C_Container.GetContainerItemInfo" }, bag, slot)
        info = okInfo and type(info) == "table" and not Game.IsSecret(info) and info or {}
        if plain(info.isLocked, "boolean") ~= true then
          places[#places + 1] = { bag = bag, slot = slot, count = plain(info.stackCount, "number") }
        end
      end
    end
  end
  if #places < 2 then return nil end
  for _, p in ipairs(places) do p.charges = slotCharges(p.bag, p.slot) end
  local best = ns.Bags.Fewest(places)
  return best and (best.bag .. " " .. best.slot) or nil
end

-- The item on the cursor (dragged from the bags), or nil.
function Game.CursorItem()
  local ok, kind, id = call({ "GetCursorInfo" })
  if ok and kind == "item" then return plain(id, "number") end
end

function Game.ClearCursor() call({ "ClearCursor" }) end

-- Whether spellID is one of the player's own spells (a class Buff such as
-- Lightning Shield: never a consumable's Buff).
function Game.IsPlayerSpell(spellID)
  return Game.KnowsSpell(spellID) == true
end

-- The same, but nil when the client does not tell.
function Game.KnowsSpell(spellID)
  if not spellID then return nil end
  local ok, known = call({ "IsPlayerSpell", "C_SpellBook.IsSpellKnown" }, spellID)
  if not ok then return nil end
  return plain(known, "boolean")
end

-- The level a spell is learned at, or nil.
function Game.SpellLevel(spellID)
  local ok, level = call({ "C_Spell.GetSpellLevelLearned" }, spellID)
  level = ok and plain(level, "number")
  return level and level > 0 and level or nil
end

-- One aura as the Tracker reads it, or nil and "secret" when any value it
-- needs is secret.
local function readAura(a)
  local spellId, name, duration, expires = a.spellId, a.name, a.duration, a.expirationTime
  for _, v in ipairs({ spellId, name, duration, expires }) do
    if Game.IsSecret(v) then return nil, "secret" end
  end
  local id = a.auraInstanceID
  if Game.IsSecret(id) then id = nil end
  -- From the player: its sourceUnit says. Another unit (a party member's
  -- Fortitude) is false; no sourceUnit is unknown (nil): Forever puts Well
  -- Fed on you without one. isFromPlayerOrPlayerPet means "by any player",
  -- not "by you", so it does not decide.
  local fromPlayer, source = nil, a.sourceUnit
  if source ~= nil and not Game.IsSecret(source) and type(source) == "string" then fromPlayer = source == "player"
  else source = nil end
  -- The Aura's values (Well Fed: how much of its stat), as far as readable.
  local points
  if type(a.points) == "table" and not Game.IsSecret(a.points) then
    for _, p in ipairs(a.points) do
      local n = plain(p, "number")
      if n then points = points or {}; points[#points + 1] = n end
    end
  end
  return {
    id = id, spellId = plain(spellId, "number"), name = plain(name, "string"), points = points,
    duration = plain(duration, "number") or 0, expires = plain(expires, "number") or 0, fromPlayer = fromPlayer,
    source = source,
    playerSpell = Game.IsPlayerSpell(plain(spellId, "number")),
  }
end

-- The player's buffs: a list of the readable Auras, nil, and how many more
-- the client hides (secret values); or nil, why not ("secret": it hides them
-- all now, "no API") and how many it hides.
function Game.Auras()
  local get = lookup("C_UnitAuras.GetAuraDataByIndex")
  local filter = "HELPFUL"
  if not get then
    get, filter = lookup("C_UnitAuras.GetBuffDataByIndex"), nil
    if not get then return nil, "no API", 0 end
  end
  local auras, hidden = {}, 0
  for i = 1, MAX_AURAS do
    local ok, a
    if filter then ok, a = pcall(get, "player", i, filter) else ok, a = pcall(get, "player", i) end
    if not ok then return nil, "secret", hidden end
    if Game.IsSecret(a) then
      hidden = hidden + 1
    else
      if type(a) ~= "table" then break end
      local aura = readAura(a)
      if aura then auras[#auras + 1] = aura else hidden = hidden + 1 end
    end
  end
  if hidden > 0 and #auras == 0 then return nil, "secret", hidden end
  return auras, nil, hidden
end

-- The client's name of a spell, or nil.
function Game.SpellName(spellID)
  local ok, name = call({ "C_Spell.GetSpellName" }, spellID)
  if ok and plain(name, "string") then return name end
  local info
  ok, info = call({ "C_Spell.GetSpellInfo" }, spellID)
  if ok and type(info) == "table" and plain(info.name, "string") then return info.name end
  ok, name = call({ "GetSpellInfo" }, spellID)
  return ok and plain(name, "string") or nil
end

-- The player's class file name ("SHAMAN"), or nil.
function Game.PlayerClass()
  local ok, _, class = call({ "UnitClass" }, "player")
  return ok and plain(class, "string") or nil
end

-- The classes of you and your group: { [CLASS] = "player" | "group" } (a
-- class you have yourself stays "player"). Unreadable units are skipped.
function Game.GroupClasses()
  local classes = {}
  local function add(unit, who)
    local ok, _, class = call({ "UnitClass" }, unit)
    class = ok and plain(class, "string") or nil
    if class and classes[class] ~= "player" then classes[class] = who end
  end
  add("player", "player")
  local okRaid, raid = call({ "IsInRaid" })
  local okGroup, group = call({ "IsInGroup" })
  if okRaid and raid == true then
    for i = 1, 40 do
      local okSelf, isSelf = call({ "UnitIsUnit" }, "raid" .. i, "player")
      if not (okSelf and isSelf == true) then add("raid" .. i, "group") end
    end
  elseif okGroup and group == true then
    for i = 1, 4 do add("party" .. i, "group") end
  end
  return classes
end

-- Weapons -------------------------------------------------------------------------------

-- The temporary enchants on an inventory slot. Returns enchant, layers:
-- enchant = { id, remaining (seconds, nil when hidden) } of the one the
-- weapon reports first (an imbue before a temporary enchant), false when
-- there is none, nil when the client can't say; layers = { imbue,
-- temporary } (each such an enchant or nil) when the client lists them
-- apart (C_Item.GetWeaponEnchantInfo), else nil. See Core/Weapons.lua.
local WEAPON_SLOT_ENUM = { [16] = 0, [17] = 1 } -- Enum.WeaponSlot
local TEMPORARY, IMBUE = 2, 3 -- Enum.ItemEnchantType
local function enchantOf(slot)
  local okList, list = call({ "C_Item.GetWeaponEnchantInfo" }, WEAPON_SLOT_ENUM[slot])
  if okList and type(list) == "table" and not Game.IsSecret(list) then
    local layers, hidden = {}, false
    for _, e in pairs(list) do
      if Game.IsSecret(e) then
        hidden = true -- an entry the client hides (in combat): its layer is unknown
      elseif type(e) == "table" then
        local has, kind = e.hasEnchant, plain(e.enchantType, "number")
        local id = plain(e.enchantID, "number")
        if kind == nil and id then kind = ns.Weapons.IMBUE_ENCHANTS[id] and IMBUE or TEMPORARY end
        -- A hidden hasEnchant counts as an enchant of unknown time, like a
        -- hidden C_PaperDollInfo answer (the time is estimated in Main).
        if Game.IsSecret(has) and kind == nil then hidden = true
        elseif Game.IsSecret(has) or plain(has, "boolean") then
          local ms = plain(e.timeLeft, "number")
          local entry = { id = id, remaining = ms and ms / 1000 or nil }
          if kind == IMBUE then layers.imbue = layers.imbue or entry
          elseif kind == TEMPORARY or kind == nil then layers.temporary = layers.temporary or entry end
        end
      end
    end
    if hidden then
      layers.imbue = layers.imbue or { remaining = nil }
      layers.temporary = layers.temporary or { remaining = nil }
    end
    return layers.imbue or layers.temporary or false, layers
  end
  local ok, info = call({ "C_PaperDollInfo.GetTemporaryEnchantmentInfo" }, slot)
  if ok then
    if info == nil then return false end
    if Game.IsSecret(info) or type(info) ~= "table" then return { remaining = nil } end
    local id, ms = plain(info.enchantID, "number"), plain(info.remainingTimeMs, "number")
    return { id = id, remaining = ms and ms / 1000 or nil }
  end
  local r = { call({ "GetWeaponEnchantInfo" }) }
  if not r[1] then return nil end
  local base = slot == 16 and 2 or 6
  local has = plain(r[base], "boolean")
  if has == false then return false end
  if has == nil then return nil end
  local ms = plain(r[base + 1], "number")
  return { id = plain(r[base + 3], "number"), remaining = ms and ms / 1000 or nil }
end

-- What is in the main and off hand: a list of { slot, itemID, gear =
-- { classID, subclassID } (nil: empty), enchant (enchantOf; nil: none or
-- unknown), layers (enchantOf) }.
function Game.WeaponSlots()
  local list = {}
  for _, slot in ipairs({ 16, 17 }) do
    local entry = { slot = slot }
    local ok, id = call({ "GetInventoryItemID" }, "player", slot)
    id = ok and plain(id, "number") or nil
    if id then
      entry.itemID = id
      local okInfo, _, _, _, _, _, classID, subclassID = call({ "C_Item.GetItemInfoInstant", "GetItemInfoInstant" }, id)
      if okInfo then entry.gear = { classID = plain(classID, "number"), subclassID = plain(subclassID, "number") } end
      local e, layers = enchantOf(slot)
      if e then entry.enchant = e end
      entry.layers = layers
    end
    list[#list + 1] = entry
  end
  return list
end

-- The name of the temporary enchant on a slot as the item's tooltip shows it
-- ("Sharpened +8" from "Sharpened +8 (29 min)"), or nil. skip(name) = true
-- passes over a line (a weapon can show two: an imbue and an oil).
function Game.WeaponEnchantText(slot, skip)
  local ok, data = call({ "C_TooltipInfo.GetInventoryItem" }, "player", slot)
  if not ok or type(data) ~= "table" or Game.IsSecret(data) or type(data.lines) ~= "table" then return nil end
  for _, line in ipairs(data.lines) do
    local text = type(line) == "table" and plain(line.leftText, "string")
    local name = text and text:match("^(.-) %(%d+ ?%a+%)$")
    if name and name ~= "" and not (skip and skip(name)) then return name end
  end
  return nil
end

-- Says yes to the game's own "Do you want to replace ...?" (the player said
-- yes on SnackBar's popup just before). Whether it worked shows on the weapon.
function Game.ReplaceEnchant()
  return (call({ "C_Item.ReplaceEnchant", "ReplaceEnchant" }))
end

-- Closes the game's "Do you want to replace ...?" dialog.
function Game.HideReplaceDialog()
  call({ "StaticPopup_Hide" }, "REPLACE_ENCHANT")
end

-- Whether this phase of a click (down = pressed, else released) is the one a
-- secure button acts on: it registers both, and the client uses one of them
-- by the setting ActionButtonUseKeyDown (pressed when on). Unreadable: released.
function Game.IsActionPhase(down)
  local ok, keyDown = call({ "C_CVar.GetCVarBool", "GetCVarBool" }, "ActionButtonUseKeyDown")
  keyDown = ok and plain(keyDown, "boolean") or false
  return (down == true) == keyDown
end

-- Is the left mouse button held? Unreadable: no.
function Game.LeftButtonDown()
  local ok, down = call({ "IsMouseButtonDown" }, "LeftButton")
  return ok and plain(down, "boolean") == true
end

-- Runs fn after seconds (C_Timer), or never on a client without it.
function Game.After(seconds, fn)
  call({ "C_Timer.After" }, seconds, fn)
end

-- UNIT_SPELLCAST_SUCCEEDED's spell ID when it is the player's and readable.
function Game.CastSpell(unit, _, spellID)
  if plain(unit, "string") ~= "player" then return nil end
  return plain(spellID, "number")
end

-- The arrow cross as the mouse cursor, or the usual one again. Call it on every
-- frame while it should stay: the client changes the cursor by itself.
local crossed = false
function Game.MoveCursor(on)
  if on then
    crossed = true
    local ok, set = call({ "SetCursor" }, "UI_MOVE_CURSOR")
    if ok and set == false then call({ "SetCursor" }, "Interface\\CURSOR\\UI-Cursor-Move") end
  elseif crossed then
    crossed = false
    call({ "SetCursor" }, nil)
  end
end

-- Registers EVENTS on frame; returns { [event] = true } for those the client
-- knows (registering an unknown event is an error).
function Game.Watch(frame)
  local registered = {}
  for _, event in ipairs(Game.EVENTS) do
    local ok
    if UNIT_EVENTS[event] and frame.RegisterUnitEvent then ok = pcall(frame.RegisterUnitEvent, frame, event, "player") end
    if not ok then ok = pcall(frame.RegisterEvent, frame, event) end
    if ok then registered[event] = true end
  end
  return registered
end
