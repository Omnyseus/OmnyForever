# BetaCarrot

WoW Forever AddOn that equips the right gear for the active **Situations** (see `GLOSSARY.md`, spec in `docs/SPEC.md`):
Carrot on a Stick while Mounted, The Desert Rose while mounted in desert zones, fishing gear while a fishing pole is in hand, gathering gear on mouseover of ore/herbs/skinnable corpses, Battleground / Undead Area / Raid / Dungeon gear, and an Open World base that follows manual changes (Adopting). Since 2.0.0 every Situation is data: Conditions built from five Building Blocks (Mounted, Instance Type, Place, Fishing Pole, Gathering); the Situations above are Presets. Since 2.2.0 the tab edits their Conditions (Gear and Conditions sub-views, a zone picker with the Zone List, Add current zone and typed names or numbers). Since 2.3.0 the player creates, renames and deletes Situations and adds deleted Presets back ("+ New", "+ Preset", Rename, Delete). Since 2.4.0 an item swapped in by hand while another Situation decides the slot stays until that Situation stops deciding it (Hand Override, `/carrot reset`).

## Layout
- `Core/` – pure Lua, no WoW API: `Slots` (Equipment Slots), `Conditions` (the five Building Blocks, the Place rule, Place entries from input), `ZoneList` (the Zone List: every Classic Era zone, dungeon, raid and battleground with IDs and enUS / deDE names, its search), `Situations` (the Presets, detection in Priority order, tooltip keywords), `Engine` (resolved Assignment → plan, Pending Swap, one-time notices, Adopting, Hand Override, Paused, the Fishing Pole rule), `Settings` (defaults, migration to version 4, editing an Assignment, Situations and their Conditions, the player's Priority order), `TooltipSection` (lines of its section in the Omny Minimap Button tooltip), `Editor` (what the tab, the Conditions editor and the zone picker show: the generated hint, Place chips, the picker's rows and messages, the Delete question, the "+ Preset" label).
- `Adapter/WoW.lua` – thin WoW API adapter: snapshot, actions, item lists, gathering tooltip watcher.
- `UI/` – `Tab.lua` (the BetaCarrot Module Tab in the Omny Forever Hub: the scrolling Situation list with "+ New" and "+ Preset" below it, the heading with Up / Down, inline Rename and Delete (a confirm popup), the generated hint, the sub-views Gear and Conditions, the **Paused** switch in the footer), `Conditions.lua` (the Conditions editor: all five Building Blocks with Ignore / Is / Is not and their values), `ZonePicker.lua` (the zone picker window: search, groups, Add current zone, typed names and numbers), `Tooltip.lua` (its section in the Omny Minimap Button tooltip), `PendingNotice.lua`; `Style.lua` is the Omny Forever Core's Style in BetaCarrot's orange plus the item square. `Main.lua` – events, registration with the Core, `/carrot` (opens the Hub on the BetaCarrot tab), `/carrot on|off` (resume/pause), `/carrot reset` (drop Hand Overrides), `/carrot debug` (also says whether the Zone List knows the place by its ID or only by its name).

A **Module** of Omny Forever (folder `OmnyForever_BetaCarrot`, needs the Core `OmnyForever`), see the repo root's `README.md`.

## Tests (Lua 5.1 / LuaJIT), from this folder
    luajit tests/run.lua     # core, test-first
    luajit tests/smoke.lua   # whole AddOn (after the Omny Core) against a stubbed WoW API (1.60: item API under C_Item)

Everything at once (Core and all Modules): `test.ps1` at the repo root.

## Install
From the repo root: `powershell -ExecutionPolicy Bypass -File install.ps1`
