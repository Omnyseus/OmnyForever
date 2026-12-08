# 04: Module Tab – History, close delay, Preview, Clear History

**What to build:** The NeedyGreedy Module Tab (same page size and flat look as the other Module Tabs, gold accent). Top row: "Close the Board [ N ] s after the last Winner" (0–60, default 10, saved per account, takes effect at once on the Board), **Preview** (opens the Board with made-up sample Drops: one running with mixed Picks and Waiting, one with a Winner, one All Passed; a real Drop replaces them), **Clear History** (confirm popup "Clear the whole History?" – "Clear" / "Cancel"). Below: the **History**, newest first, grouped by boss kill (fallback: zone + time) with a header "Boss · Zone · date time · character", compact cards like the Board's without time left, mouse-wheel scroll, and the empty text "No Drops yet. The Board opens by itself when your group rolls on loot."

**Blocked by:** 02, 03

**Status:** resolved

- [x] Pure, test-first grouping by boss kill (fallback zone + time) and the header text.
- [x] Close delay setting changes when the Board closes and survives a reload.
- [x] Preview shows the sample Board solo; a real Drop replaces the samples.
- [x] Clear History asks first, then empties the History and the list.
- [x] Smoke test drives the tab through the Core's Hub: setting, Preview, Clear History (confirm and cancel), the grouped list, scrolling, the empty state.

## Comments

**2026-12-05, implementation (commit listed in the final hand-back):**

- Built: `Core/History.lua` `History.Kills` (grouping by boss kill), `History.Header`, `History.AsDrop` (a stored Drop read back for its card; 8 tests in `tests/history_kills_spec.lua`); `Core/BoardTiming.lua` `Timing:Preview` and `BoardTiming.CloseDelay` (7 more tests); `UI/Card.lua` (the Board's card, moved out of `UI/Board.lua` and shared with the tab in a compact look); `UI/Board.lua` `Board.Preview()` with three sample Drops; `UI/Tab.lua` (close delay stepper, Preview, Clear History with a confirm popup, the History list with headers, compact cards, wheel scroll, empty text); `Main.lua` `App.CloseDelay()` reads `NeedyGreedyDB.closeDelay`, `App.SetCloseDelay`, `App.ClearHistory`, and the open tab follows new stored Drops; `Adapter/Game.lua` `Game.DateText`. Smoke test drives the tab through the Core's Hub. Core and other Modules untouched.
- Decisions (recorded in the Module SPEC, Module Tab section): −/+ stepper with Shift = 5 and the wheel; Preview samples hold the Board until the X and never mix with real Drops (also a Drop the player may not roll on replaces them, and Preview while one runs shows the real one); kill = `encounterID` + `encounterStart` + character, else same boss/zone/character at most `History.KILL_WINDOW` = 600 s apart; header date = the kill's first Drop; the list scrolls by header/card.
- Code review over the whole feature (`aff0697..`): no hard standards breaches; fixed: the running sample's time left stuck at "0 s" (now starts again), `History.Card` renamed `History.AsDrop`, the kill naming shared (`killKey` builds on `killOf`), `Card.STAR` made local, the samples' string-or-table ending. Left open: "own Drop" (code comments, BoardTiming) and "card"/"boss kill" are not glossary terms, candidates for `/domain-modeling`; the `ff%02x…` colour helper still lives in three Modules.
- **To look at in game**:
  1. `/ng`: the tab shows "Close the Board [−] 10 [+] s after the last Winner", Preview, Clear History; the History of tickets 02/03 grouped by kill with headers "Boss · Zone · date time · Name-Realm", newest first, compact cards; the wheel scrolls it; the layout fits the 598×333 page (header not cut, cards not over the bottom edge).
  2. −/+ and Shift-click and the wheel on the number; `/reload`: the value stays; the next roll closes the Board after that many seconds.
  3. Preview solo: the Board with three samples (running with Waiting and a counting time left, a Winner, All Passed), stays until X; drag it, then a real roll replaces the samples.
  4. Clear History: asks; Cancel keeps it; Clear empties the list and shows the empty text; the Drops the loot history still reports do not come back.
  5. A boss kill without `startTime` (see 03's check 1) still groups its Drops into one header.
