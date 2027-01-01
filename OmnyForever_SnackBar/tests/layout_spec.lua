-- Where each Snack sits on the Bar.
local H = require("harness")
local ns = H.loadCore()
local Layout = ns.Layout

print("Layout")

local function settings(layout, orientation)
  return { layout = layout, orientation = orientation, size = 36, gap = 4 }
end

H.test("One Bar across: icons side by side", function()
  local l = Layout.Compute(settings("one", "horizontal"), 3)
  H.eq({ l.width, l.height }, { 4 + 3 * 36 + 2 * 4 + 4, 4 + 36 + 4 })
  H.eq(l.cells[2], { x = 44, y = 4 })
  H.eq(l.cells[1].timer, nil)
end)

H.test("One Bar down: icons under each other", function()
  local l = Layout.Compute(settings("one", "vertical"), 2)
  H.eq({ l.width, l.height }, { 44, 4 + 2 * 36 + 4 + 4 })
  H.eq(l.cells[2], { x = 4, y = 44 })
end)

H.test("Stacked across: the Timer Bar on top, lined up with the icons", function()
  local l = Layout.Compute(settings("stacked", "horizontal"), 2)
  local t = Layout.TimerSize(36, "horizontal")
  H.eq(t, 16)
  H.eq(l.cells[1], { x = 4, y = 4 + 16 + 4, timer = { x = 4, y = 4, w = 36, h = 16 } })
  H.eq(l.cells[2].timer, { x = 44, y = 4, w = 36, h = 16 })
  H.eq(l.height, 4 + 16 + 4 + 36 + 4)
end)

H.test("Stacked down: the Timer Bar left of the icons", function()
  local l = Layout.Compute(settings("stacked", "vertical"), 2)
  local t = Layout.TimerSize(36, "vertical")
  H.eq(t, 50)
  H.eq(l.cells[2], { x = 4 + 50 + 4, y = 44, timer = { x = 4, y = 44, w = 50, h = 36 } })
  H.eq(l.width, 4 + 50 + 4 + 36 + 4)
end)

H.test("the Timer Bar keeps a gap to the icons even with no spacing", function()
  local s = settings("stacked", "horizontal")
  s.gap = 0
  local l = Layout.Compute(s, 1)
  H.eq(l.cells[1].y, 4 + 16 + 2)
end)

