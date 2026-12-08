# 0001 – Recipes come from AtlasLoot at runtime, not from an own recipe database

## Context
WoW Forever has its own recipes (new spells, changed reagents) that Classic recipe databases don't know. The client only exposes reagents for the player's own open trade skill window, which doesn't cover Recipes the player doesn't know. Alternatives were: scrape Wowhead Forever into a bundled data file, or record recipes from the player's own trade skill windows.

## Decision
Read Recipes at runtime from AtlasLoot Forever (`AtlasLoot.Data.Profession`), which is installed, ships Forever recipes with reagents and yields, and is maintained by its author for each Forever patch. AtlasLootClassic is a required dependency.

## Consequences
- No data pipeline to maintain; new Forever recipes arrive with AtlasLoot updates.
- UwUnravelator breaks if AtlasLoot renames or removes `GetCraftSpellForCreatedItem` / `GetProfessionData` (not a declared stable API). The adapter isolates these two calls.
- Recipes missing or wrong in AtlasLoot are missing or wrong here too.
