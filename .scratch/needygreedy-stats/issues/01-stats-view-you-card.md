# 01: Stats view with the You card

**What to build:** The NeedyGreedy Module Tab gets a **History | Stats** switch (the last choice saved per account; the settings row stays above both views). Stats shows a **You** card for the logged-in character: Drops, Wins, Need/Greed/Pass Rate, Need Win Rate, Average Roll (vs 50.5), Dry Streak current and longest; "No Drops yet for <Name>" without Drops. All numbers are worked out from the History by a pure Stats module (rules in the spec and GLOSSARY), and the view follows the History live (new Drop, Clear History).

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Pure, test-first Stats per player: Drops (Need/Greed/Pass Picks only), Wins, the three Rates, Need Win Rate, Average Roll (actual Rolls only, none → no value), Dry Streak current/longest in time order (Greed/Pass don't break it, a Win ends it).
- [x] History | Stats switch, remembered per account.
- [x] You card for the logged-in character (matched by name), empty text without Drops.
- [x] Live update on a new Drop and on Clear History.
- [x] Smoke test: switch and its memory, You card with and without Drops, live update.

## Comments

**2026-12-05, implementation:** `Core/Stats.lua` (pure, 15 tests in `tests/stats_spec.lua`: Drops, Wins, Rates, Need Win Rate, Average Roll, Dry Streak in time order, You by name part, the texts), `UI/StatsView.lua` (the You card), `UI/Tab.lua` (History | Stats switch, `NeedyGreedyDB.view`), `Main.lua` (`App.View`, `App.SetView`, `App.Drops`), `Adapter/Game.lua` (`Game.Class`). Smoke: switch and its memory across a reload, You card with and without Drops, live update on a new Drop and on Clear History. Decisions in the Module SPEC (Stats, "Decided in ticket 01").
