-- The split bar: how wide each part of a Haul (money, vendor-valued items,
-- auction-valued items) is drawn in a bar of a given width, 1px apart.
local H = require("harness")
local ns = H.loadCore()
local Split = ns.Split

io.write("Split\n")

H.test("the parts share the bar by their copper, the gaps between them taken out first", function()
  -- 3g 26s money, 4g 60s vendor, 6g 96s auction (22 / 31 / 47 %) in 302 px: 300 px for the parts.
  H.eq(Split.Widths({ money = 32600, vendor = 46000, auction = 69600 }, 302, 1), { money = 66, vendor = 93, auction = 141 })
end)

H.test("a part of 0 copper is not drawn and takes no gap: one part alone fills the bar", function()
  H.eq(Split.Widths({ money = 500, vendor = 0, auction = 0 }, 174, 1), { money = 174, vendor = 0, auction = 0 })
  H.eq(Split.Widths({ money = 0, vendor = 300, auction = 100 }, 101, 1), { money = 0, vendor = 75, auction = 25 })
end)

H.test("a part however small is drawn at least 1 px wide", function()
  H.eq(Split.Widths({ money = 1, vendor = 0, auction = 1000000 }, 100, 1), { money = 1, vendor = 0, auction = 98 })
end)

H.test("the pixels left over by rounding go to the parts that lost most, of equal losses the left one", function()
  H.eq(Split.Widths({ money = 100, vendor = 100, auction = 100 }, 100, 1), { money = 33, vendor = 33, auction = 32 })
end)

H.test("an empty Haul draws no part", function()
  H.eq(Split.Widths({ money = 0, vendor = 0, auction = 0 }, 174, 1), { money = 0, vendor = 0, auction = 0 })
end)
