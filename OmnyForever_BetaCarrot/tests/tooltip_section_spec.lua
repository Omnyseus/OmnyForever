local H = require("harness")
local test, eq = H.test, H.eq

local CARROT, A, B = 11122, 1001, 1002
local function itemName(itemID) return "Item" .. itemID end

print("Tooltip section (Omny Minimap Button)")

test("running: the state, the active Situations and the resolved Equipment Slots in slot order", function()
  local lines = H.loadCore().TooltipSection.Lines(false, {
    active = { "Mounted", "OpenWorld" }, resolved = { [14] = B, [13] = CARROT },
  }, itemName)
  eq(lines, {
    { kind = "running", text = "Running" },
    { kind = "active", text = "Active Situations: Mounted, Open World" },
    { kind = "slot", left = "Trinket 1", right = "Item11122" },
    { kind = "slot", left = "Trinket 2", right = "Item1002" },
  })
end)

test("Paused says so first and lists no Equipment Slots (nothing is swapped)", function()
  local lines = H.loadCore().TooltipSection.Lines(true, {
    active = { "Mounted", "OpenWorld" }, resolved = { [13] = CARROT, [14] = B },
  }, itemName)
  eq(lines, {
    { kind = "paused", text = "Paused - nothing is swapped (/carrot on resumes)" },
    { kind = "active", text = "Active Situations: Mounted, Open World" },
  })
end)

test("a Pending Swap is named last", function()
  local lines = H.loadCore().TooltipSection.Lines(false, {
    active = { "OpenWorld" }, resolved = { [13] = A },
    pending = { stillEquipped = { CARROT }, wanted = { A } },
  }, itemName)
  eq(lines[#lines], { kind = "pending", text = "Pending Swap after combat" })
end)

test("before the first evaluation only the state is shown", function()
  eq(H.loadCore().TooltipSection.Lines(false, nil, itemName), { { kind = "running", text = "Running" } })
end)

test("Situations are named as the player named them", function()
  local core = H.loadCore()
  local db = core.Settings.Load(nil, {})
  core.Settings.RenameSituation(db, "Mounted", "Riding")
  local own = core.Settings.CreateSituation(db)
  local lines = core.TooltipSection.Lines(false, { active = { own, "Mounted", "OpenWorld" }, resolved = {} },
    itemName, db)
  eq(lines[2], { kind = "active", text = "Active Situations: New Situation, Riding, Open World" })
end)

test("a Hand Override marks its slot and says how to undo it", function()
  local lines = H.loadCore().TooltipSection.Lines(false, {
    active = { "OpenWorld" }, resolved = { [13] = A, [14] = B }, handOverrides = { [13] = A },
  }, itemName)
  eq(lines[3], { kind = "slot", left = "Trinket 1", right = "Item1001 (by hand)" })
  eq(lines[#lines], { kind = "handOverride", text = "Kept by hand - /carrot reset undoes it" })
end)
