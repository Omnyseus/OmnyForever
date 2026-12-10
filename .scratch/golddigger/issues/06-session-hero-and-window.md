# 06: The Session as hero card (tab) and the Session window D1

**What to build:** Design proposals A and D1 from `D:\T3Code\WoWForever\golddigger-design.html`. The running Session gets a card at the top of the tab's left column where the **Rate** is the big number; the Session window turns the same way round. A shared **split bar** shows the parts of a Haul (money / vendor-valued / auction-valued).

**Blocked by:** none (first of the design slices 06-09; they all touch `UI/Tab.lua` / `UI/SessionWindow.lua`, build them one after another)

**Status:** resolved

- [x] Split bar: one building block for GoldDigger (e.g. `UI/SplitBar.lua` or in `UI/Style.lua`): three Rects side by side whose widths follow `Session.Split(s)` (money gold #FFD100, vendor silver-grey #C7C7CF, auction ice blue #8CD3F5, no green), 1px gap, hidden parts with 0 copper; empty Haul = a track-coloured bar. Optional legend (`Money 3g 26s`, `Vendor 4g 60s`, `Auction 6g 96s`) with small coloured squares.
- [x] Tab, running or paused Session: a card (C.bg, 1px line border, 3px accent stripe on the left; grey stripe when paused) with a state line (square dot + `SESSION RUNNING · Felwood` / `SESSION PAUSED · Felwood`, accent or dim), the Rate big (`GameFontHighlightHuge` or the largest that fits, `/ h` dim behind it), below it three small labelled values Time / Haul / Items (item count = sum of looted item counts), the split bar with legend across the bottom, Pause/Resume and Stop buttons on the right (same actions as the Session window).
- [x] Tab, no Session: the same card with a grey stripe, `NO SESSION`, `Ready to farm?`, `Best Rate so far: 38g 72s / h in Winterspring` (the best Rate of the saved Sessions of the account; line left out when none are saved), a filled accent **Start Session** button (dark text on accent), the `/gd start · /gd pause · /gd resume · /gd stop` hint faint below.
- [x] The saved Sessions list keeps working below the card (move `LIST_TOP` as needed; the list may get shorter).
- [x] Session window D1 (stays 190 px wide, movable, position kept): title bar = state square + zone (accent) left, running time right (dim); body = Rate big (`GameFontHighlightLarge`) with `/ h`, a Haul row, a 4px split bar; buttons Pause/Resume and Stop. Paused: square and zone dim.
- [x] Pure parts test-first (`mattpocock-skills:tdd`): e.g. the best Rate of a list of saved Sessions, the item count of a Session, the split bar's widths from a Split and a width (rounding so the parts add up to the width).
- [x] Smoke test updated: card running / paused / none, best Rate line with and without saved Sessions, window D1.
- [x] Docs: `OmnyForever_GoldDigger/docs/SPEC.md` (UI part), TOC version 0.6.0.
- [ ] In-game check.

**Notes for the builder**

- WoW's fonts (FRIZQT) have no ▶ ❚❚ ■ ★ ▲ ▼ ●: use words or Rects, never those glyphs.
- UI text in English. Flat Omny style only: `Style.Rect/Fill/Border/Text/Button`, no templates, no gradients, no libraries.
- Rate/Haul/Time formatting as today (`ns.Format`, `Style.Coins`).

## Comments

### 2026-12-10: built (GoldDigger 0.6.0)

Nothing here is verified on Forever yet. Status is `resolved` for the build; the in-game box stays open.

**What was built**

- Pure, test-first (102 pure tests, 9 new): `Session.ItemCount(s)` (the counts of all held items added up, those waiting for their prices too), `Sessions:Best()` (the saved Session with the highest Rate and that Rate; of equal Rates the newer; nothing when none is saved or none has a Rate above 0), `Core/Split.lua` with `Split.Widths(split, width, gap)` (whole pixels per part, parts drawn plus gaps fill the width exactly).
- `UI/SplitBar.lua`: the split bar as one building block (`SplitBar.New(parent, width, height, withLegend)`, `bar:SetSplit(split)`): three Rects 1 px apart, a part of 0 copper hidden, an empty Haul shows the track colour; the legend is a coloured 8 px square and `Money 3g 26s` / `Vendor ...` / `Auction ...` per part. `UI/Style.lua`: the part colours (money #FFD100, vendor #C7C7CF, auction #8CD3F5), `Style.Font(preferred, fallback)` and `Style.PrimaryButton` (filled accent, dark label).
- `UI/Tab.lua`: the old Session lines are a card (500 x 128 px, top of the left column): `C.bg`, 1 px line border, 3 px stripe on the left. Running: accent stripe, square and `SESSION RUNNING · Felwood`, the Rate in `GameFontHighlightHuge` with `/ h`, TIME / HAUL / ITEMS, the split bar (468 px) with legend, Pause/Resume and Stop on the right (`App.TogglePause`, `App.Stop`). Paused: grey stripe, dim square and `SESSION PAUSED · ...`, Resume. No Session: grey stripe, `NO SESSION`, `Ready to farm?`, `Best Rate so far: ... / h in <zone>`, a filled Start Session button, the `/gd` commands faint. The saved Sessions list starts at 186 px (was 130); it is 287 px high (was 343).
- `UI/SessionWindow.lua` (D1, 190 x 108 px, was 120): title bar = square + zone (accent; dim when paused) left, running time (dim) right; the Rate in `GameFontHighlightLarge` with `/ h`, a Haul row, a 4 px split bar (174 px); Pause/Resume and Stop.
- `Main.lua`: `App.Best()`.
- Smoke test (120 checks): the fake knows the client's font templates (a font string from an unknown template errors on `SetText`, as in WoW) and records texture and text colours. New: the card without a Session (no best Rate line while none is saved), running (stripe, state line, Rate, Time / Haul / Items, split widths and legend), paused and resumed by its own buttons, stopped by its Stop, the best Rate line with saved Sessions (a saved one without Rate changes nothing), the font fallback after a `/reload` without `GameFontHighlightHuge`; the window D1 (zone, square colours, Rate, split widths with and without money). The list checks were adjusted to the shorter list (scrolling to see all items).
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, the file list in `docs/DEVELOPMENT.md`. TOC version 0.6.0. No change to `GoldDiggerDB`.

**Decisions**

- The best Rate line is also left out when saved Sessions exist but none has a Rate above 0 (a Session stopped at once, or one without Haul): "Best Rate so far: 0c / h" is nothing to beat. Every character's saved Sessions count, as the list shows them all.
- Split widths: each part drawn gets 1 px first (a part of 1 copper beside 100g is still seen), the rest is shared by the copper, the pixels lost by rounding down go to the parts that lost most (of equal losses the left one).
- The legend always names all three parts, also those of 0c (as the three part rows of an opened saved Session do); only the bar hides an empty part.
- The card keeps one height (128 px) for all three states, so the list below never moves when a Session starts or stops.
- The Rate's font: `GameFontHighlightHuge` when the client has it, else `GameFontHighlightLarge` (`Style.Font`): a font string from a template the client lacks errors on its first text.
- The separator in the state line and the commands is the middle dot `·` (U+00B7, Latin-1, written as `\194\183` in the code) as the ticket says; FRIZQT should have it (it has the Latin-1 letters), but it is unverified.
- The window shows `GoldDigger` in the title when the Session has no zone; the card's state line then leaves the `· zone` out.
- The labels TIME / HAUL / ITEMS are upper case as in the design.
- Not built, known: the card's Haul value and the Items value sit 130 px apart: a Haul over about 10 000g in the small font could reach the Items column.

**In-game checklist**

1. Install (`install.ps1`), `/reload`, `/gd` without a Session: the card with a grey stripe, `NO SESSION`, `Ready to farm?`, the best Rate of your saved Sessions with its zone (or no such line when none has a Rate), Start Session filled in lime with dark text, the commands faint below. Does the `·` show as a small dot (not a box or nothing)?
2. Start Session: the card turns lime (stripe, square, `SESSION RUNNING · <zone>`), Rate big with `/ h`, TIME / HAUL / ITEMS, an empty grey bar. Is the Rate font big (Huge) and does `/ h` sit on its baseline?
3. Loot money and items (with Auctionator: one item at an auction price): the bar splits gold / grey / blue by the legend's values; ITEMS counts every item (a stack of 3 as 3).
4. The card's Pause: grey stripe, dim state line, the button says Resume; the window follows. Resume, then the card's Stop: the Session is saved, the card is back to Start, the best Rate updates if it was the best.
5. The window: square and zone left (lime; dim when paused), time right, Rate big, Haul row, thin bar, Pause/Resume and Stop. A long zone name is cut before the time. Drag it, `/reload`: same place.
6. Layout: nothing overlaps in the card (Rate vs. buttons, the legend with large amounts, a long zone in the state line), the list below starts after the "Saved Sessions" heading and still scrolls, and its bottom row is cut cleanly.
