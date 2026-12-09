# 03: Item Value at the auction house price

**What to build:** A looted item that can be traded and has an Auctionator price is valued at that price when it is higher than the vendor price. Without Auctionator, or without a price, nothing changes from ticket 02.

**Blocked by:** 02

**Status:** resolved

- [x] Own small Auctionator adapter (`Auctionator.API.v1.GetAuctionPriceByItemID`, guarded; prior art: UwUnravelator's `Adapter/Auctionator.lua`, no shared code).
- [x] Item Value rule extended test-first: tradable and auction price known → `max(vendor, auction)`; soulbound/quest items → vendor; price source recorded ("auction" or "vendor").
- [ ] How "can be traded" is read from the client is verified in game (bind type from item info; note the result in the Module SPEC). Built and shown by `/gd debug`; the check in game is open.
- [x] Smoke test with a fake Auctionator API (real signatures) and without Auctionator.
- [ ] In-game check: cloth/ore/herb valued at the auction price, a grey item at the vendor price.

## Comments

### 2026-12-09: built (GoldDigger 0.4.0), before the in-game checks of tickets 01, 02 and 05

Nothing here is verified on Forever yet. Status is `resolved` for the build; two boxes stay open for the check in game.

**What was built**

- `Core/ItemValue.lua` (pure, test-first): `ItemValue.Of(prices, count)` now takes `prices = { vendor, auction, bind }` and returns the auction house price × count with the price source "auction" when the item can be traded and that price is higher than the vendor price, else the vendor price with "vendor". `ItemValue.CanTrade(bind)` is the one place that reads the bind type. 81 pure tests (8 new).
- `Adapter/Auctionator.lua` (own, no shared code): `Auction.Price(id)` calls `Auctionator.API.v1.GetAuctionPriceByItemID("GoldDigger", id)` inside a pcall; nil and why ("no Auctionator", "error", "secret", "no price"). `Auction.Available()` for `/gd debug`.
- `Adapter/Game.lua`: `Game.ItemPrices(id)` also returns `bind`, the 14th result of `GetItemInfo` (nil when secret or no number).
- `Main.lua`: puts the three together for a looted item and for an item valued late. `/gd debug` got two lines: `last own item's prices = bind type N (name), can be traded | cannot be traded | taken as tradable, vendor X, auction Y | none (why), price source Z` and `Auctionator.API.v1 = present | MISSING`.
- Smoke test: the whole earlier run is without Auctionator (unchanged); then a fake API with the real signature (callerID first, errors on wrong types): auction above and below vendor, bound when picked up, quest item, no price, a later price for later loot, an item valued late, a secret price, an erroring API, a secret bind type, the same item at both price sources, the caller ID.
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, one line each in `README.md` and `docs/DEVELOPMENT.md`. TOC version 0.4.0. No change to `GoldDiggerDB` (an entry's `source` can now be "auction").

**Decisions**

- Can be traded: bind type 1 (when picked up) and 4 (quest) cannot; 0, 2 (when equipped) and 3 (when used) can, as looted.
- A bind type the client does not give (nil, no number, secret) counts as tradable. Reason: only an item that was on the auction house has an auction price, so this cannot overvalue in practice, and the other choice would silently value everything at the vendor price if Forever does not give the 14th result. `/gd debug` says "taken as tradable" then.
- Equal prices: price source "vendor".
- The item list of the tab (split into vendor-valued and auction-valued items) is ticket 04; the Session window shows the full Haul as before.
- Auctionator is asked for every item message of the player's own, also when it is not counted, so `/gd debug` can show the prices of any item.
- Code review (Standards + Spec) fixed: `/gd debug` showed no prices for an item valued late; a stale SPEC sentence; "can be traded" printed as a fact for an unknown bind type; no smoke case for a secret bind type.
- Not built, known: a secret vendor price keeps the item waiting at 0 even when Auctionator knows a price (ticket 02's decision, kept); Auctionator's price is used however old; an item valued at load before Auctionator's database is ready gets its vendor price (not seen in practice: Auctionator loads first as an optional dependency).

**In-game checklist**

1. Install (`install.ps1`), `/reload`. With Auctionator ticked and at least one auction house scan done: `/gd debug` says `Auctionator.API.v1 = present`.
2. `/gd start`, loot cloth, ore or a herb, then `/gd debug`: `last own item message = ... value N (auction), counted` and `last own item's prices = bind type 0 (none), can be traded, vendor X, auction Y, price source auction`. Y equals Auctionator's tooltip price for one, the Haul grew by Y × count.
3. Does the bind type line say a number? If it says `bind type not given, taken as tradable`, Forever does not give the 14th result: report it (the rule still works, see Decisions).
4. A grey item: `price source vendor` (`auction none (no price)`, or a price below the vendor price).
5. An item bound when picked up (a dungeon drop) and a quest item: `bind type 1 (when picked up)` / `4 (quest), cannot be traded`, `price source vendor`. If a quest item says another number, report item and number.
6. A green item bound when equipped: `bind type 2 (when equipped), can be traded`, valued at its auction price if Auctionator has one.
7. Untick Auctionator, `/reload`: `Auctionator.API.v1 = MISSING`, every item `price source vendor`, no error.
8. Note the result of 3, 5 and 6 in the Module SPEC ("Can be traded": verified) and tick the two open boxes.
