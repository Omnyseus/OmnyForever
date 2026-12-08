-- Board timing: which Drops the Board shows, and when it opens and closes.
-- Driven like the game drives it: the loot history read again (Drops), the
-- Drops the player may roll on (own Drops: rollID -> item and time left), the
-- mouse, the X, time.
local H = require("harness")
local ns = H.loadCore()
local BoardTiming = ns.BoardTiming

local function link(itemID) return "|cffa335ee|Hitem:" .. itemID .. "::::::::60:::::|h[Item " .. itemID .. "]|h|r" end

-- A Drop as ns.Drop.ReadEncounter gives it (only what the Board timing reads).
local function drop(key, itemID, finished)
  return { key = key, itemID = itemID, itemLink = link(itemID), finished = finished == true, groups = {} }
end
local function own(itemID, timeLeft) return { itemLink = link(itemID), timeLeft = timeLeft } end

local function newTiming(delay)
  return BoardTiming.New(function() return delay or 10 end)
end

-- The keys of the cards the Board shows, top first.
local function keys(b, now)
  local list = {}
  for _, card in ipairs(b:Cards(now)) do list[#list + 1] = card.key end
  return list
end

io.write("Board timing\n")

H.test("a new Drop the player may roll on opens the Board", function()
  local b = newTiming()
  b:Read({ drop("1:1:100", 100) }, {}, 0)
  H.eq(b:IsShown(), false, "closed before the player may roll on it")
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 1)
  H.eq(b:IsShown(), true)
  H.eq(keys(b, 1), { "1:1:100" })
end)

H.test("the Board stays open while a Drop runs and closes the delay after the last one finished", function()
  local b = newTiming(10)
  b:Read({}, {}, 0)
  b:Read({ drop("1:1:100", 100), drop("1:2:200", 200) }, { [7] = own(100, 60) }, 1)
  b:Tick(50)
  H.eq(b:IsShown(), true, "open while both run")
  b:Read({ drop("1:1:100", 100, true), drop("1:2:200", 200) }, {}, 52)
  b:Tick(70)
  H.eq(b:IsShown(), true, "open while the second still runs")
  b:Read({ drop("1:1:100", 100, true), drop("1:2:200", 200, true) }, {}, 75)
  b:Tick(84)
  H.eq(b:IsShown(), true, "open until the delay has passed")
  b:Tick(85)
  H.eq(b:IsShown(), false, "closed 10 s after the last Drop finished")
end)

H.test("the mouse on the Board holds it open; leaving starts the delay again", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  b:Read({ drop("1:1:100", 100, true) }, {}, 20)
  b:SetHovered(true, 25)
  b:Tick(60)
  H.eq(b:IsShown(), true, "open while hovered, long after the delay")
  b:SetHovered(false, 60)
  b:Tick(69)
  H.eq(b:IsShown(), true, "the delay starts again on leave")
  b:Tick(70)
  H.eq(b:IsShown(), false, "closed 10 s after the mouse left")
end)

H.test("leaving the Board while a Drop still runs does not shorten the delay after it ends", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  b:SetHovered(true, 5)
  b:SetHovered(false, 8)
  b:Read({ drop("1:1:100", 100, true) }, {}, 30)
  b:Tick(39)
  H.eq(b:IsShown(), true)
  b:Tick(40)
  H.eq(b:IsShown(), false)
end)

H.test("the X closes the Board at once, even while Drops run, until the next new Drop the player may roll on", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  b:Close()
  H.eq(b:IsShown(), false, "closed at once")
  b:Read({ drop("1:1:100", 100), drop("1:2:200", 200) }, { [7] = own(100, 55) }, 5)
  H.eq(b:IsShown(), false, "the same own Drop and a Drop the player may not roll on keep it closed")
  b:Read({ drop("1:1:100", 100), drop("1:2:200", 200), drop("1:3:300", 300) },
    { [7] = own(100, 50), [8] = own(300, 60) }, 10)
  H.eq(b:IsShown(), true, "the next new Drop the player may roll on opens it again")
end)

H.test("a Drop the player may not roll on never opens the Board", function()
  local b = newTiming(10)
  b:Read({}, {}, 0)
  b:Read({ drop("1:1:100", 100) }, {}, 1)
  b:Read({ drop("1:1:100", 100, true) }, {}, 2)
  H.eq(b:IsShown(), false)
end)