H.test("no Snacks: a Bar the size of one icon (for the mover)", function()
  local l = Layout.Compute(settings("one", "horizontal"), 0)
  H.eq({ l.width, l.height, #l.cells }, { 44, 44, 0 })
end)

H.test("a new Scale turns the offsets so the place on screen stays", function()
  H.eq({ Layout.Rescale(300, 480, 1, 1.5) }, { 200, 320 })
  H.eq({ Layout.Rescale(200, 320, 1.5, 1) }, { 300, 480 })
end)

H.test("the Anchor point per direction, and where it is on a box", function()
  H.eq({ Layout.AnchorPoint("horizontal", "start", "after"), Layout.AnchorPoint("horizontal", "end", "before"),
    Layout.AnchorPoint("vertical", "start", "before"), Layout.AnchorPoint("vertical", "end", "after"), Layout.AnchorPoint("vertical", "center", "after"),
    Layout.AnchorPoint("x", "y") }, { "TOPLEFT", "BOTTOMRIGHT", "TOPRIGHT", "BOTTOMLEFT", "LEFT", "TOP" })
  H.eq({ Layout.PointOf("LEFT", 10, 50, 100, 80) }, { 10, 90 })
  H.eq({ Layout.PointOf("BOTTOM", 10, 50, 100, 80) }, { 30, 80 })
  H.eq({ Layout.PointOf("CENTER", 10, 50, 100, 80) }, { 30, 90 })
end)

H.test("more Snacks than fit in a line go on in the next: 12 across, then a second row", function()
  local l = Layout.Compute(settings("one", "horizontal"), 14)
  H.eq(l.cells[12], { x = 4 + 11 * 40, y = 4 })
  H.eq(l.cells[13], { x = 4, y = 44 })
  H.eq({ l.width, l.height, #l.cells }, { 4 + 12 * 40 - 4 + 4, 4 + 36 + 4 + 36 + 4, 14 })
  -- exactly 12: one row, as ever
  H.eq(Layout.Compute(settings("one", "horizontal"), 12).height, 44)
end)

H.test("down the screen, a second column", function()
  local l = Layout.Compute(settings("one", "vertical"), 25)
  H.eq(l.cells[13], { x = 44, y = 4 })
  H.eq(l.cells[25], { x = 84, y = 4 })
  H.eq({ l.width, l.height }, { 4 + 3 * 40 - 4 + 4, 4 + 12 * 40 - 4 + 4 })
end)

H.test("Stacked: every row has its own Timer Bar on top, apart from the icons above it", function()
  local l = Layout.Compute(settings("stacked", "horizontal"), 13)
  -- A row is 16 (timer) + 4 + 36 (icon) high, 8 between the rows.
  H.eq(l.cells[1].y, 24)
  H.eq(l.cells[13], { x = 4, y = 4 + 56 + 8 + 20, timer = { x = 4, y = 4 + 56 + 8, w = 36, h = 16 } })
  H.eq(l.height, 4 + 56 + 8 + 56 + 4)
end)

H.test("After 12 up (left): the first line at the bottom (right), the next above (left of) it", function()
  local s = settings("one", "horizontal")
  s.grow = "before"
  local l = Layout.Compute(s, 14)
  H.eq({ l.cells[1], l.cells[13] }, { { x = 4, y = 44 }, { x = 4, y = 4 } })
  H.eq(Layout.Compute(s, 12).cells[1], { x = 4, y = 4 })
  s = settings("stacked", "vertical")
  s.grow = "before"
  l = Layout.Compute(s, 13)
  H.eq(l.cells[13].timer.x, 4)
  H.eq(l.cells[1].x - l.cells[13].x, 50 + 4 + 36 + 8)
end)

H.test("a place held by the middle is held by the first line's side: one line stays where it was", function()
  local s = settings("one", "horizontal") -- one line is 44 thick
  local p = { point = "LEFT", relPoint = "BOTTOMLEFT", x = 100, y = 200 }
  H.eq(Layout.Pin(p, s), { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 100, y = 222 })
  H.eq(Layout.Pin(p, s, 84).y, 242)
  s.grow = "before"
  H.eq(Layout.Pin({ point = "CENTER", relPoint = "CENTER", x = 0, y = -180 }, s), { point = "BOTTOM", relPoint = "CENTER", x = 0, y = -202 })
  s.orientation = "vertical"
  H.eq(Layout.Pin({ point = "TOP", relPoint = "BOTTOMLEFT", x = 100, y = 200 }, s), { point = "TOPRIGHT", relPoint = "BOTTOMLEFT", x = 122, y = 200 })
  p = { point = "TOPRIGHT", relPoint = "CENTER", x = 1, y = 2 }
  H.eq(Layout.Pin(p, s) == p, true)
end)

H.test("a Bar's default place: the first as ever, each further one a row above", function()
  H.eq(Layout.DefaultPlace(), { point = "CENTER", relPoint = "CENTER", x = 0, y = -180 })
  H.eq(Layout.DefaultPlace(1), Layout.DefaultPlace())
  H.eq({ Layout.DefaultPlace(2).y, Layout.DefaultPlace(4).y }, { -128, -24 })
end)

H.test("the Reagent Strip docks at the end the Bar grows to, in line with the first line of icons", function()
  local function dock(layout, orientation, anchor, grow, empty)
    local s = settings(layout, orientation)
    s.anchor, s.grow = anchor, grow
    local d = Layout.Dock(s, empty)
    return { d.point, d.relPoint, d.x, d.y }
  end
  H.eq(dock("one", "horizontal", "center", "after"), { "TOPLEFT", "TOPRIGHT", 4, 0 })
  H.eq(dock("one", "horizontal", "end", "after"), { "TOPRIGHT", "TOPLEFT", -4, 0 })
  H.eq(dock("one", "horizontal", "start", "before"), { "BOTTOMLEFT", "BOTTOMRIGHT", 4, 0 })
  H.eq(dock("one", "vertical", "start", "after"), { "TOPLEFT", "BOTTOMLEFT", 0, -4 })
  H.eq(dock("one", "vertical", "end", "before"), { "BOTTOMRIGHT", "TOPRIGHT", 0, 4 })
  -- Stacked: past the timers (16 + 4 high, 50 + 4 wide) when they stand on the docking side.
  H.eq(dock("stacked", "horizontal", "center", "after"), { "TOPLEFT", "TOPRIGHT", 4, -20 })
  H.eq(dock("stacked", "horizontal", "center", "before"), { "BOTTOMLEFT", "BOTTOMRIGHT", 4, 0 })
  H.eq(dock("stacked", "vertical", "center", "after"), { "TOPLEFT", "BOTTOMLEFT", 54, -4 })
  -- The Bar shows nothing: in its place, held by the side that stays put.
  H.eq(dock("one", "horizontal", "center", "after", true), { "TOP", "TOP", 0, 0 })
  H.eq(dock("one", "horizontal", "end", "before", true), { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 })
  H.eq(dock("stacked", "vertical", "center", "after", true), { "LEFT", "LEFT", 54, 0 })
end)

H.test("a place held by another side: the box stays where it is", function()
  local p = { point = "CENTER", relPoint = "CENTER", x = 10, y = -100 }
  H.eq(Layout.Hold(p, "TOPLEFT", 80, 40), { point = "TOPLEFT", relPoint = "CENTER", x = -30, y = -80 })
  H.eq(Layout.Hold(Layout.Hold(p, "BOTTOMRIGHT", 80, 40), "CENTER", 80, 40), p)
end)

H.test("the first line of a Bar as it is laid out: what stays when the others change sides", function()
  local s = settings("one", "horizontal") -- one line is 44 thick, two are 84
  H.eq({ Layout.FirstLine(s, 0, 484, 184, 100) }, { 0, 484, 184, 140 })
  s.grow = "before"
  H.eq({ Layout.FirstLine(s, 0, 484, 184, 100) }, { 0, 484, 144, 100 })
  H.eq({ Layout.FirstLine(s, 0, 484, 144, 100) }, { 0, 484, 144, 100 })
  s.orientation = "vertical"
  H.eq({ Layout.FirstLine(s, 0, 84, 500, 16) }, { 40, 84, 500, 16 })
  s.grow = "after"
  H.eq({ Layout.FirstLine(s, 0, 84, 500, 16) }, { 0, 44, 500, 16 })
end)

H.test("turning the Bar keeps the icon at its Anchor end, and turning back ends where it began", function()
  for _, layout in ipairs({ "one", "stacked" }) do
    for _, anchor in ipairs({ "start", "center", "end" }) do
      local across, down = settings(layout, "horizontal"), settings(layout, "vertical")
      across.anchor, down.anchor = anchor, anchor
      local high, wide = Layout.Compute(across, 1).height, Layout.Compute(down, 5)
      local l, r, t, b = Layout.Turn(across, down, 100, 500, 100 + high, 100)
      -- The Bar down the screen, held by the point the turn gives it.
      local x, y = Layout.PointOf(Layout.AnchorPoint("vertical", anchor, "after"), l, r, t, b)
      if anchor == "center" then y = y + wide.height / 2 elseif anchor == "end" then y = y + wide.height end
      l, r, t, b = Layout.Turn(down, across, x, x + wide.width, y, y - wide.height)
      local bx, by = Layout.PointOf(Layout.AnchorPoint("horizontal", anchor, "after"), l, r, t, b)
      H.eq({ bx, by }, { anchor == "start" and 100 or anchor == "end" and 500 or 300, 100 + high })
    end
  end
end)

H.test("a copied Bar finds a place that covers no other", function()
  local function box(l, b, w, h) return { left = l, right = l + w, bottom = b, top = b + h } end
  H.eq(Layout.Box({ point = "CENTER", relPoint = "CENTER", x = 10, y = -20 }, 100, 40, 2, 1000, 500),
    { left = 420, right = 620, top = 250, bottom = 170 })
  H.eq({ Layout.Clear(box(0, 0, 50, 20), { box(100, 0, 50, 20) }, 1000, 500) }, { 0, 0 })
  -- Above it, as below is no room; over a second one that is in the way too.
  H.eq({ Layout.Clear(box(0, 5, 50, 20), { box(0, 5, 50, 20), box(20, 30, 50, 20) }, 1000, 500) }, { 0, 49 })
  H.eq({ Layout.Clear(box(200, 100, 20, 300), { box(190, 100, 20, 300) }, 1000, 500, true) }, { 14, 0 })
  H.eq({ Layout.Clear(box(0, 0, 50, 20), { box(0, 0, 50, 500) }, 1000, 500) }, { 54, 0 }) -- to the side when up and down is full
  H.eq({ Layout.Clear(box(0, 0, 50, 20), { box(0, 0, 1000, 500) }, 1000, 500) }, { 0, 0 })
end)
