-- Which of the game's messages matter to LockedOut.
local H = require("harness")
local ns = H.loadCore()
local Messages = ns.Messages

print("Messages")

H.test("the game's reset message is a reset", function()
  H.eq(Messages.Kind("Stratholme has been reset.", {}), "reset")
end)

H.test("the game's refusal at the portal is a refusal", function()
  H.eq(Messages.Kind("You have entered too many instances recently.", {}), "refusal")
end)

H.test("the client's own wording (another language) is recognised through its format strings", function()
  local formats = { reset = "%s wurde zurückgesetzt.", refusal = "Ihr habt in letzter Zeit zu viele Instanzen betreten." }
  H.eq(Messages.Kind("Stratholme wurde zurückgesetzt.", formats), "reset")
  H.eq(Messages.Kind("Ihr habt in letzter Zeit zu viele Instanzen betreten.", formats), "refusal")
end)

H.test("a failed reset is no reset, but is kept as a message about instances", function()
  H.eq(Messages.Kind("Cannot reset Stratholme.  There are players still inside the instance.", {}), "instance")
end)

H.test("other messages do not matter", function()
  H.eq(Messages.Kind("Omny has come online.", {}), nil)
  H.eq(Messages.Kind(nil, {}), nil)
  H.eq(Messages.Kind(42, {}), nil)
end)
