-- What LockedOut says about a character's count: the lines of the Minimap
-- Button tooltip section and the chat warnings near the Limit.
local H = require("harness")
local ns = H.loadCore()
local Status = ns.Status

print("Status")

H.test("with no Entry the lines are the count alone", function()
  H.eq(Status.Lines(0, nil), { "Instances 0/5" })
end)

H.test("with Entries a second line says when the next Free Slot comes", function()
  H.eq(Status.Lines(3, 754), { "Instances 3/5", "next free in 12:34" })
  H.eq(Status.Lines(5, 59.2), { "Instances 5/5", "next free in 1:00" })
end)

H.test("while the count cannot be read the line says so", function()
  H.eq(Status.Lines(nil, nil), { "Instances ?/5" })
end)

-- Warning(before, after, nextFreeIn): the count went from `before` to `after`.

H.test("a new Entry that leaves one Free Slot is warned of", function()
  H.eq(Status.Warning(3, 4, 1200), "Instances 4/5: one Free Slot left.")
end)

H.test("a new Entry that reaches the Limit is warned of, with the time until the next Free Slot", function()
  H.eq(Status.Warning(4, 5, 754), "Instances 5/5: the Limit is reached. Next Free Slot in 12:34.")
end)

H.test("fewer Entries than one below the Limit are not warned of", function()
  H.eq(Status.Warning(0, 1, 3600), nil)
  H.eq(Status.Warning(2, 3, 600), nil)
end)

H.test("a count that did not rise is not warned of: a reload, the same instance again", function()
  H.eq(Status.Warning(4, 4, 600), nil)
  H.eq(Status.Warning(5, 5, 600), nil)
  H.eq(Status.Warning(5, 4, 600), nil)
end)

H.test("an Entry counted beyond the Limit is warned of as the Limit reached", function()
  H.eq(Status.Warning(5, 6, 90), "Instances 6/5: the Limit is reached. Next Free Slot in 1:30.")
end)

H.test("a count that cannot be read is not warned of", function()
  H.eq(Status.Warning(nil, 4, 600), nil)
  H.eq(Status.Warning(3, nil, nil), nil)
end)

H.test("the warning at the Limit does without the time when it is not known", function()
  H.eq(Status.Warning(4, 5, nil), "Instances 5/5: the Limit is reached.")
end)

-- Correction(before, after): the count fell from `before` to `after` because
-- an Entry counted in doubt turned out to be an instance counted already.

H.test("a warned Entry that is taken back is corrected", function()
  H.eq(Status.Correction(5, 4), "Instances 4/5: this instance was counted already, it is not a new Entry.")
  H.eq(Status.Correction(4, 3), "Instances 3/5: this instance was counted already, it is not a new Entry.")
end)

H.test("an Entry taken back that was not warned of needs no correction", function()
  H.eq(Status.Correction(3, 2), nil)
  H.eq(Status.Correction(4, 4), nil)
  H.eq(Status.Correction(4, 5), nil)
  H.eq(Status.Correction(nil, 4), nil)
end)

-- Refusal(count): the game refused a new instance while the Module counted `count`.

H.test("a refusal under the Limit says the game counts more", function()
  H.eq(Status.Refusal(4), "The game refused a new instance at 4/5: it counts more than LockedOut. /lo debug keeps the times.")
end)
