# LootBoss – the Real Reminder

Status: resolved

Terms: LootBoss GLOSSARY (Real, Boss, Real Status, Paid Today, Reminder, Hint, Alert, Collecting, Log, Export) and the Omny Forever GLOSSARY (Module Tab). Grilled 2026-12-06 (design page: `D:\T3Code\WoWForever\lootboss-design.html`). Builds on LootBoss v0.1 (the collecting Log) and its first Export, whose findings are in `OmnyForever_LootBoss/docs/SPEC.md` ## Findings.

## Problem Statement

Every dungeon boss of level 52 and up pays each character one Tarnished Undermine Real per day, but only if I loot its corpse myself. I forget it now and then, and I cannot see which bosses I have already looted today, nor which bosses pay at all. The data collection that helped design this should not run for everybody who installs Omny Forever.

## Solution

LootBoss learns the dungeon bosses from my kills and from the Reals I get, shows them in its Module Tab grouped by dungeon (does the boss pay a Real, has it paid today), and reminds me after a kill when a boss has not paid today: a quiet Hint as soon as the fight is over, a louder Alert window 30 s later. The Alert lets me close it or mark the boss as "pays no Real". Data collection (the Log and its Export) becomes an opt-in switch, off by default.

## User Stories

1. As a player, I want every dungeon boss I kill added to a list by itself, so that I don't have to enter bosses.
2. As a player, I want the list grouped by dungeon, so that I can find a boss where I fight it.
3. As a player, I want the bosses in the order I first killed them, so that a dungeon reads like my route.
4. As a player, I want each boss to show whether it pays a Real (✓ yes, ? unknown, ✗ no), so that I know which ones matter.
5. As a player, I want a boss to become ✓ the first time I get a Real from it, so that the list learns by itself.
6. As a player, I want the ten Blackrock Depths bosses known from my first Export already in the list as ✓, so that what we found out is not lost.
7. As a player, I want to click a boss's Real field to mark it ✗ (and click again to undo), so that I can silence bosses that never pay.
8. As a player, I want a boss I marked ✗ to become ✓ again when a Real comes from it, so that a wrong mark fixes itself.
9. As a player, I want each boss to show whether it paid my logged-in character today ("looted 21:32", "open" or "–"), so that I can see what is left.
10. As a player, I want "today" to mean since the last daily reset, so that it matches the game's day.
11. As a player, I want each dungeon header to say how many of its Real bosses paid today ("8 / 10 Reals today"), so that I see my progress at a glance.
12. As a player, I want the Minimap Button tooltip to show my Reals today and the bosses still open in the dungeon I am in, so that I don't have to open the Hub.
13. As a player, I want a quiet Hint (a chat line and a small banner that stays until the Alert takes over and that I can dismiss, no sound) as soon as I am out of combat after killing a boss that has not paid today, so that I remember to loot it.
14. As a player, I want a louder Alert window with a sound 30 s after the Hint when the Real still has not come, so that I cannot miss it.
15. As a player, I want the Alert to stay open for 90 s unless the Real comes or I close it, then go away by itself, so that an ignored reminder does not hang around forever.
16. As a player, I want several unlooted bosses listed in the same Alert, so that I don't get a stack of windows.
17. As a player, I want a boss to disappear from the Hint/Alert by itself when its Real comes, so that I never have to dismiss a reminder I already acted on.
18. As a player, I want a "Close" button that silences the reminder for that kill, so that I can say "I know".
19. As a player, I want a "No Real from this boss" button in the Alert that marks the boss ✗, so that it never reminds me again.
20. As a player, I want no reminder for ✗ bosses, for bosses that paid today, outside 5-player dungeons, and never in raids, so that it only speaks up when it matters.
21. As a player, I want a "Reminder" switch in the tab (on by default), so that I can turn the whole thing off.
22. As a player, I want a "Collect data" switch (off by default), so that nobody collects the Log unless they want to.
23. As a player who turned "Collect data" on, I want a Bosses | Log switch in the tab with the Log and its Export as before, so that I can still send Exports.
24. As a player, I want the Log kept when I turn collecting off (until Clear log), so that I don't lose an Export by accident.
25. As a player, I want the list and the paid times kept across reloads and logins, so that nothing is lost.

## Implementation Decisions

