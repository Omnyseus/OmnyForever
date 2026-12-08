-- BetaCarrot: what the Conditions editor and the zone picker show (pure Lua,
-- no WoW API). The changes themselves go through Settings.
--
-- Editor.Hint(definition | nil, key) -> text, never
--   The generated line under a Situation's heading ("Active when mounted and
--   in Durotar, The Barrens, Thousand Needles +6."). `never` is true when the
--   Situation can never be active (no Conditions, or a Condition without values).
-- Editor.EntryLabel(entry) / EntryTag(entry) / EntryDetail(entry)
--   A Place entry on a chip: its text, the NAME / ID / HERE tag (nil for a
--   Zone List entry) and the tooltip lines.
-- Editor.PickerRows(values, search, collapsed) -> the zone picker's rows (below)
-- Editor.AddedMessage(text | nil, entry, added) -> the picker's one-line message
-- Editor.DeleteQuestion(definition, gearCount) -> the Delete popup's question and detail line
-- Editor.PresetButtonLabel(deletedCount) -> "+ Preset (n)" / "+ Preset"
-- Editor.BLOCK_NAME / BLOCK_DESC / VALUES / VALUE_NAME: the grid's texts.
local _, ns = ...

local Editor = {}
ns.Editor = Editor

-- More Places than this are cut to the first three and "+n".
local PLACES_SHOWN = 4

-- Building Blocks as the editor names them, in display order (Conditions.BLOCKS).
Editor.BLOCK_NAME = {
  Mounted = "Mounted", InstanceType = "Instance Type", Place = "Place", FishingPole = "Fishing Pole",
  Gathering = "Gathering",
}

-- The one-line description under a building block's name in the grid.
Editor.BLOCK_DESC = {
  Mounted = "On a mount. Flight paths do not count.",
  InstanceType = "Where you are.",
  Place = "Zones, instances, names. In an instance only instances match, outside only zones.",
  FishingPole = "A fishing pole in your Main Hand.",
  Gathering = "Mouseover out of combat, holds 10 s.",
}

-- The values the grid offers per building block (Place: the zone picker).
Editor.VALUES = {
  InstanceType = { "OpenWorld", "Dungeon", "Raid", "Battleground" },
  Gathering = { "Mining", "Herbalism", "Skinning" },
}
Editor.VALUE_NAME = {
  OpenWorld = "Open World", Dungeon = "Dungeon", Raid = "Raid", Battleground = "Battleground",
  Mining = "Mining", Herbalism = "Herbalism", Skinning = "Skinning",
}

-- How a value reads in the hint.
local VALUE_PHRASE = {
  OpenWorld = "the open world", Dungeon = "a dungeon", Raid = "a raid", Battleground = "a battleground",
  Mining = "ore veins", Herbalism = "herbs", Skinning = "skinnable corpses",
}

-- A Place entry's text on a chip and in the hint: a list or current entry by
-- its (enUS) name, a typed name in quotes, a typed number as it is.
function Editor.EntryLabel(entry)
  if entry.kind == "name" then return '"' .. entry.text .. '"' end
  if entry.kind == "id" then return tostring(entry.id) end
  if entry.kind == "current" then return entry.name or ("map ID " .. tostring(entry.mapID)) end
  return entry.names[1]
end

-- The small tag on a chip: nil for a Zone List entry.
local TAG = { name = "NAME", id = "ID", current = "HERE" }
function Editor.EntryTag(entry)
  return TAG[entry.kind]
end

-- The tooltip lines of a chip (and of a "Your entries" row in the picker).
function Editor.EntryDetail(entry)
  local kind = entry.kind
  if kind == "zone" or kind == "instance" then
    local id = kind == "zone" and ("Zone, map ID " .. entry.mapID) or ("Instance, instance ID " .. entry.instanceID)
    return { entry.names[1] .. " / " .. (entry.names[2] or entry.names[1]), id }
  elseif kind == "current" then
    local where = entry.instanceID and ("instance ID " .. entry.instanceID .. " (an instance)")
      or ("map ID " .. tostring(entry.mapID) .. " (a zone)")
    return { Editor.EntryLabel(entry), "Taken from where you stood: " .. where }
  elseif kind == "id" then
    return { "Number " .. entry.id, "Matches the map ID outside instances, the instance ID inside." }
  end
  return { "Name " .. Editor.EntryLabel(entry),
    "Matches the zone or subzone name outside instances, the instance name inside; any case." }
end

