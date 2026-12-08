# NeedyGreedy – who picked what, at a glance

Status: ready-for-agent

Terms: NeedyGreedy GLOSSARY (Drop, Pick, Roll, Winner, All Passed, Board, History) and the Omny Forever GLOSSARY (Module, Core, Hub, Module Tab, Overview, Minimap Button). Grilled 2026-12-05.

## Problem Statement

When my group rolls on loot, every player picks Need, Greed or Pass. To see who picked what for which item I have to open the game's `/loot` window myself, and it is cramped: one encounter at a time, the picks are hard to scan, and once the roll is over I have to dig to find out who won with what. I want to see this at once, while the rolls are running, without opening anything, and I want to look it up again later, even after a reload or on another day.

## Solution

A new Omny Forever Module, **NeedyGreedy**. When a **Drop** I may roll on comes up, a **Board** opens by itself: one card per running Drop, the players grouped by their **Pick** (Need → Greed → Pass → Waiting), each with their **Roll** once rolled, and the **Winner** marked (or **All Passed**). The Board closes by itself a few seconds after the last Winner (I choose how many), and stays open while my mouse is on it. It only shows; I still pick in the game's own roll popups.

Every finished Drop goes into a **History** that is saved for my account across reloads and logouts, together with which of my characters saw it. Its **Module Tab** in the Hub shows the History grouped by boss kill, and holds the close-delay setting, a Preview of the Board and a Clear History button. The saved History is the base for stats in a later step.

## User Stories

