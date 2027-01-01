-- What the Bar shows for each Snack.
local H = require("harness")
local ns = H.loadCore()
local View = ns.View

print("View")

local SETTINGS = { lowCount = 3, warnSeconds = 120, hideEmpty = false }
local FLASK = { itemID = 13510, name = "Flask of the Titans", icon = 1 }

H.test("a Snack with stock and no Buff", function()
  local c = View.Cell(FLASK, 12, nil, SETTINGS)
  H.eq({ c.countText, c.stock, c.active, c.timeText }, { "12", "ok", false, "" })
end)

H.test("low and empty stock", function()
  H.eq(View.Cell(FLASK, 3, nil, SETTINGS).stock, "low")
  H.eq(View.Cell(FLASK, 0, nil, SETTINGS).stock, "empty")
  H.eq(View.Cell(FLASK, 1, nil, { lowCount = 0, warnSeconds = 0 }).stock, "ok")
end)

H.test("a running Buff: its time and how much of it is left", function()
  local c = View.Cell(FLASK, 2, { remaining = 3600, duration = 7200 }, SETTINGS)
  H.eq({ c.active, c.timeText, c.fraction, c.expiring }, { true, "1h00", 0.5, false })
end)

H.test("a Buff running out and an Estimate", function()
  local c = View.Cell(FLASK, 2, { remaining = 90, duration = 7200, estimated = true }, SETTINGS)
  H.eq({ c.timeText, c.expiring, c.estimated }, { "~1:30", true, true })
end)

H.test("a permanent Buff", function()
  local c = View.Cell(FLASK, 2, { permanent = true }, SETTINGS)
  H.eq({ c.active, c.timeText, c.fraction }, { true, "on", 1 })
end)

