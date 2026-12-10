# 05: Own Rates

**What to build:** Own Rates per Bucket from the logged Disenchants. With "Use own rates" on (default) and n ≥ Sample Size (default 30), a Bucket's Verdict uses them and the tooltip says "own rates, n=47". A Material outside the Default Table's Yield marks the Bucket "table may be wrong". The Module Tab holds both settings and a table of the Buckets with Own Rates.

**Blocked by:** 04

**Status:** ready-for-agent

- [ ] Pure, test-first: Own Rates of a Bucket, the choice of Yield, "table may be wrong".
- [ ] Settings in the tab (switch, Sample Size −/+ 5–500), stored in `DustBusterDB`.
- [ ] Tab table of Buckets: band, quality, armor/weapon, n, used, each Material's share, warning.

**In-game checklist**
1. Set the Sample Size to 5, disenchant 5 items of one Bucket: the tooltip of a sixth says "own rates, n=5".
2. Switch "Use own rates" off: back to "default table".
3. The Bucket table shows the shares; a surprising Material shows "table may be wrong".
