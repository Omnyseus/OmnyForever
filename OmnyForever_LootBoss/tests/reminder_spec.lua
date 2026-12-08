-- The Reminder: after a kill of a Boss that has not Paid Today, a Hint once
-- the player is out of combat, an Alert 30 s later, until the Real comes.
-- Time and the combat state are passed in.
local H = require("harness")
local ns = H.loadCore()
local Reminder = ns.Reminder

print("Reminder")

-- A Boss as the Reminder gets it at a kill.
local function boss(id, name, status, paid, dungeon)
  return { id = id, name = name, dungeon = dungeon == nil and "Blackrock Depths" or dungeon or nil,
    status = status or "yes", paid = paid == true }
end
local FINEOUS = boss(234, "Fineous Darkvire")

-- The names of a list of Bosses.
local function names(list)
  local out = {}
  for _, b in ipairs(list or {}) do out[#out + 1] = b.name end
  return out
end

H.test("a kill out of combat gives the Hint at once", function()
  local r = Reminder.Open({})
  H.eq(names(r:Kill(FINEOUS, 100, false)), { "Fineous Darkvire" })
end)

H.test("a kill in combat gives the Hint only once the player is out of combat", function()
  local r = Reminder.Open({})
  H.eq(names(r:Kill(FINEOUS, 100, true)), {})
  H.eq(names(r:OutOfCombat(110)), { "Fineous Darkvire" })
  H.eq(names(r:OutOfCombat(120)), {}, "one Hint per kill")
end)

H.test("the Alert comes 30 s after the Hint; Tick names each Boss once as it joins the Alert", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, true)
  r:OutOfCombat(110)
  H.eq(names(r:Tick(139)), {})
  H.eq(names(r:Alert(139)), {}, "no Alert before 30 s")
  H.eq(names(r:Tick(140)), { "Fineous Darkvire" })
  H.eq(names(r:Alert(140)), { "Fineous Darkvire" })
  H.eq(names(r:Tick(141)), {}, "joins the Alert once")
  H.eq(names(r:Alert(141)), { "Fineous Darkvire" })
end)

H.test("a Boss whose Real arrives leaves the Reminder: no Hint, no Alert", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, true)
  r:Real(234)
  H.eq(names(r:OutOfCombat(105)), {}, "no Hint after the Real")
  H.eq(names(r:Tick(200)), {})
  H.eq(names(r:Alert(200)), {})
end)

H.test("the Real of one Boss takes only that Boss out of the Alert", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  r:Kill(boss(232, "Lord Incendius"), 110, false)
  r:Tick(140)
  H.eq(names(r:Alert(140)), { "Fineous Darkvire", "Lord Incendius" }, "both in the Alert, in kill order")
  r:Real(234)
  H.eq(names(r:Alert(141)), { "Lord Incendius" })
end)

H.test("\"No Real from this boss\" takes the Boss out of the Alert", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  r:Kill(boss(232, "Lord Incendius"), 100, false)
  r:Tick(130)
  r:NoReal(232)
  H.eq(names(r:Alert(131)), { "Fineous Darkvire" })
end)

H.test("the Hint stays until its Boss joins the Alert: Hinted names the Bosses hinted, not yet in the Alert", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  r:Kill(boss(235, "Bael'Gar"), 110, true) -- in combat: no Hint yet
  H.eq(names(r:Hinted()), { "Fineous Darkvire" })
  r:OutOfCombat(120)
  H.eq(names(r:Hinted()), { "Fineous Darkvire", "Bael'Gar" }, "still there 29 s after the Hint")
  r:Tick(130)
  H.eq(names(r:Hinted()), { "Bael'Gar" }, "Fineous moved into the Alert")
  r:Tick(150)
  H.eq(names(r:Hinted()), {}, "both in the Alert: no Hint left")
end)

H.test("dismissing the Hint silences the hinted kills; kills not hinted yet and the Alert stay", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  r:Tick(130) -- Fineous in the Alert
  r:Kill(boss(235, "Bael'Gar"), 131, false) -- hinted
  r:Kill(boss(232, "Lord Incendius"), 132, true) -- in combat, no Hint yet
  r:Dismiss()
  H.eq(names(r:Hinted()), {})
  H.eq(names(r:Alert(133)), { "Fineous Darkvire" }, "the Alert is not touched")
  H.eq(names(r:Tick(170)), {}, "Bael'Gar never joins the Alert")
  H.eq(names(r:OutOfCombat(171)), { "Lord Incendius" }, "the kill in combat still gets its Hint")
  H.eq(names(r:Kill(boss(235, "Bael'Gar"), 400, false)), { "Bael'Gar" }, "his next kill reminds again")
end)

H.test("dismissing one Boss's Hint silences only that kill", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  r:Kill(boss(235, "Bael'Gar"), 101, false)
  r:Dismiss(235)
  H.eq(names(r:Hinted()), { "Fineous Darkvire" })
  H.eq(names(r:Tick(131)), { "Fineous Darkvire" }, "only Fineous joins the Alert")
  r:Dismiss(234)
  H.eq(names(r:Alert(132)), { "Fineous Darkvire" }, "a Boss already in the Alert is not dismissed from the Hint")
end)

