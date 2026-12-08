-- UwUnravelator: a Breakdown as text rows (pure Lua, no WoW API). Rows are
-- { left, right } pairs, so a tooltip can show them as double lines and chat
-- can join them. Right-hand texts may contain WoW colour codes.
local _, ns = ...

local Money = ns.Money

local BreakdownText = {}
ns.BreakdownText = BreakdownText

local GREEN, RED, GREY, END = "|cff00ff00", "|cffff0000", "|cff808080", "|r"

-- " (7d)" in grey (with a leading space) for a Stale Price, else "".
local function stale(days)
  return days and (" " .. GREY .. "(" .. days .. "d)" .. END) or ""
end

-- A bound in ASCII (">=", "<="): the default WoW font is assumed to have no
-- glyph for the ≥ / ≤ signs (to be confirmed in game).
local function bound(copper, isBoundOnly, sign)
  if isBoundOnly then return sign .. " " .. Money.format(copper) .. " ?" end
  return Money.format(copper)
end

-- Summary rows: Craft Cost, AH Price, Margin. An Unpriced Reagent makes the
-- Craft Cost a lower bound and so the Margin an upper bound. A Yield > 1 is
-- named in the Craft Cost label, since all prices are per single item.
function BreakdownText.summary(b)
  local label = (b.yield or 1) > 1 and ("Craft cost (per item, makes " .. b.yield .. ")") or "Craft cost"
  local rows = { { label, bound(b.craftCost, b.isLowerBound, ">=") } }
  if not b.ahPrice then
    rows[#rows + 1] = { "AH price", "-" }
    return rows
  end
  rows[#rows + 1] = { "AH price", Money.format(b.ahPrice) .. stale(b.ahStaleDays) }
  local colour = b.margin >= 0 and GREEN or RED
  rows[#rows + 1] = { "Margin", colour .. bound(b.margin, b.isLowerBound, "<=") .. END }
  return rows
end

-- Copper as money text, "?" for an Unpriced Reagent.
local function price(copper)
  return copper and Money.format(copper) or "?"
end

-- Marker of the Price Source; AH is the unmarked default.
local function sourceMark(r, nameOf)
  if r.source == "Vendor" then return "  vendor" end
  if r.source == "Craft" then
    local names = {}
    for _, itemID in ipairs(r.via) do names[#names + 1] = nameOf(itemID) end
    return "  via " .. table.concat(names, ", ")
  end
  if r.staleDays then return " " .. stale(r.staleDays) end
  return ""
end

-- One row per Reagent: "12x Thorium Bar" | "15s each   1g 80s".
-- nameOf(itemID) -> item name.
function BreakdownText.reagents(b, nameOf)
  local rows = {}
  for _, r in ipairs(b.reagents) do
    rows[#rows + 1] = {
      r.count .. "x " .. nameOf(r.itemID),
      price(r.unitPrice) .. " each   " .. price(r.lineTotal) .. sourceMark(r, nameOf),
    }
  end
  return rows
end
