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

H.test("a saved Session's date is written day.month. hour:minute, the year left out in this year", function()
  H.eq(Format.ShortDate({ year = 2026, month = 12, day = 9, hour = 21, min = 14 }, 2026), "09.12. 21:14")
  H.eq(Format.ShortDate({ year = 2026, month = 1, day = 30, hour = 7, min = 5 }, 2026), "30.01. 07:05")
end)

H.test("a date of another year is written with its year in two digits", function()
  H.eq(Format.ShortDate({ year = 2025, month = 12, day = 9, hour = 21, min = 14 }, 2026), "09.12.25 21:14")
  H.eq(Format.ShortDate({ year = 2009, month = 3, day = 1, hour = 0, min = 0 }, 2026), "01.03.09 00:00")
  H.eq(Format.ShortDate({ year = 2026, month = 12, day = 9, hour = 21, min = 14 }, nil), "09.12.26 21:14", "this year unknown")
end)

H.test("no date gives no text", function()
  H.eq(Format.ShortDate(nil, 2026), nil)
end)

H.test("an item link gives its name without brackets and its colour code", function()
  H.eq({ Format.LinkName("|cff1eff00|Hitem:12803::::::::60:::::::|h[Living Essence]|h|r") },
    { "Living Essence", "|cff1eff00" })
  H.eq({ Format.LinkName("[Runecloth]") }, { "Runecloth" }, "a bare name in brackets: no colour")
  H.eq({ Format.LinkName("Runecloth") }, { "Runecloth" })
  H.eq({ Format.LinkName(nil) }, {})
end)
