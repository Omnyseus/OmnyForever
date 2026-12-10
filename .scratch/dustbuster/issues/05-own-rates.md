# 05: Own Rates

**What to build:** Own Rates per Bucket from the logged Disenchants. With "Use own rates" on (default) and n ≥ Sample Size (default 30), a Bucket's Verdict uses them and the tooltip says "own rates, n=47". A Material outside the Default Table's Yield marks the Bucket "table may be wrong". The Module Tab holds both settings and a table of the Buckets with Own Rates.

**Blocked by:** 04

**Status:** resolved

- [x] Pure, test-first: Own Rates of a Bucket, the choice of Yield, "table may be wrong".
- [x] Settings in the tab (switch, Sample Size −/+ 5–500), stored in `DustBusterDB`.
- [x] Tab table of Buckets: band, quality, armor/weapon, n, used, each Material's share, warning.

**In-game checklist**
1. Set the Sample Size to 5, disenchant 5 items of one Bucket: the tooltip of a sixth says "own rates, n=5".
2. Switch "Use own rates" off: back to "default table".
3. The Bucket table shows the shares; a surprising Material shows "table may be wrong".

## Comments

### 2026-12-10: built (DustBuster 0.5.0), not yet checked in game

**What was built**

- `Core/Rates.lua` (pure, test-first): `Index` (per Bucket: n, each Material's share of the Disenchants and its mean / min / max amount when it came; a Material in two loot slots of one Disenchant counts once with the amounts added), `Pick` (Own Rates from n ≥ Sample Size with "Use own rates" on, else the Default Table), `Surprising` (Materials of one Disenchant the Default Table does not list for its Bucket), `Settings` / `SampleSize` (saved settings made valid: on, 30, 5–500 whole numbers, NaN → 30), `Buckets` (for the tab). `Core/Verdict.lua` uses a Material's mean amount when it has one. `Core/Table.lua`: `KeyParts`, `BucketName` ("Green armor 41-45").
- `Main.lua`: `DustBusterDB.settings`, the Own Rates worked out once and again after each Disenchant; a settings change refreshes the tab and repaints the Badges; a surprising Material is said in chat at once ("Dream Dust from Green armor 41-45 is not in the Default Table: the table may be wrong"); `/dust debug` prints the settings and the number of Buckets.
- Module Tab: "Own Rates" in the right column (switch "Use own rates", Sample Size − / + in steps of 5, 25 with Shift); the list below the Gain cards switches between "Newest Disenchants" and "Own Rates" (Bucket, each Material's share and mean amount, "table may be wrong (Dream Dust)", "n=47, used").
- Smoke: Sample Size down to 5 through the tab's button, 5 Disenchants switch the tooltip to "own rates, n=5" with the value by the measured mean, the switch off goes back, Dream Dust from green armor is said in chat and shown in the Own Rates view.

**Decisions**

- A Material of the Default Table that never came in the player's Disenchants is not in the Own Rates (it counts as what was measured: nothing); with a small Sample Size the rare shard may thus be missing. The Sample Size is the guard.
- Code review fixed: a Material in two loot slots counted twice; saved settings out of range; the surprising Material named and said in chat (user story 12); "+N more Buckets"; the Bucket key parsed in one place.
