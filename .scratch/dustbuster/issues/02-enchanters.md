# 02: Enchanters of the account

**What to build:** The Module remembers each character's enchanting skill (per account) at login and when skills change. An item the player's character cannot disenchant gets its Verdict when an Enchanter's skill suffices (only unbound items), and the tooltip names that Enchanter ("Omnyseus Smith can disenchant"); without one, "no enchanter known". The Module Tab lists the Enchanters.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Pure, test-first Enchanter store (name with surname, skill, when seen; best Enchanter for a Required Skill).
- [ ] Visibility and tooltip use it.
- [ ] Module Tab: Enchanters list.

**In-game checklist**
1. Log in the Enchanter, then another character: the tab lists the Enchanter with its skill.
2. On the other character a BoE green says "<Enchanter> can disenchant"; an item above the Enchanter's skill says "no enchanter has skill N".
3. Skill up on the Enchanter: the tab shows the new skill without reload.
