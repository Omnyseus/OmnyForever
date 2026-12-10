# 02: Enchanters of the account

**What to build:** The Module remembers each character's enchanting skill (per account) at login and when skills change. An item the player's character cannot disenchant gets its Verdict when an Enchanter's skill suffices (only unbound items), and the tooltip names that Enchanter ("Omnyseus Smith can disenchant"); without one, "no enchanter known". The Module Tab lists the Enchanters.

**Blocked by:** 01

**Status:** resolved

- [x] Pure, test-first Enchanter store (name with surname, skill, when seen; best Enchanter for a Required Skill).
- [x] Visibility and tooltip use it.
- [x] Module Tab: Enchanters list.

**In-game checklist**
1. Log in the Enchanter, then another character: the tab lists the Enchanter with its skill.
2. On the other character a BoE green says "<Enchanter> can disenchant"; an item above the Enchanter's skill says "no enchanter has skill N".
3. Skill up on the Enchanter: the tab shows the new skill without reload.

## Comments

### 2026-12-10: built (DustBuster 0.2.0), not yet checked in game

**What was built**

- `Core/Enchanters.lua` (pure, test-first): `Note(db, name, skill, now)` (a character without enchanting is removed), `List` (highest skill first, then by name), `Others` (without the player's character). Stored in `DustBusterDB.enchanters` as `{ [name with surname] = { skill, seen } }`.
- `Core/Who.lua`: an unbound item the player's character cannot disenchant names the Enchanter with the **lowest** skill that suffices (the main Enchanter stays free for items only it can do); with an Enchanter known (the player's own character too) but none skilled enough: "no enchanter has skill N yet"; with none: "no enchanter known". Bound items still need the player's own skill.
- `Main.lua`: the skill is noted at login and on `SKILL_LINES_CHANGED`; `/dust debug` lists the Enchanters. `Adapter/Game.lua`: `EnchantingSkill` says whether the client answered: a skill the client could not read (functions missing, skill lines empty) forgets nobody.
- Module Tab: the Enchanters column (12 rows, "+N more" beyond), the status line with the character's skill.
- Smoke: the Enchanter logs in, then an alt (named in the tooltip, "no enchanter has skill 200 yet"), unreadable skills keep the Enchanter, learning enchanting counts at once, the tab lists them.

**Decisions**

- Tooltip wording: "<Enchanter> can disenchant it", "no enchanter has skill N yet" (the ticket's short forms, made sentences).
- An Unknown Verdict still names who would disenchant the item.
- Code review fixed: a failed skill read deleted a remembered Enchanter; the player's own too-low skill said "no enchanter known"; the "who" line was missing on Unknown; the Enchanter list cut off silently; the smoke test for a second character had not been written into the file; DEVELOPMENT.md.
