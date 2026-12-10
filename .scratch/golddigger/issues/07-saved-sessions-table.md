# 07: Saved Sessions as a table

**What to build:** Design proposal C from `D:\T3Code\WoWForever\golddigger-design.html`. The saved Sessions list becomes a dense table with column headers, a Rate bar relative to the best Session, a mark on the best one, and the opened Session shows the split bar of ticket 06 and its items with quality colour and a source tag.

**Blocked by:** 06

**Status:** resolved

- [x] Header row (faint, small caps style text): `Zone`, `Date`, `Time`, `Haul`, `Rate / h`. Rows 24 px (was 36), one line: +/- mark, zone (accent when opened), date as `09.12. 21:14` (pure formatter, test-first; today's year left out is fine, an older year shown as `09.12.25`), running time, Haul, Rate with a bar behind it (accent at ~15% alpha, width = Rate / best Rate of all saved Sessions), the x delete button. Even rows slightly lighter (zebra), the opened row tinted with a 2px accent stripe on the left.
- [x] The best Session (highest Rate, ties: the newer) gets a gold `Best` tag (a small bordered box with text, NOT a ★ glyph: the WoW font lacks it).
- [x] The character is no column: the row's tooltip (mouse over) names character, start date/time, running time, Haul and Rate.
- [x] Sorting: clicking a header sorts by Date (default, newest first), Haul or Rate (highest first); a second click on the same header reverses. The active header is accent with `v` / `^` behind it (plain letters). Kept in `GoldDiggerDB.sort` (per account). Sorting is pure and test-first.
- [x] Heading line right side: `6 · total 168g 51s` (sum of the Hauls), `- scroll for more` when it scrolls.
- [x] Opened Session: the split bar with legend (from 06) instead of the three part rows; item rows: icon, name in its quality colour (from the link as today), `x3`, a source tag (`AH` ice blue border, `Vendor` grey border, `?` faint when not valued yet), value right.
- [x] Scrolling, opening, keeping the clicked row in place and delete with confirm keep working (the row pool `KINDS` stays).
- [x] Smoke test updated (headers, sort and reverse, persisted sort after `/reload`, best tag, tooltip, opened Session parts).
- [x] Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, TOC version 0.7.0.
- [ ] In-game check.

**Notes for the builder**: no ★ ▲ ▼ glyphs; English UI text; flat Omny style.

## Comments

### 2026-12-10: built (GoldDigger 0.7.0)

Nothing here is verified on Forever yet. Status is `resolved` for the build; the in-game box stays open.

**What was built**

- Pure, test-first (110 pure tests, 8 new): `Format.ShortDate(at, thisYear)` (`09.12. 21:14`, of another year or an unknown this year `09.12.25 21:14`), `Sessions:Sort()` / `Sessions:SortBy(by)` / `Sessions:Sorted()` (by "date" = start, "haul", "rate" = Rate as stopped; the highest first, of equal ones the one saved later; reversed = the whole list turned round; kept in `GoldDiggerDB.sort`, an unknown or broken value is by date), `Sessions:TotalHaul()`. The best Session is `Sessions:Best()` of ticket 06 (ties: the newer).
- `Adapter/Game.lua`: `Game.DateParts(t)` (guarded `date("*t", t)`), `Game.ShowTextTooltip(owner, title, lines)`.
- `Main.lua`: `App.Sorted`, `App.Sort`, `App.SortBy`, `App.TotalHaul`; `App.Newest` removed (unused now; `Sessions:Newest` stays with its tests).
- `UI/Tab.lua`: a header row at 186 px (`ZONE`, `DATE`, `TIME`, `HAUL`, `RATE / H`, faint, upper case like the card's labels; Date, Haul and Rate are buttons; the active one accent with ` v` / ` ^`); the rows from 204 px, 269 px high. Session rows 24 px, one line: mark, the `Best` tag (32 x 14 box, gold text, dark gold border) in front of the zone, zone (accent when opened), date, time, Haul, Rate with its bar (accent 15 % alpha, 96 px = the best Rate), x. Zebra by place in the order, the opened row tinted (#1C2316) with a 2 px accent stripe. Tooltip on the row: zone, character, `Started <date>`, Time, Haul, Rate. Heading: `6 · total 168g 51s`, `  -  scroll for more`. The opened Session: one split row (the split bar of 06 with legend, 444 px) instead of the three part rows, item rows with the name in the link's colour, `x3` dim, a source tag (`AH` ice blue, `Vendor` grey, `?` faint) and the value (`?` faint). The row pool `KINDS` stays (kinds session, split, note, item).
- Smoke test (129 checks, was 120): header texts and colours, date order (two Sessions started in the same second), row text with Best tag and short date, Rate bar widths, zebra, row tooltip, sort by Haul, reversed, by Rate, kept after `/reload` in `GoldDiggerDB.sort`, back to Date; the opened Session's split legend and widths, source tags and their colours, the name's quality colour, the `?` item, scrolling, keeping the clicked row in place, delete with Cancel / Delete, total in the heading. The fake tooltip records title and lines.
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md` (saved Sessions, list, `GoldDiggerDB.sort`). TOC version 0.7.0.

**Decisions**

- Sorting by Date uses the start (the column shows the start), not the stop order as before: a Session started earlier on another character but stopped later is now below the newer starts.
- Ties in every order go to the Session saved later; reversing turns the whole list round (ties too), so a second click mirrors exactly what was shown.
- A header click scrolls the list to its top; an opened Session stays open.
- Column positions (x in the 500 px list): mark 8, Best tag 22-54, zone 22-146 (60-146 beside the tag), date 150-226, time 232-280 (right), Haul 286-366 (right), Rate 374-470 (right, bar from 374), x 476-494. Item row: icon 26, name 46-276, count 282-316, tag ending at 384 (AH 24, Vendor 44, ? 18 px wide), value 390-470. Estimates for the small font: `09.12.25 21:14` about 68 px, `1234g 45s 67c` about 73 px, `123g 45s 67c` about 65 px.
- The Best tag sits in front of the zone (fixed place, no text measuring), as the star does in the mockup; a long zone beside it is cut earlier (86 px).
- The header labels are upper case (`RATE / H`), as the card's TIME / HAUL / ITEMS; Zone and Time do not sort.
- The rows lost their 1 px border; the 2 px gap between rows (the panel colour) separates them.
- `Sessions:Best()` decides the best and the bar's 100 %; with no Rate above 0 no row has a tag or bar.

**In-game checklist**

1. Install, `/reload`, `/gd`: the header below "Saved Sessions", `DATE v` lime, the others grey; the rows one line each, the latest started on top; the heading right `N · total ...`. Does the `·` show?
2. The best Session (highest Rate) has the gold `Best` box in front of its zone; its Rate bar is full, the others shorter. Does the text sit inside the box, the box centred in the row?
3. Columns: nothing overlaps with your biggest Haul / Rate; a long zone (Eastern Plaguelands) is cut before the date; the date of an older year shows `dd.mm.yy`.
4. Click Haul: sorted by Haul, `HAUL v`; again: `HAUL ^`, reversed. Rate the same. `/reload`: the order is kept. Back to Date.
5. Mouse over a row: tooltip with character, start, time, Haul, Rate. Even rows a little lighter.
6. Open a Session: tinted row with a lime stripe on the left, zone lime; the split bar with legend; items with icon, name in its quality colour, `x3`, tag `AH` (blue) / `Vendor` (grey) / `?`, value right. Scroll, open another while scrolled (the clicked row stays), delete with the question.
