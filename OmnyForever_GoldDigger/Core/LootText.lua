-- GoldDigger: reads the item out of the game's loot message (pure). The
-- message is written in the client's language, so the client's own texts say
-- what to look for. `formats` is a list of { kind, text }:
--   kind   what the text means: "loot" (looted: enemies, chests, herbs, ore,
--          skinning), "pushed" (handed to the player: a quest reward, a
--          bought item), "created" (crafted). The caller decides which count.
--   text   the client's text: "You receive loot: %s." or, for a stack,
--          "You receive loot: %sx%d." (%s the item link, %d the count)
-- If the client sends looted items another way, this is the function to change.
local _, ns = ...

local ClientText = ns.ClientText

local LootText = {}
ns.LootText = LootText

local CAPTURES = { s = "(.+)", d = "(%d+)" }

-- The formats that have a text, the longest text first: a text with more
-- around the item is tried before a shorter one that would swallow it
-- ("...: %sx%d." before "...: %s."). Of equal texts the first given wins.
local function longestFirst(formats)
  local sorted = {}
  for i, format in ipairs(formats) do
    if type(format) == "table" and type(format.text) == "string" then
      sorted[#sorted + 1] = { kind = format.kind, text = format.text, index = i }
    end
  end
  table.sort(sorted, function(a, b)
    if #a.text ~= #b.text then return #a.text > #b.text end
    return a.index < b.index
  end)
  return sorted
end

-- What the player's own item message `text` says: { kind, link, id, count }
-- (id: the item ID of the link, nil when the item is named without a link;
-- count 1 when the text names none). nil for any other message.
function LootText.Read(text, formats)
  if type(text) ~= "string" or type(formats) ~= "table" then return nil end
  for _, format in ipairs(longestFirst(formats)) do
    local pattern, letters = ClientText.Pattern(format.text, CAPTURES)
    local found = { text:match("^" .. pattern .. "$") }
    if found[1] then
      local read = { kind = format.kind, count = 1 }
      for i, letter in ipairs(letters) do
        if letter == "s" then read.link = found[i] else read.count = tonumber(found[i]) or 1 end
      end
      if read.link then
        read.id = tonumber(read.link:match("|Hitem:(%d+)"))
        return read
      end
    end
  end
end
