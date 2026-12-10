# Omny Forever

## Unreleased

## v0.9.0-beta3

A new Module, DustBuster, and a reworked GoldDigger. Both are little tested in game: please report what looks wrong.

- **GoldDigger 0.10.0**: a new look. The tab shows the running Session as a card (Rate, time, Haul, items, a bar of money / vendor / auction value) and the saved Sessions as a table that opens to each Session's items. The Ledger shows its last 30 days. The Session window has a loot ticker and a one-line compact mode (right-click its title bar or `/gd compact`). The ticker shows your last loot burst (everything looted within a few seconds, such as a whole pull) merged per item and sorted by value, the 3 most valuable on top and "+N more" for the rest, so a good drop no longer scrolls away behind the trash.
- **DustBuster 0.5.1** (new, `/dust`): disenchant, vendor or auction house? Every green, blue and epic armor and weapon gets a Verdict in its tooltip and a Badge on its icon in the bags ("DE", "V", "AH", "?"), priced from Auctionator's last scan minus the 5 % cut. A character who cannot disenchant an item sees Verdicts only on items that are not bound, naming the Enchanter of the account who can. Every Disenchant is logged with its Gain over the vendor price (Session, today, total), and your own measured rates replace the default table per item level band once you have enough Disenchants.
- **LockedOut 0.4.0**: an Entry frees its slot 60 minutes after you last **left** it, not after you entered it (the game refused a sixth run although the first had been entered 61 minutes before). The instance you stand in shows "free 60:00 after leaving". An instance a crashed session ended in counts as left when you are next seen outside. The game's refusals are kept with the count at that moment and when it let you in again (`/lo debug`); a refusal below 5/5 is said in chat once.

## v0.9.0-beta2

Two new Modules. Both are new and little tested in game: please report what counts wrong.

- **LockedOut 0.3.0** (new, `/lo`): counts the new instances a character entered this hour against the Limit of 5. The Minimap Button tooltip shows the count and when the next Free Slot comes, a chat line warns at 4/5 and 5/5, and its tab lists the Entries and your other characters, with Remove and Add Entry to correct the count. The game hides which copy of an instance you are in, so LockedOut goes by the dungeon, the reset message and the time away; where in doubt it counts.
- **GoldDigger 0.5.1** (new, `/gd`): a Session you start, pause and stop by hand, with a small window for its running time, Haul and Rate per hour. The Haul is the looted money plus every looted item at its auction house price (with Auctionator, for items that can be traded) or its vendor price. Stopped Sessions are saved and listed in its tab. The Ledger records each character's gold per day and shows the account's total and its change over today, 7 and 30 days.

## v0.9.0-beta1

First public release, as a beta.

- **Core 0.3.1**: the Hub (`/omny`), the Minimap Button, the Overview.
- **BetaCarrot 2.4.0**: gear per Situation, Situations built from Conditions, Presets, the Zone List, Hand Override.
- **NeedyGreedy 0.1.2**: the Board during a roll, History and Stats.
- **LootBoss 0.2.6**: the Reminder for the daily Real, the Boss Book (Blackrock Depths and Stratholme known from the start), "Collect data" (off by default).
- **UwUnravelator 0.2.1**: Reagents and their auction house cost for a Crafted Item (needs AtlasLootClassic and Auctionator).
- **Arcade 0.1.2** (experimental): the Class Duel against other players or the Bot.
