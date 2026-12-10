# 04: Disenchants and Gain

**What to build:** Each Disenchant is logged (item, Bucket, vendor price, Materials with their prices at that moment, Gain). The Module Tab shows the Gain for the Session, today and in total with counts, and the newest Disenchants. The Minimap Button tooltip says "Today +1g 20s (14 disenchants)".

**Blocked by:** 01

**Status:** resolved

- [x] Pure, test-first: Disenchant log (record, Gain, totals Session/Today/Total, cap 5000), Session start per character.
- [x] Detection: cast start of spell 13262 → locked bag item; success → next loot window within 5 s → Materials. Game clock, no `C_Timer`. `/dust debug` shows each step.
- [x] Module Tab: Gain cards, newest Disenchants.
- [x] Minimap Button tooltip section.

**In-game checklist**
1. Disenchant a green: chat-free; the tab lists it with the Materials and the Gain; `/dust debug` shows the steps (cast item, success, loot).
2. With auto loot on and off.
3. `/reload`: Session total stays; relog: Session starts at 0, Today stays.
4. The Minimap Button tooltip shows today's Gain.
5. A cancelled cast (move) logs nothing.

## Comments

### 2026-12-10: built (DustBuster 0.4.0), not yet checked in game

**What was built**

- `Core/Log.lua` (pure, test-first): `Disenchant` (item ID, link, item level, Bucket, vendor price, Materials `{ id, count, price }`, Gain = floor(0.95 × Σ count × price) − vendor price; a Material without a price counts as 0 and marks the Disenchant `unpriced`), `Add` (cap 5000, oldest dropped), `Totals` (Session = the character's since its Session start, Today = the local day "YYYY-MM-DD", Total), `StartSession` (a login starts it, a reload keeps it), `Newest`.
- `Core/Watch.lua` (pure, test-first): cast start (with the locked item) → success → loot window within 5 s by the game clock (`GetTime`). Loot that opens before the client says the cast succeeded is kept and counted at the success. Failed/interrupted casts, loot without a cast, too-late loot and a cast without an item log nothing; each says why.
- `Adapter/Game.lua`: `LockedItem` (first locked Disenchantable Item in bags 0–4, else the first locked item), `LootMaterials` (`GetNumLootItems`, `GetLootSlotLink`, `GetLootSlotInfo`), `Clock`, `Today`.
- `Main.lua`: `UNIT_SPELLCAST_START/SUCCEEDED/FAILED/INTERRUPTED` for spell 13262 (player only, secret values ignored), `LOOT_READY` and `LOOT_OPENED` (the second does not log twice), `PLAYER_ENTERING_WORLD` starts the Session. The item's info is read when the Disenchant is logged. `/dust debug`: the watch's state, the last cast (item, outcome or why it was dropped), the last loot window, the Gain totals.
- Module Tab: Gain cards Session / Today / Total (green/red), the 12 newest Disenchants (item, Materials, Gain; "no price for some: counted as 0"). Minimap Button tooltip section: "Today +1g 20s (14 disenchants)".

**Decisions**

- `DustBusterDB.disenchants` (list, oldest first) and `DustBusterDB.sessions` (`[character] = time of login`).
- An empty loot window keeps the wait open (auto loot may open twice); a corpse looted within 5 s of a Disenchant would be counted as its Materials (unlikely, watch for it).
- Code review fixed: loot before the success was lost; secret unit/spell compared before the check; an item not loaded at cast start was lost; a missing calendar day counted everything as today; Session start moved into the pure Log with tests; `/dust debug` says why a cast was dropped; unpriced Materials shown; Materials no longer aliased with the debug copy; usage line back in the tab.

**To look at in game** (`/dust debug` after each): the order of the events (does the loot window come before or after the success?), with auto loot on and off; that `isLocked` names the disenchanted item; that `GetLootSlotInfo`'s third result is the count.
