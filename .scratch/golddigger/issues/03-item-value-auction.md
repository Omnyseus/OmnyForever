# 03: Item Value at the auction house price

**What to build:** A looted item that can be traded and has an Auctionator price is valued at that price when it is higher than the vendor price. Without Auctionator, or without a price, nothing changes from ticket 02.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Own small Auctionator adapter (`Auctionator.API.v1.GetAuctionPriceByItemID`, guarded; prior art: UwUnravelator's `Adapter/Auctionator.lua`, no shared code).
- [ ] Item Value rule extended test-first: tradable and auction price known → `max(vendor, auction)`; soulbound/quest items → vendor; price source recorded ("auction" or "vendor").
- [ ] How "can be traded" is read from the client is verified in game (bind type from item info; note the result in the Module SPEC).
- [ ] Smoke test with a fake Auctionator API (real signatures) and without Auctionator.
- [ ] In-game check: cloth/ore/herb valued at the auction price, a grey item at the vendor price.
