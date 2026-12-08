# 05: The fixed Zone List

**What to build:** A pure data module (e.g. `Core/ZoneList.lua`) with every Classic Era zone (Eastern Kingdoms, Kalimdor, incl. capitals), dungeon, raid and battleground: kind (zone/instance), group (Eastern Kingdoms / Kalimdor / Dungeons / Raids / Battlegrounds), uiMapID (zones, Classic numbering 14xx as already used for Desert) or instance ID (instances), enUS and deDE names. Presets (Desert, Undead Area, Plaguelands) use its entries instead of their own tables. A search helper (case-insensitive, either language, substring) for the picker. Rules: `../spec.md` (Q9, Q10).

**Blocked by:** 04

**Status:** resolved

- [x] Tests: no duplicate IDs, every entry has both names and a group, search finds by enUS and deDE substring, Presets resolve to list entries.
- [x] IDs marked unverified on Forever in the SPEC; note which ones you are unsure of.
- [x] GLOSSARY: Zone List. Tests green.

## Comments

### 2026-12-07 – done (BetaCarrot 2.1.0)

**Files:** new `Core/ZoneList.lua` (75 entries: Eastern Kingdoms 25, Kalimdor 21 incl. the six capitals, Dungeons 19, Raids 7, Battlegrounds 3; `GROUPS`, `ENTRIES`, `Get`, `GroupOf`, `Search`, `Describe`); `Core/Situations.lua` (Desert, Undead Area and `PLAGUELANDS` take their Places from the Zone List); `Core/Conditions.lua` (`EntryFromWorld` prefers an ID match over an earlier name match); `Main.lua` (`/carrot debug` prints "Zone List: …"); TOC (ZoneList.lua after Conditions.lua, 2.1.0). Tests: new `tests/zonelist_spec.lua` (entries complete with kind, ID, both names and a group; no doubled ID or name; group counts and spot checks; search by enUS / deDE / ID substring, any case, umlauts, no patterns, blank = all; Presets and Plaguelands are list entries; typed names / numbers and "Add current zone" tick list entries; ID before name; the debug line), `tests/harness.lua`, `tests/run.lua`, `tests/smoke.lua` (debug line). Docs: GLOSSARY (Zone List), SPEC (extension "the Zone List (2.1.0)" with the unsure names, debug line, Presets note), README (layout, debug).

**Decisions:**
- Entries are plain Place entries (`kind`, `mapID` | `instanceID`, `names`); the group is not stored in them but looked up by kind + ID (`ZoneList.GroupOf`), so a Place saved in a character's Situations carries no list structure and a saved copy still has its group.
- `names = { enUS, deDE, other spellings... }`: the extra spellings are kept as names, so either form matches as fallback, is found by the search and ticks the entry when typed ("Das Brachland" from the 1.3.0 Desert list stays).
- `ZoneList.Search(text)` returns groups `{ key, name, entries }` in picker order, only groups with hits (as in the prototype); it also matches the ID as a substring ("search box (enUS, deDE and ID)"), plain `find`, no patterns.
- `Conditions.EntryFromText` / `EntryFromWorld` keep `places` as a parameter (no default to the Zone List); ticket 06 passes `ZoneList.ENTRIES`.
- Review fix: "Add current zone" took the first entry matching by ID **or** name; it now takes the entry whose ID matches first (relevant once the whole list is searched and an ID on Forever differs).
- Added the debug line (not asked for in the ticket) because every ID is unverified: it shows at once whether an ID matches or the list only knows the place by name.

**Unsure (marked UNSURE in the code, listed in the SPEC):** The Hinterlands deDE "Das Hinterland" / "Hinterland"; Ragefire Chasm deDE "Flammenschlund" / "Der Flammenschlund"; Scarlet Monastery deDE "Das Scharlachrote Kloster" / "Scharlachrotes Kloster"; Sunken Temple zone text maybe "The Temple of Atal'Hakkar" / "Der Tempel von Atal'Hakkar"; Temple of Ahn'Qiraj zone text maybe "Ahn'Qiraj Temple". All IDs are Classic Era numbering, unverified on Forever. Not in the list: Deeprun Tram, arenas, continents, subzones.

**Review (`/code-review`, high):** fixed – ID-before-name in `EntryFromWorld` (pre-existing), SPEC and GLOSSARY entries, Hinterlands deDE article, assert messages for a missing Preset entry.

**Tests:** `test.ps1` all green (BetaCarrot 116 + smoke). `install.ps1` run 2026-12-07.

**In-game check (user):** nothing visible changes in the tab. `/carrot debug` has a new line "Zone List: …". Please run it in a few places and note the line: Tanaris (expect "Tanaris, map ID 1446 matches"), a capital (e.g. Stormwind 1453 / Orgrimmar 1454), a dungeon (e.g. Stratholme 329 or Deadmines 36), a battleground (WSG 489 / AB 529 / AV 30), and if you get there: The Hinterlands, Ragefire Chasm, Scarlet Monastery, Sunken Temple (the zone text decides the unsure names). "by name only (list …, game …)" means the ID on Forever differs, please send it; "not listed" means a place the list does not know. Desert / Undead Area should behave exactly as in 2.0.0.