local function placeList(values)
  local labels = {}
  for _, entry in ipairs(values) do labels[#labels + 1] = Editor.EntryLabel(entry) end
  if #labels > PLACES_SHOWN then
    return table.concat(labels, ", ", 1, PLACES_SHOWN - 1) .. " +" .. (#labels - PLACES_SHOWN + 1)
  end
  return table.concat(labels, ", ")
end

local function valueList(values)
  local phrases = {}
  for _, value in ipairs(values) do phrases[#phrases + 1] = VALUE_PHRASE[value] or tostring(value) end
  return table.concat(phrases, " or ")
end

local function nt(c) return c.negated and "not " or "" end

local PHRASE = {
  Mounted = function(c) return nt(c) .. "mounted" end,
  InstanceType = function(c) return nt(c) .. "in " .. valueList(c.values) end,
  Place = function(c) return nt(c) .. "in " .. placeList(c.values) end,
  FishingPole = function(c) return nt(c) .. "holding a fishing pole" end,
  Gathering = function(c) return nt(c) .. "hovering " .. valueList(c.values) end,
}

local function joinNames(names)
  if #names == 1 then return names[1] end
  return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

function Editor.Hint(definition, key)
  if key == ns.Situations.OPEN_WORLD then
    return "Always active; base equipment, adopts items you put on by hand.", false
  end
  local parts, empty = {}, {}
  for _, block in ipairs(ns.Conditions.BLOCKS) do
    local condition = definition and definition.conditions[block]
    if condition then
      if ns.Conditions.HAS_VALUES[block] and #(condition.values or {}) == 0 then
        empty[#empty + 1] = Editor.BLOCK_NAME[block]
      else
        parts[#parts + 1] = PHRASE[block](condition)
      end
    end
  end
  if #empty == 1 then return "Never active until " .. empty[1] .. " has a value.", true end
  if #empty > 1 then return "Never active until " .. joinNames(empty) .. " have values.", true end
  if #parts == 0 then return "No Conditions yet: never active.", true end
  return "Active when " .. table.concat(parts, " and ") .. ".", false
end

local function isTicked(values, entry)
  for _, value in ipairs(values) do
    if ns.Conditions.SameValue(value, entry) then return true end
  end
  return false
end

-- Editor.PickerRows(values, search, collapsed) -> rows of the zone picker for a
-- Place Condition's `values`, the search text and the collapsed groups
-- ({ [group key] = true }):
--   { kind = "group", key, name, count, open }  a group header; count = ticked
--       entries of the whole group; a search opens every group with a hit
--   { kind = "entry", entry, ticked, id, other? } a Zone List entry; id = "1446"
--       (map ID) or "i209" (instance ID); other = the deDE name while searching
--   { kind = "own", entry, label, tag }  "Your entries" (group key "Own", on
--       top): typed, current and other entries the Zone List does not know
--   { kind = "none" }  the search found nothing in the Zone List
function Editor.PickerRows(values, search, collapsed)
  local ZoneList = ns.ZoneList
  local rows, own = {}, {}
  for _, value in ipairs(values) do
    if not ZoneList.GroupOf(value) then own[#own + 1] = value end
  end
  if #own > 0 then
    rows[1] = { kind = "group", key = "Own", name = "Your entries", count = #own, open = true }
    for _, entry in ipairs(own) do
      rows[#rows + 1] = { kind = "own", entry = entry, label = Editor.EntryLabel(entry), tag = Editor.EntryTag(entry) or "" }
    end
  end
  local searching = (search or ""):match("%S") ~= nil
  local groups = ZoneList.Search(search)
  for _, group in ipairs(groups) do
    local count = 0
    for _, value in ipairs(values) do
      if ZoneList.GroupOf(value) == group.key then count = count + 1 end
    end
    local open = searching or not (collapsed or {})[group.key]
    rows[#rows + 1] = { kind = "group", key = group.key, name = group.name, count = count, open = open }
    if open then
      for _, entry in ipairs(group.entries) do
        local other = entry.names[2]
        rows[#rows + 1] = {
          kind = "entry", entry = entry, ticked = isTicked(values, entry),
          id = entry.mapID and tostring(entry.mapID) or ("i" .. entry.instanceID),
          other = searching and other ~= entry.names[1] and other or nil,
        }
      end
    end
  end
  if #groups == 0 then rows[#rows + 1] = { kind = "none" } end
  return rows
end

-- Editor.AddedMessage(text | nil, entry, added) -> the picker's one-line
-- message after the player typed `text` (nil: "Add current zone") and it
-- became `entry`; `added` is false when the entry was already picked.
function Editor.AddedMessage(text, entry, added)
  local listed = entry.kind == "zone" or entry.kind == "instance"
  if listed then
    local what = text and ('"' .. text .. '" is ' .. entry.names[1]) or (entry.names[1] .. " is")
    return what .. " in the Zone List: " .. (added and "ticked there." or "already ticked.")
  end
  if not added then return (text and ('"' .. text .. '"') or Editor.EntryLabel(entry)) .. " is already picked." end
  if entry.kind == "id" then return "Added the number " .. entry.id .. " (map ID or instance ID)." end
  if entry.kind == "name" then return "Added the name " .. Editor.EntryLabel(entry) .. " (zone or subzone, any case)." end
  local id = entry.instanceID and ("instance ID " .. entry.instanceID) or ("map ID " .. tostring(entry.mapID))
  return "Added " .. Editor.EntryLabel(entry) .. " (" .. id .. ") from where you stand."
end

-- Editor.DeleteQuestion(definition, gearCount) -> question, detail
-- The Delete popup's text: the Situation by name, how many items of its
-- Assignment are forgotten, and whether a Preset can come back.
function Editor.DeleteQuestion(definition, gearCount)
  local gear = gearCount > 0
    and ("Its gear (" .. gearCount .. (gearCount == 1 and " item" or " items") .. ") is forgotten. ") or ""
  local back = definition.preset and "You can add the Preset again with + Preset (with empty gear)."
    or "This cannot be undone."
  return "Delete " .. definition.name .. "?", gear .. back
end

-- Editor.PresetButtonLabel(deletedCount) -> "+ Preset (n)", or "+ Preset" when no Preset is deleted.
function Editor.PresetButtonLabel(deletedCount)
  return deletedCount > 0 and ("+ Preset (" .. deletedCount .. ")") or "+ Preset"
end
