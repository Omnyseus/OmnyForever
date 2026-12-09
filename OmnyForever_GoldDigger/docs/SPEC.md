# GoldDigger: spec

Terms: [GLOSSARY](../GLOSSARY.md). Feature spec and tickets: `.scratch/golddigger/` (grilled 2026-12-09). This file says what is built.

## Built (0.5.0, tickets 01 to 05)

- **Module**: registers with the Core (key and name "GoldDigger", lime accent `#B8E04A`, a Module Tab, no Minimap Button tooltip section). `GoldDiggerDB` per account. Auctionator is an optional dependency: with it, items are valued at the auction house price.
- **Session**: started, paused, resumed and stopped by hand (`/gd start|pause|resume|stop`, the tab's Start button, the Session window's buttons). One per character. Its running time leaves paused time out; its **Haul** is the looted money plus the **Item Value** of every looted item; its **Rate** is the Haul per hour of running time.
- **Looted items**: every item the player loots while the Session runs is held in it per item ID with its link, count, **Item Value** and price source. The Item Value is the auction house price × count (price source "auction") when the item can be traded and Auctionator knows a price above the vendor price; otherwise the vendor price × count (price source "vendor"), 0 for an item no vendor buys. Without Auctionator everything is at the vendor price. Fixed when looted.
- **Reload and logout**: a Session survives a `/reload` running (the reload counts). After a logout or disconnect it is paused as of the leaving and is there, paused, when that character logs in again.
- **Stop** saves the Session in `GoldDiggerDB.saved`.
- **Saved Sessions**: the tab lists the stopped Sessions of the account (every character's), newest first: the zone it started in, the character, date and time of its start, its running time, Haul and Rate. A click opens a Session (one at a time) to the parts of its Haul (money, vendor-valued items, auction-valued items; three rows) and its items, the most valuable first: icon, name, count, price source, Item Value; the mouse over an item shows its tooltip. The x of a row deletes the Session after a question. The mouse wheel scrolls the list.
- **Session window**: shown only while the character has a Session: running time, Haul, Rate, Pause/Resume, Stop. Movable by its title bar, position per account.
- **Ledger**: each character's gold (bags only) is recorded per local calendar day, at login, after every loading screen and whenever the gold changes; the last value of a day wins. From it: the account's total, the gold per character and the change over today, 7 days and 30 days.
- **Module Tab**: two columns. Left the Session (its state, a Start button) and below it the saved Sessions. Right the Ledger: total, the three changes (a gain green, a loss red), the characters sorted by gold (more than fit: the poorest summed in one "N more" row).
- `/gd` opens the Hub on the tab; `/gd debug` prints the loot events seen since load (registered or not, count, last arguments, secret or not), the money texts and the last money message, the item texts and the last item message of the player's own (item, count, item ID, kind, value, counted or why not) and the prices it was valued from, also when it was valued late (bind type and whether it can be traded, vendor price, auction price or why there is none, the price source chosen), whether Auctionator's API is there, the items waiting for their prices, the Session as stored with its items, and for the Ledger the gold as read now (or why it was not read) and what is recorded.

## How it works

- **Clock**: the wall clock (`time()`), so a Session's times mean the same after a reload or a client restart.
- **Looted money**: `CHAT_MSG_MONEY`, the player's own messages only ("You loot %s", "Your share of the loot is %s."), read with the client's own texts (`YOU_LOOT_MONEY`, `LOOT_MONEY_SPLIT`, `GOLD_AMOUNT`, `SILVER_AMOUNT`, `COPPER_AMOUNT`; English when a global is missing), so it does not depend on English (not read: a space as thousands separator, coin texts with plural forms). Counted only while the Session runs. Not the change of the gold total (that would include sales and repairs).
- **Reload or logout?** `PLAYER_LOGOUT` fires before both, so the Session only notes when the character left (`leftAt`; on disk it still says "running", its clock standing at the leaving). The first `PLAYER_ENTERING_WORLD` after load decides: `isReloadingUi` true lets it go on, anything else pauses every Session of the account as of its leaving. A running Session that never saw the leaving (a crash) is paused with the time it had when it last resumed.
- **Looted items**: `CHAT_MSG_LOOT`, the player's own messages only, read with the client's own texts (`Core/LootText.lua`, one pure function; if Forever sends looted items another way, it and `Game.ITEM_EVENT` / `Game.LootedItem` are what changes). Unverified on Forever until the in-game check. Each text has a kind:
  - **loot** (`LOOT_ITEM_SELF` "You receive loot: %s.", `LOOT_ITEM_SELF_MULTIPLE` "...%sx%d."): counted. The client says this for everything taken from a loot window: enemies, chests, herbs, ore, skinning, fishing, and also a roll won in a group, pickpocketing, an opened lockbox or clam and disenchanting.
  - **pushed** (`LOOT_ITEM_PUSHED_SELF(_MULTIPLE)` "You receive item: ..."): not counted. The client says this for an item handed to the player: a quest reward, a bought item.
  - **created** (`LOOT_ITEM_CREATED_SELF(_MULTIPLE)` "You create: ..."): not counted (crafted).
  Counted only while the Session runs. Traded and mailed items give no such message.
- **Item Value**: `Core/ItemValue.lua`, `ItemValue.Of(prices, count)` → value and price source. `prices` is what is known of one item: `{ vendor, bind, auction }`. `Game.ItemPrices(id)` reads `vendor` and `bind` (the 11th and 14th result of `GetItemInfo` / `C_Item.GetItemInfo`), `Main.lua` adds `auction` from `Auction.Price(id)`. The rule: the auction price when the item can be traded and that price is higher than the vendor price, else the vendor price.
- **Can be traded**: read from the item's bind type (`ItemValue.CanTrade`): 1 (bound when picked up) and 4 (quest) cannot; 0 (none), 2 (when equipped) and 3 (when used) can, as looted. A bind type the client does not give (nil, no number, secret) counts as tradable: only an item that was on the auction house has an auction price at all. Unverified on Forever whether the 14th result is the bind type: `/gd debug` shows it for the last looted item.
- **Auction price**: `Adapter/Auctionator.lua`, `Auctionator.API.v1.GetAuctionPriceByItemID("GoldDigger", id)` inside a pcall; no price when Auctionator is missing, the call errors, or the result is secret, no number or not above 0. The price is used as it is, however old. No shared code with UwUnravelator.
- **An item the client does not know yet** (its info is not loaded): counted at once, held without value and price source, and valued (with the auction price of that moment) when `GET_ITEM_INFO_RECEIVED` names it, when the same item is looted again and is known then, or at the next load (asked again for every waiting item); in the list it keeps its place. The same holds when the call fails or the price is secret. This also completes a Session stopped meanwhile (the one case in which a saved Session's Haul still changes). Until then it counts 0 in the Haul. A client without item info at all gives every item no vendor price and no bind type: an item is then worth its auction house price, if Auctionator knows one, else 0. A secret vendor price keeps the item waiting even when Auctionator knows a price (as decided in ticket 02).
- The other loot events (`LOOT_OPENED`, `LOOT_SLOT_CLEARED`, ...) are only watched for `/gd debug`.
- **Saved Sessions list**: `Sessions:Newest()` (the stored order turned round; a Session is saved when stopped, so the one stopped last is on top), `Sessions:Delete(session)`, `Session.Split(s)` and `Session.ItemRows(s)` (rows of equal value in the order first looted; the same item held at both price sources has two rows; an item still waiting for its prices comes last, shown as "not valued yet" with "?", and is in no part of the split). Which Session is open and how far the list is scrolled is not stored: a `/reload` shows the list closed, from the top. The list never scrolls past its last row; a clicked row stays where it is on the page when another Session closes above it. Item icons: `C_Item.GetItemIconByID` or `GetItemIcon`, a question mark when neither gives one. The date: `date("%Y-%m-%d %H:%M")` of the start, "no date" when the client gives none.
- **Gold**: `GetMoney()` at `PLAYER_ENTERING_WORLD` and on `PLAYER_MONEY`. Nothing is stored when the gold is secret or the client gives no character name or no date. A 0 read right after entering the world is not believed (the client may not know the gold yet); the gold is read once more 3 seconds later and that read counts, 0 or not.
- **Day**: a whole number, the days from 1970-01-01 to the local calendar date (`date("*t")`, `Ledger.Day`).
- **Change over N days** (today is 1): per character its gold now against its last value on a day up to today minus N, so days without a login do not matter; a character first seen inside the span counts from the first gold ever seen of it (`first`), so the gold it came with is no change. A character not played keeps its last gold in the total.

## GoldDiggerDB

```
version = 1
current = { ["First Surname"] = Session }   -- running or paused, one per character
saved   = { Session, ... }                  -- stopped, oldest first
window  = { point, relPoint, x, y }         -- the Session window's position
ledger  = { version = 1, characters = { ["First Surname"] = { first = copper, days = { [day] = copper } } } }
```

A Session: `state` ("running" | "paused" | "stopped"), `character`, `zone` (where it started), `startedAt`, `stoppedAt`, `banked` (running time before the current stretch), `resumedAt` (start of the current stretch), `leftAt` (the character left the world while it ran), `money` (copper), `items`. Times are seconds since 1970.

`items`: a list in the order first looted, one entry per item ID and price source: `{ id, link, count, value (copper, all of them together), source ("vendor" | "auction") }` (the same item can be held once at each); an entry without `value` and `source` waits for the item's prices. A Session stored before 0.3.0 gets an empty list at load; a stored entry that is no item is dropped. The format version stays 1 (the field is only added).

The Ledger keeps every day (one number per character and day played); nothing is pruned, a later chart can use it. A stored value that is no gold is dropped at load.

## Layout

`Core/` (pure: `ClientText.lua`, `ItemValue.lua`, `Session.lua`, `Sessions.lua`, `MoneyText.lua`, `LootText.lua`, `Format.lua`, `Ledger.lua`), `Adapter/` (`Game.lua`, `Auctionator.lua`: every call guarded), `UI/` (`Style.lua`, `SessionWindow.lua`, `Tab.lua`), `Main.lua` (`GoldDiggerDB`, events, `/gd`). Tests: `tests/run.lua` (pure), `tests/smoke.lua` (whole AddOn against a stubbed WoW API).
