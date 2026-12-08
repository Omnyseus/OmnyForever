local H = require("harness")

-- Chat lines a Printer sends to the default chat frame.
local function captureChat()
  local lines = {}
  _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) lines[#lines + 1] = m end }
  return lines
end

print("Print")

H.test("a Module's Printer puts its coloured name in front of the text", function()
  local Core = H.loadCore()
  local chat = captureChat()
  local say = Core.Printer("BetaCarrot", "ff9933")
  say("on.")
  H.eq(chat, { "|cffff9933BetaCarrot|r: on." })
end)

print("Style")

local PINK = { 1.0, 0.4, 0.8 }

H.test("a Module's Style has the Module's accent on the shared base colours", function()
  local Core = H.loadCore()
  local C = Core.NewStyle({ accent = PINK }).COLOR
  H.eq(C.accent, PINK)
  H.eq(C.bg, Core.Style.COLOR.bg, "same base as the Core")
  H.eq(C.text, Core.Style.COLOR.text, "same text colour as the Core")
end)

H.test("the Core's own Style is ice blue (#8CD3F5), whatever accent a Module picks", function()
  local Core = H.loadCore()
  Core.NewStyle({ accent = PINK })
  H.eq(Core.Style.COLOR.accent, { 0.549, 0.827, 0.961 })
end)

H.test("Coins colours the g / s / c letters of a money text", function()
  local Style = H.loadCore().NewStyle({ accent = PINK })
  H.eq(Style.Coins("1g 20s 5c"), "1|cffffd100g|r 20|cffc7c7cfs|r 5|cffeda55fc|r")
end)

H.test("Coins leaves letters alone that are not after a digit or are part of a word", function()
  local Style = H.loadCore().Style
  H.eq(Style.Coins("Craft cost (4gs)"), "Craft cost (4gs)")
end)
