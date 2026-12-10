# 03: The Badge in the bags

**What to build:** Every item with a Verdict shows its Badge in the top right corner of its icon in the bags: "DE" violet, "V" gold, "AH" light blue, "?" grey. EllesmereUIBags through its overlay API; Blizzard's bags best effort. Refreshed when prices (Auctionator DB update), skills or settings change.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Pure: Badge text and colour per Verdict.
- [ ] EllesmereUIBags painter (`EUI_Bags.RegisterItemOverlayIcon`), only bags 0–4, parented to `btn._textOverlay`, own table of Badges.
- [ ] Blizzard container buttons, guarded.
- [ ] Smoke test with a fake EllesmereUIBags.

**In-game checklist**
1. Open the bags (EllesmereUIBags): DE/V/AH/? on the right items, nothing on others; the item level, count, bind text and protect lock stay readable.
2. Move an item: the Badge moves with it; an emptied slot has none.
3. List view of EllesmereUIBags: Badge on the row's icon.
4. Bank: no Badges.
5. After an auction house scan, a "?" turns into a Verdict (after reopening the bags at the latest).
