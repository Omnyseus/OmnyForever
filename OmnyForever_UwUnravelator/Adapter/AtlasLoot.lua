-- UwUnravelator: Recipes from AtlasLoot Forever (ADR 0001). The only place that
-- touches AtlasLoot.Data.Profession, which is not a declared stable API.
local _, ns = ...

local Recipes = {}
ns.Recipes = Recipes

-- Fields of a GetProfessionData row: { createdItemID, prof, minSkill, low, high,
-- {reagentIDs}, {reagentCounts}, numCreated? }
local REAGENT_IDS, REAGENT_COUNTS, YIELD = 6, 7, 8

local function profession()
  return AtlasLoot and AtlasLoot.Data and AtlasLoot.Data.Profession
end

-- Spell ID of the Recipe that creates itemID, or nil.
function Recipes.SpellFor(itemID)
  local p = profession()
  return p and p.GetCraftSpellForCreatedItem(itemID)
end

-- The Recipe that creates itemID in the shape Core expects:
-- { yield = n, reagents = { { itemID, count } } }, or nil for an item that no
-- Recipe creates. AtlasLoot leaves the Yield ([8]) out when it is 1.
function Recipes.For(itemID)
  local spellID = Recipes.SpellFor(itemID)
  local data = spellID and profession().GetProfessionData(spellID)
  if not data then return nil end
  local reagents = {}
  for i, reagentID in ipairs(data[REAGENT_IDS]) do
    reagents[i] = { itemID = reagentID, count = data[REAGENT_COUNTS][i] }
  end
  return { yield = data[YIELD] or 1, reagents = reagents }
end

-- /uwu debug: which game version AtlasLoot runs as (it picks the Classic, BC or
-- Wrath rows of a Recipe by it) and what it returns for a Classic and a
-- Forever-only Recipe.
local SAMPLES = {
  { itemID = 12425, label = "Imperial Plate Bracers, Classic: 20 Thorium Bar + Star Ruby (BC rows: 12 Thorium Bar)" },
  { itemID = 254079, label = "Runecloth Reagent Bag, Forever-only" },
}
function Recipes.DebugRows()
  local p = profession()
  local rows = {
    { "AtlasLoot.CURRENT_VERSION_NUM", tostring(AtlasLoot and AtlasLoot.CURRENT_VERSION_NUM) .. " (1 = Classic, 2 = BC)" },
    { "AtlasLoot.Data.Profession", p and "present" or "MISSING" },
  }
  if not p then return rows end
  for _, sample in ipairs(SAMPLES) do
    local spellID = Recipes.SpellFor(sample.itemID)
    local data = spellID and p.GetProfessionData(spellID)
    local detail = "no Recipe"
    if data then
      local counts = {}
      for i, reagentID in ipairs(data[REAGENT_IDS]) do counts[i] = data[REAGENT_COUNTS][i] .. "x " .. reagentID end
      detail = string.format("Reagents %s, Yield [8] = %s -> %d", table.concat(counts, ", "),
        tostring(data[YIELD]), data[YIELD] or 1)
    end
    rows[#rows + 1] = { string.format("GetCraftSpellForCreatedItem(%d) = %s", sample.itemID, tostring(spellID)),
      detail .. "  (expected: " .. sample.label .. ")" }
  end
  return rows
end
