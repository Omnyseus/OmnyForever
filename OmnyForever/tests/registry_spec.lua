local H = require("harness")

print("Module registration")

local ORANGE = { 1.0, 0.541, 0.165 }

H.test("a Loaded Module that registers is listed with its key, name and accent", function()
  local Core = H.loadCore()
  Core.RegisterModule({ key = "BetaCarrot", name = "BetaCarrot", accent = ORANGE })
  local modules = Core.Modules()
  H.eq(#modules, 1)
  H.eq({ modules[1].key, modules[1].name, modules[1].accent }, { "BetaCarrot", "BetaCarrot", ORANGE })
end)

H.test("Modules are listed in the order they registered", function()
  local Core = H.loadCore()
  Core.RegisterModule({ key = "BetaCarrot", name = "BetaCarrot", accent = ORANGE })
  Core.RegisterModule({ key = "UwUnravelator", name = "UwUnravelator", accent = { 1, 0.4, 0.8 } })
  H.eq({ Core.Modules()[1].key, Core.Modules()[2].key }, { "BetaCarrot", "UwUnravelator" })
end)

H.test("a key registered twice is an error naming the key", function()
  local Core = H.loadCore()
  Core.RegisterModule({ key = "BetaCarrot", name = "BetaCarrot", accent = ORANGE })
  local ok, err = pcall(Core.RegisterModule, { key = "BetaCarrot", name = "Again", accent = ORANGE })
  H.eq(ok, false)
  H.eq(tostring(err):find("BetaCarrot", 1, true) ~= nil, true, "error names the key: " .. tostring(err))
  H.eq(#Core.Modules(), 1)
end)

H.test("a registration without key, name or accent is an error", function()
  local Core = H.loadCore()
  H.eq(pcall(Core.RegisterModule, { name = "X", accent = ORANGE }), false, "no key")
  H.eq(pcall(Core.RegisterModule, { key = "X", accent = ORANGE }), false, "no name")
  H.eq(pcall(Core.RegisterModule, { key = "X", name = "X" }), false, "no accent")
  H.eq(#Core.Modules(), 0)
end)

H.test("changing the returned list does not change the registered Modules", function()
  local Core = H.loadCore()
  Core.RegisterModule({ key = "BetaCarrot", name = "BetaCarrot", accent = ORANGE })
  table.remove(Core.Modules(), 1)
  H.eq(#Core.Modules(), 1)
end)
