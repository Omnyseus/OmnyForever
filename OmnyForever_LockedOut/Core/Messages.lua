-- LockedOut: which of the game's messages matter (pure).
local _, ns = ...

local Messages = {}
ns.Messages = Messages

-- The English wording, used where the client gives no format string.
local ENGLISH = { reset = "%s has been reset.", refusal = "You have entered too many instances recently." }

-- A format string ("%s has been reset.") as a Lua pattern for the whole message.
local function pattern(format)
  local p = format:gsub("%%%d?%$?s", "\0"):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("%z", ".+")
  return "^" .. p .. "$"
end

-- What a system or error message `text` is: "reset" (the game reset an
-- instance), "refusal" (the game refused the player at the portal because of
-- the Limit), "instance" (anything else naming instances, kept to find a
-- wording not known yet) or nil. `formats` = { reset, refusal }: the client's
-- own format strings where it has them.
function Messages.Kind(text, formats)
  if type(text) ~= "string" then return nil end
  for _, kind in ipairs({ "reset", "refusal" }) do
    local format = type(formats[kind]) == "string" and formats[kind] or ENGLISH[kind]
    if text:find(pattern(format)) or text:find(pattern(ENGLISH[kind])) then return kind end
  end
  local lower = text:lower()
  if lower:find("instance", 1, true) or lower:find("reset", 1, true) then return "instance" end
  return nil
end
