-- The Item Value: what a looted item is worth, from the prices known of it.
-- This far the vendor price (ticket 03 adds the auction price).
local H = require("harness")
local ns = H.loadCore()
local ItemValue = ns.ItemValue

io.write("ItemValue\n")

H.test("an item is worth its vendor price times its count, the price source \"vendor\"", function()
  H.eq({ ItemValue.Of({ vendor = 400 }, 3) }, { 1200, "vendor" })
  H.eq({ ItemValue.Of({ vendor = 7 }, 1) }, { 7, "vendor" })
end)

H.test("an item without a vendor price is worth 0", function()
  H.eq({ ItemValue.Of({ vendor = 0 }, 5) }, { 0, "vendor" })
  H.eq({ ItemValue.Of({}, 5) }, { 0, "vendor" })
  H.eq({ ItemValue.Of(nil, 5) }, { 0, "vendor" })
  H.eq({ ItemValue.Of({ vendor = "12" }, 5) }, { 0, "vendor" })
  H.eq({ ItemValue.Of({ vendor = -3 }, 5) }, { 0, "vendor" })
end)

H.test("a count that is no positive number is worth 0", function()
  H.eq({ (ItemValue.Of({ vendor = 400 }, 0)), (ItemValue.Of({ vendor = 400 }, nil)) }, { 0, 0 })
end)
