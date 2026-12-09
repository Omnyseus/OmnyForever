-- The Item Value: what a looted item is worth, from the prices known of it.
-- `bind` is the item's bind type as the client gives it (0 none, 1 when
-- picked up, 2 when equipped, 3 when used, 4 quest).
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

H.test("an item that can be traded is worth its auction price when that is higher, the price source \"auction\"", function()
  H.eq({ ItemValue.Of({ vendor = 400, auction = 1500, bind = 0 }, 3) }, { 4500, "auction" })
end)

H.test("an auction price at or below the vendor price leaves the item at its vendor price", function()
  H.eq({ ItemValue.Of({ vendor = 400, auction = 300, bind = 0 }, 2) }, { 800, "vendor" })
  H.eq({ ItemValue.Of({ vendor = 400, auction = 400, bind = 0 }, 2) }, { 800, "vendor" })
end)

H.test("an item bound when picked up and a quest item are worth their vendor price, whatever the auction price", function()
  H.eq({ ItemValue.Of({ vendor = 400, auction = 1500, bind = 1 }, 2) }, { 800, "vendor" })
  H.eq({ ItemValue.Of({ vendor = 0, auction = 1500, bind = 4 }, 2) }, { 0, "vendor" })
end)

H.test("an item bound when equipped or used can be traded as looted", function()
  H.eq({ ItemValue.Of({ vendor = 400, auction = 1500, bind = 2 }, 1) }, { 1500, "auction" })
  H.eq({ ItemValue.Of({ vendor = 400, auction = 1500, bind = 3 }, 1) }, { 1500, "auction" })
end)

H.test("an item whose bind type the client does not say counts as tradable", function()
  H.eq({ ItemValue.Of({ vendor = 400, auction = 1500 }, 1) }, { 1500, "auction" })
  H.eq({ ItemValue.CanTrade(nil), ItemValue.CanTrade(0), ItemValue.CanTrade(1), ItemValue.CanTrade(4) },
    { true, true, false, false })
end)

H.test("an auction price that is no positive number is no price", function()
  H.eq({ ItemValue.Of({ vendor = 400, auction = "1500", bind = 0 }, 1) }, { 400, "vendor" })
  H.eq({ ItemValue.Of({ vendor = 400, auction = -5, bind = 0 }, 1) }, { 400, "vendor" })
  H.eq({ ItemValue.Of({ auction = 0, bind = 0 }, 1) }, { 0, "vendor" })
end)

H.test("an item no vendor buys is worth its auction price", function()
  H.eq({ ItemValue.Of({ auction = 90, bind = 0 }, 4) }, { 360, "auction" })
end)
