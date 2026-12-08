# Glossary Map

## Contexts

- [Omny Forever](./GLOSSARY.md): the Core, the Hub and what a Module is
- [BetaCarrot](./OmnyForever_BetaCarrot/GLOSSARY.md): equips the right gear for the Situation the player is in
- [UwUnravelator](./OmnyForever_UwUnravelator/GLOSSARY.md): unravels a Crafted Item into its Reagents and their auction house prices
- [NeedyGreedy](./OmnyForever_NeedyGreedy/GLOSSARY.md): shows who picked what for each Drop the group rolls on
- [Arcade](./OmnyForever_Arcade/GLOSSARY.md): games against other players who have Omny Forever (v1: the Class Duel)
- [LootBoss](./OmnyForever_LootBoss/GLOSSARY.md): reminds the player to loot a killed boss, above all for the daily Real (the Reminder: Hint, then Alert): the Bosses, their Real Status and Paid Today (collects the Log of v0.1 only while Collecting)

## Relationships

- **Core → Modules**: every Module depends on the Core; the Core knows Modules only through what they register (name, Module Tab, Minimap Button tooltip section).
- **BetaCarrot ↔ UwUnravelator ↔ NeedyGreedy ↔ Arcade ↔ LootBoss**: independent; they share only the Core's look. Arcade keeps its AddOn messages to itself (no Core service until a second Module needs one).
