-- LootBoss: one Log Line as plain text. Client values may be secret (the
-- client hides them from AddOns), links and colour codes are turned into
-- plain text so the Export can be copied out of the game as it is.
local _, ns = ...

local Text = {}
ns.Text = Text

Text.SECRET = "<secret>"

-- s without the client's escape codes: a link becomes "[Name]{item:12345}"
-- (its kind and first number), colours, textures and atlases go, any other
-- "|" becomes "/" and line breaks become spaces.
function Text.Plain(s)
  s = s:gsub("|H(.-)|h(.-)|h", function(link, label)
    return label .. "{" .. (link:match("^(%a+:%-?%d+)") or link) .. "}"
  end)
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
  s = s:gsub("|", "/"):gsub("[\r\n]+", " ")
  return s
end

-- A client value as text: "<secret>" for a secret one (isSecret(v)), "nil",
-- plain text for a string, numbers and booleans as Lua writes them, "<table>"
-- and the like for anything else.
function Text.Value(v, isSecret)
  if isSecret and isSecret(v) then return Text.SECRET end
  if v == nil then return "nil" end
  local kind = type(v)
  if kind == "string" then return Text.Plain(v) end
  if kind == "number" or kind == "boolean" then return tostring(v) end
  return "<" .. kind .. ">"
end

-- A Log Line: "<stamp> <TAG> key=value key=value"; fields is a list of
-- { key, value } pairs (a nil value is written as "nil"), values with spaces
-- are quoted.
function Text.Line(stamp, tag, fields, isSecret)
  local parts = { stamp, tag }
  for _, pair in ipairs(fields or {}) do
    local v = Text.Value(pair[2], isSecret)
    if v:find("[%s=]") then v = '"' .. v:gsub('"', "'") .. '"' end
    parts[#parts + 1] = pair[1] .. "=" .. v
  end
  return table.concat(parts, " ")
end

-- A list of numbers as "1,2,3"; at most `max` of them, then "…(+N)".
function Text.Numbers(list, max)
  local shown = {}
  for i = 1, math.min(#list, max or #list) do shown[i] = tostring(list[i]) end
  local text = table.concat(shown, ",")
  if max and #list > max then text = text .. ",...(+" .. (#list - max) .. ")" end
  return text
end
