-- How a running time and an amount of money are written.
local H = require("harness")
local ns = H.loadCore()
local Format = ns.Format

io.write("Format\n")

H.test("a running time is written as minutes and seconds, with hours once there are any", function()
  H.eq({ Format.Duration(0), Format.Duration(59), Format.Duration(125), Format.Duration(3600), Format.Duration(36125.9) },
    { "0:00", "0:59", "2:05", "1:00:00", "10:02:05" })
end)

H.test("money is written in gold, silver and copper, empty coins left out", function()
  H.eq({ Format.Money(0), Format.Money(45), Format.Money(700), Format.Money(10203), Format.Money(12340000),
    Format.Money(10005) }, { "0c", "45c", "7s", "1g 2s 3c", "1234g", "1g 5c" })
end)

H.test("money is rounded to whole copper", function()
  H.eq({ Format.Money(1999.6), Format.Money(0.4) }, { "20s", "0c" })
end)

H.test("a change of money is written with its sign", function()
  H.eq({ Format.Change(10203), Format.Change(-700), Format.Change(0), Format.Change(-0.2) },
    { "+1g 2s 3c", "-7s", "0c", "0c" })
end)
