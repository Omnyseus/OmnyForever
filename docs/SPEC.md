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
  OmnyForever_SnackBar/         Module (own GLOSSARY.md, tests/), added 2026-12-16
  OmnyForever_InstaYoink/       Module (own GLOSSARY.md, tests/), added 2026-12-17
  OmnyForever_LootSnitch/       Module (own GLOSSARY.md, tests/), added 2026-12-17 as LootWatch
  OmnyForever_DingDong/         Module (own GLOSSARY.md, tests/), added 2026-12-22
  OmnyForever_PennyPincher/     Module (own GLOSSARY.md, tests/), added 2026-12-27
  OmnyForever_YardSale/         Module (own GLOSSARY.md, tests/), added 2026-12-31
```

`install.ps1` (root) copies the Core and every Module folder (without tests, docs, .git) into `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\` and **deletes the old `BetaCarrot` and `UwUnravelator` folders** there (printing that it did), so nothing runs twice. One command (`test.ps1`) runs the TOC check and the tests of the Core and all Modules (LuaJIT from the PATH, or `-LuaJIT <path>`).

## TOCs

The Core and Arcade also run on Retail: `## Interface: 16001, 120107`. Every other Module: `## Interface: 16001`, `## AllowLoadGameType: camelot`, `## ExcludeLoadGameType: standard, classic`, so that Retail, which gets the same ZIP, neither lists nor loads it. All of them: `## Group: OmnyForever`, `## Category: Omny Forever`, `## IconTexture: Interface\AddOns\OmnyForever\Media\Icon` (the logo, a 64x64 TGA in the Core folder; every Module needs the Core anyway).

