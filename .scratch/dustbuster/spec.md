# DustBuster – disenchant, vendor or auction house?

Status: ready-for-agent

Terms: [DustBuster GLOSSARY](../../OmnyForever_DustBuster/GLOSSARY.md) and the Omny Forever GLOSSARY (Module, Core, Hub, Module Tab, Overview, Minimap Button). Grilled 2026-12-10 (all ten recommendations accepted).

## Problem Statement

I loot many green, blue and epic items. For each one I do not know whether disenchanting it earns more than selling it to a vendor, or whether it is worth more on the auction house as it is. Working it out by hand takes the disenchanting table, the chances, the amounts and the current auction house prices of the Materials. I also do not know whether disenchanting really paid off, and whether WoW Forever's chances are the ones the tables say.

## Solution

A new Omny Forever Module, **DustBuster** (violet `#A335EE`, `/dust`). For every **Disenchantable Item** it works out the **Verdict**: Disenchant, Vendor or Auction (Unknown when a price that matters is missing). It shows the Verdict as a **Badge** on the item's icon in the bags and as lines in the item's tooltip. It logs every **Disenchant** with the Materials it gave. From those it sums the **Gain** for the Session, today and in total, and measures **Own Rates** per **Bucket**. Once a Bucket has enough Disenchants, its Own Rates replace the **Default Table**.

## User Stories

1. As a player, I want every green, blue and epic armor and weapon in my bags marked Disenchant, Vendor or Auction, so I can see at a glance what to do with it.
2. As a player, I want the item's tooltip to show the Disenchant Value, the vendor price, the Auction Value (if any), the difference and what the numbers are based on.
3. As a player, I want the Materials priced from Auctionator's last scan, minus the 5 % auction house cut.
4. As a player, I want an item that is not bound to be marked Auction when selling it as it is earns more than both other options.
5. As a player who cannot disenchant an item (no enchanting, or my skill is too low), I want only unbound items marked, because I can send those to my Enchanter.
6. As a player, I want the Module to remember the enchanting skill of each of my characters, so it knows who can disenchant what and names that character in the tooltip.
7. As a player without Auctionator, or with a Material unpriced, I want a "?" instead of a guess.
8. As a player, I want to see when the prices are old.
9. As a player, I want each Disenchant logged with the Materials it gave.
10. As a player, I want to see what disenchanting gained me over the vendor this Session, today and in total.
11. As a player, I want my own measured chances to replace the Default Table for a Bucket once I have disenchanted enough items of it, with the Sample Size a setting.
12. As a player, I want to be told when a Disenchant gave a Material the Default Table does not list for its Bucket, so we find mistakes in the table.
13. As a player, I want `/dust` to open the Hub on the DustBuster tab, and a line in the Minimap Button tooltip with today's Gain.

## Implementation Decisions

- **New Module** `OmnyForever_DustBuster` (ADR 0001). It depends on the Core, with Auctionator as an optional dependency. SavedVariables are `DustBusterDB`, per account. Accent violet `#A335EE`. Registers key and name "DustBuster", the accent, a Module Tab builder and a Minimap Button tooltip section. `/dust` was checked 2026-12-10 against every installed AddOn and is free; `/dust debug` prints what the client gives, `/dust <item link>` one item's info and Verdict (for the checks in game).
- **Disenchantable Item**: item class armor (4) or weapon (2), quality 2–4. Everything else gets no Verdict.
- **Default Table** (pure data). It is the Classic disenchanting table by **item level**, the same as Auctionator's `Source_Classic/Enchant/DisenchantingProbabilities.lua`. It is not shifted:
  - The 2026-12-09/10 readings on Wowhead Forever match it exactly: green 36–55 and blue 42–53, by the user; green 56–65 (Illusion Dust, armor ~74 %), blue 61 (Large Brilliant 100 %) and epic 56–83 (Nexus Crystal) on 2026-12-10.
  - The "one step higher than Classic" seen earlier came from comparing by required level instead of item level.
  - Weapons use the shares the user measured (about 70 % essence / 20 % dust / 5 % shard; Classic says 75/20/5, kept as it is).
  - **verified**: green 36–65, blue 41–65, epic 56–90. Everything else is unverified.
  - Epic 61–90 gives 1–2 Nexus Crystals, half each: the presence is verified, the amounts are not.
- **Required Skill** by item level (Classic, unverified on Forever): ≤20 → 1, 21–25 → 25, 26–30 → 50, 31–35 → 75, 36–40 → 100, 41–45 → 125, 46–50 → 150, 51–55 → 175, 56–60 → 200, above → 225.
- **Prices**:
  - Each price comes from `Auctionator.API.v1.GetAuctionPriceByItemID` and its age from `GetAuctionAgeByItemID` (days; nil when older than 21 days). Each call is guarded, as in GoldDigger's adapter, with its own adapter and no shared code.
  - The vendor price is the 11th result of `GetItemInfo`, the bind type the 14th (2 = when equipped).