1. As a player in a group-loot dungeon, I want a Board to open by itself when a Drop I may roll on comes up, so that I don't have to open `/loot`.
2. As a player, I want one card per running Drop, so that several Drops from one boss don't blur together.
3. As a player, I want each card to show the item's icon and its name in quality colour, so that I recognise the Drop at a glance.
4. As a player, I want to hover the item on a card and see its item tooltip, so that I can compare it without linking it.
5. As a player, I want each card to show the time left to pick, so that I know how long the others still have.
6. As a player, I want the players on a card grouped by Pick in the fixed order Need, Greed, Pass, Waiting, so that I see who competes with whom.
7. As a player, I want player names in their class colour, so that I can tell at a glance who is a Warrior and who a Mage.
8. As a player, I want each player's Roll shown after their name once they rolled, so that I see who is ahead.
9. As a player, I want the players within a Pick group sorted by Roll, highest first, so that the leader stands first.
10. As a player, I want to see who is still Waiting, so that I know whose Pick the Drop waits on.
11. As a player, I want the card to update with every Pick as it comes in, so that the Board is always current.
12. As a player, I want the Winner marked with a star, so that I see at once who got the Drop.
13. As a player, I want a Drop everyone passed on to say "All Passed", so that I don't wonder whether it is still running.
14. As a player, I want the newest card on top, so that the Drop that just came up is where I look first.
15. As a player, I want the Board to close by itself a few seconds after the last Winner, so that it does not clutter my screen.
16. As a player, I want to choose that delay (0 to 60 seconds, default 10), so that I get as much time to read as I like.
17. As a player, I want the Board to stay open while my mouse is over it, so that it does not vanish while I read.
18. As a player, I want the countdown to start again when my mouse leaves the Board, so that I still get the full delay after reading.
19. As a player, I want to close the Board at once with a close button, so that I can get it out of the way in a fight.
20. As a player, I want a closed Board to open again for the next new Drop, so that closing it once does not hide the next roll.
21. As a player, I want to drag the Board by its title bar and have the position remembered across reloads, so that it sits where it does not cover my UI.
22. As a player, I want the Board to grow with its cards up to about 60 % of the screen height and scroll with the mouse wheel beyond that, so that many Drops in a raid still fit.
23. As a player, I want the Board not to open for Drops I may not roll on, so that it only appears when it concerns me.
24. As a player, I want the Board to look like the other Omny Forever windows (flat, dark, gold NeedyGreedy accent), so that the family looks consistent.
25. As a player, I want NeedyGreedy never to roll for me or hide the game's roll popups, so that my Picks stay my own and nothing interferes with other loot AddOns.
26. As a player, I want every finished Drop saved in a History, so that I can look up later who won what.
27. As a player, I want the History kept across reloads and logouts, so that a `/reload` or a disconnect loses nothing.
28. As a player with several characters, I want the History shared by my account and each Drop to record which of my characters saw it, so that I see all my runs in one place and can tell them apart.
29. As a player, I want a Drop stored with its item, time, zone, boss, every player's class, Pick and Roll, and the Winner, so that later stats have everything they need.
30. As a player, I want Drops I could not roll on stored too, so that the History is complete for the group.
31. As a player, I want a Drop stored only once it is finished, so that the History never holds half-rolled Drops.
32. As a player, I want a Drop never stored twice, so that a reload or repeated updates do not inflate the History.
33. As a player, I want two copies of the same item kept as two Drops, so that a boss dropping the item twice shows both rolls.
34. As a player, I want Drops that finished during a reload added afterwards from the game's loot history, so that a reload in the middle of a roll loses nothing.
35. As a player, I want values the game hides from AddOns shown as "?" and not stored, so that the Module neither breaks nor saves garbage.
36. As a player, I want a NeedyGreedy tab in the Hub, so that I find the History and settings where the other Modules live.
37. As a player, I want the History in the tab newest first, so that my last run is on top.
38. As a player, I want the History grouped by boss kill with a header "Boss · Zone · date time · character", so that I can find a run.
39. As a player, I want Drops without a named boss grouped by zone and time, so that trash or chest Drops still have a home.
40. As a player, I want the History cards in the tab to look like the Board's, just more compact, so that I read them the same way.
41. As a player, I want the History list to scroll with the mouse wheel, so that a long History stays usable.
42. As a player, I want the empty History to tell me the Board opens by itself when my group rolls on loot, so that I know what the tab is for.
43. As a player, I want to set the Board's close delay in the tab, so that I don't need a slash command for it.
44. As a player, I want the close delay saved per account, so that all my characters behave the same.
45. As a player, I want a Preview button that opens the Board with sample Drops (one running with mixed Picks and Waiting, one with a Winner, one All Passed), so that I can place and judge the Board while solo.
46. As a player, I want real Drops to replace the Preview's samples, so that a Preview left open never mixes with a real roll.
47. As a player, I want a Clear History button that asks first, so that I can start over without wiping it by accident.
48. As a player, I want `/ng` to open the Hub on the NeedyGreedy tab, so that I get there quickly.
49. As a player testing the Module, I want `/ng debug` to print which loot history functions and events the client has and the drops it reports, so that in-game checks can confirm the platform facts.
50. As a player, I want NeedyGreedy listed in the Overview like the other Modules and switched on or off there, so that I don't need a separate on/off switch.
51. As a player, I want no NeedyGreedy section in the Minimap Button tooltip and no chat messages, so that it adds no noise where the game already reports Winners.

## Implementation Decisions

