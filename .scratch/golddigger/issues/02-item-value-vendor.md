# 02: Item Value at the vendor price

**What to build:** Every item the player loots during a running Session (enemies, chests, herbs, ore, skinning) is added to the Session with its count and its **Item Value** at the vendor price, and counts in the **Haul** and **Rate** the window shows.

**Blocked by:** 01 (and its in-game check of the loot events)

**Status:** resolved

- [x] Looted items read behind the adapter (own loot only; not crafted, bought, traded, mailed, quest rewards).
- [x] Pure, test-first Item Value: vendor price × count, 0 when the item has none; fixed at loot time. The item's sell price comes from the game's item info; an item whose info is not loaded yet is valued once it is.
- [x] The Session stores per item: ID, link, count, value, price source ("vendor").
- [x] Smoke test: loot stacks, a grey item, an item without a price, loot while paused (not counted).
- [ ] In-game check: farm a few minutes, compare the Haul with what the vendor pays.

## Comments

### 2026-12-09: built (GoldDigger 0.3.0), before the in-game check of ticket 01

Built on the best-known client behaviour, as ticket 01 reads looted money; the user decided not to wait for the in-game check. Nothing here is verified on Forever yet.

**What was built**

- `Core/LootText.lua` (pure, test-first): `LootText.Read(text, formats)` reads the player's own item message into `{ kind, link, id, count }`. The one place that knows the message's shape. `Core/ClientText.lua`: the client-text-to-pattern step, taken out of `MoneyText.lua` and now shared by both (it also returns the placeholders' letters, so `%2$d ... %1$s` works).
- `Core/ItemValue.lua` (pure, test-first): `ItemValue.Of(prices, count)` returns the value and the price source. `prices` is `{ vendor }`; ticket 03 adds fields (`auction`, tradable) and one rule.
- `Core/Session.lua`: `items`, `AddItem(s, item, prices)`, `Value(s, id, prices)`, `Pending`, `ItemsValue`; `Haul` = money + Item Values. `Core/Sessions.lua`: `AddItem`, `Value` (every Session of the account), `Pending`; stored items checked at load. 73 pure tests.
- `Adapter/Game.lua`: `ITEM_EVENT` (`CHAT_MSG_LOOT`), `LootTexts()`, `LootedItem(message)`, `ItemPrices(id)` (`C_Item.GetItemInfo` or `GetItemInfo`, 11th result, guarded), `Register(frame, event)` and `ITEM_INFO_EVENT` (`GET_ITEM_INFO_RECEIVED`).
- `Main.lua`: counts the item, values waiting items, `/gd debug` lines. The Session window and the tab show the full Haul (they read `Session.Haul`; no layout change).
- Smoke test: stacks, the same item again, a grey item, an item without a price, another player's loot, a quest reward / bought item, a crafted item, a secret message, loot while paused, an item the client does not know yet (valued by the event, after a `/reload`, and at the next login), `/gd debug`, stop with items.
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, one line each in `README.md` and `docs/DEVELOPMENT.md`. TOC version 0.3.0.

**Decisions**

- Counted: the kind **loot** only (`LOOT_ITEM_SELF`, `LOOT_ITEM_SELF_MULTIPLE`: "You receive loot: ..."). Not counted: **pushed** (`LOOT_ITEM_PUSHED_SELF*`, "You receive item: ...": quest rewards, bought items) and **created** (`LOOT_ITEM_CREATED_SELF*`, "You create: ...": crafted). Both are still read, so `/gd debug` can say "not counted: no loot (pushed)". If Forever says "You receive item" for something that is loot (to see in game), moving that text to the kind "loot" in `Adapter/Game.lua` (`ITEM_TEXTS`) is the whole change.
- The client says "You receive loot" for everything taken from a loot window, so these count too: a roll won in a group, fishing, pickpocketing, an opened lockbox or clam, disenchanting. Not asked for, not avoidable from the message alone; open for the user (disenchanting an item looted in the same Session counts both).
- The Session holds a list, one entry per item ID and price source (so ticket 03 can hold the same item at "vendor" and "auction"); the link is the first one seen (random-suffix items of one ID share it). `value` is the whole entry's, not one item's.
- An item whose info is not loaded: counted at once without value and source, 0 in the Haul until valued: by `GET_ITEM_INFO_RECEIVED`, by the same item looted again, or at the next load. Also when the call fails or the price is secret. This completes a Session stopped meanwhile too, the one case in which a saved Session's Haul changes later (story 11); for ticket 03 it means such an item gets the auction price of that later moment.
- The price is read by item ID, not by link.
- `GoldDiggerDB.version` stays 1: `items` is only added; a Session stored before gets an empty list at load.
- `GET_ITEM_INFO_RECEIVED` is not in the `/gd debug` event list (it fires for every item any AddOn asks about); it has its own line.
- `/gd debug` keeps the last item message of the player's own (other players' loot does not overwrite it).
- Code review (Standards + Spec) fixed: a later valued item lost its place in the list; a failed or secret price read fixed the item at 0 for good; a waiting item was not valued when the same item was looted again; other players' loot overwrote the debug line; `Price` as a name for giving an Item Value (GLOSSARY: avoid) became `Value`; stored items with a count of 0 are dropped.
- Not built, known: a literal `%%` in a client text is not read; an item the client can never load is asked for again at every load.

**In-game checklist**

1. Install (`install.ps1`), `/reload`, `/gd start`.
2. Loot one item from an enemy, then `/gd debug`: `CHAT_MSG_LOOT = registered, seen ..., not secret`, and `last own item message = [link] x1, item N, loot, value ... (vendor), counted`. If it says `none read ...` although the event was seen: compare the `last:` text with the `item texts` line (the client words it differently: report both).
3. Loot a stack (cloth), a herb or ore node, skin something, open a chest: each `loot`, with the right count. If one says `pushed` and is not counted, report which.
4. A grey item: the Haul grows by what the vendor pays (tooltip sell price x count). A quest item: counted with value 0c.
5. Accept a quest reward, buy something, craft something: `/gd debug` says `not counted: no loot (pushed)` / `(created)`, the Haul does not change. (Or no item message at all.)
6. In a group: another player's loot is not counted.
7. Pause, loot an item: `not counted: Session paused`. Resume.
8. Farm a few minutes, note the window's Haul, sell everything looted to a vendor: the gold gained (plus the looted money) equals the Haul.
9. `/gd debug`: `GET_ITEM_INFO_RECEIVED = registered, items waiting for their prices = none`. If items wait for long, report the IDs.
10. `/reload` with items in the Session: the Haul is the same.