- **Disenchant Value** = 0.95 × Σ (chance × average amount × price).
  - A Material with a chance below 10 % and no price counts as 0, and the tooltip names it.
  - A Material with a chance of 10 % or more and no price makes the Verdict **Unknown**.
- **Auction Value** = 0.95 × the item's own price. It exists only for an item that is not bound and has a price.
- **Verdict**: the highest of Disenchant Value (only if someone can disenchant it, see below), vendor price and Auction Value. A tie goes to Vendor, then Auction.
- **Who can disenchant (visibility)**:
  - The player's character's skill (`C_SkillInfo.GetSkillLineInfoByID(333).rank`) ≥ Required Skill → every Disenchantable Item gets a Verdict, bound or not.
  - Otherwise only items that are not bound get one. In the bags, "bound" means the slot's `isBound`. For an item link, it means bind type 1 (when picked up) or 4 (quest).
  - The tooltip names an **Enchanter** of the account whose remembered skill suffices, or says "no enchanter known".
  - A bound item no one can disenchant gets nothing.
  - Each character's skill is remembered per account when it logs in and when its skills change.
- **Badge**:
  - A small outlined text in the icon's bottom right corner (the stack count's place, which armor and weapons never use): "DE" violet, "V" gold, "AH" light blue, "?" grey. The top is taken by EllesmereUI's item level (it reached into the top right corner in game, 2026-12-10), the bottom left by the bind text and the protect lock.
  - Bags only, no bank. EllesmereUIBags through its public `EUI_Bags.RegisterItemOverlayIcon(name, fn)`; Blizzard's bags best effort (guarded hooks).
  - Refreshed when prices, skill or settings change.
- **Tooltip** (`TooltipDataProcessor.AddTooltipPostCall`, as UwUnravelator) on every item tooltip:
  - The Verdict line.
  - Disenchant Value, vendor price, Auction Value, the difference to the runner-up.
  - The data basis ("default table, verified" / "default table, unverified" / "own rates, n=47").
  - "prices up to N days old", grey and "old prices" when older than 7 days.
- **Disenchant detection**:
  - Disenchant is spell 13262. When the cast starts, the item in the bags that the client locked is the one being disenchanted.
  - After the cast succeeds, the next loot window (within a few seconds) holds the Materials.
  - All timings are measured with the game clock, not `C_Timer`.
  - Verified in game later, `/dust debug` shows each step.
- **Disenchant record**: when, character, item ID, link, item level, Bucket, vendor price, Materials `{ id, count, price }`, and the Gain = 0.95 × Σ count × price − vendor price.
- **Totals**:
  - **Session**: since the character's login, which a reload does not end.
  - **Today**: the local calendar day.
  - **Total**: everything kept.
  - The log is capped at the newest 5000 Disenchants.
- **Own Rates**:
  - For each Bucket, n Disenchants. A Material's chance is the share of Disenchants that gave it; its average amount is the mean when it came.
  - They are used when the setting "Use own rates" is on (default on) and n ≥ **Sample Size** (default 30, setting 5–500).
  - A Material outside the Default Table's Yield for its Bucket marks the Bucket "table may be wrong" (naming the Material) and is said in chat when that Disenchant happens.
- **Module Tab**: the Gain (Session / Today / Total, with counts), the newest Disenchants, the Enchanters, the settings, and the Buckets with Own Rates (n, used or not, "table may be wrong").
- **Minimap Button tooltip**: "Today +1g 20s (14 disenchants)".
- **Not in v1**:
  - No automatic disenchanting or selling, no "disenchant next" button.
  - No bank Badges.
  - No stat analysis or BetaCarrot link.
  - No per-item "never disenchant" (EllesmereUI's Protect exists).
  - No hard-coded fallback prices.

## Testing Decisions

- Pure, test-first:
  - Default Table lookup (Bucket of an item, Yield, verified flag, Required Skill).
  - Disenchant Value, Auction Value and Verdict, with the user's thresholds of 2026-12-10 as test cases.
  - The visibility rule.
  - Enchanter store.
  - Disenchant log with Gain and totals (Session, Today, Total, cap).
  - Own Rates and "table may be wrong".
  - Tooltip and Badge texts.
- Smoke test: Core and DustBuster against a stubbed WoW API, with a fake Auctionator (real signatures) and without it. A fake EllesmereUIBags API, a disenchant cast with its loot, `/dust` and `/dust debug`.

## Out of Scope

See "Not in v1" above.

## Further Notes

- The threshold test cases are the vendor prices below which disenchanting wins, with AH prices from 2026-12-10, for ilvl 36–40 / 41–45 / 46–50:

  | | 36–40 | 41–45 | 46–50 |
  |---|---|---|---|
  | Green armor | 33 s | 50 s | 1 g 09 s |
  | Green weapon | 54 s | 98 s | 2 g 83 s |
  | Blue | 39 s | 73 s | 1 g 72 s |

  Blue 51–55 is 1 g 38 s. Sorcerer Mantle (9881, ilvl 41, vendor 34 s 64 c) → Disenchant. The Material prices behind them are not recorded, so the tests pick Material prices that reproduce these thresholds.
