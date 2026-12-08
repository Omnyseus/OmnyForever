-- BetaCarrot: thin WoW API adapter. Reads the game state into a plain
-- snapshot for the core and carries out the core's actions. No decisions here.
local _, ns = ...

local Slots = ns.Slots

local WoW = {}
ns.WoW = WoW

local NUM_BAGS = NUM_BAG_SLOTS or 4
local ITEM_CLASS_WEAPON, ITEM_SUBCLASS_FISHING_POLE = 2, 20

-- Container API: modern engine (C_Container) or the classic globals.
local Container = {}
if C_Container and C_Container.GetContainerNumSlots then
  Container.NumSlots = C_Container.GetContainerNumSlots
  Container.ItemID = C_Container.GetContainerItemID
  Container.Pickup = C_Container.PickupContainerItem
else
  Container.NumSlots = GetContainerNumSlots
  Container.ItemID = GetContainerItemID or function(bag, slot)
    local link = GetContainerItemLink(bag, slot)
    return link and tonumber(link:match("item:(%d+)"))
  end
  Container.Pickup = PickupContainerItem
end
WoW.Container = Container

-- Item API: WoW Forever 1.60 only has some of these under C_Item, older
-- clients only as globals. Pick whichever exists.
local function pick(globalFn, namespace, name)
  if globalFn then return globalFn, "global" end
  if namespace and namespace[name] then return namespace[name], "C_Item" end
  return nil, "missing"
end
local Item = {}
Item.GetInfo, Item.GetInfoSource = pick(GetItemInfo, C_Item, "GetItemInfo")
Item.GetInfoInstant, Item.GetInfoInstantSource = pick(GetItemInfoInstant, C_Item, "GetItemInfoInstant")
Item.EquipByName, Item.EquipByNameSource = pick(EquipItemByName, C_Item, "EquipItemByName")
WoW.Item = Item

local function itemInfo(itemID)
  if Item.GetInfo then return Item.GetInfo(itemID) end
end

-- equipLoc, icon, classID, subClassID of an item (works for uncached items
-- when GetItemInfoInstant exists).
local function itemInfoInstant(itemID)
  if Item.GetInfoInstant then
    local _, _, _, equipLoc, icon, classID, subClassID = Item.GetInfoInstant(itemID)
    return equipLoc, icon, classID, subClassID
  end
  local _, _, _, _, _, _, _, _, equipLoc, icon, _, classID, subClassID = itemInfo(itemID)
  return equipLoc, icon, classID, subClassID
end

function WoW.FitsSlot(itemID, slot)
  local equipLoc = itemInfoInstant(itemID)
  return equipLoc ~= nil and Slots.EQUIP_LOCS[slot][equipLoc] == true
end

function WoW.IsTwoHanded(itemID)
  return itemInfoInstant(itemID) == "INVTYPE_2HWEAPON"
end

function WoW.IsFishingPole(itemID)
  if not itemID then return false end
  local _, _, classID, subClassID = itemInfoInstant(itemID)
  return classID == ITEM_CLASS_WEAPON and subClassID == ITEM_SUBCLASS_FISHING_POLE
end

function WoW.ItemIcon(itemID)
  local _, icon = itemInfoInstant(itemID)
  return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Item quality (0 = poor … 5 = legendary), nil while unknown.
function WoW.ItemQuality(itemID)
  if C_Item and C_Item.GetItemQualityByID then return C_Item.GetItemQualityByID(itemID) end
  local _, _, quality = itemInfo(itemID)
  return quality
end

-- Item name (or link when `asLink`), with a fallback while the item is not cached.
function WoW.ItemName(itemID, asLink)
  local name, link = itemInfo(itemID)
  if asLink and link then return link end
  return name or ("item #" .. tostring(itemID))
end

-- Display text for one Assignment entry (nil = Unchanged).
function WoW.AssignmentText(itemID)
  return itemID and WoW.ItemName(itemID) or "Unchanged"
end

function WoW.IsMounted()
  return IsMounted() and true or false
end

function WoW.InCombat()
  return (InCombatLockdown() or UnitAffectingCombat("player")) and true or false
end

-- { [slot] = itemID } for the managed Equipment Slots.
function WoW.Equipped()
  local equipped = {}
  for _, slot in ipairs(Slots.ORDER) do equipped[slot] = GetInventoryItemID("player", slot) end
  return equipped
end

-- { [itemID] = { bag, slot } } for every item in the backpack and bags (not the bank).
local function bagIndex()
  local index = {}
  for bag = 0, NUM_BAGS do
    for slot = 1, (Container.NumSlots(bag) or 0) do
      local itemID = Container.ItemID(bag, slot)
      if itemID and not index[itemID] then index[itemID] = { bag, slot } end
    end
  end
  return index
end

-- Last gathering mouseover, set via WatchGatheringTooltip: { kind, at }.
WoW.gathering = nil
-- Last inspected world tooltip, for /carrot debug: { lines, kind }.
WoW.lastTooltip = nil

function WoW.World()
  local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
  if not instanceType and IsInInstance then
    local _, kind = IsInInstance()
    instanceType = kind
  end
  local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  return {
    fishingPole = WoW.IsFishingPole(GetInventoryItemID("player", Slots.MAIN_HAND)),
    gathering = WoW.gathering,
    mounted = WoW.IsMounted(),
    onTaxi = UnitOnTaxi("player") and true or false,
    inCombat = WoW.InCombat(),
    instanceType = instanceType,
    instanceID = instanceID,
    mapID = mapID,
    zoneText = GetRealZoneText(),
    subZoneText = GetSubZoneText and GetSubZoneText() or nil,
  }
end

