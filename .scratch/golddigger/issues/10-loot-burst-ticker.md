# 10: The loot ticker shows the last Loot Burst

**What to build:** The Session window's loot ticker shows the last 3 Haul events. When a whole pull is looted at once, the valuable drop is pushed out of it at once ("everything just scrolls through"). Design by Fable (2026-12-10): the ticker shows the last **Loot Burst** instead, merged per item, the most valuable first, with "+N more" for the rest.

**Blocked by:** 09

**Status:** resolved

- [x] Loot Burst: Haul events at most 5 s apart (the gap chains) form one burst; an event after a longer gap starts a new one. Money merges into one line, the same item into one line (count and value summed). Pure, test-first.
- [x] Sorted by worth (money by its amount), ties in the order first looted, lines without a value last. The top 3 are shown, the rest as `+N more` with their summed value (`?` when nothing of it is valued yet).
- [x] Window: alphas 1 / 0.85 / 0.7, the `+N more` line faint; up to 174 px high. The burst stays until the next one begins. Compact mode unchanged.
- [x] Reload keeps the burst (`recent` + `recentAt` in the current Session); stop drops both; old saved data is mended.
- [x] GLOSSARY (Loot Burst), SPEC, TOC 0.10.0, CHANGELOG.
- [ ] In-game check.

## Comments

### 2026-12-10: built (GoldDigger 0.10.0)

- `Core/Session.lua`: `Session.BURST_GAP = 5`, `AddMoney(s, copper, now)` / `AddItem(s, item, prices, now)` take the time (`Main.lua` passes `Game.Now()`; without a time an event starts a burst of its own). `s.recent` holds the burst's lines in the order first looted, `s.recentAt` the last event's time. `Session.Recent(s)` returns sorted copies; new `Session.Ticker(s)` → `shown, more`. `Session.Value` values a waiting line for the line's whole count.
- `Core/Sessions.lua`: `mendRecent` no longer caps at 3, drops a `recentAt` that is no number. A Session stored by 0.9.0 (newest-first events, no `recentAt`) is replaced by the first new event.
- `UI/SessionWindow.lua`: 4 line frames, the 4th is the `+N more` line.
- `/gd debug` prints "Loot Burst lines = N".
- Tests: 12 new or rewritten pure tests (session_spec, sessions_spec); smoke updated (one Money line per burst, new burst after a pause, merging, `+1 more` with `?`, moving up once valued, reload, `+2 more` sum).

**In-game check**

1. Pull several mobs, loot all at once: the ticker shows the 3 most valuable drops of the pull and `+N more`; Runecloth from several corpses is one line `Runecloth x7`.
2. A single kill a minute later replaces the ticker with just its loot.
3. An item the client did not know yet shows `?` at the bottom or in `+N more`, and moves up within a second once valued.
4. `/reload` keeps the ticker.
5. Is 5 s the right gap for how fast you loot? (Too short: one pull splits into two bursts; too long: separate pulls merge.)
