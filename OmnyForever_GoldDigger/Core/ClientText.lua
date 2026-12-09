-- GoldDigger: turns one of the client's own texts ("You loot %s", "%d Gold")
-- into a Lua pattern, to read a chat message written with it (pure).
local _, ns = ...

local ClientText = {}
ns.ClientText = ClientText

-- A Lua pattern for a client text: everything literal, each placeholder
-- (%s, %d, %1$s, %2$d) replaced by captures[its letter]. Also returns the
-- letters of the placeholders in the order they stand in the text. nil for
-- no text.
function ClientText.Pattern(text, captures)
  if type(text) ~= "string" then return nil end
  local letters = {}
  local marked = text:gsub("%%%d*%$?([sd])", function(letter)
    letters[#letters + 1] = letter
    return "\0"
  end)
  local escaped = marked:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
  local i = 0
  local pattern = escaped:gsub("%z", function()
    i = i + 1
    return captures[letters[i]]
  end)
  return pattern, letters
end
