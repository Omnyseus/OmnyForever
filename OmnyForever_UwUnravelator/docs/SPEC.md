# UwUnravelator – Spec (outcome of the grilling session, 2026-12-01)

Vocabulary: see `../GLOSSARY.md`. Use those terms in code, comments and UI. UI language: English.

## Goal
When the player looks at a **Crafted Item** (in the auction house or anywhere else), show what its **Reagents** cost, so "buy it or craft it / have it crafted" can be decided at a glance.

## Platform facts (verified 2026-12-01 in the installed AddOns)
- Client WoW Forever 1.60.1, `## Interface: 16001`, AddOns folder `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`.
- Auction house is the modern `Blizzard_AuctionHouseUI` (`AuctionHouseFrame`).
- **Recipes** come from AtlasLoot Forever (`AtlasLootClassic`, `Data\Profession.lua`, loaded by `AtlasLootClassic_Forever.toc`). It contains Classic and Forever-only recipes (e.g. spell 1257465 Runecloth Reagent Bag). Public functions on `AtlasLoot.Data.Profession`:
  - `GetCraftSpellForCreatedItem(itemID)` → spellID
  - `GetProfessionData(spellID)` → `{ createdItemID, prof, minSkill, low, high, {reagentIDs}, {reagentCounts}, numCreated? }` (`[8]` = **Yield**, default 1)
- **Prices** come from Auctionator's stable API (`Auctionator.API.v1`, callerID `"UwUnravelator"`):
  - `GetAuctionPriceByItemID` → copper or nil (**AH**)
  - `GetAuctionAgeByItemID` → days since seen, nil if > 21 or never (**Stale Price**)
  - `GetVendorPriceByItemID` → merchant buy price, cached whenever the player opens a merchant (**Vendor**)
  - `MultiSearch(callerID, terms)` → searches the AH (AH must be open)
- Read from the AtlasLoot source (2026-12-01): `PROFESSION` is filled when `Data\Profession.lua` loads (it is in `AtlasLootClassic_Forever.toc`, not load-on-demand), and `GetCraftSpellForCreatedItem` / `GetProfessionData` only read that table, so they do not depend on AtlasLoot's init. Only `GetRecipeForCreatedItem` (the teaching item) needs the init; UwUnravelator does not use it. If several Recipes create an item, `GetCraftSpellForCreatedItem` returns whichever `pairs()` visits last.
- Verified in game with `/uwu debug` (2026-12-02):
  - `AtlasLoot.CURRENT_VERSION_NUM = 1` (Classic rows). Classic item 12425 → spell 16649 (20x Thorium Bar, 1x Star Ruby); Forever-only item 254079 → spell 1257465. `[8]` was nil for both (→ Yield 1).
  - `/uwu [Imperial Plate Bracers]` printed a correct Breakdown (Thorium Bar priced `via Thorium Ore`, Margin red).
  - Auctionator API v1 present; AH price + age and the vendor cache (Coal 450c) work.
  - Item API under `C_Item`; `C_Item.RequestLoadItemDataByID` exists.
  - Tooltip hook: `TooltipDataProcessor.AddTooltipPostCall` exists, `GameTooltip`'s `OnTooltipSetItem` script does **not** → Slice 3 uses `TooltipDataProcessor`.
  - Events `MODIFIER_STATE_CHANGED` and `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` exist; `C_AuctionHouse` exists.
  - `AuctionHouseFrame` methods: `GetBrowseResultsFrame, GetBrowseSearchContext, GetBrowseSortOrderState, SelectBrowseResult, SendBrowseQuery, SendBrowseQueryInternal, SetBrowseSortOrder`. `AuctionHouseFrame.BrowseResultsFrame`: `GetNumBrowseResults, OnBrowseResultSelected, OnBrowseSearchStarted, OnCategorySelected, UpdateBrowseResults`. `BrowseResultsFrame.ItemList`: `GetSelectedEntry, SetSelectedEntry, SetSelectedEntryByCondition, SetSelectionCallback` → Slice 4 follows the selection via `hooksecurefunc(AuctionHouseFrame, "SelectBrowseResult", …)` (browse result carries `itemKey.itemID`).
- Slice 3 in game (2026-12-02): Summary shows in bag and AH tooltips, Shift switches to the Breakdown and back, `GameTooltip:RefreshData` / `:GetItem` exist, no stutter.
- Still unverified: whether the font has glyphs for ≥/≤ (keep `>=`/`<=`).
- Slice 4 still unverified in game: that Blizzard's own browse-result click goes through `AuctionHouseFrame:SelectBrowseResult` (hooked on the instance), that `MultiSearchExact` finds the Reagents, and that the prices refresh after a search (only `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` is listened to; `..._ADDED` for further result pages is not verified to exist, and registering an unknown event errors).