- **Boss** = one dungeon encounter, keyed by its `encounterID` from `ENCOUNTER_END` (`success == 1`); name = the encounter name; dungeon = `GetInstanceInfo()` name; only `instanceType == "party"`. First kill adds it (order = first seen). Per account in `LootBossDB.bosses[encounterID] = { name, dungeon, order, status = "yes" | "unknown" | "no", npcs = { [npcID] = true } }`.
- **Seed** (added when missing, never overwriting): Blackrock Depths ✓ — Fineous Darkvire 234, Lord Incendius 232, Bael'Gar 235, General Angerforge 236, Golem Lord Argelmach 237, Hurley Blackbreath 238, Phalanx 239, Ambassador Flamelash 242, Magmus 244, Emperor Dagran Thaurissan 2790 (in that order). The other BRD bosses are added by the next kills as ?.
- **A Real arrives** = `CURRENCY_DISPLAY_UPDATE` for currency **3469** with a positive change (the Emperor pays 2: one arrival). It is credited to one Boss: the Boss whose learned NPC IDs include the source NPC of the Real slot in the loot window open at that moment (NPC ID = the 6th field of `GetLootSourceInfo`'s `Creature-…` GUID); otherwise the most recently killed Boss in the current instance that has not Paid Today. Crediting sets status ✓ (also from ✗), records that source NPC ID for the Boss, and stores the time as Paid Today.
- **Paid Today** is LootBoss's own record (not the game's hidden quest flags): `LootBossDB.paid[character][encounterID] = time()`; today = `paidAt >= time() + C_DateAndTime.GetSecondsUntilDailyReset() - 86400`. Character = first name + surname (`Game.Character()`). Known gap (accepted): a Real looted while LootBoss is off is not recorded.
- **Reminder** for a killed Boss with status ✓ or ? that has not Paid Today, in a party instance, while the Reminder switch is on: **Hint** at `PLAYER_REGEN_ENABLED` after the kill (or at once when already out of combat): chat line "<Boss> killed – [Tarnished Undermine Real] not looted yet." plus a banner top-centre that stays until its Bosses join the Alert and has per Boss a line with "No Real" (marks ✗) and "x" (dismisses: no Alert for that kill; changed by the user after v0.2.0), no sound. **Alert** 30 s after the Hint if the Boss still has not paid: one movable window (position saved per account) listing every Boss pending this way with "No Real from this boss" per row and a Close button; plays a sound (a `SOUNDKIT` key the client has; guard it, see platform facts). A Boss leaves Hint/Alert when its Real arrives, on "No Real from this boss" (sets ✗), on Close (pending kills dropped) or by itself **90 s after its Alert** without any of these (the same as Close: no further reminder for that kill). The Alert hides when empty. No reminder on the next boss pull or when leaving the instance; pending kills do not survive a reload. No target button (dropped in the grilling).
- **Module Tab**: top row = "Reminder" switch (default on), "Collect data" switch (default off), and — only while collecting is on — a Bosses | Log switch (last choice per account). Bosses view: dungeon headers with "N / M Reals today" (M = ✓ bosses of that dungeon), rows Boss | Real pill (✓/?/✗; click toggles ✗ ↔ the status before) | Today ("looted HH:MM" / "open" for ✓ and ? / "–" for ✗), mouse-wheel scroll. Log view = today's v0.1 tab (status, Select all, Refresh, Clear log, note box, Export).
- **Collecting**: `LootBossDB.collect` (default false). Off: no Log Lines are added (events still drive the Bosses and the Reminder); the Log stays until Clear log. `/lootboss note` still works only while collecting. Log cap 3000 → 1500.
- **Minimap Button tooltip**: "Reals today: N" and, inside a dungeon, its bosses still open today.
- UI texts in English. Chat prefix and accent stay (mint `#5FD38D`).

## Testing Decisions

- Good tests check outside behaviour: what the pure Boss Book answers for a sequence of kills and Reals, and what the tab, Hint and Alert show in the smoke test, not internals.
- **Seam 1 – pure Core (test-first, `/tdd`)**: a Boss Book (adding on kill, seed without overwriting, crediting a Real by NPC ID or to the last unpaid kill, status rules incl. ✗ → ✓, toggle ✗, Paid Today against a reset time, per-dungeon counts and order) and a Reminder state (pending kills, Hint on out-of-combat, Alert after 30 s, removal on Real / No Real / Close, nothing for ✗ / paid / non-party / switch off). Time passed in, no client calls. Prior art: LootBoss `tests/core_spec.lua`, NeedyGreedy `BoardTiming`.
- **Seam 2 – the Module's smoke test**: a BRD kill with and without looting through the stubbed client (timers run by hand), the tab's list, the switches and their memory across a reload, the Alert's buttons, collecting on/off. Prior art: LootBoss `tests/smoke.lua`.

## Out of Scope

- Raid bosses, world bosses, rares; any loot other than the Real.
- Reading the game's hidden quest flags for Paid Today.
- Targeting the boss (no secure target button).
- Other characters' Paid Today in the list (only the logged-in one).
- Sharing the Boss list with other players.

## Further Notes

- On Forever the dead target's name and GUID are secret inside instances (no `CanLootUnit`), but loot source GUIDs are readable (Findings 3).
- 9 of 19 BRD bosses paid nothing on 2026-12-06; whether they never pay or had paid earlier that day is unknown: they start as ? and the player marks them ✗ once sure.
