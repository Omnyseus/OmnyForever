local H = require("harness")

-- A 1366x768 screen (UIParent in UI units) and the 840x560 Hub.
local SW, SH, W, HUB_H = 1366, 768, 840, 560

local function clamp(pos)
  local _, ns = H.loadCore()
  return ns.Position.Clamp(pos, SW, SH, W, HUB_H)
end

print("Hub position")

H.test("an old position that pushes the bigger Hub past the right and bottom edge is pulled back on screen", function()
  -- Left at 700 and top 300 below the screen top: the 840x560 Hub would end
  -- at 1540 (> 1366) and 92 px below the screen.
  H.eq(clamp({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 700, y = -300 }),
    { point = "TOPLEFT", relPoint = "TOPLEFT", x = 526, y = -208 })
end)

H.test("a position that keeps the Hub on screen stays as it is", function()
  H.eq(clamp({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 50, y = -60 }),
    { point = "TOPLEFT", relPoint = "TOPLEFT", x = 50, y = -60 })
  H.eq(clamp({ point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }),
    { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 })
end)

H.test("a centred position is clamped too: the Hub's edges count, not its anchor point", function()
  -- Centre 400 px right of the screen centre: the right edge would be at
  -- 683 + 400 + 420 = 1503; 137 px too far.
  H.eq(clamp({ point = "CENTER", relPoint = "CENTER", x = 400, y = 150 }),
    { point = "CENTER", relPoint = "CENTER", x = 263, y = 104 })
end)

H.test("a Hub off the left and top edge comes back to them, whatever anchor points were saved", function()
  -- BOTTOMRIGHT of the Hub at the screen's TOPLEFT + (300, 100): its left edge
  -- at -540, its top at 868.
  H.eq(clamp({ point = "BOTTOMRIGHT", relPoint = "TOPLEFT", x = 300, y = 100 }),
    { point = "BOTTOMRIGHT", relPoint = "TOPLEFT", x = 840, y = -560 })
end)

H.test("on a screen smaller than the Hub its top left corner stays on screen", function()
  local _, ns = H.loadCore()
  H.eq(ns.Position.Clamp({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 100, y = -100 }, 800, 500, W, HUB_H),
    { point = "TOPLEFT", relPoint = "TOPLEFT", x = 0, y = 0 })
end)
