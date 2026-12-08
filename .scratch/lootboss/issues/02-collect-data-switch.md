# 02: "Collect data" switch

**What to build:** Collecting becomes opt-in: a "Collect data" switch in the Module Tab's top row (default off, per account in `LootBossDB.collect`). While off, no Log Lines are added (the Boss Book keeps working) and there is no Log view; while on, a Bosses | Log switch (last choice per account) shows the Log view as in v0.1. Turning it off keeps the Log until Clear log. Log cap 1500. `/lootboss note` only logs while collecting (else says so). Rules: `.scratch/lootboss/spec.md` (Collecting, Module Tab).

**Blocked by:** 01

**Status:** resolved

- [x] Switch, default off, remembered across reloads.
- [x] No Log Lines while off; events still feed the Boss Book.
- [x] Bosses | Log switch only while on, last choice remembered.
- [x] Log kept when switched off; cap 1500.
- [x] GLOSSARY: Collecting. Module SPEC updated.
- [x] Smoke test: fresh install logs nothing, switch on logs, Bosses | Log, off keeps the Log.

## Comments

**2026-12-06 – implemented (agent).**

Files:
- Changed: `OmnyForever_LootBoss/Core/Log.lua` (`Collecting` / `SetCollecting` on `LootBossDB.collect`, `Add` does nothing while off, `MAX` 1500), `Main.lua` (`App.Collecting` / `App.SetCollecting`, `App.Add` skips while off, `App.View` is "Bosses" while off, kill chat line and `/lootboss note` only while collecting, else a hint), `UI/Tab.lua` (top row: room for "Reminder", the "Collect data" switch, Bosses | Log on the right only while collecting; tooltip's Collecting line only while collecting), `tests/core_spec.lua` (4 new Log tests, written test-first; the old Log tests switch collecting on), `tests/smoke.lua` (fresh install on an alt, switch on, relog as the main for the v0.1 run, switch off/reload/on at the end), `GLOSSARY.md` (Collecting; Log 1500), `docs/SPEC.md` (Collecting section, `COLLECT` Line, Module Tab, tooltip, chat, `LootBossDB.collect`), TOC Notes, root `README.md`, `GLOSSARY-MAP.md`.

Decisions beyond the spec:
- Switching on adds a `COLLECT on=true` Line (with player and `WHERE` fields), switching off a last `COLLECT on=false` Line, so an Export shows where collecting started and stopped (the login's session Lines are missing when switched on mid-session; the Export header still names client and player).
- Lines from before login are dropped when the Log opens while off. The Quest Flag and watched-item reads keep running while off (their state stays current, only no Lines), so switching on mid-session does not log a stale diff.
- The "<boss> killed - logged (N lines)" chat line only appears while collecting (it says "logged").
- `LootBossDB.view` keeps "Log" while collecting is off; switching on again returns to the Log view.
- Layout as in the design page: switches on the left ("Reminder" gets the first 110 px, empty until 03), Bosses | Log right-aligned. "Collect data"'s clickable area is narrowed to its label (`SetHitRectInsets(0, -82, -3, -3)`; `Style.Switch` reaches 180 px). Ticket 03 must narrow the "Reminder" switch the same way (to at most ~75 px past the knob), or it covers "Collect data". The switch has a tooltip explaining it.
- `/lootboss note` hint: "collecting is off - turn on "Collect data" in the LootBoss tab to log notes."

Tests: LootBoss pure 31 (was 27), smoke 69 checks; all repo tests pass.

In-game checks: the top row's look (switch at x 126, Bosses | Log on the right, the rule below); the switch's hit area and tooltip; a v0.1 Log of up to 3000 Lines is cut to 1500 at the next Line added while collecting.

**2026-12-06, review fixes (parent):** a Log longer than `MAX` is cut when opened (`Core/Log.lua` `trim`), also while not collecting; test in `tests/core_spec.lua`.
