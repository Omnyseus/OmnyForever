# Omny Forever – Spec

Grilled with the user 2026-12-04/05. Terms: [GLOSSARY.md](../GLOSSARY.md). Packaging decision: [ADR 0001](adr/0001-modules-as-separate-addons.md). UI text English.

## Goal

One home for the user's WoW Forever AddOns: a **Core** with a **Hub** window and one **Minimap Button**, the existing AddOns BetaCarrot and UwUnravelator and the new NeedyGreedy as **Modules** the player ticks on or off (for all characters: WoW Forever keeps no per-character enable state, see the Overview). More Modules may follow; the Core only grows when a Module actually needs something (no speculative services).

## Repository layout

New Git repo `D:\T3Code\WoWForever\OmnyForever`. BetaCarrot and UwUnravelator are imported with their history (`git subtree`); their old repos are frozen afterwards.

```
OmnyForever/                    repo root (GLOSSARY.md, GLOSSARY-MAP.md, docs/, install.ps1, test.ps1, tests/tocs.lua)
  OmnyForever/                  Core AddOn
  OmnyForever_BetaCarrot/       Module (own GLOSSARY.md, docs/, tests/)
  OmnyForever_UwUnravelator/    Module (own GLOSSARY.md, docs/, tests/)
  OmnyForever_NeedyGreedy/      Module (own GLOSSARY.md, docs/, tests/), added 2026-12-05
  OmnyForever_LockedOut/        Module (own GLOSSARY.md, tests/), added 2026-12-09
  OmnyForever_GoldDigger/       Module (own GLOSSARY.md, docs/, tests/), added 2026-12-09
  OmnyForever_DustBuster/       Module (own GLOSSARY.md, tests/), added 2026-12-10
```

`install.ps1` (root) copies the Core and every Module folder (without tests, docs, .git) into `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\` and **deletes the old `BetaCarrot` and `UwUnravelator` folders** there (printing that it did), so nothing runs twice. One command (`test.ps1`) runs the TOC check and the tests of the Core and all Modules (LuaJIT from the PATH, or `-LuaJIT <path>`).

## TOCs

All of them: `## Interface: 16001`, `## Group: OmnyForever`, `## Category: Omny Forever`, `## IconTexture: Interface\AddOns\OmnyForever\Media\Icon` (the logo, a 64x64 TGA in the Core folder; every Module needs the Core anyway).

