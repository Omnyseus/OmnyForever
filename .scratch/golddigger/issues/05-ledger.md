# 05: Ledger

**What to build:** GoldDigger records each character's gold per local calendar day (at login and whenever the gold changes; bags only). The GoldDigger tab shows the **Ledger**: the account's total, the gold per character, and the change over today, 7 days and 30 days.

**Blocked by:** 01 (independent of 02 to 04; touches the tab, so coordinate with 04)

**Status:** ready-for-agent

- [ ] Pure, test-first Ledger: record (character, day, gold), last value of a day wins; total; per character; change over today / 7 / 30 days (against the last value before that span, per character; a character first seen inside the span counts from its first value); format version.
- [ ] Gold read behind the adapter at login and on money changes.
- [ ] Ledger section in the tab: total, change line, character list sorted by gold.
- [ ] Smoke test: two characters, several days, days without a login.
- [ ] In-game check: log two characters, compare with their real gold.
