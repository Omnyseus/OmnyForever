-- DustBuster: who can disenchant an item, and so whether it gets a Verdict.
-- The player's character when its skill is enough (then every Disenchantable
-- Item, bound or not); otherwise only an item that is not bound, which the
-- player can send to an Enchanter of the account.
local _, ns = ...

local Who = {}
ns.Who = Who

-- args = { skill (the character's enchanting skill, nil = none), required
-- (the item's Required Skill), bound, enchanters (the account's other
-- Enchanters { { name, skill }, ... }) }. Returns { show, disenchant, by,
-- need }: show = whether the item gets a Verdict; disenchant = whether
-- disenchanting is one of its options; by = "you" or the Enchanter to send it
-- to (the one with the lowest skill that suffices: a higher one may be
-- needed for other items); need = the Required Skill no Enchanter has yet
-- (with an Enchanter known, the player's own character too); neither = no
-- Enchanter known.
function Who.Can(args)
  if type(args.skill) == "number" and args.skill >= args.required then
    return { show = true, disenchant = true, by = "you" }
  end
  if args.bound then return { show = false } end
  local best
  for _, e in ipairs(args.enchanters or {}) do
    if e.skill >= args.required and (not best or e.skill < best.skill) then best = e end
  end
  if best then return { show = true, disenchant = true, by = best.name } end
  -- An Enchanter is known (the player's own character, or another one), only its skill is too low.
  if type(args.skill) == "number" or (args.enchanters and #args.enchanters > 0) then
    return { show = true, disenchant = true, need = args.required }
  end
  return { show = true, disenchant = true }
end
