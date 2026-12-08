# 01: Boss Book and the boss list

**What to build:** LootBoss learns dungeon Bosses from `ENCOUNTER_END` kills (party instances only) and credits each arriving Real (currency 3469) to one Boss (by the Real slot's source NPC ID, else the last unpaid kill in the instance), keeping Real Status (✓/?/✗) per account and Paid Today per character in `LootBossDB`. The ten BRD Real bosses are seeded. The Module Tab's main view becomes the boss list: grouped by dungeon with "N / M Reals today", rows Boss | Real pill (click toggles ✗) | Today. The Minimap tooltip shows Reals today and the open bosses of the current dungeon. Rules: `.scratch/lootboss/spec.md` (Implementation Decisions: Boss, Seed, A Real arrives, Paid Today, Module Tab, Minimap).

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Pure, test-first Boss Book: add on kill (order, dungeon), seed without overwriting, credit a Real (NPC ID first, else last unpaid kill), ✗ → ✓ on a Real, toggle ✗ ↔ previous status, Paid Today against the reset time, per-dungeon counts.
- [x] Wiring: `ENCOUNTER_END`, `LOOT_OPENED` (Real slot source NPC), `CURRENCY_DISPLAY_UPDATE` 3469, the daily reset from `C_DateAndTime`.
- [x] Bosses view in the Module Tab (headers, pills, Today column, mouse wheel), the Log view reachable as today until ticket 02 puts it behind "Collect data".
- [x] Minimap tooltip: Reals today, open bosses in the current dungeon.
- [x] GLOSSARY: Boss, Real Status, Paid Today. Module SPEC updated.
- [x] Smoke test: a BRD kill credited by NPC ID and by last kill, the list after a reload, ✗ toggle, a new dungeon's ? bosses.

## Comments

**2026-12-06 – implemented (agent).**

Files:
- New: `OmnyForever_LootBoss/Core/BossBook.lua` (the Boss Book, pure), `UI/BossList.lua` (the Bosses view), `tests/boss_book_spec.lua` (16 behaviour tests, written test-first).
- Changed: `Main.lua` (Boss Book wiring: `ENCOUNTER_END`, `LOOT_OPENED` / `LOOT_CLOSED`, `CURRENCY_DISPLAY_UPDATE` 3469, `App.Dungeons/Toggle/RealsToday/OpenHere/View/SetView`), `Adapter/Game.lua` (`Now`, `Clock`, `Instance`, `CurrencySource`), `UI/Tab.lua` (Bosses | Log switch, Log view moved below it, new tooltip), TOC (new files, Notes), `tests/harness.lua`, `tests/run.lua`, `tests/smoke.lua` (restructured as a Blackrock Depths run; all v0.1 checks kept), `GLOSSARY.md` (Boss, Real Status, Paid Today; Real = currency 3469), `docs/SPEC.md` (Boss Book, Module Tab, Minimap, `LootBossDB`), root `README.md`, `GLOSSARY-MAP.md`.

Decisions beyond the spec:
- "Most recently killed Boss in the current instance" = the kills of this session (not saved), filtered by dungeon name; kills from before the last daily reset never take a Real.
- The Real slot's source is kept from `LOOT_OPENED` until the next loot window and for 5 s after `LOOT_CLOSED` (the currency event may come after the window closes with auto loot). It is not dropped after the first arrival, so the Emperor's two Reals credit the same Boss even if they come as two +1 events.
- A Boss whose name is unreadable at its first kill shows as "Encounter <id>" until a later kill gives a readable name.
- "N / M Reals today": M = yes Bosses, N = those of them that Paid Today (a Boss marked ✗ after paying drops out of both). "Reals today: N" in the tooltip counts Bosses that paid today (the Emperor counts once).
- No daily reset time from the client: today = the last 24 hours.
- Pills use the ready-check textures (check / cross) and a "?" text, since the game font may lack ✓ and ✗. Dungeons are listed in the order their first Boss was seen.
- The Bosses | Log choice is already kept in `LootBossDB.view` (ticket 02 can reuse it). The tooltip keeps the "Collecting: N lines logged" line until 02.
- The smoke stub now runs OnShow of shown children when a parent is shown (as the client does), so reopening the Hub refreshes the tab.

Review fixes (2026-12-06): Today shows "–" for ✗ even when paid; a later kill no longer renames or moves a known Boss (only fills a missing name); an unreadable character records no Paid Today; GLOSSARY gains Boss Book and notes the UI's "looted HH:MM"; ENCOUNTER_END reads success once, `timeNow()` helper; `Book:Open` (open Bosses) renamed `Book:OpenIn`. Boss Book tests: 16.

In-game checks: the pill textures and the "–"/"·" glyphs render; `GetLootSlotInfo`'s 4th value is the currencyID on Forever; the order of `LOOT_CLOSED` and `CURRENCY_DISPLAY_UPDATE` (the 5 s grace); whether the Emperor's 2 come as one +2 event.
