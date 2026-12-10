# 01: Module, Default Table and the Verdict in the tooltip

**What to build:** DustBuster exists as a Module (Overview, placeholder Module Tab, `/dust`). Every item tooltip of a Disenchantable Item shows the Verdict with Disenchant Value, vendor price, Auction Value, difference, data basis and price age, priced from Auctionator. Who can disenchant is the player's own character only (ticket 02 adds the account's Enchanters).

**Blocked by:** None

**Status:** resolved

- [x] Module `OmnyForever_DustBuster`: TOC (violet `#A335EE`, optional Auctionator, `DustBusterDB`), `tests/tocs.lua`, registered with the Core, `/dust` opens the Hub, `/dust debug`.
- [x] Pure, test-first: Default Table (Bucket of an item, Yield, verified, Required Skill), Disenchant Value, Auction Value, Verdict (thresholds of the spec as cases), visibility rule, tooltip lines.
- [x] Guarded adapters: item info (vendor price, bind type, class, quality, item level), own enchanting skill, Auctionator price and age.
- [x] Tooltip via `TooltipDataProcessor`; bag tooltips know `isBound`.
- [x] Smoke test with and without a fake Auctionator.

**In-game checklist**
1. `install.ps1`, client restart. DustBuster is in the Overview, `/dust` opens its tab, `/dust debug` prints skill, Auctionator present.
2. Hover a green armor ilvl 36–50 in the bags: Verdict line, values, "default table, verified", price age. Compare with Auctionator's prices by hand once.
3. A grey item, a quest item, a ring (armor!), a bag: only rings/necks/cloaks/armor/weapons of quality 2–4 get lines.
4. On a non-enchanter: a soulbound green shows nothing, a BoE green shows the Verdict.
5. Untick Auctionator: "?" / "no prices (Auctionator missing)", no error.

## Comments

### 2026-12-10: built (DustBuster 0.1.0), not yet checked in game

**What was built**

- Module `OmnyForever_DustBuster` (TOC, violet `#A335EE`, optional Auctionator, `DustBusterDB` per account with only `version = 1` so far), registered with the Core; placeholder Module Tab (what the Module does, the character's skill, whether Auctionator is there). `/dust`, `/dust debug`, `/dust <item link>`.
- Pure, test-first (50 tests): `Core/Table.lua` (Default Table, Bucket, Yield, verified, Required Skill, Material names), `Money.lua`, `Verdict.lua` (Disenchant Value, Auction Value, Verdict, margin), `Who.lua` (visibility), `Lines.lua` (tooltip lines), `Appraise.lua` (item info → Verdict and line context; also what the Badge of ticket 03 will use).
- `Adapter/Game.lua` (item info, bound state from the tooltip's item GUID or a "Soulbound" line, a bag slot's `isBound`, enchanting skill by `C_SkillInfo.GetSkillLineInfoByID(333)` with the old skill lines as fallback, character), `Adapter/Auctionator.lua` (price, age, DB update hook for ticket 03).
- `UI/Tooltip.lua`: `TooltipDataProcessor` post call. Bound: the owning bag button's slot `isBound` first, then the item GUID, then a "Soulbound" line, then the bind type.
- Smoke test: with a fake Auctionator (real signatures), without it, with an erroring one; bag button owners; secret values; `/dust` commands.

**Decisions**

- The Default Table is Classic's table by item level, not shifted (spec). Green 21–25 has 75 / 15 / 10 % (armor), below 16 dust / essence 80 / 20 % with no shard, as Auctionator's Classic data.
- An unbound item on a character who cannot disenchant it keeps Disenchant as an option with "no enchanter known" (grilling Q3); ticket 02 names the Enchanter.
- Price age: Auctionator says no age for a price it has → "old prices: over 21 days"; an age that cannot be read (error) is left out.
- Without Auctionator the tooltip says "no prices (Auctionator missing)" instead of naming every Material.
- Code review (Standards + Spec) fixed: `/dust <link>` lost the reason an item was not loaded; Green 21–25 shares; "over 21 days" on an unreadable age; the missing Auctionator line; bag tooltips now use the slot's `isBound` (and a `false` from it no longer falls through to the tooltip's lines); two more threshold cases. Kept: `/dust <item link>` (added to the spec, needed for the checks in game); lowercase "default table" / "own rates" in the tooltip (reads as a note, not a heading).
