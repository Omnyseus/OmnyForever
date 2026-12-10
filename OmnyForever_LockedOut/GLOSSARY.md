# LockedOut

A **Module** of Omny Forever that counts how many new instances a character has entered against the game's hourly **Limit**, so the player knows before the game refuses them.

## Language

**Limit**:
The game's rule that a character may enter only 5 new instances within 60 minutes. Dungeons and raids count, battlegrounds do not.
_Avoid_: Lockout (that is a raid's weekly save), cap, instance lock

**Entry**:
One new instance a character entered, counted against the **Limit** while the character is inside and for 60 minutes after it last left (checked in game 2026-12-10: the hour does not run from entering). Walking out and back into the same instance is the same Entry; entering after a reset is a new one. The player can correct the count in the **Module Tab**: remove an Entry the game did not count, or add one the Module missed.
_Avoid_: Lockout, instance, run, visit, ID

**Free Slot**:
One of the 5 places of the **Limit** that no **Entry** holds: never used, or free again because its Entry was left more than 60 minutes ago.
_Avoid_: Charge, remaining instance, token
