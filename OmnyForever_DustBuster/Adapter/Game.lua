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

-- Whether the item in bag slot (bag, slot) is bound; nil when unknown.
function Game.SlotBound(bag, slot)
  if not (C_Container and type(C_Container.GetContainerItemInfo) == "function") then return nil end
  local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
  if ok and type(info) == "table" then
    local bound = readable(info.isBound, "boolean")
    return bound
  end
end

-- The character's enchanting skill: a number, nil when it has none (or the
-- client does not say); second result: how it was read, for /dust debug.
function Game.EnchantingSkill()
  local byID = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
  if type(byID) == "function" then
    local ok, info = pcall(byID, Game.ENCHANTING_SKILL)
    if ok and type(info) == "table" then
      local rank = readable(info.rank, "number")
      if rank and rank > 0 then return rank, "C_SkillInfo.GetSkillLineInfoByID" end
      return nil, "C_SkillInfo.GetSkillLineInfoByID: no rank"
    end
  end
  -- Older clients: the skill lines by the skill's name.
  local spellName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  local okName, name = false, nil
  if type(spellName) == "function" then okName, name = pcall(spellName, Game.ENCHANTING_SPELL) end
  if okName and readable(name, "string") and type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
    local okCount, count = pcall(GetNumSkillLines)
    for i = 1, (okCount and type(count) == "number") and count or 0 do
      local ok, lineName, _, _, rank = pcall(GetSkillLineInfo, i)
      if ok and lineName == name and readable(rank, "number") then return rank, "GetSkillLineInfo" end
    end
  end
  return nil, "no enchanting"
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

-- Registers `event` on `frame` when this client knows it; returns whether it did.
function Game.Register(frame, event)
  local isValid = C_EventUtils and C_EventUtils.IsEventValid
  if type(isValid) == "function" then
    local ok, valid = pcall(isValid, event)
    if ok and valid ~= true then return false end
  end
  return (pcall(frame.RegisterEvent, frame, event))
end
