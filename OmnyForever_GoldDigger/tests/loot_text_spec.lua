-- The item of the game's "You receive loot: ..." chat message, read with the
-- client's own texts (they differ per client language). Every text has a
-- kind: only "loot" is counted, the others are told apart so they are not.
local H = require("harness")
local ns = H.loadCore()
local LootText = ns.LootText

io.write("LootText\n")

local EN = {
  { kind = "loot", text = "You receive loot: %s." },
  { kind = "loot", text = "You receive loot: %sx%d." },
  { kind = "pushed", text = "You receive item: %s." },
  { kind = "pushed", text = "You receive item: %sx%d." },
  { kind = "created", text = "You create: %s." },
  { kind = "created", text = "You create: %sx%d." },
}
local DE = {
  { kind = "loot", text = "Ihr erhaltet Beute: %s." },
  { kind = "loot", text = "Ihr erhaltet Beute: %sx%d." },
}
local RUNECLOTH = "|cffffffff|Hitem:14047::::::::60:::::::|h[Runecloth]|h|r"
local FANG = "|cff9d9d9d|Hitem:7074:0:0:0|h[Chipped Claw]|h|r"

H.test("one looted item is read with its link, item ID and a count of 1", function()
  H.eq(LootText.Read("You receive loot: " .. FANG .. ".", EN), { kind = "loot", link = FANG, id = 7074, count = 1 })
end)

H.test("a looted stack is read with its count", function()
  H.eq(LootText.Read("You receive loot: " .. RUNECLOTH .. "x3.", EN),
    { kind = "loot", link = RUNECLOTH, id = 14047, count = 3 })
end)

H.test("a quest reward or bought item and a crafted item are told apart from loot", function()
  H.eq(LootText.Read("You receive item: " .. RUNECLOTH .. "x20.", EN).kind, "pushed")
  H.eq(LootText.Read("You receive item: " .. FANG .. ".", EN).kind, "pushed")
  H.eq(LootText.Read("You create: " .. RUNECLOTH .. "x2.", EN), { kind = "created", link = RUNECLOTH, id = 14047, count = 2 })
end)

H.test("another player's loot and any other message are not the player's", function()
  H.eq({ LootText.Read("Bonk receives loot: " .. RUNECLOTH .. "x3.", EN), LootText.Read("You receive loot", EN),
    LootText.Read("", EN), LootText.Read(nil, EN), LootText.Read("You receive loot: x.", nil) }, {})
end)

H.test("the client's language decides the words", function()
  H.eq(LootText.Read("Ihr erhaltet Beute: " .. RUNECLOTH .. "x2.", DE), { kind = "loot", link = RUNECLOTH, id = 14047, count = 2 })
  H.eq(LootText.Read("You receive loot: " .. RUNECLOTH .. "x2.", DE), nil)
end)

H.test("texts with numbered placeholders in another order work", function()
  local odd = { { kind = "loot", text = "Loot (%2$d): %1$s!" } }
  H.eq(LootText.Read("Loot (5): " .. RUNECLOTH .. "!", odd), { kind = "loot", link = RUNECLOTH, id = 14047, count = 5 })
end)

H.test("an item named without a link has no item ID", function()
  H.eq(LootText.Read("You receive loot: [Runecloth]x2.", EN), { kind = "loot", link = "[Runecloth]", count = 2 })
end)

H.test("of two kinds with the same text the first given wins", function()
  local same = { { kind = "loot", text = "You receive: %s." }, { kind = "pushed", text = "You receive: %s." } }
  H.eq(LootText.Read("You receive: " .. FANG .. ".", same).kind, "loot")
end)

H.test("a text that is missing or no text is left out", function()
  H.eq(LootText.Read("You receive loot: " .. FANG .. ".", { { kind = "pushed" }, "x", EN[1] }).kind, "loot")
end)
