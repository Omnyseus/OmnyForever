-- SnackBar: EllesmereUI's "Restock at Vendors" (EllesmereUIForeverEssentials), which
-- also buys reagents and ammunition as soon as a vendor opens. Reads what it is set to
-- buy for the class of the character, and switches one of its goods off when the
-- player asks for that. It has no public interface: everything is checked first, and
-- without it, or once it changed, there is simply no clash.
local _, ns = ...

local Ellesmere = {}
ns.Ellesmere = Ellesmere

local AMMO = "ammo" -- its key for arrows and bullets

local function restock()
  local r = type(EllesmereUI) == "table" and EllesmereUI._Restock
  return type(r) == "table" and r or nil
end

-- Calls fn(r, class, entry) for each of its goods for this class; false when that fails.
local function each(fn)
  local r = restock()
  if not r then return false end
  return (pcall(function()
    local goods, class = r.ClassGoods()
    for _, entry in ipairs(goods) do fn(r, class, entry) end
  end))
end

local function keyOf(entry) return entry.key == AMMO and ns.Reagents.AMMO or entry.id end

-- What it buys by itself: { { key = an item ID or Reagents.AMMO, keep } } (Reagents.Clashes).
function Ellesmere.Goods()
  local list = {}
  local ok = each(function(r, class, entry)
    local key = keyOf(entry) -- water has none: no Reagent
    if key and r.Get("enabled") and r.Wanted(class, entry) then
      list[#list + 1] = { key = key, keep = tonumber(r.Keep(class, entry)) }
    end
  end)
  return ok and list or {}
end

-- Switches one of its goods off for this class. Whether it is off then.
function Ellesmere.SwitchOff(key)
  local off = false
  local ok = each(function(r, class, entry)
    if keyOf(entry) ~= key then return end
    r.SetEntry(class, entry, "on", false)
    off = not r.Wanted(class, entry)
  end)
  return ok and off
end
