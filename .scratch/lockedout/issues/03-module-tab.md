# 03: Module Tab

**What to build:** The LockedOut tab in the Hub replaces the placeholder: the current character's Entries (instance name, entered at, "free in mm:ss"), the count "n/5", a remove button per Entry, an "Add Entry" button for a missed one, and below that the account's other characters with "n/5, next free in …". Empty state explains what the Module counts.

**Blocked by:** 01

**Status:** resolved

- [x] Tab page in the same size and flat look as the other Module Tabs, in the LockedOut accent.
- [x] Entry list with live countdowns while the tab is open; Entries that free up disappear.
- [x] Remove and Add Entry change the store (pure functions, test-first); the tooltip follows.
- [x] Other characters listed, those with no counted Entry shown as 0/5 or left out (decide; note it in the Module SPEC).
- [x] Smoke test drives the tab through the Core's Hub: list, remove, add, other characters, empty state.
- [ ] In-game check.

## Comments

### 2026-12-09: built (LockedOut 0.2.0), not yet checked in game

**What was built**

- `UI/Tab.lua`: the Module Tab on the Core's page size, flat look, coral red accent. Top: "Instances n/5, next free in mm:ss" and **Add Entry**. Below: the character's Entries (instance name, "entered hh:mm", "free in mm:ss", **Remove**), the one that frees first on top. At the bottom **Other characters**: name, "n/5", "next free in mm:ss". The countdowns run while the tab is shown (the page's `OnUpdate`, every 0.5 s, no `C_Timer`); an Entry that frees its slot disappears. Empty state: what the Module counts.
- `Core/Entries.lua` (pure, test-first): `Store:Remove`, `Store:Add`, `Store:Others`; `Store:List` is sorted by the time each Entry frees its slot. `Main.lua`: `App.View`, `App.AddEntry`, `App.RemoveEntry`.
- Tests: 59 pure tests (15 new), the smoke test drives the tab through the Hub (empty state, list, countdown, Add Entry, Remove, the Limit, other characters, Entries freeing, a secret surname). `test.ps1` green for the whole repo.
- Docs: `spec.md` (the decisions below), LockedOut GLOSSARY (Entry), `docs/SPEC.md`, `docs/DEVELOPMENT.md`; TOC version 0.2.0.

**Decisions**

- **Other characters with no counted Entry are left out.** The tab says "A character not listed has all 5 Free Slots." So a deleted or long unused character leaves the list by itself, and a character the Module never saw is treated the same as one at 0/5. Noted in `spec.md` (the Module has no SPEC file of its own).
- **Remove does not delete, it marks** the Entry as not counting (`removed`). It still says which instance the character was in last, so walking back into that instance is not counted again. A reset makes the next instance count as usual. The marked Entry is dropped from `LockedOutDB` once another instance is the newest.
- **Add Entry** adds "Added by hand" (shown dimmed), entered now: the real time is unknown, the latest possible one frees the slot last. Without a Free Slot nothing is added and a chat line says so. A hand-added Entry (`manual`) does not decide whether the next instance is new.
- **The tab reads counts and times only from the store** (`List` with `freesAt`, `Others`, `Count`, `NextFreeIn`; the "60 minutes" and "5" in its texts come from `Entries.WINDOW` and `Entries.LIMIT`). A change of `Entries.FreesAt` needs no change in the tab. An account-wide rule would need the store's count to sum the characters, and the words "this character" in two texts of the tab.
- **Format version stays 1**: the two new fields are optional, an old `LockedOutDB` reads as before.
- "The tooltip follows": the Minimap tooltip section is ticket 02; it will read the same store, so nothing is to do here.
- Not built: more than 8 Entry rows or 6 other characters show as "and n more" without their own rows (8 Entries in an hour can only come from miscounting).

**Code review** (`/code-review`, two axes): fixed the order of the list (was the stored order, now by free time), Remove identifying an Entry only by its second (now by the listed Entry: time, name, by hand or not, instance ID), the hard-coded "60 minutes", the term Free Slot in the tab's texts, stale comments. Left as is: the small duplicated row layout in the tab.

**In-game checklist** (after `install.ps1` and a `/reload`)

1. `/lo` with no Entry: "Instances 0/5", the text on what the Module counts, "None of your other characters has an Entry".
2. Enter a dungeon with the Hub open (or open it inside): a row with the dungeon's name, "entered hh:mm" in local time, "free in 60:00" counting down every second. Does the page look right (nothing overlapping, coral red accent, same size as the other tabs)?
3. **Add Entry**: a dimmed "Added by hand" row, the count goes up; the tooltips on Add Entry and Remove show.
4. **Remove** on the dungeon's row: the row goes, the count goes down. Walk out and back in: still not counted. `/lo debug` agrees with the tab.
5. Add Entry until 5/5, once more: nothing is added, chat says "No Entry added: the Limit of 5 is reached."
6. Log to an alt that has an Entry (or make one there), back to the main: the alt shows under Other characters with "n/5, next free in …"; an alt with no Entry is not listed.
7. Leave the tab open until an Entry frees its slot: the row disappears by itself. `/reload`: list and count are as before.
