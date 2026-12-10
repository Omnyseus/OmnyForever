# Omny Forever

A suite of small AddOns for **WoW Forever** (Interface 16001). One Core, several Modules, one window: the **Hub** (`/omny` or the Minimap Button), where every Module has its own tab.

| AddOn | What it does | Slash |
| --- | --- | --- |
| **Core** (`OmnyForever`) | The Hub, the Minimap Button and the shared look. Every Module needs it. | `/omny` |
| **BetaCarrot** | Equips the right gear for the Situation you are in: Carrot on a Stick while Mounted, fishing gear with a pole in hand, gathering gear on mouseover, Battleground / Raid / Dungeon sets. Situations are built from Conditions you can edit. | `/carrot`, `/carrot on`, `/carrot off`, `/carrot reset` |
| **NeedyGreedy** | Shows who picked Need, Greed or Pass for each Drop your group rolls on, keeps a History and Stats. | `/ng` |
| **LootBoss** | Reminds you to loot the daily Tarnished Undermine Real after a dungeon boss kill, learns which bosses pay one and shows which of them paid you today. | `/lootboss` (`/lboss`) |
| **GoldDigger** | Measures what farming earns: start a Session and a small window shows its running time, its Haul (the looted money plus the looted items at their auction house price, if Auctionator is installed and knows one, else at their vendor price) and its Rate per hour. Stopped Sessions are saved and listed in its tab (zone, character, date, running time, Haul, Rate; each opens to its items) to compare farm spots. Its Ledger records each character's gold per day and shows the account's total and its change over today, 7 and 30 days. | `/gd`, `/gd start`, `/gd pause`, `/gd resume`, `/gd stop` |
| **DustBuster** | Disenchant, vendor or auction house? Every green, blue and epic armor and weapon gets a Verdict in its tooltip, priced from Auctionator's last scan. | `/dust` |
| **LockedOut** | Counts the new instances you entered this hour against the Limit of 5, so you know before the game refuses you at the portal. | `/lo` |
| **UwUnravelator** | Unravels a Crafted Item into its Reagents and shows what they cost at the auction house. Needs AtlasLootClassic and Auctionator. | `/uwu` |
| **Arcade** *(experimental)* | Class Duel: a 1v1 card duel against another player who has Arcade, or Practice vs Bot. | `/oa`, `/oa duel [name]`, `/oa practice` |

## Install

Unpack the ZIP into `World of Warcraft\_forever_\Interface\AddOns\`. You get one folder per AddOn: `OmnyForever` and one `OmnyForever_<Module>` each. Switch off the Modules you do not want in the AddOn list (they are grouped under "Omny Forever"); only the Core has to stay on.

UwUnravelator only loads when AtlasLootClassic and Auctionator are installed. Everything else works without them (GoldDigger values items at the vendor price without Auctionator).

## Good to know

- **English only.** The AddOns run on any client language, but their own texts are English.
- **LootBoss "Collect data"** is off by default. Switched on, it writes a log of boss kills and loot into your own SavedVariables, for you to look at or copy from the tab. Nothing is sent anywhere.
- **Arcade talks to other players' Arcade** with invisible AddOn messages: whispers to your opponent for a duel, and a ping to your party or raid to find out who else has it. It can also make your character do an emote during a duel (a setting in its tab). It never uses guild chat and never touches gold or items. It is experimental: expect rough edges, and switch it off if you do not want it.
- No other Module sends anything to other players.
- Settings are kept per account, BetaCarrot's per character.

## Feedback

Bugs and ideas: [GitHub issues](https://github.com/Omnyseus/OmnyForever/issues). `/omny debug`, `/carrot debug`, `/ng debug` and `/oa debug` print the state a bug report needs.

## Development

Layout, tests and packaging: [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md). License: [MIT](LICENSE).
