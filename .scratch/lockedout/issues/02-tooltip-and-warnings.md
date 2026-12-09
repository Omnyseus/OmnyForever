# 02: Minimap tooltip and chat warnings

**What to build:** The Minimap Button tooltip gets a LockedOut section for the current character: "Instances n/5" and, when at least one Entry is counted, "next free in mm:ss". When a new Entry brings the character to 4/5, a chat line says one Entry is left; at 5/5 a chat line says the Limit is reached and when the next Free Slot comes.

**Blocked by:** 01 (and its in-game check: the counting rule must be settled)

**Status:** resolved

- [x] Tooltip section registered with the Core, built from the Entry store; the text is a pure function (test-first).
- [x] The countdown is current whenever the tooltip opens.
- [x] Warnings at 4/5 and 5/5 through the Core's Printer, once per reached count; not repeated on a reload or on re-entering the same instance.
- [x] Smoke test: tooltip text at 0, 3 and 5 Entries; warnings fire once.
- [ ] In-game check: tooltip and both warnings during a real run of 5 resets.

## Comments

### 2026-12-09: built (LockedOut 0.3.0), not yet checked in game

Built before the in-game check of ticket 01, by the user's decision, on the default rule (the hour runs from entering, per character).

**What was built**

- `Core/Status.lua` (pure, test-first): `Status.Lines(count, nextFreeIn)` gives the tooltip lines ("Instances n/5", with an Entry "next free in mm:ss", "Instances ?/5" while the character cannot be read); `Status.Warning(before, after, nextFreeIn)` gives the chat warning when a count rose to 4/5 or 5/5; `Status.Correction(before, after)` the line when a warned Entry is taken back.
- `UI/Tab.lua`: `Tab.Tooltip`, registered with the Core as the Module's Minimap Button tooltip section. The Core calls it each time the tooltip opens, so the countdown is current then (it does not tick while the tooltip stays open).
- `Main.lua`: `App.StatusLines` (the tab's status line and `/lo debug` are built from the same lines); the count is read before and after each entering and each instance ID seen, and the warning goes out through the Core's Printer.
- `Core/Entries.lua`: an Entry found again by its instance ID becomes the newest stored one (see the code review).
- Tests: 72 pure tests (13 new), the smoke test checks the tooltip at 0, 3 and 5 Entries and with a secret surname, both warnings once, no repeat on a reload or the same instance again, no warning for Add Entry, the correction. `test.ps1` green for the whole repo.
- Docs: `spec.md` (the decisions below), `docs/SPEC.md`, `docs/DEVELOPMENT.md`; TOC version 0.3.0.

**Decisions**

- **When a warning is due: the count rose** to one below the Limit or to the Limit. Nothing is stored for it: a reload, the same instance again and an Entry freeing its slot do not raise the count. A count that fell and is reached again (a slot freed, then a new instance) is warned of again: it is a new arrival at 4/5 or 5/5. This is one reading of "once per reached count"; to be confirmed by the user.
- **Add Entry warns of nothing**: the player is looking at the count in the tab, and at the Limit the tab already says so in chat. Entries added by hand do count for the warning of the next instance entered.
- **An Entry counted from an instance ID** seen inside is warned of the same way as one counted at the loading screen.
- **Texts**: "Instances 4/5: one Free Slot left." and "Instances 5/5: the Limit is reached. Next Free Slot in mm:ss." A count beyond the Limit (an Entry counted in doubt) says the same with its count.
- **Rule-independent**: tooltip and warnings read only `Count`, `NextFreeIn` and `Entries.LIMIT`. Should the hour run from leaving, `Entries.FreesAt` changes and nothing here; an account-wide rule would need the store's count to sum the characters.

**Code review** (`/code-review`, two axes)

- Fixed, a real fault: back into an earlier instance after another one (A, B, A) the Entry is counted in doubt at the loading screen and warned of; when its instance ID took it back nothing said so, and a `/reload` inside counted and warned again. Now a chat line corrects the warning, and the Entry found by its ID becomes the newest stored one, so the reload finds it (this also stops the count from showing one too many after such a reload).
- Fixed: the smoke test's check of the Printer (was always true), `spec.md` on the wording beyond the Limit, a name (`announceCount`), a stale comment, a test that repeated others.
- Left as is: the label "Instances n/5" for a count of Entries (the spec's wording since ticket 01); "next free in" built in two places (tooltip lines, the tab's other characters); the file name `Core/Status.lua` next to the Core's `Logic/Status.lua` (the Module status).

**In-game checklist** (after `install.ps1` and a `/reload`; best together with the checklist of ticket 01)

1. Open world, no Entry: the Minimap Button tooltip has a coral red "LockedOut" heading and "Instances 0/5" below it, no second line.
2. Enter a dungeon: the tooltip says "Instances 1/5" and "next free in 59:xx"; open it again a little later: the time has gone down. It agrees with the tab (`/lo`).
3. Reset and enter until the fourth Entry: one chat line "LockedOut: Instances 4/5: one Free Slot left.", once.
4. Walk out and back in, and `/reload` inside: no second warning.
5. The fifth Entry: "LockedOut: Instances 5/5: the Limit is reached. Next Free Slot in mm:ss." Does the game let you in again at that time (ticket 01, step 6)?
6. Reset once more and walk to the portal: does the game refuse exactly when the Module said 5/5?
7. Back into an earlier dungeon after another one (no reset in between): a warning may come at the loading screen; once a mob is targeted or moused over, "this instance was counted already, it is not a new Entry." follows and the count goes back.
8. In the tab, Add Entry up to 5/5: no warning line (only "No Entry added…" on the sixth click).
