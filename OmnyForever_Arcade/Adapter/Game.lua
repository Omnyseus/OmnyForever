-- Arcade: every other client call, each guarded so a missing API on Forever
-- does not break the Module.
local _, ns = ...

local Game = {}
ns.Game = Game

-- Calls the client function fn (a global that may be missing on this
-- client) protected; its first two results, or nothing when it is missing or errors.
local function call(fn, ...)
  if type(fn) ~= "function" then return end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
end

function Game.Now() return call(GetTime) or 0 end
function Game.Time() return call(time) or 0 end
function Game.Random() return math.random() end

-- WoW Forever characters carry a surname: UnitName hands it back as its
-- second value (retail: the realm), and whispers need "First Surname"
-- (Forever has no realms; EllesmereUI reads names the same way).
local function separator()
  local c = Constants and Constants.CharacterNameSeparatorConsts
  return c and c.CHARACTERNAME_SURNAME_SEPARATOR or " "
end

local function isSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) == true end

-- The full name from a UnitName-like function for unit, nil when unreadable.
local function fullName(fn, unit)
  local first, surname = call(fn, unit)
  if isSecret(first) or type(first) ~= "string" or first == "" then return nil end
  if not isSecret(surname) and type(surname) == "string" and surname ~= "" then
    local tail = separator() .. surname
    if first:sub(-#tail) ~= tail then first = first .. tail end
  end
  return first
end

-- The player's full name (with the surname, whatever the "show my surname" option says).
function Game.Me() return fullName(UnitNameUnmodified or UnitName, "player") end

-- The player's class token ("PALADIN").
function Game.Class() return (select(2, call(UnitClass, "player"))) end

function Game.InCombat()
  return call(InCombatLockdown) == true or call(UnitAffectingCombat, "player") == true
end

-- In a dungeon, raid, battleground or arena.
function Game.InInstance()
  local inside, kind = call(IsInInstance)
  return inside == true and kind ~= nil and kind ~= "none"
end

-- A unit's name as whispers need it ("Un Ravell").
local function unitName(unit) return fullName(UnitName, unit) end

local function isOtherPlayer(unit)
  return call(UnitExists, unit) == true and call(UnitIsUnit, unit, "player") ~= true
end

-- The other members of the party or raid: { name, class }, sorted by name.
function Game.GroupMembers()
  local list = {}
  local function add(unit)
    if not isOtherPlayer(unit) then return end
    local name = unitName(unit)
    if name then list[#list + 1] = { name = name, class = select(2, call(UnitClass, unit)) } end
  end
  if call(IsInRaid) == true then
    for i = 1, (call(GetNumGroupMembers) or 0) do add("raid" .. i) end
  elseif call(IsInGroup) == true then
    for i = 1, 4 do add("party" .. i) end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- The name of the target when it is another player, else nil.
function Game.TargetPlayer()
  if not isOtherPlayer("target") or call(UnitIsPlayer, "target") ~= true then return nil end
  return unitName("target")
end

-- Whether the player is in a party or raid (for /oa debug).
function Game.InGroup() return call(IsInGroup) == true end

-- "ffRRGGBB" of a class, nil when unknown.
function Game.ClassColor(class)
  local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
  return c and c.colorStr or nil
end

-- The class icon atlas file and its coordinates (left, right, top, bottom), nil when unknown.
Game.CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
function Game.ClassIconCoords(class)
  local c = CLASS_ICON_TCOORDS and class and CLASS_ICON_TCOORDS[class]
  if c then return c[1], c[2], c[3], c[4] end
end

-- Sounds by SOUNDKIT key; a key this client lacks stays silent (see /oa debug).
-- Sounds by SOUNDKIT key, the first key this client has (IG_QUEST_FAILED is missing on Forever).
Game.SOUNDS = {
  challenge = { "READY_CHECK" }, reveal = { "IG_ABILITY_PAGE_TURN" }, stun = { "RAID_WARNING" },
  win = { "IG_QUEST_LIST_COMPLETE" }, pick = { "IG_MAINMENU_OPTION_CHECKBOX_ON" },
  lock = { "IG_MAINMENU_OPTION_CHECKBOX_OFF", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
  loss = { "IG_QUEST_FAILED", "IG_QUEST_LOG_ABANDON_QUEST", "IG_PLAYER_INVITE_DECLINE", "IG_SPELLBOOK_CLOSE" },
}

-- The SOUNDKIT key used for what, nil when the client has none of them.
function Game.SoundKey(what)
  if type(SOUNDKIT) ~= "table" then return nil end
  for _, key in ipairs(Game.SOUNDS[what] or {}) do
    if SOUNDKIT[key] then return key end
  end
end

function Game.Sound(what)
  local key = Game.SoundKey(what)
  if key then call(PlaySound, SOUNDKIT[key]) end
end

-- An emote token ("CHEER", "BOW"), false when the client refused it.
function Game.Emote(token)
  if type(DoEmote) ~= "function" then return false end
  return (pcall(DoEmote, token))
end

-- Whether emotes can be done (for /oa debug).
function Game.CanEmote() return type(DoEmote) == "function" end

function Game.After(seconds, fn)
  if C_Timer and C_Timer.After then C_Timer.After(seconds, fn) end
end
