# 08: LootBoss, NeedyGreedy and Arcade use the whole 838×489 page

**What to build:** After ticket 02 these three Module Tabs keep their 598×333 layout centred on the bigger page (`OmnyForever.PageArea`). In game (user screenshots, 2026-12-06) that looks lost: a wide empty frame around a small block. Make each one use the whole page (`OmnyForever.PAGE_W/PAGE_H`), as BetaCarrot and UwUnravelator already do: lists get taller (more rows) and wider (columns spread), headers and switches move to the page edges, the mouse wheel scrolls over the whole list area. No behaviour change.

Seen in game (fix it on the way):
- LootBoss Bosses view: the column header "Today · Omny Boss…" overlaps the "scroll for more" hint (top right of the list).
- NeedyGreedy History: the Board cards and the History rows should use the full width; the empty band above the "Close the Board" row goes away.
- Arcade: the two columns (Class Duel / Group left, Stats / Settings right) spread over the page; the Group list gets taller.

**Blocked by:** 02 (done). Independent of 03–07 (different files).

**Status:** resolved

- [x] LootBoss, NeedyGreedy, Arcade fill the page; nothing overlaps or is cut off; the mouse wheel works over the whole list.
- [x] Smoke tests check the new layout (page-sized, rows fit, header vs. hint do not overlap where checkable).
- [x] Module SPECs updated (page size, row counts); `OmnyForever.PageArea` stays if anything still uses it, otherwise note it.
- [x] Patch versions bumped, tests green, `install.ps1` run, in-game check noted.

## Comments

### 2026-12-06 – built (Claude)

**Files**
- LootBoss (0.2.4, also `App.VERSION`): `UI/Tab.lua` (reads `OmnyForever.PAGE_W/PAGE_H`, no `PageArea`; the Log view's note box and Export grow with it), `UI/BossList.lua` (the Real column at the list's middle, Today 80 px after it; the Today head stops at the list's edge; "scroll for more" moved below the list, at its right end), `tests/smoke.lua`.
- NeedyGreedy (0.1.2): `UI/Tab.lua` (fills the page; the Clear History popup is a child of the page itself now), `UI/StatsView.lua` (the You card's and the table's columns are laid out for 566 and spread over the width the view gets), `tests/smoke.lua`.
- Arcade (0.1.2): `UI/Tab.lua` (two columns of 387 px; Group 14 rows, Stats list 15 rows, settings below it; positions derived from a few constants), `tests/smoke.lua`.
- Core (0.3.1, orchestrator's addendum): `UI/Hub.lua` (the Hub's background is opaque; comments: `PageArea` unused), `tests/smoke.lua` (texture stubs record their parent, layer and colour).
- Docs: the three Module SPECs (page size, row counts, columns), `docs/SPEC.md` (`PageArea` unused but kept; the opaque Hub background), `docs/PLAN.md` (ticket 08 under "Hub 840×560").

**Numbers (page 838×489, 16 px from the edges)**
- LootBoss: boss list 806×407, 20 lines (was 13); the Export 806×373.
- NeedyGreedy: History list and cards 806 wide, 407 high; Stats table 806×341, 21 rows (was 11).
- Arcade: Group 14 rows (was 8), the mouse wheel over all 14; Stats list 15 rows (was 7).

**Decisions**
- `OmnyForever.PageArea` stays in the Core (no Module uses it any more); noted in `docs/SPEC.md` and `UI/Hub.lua`. Removing it would have been an API change for nothing.
- Opaque background only for the Hub (`bg` at alpha 1 there); the shared `bg` colour keeps its 0.97, so the Board, Duel window and Alert look as before.
- LootBoss's hint "scroll for more" stays a "this list scrolls" hint (shown while the list is longer than the view, also once scrolled to the end), as before and as in NeedyGreedy; it only moved.
- NeedyGreedy's cards keep their inner columns (Pick, names, Rolls on the left; the Winner on the right): they are 806 wide, their content does not stretch.
- Test harness, LootBoss smoke: a simulated `/reload` now hides the old instance's widgets. The bigger list let the old instance's late timers draw extra lines into the old (still "shown") Hub; in the client the old UI is gone.
- The scroll checks needed longer lists: LootBoss gets 8 Lower Blackrock Spire bosses (22 lines), NeedyGreedy's Stats 28 players.

**Tests:** all green (`test.ps1`), run on a clean copy of HEAD plus these files: a parallel chat's unfinished BetaCarrot changes in the working tree break BetaCarrot's smoke test there; they are not part of this commit. `install.ps1` was run from that clean copy (BetaCarrot installed as committed, 1.4.1).

**In-game check (`/reload` is enough for the code: no TOC file list changed; the client may show the new TOC version numbers only after a restart)**
1. `/omny`: the Hub's background is opaque on every tab; names and nameplates of the world behind it no longer show through.
2. **LootBoss**: the top row at the page's top edge, the boss list across the full width down to the bottom, 20 lines; "Today · <character>" free; with a longer list, "scroll for more" below the list at the right; the mouse wheel scrolls anywhere over the list. Switch to Log (Collect data on): note box and Export across the width, nothing cut off.
3. **NeedyGreedy**: no empty band above "Close the Board"; History cards full width; the Stats table with its columns spread to the right edge; Clear History dims the whole page.
4. **Arcade**: Class Duel / Group on the left half, Stats / Settings on the right half; the Group list up to 14 rows; the last setting ("Auto-emotes") well above the bottom; a waiting Challenge with Cancel at the bottom left.

