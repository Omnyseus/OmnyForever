# 08: Ledger with history

**What to build:** Design proposal B from `D:\T3Code\WoWForever\golddigger-design.html`. The Ledger column: the total as the big number, the three changes as tiles, a 30-day bar chart of the daily change, and the characters with a share bar, the logged-in character marked.

**Blocked by:** 07

**Status:** resolved

- [x] Pure, test-first (`mattpocock-skills:tdd`) in `Core/Ledger.lua`: the account's change per day for the last 30 days (today last): per day the sum over characters of (last value of that day minus the last value before that day), using `first` for a character's first day as `Change` does; a day on which no character has a value is `nil` (no bar), not 0. Must agree with `Change(today, 1)` for today.
- [x] Top: `TOTAL · 3 CHARACTERS` (dim, small), the total big (`GameFontHighlightHuge` or what fits 258 px).
- [x] Three tiles side by side (C.panel fill, 1px border): label `Today` / `7 days` / `30 days` small dim, value `+14g 82s` green or `-40g 11s` red (as today, `Format.Change`), `-` dim when unknown. No ▲▼ glyphs.
- [x] Bar chart, about 46 px high, 30 bars with 2px gaps: gain = muted accent, loss = muted red (height = amount, scaled to the largest absolute change of the 30 days), today in full accent, `nil` days empty. A thin baseline. Under it `30 days ago` left and `today` right (faint). Mouse over a bar: tooltip with the date and the change.
- [x] Characters: each row has a bar behind it (accent ~11% alpha with a 2px accent left edge) whose width is its gold / the richest character's gold; the logged-in character's name in accent. The "N more" row as today.
- [x] Recompute `MAX_CHARACTERS` from the new layout.
- [x] Smoke test updated (chart with gains, losses and empty days, tooltip, current character mark, share bars).
- [x] Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, TOC version 0.8.0.
- [ ] In-game check.

**Notes for the builder**: English UI text; flat Omny style; nothing pruned from the Ledger.

## Comments

### 2026-12-10: built (GoldDigger 0.8.0)

Nothing here is verified on Forever yet. Status is `resolved` for the build; the in-game box stays open.

**What was built**

- Pure, test-first (116 pure tests, 6 new): `Ledger:DailyChanges(today, days)` gives the last `days` days, the oldest first and today last, as `{ day, change }`: per character played that day its last value of the day against its last value before it (its first day against `first`, as `Change` does), summed; `change` is nil on a day no character was played, 0 on a day played without a change; today's equals `Change(today, 1)`. One walk through the days per character (it runs every second while the tab is open). `Ledger.Date(day)` turns a day number back into year, month, day for the tooltip.
- `Main.lua`: `App.Ledger(days)` also gives `current` (the logged-in character from `Game.Character()`, first name and surname, the name the Ledger records under) and `days` (`DailyChanges` over the last `days` days; nil when the client gives no date).
- `UI/Tab.lua`, the Ledger column (290 x 457 px, 16 px inside, 258 px for the content; y from its top): heading 16-28, `TOTAL · 3 CHARACTERS` 40-50 (dim, small; `1 CHARACTER`, `TOTAL` alone when none is recorded), the total in `GameFontHighlightHuge` (`GameFontHighlightLarge` without it) 54-76, three tiles 84-118 (84 x 34 px, 3 px apart, C.panel, 1 px border; label dim, the change below it: green, red, 0 dim, `-` dim), the chart 130-176 (30 bars, 2 px apart, 6 or 7 px wide so they fill 258 px exactly; baseline at 176), `30 days ago` / `today` faint 180-190, a rule at 202, `Characters` 210-220, character rows from 228 (18 px high, 20 apart). Per day a mouse frame over the whole column of the chart (also over an empty day): tooltip `2026-12-09` (`  (today)` for today) with the change or `No character played`. Character rows: a share bar (accent at 11 % alpha, 2 px accent edge, width = gold / the richest one's gold x 258, at least 2 px), the name (accent for the logged-in character), the gold right.
- `MAX_CHARACTERS` = floor((489 - 32 - 16 - 228 + 2) / 20) = 10 (was 15); the last row ends at 426 of 441.
- Smoke test (136 checks, was 129): the Ledger's texts top to bottom, the total's font and its fallback, the 30 bars' widths filling 258 px, no bar without change, today's loss in full red with its tooltip, today's gain in the accent and an older loss muted red, a day between without a bar (`No character played`), the chart over 11 days (gains and losses scaled, heights 5 / 16 / 46), the mark moving with the logged-in character, the share widths, 13 characters (nine rows and a dim `4 more` without a bar, then back to three), the client without a date (no bar, no tooltip). The fake tooltip records from the Ledger on (moved up).
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md` (the Ledger column, change per day). TOC version 0.8.0. No change to `GoldDiggerDB`.

**Decisions**

- Today's bar is the full accent for a gain, the full loss red for a loss (a loss in the accent would read as a gain); the older days muted accent (#3E4A2A) or muted red (#5A2F35) as in the mockup.
- A played day without a change (0) gets no bar, like an unplayed day; the tooltip tells them apart (`0c` vs. `No character played`).
- All bars grow upwards from the baseline (height = amount), as in the mockup; the colour says gain or loss.
- The bar heights are scaled to the largest absolute change of the 30 days; a change above 0 is at least 1 px.
- The "N more" row has no share bar and its label is dim (its sum is no character's share).
- The tile labels are `Today` / `7 days` / `30 days` as the ticket says (not upper case as in the mockup); `TOTAL · N CHARACTERS` is upper case.
- The logged-in character is marked by the accent name only (no glyph: the mockup's dot is missing in the WoW font).
- Not built, known: a tile's value is cut at 72 px (about `+1234g 56s 7c`); a 30-day change above about 1000g with silver and copper could be cut.

**In-game checklist**

1. Install, `/reload`, `/gd`: the right column shows `TOTAL · 1 CHARACTER` (or N), the total big, three tiles, the chart with `30 days ago` / `today` below it, the characters with share bars. Does the `·` show? Is the total font big (Huge) and does nothing overlap (total vs. tiles, chart vs. axis texts, the `Characters` heading vs. the first row)?
2. Buy or sell something: the Today tile changes colour (green / red), today's bar (far right) grows to full height in lime (gain) or red (loss).
3. Mouse over today's bar and over an empty day: tooltip with the date (`(today)` for today) and the change, or `No character played`.
4. Your logged-in character's name is lime; the richest character's bar is full width, the others shorter. Log another character: the mark moves.
5. Over the next days: older days' bars in muted lime / muted red, scaled to the largest day; days without a login have no bar.
6. With more than 10 characters: nine rows and a dim `N more` row; the last row stays inside the column.
