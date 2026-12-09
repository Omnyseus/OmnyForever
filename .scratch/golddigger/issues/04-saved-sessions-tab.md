# 04: Saved Sessions in the Module Tab

**What to build:** A stopped Session is saved with the zone it started in as its name, the character, the date, running time, Haul and Rate. The GoldDigger tab lists the saved Sessions newest first. A Session opens to its Haul split into money, vendor-valued items and auction-valued items, with the item list (icon, name, count, value). Each Session can be deleted (asks first).

**Blocked by:** 02 (03 adds the auction split; the tab shows it once 03 is in)

**Status:** ready-for-agent

- [ ] Saved Sessions store (pure, test-first): add on stop, list newest first, delete, format version.
- [ ] Tab page in the same size and flat look as the other Module Tabs: Start button (or the running Session's state), the list, expand to the split and items, delete with confirm, mouse-wheel scroll, empty state.
- [ ] Smoke test drives the tab through the Core's Hub: stop saves, list, expand, delete, a second character's Sessions shown with its name.
- [ ] In-game check.