## Behaviour
1. **Dependencies**: AtlasLootClassic and Auctionator are required (`## Dependencies`). No own AH scanning.
2. A **Breakdown** exists for every item that any AtlasLoot **Recipe** creates, known by the player or not. If several Recipes create the item, use the one AtlasLoot returns.
3. **Unit Price** per **Reagent** = cheapest of the available **Price Sources**:
   - **AH**: Auctionator auction price.
   - **Vendor**: Auctionator vendor cache, else the built-in table of common vendor reagents (Flux, Coal, threads, vials, dyes, salt, …).
   - **Craft** (only for **Intermediates**, one level deep): Craft Cost of the Intermediate from its own Reagents' AH/Vendor prices; any Recipe counts, including transmutes with cooldowns and Recipes the player doesn't know.
   Changed 2026-12-02 with the user: an Intermediate is **bought** (cheapest of AH/Vendor) unless the player made a **Craft Choice** for it; then Craft is used even if dearer. Without any buy price it falls back to Craft; a Craft Choice whose own Reagents are unpriced falls back to buying. The option not chosen is kept on the Reagent as `alternative`.
   The chosen source is shown (`vendor`, `via Thorium Ore` in chat/tooltip; the Breakdown Panel shows a lit "Craft" toggle instead of the via text, with both options in the toggle's tooltip); AH is the unmarked default.
4. **Unpriced Reagent**: Unit Price and Line Total show "?"; Craft Cost is shown as ">= X ?" and Margin as "<= X ?" (a lower-bound cost makes the Margin an upper bound). ASCII on purpose: the default WoW font has no glyph for the ≥/≤ signs.
5. **Craft Cost** and **Margin** are per single Crafted Item (Line Totals ÷ **Yield**). Margin green if ≥ 0, red if < 0; no Margin without an AH Price.
6. **Stale Price**: AH price age ≥ 3 days → grey "(Nd)" after the price.

## UI
- **Item Tooltip** (any Crafted Item tooltip): **Summary** lines `Craft cost`, `AH price`, `Margin`; with Shift held, also one line per Reagent: `5x Thorium Bar   1g 20s each   6g 00s  via Thorium Ore`.
- **Breakdown Panel**: docked to the right of `AuctionHouseFrame` (parented to it, so it opens and closes with the auction house), shows the Breakdown of the item selected in the browse results; a hint before the first selection and for non-Crafted Items. Clicking a Reagent row searches it in the AH via Auctionator; a "Search all reagents" button searches all Reagents plus the Reagents of their Intermediates (so the Craft price refreshes too). Both use `MultiSearchExact` (same API as `MultiSearch`, but exact names: a plain search for "Linen Cloth" also lists "Bolt of Linen Cloth"); Auctionator switches to its Shopping tab for the results. Uncached names are requested and not searched ("try again"). The panel re-renders 0.5 s after `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` (Auctionator stores the new prices on that event) and 1 s after a render with uncached names.
  - Built when `Blizzard_AuctionHouseUI` loads (`ADDON_LOADED`), with `AUCTION_HOUSE_SHOW` and a check at load time as fallbacks; follows the selection via `hooksecurefunc(AuctionHouseFrame, "SelectBrowseResult", …)` → `browseResult.itemKey.itemID`.
- **Module Tab** in the Omny Forever Hub (since 2026-12-05, `UI/Tab.lua`; `/omny`, then the pink "UwUnravelator" tab): left, what the Module does and where to find it (Item Tooltip, Breakdown Panel, the `/uwu` commands); right, filling the rest of the Core's page (`OmnyForever.PAGE_W`/`PAGE_H`, 838×489 in the 840×560 Hub), every **Craft Choice** (icon, name in quality colour, by name; uncached names show as `item:<id>`, are requested and the list renders once more a second later) with a "Remove" button per entry (= buy that Intermediate again). `App.SetCraftChoice` re-renders whichever of Breakdown Panel and Module Tab is shown, so a Remove shows in an open panel and a Craft toggle in the open tab at once. 12 rows (as many as fit the page height), the mouse wheel scrolls a longer list ("1-12 of 15 - scroll for more"); an empty list says how to make a Craft Choice. The list model is pure (`Core/CraftChoices.lua`, tested). No section in the Omny Minimap Button tooltip (no state worth a glance there).
- `/uwu` toggles the Breakdown Panel (hidden stays hidden across auction house visits until the next `/uwu`, not saved across reloads; before the first auction house visit it only prints a hint), `/uwu <itemlink>` (or an itemID) prints a Breakdown to chat, `/uwu debug` prints the API checks above. Uncached item names are requested first; the Breakdown is printed a second later (names still missing then show as `item:<id>`). A Recipe with a Yield > 1 says so in the Craft Cost label, in chat and tooltip ("Craft cost (per item, makes 5)").

## Storage
`## SavedVariables: UwUnravelatorDB` (per account): `craft[itemID] = true` for each **Craft Choice**, toggled in the Breakdown Panel, removed there or in the Module Tab.

## Architecture
A **Module** of Omny Forever since 2026-12-05 (see `../../docs/SPEC.md`): AddOn folder `OmnyForever_UwUnravelator`, `## Dependencies: OmnyForever, AtlasLootClassic, Auctionator`, installed by the repo root's `install.ps1`; flat UI blocks (`UI/Style.lua` = `OmnyForever.NewStyle` with the pink accent) and the chat print (`OmnyForever.Printer`) come from the Core.

Same shape as BetaCarrot: `Core/` pure Lua without WoW API (Breakdown calculation, price choice, money formatting, Breakdown as text rows for chat and tooltip: `Core/BreakdownText.lua`; the Module Tab's Craft Choices list: `Core/CraftChoices.lua`), tested outside the game with LuaJIT; `Adapter/` thin wrappers for AtlasLoot, Auctionator and item info; `UI/` tooltip, Breakdown Panel and Module Tab. Recipes and prices reach Core through injected lookup functions so tests can stub them.
