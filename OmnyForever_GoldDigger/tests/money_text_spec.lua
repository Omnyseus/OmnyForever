-- The money of the game's "You loot ..." chat message, read with the client's
-- own texts (they differ per client language).
local H = require("harness")
local ns = H.loadCore()
local MoneyText = ns.MoneyText

io.write("MoneyText\n")

local EN = { own = { "You loot %s", "Your share of the loot is %s." },
  gold = "%d Gold", silver = "%d Silver", copper = "%d Copper" }
local DE = { own = { "Ihr erhaltet Beute: %s", "Euer Anteil an der Beute: %s" },
  gold = "%d Gold", silver = "%d Silber", copper = "%d Kupfer" }

H.test("the player's own money is read in copper", function()
  H.eq(MoneyText.Copper("You loot 1 Gold, 2 Silver, 3 Copper", EN), 10203)
  H.eq(MoneyText.Copper("You loot 45 Copper", EN), 45)
  H.eq(MoneyText.Copper("You loot 7 Silver", EN), 700)
end)

H.test("the player's share of a group's money is read", function()
  H.eq(MoneyText.Copper("Your share of the loot is 12 Silver, 50 Copper.", EN), 1250)
end)

H.test("another player's money is not the player's", function()
  H.eq(MoneyText.Copper("Bonk loots 3 Gold.", EN), nil)
end)

H.test("a message without coins gives nothing", function()
  H.eq({ MoneyText.Copper("You loot nothing", EN), MoneyText.Copper("", EN), MoneyText.Copper(nil, EN) }, {})
end)

H.test("the client's language decides the words", function()
  H.eq(MoneyText.Copper("Ihr erhaltet Beute: 2 Gold, 10 Silber, 5 Kupfer", DE), 21005)
  H.eq(MoneyText.Copper("Euer Anteil an der Beute: 80 Kupfer", DE), 80)
  H.eq(MoneyText.Copper("You loot 5 Copper", DE), nil)
end)

H.test("large amounts with a thousands separator are read", function()
  H.eq(MoneyText.Copper("You loot 1,234 Gold, 5 Silver", EN), 12340500)
  H.eq(MoneyText.Copper("Ihr erhaltet Beute: 1.234 Gold", DE), 12340000)
end)

H.test("texts with numbered placeholders and pattern characters work", function()
  local odd = { own = { "You loot %1$s (bonus)." }, gold = "%1$d Gold", silver = "%1$d Silver", copper = "%1$d Copper" }
  H.eq(MoneyText.Copper("You loot 2 Silver (bonus).", odd), 200)
end)

H.test("of a message that also names another amount, the player's own is the first", function()
  local guild = { own = { "You loot %s", "You loot %s (%s deposited to guild bank)" },
    gold = "%d Gold", silver = "%d Silver", copper = "%d Copper" }
  H.eq(MoneyText.Copper("You loot 5 Silver (1 Gold deposited to guild bank)", guild), 500)
  H.eq(MoneyText.Copper("You loot 5 Silver", guild), 500)
end)

H.test("a coin text the client does not give is left out", function()
  H.eq(MoneyText.Copper("You loot 1 Gold, 2 Silver", { own = { "You loot %s" }, gold = "%d Gold" }), 10000)
  H.eq(MoneyText.Copper("You loot 1 Gold", { own = {} }), nil)
end)
