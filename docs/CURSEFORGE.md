# CurseForge project page

**Name:** Omny Forever
**Summary (one line):** A suite of small AddOns for WoW Forever in one Hub: gear per Situation, roll overview, daily Real reminder, crafting costs and a card duel.
**Category:** Bags & Inventory / Miscellaneous. **License:** MIT. **Game version:** WoW Forever.
**Relations:** AtlasLootClassic and Auctionator as *optional dependency* (only UwUnravelator needs them).

## Description

**Omny Forever** is one Core and five Modules for WoW Forever. Everything lives in one window, the **Hub**: type `/omny` or click the Minimap Button. Each Module is its own AddOn folder, so you can switch off what you do not need.

### BetaCarrot (`/carrot`)
Equips the right gear for the Situation you are in. Carrot on a Stick while Mounted, fishing gear while a pole is in your hand, gathering gear when you mouse over ore, herbs or a skinnable corpse, and sets for Battlegrounds, Raids and Dungeons. Every Situation is built from Conditions you can edit, and you can add your own.

### NeedyGreedy (`/ng`)
Shows who picked Need, Greed or Pass for each Drop your group rolls on. The Board opens by itself during a roll; finished Drops go into a History with Stats per player.

### LootBoss (`/lootboss`)
Reminds you to loot the daily Tarnished Undermine Real after a dungeon boss kill, before you run on. It learns which bosses pay a Real and shows which of them paid you today.

### UwUnravelator (`/uwu`)
Unravels a Crafted Item into its Reagents and shows what they cost at the auction house. Needs AtlasLootClassic and Auctionator; without them this Module simply does not load.

### Arcade (`/oa`), experimental
Class Duel: a 1v1 card duel against another player who has Arcade, or Practice vs Bot. Early version, expect rough edges.

### Good to know
- English only (runs on any client language).
- LootBoss "Collect data" is off by default and only writes a log into your own SavedVariables. Nothing is sent anywhere.
- Arcade talks to other players' Arcade with invisible AddOn messages (whispers to your opponent, a ping to your party or raid). It never uses guild chat and never touches gold or items. No other Module sends anything.
- Beta: please report bugs on GitHub (https://github.com/Omnyseus/OmnyForever/issues).
