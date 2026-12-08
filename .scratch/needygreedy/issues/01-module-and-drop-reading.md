# 01: Module and Drop reading (`/ng debug`)

**What to build:** NeedyGreedy exists as a Module: it shows in the Overview with its gold accent, registers an (empty for now) Module Tab, and `/ng` opens the Hub on it. The Module reads the game's loot history into **Drops** (see the spec's Drop model: Picks grouped Need → Greed → Pass → Waiting, ordered by Roll, Winner or All Passed, finished flag, secret values as "?", a Drop key that keeps two copies of one item apart, boss and zone when known). `/ng debug` prints which loot history functions and events the client has, and every Drop the game currently reports as NeedyGreedy reads it, including its key, boss and zone, so the platform facts can be checked in game before anything builds on them.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] New Module AddOn with the TOC the spec names (gold `[NeedyGreedy]` Title, depends on the Core only, account-wide `NeedyGreedyDB`, Omny Group/Category/Icon); the repo's TOC check, install and test scripts cover it.
- [x] Registers with the Core (key/name "NeedyGreedy", gold accent, Module Tab builder with a placeholder page, no Minimap Button tooltip section); shows in the Overview.
- [x] `/ng` opens the Hub on the NeedyGreedy tab.
- [x] Pure, test-first Drop model: game drop → Drop with the Pick mapping (both Need states → Need, Greed and Transmog → Greed, Pass → Pass, no roll → Waiting), ordering, Winner / All Passed, finished flag, secret values → "?", Drop key.
- [x] All loot history and roll calls and events sit behind one guarded adapter (missing functions, unknown events and secret values never error).
- [x] `/ng debug` prints the API it found and each current Drop as read.
- [x] Smoke test loads Core + NeedyGreedy against a stubbed WoW API with a fake loot history and drives `/ng` and `/ng debug`.
- [x] Root README/SPEC mention the new Module where they list Modules.

## Comments

**2026-12-05, implementation (commits 10ab4dc + review fixes):**

- Built: `OmnyForever_NeedyGreedy` (TOC, `UI/Style.lua` gold, placeholder `UI/Tab.lua`, `Main.lua` with `NeedyGreedyDB` at login, `/ng`, `/ng debug`), `Core/Drop.lua` (pure, 17 tests: `Drop.Read`, `Drop.ReadEncounter`), `Adapter/LootHistory.lua` (every `C_LootHistory` / roll call through `pcall`, events registered only if `C_EventUtils.IsEventValid` says so and then under `pcall`, secret values via `issecretvalue`), `tests/smoke.lua` (Core + Module against a fake loot history, a client that errors on unknown events, secret values, a missing `C_LootHistory`). `tests/tocs.lua`, README and root SPEC list the new Module; install/test scripts pick it up by its TOC. Core untouched.
- Decisions (recorded in the Module SPEC): a secret or unknown Pick goes into a fifth group `?` after Waiting; Drop key `encounterID:lootListID:itemID` with `#2`, `#3` for further copies under one loot list entry (by list order); `lootListID` or Forever's `lootListKey`; zone = where the player is when the Drop is read (instance name inside, zone text outside); Transmog → Greed; without `Enum.EncounterLootDropRollState` the retail values (NeedMainSpec 0, NeedOffSpec 1, Transmog 2, Greed 3, NoRoll 4, Pass 5) are used.
- `/ng debug` prints more than asked, on purpose for the in-game check: the field names the game sends (encounter, drop, roll info), each event's count and last arguments since load, and the Drops the player may roll on (rollID, item link, time left).
- **To look at in game** (run `/ng debug` in a group-loot dungeon, during and after a roll, and again after a `/reload`):
  1. which functions exist (modern vs. classic `C_LootHistory`), and which events say `registered`;
  2. `Encounter fields` / `Drop fields` / `Roll info fields`: is it `lootListID` or `lootListKey`, does the encounter have `encounterName` (boss) and anything zone-like, are `winner`/`allPassed`/`isWinner` there;
  3. the Pick states (`Enum.EncounterLootDropRollState` values) and that Need/Greed/Pass/Waiting land right;
  4. `LOOT_HISTORY_UPDATE_DROP` count: once per Pick plus once when finished?
  5. Drop keys before and after `/reload` the same (also with two copies of one item: does `#2` stay on the same copy?);
  6. any `?` (secret values) in names, Picks, Rolls or keys;
  7. the Overview shows NeedyGreedy in gold and `/ng` opens its tab.
