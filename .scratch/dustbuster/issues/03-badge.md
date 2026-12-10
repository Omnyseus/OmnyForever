# 03: The Badge in the bags

**What to build:** Every item with a Verdict shows its Badge in the top right corner of its icon in the bags: "DE" violet, "V" gold, "AH" light blue, "?" grey. EllesmereUIBags through its overlay API; Blizzard's bags best effort. Refreshed when prices (Auctionator DB update), skills or settings change.

**Blocked by:** 01

**Status:** resolved

- [x] Pure: Badge text and colour per Verdict.
- [x] EllesmereUIBags painter (`EUI_Bags.RegisterItemOverlayIcon`), only bags 0–4, parented to `btn._textOverlay`, own table of Badges.
- [x] Blizzard container buttons, guarded.
- [x] Smoke test with a fake EllesmereUIBags.

**In-game checklist**
1. Open the bags (EllesmereUIBags): DE/V/AH/? on the right items, nothing on others; the item level, count, bind text and protect lock stay readable.
2. Move an item: the Badge moves with it; an emptied slot has none.
3. List view of EllesmereUIBags: Badge on the row's icon.
4. Bank: no Badges.
5. After an auction house scan, a "?" turns into a Verdict (after reopening the bags at the latest).

## Comments

### 2026-12-10: built (DustBuster 0.3.0), not yet checked in game

**What was built**

- `Core/Badge.lua` (pure, test-first): the Badge text and colour key per Verdict.
- `UI/Badges.lua`, after ForeverLevelingBiS' `BagMarks.lua`: a weak table of the buttons painted (host, bag, slot, item ID, bound) and their Badge texts, nothing kept on the secure buttons. EllesmereUIBags through `EUI_Bags.RegisterItemOverlayIcon("DustBuster", fn)` on `btn._textOverlay`; Blizzard's container frames through `UpdateItems` (or `ContainerFrame_Update` on older clients). Bags 0–4 only. Hooked at `PLAYER_LOGIN`.
- Repainted: on Auctionator's DB update (`RegisterForDBUpdate`), on skill changes, and per item on `GET_ITEM_INFO_RECEIVED` (an item not loaded yet gets its Badge when its data arrives). Hidden buttons are left until their bag paints them again. Settings (ticket 05) will call `Badges.Repaint()` too.
- `Adapter/Game.lua`: `Game.Slot(bag, slot)` / `Game.SlotInfo(info)` (item ID and bound, secret-checked), used by the Badges and the bag tooltips.
- `/dust debug`: "Badges on: EllesmereUIBags = …, Blizzard bags = …".
- Smoke: fake EllesmereUIBags API and Blizzard container frame: DE / nothing / bank / placeholder / secret ID / ? after prices vanish / AH only when unbound / no Badge on a soulbound item without skill / a late item / Blizzard slot emptied.

**Decisions**

- Badge: 10 pt outlined text, top right (-1, -2). DE violet (a lighter violet than the accent, to read on the dark icons), V gold, AH light blue, ? grey.
- Code review fixed: item ID and bound from EllesmereUI's data now pass the secret check; the appraisal inside the bags' update is guarded; one container call per slot instead of two; hidden buttons are not repainted.

### 2026-12-10: Badge moved to the bottom right (DustBuster 0.5.1)

In game the Badge in the top right corner ran into EllesmereUI's item level ("45" plus "AH"). Now bottom right, the stack count's place: armor and weapons never stack, so it is free on every item with a Badge. In-game check: the Badge next to the bind text ("BoE") on a narrow icon, both readable.
