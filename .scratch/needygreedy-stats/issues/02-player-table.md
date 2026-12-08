# 02: Player table

**What to build:** Under the You card, a table of every player in the History: Player (class colour), Drops, Wins, Need %, Need Win %, Ø Roll. Sorted by Wins (descending) by default; a click on a column header sorts by it, a second click reverses. Percentages of players with fewer than 5 Drops in grey; Ø Roll "–" for a player who never rolled. Mouse-wheel scroll.

**Blocked by:** 01

**Status:** resolved

- [x] Pure, test-first table rows and sorting (default, by column, reversed, stable for ties).
- [x] Table UI with header sorting, grey values under 5 Drops, "–" for no Rolls, scrolling.
- [x] Smoke test: order, header sorting and reversal, grey values, "–", scrolling, live update.

## Comments

**2026-12-05, implementation:** `Core/Stats.lua` `Stats.DEFAULT_SORT`, `Stats.Sort` (a sorted copy, ties by name, no value last either way), `Stats.SortBy` (what a header click does), `Stats.IsSmallSample` (4 more tests); `UI/StatsView.lua` the table (header buttons with the sort arrow, rows, grey percentages under 5 Drops, "–", mouse-wheel scroll). Smoke: default order, a row's texts and colours, "–" for a player who never rolled, header sorting and reversal, scrolling, live update, Clear History. Decisions in the Module SPEC (Stats, "Decided in ticket 02"); the sort is per session, not saved.