-- True while an equipment change cannot be issued safely right now.
function WoW.Busy()
  if CursorHasItem and CursorHasItem() then return true end
  if IsInventoryItemLocked then
    for _, slot in ipairs(Slots.ORDER) do
      if IsInventoryItemLocked(slot) then return true end
    end
  end
  return false
end

function WoW.Snapshot(db)
  local bags, twoHanded = {}, {}
  for itemID in pairs(bagIndex()) do
    bags[itemID] = true
    if WoW.IsTwoHanded(itemID) then twoHanded[itemID] = true end
  end
  local equipped = WoW.Equipped()
  for _, itemID in pairs(equipped) do
    if WoW.IsTwoHanded(itemID) then twoHanded[itemID] = true end
  end
  return {
    paused = db.paused,
    now = GetTime(),
    settings = db,
    world = WoW.World(),
    equipped = equipped,
    bags = bags,
    twoHanded = twoHanded,
    busy = WoW.Busy(),
  }
end

-- Carries out the core's actions and returns the ones it issued. After a slot
-- exchange it stops: both slots are locked until the server confirms, and the
-- next evaluation issues the rest.
function WoW.Execute(actions)
  local done = {}
  for _, action in ipairs(actions) do
    done[#done + 1] = action
    if action.kind == "swapSlots" then
      local a, b = action.slots[1], action.slots[2]
      PickupInventoryItem(a)
      PickupInventoryItem(b)
      -- If the client handed us the former item of slot b, put it into slot a.
      if CursorHasItem and CursorHasItem() then PickupInventoryItem(a) end
      break
    elseif action.kind == "equip" then
      if Item.EquipByName then
        Item.EquipByName(action.itemID, action.slot)
      else
        local where = bagIndex()[action.itemID]
        if where then
          Container.Pickup(where[1], where[2])
          PickupInventoryItem(action.slot)
          ClearCursor()
        end
      end
    end
  end
  return done
end

-- All items that fit an Equipment Slot, from the bags and equipped, unique by
-- item ID, sorted by name.
function WoW.ItemsFor(slot)
  local seen, list = {}, {}
  local function add(itemID)
    if itemID and not seen[itemID] and WoW.FitsSlot(itemID, slot) then
      seen[itemID] = true
      list[#list + 1] = { itemID = itemID, name = WoW.ItemName(itemID), icon = WoW.ItemIcon(itemID) }
    end
  end
  for _, itemID in pairs(WoW.Equipped()) do add(itemID) end
  for itemID in pairs(bagIndex()) do add(itemID) end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- Calls onGathering(kind) whenever the mouse is over something gatherable
-- out of combat (ore vein, herb, gatherable corpse). Only world tooltips
-- count: not items, not living units.
function WoW.WatchGatheringTooltip(onGathering)
  local function inspect()
    if not GameTooltip:IsShown() or WoW.InCombat() then return end
    if GameTooltip:GetOwner() ~= UIParent then return end
    if GameTooltip.GetItem and GameTooltip:GetItem() then return end
    if UnitExists("mouseover") and not UnitIsDead("mouseover") then return end
    local lines = {}
    for i = 1, GameTooltip:NumLines() do
      local line = _G["GameTooltipTextLeft" .. i]
      local text = line and line:GetText()
      -- Tooltip text can be a secret value (Midnight restrictions); addons
      -- may not inspect it, so such lines become "" (keeps line positions).
      if text and issecretvalue and issecretvalue(text) then text = "" end
      if text then lines[#lines + 1] = text end
    end
    local kind = ns.Situations.GatheringKind(lines)
    WoW.lastTooltip = { lines = lines, kind = kind }
    if kind then onGathering(kind) end
  end
  GameTooltip:HookScript("OnShow", function()
    inspect()
    C_Timer.After(0, inspect) -- unit tooltips are filled after OnShow
  end)
end

-- Raw API values for /carrot debug.
function WoW.DebugInfo()
  local name, instanceType, difficultyID, difficultyName, maxPlayers, _, _, instanceID = GetInstanceInfo()
  local mainHand = GetInventoryItemID("player", Slots.MAIN_HAND)
  local _, _, classID, subClassID = itemInfoInstant(mainHand or 0)
  local tooltip = WoW.lastTooltip
  return {
    { "IsMounted()", tostring(IsMounted()) },
    { "UnitOnTaxi(\"player\")", tostring(UnitOnTaxi("player")) },
    { "InCombatLockdown()", tostring(InCombatLockdown()) },
    { "UnitAffectingCombat(\"player\")", tostring(UnitAffectingCombat("player")) },
    { "GetInstanceInfo()", string.format("name=%s type=%s difficultyID=%s (%s) maxPlayers=%s instanceID=%s",
        tostring(name), tostring(instanceType), tostring(difficultyID), tostring(difficultyName),
        tostring(maxPlayers), tostring(instanceID)) },
    { "C_Map.GetBestMapForUnit", tostring(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")) },
    { "GetRealZoneText()", tostring(GetRealZoneText()) },
    { "Main Hand", string.format("%s classID=%s subClassID=%s fishingPole=%s", tostring(mainHand),
        tostring(classID), tostring(subClassID), tostring(WoW.IsFishingPole(mainHand))) },
    { "Last world tooltip", tooltip and (table.concat(tooltip.lines, " / ") .. " -> " .. tostring(tooltip.kind)) or "none" },
    { "C_Container", tostring(C_Container ~= nil) },
    { "GetItemInfo", Item.GetInfoSource },
    { "GetItemInfoInstant", Item.GetInfoInstantSource },
    { "EquipItemByName", Item.EquipByNameSource },
    { "IsInventoryItemLocked", tostring(IsInventoryItemLocked ~= nil) },
  }
end
