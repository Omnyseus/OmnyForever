-- Arcade: the messages Omny Arcade clients whisper each other (AddOn
-- messages, prefix Protocol.PREFIX). Pure: text in, fields out.
--
-- Every message is "<version>|<TYPE>|<fields...>" with "|" between fields.
-- The version and type come first in every version of the protocol, so an
-- older or newer client can still read them and answer "version".
--   PING                          who has Omny Arcade? (party/raid, or a whisper for /oa ping)
--   PONG|<status>                 answer: ready, busy or dnd
--   CHAL|<id>                     a Challenge to a Class Duel (the sender takes seat 1)
--   ACC|<id>                      Challenge accepted
--   DEC|<id>|<reason>             Challenge declined (declined, busy, dnd, combat, instance, timeout, wait, version)
--   CAN|<id>                      Challenge withdrawn
--   LOCK|<id>|<round>|<hash>|<checksum>   a hidden Pick is made (round 0 = the class)
--   SHOW|<id>|<round>|<choice>|<salt>|<auto>   the Pick revealed (auto 1 = picked by the timer)
--   GG|<id>|<reason>              the sender gives up (surrender, afk, closed): the receiver wins
--   BYE|<id>|<reason>             the Duel is called off without a result (desync, cheat)
local _, ns = ...

local Protocol = {}
ns.Protocol = Protocol

Protocol.PREFIX = "OmnyArcade"
Protocol.VERSION = "1"

-- How many fields (after version and type) each type carries.
local FIELDS = { PING = 0, PONG = 1, CHAL = 1, ACC = 1, DEC = 2, CAN = 1, LOCK = 4, SHOW = 5, GG = 2, BYE = 2 }
Protocol.FIELDS = FIELDS

-- The message text for type and its fields (strings or numbers without "|").
function Protocol.Encode(msgType, ...)
  assert(FIELDS[msgType], "unknown message type " .. tostring(msgType))
  local parts = { Protocol.VERSION, msgType }
  for i = 1, select("#", ...) do
    local v = tostring((select(i, ...)))
    assert(not v:find("|", 1, true), "field contains |")
    parts[#parts + 1] = v
  end
  assert(#parts - 2 == FIELDS[msgType], msgType .. " needs " .. FIELDS[msgType] .. " fields")
  return table.concat(parts, "|")
end

-- Reads a message: { version, type, fields = { ... } }, or nil when it is
-- not one (no version or type). A message of the own version must have the
-- right number of fields (nil otherwise); one of another version is
-- returned as it is, for the version answer.
function Protocol.Decode(text)
  if type(text) ~= "string" then return nil end
  local parts = {}
  for field in (text .. "|"):gmatch("([^|]*)|") do parts[#parts + 1] = field end
  local version, msgType = parts[1], parts[2]
  if not version or version == "" or not msgType or msgType == "" then return nil end
  local fields = {}
  for i = 3, #parts do fields[#fields + 1] = parts[i] end
  if version == Protocol.VERSION and FIELDS[msgType] ~= #fields then return nil end
  return { version = version, type = msgType, fields = fields }
end
