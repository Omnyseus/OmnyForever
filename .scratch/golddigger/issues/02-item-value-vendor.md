# 02: Item Value at the vendor price

**What to build:** Every item the player loots during a running Session (enemies, chests, herbs, ore, skinning) is added to the Session with its count and its **Item Value** at the vendor price, and counts in the **Haul** and **Rate** the window shows.

**Blocked by:** 01 (and its in-game check of the loot events)

**Status:** ready-for-agent

- [ ] Looted items read behind the adapter (own loot only; not crafted, bought, traded, mailed, quest rewards).
- [ ] Pure, test-first Item Value: vendor price × count, 0 when the item has none; fixed at loot time. The item's sell price comes from the game's item info; an item whose info is not loaded yet is valued once it is.
- [ ] The Session stores per item: ID, link, count, value, price source ("vendor").
- [ ] Smoke test: loot stacks, a grey item, an item without a price, loot while paused (not counted).
- [ ] In-game check: farm a few minutes, compare the Haul with what the vendor pays.