| Folder | Title | Dependencies | SavedVariables |
|---|---|---|---|
| `OmnyForever` | `Omny Forever [Core]` | – | `OmnyForeverDB` (per account: minimap angle, Hub position) |
| `OmnyForever_BetaCarrot` | `Omny Forever [BetaCarrot]` | `OmnyForever` | `BetaCarrotDB` (per character, unchanged) |
| `OmnyForever_UwUnravelator` | `Omny Forever [UwUnravelator]` | `OmnyForever, AtlasLootClassic, Auctionator` | `UwUnravelatorDB` (per account, unchanged) |
| `OmnyForever_NeedyGreedy` | `Omny Forever [NeedyGreedy]` (gold `#FFD24A`) | `OmnyForever` | `NeedyGreedyDB` (per account: History, Board position, close delay) |
| `OmnyForever_Arcade` | `Omny Forever [Arcade] (experimental)` (violet `#B98CF5`, the suffix grey `#808080`) | `OmnyForever` | `OmnyArcadeDB` (per account: settings, Stats, window positions) |
| `OmnyForever_GoldDigger` | `Omny Forever [GoldDigger]` (lime `#B8E04A`) | `OmnyForever` (optional: `Auctionator`) | `GoldDiggerDB` (per account: the current Session per character, the saved Sessions, the Session window's position, the Ledger) |
| `OmnyForever_DustBuster` | `Omny Forever [DustBuster]` (violet `#A335EE`) | `OmnyForever` (optional: `Auctionator`) | `DustBusterDB` (per account: the Enchanters, the Disenchants, the settings) |
| `OmnyForever_LockedOut` | `Omny Forever [LockedOut]` (coral red `#F25F5C`) | `OmnyForever` | `LockedOutDB` (per account: the Entries of every character) |
| `OmnyForever_LootBoss` | `Omny Forever [LootBoss]` (mint `#5FD38D`) | `OmnyForever` | `LootBossDB` (per account: the Boss Book, Paid Today per character, the Reminder and Collect data switches, the Alert's position, the Log, last Quest Flags per character) |

The bracket in each Title is coloured in that AddOn's accent. No `LoadOnDemand`. No migration of old settings (the user sets things up again).

## Core

- Global `OmnyForever` table (Modules cannot share the addon namespace). Holds the shared **Style** (flat dark UI blocks, formerly duplicated in both AddOns): `OmnyForever.Style` in the Omny accent, `OmnyForever.NewStyle(overrides)` for a Module's accent and extra colours; `OmnyForever.Printer(name, hex)`, which returns a Module's print with its own chat prefix; and Module registration.
- A **Loaded Module** registers itself with: key, display name, accent colour, a builder for its **Module Tab**, and optionally a tooltip section for the **Minimap Button**. The Core knows nothing else about a Module.
- Modules keep their own chat prefix and accent (BetaCarrot orange, UwUnravelator pink, NeedyGreedy gold).

### Core API (global `OmnyForever`)

| Call | What it does |
|---|---|
| `OmnyForever.Printer(name, hex)` | Returns a Module's chat print (`"<name>: text"`, name in `hex`). |
| `OmnyForever.Style`, `OmnyForever.NewStyle(overrides)` | Shared flat dark UI blocks (`Fill`, `Border`, `Text`, `Button`, `Switch`, `Check`, `Icon`, `Coins`, …) in the Omny accent or a Module's. |
| `OmnyForever.RegisterModule{ key, name, accent, tab?, tooltip? }` | Called once by a Loaded Module at load. `key` = folder name without `OmnyForever_`; `accent` = `{ r, g, b }`. `tab(page)` builds the Module Tab into an empty frame below the tab row, once, the first time the tab is shown (no `tab` = no Module Tab). `tooltip(GameTooltip)` adds the Module's lines to the Minimap Button tooltip; the Core writes the heading (the Module's name in its accent). A key registered twice or a missing key/name/accent is an error. |
| `OmnyForever.Modules()` | The registered Modules in registration order (a copy). |
| `OmnyForever.PAGE_W`, `OmnyForever.PAGE_H` | The size of a Module Tab's page: 838×489 (the 840×560 Hub minus its 1 px border, the 40 px title bar and the 30 px tab row). Module Tabs read it instead of hard-coding a size. |
| `OmnyForever.PageArea(page, w, h)` | A `w`×`h` frame centred on a Module Tab's page, for a Module Tab whose layout is built for a smaller page (the 598×333 of the old 600×404 Hub). Unused since 2026-12-06 (all five Module Tabs fill the page); kept for a Module that may need it. |
| `OmnyForever.OpenHub(key)` | Opens the Hub on Module `key`'s tab (`nil`/unknown: the Overview). |
| `OmnyForever.ToggleHub()` | Shows the Hub on the tab it last showed, or hides it (the Minimap Button click). |

`OmnyForeverDB` (per account): `minimap.angle` (degrees, default 225), `hub = { point, relPoint, x, y }`. When the Hub is built, the saved position is clamped so the whole Hub lies on screen (pure `Logic/Position.lua`, tested; a position saved for the old 600×404 Hub must not push the bigger one off screen). The saved value itself changes only when the Hub is dragged.

### Look (winter / snowman)

- Icon: the logo (red candle through an ice-blue infinity), `Interface\AddOns\OmnyForever\Media\Icon`, used for the Minimap Button, the AddOn list and the Hub title.
- Omny accent: ice blue `#8CD3F5`; the dark flat base gets a slightly cooler (bluish) tint; text snow white; the title "Omny Forever" in ice blue.
- The Hub's background is opaque (the base `bg` colour at full alpha; Core 0.3.1): names and nameplates of the world behind it do not show through the pages. Other windows keep `bg` as it is (0.97).

### Hub

- `/omny` opens the Hub on the **Overview**. Tabs along the top: `Overview`, then one **Module Tab** per Loaded Module that registered a tab builder. Size 840×560 since 2026-12-06 (was 600×404, BetaCarrot's old window plus a tab row; grown for BetaCarrot's Conditions editor, see `.scratch/betacarrot-conditions/`); the page below the tab row is 838×489, published as `OmnyForever.PAGE_W`/`PAGE_H`. Position is remembered (and kept on screen). `/omny debug` prints which AddOn APIs the client has (`C_AddOns.*` or the old globals, and which argument order `C_AddOns.GetAddOnEnableState` takes on this client; the adapter finds it by asking for the running Core) and their raw answers for the Modules and their requirements.
- **Overview**: every Module of the group (all installed AddOns in Group `OmnyForever`, or named `OmnyForever_*` if the client does not report the Group; not only loaded ones) with its name in its accent (registered, else from the coloured bracket of its TOC Title), description (TOC Notes) and status: **Loaded**, **Disabled**, **Unavailable** (naming what blocks it: "missing: Auctionator" for a requirement that is not installed, "unticked: Auctionator" for one that is unticked, "cannot load: Auctionator (out of date)" for a ticked one that cannot load itself, or the client's own reason such as "out of date"; a requirement that is not running counts as unticked). Each status is the state since the last reload: Loaded = running; Unavailable = not running, ticked and blocked; Disabled = not running and unticked (by enable state or the client's load reason) or nothing blocks it. The tick shows Loaded/Unavailable as on. A click on a tick opens a confirm popup ("Disable BetaCarrot and reload?" with "Disable & Reload" / "Cancel", or "Enable … and reload?" with "Enable & Reload"); on confirm the Core calls `C_AddOns.DisableAddOn(name)` / `EnableAddOn(name)` **without a character** (= all characters), `SaveAddOns()` and reloads at once (the way EllesmereUI does it). The reload is asked for **first** in the confirm click with `ReloadUI()`: Forever blocks `C_UI.Reload()` for AddOns (ADDON_ACTION_BLOCKED) and lets AddOn code reload only inside a click or keypress, early in it; the client reloads after the click's code, so the switch and `SaveAddOns()` after it still count. Cancel, closing the Hub or switching tabs drops the question and puts the tick back. The status logic is pure Lua (`Logic/Status.lua`, tested); the client calls sit in `Adapter/AddOns.lua`.
- Why no per-character switch and no "reload needed": checked in game 2026-12-05 on Forever (Interface 16001), `GetAddOnEnableState` keeps reporting the old state until the reload (also after unticking in Blizzard's own AddOn list), and `DisableAddOn(name, character)` followed by a reload left the Module loaded. So the Overview cannot show pending changes, and only the all-characters switch sticks.

### Minimap Button

One button (BetaCarrot's own one is gone since Slice 3). The logo as icon. Click: toggle the Hub (on the tab it last showed). Drag: move around the minimap (default angle 225°, lower left). Tooltip: "Omny Forever", then one section per Loaded Module that provides one (heading = Module name in its accent, then its lines; BetaCarrot: Running/Paused, active Situations, resolved Equipment Slots (only while running), Pending Swap), then the click hint. No Shift-click.

## Modules

### BetaCarrot

- Its settings window becomes the **BetaCarrot Module Tab** (layout A with the Situation sidebar is kept); its own minimap button goes away; its status lines move into the Minimap Button tooltip.
- Today's on/off becomes **Paused** (UI, glossary, `/carrot on|off` = resume/pause): BetaCarrot stays loaded but swaps nothing; takes effect at once, no reload. Distinct from a **Disabled Module**. A switch at the top right of the tab; while Paused the tab's footer turns dark red and starts with "Paused", and the tooltip section starts with "Paused" (and lists no Equipment Slots). Saved as `BetaCarrotDB.paused` (migrated from the old `enabled`).
- The tab fills the Core's page (`OmnyForever.PAGE_W`/`PAGE_H`, 838×489): the sidebar keeps its 180 px, the slot area takes the rest of the width.
- `/carrot` opens the Hub on the BetaCarrot tab; `/carrot on|off|debug` stay.

### UwUnravelator

- Unchanged behaviour (tooltip, Breakdown Panel at the auction house, `/uwu`, `/uwu <itemlink>`, `/uwu debug`).
- New **UwUnravelator Module Tab** (the Core's page size and BetaCarrot's flat look, pink accent): left, what the Module does and where to find it (Item Tooltip with Shift for the Breakdown, Breakdown Panel at the auction house with "Search all reagents" and the Craft toggle, `/uwu`, `/uwu <itemlink>`, `/uwu debug`); right, the list of all **Craft Choices** (icon, name in quality colour, by name), each with a "Remove" button (= buy it again; an open Breakdown Panel follows at once). Uncached names are requested and the list renders again once they arrive; the mouse wheel scrolls a list longer than its 12 rows; an empty list says how to make one. Details: [UwUnravelator SPEC](../OmnyForever_UwUnravelator/docs/SPEC.md#ui).
- No section in the Minimap Button tooltip: UwUnravelator has no status worth a glance (its requirements are checked by the Overview).
- `/uwu` stays as it is (it does not open the Hub).

### NeedyGreedy (new, grilled 2026-12-05)

- Shows who picked what (Need / Greed / Pass / Waiting) for each **Drop** the group rolls on: a **Board** that opens by itself and closes N s after the last Winner (setting, default 10), and a **History** of every finished Drop, saved per account across reloads, shown in its **Module Tab** (with the close delay, Preview and Clear History). Display only: the player still picks in the game's roll popups.
- Gold accent `#FFD24A`; `/ng` opens the Hub on its tab; no section in the Minimap Button tooltip, no chat output.
- Details: [NeedyGreedy SPEC](../OmnyForever_NeedyGreedy/docs/SPEC.md); terms: [NeedyGreedy GLOSSARY](../OmnyForever_NeedyGreedy/GLOSSARY.md).

### Arcade (new, grilled 2026-12-06)

- Games against other players who have Omny Forever; v1: the **Class Duel**, a 1v1 card duel with simultaneous hidden Picks (commit-reveal over whispers), four classes, a Pick timer, Surrender and Rematch, **Practice vs Bot**, Stats per account. Always 2 players, never GUILD messages, no gold stakes.
- Violet accent `#B98CF5`; `/oa` (Polestar Arcade owns `/arcade`) opens the Hub on its tab; no section in the Minimap Button tooltip. Its AddOn messages stay inside the Module (the Core gets no speculative service).
- Details: [Arcade SPEC](../OmnyForever_Arcade/docs/SPEC.md); terms: [Arcade GLOSSARY](../OmnyForever_Arcade/GLOSSARY.md).

### LockedOut (new, grilled 2026-12-09)

- Counts each new instance a character enters as an **Entry** against the game's hourly **Limit** (5 new instances within 60 minutes; dungeons and raids, not battlegrounds), per character, kept per account in `LockedOutDB` across reloads and restarts. The game has no API for the count: the Module tells a new instance from the same one by the instance ID in creature GUIDs, and until one is seen by the instance map, the game's reset message and the time since leaving.
- Coral red accent `#F25F5C`; `/lo` opens the Hub on its tab, `/lo debug` prints the count, the Entries and what the client gives. The Module Tab lists the character's Entries with a countdown until each frees its slot, a Remove button per Entry and Add Entry for one the Module missed, and below them the account's other characters that have an Entry ("n/5, next free in …"; a character not listed has all 5 Free Slots). The Minimap Button tooltip has a LockedOut section ("Instances n/5" and, with an Entry, "next free in mm:ss", read when the tooltip opens). A chat line warns when a new Entry brings the count to 4/5 (one Free Slot left) and to 5/5 (the Limit is reached, and when the next Free Slot comes); not on a reload, not on walking back into the same instance, not for an Entry added by hand; a warned Entry that its instance ID takes back is corrected by a chat line.
- Details: [spec](../.scratch/lockedout/spec.md); terms: [LockedOut GLOSSARY](../OmnyForever_LockedOut/GLOSSARY.md).

### DustBuster (new, grilled 2026-12-10)

- For every **Disenchantable Item** (green, blue, epic armor and weapons) the **Verdict**: Disenchant, Vendor or Auction (Unknown without the prices that matter), from the **Default Table** (the Classic table by item level, which WoW Forever matches where checked) and Auctionator's prices minus the 5 % cut. Shown in the item tooltip and as a **Badge** in the bags (EllesmereUIBags through its overlay API). A character who cannot disenchant an item sees Verdicts only on items that are not bound; the account's **Enchanters** are remembered. Every **Disenchant** is logged with its **Gain** (Session / today / total), and **Own Rates** per **Bucket** replace the Default Table after the Sample Size.
- Violet accent `#A335EE`; `/dust` opens the Hub on its tab, `/dust debug`, `/dust <item link>`; a Minimap Button tooltip line with today's Gain.
- Details: [spec](../.scratch/dustbuster/spec.md); terms: [DustBuster GLOSSARY](../OmnyForever_DustBuster/GLOSSARY.md).
