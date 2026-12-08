# 02: Bigger Hub (840×560) and the page size as a Core value

**What to build:** The Omny Forever Hub (`OmnyForever/UI/Hub.lua`, now 600×404) grows to **840×560**. The Core exposes the Module page size (e.g. `OmnyForever.PAGE_W`, `OmnyForever.PAGE_H`, or a function) instead of every Module hard-coding 598×333. Every Module Tab (BetaCarrot, UwUnravelator, NeedyGreedy, LootBoss, Arcade) reads it; Modules whose layout is built for 598×333 keep it and centre it on the bigger page for now (BetaCarrot may already stretch its sidebar/slot area if cheap, but its real redesign is ticket 06). The Overview should look fine at the new size. Rules: `../spec.md` (Q15/Q19).

**Blocked by:** 01

**Status:** resolved

- [x] Core: new size, page size published; Hub position saved as before (an old saved position must not push the bigger window off screen: clamp it).
- [x] All five Module Tabs use the Core value; nothing is cut off or misplaced at 840×560 (check each tab's smoke test; centred layouts).
- [x] Omny Forever GLOSSARY/SPEC and each touched Module's SPEC mention the page size source; PLAN "Open" notes about the hard-coded size resolved.
- [x] Version bumps (Core minor; Modules patch). Tests green, `install.ps1` run.
- [x] Note the in-game check for the user: `/omny`, every tab, drag, `/reload`.

## Comments

### 2026-12-06 – built (Claude)

**Files**
- Core: `OmnyForever/UI/Hub.lua` (840×560; publishes `OmnyForever.PAGE_W/PAGE_H` = 838×489, derived from the Hub size; new `OmnyForever.PageArea(page, w, h)`; the saved position is clamped when the Hub is built), new `OmnyForever/Logic/Position.lua` (pure `Position.Clamp`) + `tests/position_spec.lua` (test-first, 5 tests), `OmnyForever.toc` (loads it; 0.3.0), `tests/harness.lua`, `tests/run.lua`, `tests/smoke.lua` (Hub size, page size, clamp of an old position on a 1366×768 screen, PageArea).
- BetaCarrot `UI/Tab.lua` (reads `OmnyForever.PAGE_W`; 1.4.1). UwUnravelator `UI/Tab.lua` (reads `PAGE_W/PAGE_H`; 0.2.1). NeedyGreedy, LootBoss, Arcade `UI/Tab.lua` (layout in a centred 598×333 `PageArea`; NeedyGreedy 0.1.1, LootBoss 0.2.1 incl. `App.VERSION`, Arcade 0.1.1). Each Module's `tests/smoke.lua` checks the 840×560 Hub and its page layout.
- Docs: root `GLOSSARY.md` (Module Tab: size from the Core), `docs/SPEC.md` (Hub size, Core API table, `OmnyForeverDB.hub` clamp, BetaCarrot/UwUnravelator tab), `docs/PLAN.md` (the two "Open" notes about the hard-coded size struck through; new "Hub 840×560" entry), the SPECs of all five Modules.

**Decisions beyond the spec**
- **UwUnravelator stretches** instead of centring (Q19 said "the other Modules centre their current layout for now"): its tab was already built from `PAGE_W/PAGE_H`, and centred its full-height info column turned into a floating block (found in the code review). Now the info column runs the full 489 px, the Craft Choices list takes the rest of the width and shows 12 rows instead of 7.
- NeedyGreedy fills the whole page with its panel colour and its Clear History popup dims the whole page, not only the centred 598×333.
- The page size is derived in `UI/Hub.lua` from the one fixed Hub size (840×560), not stored as a second constant. Centred Modules use the Core helper `PageArea` rather than each computing offsets.
- The clamp only changes where the Hub is placed; `OmnyForeverDB.hub` keeps the old value until the Hub is dragged. `SetClampedToScreen(true)` stays as well (the clamp is the explicit safeguard the ticket asks for, whether or not the client clamps anchored frames itself).
- Scrolling with the mouse wheel in NeedyGreedy/LootBoss/Arcade only works inside the centred 598×333 area (their redesign is not part of this ticket).

**In-game check (needs a client restart: the Core's TOC gained `Logic\Position.lua`)**
1. Restart the client, log in. `/omny` → the Hub is 840×560, fully on screen even where the old (smaller) window was saved; the Overview rows span the width, notes and statuses readable.
2. Every tab: **BetaCarrot** (sidebar full height, 11 Situations, slot columns wider, the item picker of the right column (weapons/trinkets) stays inside the Hub, footer across the full width); **UwUnravelator** (info column full height, nothing clipped; list up to 12 rows, wheel scrolls beyond); **NeedyGreedy**, **LootBoss**, **Arcade** (their old layout centred, nothing cut off, NeedyGreedy's Clear History popup dims the whole page).
3. Drag the Hub to a corner, `/reload`, `/omny` → same place. Drag it partly off screen (as far as the client lets you), `/reload` → it comes back fully on screen.

