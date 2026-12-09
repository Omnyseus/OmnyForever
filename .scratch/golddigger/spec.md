# GoldDigger – what farming earns, and how my gold changes

Status: ready-for-agent

Terms: GoldDigger GLOSSARY (Session, Haul, Item Value, Rate, Ledger) and the Omny Forever GLOSSARY (Module, Core, Hub, Module Tab, Overview, Minimap Button). Grilled 2026-12-09.

## Problem Statement

When I farm gold I cannot tell what a spot earns: the coins are only part of it, most of the worth sits in the items in my bags. And over weeks I do not see whether my account's gold goes up or down, or which character holds what.

## Solution

A new Omny Forever Module, **GoldDigger**, with two parts.

A **Session** I start, pause and stop by hand. While it exists, a small movable window shows its running time, its **Haul** (looted money plus the **Item Value** of every looted item) and its **Rate** per hour. Finished Sessions are saved and listed in the **Module Tab**, so I can compare farm spots.

A **Ledger** that records each character's gold per day and shows the account's total, the gold per character and the change over today, 7 days and 30 days.

## User Stories

1. As a player, I want to start a Session by hand, so that only farming time is measured.
2. As a player, I want to pause and resume a Session, so that a break does not lower the Rate.
3. As a player, I want to stop a Session and have it saved.
4. As a player, I want a small window showing the Session's running time, Haul and Rate, so that I see what the spot earns while I farm.
5. As a player, I want to drag that window and have its position remembered.
6. As a player, I want the window shown only while a Session exists, so that it does not clutter my screen otherwise.
7. As a player, I want looted money counted in the Haul.
8. As a player, I want every looted item (from enemies, chests, herbs, ore, skinning) counted with its Item Value.
9. As a player, I want an item valued at its auction house price when it can be traded and Auctionator knows a price, otherwise at its vendor price, and never below its vendor price.
10. As a player without Auctionator, I want everything valued at the vendor price, so that the Module works without it.
11. As a player, I want an item's value fixed when I loot it, so that a finished Session's Haul does not change later.
12. As a player, I want vendor sales, auctions, mail, trades, quest rewards and repairs left out of the Haul, so that nothing is counted twice.
13. As a player, I want a running Session to survive a `/reload`.
14. As a player, I want a Session to pause when I log out or disconnect and to be there, paused, when that character logs in again.
15. As a player, I want each saved Session to show the zone it started in, the character, the date, its running time, Haul and Rate.
16. As a player, I want to open a saved Session and see its Haul split into money, vendor-valued items and auction-valued items, with the list of items.
17. As a player, I want to delete a saved Session.
18. As a player, I want the Ledger to record each character's gold per day without my doing anything.
19. As a player, I want to see the account's total gold and the gold per character.
20. As a player, I want to see the change over today, 7 days and 30 days.
21. As a player, I want `/gd` to open the Hub on the GoldDigger tab, and `/gd start`, `/gd pause`, `/gd stop` to control the Session.
22. As a player, I want GoldDigger listed in the Overview and switched on or off there like the other Modules.

## Implementation Decisions

- **New Module** `OmnyForever_GoldDigger` (ADR 0001), depends only on the Core, optional dependency on Auctionator, account-wide SavedVariables `GoldDiggerDB`, its own accent colour (one no other Module uses). Registers with the Core with key and name "GoldDigger", the accent and a Module Tab builder. Slash command `/gd` (check in game that it is free).
- **Session (pure)**: states running / paused / stopped; running time excludes paused time; one Session per character at a time; holds looted money, and per looted item its ID, link, count, Item Value and which price was used (vendor or auction). Haul and Rate are computed from it. Stored in `GoldDiggerDB` so it survives a reload; on logout it is set to paused.
- **What counts**: looted money and looted items, read from the game's loot messages/events for the player's own loot. Not the change of the gold total (that would include sales and repairs). The first ticket verifies in game which events and message formats the client gives, and whether values are secret.
- **Item Value (pure)**: `max(vendor price, auction price)` when the item can be traded and an auction price is known; otherwise the vendor price; 0 when neither is known (e.g. quest items). Fixed at loot time.
- **Vendor price** is the item's sell price from the game's item info. **Auction price** comes from Auctionator's stable API (`Auctionator.API.v1.GetAuctionPriceByItemID`), as in UwUnravelator's `Adapter/Auctionator.lua`. Modules stay independent: GoldDigger has its own small adapter, no shared code with UwUnravelator.
- **Ledger (pure)**: per character (first name + surname, no realms) and local calendar day the last gold seen in the bags (not mail, not open auctions); written at login and whenever the gold changes. Total, per character and the change over today / 7 days / 30 days are computed from it. Carries a format version.
- **Adapter** around all game calls and events, each guarded (missing functions, unknown events, secret values never error).
- **Session window**: small, movable, position per account, flat Omny look in the accent; running time, Haul, Rate, and Pause/Resume and Stop buttons.
- **Module Tab UI**: same page size and flat look as the other Module Tabs; a Start button, the saved Sessions (newest first, expandable to the split and item list, delete), and the Ledger.
- No Minimap Button tooltip section in v1.
- UI text in English.

## Testing Decisions

- Tests check behaviour from the outside: what ends up in `GoldDiggerDB`, what the window and the tab show.
- **Seam 1 – game boundary (smoke test)**: load the Core and GoldDigger in TOC order against a stubbed WoW API with fake loot events, item info and a fake Auctionator API (real signatures); drive start, loot, pause, resume, reload, logout, stop, delete, a second character, days passing. Prior art: each Module's `tests/smoke.lua`; UwUnravelator's stubs Auctionator.
- **Seam 2 – the pure Core (test-first with `/tdd`)**: Session (time, Haul, Rate), Item Value, Ledger. Prior art: `tests/run.lua` with the shared harness in each Module.
- Every ticket ends with an in-game check.

## Out of Scope

- A chart of the Ledger (later).
- Renaming Sessions, notes, export.
- Counting crafted, bought, traded or mailed items; quest rewards.
- Gold in the mail, in open auctions or in a bank.
- A link to LockedOut (e.g. instances per Session).

## Further Notes

- Platform facts: characters have surnames, there are no realms; `C_Timer.After` timers falling due together fire out of order; values may be secret (see NeedyGreedy's adapter for the guard pattern).
- Auctionator prices can be old (its age call returns nil beyond 21 days); v1 uses whatever price it returns.
