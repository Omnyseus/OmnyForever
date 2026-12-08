-- NeedyGreedy: what the Board and the History need from the client besides
-- the loot history: the time and date, the player's character and class,
-- item icons and class colours. Every call is guarded like the loot
-- history's (a function may be missing on WoW Forever, a value may be secret).
local _, ns = ...

local Game = {}
ns.Game = Game

local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Seconds since an arbitrary point (GetTime()); 0 when the client gives none.
function Game.Now()
  local ok, now = pcall(GetTime)
  return ok and type(now) == "number" and now or 0
end

-- Seconds since 1970 (time()), the time a Drop is stored at; nil when the client gives none.
function Game.Time()
  local ok, now = pcall(time)
  if ok and type(now) == "number" and not ns.LootHistory.IsSecret(now) then return now end
end

-- A stored Drop's time (seconds since 1970) as "05.12. 21:14" in local time;
-- nil when the client cannot write it.
function Game.DateText(t)
  local ok, v = pcall(date, "%d.%m. %H:%M", t)
  if ok and type(v) == "string" then return v end
end

-- The text fn(...) returns, nil when fn is missing or errors, or the text is secret or empty.
local function text(fn, ...)
  local ok, v = pcall(fn, ...)
  if ok and not ns.LootHistory.IsSecret(v) and type(v) == "string" and v ~= "" then return v end
end

-- The player's character as "Name-Realm" (the realm without spaces, as the
-- game writes it in names); nil when the client gives no name.
function Game.Character()
  local name, realm = text(UnitName, "player"), text(GetRealmName)
  if name and realm then return name .. "-" .. realm:gsub("%s", "") end
  return name
end

-- The player's class ("PALADIN"), nil when the client does not give it.
function Game.Class()
  local ok, _, class = pcall(UnitClass, "player")
  if ok and not ns.LootHistory.IsSecret(class) and type(class) == "string" then return class end
end

-- The icon of an item (known before the item is cached); a question mark for
-- an unknown or secret item.
function Game.ItemIcon(itemID)
  if type(itemID) ~= "number" then return QUESTION_MARK end
  -- WoW Forever has it under C_Item, older clients as a global.
  for _, fn in ipairs({ C_Item and C_Item.GetItemIconByID or false, GetItemIcon or false }) do
    if type(fn) == "function" then
      local ok, icon = pcall(fn, itemID)
      if ok and icon ~= nil and not ns.LootHistory.IsSecret(icon) then return icon end
    end
  end
  return QUESTION_MARK
end

-- "ffRRGGBB" of a class ("WARRIOR"), nil when the client does not know it.
function Game.ClassColor(class)
  if type(class) ~= "string" then return nil end
  local c = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class]
  if type(c) ~= "table" then return nil end
  if type(c.colorStr) == "string" then return c.colorStr end
  if type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" then
    return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
  end
end

-- "ffRRGGBB" of an item's quality (cached items only), nil when the client does not know it.
function Game.QualityColor(itemID)
  if type(itemID) ~= "number" then return nil end
  local get = (C_Item and C_Item.GetItemQualityByID) or false
  if type(get) ~= "function" then return nil end
  local ok, quality = pcall(get, itemID)
  if not ok or type(quality) ~= "number" or ns.LootHistory.IsSecret(quality) then return nil end
  local c = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
  if type(c) ~= "table" then return nil end
  if type(c.hex) == "string" then return (c.hex:gsub("^|c", "")) end
  if type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" then
    return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
  end
end

-- Shows the item tooltip of link at owner (nothing for an unknown or secret item).
function Game.ShowItemTooltip(owner, link)
  if type(link) ~= "string" or not link:find("item:", 1, true) then return end
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  pcall(GameTooltip.SetHyperlink, GameTooltip, link)
  GameTooltip:Show()
end

function Game.HideItemTooltip()
  GameTooltip:Hide()
end

-- The art of each Pick as the game's roll buttons draw it: the dice (Need),
-- the coin (Greed), the cross (Pass) and the ready check's waiting mark.
-- The roll toast atlas where the client has it, else the classic button file.
local PICK_ART = {
  Need = { atlas = "lootroll-toast-icon-need-up", file = "Interface\\Buttons\\UI-GroupLoot-Dice-Up" },
  Greed = { atlas = "lootroll-toast-icon-greed-up", file = "Interface\\Buttons\\UI-GroupLoot-Coin-Up" },
  Pass = { atlas = "lootroll-toast-icon-pass-up", file = "Interface\\Buttons\\UI-GroupLoot-Pass-Up" },
  Waiting = { file = "Interface\\RaidFrame\\ReadyCheck-Waiting" },
}

local PIN_ATLAS = "Waypoint-MapPin-ChatIcon"

local function hasAtlas(atlas)
  if not (atlas and C_Texture and type(C_Texture.GetAtlasInfo) == "function") then return false end
  local ok, info = pcall(C_Texture.GetAtlasInfo, atlas)
  return ok and type(info) == "table"
end

-- Draws pick's art into texture; false (texture left alone) for a Pick
-- without art (the "?" group).
function Game.PickIcon(texture, pick)
  local art = PICK_ART[pick]
  if not art then return false end
  if hasAtlas(art.atlas) and type(texture.SetAtlas) == "function" then
    texture:SetAtlas(art.atlas)
  else
    texture:SetTexture(art.file)
  end
  return true
end

-- Draws the game's map pin into texture (the Stats' Pinned Players); false
-- (texture left alone) when the client has no such atlas.
function Game.PinIcon(texture)
  if hasAtlas(PIN_ATLAS) and type(texture.SetAtlas) == "function" then
    texture:SetAtlas(PIN_ATLAS)
    return true
  end
  return false
end
