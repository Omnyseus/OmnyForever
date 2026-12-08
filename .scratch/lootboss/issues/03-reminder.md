# 03: The Reminder (Hint and Alert)

**What to build:** After a kill of a ✓ or ? Boss that has not Paid Today (party instance, Reminder switch on): a **Hint** as soon as the player is out of combat (chat line + banner fading after 5 s, no sound), then an **Alert** 30 s later if the Real still has not come (one movable window listing all pending bosses, "No Real from this boss" per row, Close, a sound). A Boss leaves Hint/Alert when its Real arrives, on "No Real from this boss" (sets ✗), on Close or by itself 90 s after its Alert. A "Reminder" switch (default on, per account) in the tab's top row. No target button. Rules: `.scratch/lootboss/spec.md` (Reminder, Module Tab).

**Blocked by:** 01

**Status:** resolved

- [x] Pure, test-first Reminder state: pending kills, Hint on out of combat, Alert after 30 s, removal on Real / No Real / Close / 90 s after the Alert, nothing for ✗ / Paid Today / non-party / switch off.
- [x] Hint: chat line and fading banner.
- [x] Alert window: rows per pending Boss, buttons, sound (guarded `SOUNDKIT` key), position saved, hides when empty.
- [x] Reminder switch, default on, remembered.
- [x] GLOSSARY: Reminder, Hint, Alert. Module SPEC updated.
- [x] Smoke test: kill → Hint after combat → Alert after 30 s → Real closes it; an ignored Alert goes away after 90 s; No Real marks ✗; Close silences; switch off; ✗ and paid bosses stay quiet.

## Comments

**2026-12-06 – implemented (agent).**

Files:
- New: `OmnyForever_LootBoss/Core/Reminder.lua` (the Reminder state, pure: `Open(db)`, `Kill(boss, now, inCombat)` → Bosses to hint, `OutOfCombat(now)` → Bosses to hint, `Tick(now)` → Bosses joining the Alert, `Alert(now)` → its rows, `Real(id)`, `NoReal(id)`, `Close()`, `IsOn()` / `SetOn(on)`), `UI/Hint.lua` (the banner), `UI/Alert.lua` (the Alert window), `tests/reminder_spec.lua` (13 behaviour tests, written test-first).
- Changed: `Core/BossBook.lua` (`Book:Boss(id, now, resetIn)` → `{ id, name, dungeon, status, paid }`, test-first in `tests/boss_book_spec.lua`), `Adapter/Game.lua` (`InCombat`, `CurrencyLink`, `Sound` with SOUNDKIT fallbacks), `Main.lua` (Reminder wiring: kill, `PLAYER_REGEN_ENABLED`, the Real, the ticker, `App.NoReal/CloseReminder/ReminderOn/SetReminder`, a ✗ from the pill leaves the Reminder; `App.VERSION` 0.2.0), `UI/Tab.lua` ("Reminder" switch, shared switch tooltip), TOC (new files, Version 0.2.0, Notes), `tests/harness.lua`, `tests/run.lua`, `tests/smoke.lua` (stubs for combat, SOUNDKIT without IG_QUEST_FAILED, PlaySound, the currency link, frame points, OnUpdate ticks; the Reminder run; version 0.2.0), `GLOSSARY.md` (Reminder, Hint, Alert), `docs/SPEC.md` (The Reminder section, top row, `LootBossDB.reminder` / `alert`), root `README.md`, `docs/SPEC.md`, `GLOSSARY-MAP.md`.

Decisions beyond the spec:
- Timing runs on one ticker (`OnUpdate`, every 0.5 s) that asks the Reminder with `time()` now; no `C_Timer` at all. The ticker also gives the Hint when the player is out of combat by `InCombatLockdown()` / `UnitAffectingCombat` without a `PLAYER_REGEN_ENABLED` having come. When the client cannot tell the combat state the Hint comes at once.
- "90 s after its Alert" is per Boss, counted from the moment it shows in the Alert (superseded by the review fixes: an Alert waits out combat and loading screens, so no Boss is dropped unseen).
- A Boss already pending is not added twice; switching the Reminder off drops every pending kill (the Alert closes); switching on brings nothing back. (Close and the 90 s: see the review fixes below.)
- A Boss marked ✗ with its pill in the tab while pending leaves the Reminder too. "No Real from this boss" only marks ✗ when it is not ✗ already (never toggles back).
- The sound plays once per Tick in which at least one Boss joins the Alert: the first of `RAID_WARNING`, `READY_CHECK`, `IG_PLAYER_INVITE` the client has, `PlaySound` guarded.
- Several Bosses hinted together: a chat line each, one banner naming them all ("A, B killed - Real not looted yet."). The banner shows 5 s, then fades over 1 s, ignores the mouse.
- The Alert opens top centre below the banner until moved; it has a warm (orange) border and a "Loot the corpse, or close this." note. Its tooltip avoids the ✓/✗ glyphs (the font may lack them).
- `PLAYER_REGEN_ENABLED` is not logged. A failing tick logs one `ERROR event=TICK` Line (while collecting).
- "Reminder"'s clickable area: `SetHitRectInsets(0, -70, -3, -3)` (70 px past the knob, ends at x 116 of the page; "Collect data" starts at 126).

Tests: LootBoss pure 46 (was 32: 13 Reminder, 1 Boss Book), smoke 96 checks (was 69); all repo tests pass.

In-game checks: whether `InCombatLockdown()` is still true at `ENCOUNTER_END` (else the Hint comes at once, which is fine); `C_CurrencyInfo.GetCurrencyLink(3469, 0)` gives a clickable link; `SOUNDKIT.RAID_WARNING` plays; the banner and Alert look (position, width with long boss names, the fade); dragging and the saved position; the Reminder switch's hit area next to "Collect data".

**2026-12-06, review fixes (agent):** Close silences only the Bosses shown in the Alert (kills still waiting for their Hint or Alert keep them); an Alert due in combat or during a loading screen waits until out of combat (`Tick(now, inCombat)`) and its 90 s count from when it showed, so a Boss is never dropped unseen; the ticker returns at once while nothing is pending (`Reminder:IsIdle()`, no client call); switching off hides the banner at once, and a Real / No Real / Close that leaves nothing pending hides it too (`Hint.Hide`); the orange is `Style.COLOR.warn` (BossList, Alert); the Hint's words are built once (`Reminder.HintText`, chat and banner); `App.NoReal` and the pill's ✗ share `markNo`; a failing tick logs each distinct error once. Tests: LootBoss pure 49 (Reminder 16), smoke 107 checks; all repo tests pass.

**2026-12-07, change after v0.2.0 (user):** the Hint's banner no longer fades after 5 s: it stays until its Bosses join the Alert, and its "x" dismisses it (the hinted kills are silenced, no Alert for them). `Core/Reminder.lua` `Hinted`, `Dismiss` (2 tests), `UI/Hint.lua` `Refresh`, smoke checks.

**2026-12-07, change (user):** the banner has a line per Boss with "No Real" (marks ✗) and "x" (dismisses that Boss's Hint). `Reminder:Dismiss(id)` (1 test), `UI/Hint.lua` lines, `App.DismissHint(id)`, smoke checks. v0.2.3.
