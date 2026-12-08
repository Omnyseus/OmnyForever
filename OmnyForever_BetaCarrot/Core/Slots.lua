-- BetaCarrot: Equipment Slots (pure data, no WoW API).
-- Slot keys are the WoW inventory slot IDs.
local _, ns = ...

local Slots = {}
ns.Slots = Slots

Slots.HEAD, Slots.HANDS, Slots.FEET = 1, 10, 8
Slots.MAIN_HAND, Slots.OFF_HAND = 16, 17
Slots.TRINKET_1, Slots.TRINKET_2 = 13, 14

-- Managed Equipment Slots in planning order (Main Hand before Off Hand, so a
-- two-handed weapon is placed before the Off Hand is looked at).
Slots.ORDER = { 1, 10, 8, 16, 17, 13, 14 }

Slots.LABEL = {
  [1] = "Head", [10] = "Hands", [8] = "Feet",
  [16] = "Main Hand", [17] = "Off Hand",
  [13] = "Trinket 1", [14] = "Trinket 2",
}

-- Equipment Slots that can trade items with each other.
Slots.PARTNER = { [13] = 14, [14] = 13, [16] = 17, [17] = 16 }
Slots.PAIRS = { { 13, 14 }, { 16, 17 } }

-- Item equip locations that fit into each Equipment Slot.
Slots.EQUIP_LOCS = {
  [1] = { INVTYPE_HEAD = true },
  [10] = { INVTYPE_HAND = true },
  [8] = { INVTYPE_FEET = true },
  [16] = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true },
  [17] = { INVTYPE_WEAPON = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true },
  [13] = { INVTYPE_TRINKET = true },
  [14] = { INVTYPE_TRINKET = true },
}
