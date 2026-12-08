# 02: Board shows running Drops live

**What to build:** When a Drop the player may roll on comes up, the **Board** opens by itself and shows one card per running Drop, newest on top: item icon and name in quality colour (item tooltip on hover), time left, the players grouped by Pick (Need → Greed → Pass → Waiting) in class colour with their Roll once rolled, the Winner starred or "All Passed". Cards update with every Pick. The Board closes a fixed 10 s after the last Drop is finished (the setting comes in ticket 04, so read the delay from one place the tab can later change), stays open while hovered and restarts the countdown on leave, closes at once with its X and opens again for the next new Drop. Drops the player may not roll on never open it. Movable by its title bar with the position saved per account (default right side, vertically centred); grows with its cards up to ~60 % of the screen height, then scrolls with the mouse wheel. Flat Omny look via the Core's Style, gold accent, title "NeedyGreedy". Display only: never rolls, never hides the game's roll popups.

**Blocked by:** 01

**Status:** resolved

- [x] Pure, test-first Board timing: open on a new rollable Drop, stay while any Drop runs, close after the delay once the last is finished, hover holds and leave restarts, X closes until the next new Drop.
- [x] Board UI as described, fed by the Drop model from 01.
- [x] Position saved in `NeedyGreedyDB` and restored after a reload.
- [x] Smoke test drives a full roll through the fake loot history (start, Picks one by one, Rolls, Winner; an All Passed Drop; a Drop the player may not roll on) and checks what the Board shows and when it opens and closes.

## Comments

**2026-12-05, implementation (commits listed in the final hand-back; review fixes in the second):**

- Built: `Core/BoardTiming.lua` (pure, test-first, 16 tests in `tests/board_timing_spec.lua`): opens on a new Drop the player may roll on, shows running Drops plus those that finished while it was open (newest on top), closes the delay after the last one ended, hover holds / leave restarts, X closes until the next new one. `UI/Board.lua`: flat gold window, one card per Drop (icon, item name in quality colour with its item tooltip, time left → starred Winner / "All Passed" top right, Pick lines Need → Greed → Pass → Waiting → ? with names in class colour, Rolls in white, the Winner starred), title bar drag with the position in `NeedyGreedyDB.board` (restored on every show), grows to 60 % of the screen then scrolls with the wheel. `Adapter/Game.lua` guards time, icons (C_Item, then global GetItemIcon), class colours, the tooltip. `Main.lua` re-reads the loot history and the player's open rolls on every loot history / roll event and once at login (so Drops already there never open the Board). Smoke test drives whole Drops through the fake loot history (Picks one by one, Winner, All Passed, a Drop the player may not roll on, hover, X, position, 12 Drops scrolling, secret values, no `RollOnLoot`). Core untouched.
- Decisions (recorded in the Module SPEC, Board section): time left only on the card the player may roll on (matched by item), kept after the player picked; a card of its own for a Drop the player may roll on before the loot history reports it; a Drop still "running" 5 min after first seen stops counting (`BoardTiming.STALE_AFTER`, so a Drop whose end the game never sends cannot hold the Board open); Winner also shown top right; Alt+Z is not the X; the close delay comes only from `App.CloseDelay()` (returns `BoardTiming.CLOSE_DELAY` = 10) and is read on every check.
- Code-review notes left open: "own Drop" (a Drop the player may roll on, by rollID) is used in code comments but is not a glossary term, a candidate for `/domain-modeling` if it spreads. The `ff%02x…` colour-to-hex helper now exists in three Modules (BetaCarrot Tab, UwUnravelator Tab, NeedyGreedy Board), a candidate for the Core's `NewStyle` later. Not done here so the Core stays untouched.
- **For 03 (History):** finished Drops are in `ns.LootHistory.Drops()` with `finished`; `App.boardTiming` does not keep them, so the History store needs its own feed from the same `refresh()` in `Main.lua`.
- **For 04 (Module Tab):** make `App.CloseDelay()` read `NeedyGreedyDB` (0–60, default `BoardTiming.CLOSE_DELAY`). Preview is not built: it needs a way to give the Board timing sample cards that a real new Drop replaces (e.g. `Timing:Preview(samples)` plus a check in `Read`).
- **To look at in game** (group-loot dungeon):
  1. Does the Board open on `START_LOOT_ROLL`, and does it open empty for a moment (the "No Picks yet" card) before the loot history reports the Drop?
  2. Does the time left match the game's roll popup, and does it keep counting after you picked (is `CANCEL_LOOT_ROLL` fired on your pick or only at the end)?
  3. Do Picks show up one by one as others click (`LOOT_HISTORY_UPDATE_DROP` per Pick)?
  4. Winner starred, "All Passed" for an all-pass Drop, closes 10 s after the last one, stays open while the mouse is on it.
  5. Two copies of one item: two cards, each with its own Picks.
  6. Drag the title bar, `/reload`: the Board opens at the same place next time. Alt+Z while it is open: it comes back with the UI.
  7. Class colours and item icons are right (`RAID_CLASS_COLORS`, `C_Item.GetItemIconByID`), the item tooltip shows on hover, and the game's own roll popups are untouched.
