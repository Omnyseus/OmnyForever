-- DustBuster: who can disenchant an item, and so whether it gets a Verdict.
-- The player's character when its skill is enough (then every Disenchantable
-- Item, bound or not); otherwise only an item that is not bound, which the
-- player can send to an Enchanter.
local _, ns = ...

local Who = {}
ns.Who = Who

-- args = { skill (the character's enchanting skill, nil = none), required
-- (the item's Required Skill), bound }. Returns { show, disenchant, by }:
-- show = whether the item gets a Verdict; disenchant = whether disenchanting
-- is one of its options; by = "you" or nil (no Enchanter known).
function Who.Can(args)
  if type(args.skill) == "number" and args.skill >= args.required then
    return { show = true, disenchant = true, by = "you" }
  end
  if args.bound then return { show = false } end
  return { show = true, disenchant = true }
end