- **New Module** `OmnyForever_NeedyGreedy` (ADR 0001: one AddOn per Module in the Omny Forever TOC Group), Title with the gold accent `#FFD24A`, depends only on the Core, account-wide SavedVariables `NeedyGreedyDB`. It registers with the Core with key and name "NeedyGreedy", the gold accent and a Module Tab builder; no Minimap Button tooltip section. The TOC check and the install/test scripts pick it up like the other Modules.
- **Display only.** No hook on rolling, no suppression of the game's roll popups (unlike EllesmereUI's Loot Rolls, which replaces them and is turned off for this user).
- **Source of truth is the game's loot history** (the modern `C_LootHistory` behind `/loot`): encounters → drops → per-player roll infos with class, roll state, roll, winner flag; a drop is finished when it has a winner or all passed. Roll states map to Picks: both Need states → Need, Greed → Greed (Transmog, absent on Forever, also → Greed), Pass → Pass, no roll yet → Waiting. The player's own roll events (roll start/cancel, item link, time left) decide when the Board opens and give the time left.
- **Adapter** around all loot history and roll calls and events, each guarded (functions may be missing, events may not exist, values may be secret). Secret values become "?" in the UI and are not stored.
- **Drop model (pure)**: turns a game drop into a Drop with Picks grouped and ordered (Need, Greed, Pass, Waiting; by Roll within a group), the Winner or All Passed, and a finished flag.
- **History store (pure)**: adds finished Drops with a dedupe key (encounter + loot list entry + item, so two copies stay two Drops; the key's stability across a reload is to be verified in game in the first ticket, and the key adjusted if needed), merges the game's loot history at login/reload (catch-up), clears, groups by boss kill (fallback: zone + time window), and carries a format version for later migrations. Each stored Drop: item link, time, zone/instance, boss name when known, the seeing character (name-realm), players with class, Pick and Roll, Winner (none for All Passed). No size limit for now.
- **Board timing (pure)**: open on a new Drop the player may roll on; stay while any Drop runs; after the last finishes, close after the delay; hovering holds it and leaving restarts the delay; the close button closes until the next new Drop; Preview samples are dropped when a real Drop arrives.
- **Board UI**: movable by its title bar, position per account, default right side vertically centred, grows up to ~60 % of the screen height then scrolls, flat Omny look via the Core's Style in the gold accent.
- **Module Tab UI**: same page size and flat look as the other Module Tabs; top row with the close delay (0–60 s, default 10), Preview, Clear History (confirm popup); History list below, grouped with headers, compact cards, mouse-wheel scroll, empty-state text.
- **Commands**: `/ng` opens the Hub on the NeedyGreedy tab via the Core's `OpenHub`; `/ng debug` prints the available loot history API and the current drops.

## Testing Decisions

- **Good tests check behaviour from the outside**: what ends up in `NeedyGreedyDB`, whether the Board is shown and which cards, names, Rolls and markers it shows, what the Module Tab lists. They do not reach into locals or call order.
- **Seam 1 – the Module's game boundary (smoke test)**: load the Core and NeedyGreedy in TOC order against a stubbed WoW API that includes a fake loot history and fake roll events; drive scenarios (a roll starts, Picks arrive one by one, a Winner is decided, All Passed, two copies of one item, a reload with a Drop finished in between, secret values, hover/close/Preview/Clear History, `/ng`). Prior art: each Module's `tests/smoke.lua` (UwUnravelator stubs AtlasLoot and Auctionator against their real signatures; BetaCarrot's drives its tab through the Core's Hub).
- **Seam 2 – the pure Core (test-first with `/tdd`)**: the Drop model, the History store (dedupe, catch-up merge, grouping, clear) and the Board timing, tested through their public functions. Prior art: `tests/run.lua` with the shared `harness` in each Module (e.g. BetaCarrot's tooltip section spec, UwUnravelator's craft choices spec).
- No further seams: UI widgets are tested only through Seam 1.
- Every ticket ends with an in-game check (the stub cannot prove the real client's fields and events).

## Out of Scope

- Rolling for the player, auto-pass/auto-greed, replacing or hiding the game's roll popups.
- Stats over the History (who wins most, Need luck, …): a later step with its own grilling.
- Filters, search or export in the History; a History size limit.
- Chat output, a Minimap Button tooltip section, a Paused switch.
- Master loot / loot council flows (no rolls there).

## Further Notes

- Platform facts were read from installed AddOns that run on Forever (EllesmereUIQoL's Loot Rolls, ForeverDungeonJournal's run log) and are not yet verified in game: field names, the update event (fires per Pick and once when finished), the "two drops share one loot list entry" case, secret values, and what encounter name and zone the client gives for a Drop. The first ticket verifies them with `/ng debug`. Details: the NeedyGreedy Module SPEC (`OmnyForever_NeedyGreedy/docs/SPEC.md`).
- The earlier Slices 5–7 for NeedyGreedy in `docs/PLAN.md` are superseded by the tickets `/to-tickets` makes from this spec; PLAN.md will point here.
- WoW Forever keeps no per-character AddOn enable state (ADR 0001 note), so the Module is on or off for all characters, like the others.