| Folder | Title | Dependencies | SavedVariables |
|---|---|---|---|
| `OmnyForever` | `Omny Forever [Core]` | – | `OmnyForeverDB` (per account: minimap angle, Hub position, What's New setting and seen versions) |
| `OmnyForever_BetaCarrot` | `Omny Forever [BetaCarrot]` | `OmnyForever` | `BetaCarrotDB` (per character, unchanged) |
| `OmnyForever_UwUnravelator` | `Omny Forever [UwUnravelator]` | `OmnyForever, AtlasLootClassic, Auctionator` | `UwUnravelatorDB` (per account, unchanged) |
| `OmnyForever_NeedyGreedy` | `Omny Forever [NeedyGreedy]` (gold `#FFD24A`) | `OmnyForever` | `NeedyGreedyDB` (per account: History, Board position, close delay, Board look, Roll effects) |
| `OmnyForever_Arcade` | `Omny Forever [Arcade] (experimental)` (violet `#B98CF5`, the suffix grey `#808080`) | `OmnyForever` | `OmnyArcadeDB` (per account: settings, Stats, window positions) |
| `OmnyForever_GoldDigger` | `Omny Forever [GoldDigger]` (lime `#B8E04A`) | `OmnyForever` (optional: `Auctionator`, `QuestieDB`, `Syndicator`, `OmnyForever_LockedOut`) | `GoldDiggerDB` (per account: the current Session per character, the saved Sessions, the Session window's position, the Ledger) |
| `OmnyForever_DustBuster` | `Omny Forever [DustBuster]` (violet `#A335EE`) | `OmnyForever` (optional: `Auctionator`) | `DustBusterDB` (per account: the Enchanters, the Disenchants, the settings) |
| `OmnyForever_LockedOut` | `Omny Forever [LockedOut]` (coral red `#F25F5C`) | `OmnyForever` | `LockedOutDB` (per account: the Entries of every character) |
| `OmnyForever_SnackBar` | `Omny Forever [SnackBar]` (teal `#2EC4B6`) | `OmnyForever` (optional: `Auctionator`, `Syndicator`) | `SnackBarDB` (per account: each character's Snacks, the Learned Buffs, the Bar's settings and position) |
| `OmnyForever_InstaYoink` | `Omny Forever [InstaYoink]` (periwinkle `#7C8CFF`) | `OmnyForever` (optional: `Auctionator`, `OmnyForever_DustBuster`) | `InstaYoinkDB` (per account: Fast Loot, the BoP setting, the Always Yoink list, the Feed: on, minimum quality, money, prices, Verdict chip, its place, the Feed look, the Boss mail's dungeons and Receipts) |
| `OmnyForever_LootSnitch` | `Omny Forever [LootSnitch]` (sand `#E0A458`) | `OmnyForever` | `LootSnitchDB` (per account: on/off, the Popup's place, Show switches, Reactions) |
| `OmnyForever_DingDong` | `Omny Forever [DingDong]` (blue `#4FA3FF`) | `OmnyForever` (optional: `Auctionator`) | `DingDongDB` (per account: the Reminders, their Progress per account and character, the profession cooldowns per character, the characters seen, the settings, the frames' places) |
| `OmnyForever_PennyPincher` | `Omny Forever [PennyPincher]` (copper `#D08770`) | `OmnyForever` (optional: `Auctionator`) | `PennyPincherDB` (per account: on/off, what shows, the place on Auctionator's Selling tab, the Caution) |
| `OmnyForever_YardSale` | `Omny Forever [YardSale]` (olive `#A9B665`) | `OmnyForever` (optional: `OmnyForever_DustBuster`, `EllesmereUIBags`, `Baganator`) | `YardSaleDB` (per account: the switches, the Marks, what each character has worn) |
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
| `OmnyForever.Debug(title, addOn, Print, fill, ...)` | A Module's debug command: runs `fill(print, ...)` and shows its lines in the **Debug Window** (`Logic/Debug.lua` the text, `UI/DebugWindow.lua` the window), below a header with the version of the AddOn folder `addOn`; `Print` says so in chat. If the window can't open, or its files are not loaded yet (an update without a client restart), the lines go to chat. |
| `OmnyForever.Style`, `OmnyForever.NewStyle(overrides)` | Shared flat dark UI blocks (`Fill`, `Border`, `Text`, `Button`, `Switch`, `Check`, `Icon`, `Coins`, `ScrollBar` (a thin track with a thumb: `bar:SetView(first, visible, total)`; with `seek(first)` as fourth argument the thumb can be dragged; it stands `Style.LIFT` = 5 frame levels above its parent, below a page's popups at 20), …) in the Omny accent or a Module's; `OmnyForever.ScrollThumb` and `OmnyForever.ScrollLine` are its pure math. |
| `OmnyForever.SharedConditions` | The **Conditions** BetaCarrot and SnackBar share (`Logic/Conditions.lua`, pure, 0.6.0): `New(order, own)` gives a Module its Building Blocks (Talents, Instance Type, Group, Resting, Mounted, Place, and its `own`) with `Active(conditions, world, now)`; `VALUE_NAME`, `PlaceEntry(text)`. |
| `OmnyForever.World()`, `OmnyForever.WORLD_EVENTS` | What those Conditions ask the client, every call guarded (`Adapter/World.lua`), and the events after which one may change (register each with `pcall`). Talents: `C_SpecializationInfo.GetActiveSpecGroup()`, 1 = Primary, as Blizzard's own Talents window reads it. |
| `OmnyForever.NewConditionsEditor(Style, source)` | The editor for them (`UI/Conditions.lua`): a row per Building Block with Ignore / Is / Is not and its values; `source` says where they are kept. `OmnyForever.NewZonePicker(Style, source)` is its zone picker. |
| `OmnyForever.RegisterModule{ key, name, accent, tab?, tooltip? }` | Called once by a Loaded Module at load. `key` = folder name without `OmnyForever_`; `accent` = `{ r, g, b }`. `tab(page)` builds the Module Tab into an empty frame below the tab row, once, the first time the tab is shown (no `tab` = no Module Tab). `tooltip(GameTooltip)` adds the Module's lines to the Minimap Button tooltip; the Core writes the heading (the Module's name in its accent). A key registered twice or a missing key/name/accent is an error. |
| `OmnyForever.RegisterNews(key, icon, entries, targets?)` | A Module's news for the **What's New** window, called once at load from its `News.lua` (the Core's own under `"OmnyForever"`). `icon`: a file name in `Interface\Icons` (one per Module, kept for good; `tests/news.lua` looks it up in DingDong's list of the client's icons) or a path. `entries`: newest first, `{ "0.3.5", { "Headline", "text" }, ... }` or `{ "0.3.4", quiet = true }` for a version with nothing to tell; `[label](target)` in a text is a link, shown as a button. `targets[name]()` is called with the Hub on the Module's page; it shows the right sub-page and may return the frame to highlight. A line may also carry `when` (a function: only for players where it returns true) and `notice = { label, get, set, shown }` (a highlighted box with a switch, for something that is about to change for the player; `shown()` tells the Module that the player has it in front of them). |
| `OmnyForever.News(key)`, `OmnyForever.OpenNewsTarget(key, target)` | The news registered for `key`; open a target as a click on its link does (missing or failing: the Module's page). |
| `OmnyForever.Modules()` | The registered Modules in registration order (a copy). |
| `OmnyForever.PAGE_W`, `OmnyForever.PAGE_H` | The size of a Module Tab's page: 838×489 (the 840×560 Hub minus its 1 px border, the 40 px title bar and the 30 px tab row). Module Tabs read it instead of hard-coding a size. |
| `OmnyForever.PageArea(page, w, h)` | A `w`×`h` frame centred on a Module Tab's page, for a Module Tab whose layout is built for a smaller page (the 598×333 of the old 600×404 Hub). Unused since 2026-12-06 (all five Module Tabs fill the page); kept for a Module that may need it. |
| `OmnyForever.OpenHub(key)` | Opens the Hub on Module `key`'s tab (`nil`/unknown: the Overview). |
| `OmnyForever.ToggleHub()` | Shows the Hub on the tab it last showed, or hides it (the Minimap Button click). |

`OmnyForeverDB` (per account): `minimap.angle` (degrees, default 225), `hub = { point, relPoint, x, y }`, `whatsNew = { auto, seen = { [Module key] = version } }`. When the Hub is built, the saved position is clamped so the whole Hub lies on screen (pure `Logic/Position.lua`, tested; a position saved for the old 600×404 Hub must not push the bigger one off screen). The saved value itself changes only when the Hub is dragged.

### What's New

- One window for the suite (`Logic/News.lua` what to show, `UI/WhatsNew.lua` the window), grouped by Module, Loaded Modules only, the Core last. Built 2026-12-25.
- The suite's own version cannot be read in game, so each Module's TOC version is compared with the version last seen. Several skipped versions are all shown. A first install and a Module ticked for the first time start without news. An older version put over a newer one is quiet; the newer entries come back with the newer version. The update that brings What's New shows each Module's newest entry that is not quiet.
- It opens 5 seconds after login if there is unread news and "Show after updates" is ticked. In combat or in an instance it tries again on leaving. Opening it, by itself or by hand, marks the news as seen.
- "Show after updates" is `OmnyForeverDB.whatsNew.auto`, shown in the window and the Overview. When it is off, only a dot on the Overview's button tells of unread news.
- 720 px wide. Left the list: a row per Module with its icon, the headline of its newest news and a dot until its page was shown; the rows get lower where there are many, so there is no scrolling. Right the page: the first news large on the Module's accent, the others as rows, skipped versions below under their number. News of one Module only: 500 px, without the list. The height fits the longest page, at most 414 px plus title and foot, so nothing jumps from page to page. "Next" goes to the next Module not read yet.
- A **notice** (a line with `notice`) stands in a box in the Module's accent right under the first news, with its switch. The window opens on a page with a new notice first, before the order of the Modules. Once its version is no longer new it is a line like the others.
- Each link is a button: large below the first news, small beside a row's headline. The Hub opens in front of the window.
- Whoever raises a version writes its entry in the same commit; `tests/news.lua` fails otherwise. It skips Modules without a `News.lua`.

### Look (winter / snowman)

- Icon: the logo (red candle through an ice-blue infinity), `Interface\AddOns\OmnyForever\Media\Icon`, used for the Minimap Button, the AddOn list and the Hub title.
- Omny accent: ice blue `#8CD3F5`; the dark flat base gets a slightly cooler (bluish) tint; text snow white; the title "Omny Forever" in ice blue.
- The Hub's background is opaque (the base `bg` colour at full alpha; Core 0.3.1): names and nameplates of the world behind it do not show through the pages. Other windows keep `bg` as it is (0.97).

### Hub

- `/omny` opens the Hub on the **Overview**. Tabs along the top: `Overview`, then one **Module Tab** per Loaded Module that registered a tab builder. Size 840×560 since 2026-12-06 (was 600×404, BetaCarrot's old window plus a tab row; grown for BetaCarrot's Conditions editor, see `.scratch/betacarrot-conditions/`); the page below the tab row is 838×489, published as `OmnyForever.PAGE_W`/`PAGE_H`. Position is remembered (and kept on screen). `/omny debug` shows (in the Debug Window) which AddOn APIs the client has (`C_AddOns.*` or the old globals, and which argument order `C_AddOns.GetAddOnEnableState` takes on this client; the adapter finds it by asking for the running Core) and their raw answers for the Modules and their requirements. The enable state is asked for by the character's first name (`UnitName`'s first result, the form checked in game); the debug output names the character in full and also shows the answer for the full name.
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

- On Retail (`OmnyForever.Flavor.realms`; the rules are in `Core/Names.lua`): a player is always `Name-Realm`, shown without the realm. AddOn whispers only get to the own and connected realms. A member of the group from another realm or faction gets them over the group's channel under a prefix only their client has registered (`Comm.PrefixOf`). Anybody else on another realm counts as unreachable, and Arcade says so. Groups of the group finder use `INSTANCE_CHAT`. `tests/retail.lua` plays both cases.
- Games against other players who have Omny Forever; v1: the **Class Duel**, a 1v1 card duel with simultaneous hidden Picks (commit-reveal over whispers), four classes, a Pick timer, Surrender and Rematch, **Practice vs Bot**, Stats per account. 0.2.0 (2026-12-23) adds the experimental **Shove Off**, **Boomtown Brawl** and **Tauren Air Hockey** (turn-based physics games: both clients compute the same result from the two Picks) and **Darkmoon Solitaire**; 0.3.0 adds **Tic-Tac-Toe** (alternating turns); 0.6.0 adds the **Game night** for two to five of the group (get together first, then pick the games), the card game **Crazy Murlocs** and scores of others; 0.8.0 lets a Game night reach across groups by invitation and adds the **Side Games** (Five in a Row, Tic-Tac-Toe) and **Profiles**. Every game works with 2 players, nothing in the guild chat, no gold stakes.
- Violet accent `#B98CF5`; `/oa` (Polestar Arcade owns `/arcade`) opens the Hub on its tab; no section in the Minimap Button tooltip. Its AddOn messages stay inside the Module (the Core gets no speculative service).
- Details: [Arcade SPEC](../OmnyForever_Arcade/docs/SPEC.md); terms: [Arcade GLOSSARY](../OmnyForever_Arcade/GLOSSARY.md).

### LockedOut (new, grilled 2026-12-09)

- Counts each new instance a character enters as an **Entry** against the game's hourly **Limit** (5 new instances within 60 minutes; dungeons and raids, not battlegrounds), per character, kept per account in `LockedOutDB` across reloads and restarts. The game has no API for the count: the Module tells a new instance from the same one by the instance ID in creature GUIDs, and until one is seen by the instance map, the game's reset message and the time since leaving.
- Coral red accent `#F25F5C`; `/lo` opens the Hub on its tab, `/lo debug` prints the count, the Entries and what the client gives. The Module Tab lists the character's Entries with a countdown until each frees its slot, a Remove button per Entry and Add Entry for one the Module missed, and below them the account's other characters that have an Entry ("n/5, next free in …"; a character not listed has all 5 Free Slots). The Minimap Button tooltip has a LockedOut section ("Instances n/5" and, with an Entry, "next free in mm:ss", read when the tooltip opens). A chat line warns when a new Entry brings the count to 4/5 (one Free Slot left) and to 5/5 (the Limit is reached, and when the next Free Slot comes); not on a reload, not on walking back into the same instance, not for an Entry added by hand; a warned Entry that its instance ID takes back is corrected by a chat line.
- Details: [spec](../.scratch/lockedout/spec.md); terms: [LockedOut GLOSSARY](../OmnyForever_LockedOut/GLOSSARY.md).

### DustBuster (new, grilled 2026-12-10)

- For every **Disenchantable Item** (green, blue, epic armor and weapons) the **Verdict**: Disenchant, Vendor or Auction (Unknown without the prices that matter), from the **Default Table** (the Classic table by item level, which WoW Forever matches where checked) and Auctionator's prices minus the 5 % cut. Auction only when it earns at least the **Deposit** more than the next best (**Caution**, 0.8.0). Shown in the item tooltip (with bars) and as a **Badge** in the bags (EllesmereUIBags through its overlay API). A bound item on a character who cannot disenchant it gets the Vendor Verdict (an Enchanter whose skill is too low sees its Disenchant Value and the skill needed); the account's **Enchanters** are remembered. Every **Disenchant** is logged with its **Gain** (Session / today / total), and **Own Rates** per **Bucket** replace the Default Table after the Sample Size.
- Violet accent `#A335EE`; `/dust` opens the Hub on its tab, `/dust debug`, `/dust <item link>`; a Minimap Button tooltip line with today's Gain.
- Public for other Modules (0.7.0): the global `OmnyForever_DustBuster.VerdictFor(link, count)` → `"AH"`, `"vendor"`, `"DE"` or nil (no Verdict: not disenchantable, not loaded yet, Unknown), for the player's character, bound by the item's bind type; side-effect free, never errors. InstaYoink's Verdict chip uses it.
- Details: [spec](../.scratch/dustbuster/spec.md); terms: [DustBuster GLOSSARY](../OmnyForever_DustBuster/GLOSSARY.md).

### InstaYoink (new, 2026-12-17)

- Empties a loot window the moment it opens (a **Yoink**) whenever the game would auto-loot it: the auto-loot setting, flipped while its modifier (Shift) is held. The default loot window is hidden meanwhile and shows when anything is **Left Behind** (BoP items by the BoP setting Off / In a group / Always, master loot, full bags, leftovers). The **Feed** shows each looted item and the looted money as a **Toast** (bottom right, newest on top, at most 6, 10 s; the same item again **Merges**) with the vendor and auction price of the stack (Auctionator, for items that can be sold there; Vendor / AH / Both) and DustBuster's **Verdict** as a chip (`AH` / `VND` / `DE`, through DustBuster's public `OmnyForever_DustBuster.VerdictFor`), and a **BoP hint** while a BoP item lies in the loot window.
- **Always Yoink** (0.4.0): a per-account list of items never Left Behind for being BoP (only that rule; master loot, full bags, quest items unchanged), no seed entries. The tab's Always yoink sub-tab lists them (icon, name, an x or a right-click to remove) and has a picker (0.6.0, instead of a box to type into): the items in the bags as a grid of icons (BoP items, or Everything with BoP first; none already on the list) and the BoP items recently Left Behind (session, 8); a click adds one, as does an item dragged onto the sub-tab. `/yoink tab` opens that sub-tab, `/yoink always [remove] <link|id|name>` (no name: the list). No shift-click into the tab (no hook on the chat's link insertion: it tainted the chat on Forever).
- **Feed look** (0.5.0): per account, defaults the look before it: scale 60-160% (100%), background 30-100% (97%), width 240-380 px (290), Toast time 3-30 s (10), Max Toasts 3-10 (6), grow up / down (up), icons and the price line on / off (on; off: a compact one-line item Toast), frame strata Low / Medium / High / Dialog / Fullscreen dialog / Tooltip (0.6.0; Dialog, it was a fixed Medium). Live; the tab's Feed look sub-tab (`/yoink look`) with Reset look shows sample Toasts while shown.
- **Module Tab** (0.6.0; since 0.8.1 what InstaYoink does right now is the Hub's status, not a line on the page): sub-tabs in NeedyGreedy's style, Loot | Feed | Feed look | Item lists | Boss mail (0.9.0), each with its settings in cards. No view over the page and no Back button (the user prefers sub-tabs over a button that opens a view).
- **Boss mail** (0.9.0): in the dungeons ticked under the sub-tab Boss mail, blue non-quest items of a known boss (`Core/Bosses.lua`, 28 dungeons) stay in the corpse for the game's mail; alone and with Own auto-loot only. The sub-tab shows the Receipts (Expected / Arrived / Missing, checked against the mailbox) and, through Choose dungeons, the dungeons with ticks (Cancel / Save choices). In a Confirmed dungeon (Zul'Farrak from the start) the loot window closes by itself, in a New one it stays open. Decisions and the in-game test: [ticket 05](../.scratch/yoink/issues/05-boss-mail.md).
- **Dropped by** (0.8.5): in the List editor a row names, dim and at the right, the mob that dropped its item and how many more did (`Chief Ukorz Sandscalp +2`, 40% of the row at most); the row's tooltip lists up to 6 of them with zone, count and Drop Rate. From GoldDigger's public `OmnyForever_GoldDigger.DroppedBy(itemID)` (`Adapter/GoldDigger.lua`, read at the time of asking, an answer kept 5 s per item; guarded). Not an OptionalDep in the TOC: it is only asked while the tab shows, long after both loaded, and GoldDigger lists InstaYoink as one. Without GoldDigger or a Session that saw the item drop a row is as before.
- Periwinkle accent `#7C8CFF`; `/yoink` (`/iy`) opens the Hub on its tab, `/yoink feed` on its Feed sub-tab, `/yoink look` on its Feed look sub-tab, `/yoink tab` on its Always yoink sub-tab, `/yoink always`, `/yoink mail` (Boss mail for the dungeon you are in; outside: its sub-tab), `/yoink test` (sample Toasts), `/yoink unlock|lock|reset` (the Feed's place), `/yoink debug`. No Minimap Button tooltip section.
- Details: [spec](../.scratch/yoink/spec.md); terms: [InstaYoink GLOSSARY](../OmnyForever_InstaYoink/GLOSSARY.md).

### DingDong (new, 2026-12-22)

- **Reminders** the player puts together: a **Rhythm** (every day, weekdays, a cooldown, every visit, once), **Conditions** (Place, Instance, Group, Character, Time of day; Ignore / Is / Is not, all must hold), what makes it **Done** (a click, or by itself: an Auctionator full scan, the auction house, a mailbox, the bank), whom it counts for (account or character), the **Announcement** (Note, Toast, Banner or List only, per Reminder) and its sound. A new account starts without any; **+ New Reminder** offers templates, such as "Scan the auction house" (every day, in the faction's capital).
- A cooldown goes by its **Timer**: the player's **Own timer** (hours after Done), or a **Profession cooldown** (Transmute, Mooncloth, Salt Shaker, Dedicated Study...), read from the client and saved per character, so that every character is reminded of all of them (Settings can forget a character that is gone). Only using it is Done; a click puts the Announcement away until the next visit or login.
- Answers: Done, **Later** (5 / 15 / 60 min), or **Put away** onto the "To do here" **List** until the player leaves. The List always sits on strata Low, behind windows; the others follow a setting. Announcements wait for the end of combat (setting). A Day starts at the daily reset or at midnight (setting).
- **Module Tab**: the sub-tabs Reminders (the list with + New Reminder and its templates; the editor in the cards When, Done, Conditions, Show, with the Reminder as one sentence; a right-click in the list: Duplicate, Rename, On, Delete; dragging there reorders) and Settings. Notes, Toasts, Banner and List are moved with the Hub's Move… and Edit layout.
- Accent `#4FA3FF`; `/ding` (`/dingdong`), `/ding settings|list|place|debug`. The Minimap Button tooltip shows what is Due here.
- Details: [spec](../.scratch/dingdong/spec.md); terms: [DingDong GLOSSARY](../OmnyForever_DingDong/GLOSSARY.md).

### LootSnitch (2026-12-17; LootWatch up to 0.2.3)
- Started as Mon3yb's stand-alone LootWatch 0.1.1: the **Join Popup** with the group's **Loot Rules** (loot method, master looter, threshold) and a chat line when the player is in a group it has not seen; the **Change Popup** with only what changed ("old -> new"). Read from `C_PartyInfo.GetLootMethod` (else the old global `GetLootMethod`) and `GetLootThreshold`; a secret value counts as not read. A master looter not known yet is read again once a second, 5 times, then shown as "?".
- 0.2.3: off for a new account. Its **Reaction** per kind of change (each loot method, a new master looter, the threshold rising or falling): **Alarm** (red, raid warning sound, 20 s), Popup (quiet, 8 s) or Off; the loudest changed part wins. Show switches: Join Popup, Sound, Chat lines. Saved settings survive updates.
- 0.3.0: renamed LootSnitch (`LootSnitchDB`, `/snitch`); the old `LootWatchDB` is not read and the stand-alone LootWatch is no longer detected.
- 0.3.1: in the sidebar's Loot group; the Hub's context row shows its state (Off, not in a group, or the Loot Rules) and **Preview**. The Popup is a notice (strata High), dragged by its title only, with Core's close button, and moved with the Hub's Move… and Edit layout (`LootSnitchDB.popup`); the tab's Reset position button is gone (`/snitch reset` stays).
- Sand accent `#E0A458`; `/snitch` (`/lootsnitch`) opens the Hub on its tab; `/snitch test|testwarn|status|reset|toggle|debug`. The Minimap Button tooltip shows the Loot Rules.
- Details: [spec](../.scratch/lootsnitch/spec.md); terms: [LootSnitch GLOSSARY](../OmnyForever_LootSnitch/GLOSSARY.md).

### PennyPincher (new, 2026-12-27)

- In the game's own **Sell tab**: under Create Auction what is left after the **Cut**, what a vendor pays and the **Margin**, coloured by its **Rating** (loss, thin, good); when it is not good, from which price on it is (a click writes it into the price); when the price is far from the **Usual Price** (Auctionator's scans), that too. **Marks** on the prices in the list that are not good. It never stops or delays posting.
- On **Auctionator's Selling tab** (2027-01-01) the Margin of one at every listed price, as a column in the place of Bid Price (on by default), and a side panel with the rows (off by default): a switch each, so both, one or none. Nothing there changes before the player was told: by the notice in What's New (only with Auctionator, with a switch) or by the setting in the Module Tab; until then one chat line per session says what there is.
- The **Deposit** is always the game's own number for the item, amount and duration. The **Caution** (Off, Normal, High) says how many Deposits the Margin must reach.
- Copper accent `#D08770`; `/penny` (`/pennypincher`) opens the Hub on its tab; `/penny toggle|debug`. In the sidebar's Economy group. On for a new account.
- Details: [spec](../.scratch/pennypincher/spec.md); terms: [PennyPincher GLOSSARY](../OmnyForever_PennyPincher/GLOSSARY.md).

### YardSale (new, 2026-12-31)

- Sells at a vendor what the player gave a **Mark** (a click on the bags shown in its tab: Sell, Keep, none) and, for each rarity switched on, what needs no Mark: everything grey, and from white to legendary the armor and weapons the vendor pays best for (DustBuster's `VendorIsBest`), never gear that was **Worn** or tools. By a button at the vendor's window or, when switched on, by itself. In **Batches** of ten, so Buyback holds all of it. Quest items stay without a Mark. When another AddOn sells by itself too (EllesmereUI, Dejunk), it asks which one shall.
- Olive accent `#A9B665`; `/yard` (`/yardsale`) opens the Hub on its tab; `/yard sell|keep|clear <item>`, `/yard debug`. In the sidebar's Economy group. Everything is off for a new account.
- Details: [spec](../.scratch/yardsale/spec.md); terms: [YardSale GLOSSARY](../OmnyForever_YardSale/GLOSSARY.md).

### SnackBar (new, 2026-12-16)

- Shows the consumables the player picked (**Snacks**, per character, up to 24 on each Bar of a Setup (12 to a line of the Bar; After 12: further lines go down or up, right or left); or in **Bag Mode**, the setting Everything in my bags, every consumable in the bags but the **Crossed out** ones while the Setups rest, 0.2.0) on the **Bar**: each with its count in the bags and the time left of its **Buff**. Two **Layouts**: **One Bar** (count and time on each icon) and **Stacked** (the Count Bar with the Timer Bar on top of it, one timer per Snack lined up with its icon); either horizontal or vertical. Several **Setups** per character, each shown by Conditions (instance type, group, resting, equipment set, place; as BetaCarrot's Situations), with a Default Setup and Pin. Settings in the Module Tab: icon size, spacing, scale, Low count, Running out, Show the Bar, Background, Click to use (secure item buttons), Hide empty; per account. Each icon carries the game's cooldown swipe (Show cooldowns); a healing or mana potion, a healthstone and a Demonic or Dark Rune also the game's cooldown numbers, by the game's own option Show Numbers for Cooldowns (0.4.1).
- Sub-tab **Shopping**: the Snacks of every Setup with bags, bank, **Want** (per character), what is missing and its estimated cost. Send to Auctionator (`/snack shop`) puts the **Shopping List**, what is missing (Want less bags and bank, every Setup) on Auctionator's shopping list "SnackBar". A menu picks one Setup or another character (its items from Syndicator): **Send** is what the character you play can mail to it, Buy the rest. **All characters** (`/snack shop all`) adds everyone up, with the Wants read-only and what is spare shared out once. **Fill mail** puts what is to send from the bags into the open Send Mail page, for one receiver and one mail at a time; the player sends it. A SnackBar tab next to Send Mail at the mail window does the same for each character. A food to be bought names a **Twin** (another food of the very same Well Fed) that costs less; a click swaps it in with its Want. Optional: needs Auctionator.
- Teal accent `#2EC4B6`; `/snack` opens the Hub on its tab. The Minimap Button tooltip lists each Snack with its count and Buff.
- **Reagents** (the items the class's spells use up, and the ammunition of who wears a bow, gun or crossbow): each Setup has a **Reagent Bar** below its Bars, with those picked that are at or below their **Low at**, in combat too; it counts neither against the four Bars nor the 24 Snacks. The Shopping page lists them beside the Snacks when wide, else on a part of their own, with bags, bank and other characters, Want, price, Low at and **Auto-buy** at vendors. What no vendor sells goes on the Auctionator list.
- Up to four **Bars** per Setup, each with its own name, place and, where it differs from the common ones, settings. A Bar can be copied to another Setup. Snacks are dragged between Bars; a right-click opens a menu; Undo brings back what was removed.
- Details: [spec](../.scratch/snackbar/spec.md); terms: [SnackBar GLOSSARY](../OmnyForever_SnackBar/GLOSSARY.md).
