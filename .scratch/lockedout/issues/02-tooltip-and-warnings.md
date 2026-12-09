# 02: Minimap tooltip and chat warnings

**What to build:** The Minimap Button tooltip gets a LockedOut section for the current character: "Instances n/5" and, when at least one Entry is counted, "next free in mm:ss". When a new Entry brings the character to 4/5, a chat line says one Entry is left; at 5/5 a chat line says the Limit is reached and when the next Free Slot comes.

**Blocked by:** 01 (and its in-game check: the counting rule must be settled)

**Status:** ready-for-agent

- [ ] Tooltip section registered with the Core, built from the Entry store; the text is a pure function (test-first).
- [ ] The countdown is current whenever the tooltip opens.
- [ ] Warnings at 4/5 and 5/5 through the Core's Printer, once per reached count; not repeated on a reload or on re-entering the same instance.
- [ ] Smoke test: tooltip text at 0, 3 and 5 Entries; warnings fire once.
- [ ] In-game check: tooltip and both warnings during a real run of 5 resets.
