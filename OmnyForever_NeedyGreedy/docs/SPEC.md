# NeedyGreedy – Spec

Grilled with the user 2026-12-05. Terms: [GLOSSARY.md](../GLOSSARY.md) (Drop, Pick, Roll, Winner, All Passed, Board, History); Omny Forever terms (Module, Hub, Module Tab): [root GLOSSARY](../../GLOSSARY.md). UI text English.

## Goal

When the group rolls on loot, show at once and without being asked **who picked what for which Drop**: the game's `/loot` window, but opening by itself and easier to read. Keep every finished Drop in a **History** across reloads, so later steps can show stats (not part of this spec).

## Scope

- **Display only.** NeedyGreedy never rolls and never replaces the game's roll popups: the player keeps picking Need / Greed / Pass in Blizzard's popups (or in another AddOn's). No hooks on `RollOnLoot`, no suppression of `START_LOOT_ROLL`.
- Not in scope: stats, filters or search in the History, chat output (the game already announces Winners), a section in the Minimap Button tooltip, a Paused switch (the player disables the Module in the Overview).

## Platform facts (read from installed AddOns 2026-12-05, not yet verified in game)

Sources: `EllesmereUIQoL/EllesmereUIQoL_LootRolls.lua` (a roll list with counts and who-rolled-what, **turned off** for this user: `lootRolls.enabled = false`) and `ForeverDungeonJournal/Systems/RunLog.lua`. Both run on Forever 16001.

- The client has the modern loot history (`C_LootHistory`, the one behind `/loot`):
  - `C_LootHistory.GetAllEncounterInfos()` → list of `{ encounterID, … }`
  - `C_LootHistory.GetSortedDropsForEncounter(encounterID)` → list of drops
  - `C_LootHistory.GetSortedInfoForDrop(encounterID, lootListID)` → one drop
  - A drop has `lootListID` (EllesmereUI: "WoW Forever names the field `lootListKey`"; NeedyGreedy reads either), `itemHyperlink`, `rollInfos` (list of `{ playerName, playerClass, roll, state, isSelf, isWinner }`), `winner` (a table once there is one), `allPassed` (boolean). A drop is **finished** when `winner` is a table or `allPassed == true`.
  - `rollInfos[i].state` is an `Enum.EncounterLootDropRollState`: `NeedMainSpec`, `NeedOffSpec` → **Need**; `Greed` → **Greed**; `Pass` → **Pass**; `NoRoll` → **Waiting** (`Transmog` does not happen on Forever's vanilla content; treat it as Greed if it ever shows).
  - Event `LOOT_HISTORY_UPDATE_DROP(encounterID, lootListID)` fires on every Pick and once more when the drop is finished. RunLog also listens to `LOOT_HISTORY_FULL_UPDATE`, `LOOT_HISTORY_ROLL_CHANGED`, `LOOT_HISTORY_ROLL_COMPLETE` (existence on Forever not certain: registering an unknown event errors, so guard).
  - Two drops can share one `lootListID` within an encounter (EllesmereUI keeps a "shared key" case); the update then does not say which one changed → read the encounter's whole drop list.
- The player's own rolls: `START_LOOT_ROLL(rollID, rollTime)`, `CANCEL_LOOT_ROLL`, `GetLootRollItemLink(rollID)`, `GetLootRollTimeLeft(rollID)` (ms), `GetLootRollItemInfo(rollID)`.
- **Secret values**: some values can be secret (`issecretvalue(v)`); both AddOns read every field through a guard (`Plain(v, type)`). NeedyGreedy does the same: a secret name, Pick or Roll shows as `?` and is not stored. A player whose Pick is secret, or a roll state the Module does not know, is kept in a fifth group `?` after Waiting (decided in ticket 01, so no player silently disappears).
- **Drop key** (decided in ticket 01): `encounterID:lootListID:itemID`; a secret or missing part is `?`. A second copy of the same item under the same encounter and loot list entry gets `#2` (a third `#3`, …), counted in the order `GetSortedDropsForEncounter` returns them. Whether that order (and so the `#n`) stays the same while rolls finish and across a `/reload` is unverified.
- **Zone** (ticket 01): where the player is when the Drop is read (the instance's name from `GetInstanceInfo()` inside one, else `GetRealZoneText()`); the boss is the encounter's `encounterName` (none when empty). The History (ticket 03) gives a Drop the zone of an already stored Drop of the same boss kill instead, so a Drop read after a reload or after leaving the instance keeps its kill's zone; without such a Drop it is where the player is then.
- **Boss kill** (ticket 03): a Drop also carries its encounter's `encounterID` and `startTime` (as `encounterStart`) when the game gives them readable.
- To verify in game (Slice 5): that the fields and events above exist and what `encounterID`/encounter name/zone are available for a Drop (`GetAllEncounterInfos` entries; `GetInstanceInfo()` for the zone as fallback); whether `encounterID` + `lootListID` stay the same across a `/reload` (dedupe key).

## Board

- **Opens by itself** when a Drop the player may roll on comes up (`START_LOOT_ROLL`), and shows every running Drop (those still Waiting for someone and those finished but still lingering). Drops the player may not roll on do not open it, but are stored in the History.
- **One card per Drop**, newest on top:
  - item icon and name in quality colour (item tooltip on hover), time left (from the roll's time left; gone once finished);
  - the players grouped by Pick in fixed order **Need → Greed → Pass → Waiting**, each group one labelled line that wraps; names in class colour, the Roll in white after the name once rolled; within a group the highest Roll first; the Winner marked with a star; "All Passed" in grey when nobody won.
- **Closes by itself** N seconds after the last running Drop is finished (**N** = setting, default 10, 0–60). While the mouse is over the Board it stays open; the countdown starts again when the mouse leaves. A close button (X) closes it at once; it opens again for the next new Drop.
- **Movable** by its title bar; position saved per account. Default: right side, vertically centred. It grows with its cards up to ~60 % of the screen height, then scrolls with the mouse wheel.
- Flat Omny look (`OmnyForever.NewStyle`), accent gold `#FFD24A`, title "NeedyGreedy".
- Decided in ticket 02:
  - **Time left**: a Drop the player may roll on (`START_LOOT_ROLL` until `CANCEL_LOOT_ROLL`) is matched to the first running loot history Drop of the same item that no other one has; that card counts down from the roll's time left, and keeps counting after the player picked. Other cards show no time left.
  - **Before the loot history knows it**: a Drop the player may roll on that the loot history does not report yet gets a card of its own (item, time left, "No Picks yet") until it does, so the Board never opens empty.
  - **Which cards**: running Drops, plus those that finished while the Board was open (until it closes). A Drop that finished while the Board was closed, or before login, is not shown. A Drop still running **5 minutes** after it was first seen no longer counts as running (`BoardTiming.STALE_AFTER`): the game may never send the end of a Drop (left the group, reload mid-roll), and it must not keep the Board open forever.
  - **Top right of a card**: the time left while it runs, then the Winner starred in class colour, or "All Passed" in grey. The Winner is also starred in their Pick line.
  - **Close delay**: read from `App.CloseDelay()` (the one place: the Module Tab's setting `NeedyGreedyDB.closeDelay`, see there), each time, so a changed setting applies at once.
  - Hiding the whole UI (Alt+Z) does not count as the X: the Board stays open underneath.

## Module Tab

Fills the Core's page (`OmnyForever.PAGE_W`/`PAGE_H`, 838×489 in the 840×560 Hub; since v0.1.2, before centred at 598×333), 16 px from its edges: the top row at the page's top, the History list and its cards 806 wide down to the page's bottom (407 high), the Stats' columns spread over the width (laid out for 566, scaled to 806; the Player column keeps its place after the pin). The panel colour fills the page and the Clear History popup dims all of it. Gold accent.

- **Top row**: "Close the Board [ N ] s after the last Winner" (slider or −/+ stepper, 0–60, default 10), button **Preview** (opens the Board with made-up sample Drops: one running with mixed Picks and Waiting, one with a Winner, one All Passed; real Drops replace them), button **Clear History** (confirm popup "Clear the whole History?" – "Clear" / "Cancel").
- **History** below: newest first, grouped by boss kill (or by zone and time when the game names no boss) with a header line "Ragnaros · Molten Core · 05.12. 21:14 · Omny-Bonk"; under it the same cards as the Board, compact (no time left). Mouse wheel scrolls. Empty: "No Drops yet. The Board opens by itself when your group rolls on loot."
- Decided in ticket 04:
  - **Close delay**: a −/+ stepper (Shift-click 5 s, the mouse wheel over the number 1 s), whole seconds 0–60, saved per account as `NeedyGreedyDB.closeDelay` (`BoardTiming.CloseDelay(v)` turns any saved value into one: not set or not a number → 10).
  - **Preview**: the samples hold the Board open until the X (they never time out, so the player can place it; the running one's time left starts again once it ran out). They never mix with real Drops: a real Drop on the Board replaces them (a new Drop the player may roll on, but also one they may not roll on that comes up while the Preview is open), and Preview while a real Drop runs opens the Board with the real Drops only. The X drops them.
  - **Boss kill**: the Drops with the same `encounterID` + `encounterStart` (and `character`). Without a start time: the Drops of the same boss (or none), zone and character, one after the other no more than `History.KILL_WINDOW` = 600 s apart (so trash or chest Drops of one run stay together, the same boss next week is a new kill). Kills newest first by their newest Drop, Drops within a kill newest first.
  - **Header**: boss, zone, the time of the kill's first (oldest) Drop as `05.12. 21:14` (local time, `date`), character, joined by " · "; what the History does not know is left out.
  - **Cards**: the Board's cards (`UI/Card.lua`), compact (18 px icon, small name), with the Winner or All Passed top right; a stored Drop is read back by `History.AsDrop` (players regrouped by Pick, hidden values as `?`).
  - **List**: scrolls one header or card at a time with the mouse wheel (stops once the last one is fully shown); the History heading counts the stored Drops. The open tab follows new stored Drops by itself. Clear History's popup says "Clear the whole History?" with the note "Every stored Drop, of all your characters." and "Clear" / "Cancel".

## History

- Saved in `NeedyGreedyDB` (**per account**), across reloads and logouts. No limit for now (a 40-player Drop is roughly 2 KB); "Clear History" empties it.
- A Drop is stored **once it is finished** (Winner or All Passed), whether or not the player could roll on it, with: item link, time, zone/instance, boss (when the game names one), the player's character (name-realm), every player with class, Pick and Roll, the Winner (none for All Passed).
- **No duplicates**: the same Drop seen again (another update, or the loot history read after a reload) is not stored twice; two copies of the same item are two Drops.
- **Catch-up**: at login/reload the Module reads the game's loot history once and stores the finished Drops it does not have yet (e.g. a Drop that ended during the reload).
- The stored format is versioned (`NeedyGreedyDB.version`) so later stats can migrate it.
- Decided in ticket 03:
  - **Stored format, version 1**: `NeedyGreedyDB.history` is the list of stored Drops, oldest first, each `{ key, itemLink, itemID, time, zone, boss, encounterID, encounterStart, character, players = { { name, class, pick, roll, isWinner } }, winner = { name, class }, allPassed }`. `time` is when the Drop was stored (`time()`, seconds since 1970), so a Drop caught up after a reload has the time after the reload. `character` is "Name-Realm" (realm without spaces). Players are flat, in the Board's order (Pick, then Roll); `pick` is Need/Greed/Pass/Waiting. Every value the game hides (`?`) is left out, so a field may be missing; `isWinner`/`allPassed` only when true; no `winner` for All Passed.
  - **Which Drops are stored already** (`NeedyGreedyDB.seen`, by identity): the identity is the Drop key plus `@startTime` of its encounter. When the game gives the start time, that names a boss kill for good: the entry stays (one per stored Drop). Without it the key alone is ambiguous (the next kill of the same boss may get the same key), so its entry is forgotten once a non-empty read of the loot history no longer reports it, and at a fresh login (`PLAYER_ENTERING_WORLD` with `isInitialLogin`) when the loot history is empty then (the game started it over). An empty read forgets nothing (right after a reload the game may not have sent the loot history yet). Two Drops with the same identity in one read (encounters the game hides) get `+2`, `+3` in the game's order.
  - **Catch-up** is the first read at `PLAYER_LOGIN`; every later loot history and roll event reads again through the same `refresh()` that feeds the Board.
  - **Clear History** empties `history` but keeps `seen`, so the Drops the loot history still reports do not come back.
  - `/ng debug` also prints how many Drops the History holds and the last one (key, item, zone, character).

## Commands

- `/ng` opens the Hub on the NeedyGreedy tab (`OmnyForever.OpenHub("NeedyGreedy")`).
- `/ng debug` prints which loot history functions and events the client has (also the classic `C_LootHistory.GetNumItems/GetItem/GetPlayerInfo` and `GetLootRollItemInfo`, which NeedyGreedy does not call), the `Enum.EncounterLootDropRollState` values, the field names of the first encounter, drop and roll info the game sends, each event's count and last arguments since load, the Drops the player may roll on (rollID, item, time left) and every Drop the loot history reports (key, item, boss, zone, Winner / All Passed / running, Picks with class and Roll).

## Code layout (as the other Modules)

- `Core/` pure Lua, test-first: reading a game drop into a Drop (Pick mapping, ordering, Winner / All Passed, secret → `?`), the History store (add, dedupe key, catch-up merge, clear, grouping by boss kill), the Board's open/close timing (`Core/BoardTiming.lua`).
- `Adapter/LootHistory.lua`: all `C_LootHistory` / roll API calls behind guards.
- `Adapter/Game.lua`: the time, item icons, class colours and the item tooltip, behind the same guards.
- `UI/Style.lua` (the Core's Style in gold), `UI/Card.lua` (one Drop's card, for the Board and the History), `UI/Board.lua` (position in `NeedyGreedyDB.board`, Preview's sample Drops), `UI/Tab.lua`, `Main.lua` (`NeedyGreedyDB`, events, `/ng`, `RegisterModule{ key = "NeedyGreedy", name = "NeedyGreedy", accent = {1, 0.82, 0.29}, tab = … }`, no `tooltip`).
- `tests/run.lua` (pure), `tests/smoke.lua` (whole Module plus the Core against a stubbed WoW API, with a fake loot history driving Board and Tab).

### Decided after the first in-game test (2026-12-05)

- Each Pick line starts with the game's roll-button art: dice (Need), coin (Greed), cross (Pass), the ready check's waiting mark (Waiting); the roll toast atlas where the client has it, else the classic `UI-GroupLoot-*` file. The `?` group has no icon.
- A player who rolled gets a line of their own ("Name 98 *"); players without a Roll share one last comma-separated line.
- The item name's width follows the top-right text (time left, Winner, All Passed), so a long Winner name no longer runs over the item name.
- Every Roll of a card stands in one column (a fixed-width name column before it), the Winner's star after the Roll.
- The item name keeps its link's colour code, also the newer `|cnIQ4:` quality tag; a link without one takes the colour of the item's quality (`C_Item.GetItemQualityByID`, `ITEM_QUALITY_COLORS`).

## Stats (grilled 2026-12-05)

A History | Stats switch in the Module Tab: a **You** card for the logged-in character and a sortable table of every player in the History (Drops, Wins, Need %, Need Win %, Ø Roll) with **Pinned Players** on top (own characters auto-pinned, "Pinned only" switch). Derived from the History, never stored. Spec and tickets: [.scratch/needygreedy-stats/](../../.scratch/needygreedy-stats/).

- Decided in ticket 01:
  - **Stats code** (`Core/Stats.lua`, pure): `Stats.Players(drops)` works out every named player of the stored Drops (a player whose name the game hid is left out), one per name part (`Stats.NamePart`, the name before the first "-"; so "Omny" and "Omny-DieAldor" are one player, shown as "Omny"; changed in the review, as the Pinned Players and You match by it too): Drops, Wins, Need/Greed/Pass Rate, Need Win Rate, Average Roll, Dry Streak now and longest. Rates without a whole (no Drops, no Need Pick, no Roll) are no value and read as "–". A Roll counts for the Average Roll whatever the Pick (a Roll the game gave is one the player made).
  - **Time order** (Dry Streak): the Drops' stored `time`, the stored order where it ties; a Drop without a time takes the time of the one before it.
  - **Dry Streak**: each Need Pick without a Win adds one; any Win (also after Greed or Pass) sets it to 0.
  - **You**: the player named like the name part of the logged-in character (`Game.Character()`, "Name-Realm"); "No Drops yet for <Name>" when there is none or they have neither a Drop nor a Win; the name in the class colour (`Game.Class()` when the History has none).
  - **Texts**: a Rate as a whole percent ("67%"), an Average Roll with one decimal ("44.3").
  - **Switch**: two flat buttons "History" / "Stats" under the top row (in place of the "HISTORY" heading), the chosen one gold and underlined; `NeedyGreedyDB.view` ("Stats", else the History). The History's Drop count stays on the right in the History view only.
  - **You card**: 58 px high at the top of the Stats view: "YOU" and the name, then Drops / Wins, Need / Greed / Pass, Need Win Rate / Average Roll "(fair 50.5)" / Dry Streak "(longest n)".
  - **Live**: the open Stats view is worked out again whenever the History changes (a new stored Drop, Clear History), like the History list.
- Decided in ticket 02:
  - **Table** below the You card: Player (class colour), Drops, Wins, Need %, Need Win %, Ø Roll; numbers right-aligned; one row per player who is in the History with a name (also one with only Waiting Picks, at 0 Drops); "No players yet." when empty.
  - **Sorting** (`Stats.Sort`, `Stats.SortBy`): by Wins, most first, until a header is clicked; a click on another header sorts by it in its own direction (numbers most first, Player A to Z), a second click reverses. Ties by name (A to Z, either way). A player without a value in that column ("–") stays last either way. The sorted header is gold with an arrow (down: most first). The sort lasts for the session, it is not saved.
  - **Grey**: Need % and Need Win % (also their "–") of a player with fewer than `Stats.SMALL_SAMPLE` = 5 Drops, in the faint colour; Drops, Wins and Ø Roll stay white.
  - **Scrolling**: the mouse wheel over the table moves it one row at a time, down until the last player is the last row, up to the first; the rows that fit the page (21 below the 58 px You card).
- Decided in ticket 03:
  - **Store** (`Core/Pins.lua`, pure): `NeedyGreedyDB.pins = { pinned = { [name] = true }, autoPinned = { [name] = true }, pinnedOnly = true }`, every name without its realm (`Stats.NamePart`), so "Omny" and "Omny-DieAldor" are one Pinned Player.
  - **Auto-pin** at `PLAYER_LOGIN`: the own characters (`Pins.OwnCharacters`: every `character` of the stored Drops and the logged-in one) not in `autoPinned` yet are pinned and put there; one the player unpins later stays in `autoPinned`, so it is not pinned again. Clear History does not touch the pins.
  - **Table** (`Stats.Table`): the Pinned Players first, then the rest, each block in the chosen sort; a 1 px gold line (half transparent) under the last Pinned Player while both blocks are shown.
  - **Pin**: a 14 px button in front of each name: the game's map pin atlas `Waypoint-MapPin-ChatIcon` where the client has it (grey and faint while not pinned), else a small square (gold / faint). A click toggles the player; its tooltip says "Pin <Name>" / "Unpin <Name>".
  - **Pinned only**: a switch at the right end of the History | Stats row (Tab hands StatsView that row's frame), shown with the Stats only, clickable up to the end of its label; with no Pinned Player the table says "No Pinned Players yet. Pin one with the pin in front of the name."
