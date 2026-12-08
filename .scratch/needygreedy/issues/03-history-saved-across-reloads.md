# 03: History is saved across reloads

**What to build:** Every finished Drop (Winner or All Passed), whether or not the player could roll on it, is stored once in the **History** in `NeedyGreedyDB` (account-wide): item link, time, zone/instance, boss when known, the seeing character (name-realm), every player with class, Pick and Roll, and the Winner (none for All Passed). Values the game hides are not stored. The same Drop is never stored twice (repeated updates, reloads); two copies of one item stay two Drops. At login/reload the Module reads the game's loot history once and adds finished Drops it does not have yet. The stored format carries a version for later migrations. No size limit.

**Blocked by:** 01

**Status:** resolved

- [x] Pure, test-first History store: add when finished, dedupe by the Drop key, two copies stay two, catch-up merge, clear, versioned format.
- [x] Wired to the loot history events and to login/reload (catch-up).
- [x] Smoke test: finishing Drops through the fake loot history stores them once with all fields; repeated updates add nothing; a simulated reload with a Drop finished in between adds exactly that Drop; secret values are not stored.

## Comments

**2026-12-05, implementation (commit listed in the final hand-back):**

- Built: `Core/History.lua` (pure, test-first, 20 tests in `tests/history_spec.lua`): `History.Open(NeedyGreedyDB)`, `:Read(drops, { now, character })`, `:FreshLogin(drops)`, `:Clear()`, `:Drops()`. `Core/Drop.lua` now also gives each Drop `encounterID` and `encounterStart` (the encounter's `startTime`), 1 more test. `Adapter/Game.lua`: `Game.Time()` (`time()`) and `Game.Character()` ("Name-Realm"), guarded. `Main.lua`: opens the History at `PLAYER_LOGIN` (that first read is the catch-up), feeds it from the same `refresh()` as the Board with the same Drops, calls `FreshLogin` on `PLAYER_ENTERING_WORLD` with `isInitialLogin`; `/ng debug` prints the History's size and last Drop. Smoke test: History at login, through all Board scenarios (a Drop the player may not roll on is stored too), a simulated `/reload` (AddOns loaded again over a copy of `NeedyGreedyDB`) with a Drop finished in between and the player elsewhere, another reload, a fresh login. Board untouched; Core and other Modules untouched.
- Decisions (recorded in the Module SPEC, History section): stored format version 1 (fields listed there); identity = Drop key + `@startTime` of its encounter, which names a boss kill for good; without a start time the key alone, forgotten when the loot history shows the Drop is gone (non-empty read without it, or empty at a fresh login); Clear keeps the identities; a Drop takes the zone of an already stored Drop of the same boss kill (handles 01's zone point for reload / leaving the instance); `time` = when stored. The code review (Spec axis) found that key-only dedupe loses a repeat kill after an empty loot history and duplicates after a partial read or a late loot history at login: the start time fixes all three where the game gives it.
- **For 04 (Module Tab):** group by boss kill with `encounterID` + `encounterStart` (fallback: `boss`/`zone` + `time` window, and `character`); the stored players are flat with `pick`, so regroup them by `ns.Drop.PICKS` for the compact cards; fields may be missing (hidden values) → show `?`. `App.history:Clear()` is the Clear History action. `NeedyGreedyDB.seen` grows with the History (one small entry per Drop with a start time) and is not cleared by Clear History: fine without a size limit, revisit if one comes.
- **To look at in game** (group-loot dungeon; `/ng debug` and the SavedVariables file `WTF/Account/<account>/SavedVariables/NeedyGreedyDB.lua` after a logout):
  1. `Encounter fields` in `/ng debug`: is there a `startTime`, and does it stay the same across `/reload` and relog (the stored `encounterStart`)? Without it the History falls back to the key and the 01 key-stability point decides.
  2. After a roll: `History = N Drops stored` goes up once per finished Drop (also for Drops you could not roll on), never twice with more Picks/updates.
  3. `/reload` during a running roll, let it finish, `/ng debug`: the Drop is added exactly once, with the instance as zone.
  4. Two copies of one item: two stored Drops with their own Winners.
  5. Log out and in: is the game's loot history empty right after login (`Drops = none`)? If it is kept instead, check nothing is stored twice.
  6. In the SavedVariables file: `version = 1`, `character` = "Name-Realm", players with class/pick/roll, no `?` values.