H.test("the Board shows the running Drops and those that finished while it was open, newest on top", function()
  local b = newTiming(10)
  local old = drop("1:1:100", 100, true) -- an earlier boss, long finished
  b:Read({ old }, {}, 0)
  b:Read({ old, drop("2:1:200", 200), drop("2:2:300", 300) }, { [7] = own(200, 60) }, 1)
  H.eq(keys(b, 1), { "2:2:300", "2:1:200" }, "no card for the Drop finished before")
  b:Read({ old, drop("2:1:200", 200, true), drop("2:2:300", 300), drop("3:1:400", 400) }, {}, 5)
  H.eq(keys(b, 5), { "3:1:400", "2:2:300", "2:1:200" }, "a finished Drop stays; a newer one goes on top")
end)

H.test("once the Board closed, the Drops that finished meanwhile are gone from it", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  b:Read({ drop("1:1:100", 100, true) }, {}, 10)
  b:Tick(20)
  b:Read({ drop("1:1:100", 100, true), drop("2:1:200", 200) }, { [8] = own(200, 60) }, 30)
  H.eq(keys(b, 30), { "2:1:200" })
end)

H.test("a Drop that finished while the Board was closed is not on it when it opens again", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  b:Close()
  b:Read({ drop("1:1:100", 100, true) }, {}, 10)
  b:Read({ drop("1:1:100", 100, true), drop("2:1:200", 200) }, { [8] = own(200, 60) }, 12)
  H.eq(keys(b, 12), { "2:1:200" })
end)

-- The time left of the card with key (nil when the card shows none).
local function timeLeft(b, now, key)
  for _, card in ipairs(b:Cards(now)) do
    if card.key == key then return card.timeLeft end
  end
  error("no card " .. key)
end

H.test("a card shows the time left to pick from the own Drop of its item, also after the player picked", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100), drop("1:2:200", 200) }, { [7] = own(200, 60) }, 0)
  H.eq(timeLeft(b, 0, "1:2:200"), 60)
  H.eq(timeLeft(b, 0, "1:1:100"), nil, "no time left for a Drop the player may not roll on")
  H.eq(timeLeft(b, 14.5, "1:2:200"), 46, "counts down")
  b:Read({ drop("1:1:100", 100), drop("1:2:200", 200) }, {}, 20) -- the player picked: no longer an own Drop
  H.eq(timeLeft(b, 20, "1:2:200"), 40)
  H.eq(timeLeft(b, 75, "1:2:200"), 0, "never below 0")
  b:Read({ drop("1:1:100", 100), drop("1:2:200", 200, true) }, {}, 30)
  H.eq(timeLeft(b, 30, "1:2:200"), nil, "gone once finished")
end)

H.test("two copies of one item: each own Drop gives one of them the time left", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100), drop("1:1:100#2", 100) }, { [7] = own(100, 60) }, 0)
  b:Read({ drop("1:1:100", 100), drop("1:1:100#2", 100) }, { [7] = own(100, 58), [8] = own(100, 50) }, 2)
  H.eq(timeLeft(b, 2, "1:1:100"), 58)
  H.eq(timeLeft(b, 2, "1:1:100#2"), 50)
end)

H.test("an own Drop the loot history does not report yet shows as a card of its item until it does", function()
  local b = newTiming(10)
  b:Read({}, { [7] = own(100, 60) }, 0)
  local cards = b:Cards(0)
  H.eq(#cards, 1)
  H.eq({ cards[1].drop.itemLink, cards[1].drop.finished, #cards[1].drop.groups, cards[1].timeLeft },
    { link(100), false, 0, 60 })
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 59) }, 1)
  H.eq(keys(b, 1), { "1:1:100" }, "replaced by the Drop")
  H.eq(timeLeft(b, 1, "1:1:100"), 59)
end)

H.test("the close delay is read each time: 0 closes the Board as soon as the last Drop finished", function()
  local delay = 10
  local b = BoardTiming.New(function() return delay end)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  delay = 0
  b:Read({ drop("1:1:100", 100, true) }, {}, 5)
  H.eq(b:IsShown(), false)
end)

H.test("an own Drop does not hold the Board open once the loot history says it finished", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  b:Read({ drop("1:1:100", 100, true) }, { [7] = own(100, 30) }, 30) -- the game has not taken it off yet
  b:Tick(40)
  H.eq(b:IsShown(), false)
end)

