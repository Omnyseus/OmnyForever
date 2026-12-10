# CurseForge project page

**Name:** Omny Forever
**Summary (one line):** A suite of small AddOns for WoW Forever in one Hub: gear per Situation, roll overview, daily Real reminder, crafting costs, an instance limit counter, a gold farming tracker, a disenchant advisor and a card duel.
**Category:** Bags & Inventory / Miscellaneous. **License:** MIT. **Game version:** WoW Forever.
**Relations:** AtlasLootClassic and Auctionator as *optional dependency* (UwUnravelator needs both; GoldDigger and DustBuster use Auctionator's prices when it is there).

## Description

**Omny Forever** is one Core and eight Modules for WoW Forever. Everything lives in one window, the **Hub**: type `/omny` or click the Minimap Button. Each Module is its own AddOn folder, so you can switch off what you do not need.

### BetaCarrot (`/carrot`)
Equips the right gear for the Situation you are in. Carrot on a Stick while Mounted, fishing gear while a pole is in your hand, gathering gear when you mouse over ore, herbs or a skinnable corpse, and sets for Battlegrounds, Raids and Dungeons. Every Situation is built from Conditions you can edit, and you can add your own.

### NeedyGreedy (`/ng`)
Shows who picked Need, Greed or Pass for each Drop your group rolls on. The Board opens by itself during a roll; finished Drops go into a History with Stats per player.

### LootBoss (`/lootboss`)
Reminds you to loot the daily Tarnished Undermine Real after a dungeon boss kill, before you run on. It learns which bosses pay a Real and shows which of them paid you today.

### UwUnravelator (`/uwu`)
Unravels a Crafted Item into its Reagents and shows what they cost at the auction house. Needs AtlasLootClassic and Auctionator; without them this Module simply does not load.

### LockedOut (`/lo`)
Counts the new instances you entered this hour against the Limit of 5, so you know before the game refuses you at the portal. The Minimap Button tooltip shows "Instances 3/5, next free in 12:34", a chat line warns at 4/5 and 5/5, and its tab lists every Entry, your other characters and lets you correct the count by hand.

### GoldDigger (`/gd`)
Measures what farming earns. Start a Session and a small window shows its running time, its Haul (looted money plus looted items at their auction house price if Auctionator knows one, else at their vendor price) and its Rate per hour. Stopped Sessions are saved to compare farm spots. Its Ledger records each character's gold per day and shows the account's total and its change over today, 7 and 30 days.

### DustBuster (`/dust`)
Disenchant, vendor or auction house? Every green, blue and epic armor and weapon gets a Verdict in its tooltip and a small Badge on its icon in your bags ("DE", "V", "AH"), priced from Auctionator's last scan minus the auction house cut. A character who cannot disenchant sees Verdicts only on items that are not bound, with the name of the Enchanter of your account who can. Every Disenchant is logged with what it gained over the vendor price, and your own measured chances replace the default table once you have enough Disenchants.

### Arcade (`/oa`), experimental
Class Duel: a 1v1 card duel against another player who has Arcade, or Practice vs Bot. Early version, expect rough edges.

### Good to know
- English only (runs on any client language).
- LootBoss "Collect data" is off by default and only writes a log into your own SavedVariables. Nothing is sent anywhere.
- Arcade talks to other players' Arcade with invisible AddOn messages (whispers to your opponent, a ping to your party or raid). It never uses guild chat and never touches gold or items. No other Module sends anything.
- Beta: please report bugs on GitHub (https://github.com/Omnyseus/OmnyForever/issues).
