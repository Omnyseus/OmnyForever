-- The Boss Book: the dungeon Bosses learned from kills and Reals, their Real
-- Status and each character's Paid Today. Time is passed in.
local H = require("harness")
local ns = H.loadCore()
local BossBook = ns.BossBook

print("BossBook")

local CHAR = "Omny Bonk"
local DAY = 86400
-- A day: the daily reset is at 100000; "now" is some seconds before it.
local RESET = 100000
local function at(now) return now, RESET - now end

H.test("a kill adds the Boss with its name and dungeon, status unknown, in the order first seen", function()
  local book = BossBook.Open({}, CHAR)
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", at(90000))
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(90100))
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", at(90200))
  H.eq(book:Dungeons(at(90300)), {
    { name = "Blackrock Depths", paid = 0, reals = 0, bosses = {
      { id = 227, name = "High Interrogator Gerstahn", status = "unknown" },
      { id = 228, name = "Lord Roccor", status = "unknown" },
    } },
  })
end)

-- The names of a dungeon's Bosses with their status, as "Name:status".
local function names(dungeon)
  local list = {}
  for _, boss in ipairs(dungeon.bosses) do list[#list + 1] = boss.name .. ":" .. boss.status end
  return list
end

H.test("the seed adds the ten Blackrock Depths Real bosses as yes, in order; a later kill comes after them", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", at(90000))
  local dungeons = book:Dungeons(at(90000))
  H.eq(dungeons[1].name, "Blackrock Depths")
  H.eq(names(dungeons[1]), { "Fineous Darkvire:yes", "Lord Incendius:yes", "Bael'Gar:yes", "General Angerforge:yes",
    "Golem Lord Argelmach:yes", "Hurley Blackbreath:yes", "Phalanx:yes", "Ambassador Flamelash:yes", "Magmus:yes",
    "Emperor Dagran Thaurissan:yes", "High Interrogator Gerstahn:unknown" })
  H.eq(dungeons[1].bosses[10].id, 2790)
  H.eq(dungeons[1].reals, 10)
end)

H.test("the seed adds Stratholme after Blackrock Depths: its nine Real bosses as yes, the Black Guard Swordsmith as no",
  function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  local dungeons = book:Dungeons(at(90000))
  H.eq(#dungeons, 2)
  H.eq(dungeons[2].name, "Stratholme")
  H.eq(names(dungeons[2]), { "Archivist Galford:yes", "Balnazzar:yes", "The Unforgiven:yes",
    "Magistrate Barthilas:yes", "Nerub'enkan:yes", "Black Guard Swordsmith:no", "Baroness Anastari:yes",
    "Maleki the Pallid:yes", "Ramstein the Gorger:yes", "Baron Rivendare:yes" })
  local ids = {}
  for _, boss in ipairs(dungeons[2].bosses) do ids[#ids + 1] = boss.id end
  H.eq(ids, { 477, 478, 472, 482, 480, 2795, 479, 481, 483, 484 })
  H.eq({ dungeons[2].paid, dungeons[2].reals }, { 0, 9 })
end)

H.test("the seed never overwrites a Boss already in the book", function()
  local db = {}
  local book = BossBook.Open(db, CHAR)
  book:Kill(244, "Magmus", "Blackrock Depths", at(90000))
  book:Toggle(244)
  book:Seed()
  book:Seed()
  local list = names(book:Dungeons(at(90000))[1])
  H.eq(list[1], "Magmus:no")
  H.eq(#list, 10)
end)

H.test("clicking toggles a Boss to no and back to the status it had before", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", at(90000))
  H.eq({ book:Toggle(234), book:Toggle(234) }, { "no", "yes" })
  H.eq({ book:Toggle(227), book:Toggle(227) }, { "no", "unknown" })
  H.eq(book:Toggle(999), nil)
end)

-- The Boss entry with id in the book's list.
local function entry(book, id, now, resetIn)
  for _, dungeon in ipairs(book:Dungeons(now, resetIn)) do
    for _, boss in ipairs(dungeon.bosses) do if boss.id == id then return boss, dungeon end end
  end
end

H.test("a Real from an unknown NPC goes to the last kill in the dungeon: it becomes yes and Paid Today", function()
  local book = BossBook.Open({}, CHAR)
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", at(90000))
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(90100))
  H.eq(book:Real(9019, "Blackrock Depths", at(90130)), 228)
  local roccor, dungeon = entry(book, 228, at(90200))
  H.eq({ roccor.status, roccor.paidAt }, { "yes", 90130 })
  H.eq({ dungeon.paid, dungeon.reals }, { 1, 1 })
  H.eq(entry(book, 227, at(90200)).paidAt, nil)
end)

H.test("a Real from an NPC a Boss has paid from before goes to that Boss, not to the last kill", function()
  local db = {}
  local book = BossBook.Open(db, CHAR)
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(90000))
  book:Real(9019, "Blackrock Depths", at(90030))
  -- The next day (after a reload): Roccor, then Gerstahn; Roccor's corpse looted last.
  local nextDay = RESET + 3600
  local function tomorrow(now) return now, RESET + DAY - now end
  book = BossBook.Open(db, CHAR)
  book:Kill(228, "Lord Roccor", "Blackrock Depths", tomorrow(nextDay))
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", tomorrow(nextDay + 100))
  H.eq(book:Real(9019, "Blackrock Depths", tomorrow(nextDay + 130)), 228)
  H.eq(book:PaidAt(227, tomorrow(nextDay + 200)), nil)
  H.eq(book:PaidAt(228, tomorrow(nextDay + 200)), nextDay + 130)
end)

H.test("a seeded Stratholme Boss knows its NPC: its Real is not taken by a later kill without one", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  book:Kill(480, "Nerub'enkan", "Stratholme", at(90000))
  book:Kill(2795, "Black Guard Swordsmith", "Stratholme", at(90060))
  -- Nerub'enkan's corpse (NPC 10437) looted only now.
  H.eq(book:Real(10437, "Stratholme", at(90090)), 480)
  H.eq({ entry(book, 2795, at(90100)).status, entry(book, 2795, at(90100)).paidAt }, { "no", nil })
end)

H.test("the seed teaches a Boss already in the book its NPC, keeping its status and the NPCs it learned", function()
  local db = { bosses = {
    -- From v0.2.5: Nerub'enkan killed, never credited; Baroness Anastari paid from a second NPC.
    [480] = { name = "Nerub'enkan", dungeon = "Stratholme", order = 1, status = "unknown", npcs = {} },
    [479] = { name = "Baroness Anastari", dungeon = "Stratholme", order = 2, status = "no", before = "yes",
      npcs = { [99999] = true } },
  } }
  local book = BossBook.Open(db, CHAR)
  book:Seed()
  H.eq({ db.bosses[480].status, db.bosses[480].npcs }, { "unknown", { [10437] = true } })
  H.eq({ db.bosses[479].status, db.bosses[479].before, db.bosses[479].npcs },
    { "no", "yes", { [99999] = true, [10436] = true } })
  book:Kill(480, "Nerub'enkan", "Stratholme", at(90000))
  book:Kill(2795, "Black Guard Swordsmith", "Stratholme", at(90060))
  H.eq(book:Real(10437, "Stratholme", at(90090)), 480)
end)

H.test("the seed gives no Boss an NPC another Boss has already learned", function()
  local db = { bosses = {
    -- A Real from Nerub'enkan's corpse once went to the Swordsmith.
    [2795] = { name = "Black Guard Swordsmith", dungeon = "Stratholme", order = 1, status = "yes", npcs = { [10437] = true } },
    [480] = { name = "Nerub'enkan", dungeon = "Stratholme", order = 2, status = "unknown", npcs = {} },
  } }
  BossBook.Open(db, CHAR):Seed()
  H.eq({ db.bosses[480].npcs, db.bosses[2795].npcs, db.bosses[2795].status },
    { {}, { [10437] = true, [11121] = true }, "yes" })
end)

H.test("a Real outside a dungeon from an unknown NPC, or with no kill to take it, goes to no Boss", function()
  local book = BossBook.Open({}, CHAR)
  H.eq(book:Real(9019, "Blackrock Depths", at(90000)), nil)
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(90000))
  H.eq(book:Real(1234, nil, at(90010)), nil)
  H.eq(book:Real(1234, "Lower Blackrock Spire", at(90010)), nil)
end)

H.test("a Boss marked no becomes yes when a Real comes from it; clicking it then marks it no again", function()
  local book = BossBook.Open({}, CHAR)
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(90000))
  book:Toggle(228)
  book:Real(9019, "Blackrock Depths", at(90030))
  H.eq(entry(book, 228, at(90030)).status, "yes")
  H.eq({ book:Toggle(228), book:Toggle(228) }, { "no", "yes" })
end)

