-- Arcade: the AddOn messages (C_ChatInfo) on the client. Whispers to one
-- player, PARTY/RAID for the lobby (never GUILD). A send the client throttles
-- (result 3 AddonMessageThrottle, 8 ChannelThrottle, 9 GeneralError, as
-- LibKeystone reads them on Forever) is tried again a second later, up to 5 times.
local _, ns = ...

local Protocol = ns.Protocol

local Comm = {}
ns.Comm = Comm

local RETRY = { [3] = true, [8] = true, [9] = true }
local MAX_TRIES, RETRY_AFTER = 5, 1
local LOG_SIZE = 12

-- For /oa debug: whether the prefix registered, and the last messages.
Comm.registered = nil
Comm.log = {}

local function remember(line)
  line = line:gsub("|", "||") -- shown in chat: keep "|r" and friends as text
  table.insert(Comm.log, 1, line)
  while #Comm.log > LOG_SIZE do table.remove(Comm.log) end
end

-- The sender's name as whispers need it: "Un Ravell" (Forever has no
-- realms, so any "-Realm" is dropped; names hold no hyphen).
function Comm.Short(name)
  if type(name) ~= "string" then return name end
  if type(Ambiguate) == "function" then
    local ok, short = pcall(Ambiguate, name, "none")
    if ok and type(short) == "string" then name = short end
  end
  return name:match("^([^%-]+)") or name
end

local function send(text, channel, target, tries)
  local api = C_ChatInfo and C_ChatInfo.SendAddonMessage
  if not api then return end
  local ok, result = pcall(api, Protocol.PREFIX, text, channel, target)
  local failed = not ok or result == false or (type(result) == "number" and result ~= 0)
  remember(string.format("out %s%s: %s%s", channel, target and (" " .. target) or "", text,
    failed and (" (result " .. tostring(ok and result or "error") .. ")") or ""))
  if failed and (not ok or result == false or RETRY[result]) and tries < MAX_TRIES and C_Timer then
    C_Timer.After(RETRY_AFTER, function() send(text, channel, target, tries + 1) end)
  end
end

function Comm.Whisper(target, text) send(text, "WHISPER", target, 1) end

-- To the raid or party the player is in (nothing when alone). true when sent.
function Comm.Group(text)
  local channel = (IsInRaid and IsInRaid()) and "RAID" or (IsInGroup and IsInGroup()) and "PARTY" or nil
  if not channel then return false end
  send(text, channel, nil, 1)
  return true
end

-- Registers the prefix and calls onMessage(channel, sender, text) for every
-- message with Omny Arcade's prefix (sender shortened as Comm.Short).
function Comm.Init(onMessage)
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, Protocol.PREFIX)
    Comm.registered = ok and tostring(result) or ("error: " .. tostring(result))
  else
    Comm.registered = "no C_ChatInfo"
  end
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("CHAT_MSG_ADDON")
  frame:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
    if prefix ~= Protocol.PREFIX then return end
    local from = Comm.Short(sender)
    remember(string.format("in  %s %s: %s", tostring(channel), tostring(from), tostring(text)))
    onMessage(channel, from, text)
  end)
end