H.test("Close silences the Bosses in the Alert; a kill not yet in it still gets its Hint and Alert", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  r:Tick(130)
  r:Kill(boss(235, "Bael'Gar"), 122, false) -- hinted, Alert due at 152
  r:Kill(boss(232, "Lord Incendius"), 125, true) -- in combat, no Hint yet
  r:Close()
  H.eq(names(r:Alert(131)), {})
  H.eq(names(r:OutOfCombat(140)), { "Lord Incendius" }, "the kill in combat still gets its Hint")
  H.eq(names(r:Tick(152)), { "Bael'Gar" }, "the hinted kill still gets its Alert")
  H.eq(names(r:Tick(170)), { "Lord Incendius" })
  H.eq(names(r:Alert(170)), { "Bael'Gar", "Lord Incendius" }, "Fineous never comes back")
  H.eq(names(r:Kill(FINEOUS, 400, false)), { "Fineous Darkvire" }, "his next kill reminds again")
end)

H.test("an Alert due in combat waits until out of combat; its 90 s count from when it shows", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  H.eq(names(r:Tick(130, true)), {}, "due, but in combat")
  H.eq(names(r:Alert(130)), {})
  H.eq(names(r:Tick(150, false)), { "Fineous Darkvire" }, "shows once out of combat")
  H.eq(names(r:Alert(239)), { "Fineous Darkvire" })
  r:Tick(240)
  H.eq(names(r:Alert(240)), {}, "gone 90 s after it showed")
end)

H.test("an ignored Boss leaves the Alert by itself 90 s after it joined, each Boss on its own", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false) -- Alert at 130
  r:Kill(boss(232, "Lord Incendius"), 150, false) -- Alert at 180
  r:Tick(130)
  r:Tick(180)
  H.eq(names(r:Alert(219)), { "Fineous Darkvire", "Lord Incendius" })
  H.eq(names(r:Tick(220)), {})
  H.eq(names(r:Alert(220)), { "Lord Incendius" }, "Fineous gone 90 s after his Alert")
  H.eq(names(r:Alert(270)), {}, "Incendius gone 90 s after his")
  H.eq(names(r:Tick(270)), {})
  H.eq(names(r:OutOfCombat(280)), {}, "no further Hint for those kills")
  H.eq(names(r:Tick(400)), {}, "nor an Alert")
end)

H.test("a Boss whose Alert came due unseen (a long loading screen) shows at the next Tick, for its full 90 s", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  H.eq(names(r:Tick(500)), { "Fineous Darkvire" })
  H.eq(names(r:Alert(589)), { "Fineous Darkvire" })
  r:Tick(590)
  H.eq(names(r:Alert(590)), {})
end)

H.test("a ? Boss reminds; a ✗ Boss, one that Paid Today and a kill outside a dungeon do not", function()
  local r = Reminder.Open({})
  H.eq(names(r:Kill(boss(227, "High Interrogator Gerstahn", "unknown"), 100, false)), { "High Interrogator Gerstahn" })
  H.eq(names(r:Kill(boss(228, "Lord Roccor", "no"), 100, false)), {}, "✗")
  H.eq(names(r:Kill(boss(234, "Fineous Darkvire", "yes", true), 100, false)), {}, "Paid Today")
  H.eq(names(r:Kill(boss(663, "Lucifron", "unknown", false, false), 100, false)), {}, "no dungeon (a raid)")
  r:Tick(130)
  H.eq(names(r:Alert(130)), { "High Interrogator Gerstahn" })
end)

H.test("a second kill of a Boss already pending adds no second row", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  H.eq(names(r:Kill(FINEOUS, 110, false)), {})
  r:Tick(140)
  H.eq(names(r:Alert(140)), { "Fineous Darkvire" })
end)

H.test("the Reminder switch is on on a fresh install and kept in the db", function()
  local db = {}
  H.eq(Reminder.Open(db):IsOn(), true)
  Reminder.Open(db):SetOn(false)
  H.eq(Reminder.Open(db):IsOn(), false, "off after a reload")
  Reminder.Open(db):SetOn(true)
  H.eq(Reminder.Open(db):IsOn(), true)
end)

H.test("switched off, a kill reminds of nothing; switching off drops what is pending", function()
  local r = Reminder.Open({})
  r:Kill(FINEOUS, 100, false)
  r:Tick(130)
  r:SetOn(false)
  H.eq(names(r:Alert(131)), {}, "the Alert empties")
  H.eq(names(r:Kill(boss(232, "Lord Incendius"), 140, false)), {})
  H.eq(names(r:Tick(200)), {})
  r:SetOn(true)
  H.eq(names(r:Alert(200)), {}, "nothing comes back when switched on again")
end)

H.test("the Reminder is idle with no pending kill: on a fresh start, after the Real, after Close", function()
  local r = Reminder.Open({})
  H.eq(r:IsIdle(), true)
  r:Kill(FINEOUS, 100, true)
  H.eq(r:IsIdle(), false, "a kill waiting for its Hint")
  r:Real(234)
  H.eq(r:IsIdle(), true)
  r:Kill(FINEOUS, 200, false)
  r:Tick(230)
  r:Close()
  H.eq(r:IsIdle(), true)
end)

H.test("the Hint's words: the Bosses killed and the Real not looted yet", function()
  H.eq(Reminder.HintText({ "Bael'Gar" }, "[Tarnished Undermine Real]"),
    "Bael'Gar killed - [Tarnished Undermine Real] not looted yet.")
  H.eq(Reminder.HintText({ "Phalanx", "Magmus" }, "Real"), "Phalanx, Magmus killed - Real not looted yet.")
end)