H.test("Hide empty leaves out a Snack with none left and no Buff", function()
  local cells = { View.Cell(FLASK, 0, nil, SETTINGS), View.Cell(FLASK, 0, { remaining = 10, duration = 20 }, SETTINGS),
    View.Cell(FLASK, 4, nil, SETTINGS) }
  H.eq(#View.Shown(cells, SETTINGS), 3)
  H.eq(#View.Shown(cells, { hideEmpty = true }), 2)
end)

H.test("Hide used leaves out a Snack whose Buff runs until it runs out", function()
  local used = { hideUsed = true }
  local cells = { View.Cell(FLASK, 2, nil, SETTINGS), View.Cell(FLASK, 2, { remaining = 3600, duration = 7200 }, SETTINGS),
    View.Cell(FLASK, 2, { remaining = 90, duration = 7200 }, SETTINGS), View.Cell(FLASK, 2, { permanent = true }, SETTINGS),
    View.Cell(FLASK, 2, { remaining = 25, duration = 30 }, SETTINGS, 6.2) }
  local shown = View.Shown(cells, used)
  H.eq({ #shown, shown[1].active, shown[2].expiring, shown[3].eating }, { 3, false, true, true })
  H.eq(#View.Shown(cells, SETTINGS), 5) -- switched off
  -- With Running out at never a used Snack stays off until its Buff ends.
  local never = { lowCount = 3, warnSeconds = 0 }
  H.eq(#View.Shown({ View.Cell(FLASK, 2, { remaining = 5, duration = 7200 }, never) }, used), 0)
  -- Both: an empty Snack without Buff and a used one are left out.
  local both = { hideEmpty = true, hideUsed = true }
  H.eq(#View.Shown({ View.Cell(FLASK, 0, nil, SETTINGS), cells[2], View.Cell(FLASK, 0, { remaining = 60, duration = 7200 }, SETTINGS) }, both), 1)
end)

H.test("the line for the tab and the tooltip", function()
  local c = View.Cell(FLASK, 12, nil, SETTINGS)
  H.eq(View.Line(c, { remaining = 7199, duration = 7200 }), "12 in bags, 1 h 59 min left")
  H.eq(View.Line(View.Cell(FLASK, 0, nil, SETTINGS), nil), "none in bags, no Buff")
  H.eq(View.Line(c, { remaining = 60, duration = 7200, estimated = true }), "12 in bags, about 1:00 left")
end)

H.test("eating: the cell counts down the seconds still to eat", function()
  local c = View.Cell(FLASK, 4, { remaining = 25, duration = 30 }, SETTINGS, 6.2)
  H.eq({ c.active, c.eating, c.timeText, c.expiring }, { true, true, "eat 7", false })
  H.eq(View.Line(c, nil), "4 in bags, eat 7 s more for the Buff")
end)

H.test("Highlight missing marks a Snack with a known Buff that is not running", function()
  local on = { lowCount = 3, warnSeconds = 120, highlightMissing = true }
  H.eq(View.Cell(FLASK, 2, nil, on, nil, true).missing, true)
  H.eq(View.Cell(FLASK, 2, { remaining = 60, duration = 7200 }, on, nil, true).missing, false)
  H.eq(View.Cell(FLASK, 2, nil, on, nil, false).missing, false) -- a healing potion: no Buff known
  H.eq(View.Cell(FLASK, 2, nil, SETTINGS, nil, true).missing, false) -- switched off
end)

H.test("a Snack that stands for its Twins eats the smallest stack first", function()
  local function m(id, count, usable) return { itemID = id, count = count, usable = usable } end
  H.eq(View.Use(10, { m(10, 20), m(11, 3), m(12, 7) }), 11, "the fewest left")
  H.eq(View.Use(10, { m(10, 12), m(11, 20) }), 10, "the food picked too, when it is the smaller stack")
  H.eq(View.Use(11, { m(10, 12), m(11, 20) }), 10, "whichever of the two is picked")
  H.eq(View.Use(11, { m(10, 5), m(11, 5) }), 11, "of two alike the food picked")
  H.eq(View.Use(10, { m(10, 5), m(11, 5) }), 10)
  H.eq(View.Use(10, { m(10, 1), m(11, 0) }), 10)
  H.eq(View.Use(10, { m(10, 5), m(12, 3), m(11, 3) }), 11, "of two alike the lower item ID")
  H.eq(View.Use(10, { m(10, 15), m(11, 3, false), m(12, 9) }), 12, "not one the character can't eat yet")
  H.eq(View.Use(10, { m(10, 0), m(11, 0) }), 10, "nothing in the bags: the food picked")
  H.eq(View.Use(10, nil), 10)
end)

H.test("of two timers the one with more time left counts, a permanent one first", function()
  local short, long, on = { remaining = 60, duration = 900 }, { remaining = 600, duration = 900 }, { permanent = true }
  H.eq(View.Longer(short, long), long)
  H.eq(View.Longer(long, short), long)
  H.eq(View.Longer(nil, short), short)
  H.eq(View.Longer(short, nil), short)
  H.eq(View.Longer(short, on), on)
  H.eq(View.Longer(nil, nil), nil)
end)

H.test("the line of a Snack counted with its Twins names those in the bags", function()
  local cell = View.Cell({ itemID = 10, name = "Flank" }, 8, nil, { lowCount = 0, warnSeconds = 0 })
  cell.twins = { { itemID = 10, count = 5, name = "Flank" }, { itemID = 11, count = 3, name = "Steak" } }
  H.eq(View.Line(cell), "8 in bags (5 Flank, 3 Steak), no Buff")
  cell.twins = { { itemID = 10, count = 8, name = "Flank" } }
  H.eq(View.Line(cell), "8 in bags, no Buff", "only itself: as ever")
end)

H.test("Split: the shown Snacks by Bar, each in the Setup's order", function()
  local function cell(id) return { itemID = id } end
  local cells = { cell(1), cell(2), cell(3), cell(4) }
  local on = { [2] = 2, [3] = 3, [4] = 2 }
  local bars = View.Split(cells, function(id) return on[id] or 1 end, 3)
  H.eq({ #bars, #bars[1], #bars[2], #bars[3] }, { 3, 1, 2, 1 })
  H.eq({ bars[2][1].itemID, bars[2][2].itemID, bars[3][1].itemID }, { 2, 4, 3 })
  -- One Bar: all of them, whatever they name; no Bars named: all on the first.
  H.eq(#View.Split(cells, function(id) return on[id] or 1 end, 1)[1], 4)
  H.eq({ #View.Split(cells, nil, 2)[1], #View.Split(cells, nil, 2)[2], #View.Split({}, nil)[1] }, { 4, 0, 0 })
end)