H.test("Paid Today ends at the daily reset; a kill from before the reset takes no Real after it", function()
  local book = BossBook.Open({}, CHAR)
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(RESET - 60))
  book:Real(9019, "Blackrock Depths", at(RESET - 30))
  H.eq(book:PaidAt(228, at(RESET - 1)), RESET - 30)
  local function tomorrow(now) return now, RESET + DAY - now end
  H.eq(book:PaidAt(228, tomorrow(RESET)), nil)
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", at(RESET - 20))
  H.eq(book:Real(1234, "Blackrock Depths", tomorrow(RESET + 10)), nil)
end)

H.test("per dungeon: Bosses that paid today of the yes Bosses; dungeons in the order first seen", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  book:Kill(234, "Fineous Darkvire", "Blackrock Depths", at(90000))
  book:Real(9056, "Blackrock Depths", at(90010))
  book:Kill(239, "Phalanx", "Blackrock Depths", at(90100))
  book:Real(9502, "Blackrock Depths", at(90110))
  book:Toggle(239) -- paid, then marked no: not a Real Boss any more
  book:Kill(9196, "Highlord Omokk", "Lower Blackrock Spire", at(90200))
  local list = {}
  for _, d in ipairs(book:Dungeons(at(90300))) do list[#list + 1] = d.name .. " " .. d.paid .. "/" .. d.reals end
  H.eq(list, { "Blackrock Depths 1/9", "Stratholme 0/9", "Lower Blackrock Spire 0/0" })
  H.eq(book:RealsToday(at(90300)), 2)
  H.eq(book:RealsToday(RESET + 10, DAY - 10), 0)
end)

H.test("the open Bosses of a dungeon: yes and unknown ones that have not paid today, in order", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  for _, id in ipairs({ 234, 232, 235, 236, 237, 238, 239 }) do book:Toggle(id) end
  book:Kill(244, "Magmus", "Blackrock Depths", at(90000))
  book:Real(9938, "Blackrock Depths", at(90010))
  book:Kill(227, "High Interrogator Gerstahn", "Blackrock Depths", at(90100))
  local open = {}
  for _, boss in ipairs(book:OpenIn("Blackrock Depths", at(90200))) do open[#open + 1] = boss.name end
  H.eq(open, { "Ambassador Flamelash", "Emperor Dagran Thaurissan", "High Interrogator Gerstahn" })
  H.eq(book:OpenIn("Scholomance", at(90200)), {})
  H.eq(#book:OpenIn("Stratholme", at(90200)), 9) -- the seeded nine, not the Black Guard Swordsmith (no)
end)

H.test("the NPC ID of a loot source is the 6th field of a Creature or Vehicle GUID", function()
  H.eq(BossBook.NpcID("Creature-0-5250-230-12345-9019-00004F1A2B"), 9019)
  H.eq(BossBook.NpcID("Vehicle-0-5250-230-12345-9938-00004F1A2B"), 9938)
  H.eq(BossBook.NpcID("Player-5250-0A1B2C3D"), nil)
  H.eq(BossBook.NpcID("Item-0-0-0-0-0-0"), nil)
  H.eq(BossBook.NpcID("Creature-0-1-2"), nil)
  H.eq(BossBook.NpcID(nil), nil)
end)

H.test("a later kill keeps a Boss's name and dungeon as first known", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  book:Kill(244, "Magmus der Feuerfürst", "Schwarzfelstiefen", at(90000))
  local dungeons = book:Dungeons(at(90000))
  H.eq({ #dungeons, dungeons[1].name, dungeons[1].bosses[9].name }, { 2, "Blackrock Depths", "Magmus" })
end)

H.test("without a daily reset time from the client, today is the last 24 hours", function()
  local book = BossBook.Open({}, CHAR)
  book:Kill(228, "Lord Roccor", "Blackrock Depths", 1000)
  book:Real(9019, "Blackrock Depths", 1030)
  H.eq(book:PaidAt(228, 1030 + DAY - 1, nil), 1030)
  H.eq(book:PaidAt(228, 1030 + DAY + 1, nil), nil)
end)

H.test("a kill without a readable name keeps the Boss's name; a new one is named by its encounter", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  book:Kill(244, nil, "Blackrock Depths", at(90000))
  book:Kill(230, nil, "Blackrock Depths", at(90100))
  local list = names(book:Dungeons(at(90100))[1])
  H.eq({ list[9], list[11] }, { "Magmus:yes", "Encounter 230:unknown" })
  book:Kill(230, "Golem Lord Argelmach's Golem", "Blackrock Depths", at(90200))
  H.eq(names(book:Dungeons(at(90200))[1])[11], "Golem Lord Argelmach's Golem:unknown")
end)

H.test("without a readable character a Real still teaches the Boss, but no Paid Today is recorded", function()
  local db = {}
  local book = BossBook.Open(db, nil)
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(90000))
  H.eq(book:Real(9019, "Blackrock Depths", at(90030)), 228)
  local roccor, dungeon = entry(book, 228, at(90100))
  H.eq({ roccor.status, roccor.paidAt, dungeon.paid }, { "yes", nil, 0 })
  H.eq(book:RealsToday(at(90100)), 0)
  H.eq(db.paid, {})
  H.eq(BossBook.Open(db, CHAR):PaidAt(228, at(90100)), nil)
end)

H.test("a Boss as the Reminder needs it: name, dungeon, status and whether it Paid Today", function()
  local book = BossBook.Open({}, CHAR)
  book:Seed()
  book:Kill(228, "Lord Roccor", "Blackrock Depths", at(90000))
  H.eq(book:Boss(228, at(90000)), { id = 228, name = "Lord Roccor", dungeon = "Blackrock Depths", status = "unknown",
    paid = false })
  book:Real(nil, "Blackrock Depths", at(90030))
  book:Toggle(234)
  H.eq({ book:Boss(228, at(90100)).paid, book:Boss(228, at(90100)).status }, { true, "yes" })
  H.eq(book:Boss(234, at(90100)).status, "no")
  H.eq(book:Boss(999, at(90100)), nil)
end)
