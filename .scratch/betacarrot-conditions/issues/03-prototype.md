# 03: HTML prototype of the Conditions editor and the zone picker

**What to build:** A throwaway, clickable HTML prototype (use `/mattpocock-skills:prototype`) at `D:\T3Code\WoWForever\betacarrot-conditions-prototype.html` (local file in the WoWForever folder, not an artifact) that shows BetaCarrot's tab at the new page size (838×489 inside an 840×560 Hub, flat Omny style, orange accent): the Situation list (scrolls, "+ New", "+ Preset", active dots, Up/Down), the **Gear** / **Conditions** sub-views, the Conditions editor (add/remove a Condition of the five building blocks, values, "not", rename, delete, "Reset to Preset"), and the zone picker (search, groups Eastern Kingdoms / Kalimdor / Dungeons / Raids / Battlegrounds, ticks, "Add current zone", manual entry by name or ID). Fake data is fine. Rules: `../spec.md` (all Q's).

**Blocked by:** 02 (for the real page size)

**Status:** resolved

- [x] Prototype file written, opens in a browser without a server, all interactions clickable.
- [x] Short list of open UI questions it raised (in Comments).
- [x] **Stop for the user's review**: the user clicks through it and approves or asks for changes. Ticket 06/07 build what was approved; record the approved decisions in Comments and in `../spec.md`.

## Comments

### 2026-12-06 – prototype built, waiting for the user's review

Prototype: `D:\T3Code\WoWForever\betacarrot-conditions-prototype.html` (one local file, no server; state in memory only). BetaCarrot's tab in the 840×560 Hub (page 838×489), flat Omny style, orange accent. All 11 Presets (Desert with its 9 Places) plus one own Situation "Riding, not Tanaris" (Mounted + not Place {Tanaris}) on top of the Priority. A fake **test world** below the Hub (zone, subzone, mounted, fishing pole, mouseover) drives the active dots and "Active now"; a state panel shows the resolved gear per slot and the selected Situation's data. The Conditions sub-view comes in three variants (`?variant=A|B|C`, bar at the bottom or ←/→):

- **A – Condition rows:** one row per Condition (block, is / is not, values, ×), "+ Add Condition" menu, zone picker as a window.
- **B – Building blocks + detail:** the five blocks as a palette on the left, Conditions as lines, the selected one edited below, zone picker inline.
- **C – Fixed grid:** all five blocks always shown, each Ignore / Is / Is not with its values inline, zone picker as a window.

Open UI questions (recommendation in brackets):

1. Which Conditions variant? [C: no menu, no nested scrolling, all five blocks visible; simplest in Lua]
2. At most one Condition per building block (no "Place X and not Place Y")? [Yes; OR within a block covers the cases]
3. Zone picker as a window over the right side of the page, or inline? [Window, as in Q10; closes with x, Esc or selecting another Situation]
4. A typed name or number that is in the Zone List (e.g. "Tanaris", "1446", "Tausend Nadeln"): tick the list entry instead of adding a NAME/ID entry? [Yes, with a short message saying so]
5. "Add current zone" in a zone that is in the list ticks the list entry; only zones the list does not know become a HERE entry (map ID + instance ID + name, no subzone). [Yes]
6. Typed and current entries: chips with a NAME / ID / HERE tag, and a "Your entries" group at the top of the picker to untick them. [Yes]
7. A Condition with no values (Instance Type, Gathering, Place empty) is shown in red and never holds, so the Situation is inactive. [Yes]
8. "+ New": "New Situation" (numbered if taken), on top of the Priority, opens Conditions with the name field focused; without Conditions it is never active and the hint says so. [Yes]
9. Rename inline in the heading (click the name or "Rename", Enter saves, Esc cancels); an empty or duplicate name keeps the old one; max 28 characters. [Yes]
10. Delete asks in a popup inside the Hub; a Preset comes back from "+ Preset (n)" with its Preset Conditions, empty gear, at its Default Priority place (above the next existing Situation, like `normalizeOrder`). "+ Preset" is greyed out when nothing is deleted. [Yes]
11. Priority "Reset" with own Situations: they stay on top in their order, the Presets go back to the default order. [Yes]
12. The Paused switch moves to the footer (right, where the Plaguelands switch was); the heading row gets Rename / Delete on the right. [Yes]
13. "Reset to Preset" only shows when the Conditions differ from the Preset and resets only the Conditions (name and gear stay). [Yes]
14. The hint under the heading becomes a generated summary of the Conditions ("Active when mounted and in Durotar, The Barrens, Thousand Needles +6."), replacing the fixed HINT texts. [Yes]
15. Open World keeps a Conditions sub-view with a short text (always active, no Conditions) instead of hiding the sub-tab; the list shows no marker for own vs. Preset Situations (the Conditions view shows PRESET / PRESET, CHANGED / OWN SITUATION). [Yes]
16. The selected sub-view (Gear / Conditions) stays when switching Situations; the list is 200 px wide (was 180) for longer own names. [Yes]

### 2026-12-06 – approved by the user (via the orchestrator)

- **Variant C** (fixed grid of all five building blocks, Ignore / Is / Is not, values inline, zone picker as a window). Variants A and B are rejected; the prototype now opens on C (A and B stay reachable only via `?variant=A|B`, the switcher bar is gone).
- Questions 2–16 are decided as recommended above; Q2 means **at most one Condition per building block** (spec Q20).
- Added for ticket 04: Battleground lands in a saved Priority directly above the higher of Desert and Mounted, so Mounted never wins in a battleground (spec Q21).
- Everything is written down in `../spec.md`, section "Approved UI (ticket 03, 2026-12-06)"; tickets 04, 06 and 07 point to it. The prototype file stays outside the repo: `D:\T3Code\WoWForeveretacarrot-conditions-prototype.html`.
