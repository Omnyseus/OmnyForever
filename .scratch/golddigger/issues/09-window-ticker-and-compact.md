# 09: Session window: loot ticker (D2) and compact bar (D3)

**What to build:** Design proposals D2 and D3 from `D:\T3Code\WoWForever\golddigger-design.html`, on top of the D1 window from ticket 06. The goal bar of the design page is NOT built (the user declined it).

**Blocked by:** 08

**Status:** resolved

- [x] Loot ticker: the Session keeps its last 3 Haul events (looted money or an item with count and Item Value at loot time), newest first; pure and test-first; saved with the running Session so a `/reload` keeps them; not needed in saved Sessions (drop on stop or keep, builder decides, say which).
- [x] The window shows them below a thin rule: name left (item in its quality colour with `x2` when more than 1; money as `Money`), `+2g 80s` right; the 2nd line at ~70% alpha, the 3rd at ~45%. An item not valued yet shows `?`. Empty: the rule and the lines are hidden and the window is as tall as D1.
- [x] Compact mode (D3): one line about 26 px high: 3px accent stripe, state square, running time (dim), Haul, Rate in accent `27g 61s / h`, two small buttons `II` (pause/resume) and `X` (stop) or words, whatever reads better in the WoW font (no ❚❚ ■ glyphs). Width fits its content.
- [x] Switch: right-click on the title bar (normal) or on the bar (compact) toggles; kept in `GoldDiggerDB.compact` (per account). Also `/gd compact` toggles. Dragging and the saved position work in both modes.
- [x] Paused: stripe and square grey in both modes.
- [x] Smoke test updated (ticker filling and capping at 3, reload, compact toggle by right-click and slash command, persisted).
- [x] Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, the `/gd` help line, TOC version 0.9.0.
- [ ] In-game check.

**Notes for the builder**: English UI text; flat Omny style.

## Comments

### 2026-12-10: built (GoldDigger 0.9.0)

Nothing here is verified on Forever yet. Status is `resolved` for the build; the in-game box stays open.

**What was built**

- Pure, test-first (122 pure tests, 6 new): `Session.Recent(s)`, the last 3 (`Session.RECENT`) Haul events, the newest first, one per counted loot message: `{ money }` or `{ id, link, count, value }` (the Item Value as looted; nil while the client does not know the item). `Session.AddMoney` / `Session.AddItem` note them, `Session.Value` gives a waiting item's events their value (each for its own count), `Session.Stop` drops them. `Sessions.Open` mends a current Session's `recent` (a Session stored before 0.9.0 gets an empty list; what is no event is dropped; at most 3). `Format.LinkName(link)`: the item's name without brackets and its colour code.
- `UI/SessionWindow.lua`: the window holds two layers, `normal` (D1 + ticker) and `compact` (D3), one shows. Normal: below the split bar a 1 px rule (6 px below the bar) and up to 3 ticker lines (14 px, 3 px below the rule; alpha 1 / 0.7 / 0.45): name left (98 px, cut), value right (70 px): `Money` (dim) / the item in its link's colour with ` x2`, `+2g 80s`, a faint `?` while not valued. No event: rule and lines hidden, 190 x 108 px as D1; with n events 108 + 10 + 14 n px (up to 160). Compact: 26 px high, 3 px stripe (inside the 1 px border), 8 px square, time (dim), Haul, Rate in accent with ` / h` (10 px apart), the buttons `II` / `>` and `X` (18 px, 4 px apart, 4 px from the right edge) with tooltips (`Pause the Session` / `Resume the Session` / `Stop and save the Session`); the width is computed from the three texts' `GetStringWidth` every render. Both the title bar and the bar move the window with the left button (`RegisterForDrag("LeftButton")`) and switch on a right-click (`OnMouseUp`, `RightButton`); the same saved position.
- `Main.lua`: `App.Compact()` (`GoldDiggerDB.compact == true`), `App.ToggleCompact()`, `/gd compact` (says which mode it is now), the help line, `/gd debug` prints the number of the Session's last Haul events.
- Smoke test (152 checks, was 136): the fake records alpha and width, gives a string width (5 px a letter) and a mouse-up with a button. New: the empty ticker (rule hidden, 108 px), money in the ticker (newest first, `Money` dim, the window grows by 10 + 2 x 14), capping at 3 with item names in the link's colour, `x2`, the alphas, an unknown item's `?` (faint) and its value once known, the ticker after a `/reload`, a left click on the title switches nothing, a right-click on the title makes the bar (26 px, the computed width, texts and colours, `II`, `X`), pause / resume on the bar (stripe and square grey, `>`), dragging the bar keeps the position, compact after a `/reload`, a right-click on the bar back to normal (with the ticker), `/gd compact` there and back, a new Session's window without ticker and the saved Session without `recent`, the help line.
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md` (Session window normal / compact, Haul events, `GoldDiggerDB.compact`, the Session's `recent`, `/gd compact`). TOC version 0.9.0. `GoldDiggerDB` gets `compact` and the current Session gets `recent` (only added; the format version stays 1).

**Decisions**

- A saved Session does not keep its Haul events: they are dropped on Stop (nothing shows them). A paused Session keeps them, also across a logout.
- The ticker shows one line per loot message (a stack of 2 is one line `x2`; the same item looted twice is two lines), not the Session's merged items.
- The window grows by the lines there are (1, 2 or 3), not by 3 lines at the first event: no empty space below one line. The buttons stay at the bottom; with a position saved by its top (after a drag) the window grows downwards.
- An item no vendor buys shows `+0c` (it is valued, at 0), only a not-yet-valued one `?`.
- Compact buttons: `II` (pause), `>` (resume while paused) and `X` (stop) with a tooltip each: shorter than words and readable in FRIZQT; `X` stops and saves the Session without a question, as the Stop buttons elsewhere.
- The Rate stays accent in the compact bar while paused; only stripe and square turn grey. The normal window has no stripe (D1/D2 have none): there only the square (and the zone, as before) turns dim.
- The compact width is the exact text width, so the bar's right edge moves a little as the time and the amounts grow (once a second at most).
- Right-click on the compact bar's buttons does nothing (they react to the left button only); `/gd compact` also works without a Session (the next window opens in that mode).

**In-game checklist**

1. Install, `/reload`, `/gd start`: the window as D1 (108 px), no rule. Loot money and an item stack: below a thin rule `Money  +14s 3c` (dim name) and the item name without brackets in its quality colour with `x2`, newest on top; the window grows downwards / both ways, the buttons stay at the bottom.
2. Loot more than 3 times: only 3 lines, the 2nd and 3rd fainter. A long item name is cut before the value. An item the client did not know yet shows `?` until it is valued.
3. `/reload`: the ticker is the same.
4. Right-click the title bar: the one-line bar (stripe, square, time, Haul, lime Rate `/ h`, `II`, `X`). Does it fit its content exactly (no cut text, no big gap before the buttons)? Do `II` and `X` sit centred in their boxes, tooltips on hover?
5. Drag the bar with the left button; right-drag does not move it. `/reload`: still compact, same place. `II`: stripe and square grey, `>`; `>` resumes.
6. Right-click the bar: the normal window again (with its ticker). `/gd compact` twice: compact, normal, the chat says which.
7. Does a right-click on the title still let you drag with the left button afterwards (no stuck drag)?
