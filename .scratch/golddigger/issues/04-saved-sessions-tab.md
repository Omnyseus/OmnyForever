# 04: Saved Sessions in the Module Tab

**What to build:** A stopped Session is saved with the zone it started in as its name, the character, the date, running time, Haul and Rate. The GoldDigger tab lists the saved Sessions newest first. A Session opens to its Haul split into money, vendor-valued items and auction-valued items, with the item list (icon, name, count, value). Each Session can be deleted (asks first).

**Blocked by:** 02 (03 adds the auction split; the tab shows it once 03 is in)

**Status:** resolved

- [x] Saved Sessions store (pure, test-first): add on stop, list newest first, delete, format version.
- [x] Tab page in the same size and flat look as the other Module Tabs: Start button (or the running Session's state), the list, expand to the split and items, delete with confirm, mouse-wheel scroll, empty state.
- [x] Smoke test drives the tab through the Core's Hub: stop saves, list, expand, delete, a second character's Sessions shown with its name.
- [ ] In-game check.

## Comments

### 2026-12-09: built (GoldDigger 0.5.0), before the in-game checks of tickets 01, 02, 03 and 05

Nothing here is verified on Forever yet. Status is `resolved` for the build; the in-game box stays open.

**What was built**

- Pure, test-first (88 pure tests, 7 new): `Sessions:Newest()` (the saved Sessions newest first, a new list), `Sessions:Delete(session)`, `Session.Split(s)` (`{ money, vendor, auction }`, adds up to the Haul), `Session.ItemRows(s)` (copies of the items, the most valuable first). The store itself (add on stop, format version) was there since ticket 01.
- `UI/Tab.lua`: the left column below the Session (500 px wide, from 130 px down) is the list. Per saved Session a row: zone, "character, date and time of its start, Time m:ss", Haul, Rate, an x. A click opens it to three rows for the parts of its Haul (Money, Vendor-valued items, Auction-valued items) and its item rows: icon, name (the link), count, price source, Item Value; the mouse over an item shows its tooltip. The x asks "Delete this saved Session?" (naming it) with Delete and Cancel. Mouse wheel scroll (2 rows a notch), "N saved Sessions - scroll for more" beside the heading, an empty state. The `/gd ...` hint moved beside the Start button to make room.
- `Adapter/Game.lua`: `DateText`, `ItemIcon` (`C_Item.GetItemIconByID` or `GetItemIcon`, else a question mark), `ShowItemTooltip`, `HideTooltip`, all guarded. `Main.lua`: `App.Newest()`, `App.Delete(session)`.
- Smoke test: a second character stops its Session, the list (four Sessions, the newest on top, with the character's name), open and close, the parts and the items sorted, the same item at both price sources, an item not valued yet and valued later in the saved Session, icon and tooltip, scroll down / at the end / back up, opening another Session while scrolled, delete with Cancel and Delete, deleting the open one, a `/reload`, a Session without character name and date.
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, one sentence each in `README.md` and `docs/DEVELOPMENT.md`. TOC version 0.5.0. No change to `GoldDiggerDB`.

**Decisions**

- Newest first means stopped last (the stored order turned round); the row shows the date and time of the start. A Session paused over days and stopped later is on top with an older date.
- One Session is open at a time; which one, and the scroll position, are not stored (a `/reload` shows the list closed, from the top).
- The same item held at both price sources has two rows, each naming its price source (not asked for by the ticket: without it the two rows could not be told apart, and the parts could not be checked against the rows).
- An item still waiting for its prices is listed last as "not valued yet" with "?", and is in no part.
- Rows of equal value keep the order first looted.
- The parts are three rows, not one line: one line is cut off at large amounts.
- The confirm popup and the list follow NeedyGreedy's History (own code, no shared code).
- Code review (Standards + Spec) fixed: the scroll position was wrong after the list shrank (another Session opened or one deleted while scrolled: the clicked row could be scrolled out of view); now the list never scrolls past its last row and a clicked row stays in place. The parts in one line could be cut off. A tooltip stayed on the old item after scrolling. "ran 32:00" became "Time 32:00" (GLOSSARY: avoid "Run"). The row kinds were listed in three places.
- Not built, known: no "delete all"; no sorting or filter (by zone, character, Rate); a list of very many Sessions is rebuilt every second while the tab is open (cheap, but not measured in game).

**In-game checklist**

1. Install (`install.ps1`), `/reload`, `/gd`: below the Session the heading "Saved Sessions". Without any: "No saved Sessions yet. ...". Sessions stopped with an earlier version are listed too.
2. `/gd start`, loot money and a few items, `/gd stop`: the Session is on top of the list at once: zone, your character with its surname, date and time of the start, Time, Haul, Rate. They equal the chat line of the stop.
3. Click the row: "-" mark, the three parts (they add up to the Haul) and the items, the most valuable first, each with icon, coloured name, count, "vendor" or "auction", value. Do the icons show, or question marks (then the client gives no item icon: report it)? Does the mouse over an item show its tooltip?
4. Click again: closed. Open another one: the first closes.
5. With more rows than fit (several Sessions, or one with many items): "scroll for more" beside the heading; the mouse wheel scrolls, also with the mouse over a row, and stops at the last row. Does the bottom row get cut cleanly at the list's edge?
6. The x of a row: the question names the Session. Cancel keeps it, Delete removes it and only it. `/reload`: still gone.
7. Log the second character in, stop a Session there: both characters' Sessions are in one list, each with its name.
8. Layout: nothing overlaps (a long zone name, a Haul with gold, silver and copper, the Ledger column on the right), the popup lies over the whole page and the list does not scroll behind it.