H.test("a Drop the loot history never finishes stops counting as running after STALE_AFTER", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, {}, 0) -- e.g. still running at login; the game never sends its end
  b:Read({ drop("1:1:100", 100), drop("2:1:200", 200) }, { [7] = own(200, 60) }, 100)
  H.eq(keys(b, 100), { "2:1:200", "1:1:100" })
  b:Read({ drop("1:1:100", 100), drop("2:1:200", 200, true) }, {}, 150)
  b:Tick(BoardTiming.STALE_AFTER - 1)
  H.eq(b:IsShown(), true, "still running")
  b:Tick(BoardTiming.STALE_AFTER)
  H.eq(keys(b, BoardTiming.STALE_AFTER), { "2:1:200" }, "no longer on the Board")
  b:Tick(BoardTiming.STALE_AFTER + 10)
  H.eq(b:IsShown(), false, "closed the delay after it went stale")
end)

H.test("an own Drop is not matched to a stale copy of its item", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, {}, 0)
  local later = BoardTiming.STALE_AFTER + 5
  b:Read({ drop("1:1:100", 100), drop("2:1:100", 100) }, { [7] = own(100, 60) }, later)
  H.eq(timeLeft(b, later, "2:1:100"), 60)
end)

-- Preview: made-up sample Drops, as the Module Tab's Preview gives them.
local function samples()
  return {
    { key = "sample:1", drop = drop("sample:1", 100), timeLeft = 45 },
    { key = "sample:2", drop = drop("sample:2", 200, true) },
    { key = "sample:3", drop = drop("sample:3", 300, true) },
  }
end

H.test("Preview opens the Board with the sample Drops and keeps it open until the X", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100, true) }, {}, 0)
  b:Preview(samples(), 0)
  H.eq(b:IsShown(), true)
  H.eq(keys(b, 0), { "sample:1", "sample:2", "sample:3" })
  H.eq(timeLeft(b, 5, "sample:1"), 40, "the running sample counts down")
  b:Tick(500)
  H.eq(b:IsShown(), true, "still open long after the delay")
  b:Close()
  H.eq(b:IsShown(), false)
  b:Read({ drop("1:1:100", 100, true), drop("2:1:200", 200) }, { [7] = own(200, 60) }, 600)
  H.eq(keys(b, 600), { "2:1:200" }, "the samples are gone once the Board closed")
end)

H.test("a new Drop the player may roll on replaces the samples; the Board then closes as usual", function()
  local b = newTiming(10)
  b:Read({}, {}, 0)
  b:Preview(samples(), 0)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 5)
  H.eq(keys(b, 5), { "1:1:100" })
  b:Read({ drop("1:1:100", 100, true) }, {}, 20)
  b:Tick(30)
  H.eq(b:IsShown(), false, "closed the delay after the real Drop finished")
end)

H.test("a Drop the player may not roll on that comes up during Preview replaces the samples too", function()
  local b = newTiming(10)
  b:Read({}, {}, 0)
  b:Preview(samples(), 0)
  b:Read({ drop("1:1:100", 100) }, {}, 5)
  H.eq(keys(b, 5), { "1:1:100" })
end)

H.test("Preview while a real Drop is on the Board keeps the real one, no samples", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, { [7] = own(100, 60) }, 0)
  b:Preview(samples(), 1)
  H.eq(keys(b, 1), { "1:1:100" })
  b:Read({ drop("1:1:100", 100, true) }, {}, 2)
  b:Tick(12)
  H.eq(b:IsShown(), false, "and closes as usual")
end)

H.test("the close delay setting: whole seconds from 0 to 60, 10 when not set or not a number", function()
  H.eq({ BoardTiming.CloseDelay(nil), BoardTiming.CloseDelay("x"), BoardTiming.CloseDelay(0), BoardTiming.CloseDelay(25),
    BoardTiming.CloseDelay(60), BoardTiming.CloseDelay(-3), BoardTiming.CloseDelay(99), BoardTiming.CloseDelay(7.6) },
    { 10, 10, 0, 25, 60, 0, 60, 8 })
end)

H.test("the running sample's time left starts again once it ran out, so the Preview never looks stuck", function()
  local b = newTiming(10)
  b:Read({}, {}, 0)
  b:Preview(samples(), 0)
  H.eq({ timeLeft(b, 44.5, "sample:1"), timeLeft(b, 45, "sample:1"), timeLeft(b, 50, "sample:1") }, { 1, 45, 40 })
end)

H.test("Preview while a Drop the player may not roll on runs opens the Board with that real Drop, no samples", function()
  local b = newTiming(10)
  b:Read({ drop("1:1:100", 100) }, {}, 0)
  H.eq(b:IsShown(), false)
  b:Preview(samples(), 1)
  H.eq({ b:IsShown(), keys(b, 1) }, { true, { "1:1:100" } })
end)
