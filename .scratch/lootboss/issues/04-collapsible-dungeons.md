# 04: Collapsible dungeons in the Bosses view

**What to build:** The Bosses view lists every dungeon with all its Bosses, so with a few dungeons the player scrolls a long way (user screenshot 2026-12-07: BRD 10 + Stratholme 12 + …). Each dungeon header becomes a toggle (▸ collapsed / ▾ expanded); a collapsed dungeon shows only its header with "N / M Reals today". Chosen by the user over a two-column layout and tiles.

Rules (orchestrator's defaults, the user delegates details):
- Inside a dungeon, that dungeon is expanded automatically when the Hub opens or the instance changes; the other dungeons keep their state.
- Outside a dungeon the player's own expand/collapse state applies; a dungeon seen for the first time starts collapsed, unless it is the only one.
- The state is saved in `LootBossDB` (per account, like the Boss Book), survives `/reload`.
- Clicking a header toggles it; the whole header row is the click target. "scroll for more" only when the expanded content is longer than the view.
- Minimap tooltip unchanged.

**Blocked by:** None

**Status:** resolved

- [x] Pure, test-first: which dungeons are expanded (current instance, saved state, first-seen default), and the visible rows from that.
- [x] Bosses view: ▸/▾ headers, click toggles, scroll range follows the visible rows.
- [x] Smoke test: collapse/expand, auto-expand on entering a dungeon, state after reload.
- [x] Module SPEC/GLOSSARY if a term is needed; patch version; tests green; `install.ps1`; in-game check noted.

## Comments

Resolved 2026-12-07, v0.2.5.

- **Files:** new `OmnyForever_LootBoss/Core/Fold.lua` (pure: which dungeons are expanded, the visible lines) with `tests/fold_spec.lua` (8 tests, test-first); `UI/BossList.lua` (▸/▾ arrow, the whole header line a Button that toggles, lines from the Fold, scroll range and "scroll for more" from the visible lines); `UI/Tab.lua` (the tab opening tells the Fold); `Main.lua` (Fold in `LootBossDB.expanded`, `PLAYER_ENTERING_WORLD` / `ZONE_CHANGED_NEW_AREA` tell it the dungeon, `App.BossLines`, `App.TabShown`, `App.ToggleDungeon`, version 0.2.5); TOC (0.2.5, `Core\Fold.lua`); `tests/smoke.lua` (header arrows in every list check, plus collapse/expand, auto-expand on the tab opening, zone change and loading screen, the state across a reload, Bosses | Log switch, tooltip unchanged); docs: module SPEC (Fold, `LootBossDB.expanded`), GLOSSARY (**Fold**), README.
- **Decisions:**
  - The auto-expansion of the dungeon the player is in is transient, never written to `LootBossDB.expanded`; outside the dungeon the player's own choice applies again. A click collapses it inside too, until the tab opens again or the player enters a dungeon.
  - "The Hub opens" = the LootBoss tab's page shows (the Hub opening on it, or its tab clicked); a Bosses | Log switch does not re-expand. A zone change inside the same instance does not re-expand; a /reload inside a dungeon does (it counts as entering it).
  - First seen = the first time the boss list shows a dungeon; that choice is recorded (collapsed, or expanded when it is the only one). So the seeded Blackrock Depths on a fresh install stays expanded until clicked; existing installs (several dungeons, nothing recorded) start with all collapsed except the current one.
  - The arrow is a texture (`Interface\ChatFrame\ChatFrameExpandArrow`, turned by `SetTexCoord` for ▾), since the game font has no ▸/▾ glyphs. No tooltip on the header (dropped in review: not asked for).
- **Tests:** LootBoss `tests/run.lua` 61 passed, `tests/smoke.lua` passed, TOC check passed. `test.ps1` is red only for `OmnyForever_BetaCarrot/tests/smoke.lua` (the parallel ticket-06 chat's file mid-edit, syntax error), not touched here.
- **In-game check (open):** open the Hub outside a dungeon: every dungeon collapsed to "▸ <dungeon> … N / M Reals today", the arrow visible (not a green/empty square); a click anywhere on a header expands it (▾), again collapses; `/reload` keeps it; enter a dungeon: it is expanded, the others not; collapse it inside, switch Bosses | Log: stays collapsed; leave: back to your choice. "scroll for more" only when the expanded lines don't fit.
