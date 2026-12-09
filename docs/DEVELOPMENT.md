# Omny Forever: development

A family of WoW Forever AddOns: the **Core** `OmnyForever` and the **Modules** `OmnyForever_BetaCarrot`, `OmnyForever_UwUnravelator`, `OmnyForever_NeedyGreedy`, `OmnyForever_Arcade`, `OmnyForever_LootBoss`, `OmnyForever_GoldDigger` and `OmnyForever_LockedOut`, shown together under "Omny Forever" (the candle-and-infinity logo as icon) in the AddOn list. Terms: [GLOSSARY.md](../GLOSSARY.md) and [GLOSSARY-MAP.md](../GLOSSARY-MAP.md); spec and plan: [docs/SPEC.md](SPEC.md), [docs/PLAN.md](PLAN.md).

## Layout
- `OmnyForever/` – Core: the Hub (`/omny`, `/omny debug`) with the Overview, the Minimap Button, and the global `OmnyForever` table Modules use: `Printer(name, hex)` (a Module's chat print), the shared flat dark Style (`Style`, `NewStyle(overrides)` for a Module's accent), `RegisterModule{ key, name, accent, tab?, tooltip? }`, `Modules()`, `OpenHub(key)`, `ToggleHub()` (details: [docs/SPEC.md](SPEC.md#core-api-global-omnyforever)).
  - `Core.lua` (global table, registration), `Logic/Status.lua` (pure: Overview status), `Adapter/AddOns.lua` (client AddOn list: `C_AddOns.*` or the old globals), `UI/` (Style, Hub, Overview, Minimap Button), `Main.lua` (`OmnyForeverDB`, `/omny`).
- `OmnyForever_BetaCarrot/`, `OmnyForever_UwUnravelator/` – Modules (own GLOSSARY, docs, tests), imported with their history via `git subtree`. Each has a Module Tab in the Hub (`UI/Tab.lua`); BetaCarrot also a section in the Minimap Button tooltip.
- `OmnyForever_NeedyGreedy/` – Module (own GLOSSARY, docs, tests), new: shows who picked what for each Drop the group rolls on: the Board opens by itself during a roll, every finished Drop goes into the History (per account), the Module Tab lists it by boss kill and holds the close delay, Preview and Clear History (`/ng`, `/ng debug`).
  - `Core/` (pure: `Drop.lua`, `BoardTiming.lua`, `History.lua`), `Adapter/` (`LootHistory.lua`, `Game.lua`: every client call guarded), `UI/` (Style, Card, Board, Tab), `Main.lua` (`NeedyGreedyDB`, events, `/ng`). Spec: `OmnyForever_NeedyGreedy/docs/SPEC.md`; tickets: `.scratch/needygreedy/`.
- `OmnyForever_Arcade/` – Module (own GLOSSARY, docs, tests), new: the Class Duel, a 1v1 card duel against other players with Omny Arcade over whispers, or Practice vs Bot; Stats per account (`/oa`, `/oa duel [name]`, `/oa practice`, `/oa ping`, `/oa debug`).
  - `Core/` (pure: `Rules.lua`, `Bot.lua`, `Hash.lua`, `Protocol.lua`, `Session.lua`, `Practice.lua`, `Stats.lua`, `Lobby.lua`), `Adapter/` (`Comm.lua`: AddOn messages, `Game.lua`), `UI/` (Style, Card, Duel window, Popup, Tab), `Main.lua` (`OmnyArcadeDB`, events, `/oa`). Spec: `OmnyForever_Arcade/docs/SPEC.md`.
- `OmnyForever_LootBoss/` – Module (own GLOSSARY, docs, tests): reminds the player to loot the daily Real after a dungeon boss kill (the Reminder: a Hint in chat and a banner (dismissable, until the Alert) once out of combat, an Alert window with a sound 30 s later; "Reminder" switch in the tab, on by default); learns the dungeon Bosses from kills and Reals (the Boss Book, per account; the Bosses of Blackrock Depths and Stratholme are seeded from the Exports) and lists them in the Module Tab with their Real Status and whether they have Paid Today, per dungeon collapsible with a click on its header (the dungeon the player is in expands by itself); the Minimap Button tooltip shows the Reals today and the open Bosses of the current dungeon. Only with "Collect data" switched on in the tab (off by default) it logs boss kills, loot windows, loot messages, Reals and Quest Flags into the Log (v0.1, newest 1500 Lines), shown as the Export in the tab's Log view (`/lootboss`, `/lootboss note <text>`).
  - `Core/` (pure: `Text.lua`, `Log.lua`, `Flags.lua`, `BossBook.lua`, `Reminder.lua`, `Fold.lua`), `Adapter/Game.lua` (every client call guarded), `UI/` (Style, BossList, Hint, Alert, Tab), `Main.lua` (`LootBossDB`, events, `/lootboss`). Spec: `OmnyForever_LootBoss/docs/SPEC.md`; tickets: `.scratch/lootboss/`.
- `OmnyForever_GoldDigger/` – Module (own GLOSSARY, docs, tests), new: measures what farming earns. A Session the player starts, pauses and stops by hand (one per character, kept per account, paused by a logout); while it exists the Session window shows its running time, Haul (this far the looted money) and Rate (`/gd`, `/gd start|pause|resume|stop`, `/gd debug`).
  - `Core/` (pure: `Session.lua`, `Sessions.lua`, `MoneyText.lua`, `Format.lua`), `Adapter/Game.lua` (every client call guarded), `UI/` (Style, SessionWindow, Tab), `Main.lua` (`GoldDiggerDB`, events, `/gd`). Spec: `OmnyForever_GoldDigger/docs/SPEC.md`; tickets: `.scratch/golddigger/`.
- `OmnyForever_LockedOut/` – Module (own GLOSSARY, tests), new: counts the new instances a character enters as Entries against the hourly Limit of 5 (per character, kept per account across reloads and restarts; walking back into the same instance is the same Entry, a reset or 30 minutes away make it new, battlegrounds do not count). So far a placeholder Module Tab with the count (`/lo`, `/lo debug`).
  - `Core/` (pure: `Entries.lua` the Entry store and the counting rule, `Messages.lua` the game's reset and refusal messages), `Adapter/Game.lua` (every client call guarded), `UI/` (Style, Tab), `Main.lua` (`LockedOutDB`, events, `/lo`). Spec: `.scratch/lockedout/spec.md`; tickets: `.scratch/lockedout/issues/`.
- `tests/tocs.lua` – checks the TOCs of the Core and every Module against the spec.

## Tests (Lua 5.1 / LuaJIT)
    powershell -ExecutionPolicy Bypass -File test.ps1

Runs the TOC check and, for the Core and each Module, `tests/run.lua` (pure Lua, test-first) and `tests/smoke.lua` (whole AddOn against a stubbed WoW API). LuaJIT path is a parameter (`-LuaJIT`).

## Install
    powershell -ExecutionPolicy Bypass -File install.ps1

Copies the Core and every Module folder (only `.toc`, `.lua` and code folders) to `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\` and deletes the old stand-alone `BetaCarrot` and `UwUnravelator` folders there.

## Package
    powershell -ExecutionPolicy Bypass -File package.ps1 -Version v0.9.0-beta1

Builds `.release/OmnyForever-<version>.zip` the way the release does and checks it holds only AddOn files. The real release: push a `v*` tag, `.github/workflows/release.yml` runs the tests and the [BigWigsMods packager](https://github.com/BigWigsMods/packager) (`.pkgmeta`) uploads the ZIP to CurseForge (secret `CF_API_KEY`; project ID in `OmnyForever/OmnyForever.toc` as `## X-Curse-Project-ID`). A tag with `beta` or `alpha` in its name is uploaded as such. The Module versions in the TOCs are independent of the suite tag. Add the release's notes to `CHANGELOG.md` first.
