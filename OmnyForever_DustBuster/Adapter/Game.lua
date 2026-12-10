-- DustBuster: everything it needs from the client: an item's info (class,
-- quality, item level, vendor price, bind type), whether an item in a
-- tooltip is bound, the character's name and enchanting skill, and events.
-- Every call is guarded: a function may be missing on WoW Forever, an event
-- may not exist (registering it would error) and a value may be secret
-- (issecretvalue).
local _, ns = ...

local Game = {}
ns.Game = Game

-- The skill line ID of enchanting, and the spell whose name is the skill's
-- name in the client's language (Enchanting, rank Apprentice).
Game.ENCHANTING_SKILL = 333
Game.ENCHANTING_SPELL = 7411

-- Whether the client hides v from AddOns.
function Game.IsSecret(v)
  if type(issecretvalue) ~= "function" then return false end
  local ok, secret = pcall(issecretvalue, v)
  return ok and secret == true
end

local function readable(v, kind)
  if not Game.IsSecret(v) and type(v) == kind then return v end
end

-- What the client knows of an item (its ID or link): { id, link, class,
-- quality, level, vendor, bind }; nil and why ("missing", "error", "not
-- loaded") when it does not know it yet (asking makes it load).
function Game.Item(item)
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(info) ~= "function" then return nil, "missing" end
  local ok, name, link, quality, level, _, _, _, _, _, _, vendor, class, _, bind = pcall(info, item)
  if not ok then return nil, "error" end
  if readable(name, "string") == nil then return nil, "not loaded" end
  local id = type(item) == "number" and item or nil
  if not id and readable(link, "string") then id = tonumber(link:match("item:(%d+)")) end
  return {
    id = id, link = readable(link, "string"), quality = readable(quality, "number"), level = readable(level, "number"),
    vendor = readable(vendor, "number"), class = readable(class, "number"), bind = readable(bind, "number"),
  }
end

-- Whether the item a tooltip shows is bound, from the tooltip's own data:
-- its item GUID (the client's bound state), else a "Soulbound" line. nil
-- when neither says (an item link: the bind type decides).
function Game.TooltipBound(data)
  if type(data) ~= "table" then return nil end
  local guid = readable(data.guid, "string")
  if guid and C_Item and type(C_Item.GetItemLocation) == "function" and type(C_Item.IsBound) == "function" then
    local ok, location = pcall(C_Item.GetItemLocation, guid)
    if ok and location then
      local okBound, bound = pcall(C_Item.IsBound, location)
      if okBound and type(bound) == "boolean" and not Game.IsSecret(bound) then return bound end
    end
  end
  local soulbound = readable(ITEM_SOULBOUND, "string") or "Soulbound"
  if type(data.lines) == "table" then
    for _, line in ipairs(data.lines) do
      if type(line) == "table" and readable(line.leftText, "string") == soulbound then return true end
    end
  end
  return nil
end

-- The item in bag slot (bag, slot), as a bag slot's info gives it
-- ({ itemID, isBound }, from the client or from EllesmereUIBags): its ID
-- and whether it is bound; nil for what is empty, unknown or secret.
function Game.SlotInfo(info)
  if type(info) ~= "table" or Game.IsSecret(info) then return nil end
  return readable(info.itemID, "number"), readable(info.isBound, "boolean")
end

-- The item in bag slot (bag, slot): its ID and whether it is bound (see SlotInfo).
function Game.Slot(bag, slot)
  if not (C_Container and type(C_Container.GetContainerItemInfo) == "function") then return nil end
  local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
  if ok then return Game.SlotInfo(info) end
end

-- The character's enchanting skill: a number, nil when it has none or the
-- client does not say; second result: how it was read, for /dust debug;
-- third: whether the client answered (false: the skills could not be read,
-- e.g. not loaded yet, and a nil skill says nothing).
function Game.EnchantingSkill()
  local byID = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
  if type(byID) == "function" then
    local ok, info = pcall(byID, Game.ENCHANTING_SKILL)
    -- No table: the character does not have the skill line.
    if ok and info == nil then return nil, "C_SkillInfo.GetSkillLineInfoByID: no skill line", true end
    if ok and type(info) == "table" then
      local rank = readable(info.rank, "number")
      if rank and rank > 0 then return rank, "C_SkillInfo.GetSkillLineInfoByID", true end
      return nil, "C_SkillInfo.GetSkillLineInfoByID: no rank", true
    end
  end
  -- Older clients: the skill lines by the skill's name.
  local spellName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  local okName, name = false, nil
  if type(spellName) == "function" then okName, name = pcall(spellName, Game.ENCHANTING_SPELL) end
  if okName and readable(name, "string") and type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
    local okCount, count = pcall(GetNumSkillLines)
    if okCount and type(count) == "number" and count > 0 then
      for i = 1, count do
        local ok, lineName, _, _, rank = pcall(GetSkillLineInfo, i)
        if ok and lineName == name and readable(rank, "number") then return rank, "GetSkillLineInfo", true end
      end
      return nil, "GetSkillLineInfo: no enchanting", true
    end
  end
  return nil, "skills not readable", false
end

-- The player's character: first name and surname (WoW Forever has no realms
-- and gives the surname as UnitName's second result); nil when unknown.
function Game.Character()
  if type(UnitName) ~= "function" then return nil end
  local ok, name, surname = pcall(UnitName, "player")
  if not ok or Game.IsSecret(name) or Game.IsSecret(surname) then return nil end
  name, surname = readable(name, "string"), readable(surname, "string")
  if name and surname and surname ~= "" then return name .. " " .. surname end
  return name
end

-- The spell Disenchant.
Game.DISENCHANT_SPELL = 13262

-- The game clock in seconds (GetTime), for the time between a cast and its
-- loot; 0 when the client gives none.
function Game.Clock()
  local ok, t = pcall(GetTime)
  if ok and readable(t, "number") then return t end
  return 0
end

-- The local calendar day "YYYY-MM-DD"; nil when the client gives none.
function Game.Today()
  local ok, d = pcall(date, "%Y-%m-%d")
  if ok then return readable(d, "string") end
end

-- The ID of the bag item the client has locked (the one a cast like
-- Disenchant is on): the first locked Disenchantable Item in bags 0-4, else
-- the first locked item at all (one whose info is not loaded yet); nil when
-- none. Another item locked at the same time (being moved) may be taken.
function Game.LockedItem()
  if not (C_Container and type(C_Container.GetContainerNumSlots) == "function"
    and type(C_Container.GetContainerItemInfo) == "function") then return nil end
  local first
  for bag = 0, 4 do
    local okN, n = pcall(C_Container.GetContainerNumSlots, bag)
    for slot = 1, (okN and readable(n, "number")) or 0 do
      local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
      if ok and type(info) == "table" and readable(info.isLocked, "boolean") then
        local id = readable(info.itemID, "number")
        if id and ns.Table.Bucket(Game.Item(id)) then return id end
        first = first or id
      end
    end
  end
  return first
end

-- What the open loot window holds: { { id, count }, ... } (items only, no
-- money); empty when there is none or it cannot be read.
function Game.LootMaterials()
  local out = {}
  if type(GetNumLootItems) ~= "function" then return out end
  local okN, n = pcall(GetNumLootItems)
  for i = 1, (okN and readable(n, "number")) or 0 do
    local okLink, link = pcall(GetLootSlotLink, i)
    local okInfo, _, _, count = pcall(GetLootSlotInfo, i)
    link = okLink and readable(link, "string")
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then out[#out + 1] = { id = id, count = (okInfo and readable(count, "number")) or 1 } end
  end
  return out
end

-- Seconds since 1970 (time()); 0 when the client gives none.
function Game.Now()
  local ok, now = pcall(time)
  if ok and readable(now, "number") then return now end
  return 0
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
