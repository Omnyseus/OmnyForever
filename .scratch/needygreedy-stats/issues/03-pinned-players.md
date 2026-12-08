# 03: Pinned Players

**What to build:** A pin icon in front of every name in the table toggles a **Pinned Player** (saved per account). Pinned players stand on top, a thin line below them, the chosen sort applies within both blocks. A "Pinned only" switch hides everybody else and is remembered. The account's own characters (the History's seeing characters and the logged-in one) are pinned automatically the first time; an own character the player unpinned stays unpinned.

**Blocked by:** 02

**Status:** resolved

- [x] Pure, test-first: pinned/rest split with sorting inside both, auto-pin of own characters, the remembered unpin.
- [x] Pin icon per row, separator, "Pinned only" switch, all saved in `NeedyGreedyDB`.
- [x] Smoke test: pin/unpin, order with pins, auto-pin and the remembered unpin across a reload, "Pinned only" and its memory.

## Comments

**2026-12-05, implementation:** `Core/Pins.lua` (pure: pin/unpin by name part, `AutoPin` with the remembered unpin, `Pins.OwnCharacters`, "Pinned only"; 6 tests in `tests/pins_spec.lua`), `Stats.Table` (pinned block on top, sorted within both, "Pinned only"; 2 tests), `Main.lua` (`App.pins`, auto-pin at login), `Adapter/Game.lua` (`Game.PinIcon`), `UI/StatsView.lua` (pin per row with tooltip, the line below the pinned block, the "Pinned only" switch). Smoke: auto-pin, separator, unpin, pin by hand and the order with pins, "Pinned only", both and the remembered unpin across a reload. Decisions in the Module SPEC (Stats, "Decided in ticket 03").

**2026-12-05, code review over 01-03 (`86d027d..`):** no hard standards breaches, every user story covered. Fixed: players are now one per name part in the table too (as for You and the pins; "Omny-DieAldor" is "Omny"); the colour helpers live once in `UI/Style.lua` (`Style.Hex`, `Style.Colored`, `Style.PlayerName`, `Style.ShowChosen`) for the cards, the switch and the Stats; "Pinned only" sits on the switch row's frame that the tab hands over and is clickable only up to its label; the empty text follows the pins store, not the switch widget; one scroll clamp; missing function comments; "Stats module" in the Module SPEC reworded (Module is an AddOn). Left as they are: the view as the strings "History"/"Stats", `fillYou(s, name, class)`, `Status: resolved` (the tracker's existing practice).
