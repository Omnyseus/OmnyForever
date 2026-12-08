# UwUnravelator – Implementation plan

> Done (Slices 1–4). Since 2026-12-05 UwUnravelator is the Omny Forever Module `OmnyForever_UwUnravelator`; further work is planned in the repo root's [`docs/PLAN.md`](../../docs/PLAN.md). Paths below (`../BetaCarrot`, `UwUnravelator.toc`, `install.ps1`) are as they were then: now `../OmnyForever_BetaCarrot`, `OmnyForever_UwUnravelator.toc` and the root `install.ps1` / `test.ps1`.

One slice per chat. Each slice ends with something testable and a commit. Read `GLOSSARY.md`, `docs/SPEC.md` and `docs/adr/` first; use the glossary terms in code. Use `../BetaCarrot` as the template for layout, test harness (`tests/run.lua`, `tests/smoke.lua`, LuaJIT), `.toc` and `install.ps1`.

## Slice 1 – Core Breakdown (pure Lua, test-first)
Skill: `/mattpocock-skills:tdd` (design the module interface with `mattpocock-skills:codebase-design` first if needed).
- Scaffold: `UwUnravelator.toc` (Interface 16001, Dependencies AtlasLootClassic, Auctionator), `tests/run.lua` harness.
- `Core/Breakdown.lua`: builds a **Breakdown** for an itemID from injected lookups (`recipeFor(itemID)`, `ahPrice(itemID)`, `ahAge(itemID)`, `vendorPrice(itemID)`). Covers: cheapest **Price Source**, **Intermediates** one level deep, **Yield**, **Unpriced Reagent** → lower bound, **Margin**, **Stale Price** (≥ 3 days), non-Crafted Item → nil.
- `Core/Money.lua`: copper → `1g 20s 05c`.
- `Core/VendorPrices.lua`: built-in fallback table of common vendor Reagents.
Done when: `luajit tests/run.lua` is green.

## Slice 2 – Adapters + chat output (tracer bullet into the game)
Skill: `/mattpocock-skills:tdd` for the smoke test.
- `Adapter/AtlasLoot.lua` (`GetCraftSpellForCreatedItem`, `GetProfessionData` → recipe; **Yield** defaults to 1 when `[8]` is missing, Core expects it set), `Adapter/Auctionator.lua` (API v1, callerID `"UwUnravelator"`), item name/link lookup.
- `Main.lua`: `/uwu <itemlink>` prints the Breakdown to chat; `/uwu debug` prints the unverified API checks from the spec.
- `Core/BreakdownText.lua` (added in Slice 2): Breakdown → `{ left, right }` text rows (Summary and Reagent rows), shared by chat and the Item Tooltip; unit-tested.
- `tests/smoke.lua` with stubbed WoW/AtlasLoot/Auctionator; `install.ps1`.
Done when: in game `/uwu [Imperial Plate Bracers]` prints a correct Breakdown. Record the `/uwu debug` findings in `docs/SPEC.md`.

## Slice 3 – Item Tooltip
- `UI/Tooltip.lua`: **Summary** on every Crafted Item tooltip, full Breakdown while Shift is held (refresh on `MODIFIER_STATE_CHANGED` via `tooltip:RefreshData()`). Hooked with `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, …)` (debug findings: no `OnTooltipSetItem`). Smoke test drives the post-call and the Shift event; `install.ps1` copies `UI/`.
Done when: hovering a Crafted Item in bags and in AH results shows the Summary / Breakdown.

## Slice 4 – Breakdown Panel
- `UI/Panel.lua` (+ `UI/Style.lua`, flat BetaCarrot look): docked right of `AuctionHouseFrame`, follows the selected browse result, Reagent row click → Auctionator search, "Search all reagents" → `MultiSearchExact` (exact names, see spec). `/uwu` toggles it. Smoke test drives ADDON_LOADED, `SelectBrowseResult`, the clicks, the price refresh and `/uwu`.
Done when: selecting a Crafted Item in the AH shows its Breakdown and the buttons search.

## After each slice
`/mattpocock-skills:code-review` against the previous commit, then commit.
