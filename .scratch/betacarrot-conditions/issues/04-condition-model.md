# 04: Situations from Conditions – the pure model, Presets and migration

**What to build:** Pure Lua, test-first (`/mattpocock-skills:tdd`). Situations become data: key, name, Conditions (AND), each Condition = building block + values (OR) + `not`. Building blocks: Mounted, Instance Type {OpenWorld, Dungeon, Raid, Battleground}, Place {entries}, Fishing Pole, Gathering {Mining, Herbalism, Skinning} (with the Gathering Hold). Place entries: zone (uiMapID + names), instance (instance ID + names), typed name (zone or subzone, case-insensitive), typed number (uiMapID or instance ID). Place rule: inside an instance only instance entries match, outside only zone entries (typed names: subzone/zone name outside; instance name inside). Today's Situations become Presets with today's Conditions (Desert with its zone list and Zul'Farrak; Undead Area with Stratholme, Scholomance, Naxxramas). Fishing-pole rule bound to the Fishing Pole block. Open World fixed. Settings: create (top of Priority), rename, delete, reset to Preset, re-add Preset; DB version 4 migration (Assignments + order kept, Plaguelands switch → two Places in Undead Area when it was on, switch removed). `world` gains `subZoneText`. `/carrot debug` prints map ID, instance ID, zone, subzone. No UI beyond removing the Plaguelands switch from the footer (replacement UI is 06). Rules: `../spec.md` (Q4–Q8, Q11–Q14, Q17, Q18).

**Blocked by:** 03 (approved prototype may refine the model), 01

**Status:** resolved

- [x] Behaviour tests: each block, AND/OR/not, Place rule (Uldaman not Badlands, Stratholme not Plaguelands, subzone names, numbers), Presets reproduce today's detection for the same `world` (table-driven against the old rules), Fishing rule on a custom Situation, migration v3 → v4 (with and without Plaguelands, custom order kept), create/rename/delete/reset/re-add, Open World untouchable.
- [x] Engine unchanged except where the Fishing rule moved.
- [x] GLOSSARY: Condition, building block term, Preset, Place (and remove the Plaguelands switch). SPEC extension section. Version 2.0.0.
- [x] Tests green, `install.ps1` run; in-game check noted (nothing visible changes except the switch is gone and the debug lines).

## Comments

### 2026-12-06 – from the approved prototype (ticket 03)

- **One Condition per building block** (spec Q20): the model keeps at most one Condition of each block; the Settings API sets or clears a block's Condition (block, `not`, values) instead of adding / removing by index. Ticket 06's grid maps Ignore / Is / Is not onto it.
- A Condition **without values** (Instance Type, Gathering or Place empty) never holds (the Situation stays inactive); test it.
- Settings for the UI: "+ New" names "New Situation" (numbered when taken) and puts it on top; rename rejects an empty or duplicate name (case-insensitive) and keeps the old one, max 28 characters; "Reset to Preset" resets only the Conditions; a re-added Preset gets its Preset Conditions, an empty Assignment and its Default Priority place; Priority Reset keeps own Situations on top in their order, the Presets in the default order below.
- Place entries: a typed name or number that is in the Zone List becomes that list entry; "Add current zone" ticks the list entry when the zone is in the list, otherwise a "current" entry (map ID, instance ID, zone name). (The Zone List itself is ticket 05; the lookup can go where it fits.)
- **Battleground's Priority place** (spec Q21): when Battleground is inserted into a saved order, and once in the v3 → v4 migration, it goes **directly above the higher of Desert and Mounted** (not blindly above Desert), so Mounted never wins in a battleground. Test with a custom order Mounted above Desert (from 1.4.0: Battleground between them → moved above Mounted) and with the default order (unchanged).
- The Plaguelands switch leaves the footer here; the **Paused** switch moves into its place (footer right) in ticket 06.

### 2026-12-07 – done (BetaCarrot 2.0.0)

**Files:** new `Core/Conditions.lua` (the five Building Blocks, the Place rule, `EntryFromText` / `EntryFromWorld`, `SameValue`, `Fold`); `Core/Situations.lua` (Presets as data, `Detect` over `settings.situations`, `Definition`, `KeepsFishingPole`, `Labels(keys, settings)`; `LABEL` and the fixed rules are gone); `Core/Settings.lua` (version 4 migration, order normalization with Q21, Create / Rename / Delete / SetCondition / IsPresetChanged / ResetConditions / DeletedPresets / AddPreset, ResetOrder with own Situations on top, orphaned Assignments dropped); `Core/Engine.lua` (only the Fishing rule: `KeepsFishingPole` instead of the key "Fishing"); `Core/TooltipSection.lua` (names from the settings); `Adapter/WoW.lua` (`subZoneText`); `Main.lua` (`/carrot debug` prints "Place: map ID …, instance ID …, zone …, subzone …"); `UI/Tab.lua` (Plaguelands switch removed, names from the settings, rows only for existing Situations, Fishing tooltip via the block); `UI/Tooltip.lua`; TOC (Conditions.lua, 2.0.0). Tests: new `tests/conditions_spec.lua` (old 1.4.1 rules copied as the oracle, 34 realistic worlds × Plaguelands on/off × default/changed order; blocks, AND/OR/not, empty values, Place rule, entries), `settings_spec.lua` (migration, Q21, Situation editing, review fixes), `situations_spec.lua` (Fishing rule on an own Situation), `smoke.lua`. Docs: GLOSSARY (Condition, Building Block, Place, Preset, Own Situation; Presets section; Plaguelands switch removed), SPEC (extension section "Situations from Conditions (2.0.0)", Storage, UI footer, debug), README.

**Decisions:**
- Term **Building Block** (not "Condition type"); field `negated` (not `not`, a Lua keyword); block keys `Mounted`, `InstanceType`, `Place`, `FishingPole`, `Gathering`; values `OpenWorld` / `Dungeon` / `Raid` / `Battleground` and `Mining` / `Herbalism` / `Skinning`.
- Storage `db.situations[key] = { name, preset?, conditions = { [block] = { negated, values? } } }`; Open World is not in it (fixed, always active, last). Own keys `Custom<n>` (n = highest + 1).
- "Inside an instance" = `instanceType` other than `none`/nil (an arena too, but it is no Instance Type value). Place entries carry their IDs and enUS/deDE names (fallback when the ID is unknown; ticket 05's Zone List can supply them). `current` entries are instance entries when taken inside one. Names compare case-insensitively with German umlauts folded.
- Deliberate difference from 1.4.1 (Q11): Zul'Farrak / Stratholme by bare zone text now need the game to report an instance; realistic worlds give the same result (table-driven test).
- `EntryFromText` / `EntryFromWorld` take the list to look up as a parameter, so ticket 05 passes the Zone List.
- Rename cuts to 28 characters (UTF-8 aware) instead of refusing; `SetCondition` drops doubled values; `IsPresetChanged` compares values as a multiset, Place entries by kind + ID.
- Only a missing `situations` table is migrated: an older version run in between (writes version 3 back) does not wipe the Situations; Assignments without a Situation are dropped at load. Q21's one-time Battleground move happens only on the real v3 → v4 migration.
- The tab still lists only the Presets (rows built from `Situations.ORDER`); own Situations get rows with ticket 06.

**Review (`/code-review`, high):** fixed – v4 data wiped after a downgrade round trip, duplicates hiding a Preset change, `DeleteSituation` removing Open World for a key missing from the order, deep-compare of Place entries, Fishing tooltip bound to the key, `Custom10` sorted before `Custom2`, docs/version.

**Tests:** `test.ps1` all green (BetaCarrot 106 + smoke). `install.ps1` run 2026-12-07.

**In-game check (user):** nothing visible changes except (1) the footer has no "Plaguelands count as Undead Area" switch any more, (2) `/carrot debug` prints a line "Place: map ID …, instance ID …, zone …, subzone …". Check that the Carrot still comes when mounting, the Desert Rose in Tanaris, Undead Area in Stratholme (and in the Plaguelands if the switch was on before), Battleground in WSG; if you had moved Mounted above Desert in 1.4.x, Battleground now stands directly above Mounted. Please note the map / instance IDs `/carrot debug` shows in Tanaris, a desert zone, Stratholme and a battleground (IDs unverified on Forever).
