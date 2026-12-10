-- DustBuster: the Badge of each Verdict: its short text on the item's icon
-- and the key of its colour (UI/Style.lua's VERDICT).
local _, ns = ...

local Badge = {}
ns.Badge = Badge

local BADGES = {
  disenchant = { text = "DE", color = "disenchant" },
  vendor = { text = "V", color = "vendor" },
  auction = { text = "AH", color = "auction" },
  unknown = { text = "?", color = "unknown" },
}

-- The Badge { text, color } of a Verdict ("disenchant", "vendor", "auction",
-- "unknown"); nil for no Verdict. Shared: do not change it.
function Badge.For(verdict)
  return BADGES[verdict]
end
