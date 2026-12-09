# 03: Module Tab

**What to build:** The LockedOut tab in the Hub replaces the placeholder: the current character's Entries (instance name, entered at, "free in mm:ss"), the count "n/5", a remove button per Entry, an "Add Entry" button for a missed one, and below that the account's other characters with "n/5, next free in …". Empty state explains what the Module counts.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Tab page in the same size and flat look as the other Module Tabs, in the LockedOut accent.
- [ ] Entry list with live countdowns while the tab is open; Entries that free up disappear.
- [ ] Remove and Add Entry change the store (pure functions, test-first); the tooltip follows.
- [ ] Other characters listed, those with no counted Entry shown as 0/5 or left out (decide; note it in the Module SPEC).
- [ ] Smoke test drives the tab through the Core's Hub: list, remove, add, other characters, empty state.
- [ ] In-game check.
