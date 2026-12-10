-- The Badge of each Verdict.
local H = require("harness")
local ns = H.loadCore()
local B = ns.Badge

print("Badge")

H.test("each Verdict has its Badge text and colour key", function()
  H.eq({ B.For("disenchant"), B.For("vendor"), B.For("auction"), B.For("unknown") }, {
    { text = "DE", color = "disenchant" }, { text = "V", color = "vendor" },
    { text = "AH", color = "auction" }, { text = "?", color = "unknown" },
  })
end)

H.test("no Verdict, no Badge", function()
  H.eq(B.For(nil), nil)
end)
