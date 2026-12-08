local H = require("harness")
local test, eq = H.test, H.eq
local Money = H.loadCore().Money

print("Money")

test("gold, silver and copper are shown with two-digit silver and copper", function()
  eq(Money.format(12005), "1g 20s 05c")
end)

test("amounts start at their highest non-zero unit", function()
  eq(Money.format(2005), "20s 05c")
  eq(Money.format(7), "7c")
end)

test("zero copper is left off, zero silver between gold and copper is kept", function()
  eq(Money.format(60000), "6g 00s")
  eq(Money.format(10005), "1g 00s 05c")
end)

test("nothing is 0c", function()
  eq(Money.format(0), "0c")
end)

test("a negative amount (a negative Margin) keeps its sign in front", function()
  eq(Money.format(-12005), "-1g 20s 05c")
  eq(Money.format(-500), "-5s")
end)
