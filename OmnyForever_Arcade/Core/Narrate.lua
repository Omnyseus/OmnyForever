-- Arcade: a revealed Round in plain words, from one player's side: "Your
-- Hammer of Justice breaks Un Ravell's Evasion: 4 damage, Un Ravell is
-- stunned." Pure: Rules events in, lines out (the Duel window's Last Round
-- panel and log).
local _, ns = ...

local Narrate = {}
ns.Narrate = Narrate

local function stunText(e, target, isMe)
  if e.stun then return isMe and ", you are stunned" or (", " .. target .. " is stunned") end
  return isMe and ", no stun (you were immune)" or (", no stun (" .. target .. " was immune)")
end

-- One event as a sentence. mine: the event is the reader's; opp: the
-- opponent's name. nil when another line already says it.
local function sentence(e, mine, opp)
  local k = e.kind
  local actor = mine and ("Your " .. e.card) or (opp .. "'s " .. e.card)
  local target = mine and opp or "you"
  local theirCard = mine and (opp .. "'s " .. tostring(e.other)) or ("your " .. tostring(e.other))
  if k == "hit" then
    local how = ""
    if e.interrupts then how = " and interrupts " .. theirCard
    elseif e.exposed then how = " (+2: " .. (mine and (opp .. " was") or "you were") .. " focusing)" end
    return actor .. " hits " .. target .. " for " .. e.dmg .. how .. (e.doubled and ", doubled" or "") .. "."
  elseif k == "blocked" then
    return actor .. " is blocked by " .. theirCard .. (e.wasted and ", Recklessness wasted" or "") .. "."
  elseif k == "held" then
    if not e.gains or e.gains == "" then return nil end
    return (mine and "Your block" or (opp .. "'s block")) .. " pays off: " .. e.gains .. "."
  elseif k == "idle" then
    return actor .. " had nothing to block."
  elseif k == "stopped" then
    return actor .. " is stopped by " .. theirCard .. "."
  elseif k == "broke" or k == "disrupted" then
    return actor .. (k == "broke" and " breaks " or " stops ") .. theirCard .. ": " .. e.dmg .. " damage"
      .. stunText(e, mine and opp or "you", not mine) .. "."
  elseif k == "heal" then
    return actor .. " heals " .. (mine and "you" or opp) .. " for " .. e.heal .. "."
  elseif k == "expose" then
    return actor .. ": " .. (mine and (opp .. " must") or "you must") .. " pick openly next Round."
  elseif k == "focus" then
    return actor .. ": " .. tostring(e.gains) .. "."
  end
  -- interrupted, fizzled: the other card's line says it; clash: said once.
  return nil
end

-- The Round's events as lines { side = "me" | "them" | "both", text }: mine
-- first, then theirs, then what concerns both.
function Narrate.Lines(events, mySeat, opp)
  local mineLines, theirLines, both = {}, {}, {}
  for _, e in ipairs(events) do
    if e.kind == "clash" then
      if e.seat == 1 then both[#both + 1] = { side = "both", text = "Both Controls clash: nothing happens." } end
    elseif not e.seat then
      both[#both + 1] = { side = "both", text = e.text }
    else
      local mine = e.seat == mySeat
      local text = sentence(e, mine, opp)
      if text then
        local list = mine and mineLines or theirLines
        list[#list + 1] = { side = mine and "me" or "them", text = text }
      end
    end
  end
  for _, l in ipairs(theirLines) do mineLines[#mineLines + 1] = l end
  for _, l in ipairs(both) do mineLines[#mineLines + 1] = l end
  return mineLines
end
