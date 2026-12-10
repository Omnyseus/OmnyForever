# 04: Disenchants and Gain

**What to build:** Each Disenchant is logged (item, Bucket, vendor price, Materials with their prices at that moment, Gain). The Module Tab shows the Gain for the Session, today and in total with counts, and the newest Disenchants. The Minimap Button tooltip says "Today +1g 20s (14 disenchants)".

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Pure, test-first: Disenchant log (record, Gain, totals Session/Today/Total, cap 5000), Session start per character.
- [ ] Detection: cast start of spell 13262 → locked bag item; success → next loot window within 5 s → Materials. Game clock, no `C_Timer`. `/dust debug` shows each step.
- [ ] Module Tab: Gain cards, newest Disenchants.
- [ ] Minimap Button tooltip section.

**In-game checklist**
1. Disenchant a green: chat-free; the tab lists it with the Materials and the Gain; `/dust debug` shows the steps (cast item, success, loot).
2. With auto loot on and off.
3. `/reload`: Session total stays; relog: Session starts at 0, Today stays.
4. The Minimap Button tooltip shows today's Gain.
5. A cancelled cast (move) logs nothing.
