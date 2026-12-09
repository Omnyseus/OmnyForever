# 05: Ledger

**What to build:** GoldDigger records each character's gold per local calendar day (at login and whenever the gold changes; bags only). The GoldDigger tab shows the **Ledger**: the account's total, the gold per character, and the change over today, 7 days and 30 days.

**Blocked by:** 01 (independent of 02 to 04; touches the tab, so coordinate with 04)

**Status:** resolved

- [x] Pure, test-first Ledger: record (character, day, gold), last value of a day wins; total; per character; change over today / 7 / 30 days (against the last value before that span, per character; a character first seen inside the span counts from its first value); format version.
- [x] Gold read behind the adapter at login and on money changes.
- [x] Ledger section in the tab: total, change line, character list sorted by gold.
- [x] Smoke test: two characters, several days, days without a login.
- [ ] In-game check: log two characters, compare with their real gold.

## Comments

### 2026-12-09: built (GoldDigger 0.2.0)

**What was built**

- `Core/Ledger.lua` (pure, test-first, 10 tests): `Record(character, day, copper)` (the last value of a day wins), `Gold`, `Characters` (the richest first, then by name), `Total`, `Change(today, days)`, `Day(year, month, day)`, kept in `GoldDiggerDB.ledger` with its own format version. `Core/Format.lua` got `Change` ("+1g 2s", "-7s").
- `Adapter/Game.lua`: `Gold()` (`GetMoney`, guarded, nil and the reason when missing, erroring, secret or no number), `Today()` (`date("*t")`), `After()` (`C_Timer.After`). `Main.lua` records at `PLAYER_ENTERING_WORLD` and on `PLAYER_MONEY`; `/gd debug` prints the gold as read now and what is recorded.
- `UI/Tab.lua`: two columns. Left the Session (as before); the saved Sessions list of ticket 04 gets the rest of that column (about 500 px wide, from 130 px down). Right the Ledger (290 px, full height): total, Today / 7 days / 30 days, the characters by gold.
- Smoke test: two characters over 11 days with days without a login, a change of gold, secret gold, a 0 at login, a `/reload`, no character name, no date.
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md`, one line each in `README.md`, `docs/SPEC.md`, `docs/DEVELOPMENT.md`. TOC version 0.2.0.

**Decisions**

- A day is stored as a whole number (days from 1970-01-01 to the local calendar date), so "N days ago" is a subtraction.
- Change over N days (today = 1): per character its gold now against its last value on a day up to today minus N. Each character also keeps `first`, the first gold ever seen of it, because only the last value of a day is kept: a character first seen inside the span counts from `first`, so the gold it came with is no change, and what it earns on its first day is.
- A character that is not played keeps its last gold in the total.
- Nothing is stored when the gold is secret, or the client gives no character name (no "?" entry as for Sessions: it would mix characters) or no date.
- A 0 read right after entering the world is not recorded (the client may not know the gold yet; it would become the character's `first` for good). The gold is read once more 3 seconds later and that read counts. Unverified whether Forever does this at all.
- The gold is also read after every loading screen, not only at login (same value, harmless).
- Every day is kept, nothing pruned (one number per character and day played; the later chart can use it).
- The change is three rows, not one line; a gain is green, a loss red. More characters than fit (15 rows, from the Core's page height): the poorest are summed in one "N more" row, no scrolling.
- The tab now refreshes every second while open, also without a Session, so "Today" turns at midnight.
- Code review (Standards + Spec) fixed: a date with a missing field could error; `/gd debug` wrote to the Ledger; the 0 at login; the spans lived in two files; the row count hard-coded the page height.
- Not built, known: the format version is written but there is nothing to migrate yet; the Ledger knows nothing of a renamed or deleted character (it stays in the list and the total).

**In-game checklist**

1. Install (`install.ps1`), `/reload`, `/gd`: the tab shows the Session on the left and the Ledger on the right. Total and the one character equal the gold in the bags; Today, 7 days and 30 days say 0c.
2. Buy or sell something at a vendor: the total and the character's gold follow at once, Today shows the difference (red for a loss, green for a gain).
3. `/gd debug`: `PLAYER_MONEY = registered, seen ...`, and `Ledger: gold = N copper, character = First Surname, day = N` with N the real gold. If it says `NOT READ (secret)` or `(missing)`, the client hides the gold: report it.
4. Log the second character in: both are listed, the richer first, the total is the sum. Compare both with their real gold.
5. Right after a login (not a reload), open the tab at once: is the gold right, or does it show up only after about 3 seconds (then the client says 0 first)?
6. The next day: Today starts at 0c again and counts from yesterday's last value; 7 days still shows yesterday's change.
