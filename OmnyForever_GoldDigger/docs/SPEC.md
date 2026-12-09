# GoldDigger: spec

Terms: [GLOSSARY](../GLOSSARY.md). Feature spec and tickets: `.scratch/golddigger/` (grilled 2026-12-09). This file says what is built.

## Built so far (0.2.0, tickets 01 and 05)

- **Module**: registers with the Core (key and name "GoldDigger", lime accent `#B8E04A`, a Module Tab, no Minimap Button tooltip section). `GoldDiggerDB` per account. Auctionator is an optional dependency (not used yet).
- **Session**: started, paused, resumed and stopped by hand (`/gd start|pause|resume|stop`, the tab's Start button, the Session window's buttons). One per character. Its running time leaves paused time out; its **Haul** is this far the looted money; its **Rate** is the Haul per hour of running time.
- **Reload and logout**: a Session survives a `/reload` running (the reload counts). After a logout or disconnect it is paused as of the leaving and is there, paused, when that character logs in again.
- **Stop** saves the Session in `GoldDiggerDB.saved` (the list in the tab comes with ticket 04).
- **Session window**: shown only while the character has a Session: running time, Haul, Rate, Pause/Resume, Stop. Movable by its title bar, position per account.
- **Ledger**: each character's gold (bags only) is recorded per local calendar day, at login, after every loading screen and whenever the gold changes; the last value of a day wins. From it: the account's total, the gold per character and the change over today, 7 days and 30 days.
- **Module Tab**: two columns. Left the Session (its state, a Start button, the number of saved Sessions; the saved Sessions list of ticket 04 goes here). Right the Ledger: total, the three changes (a gain green, a loss red), the characters sorted by gold (more than fit: the poorest summed in one "N more" row).
- `/gd` opens the Hub on the tab; `/gd debug` prints the loot events seen since load (registered or not, count, last arguments, secret or not), the money texts, the last money message the Session as stored, and for the Ledger the gold as read now (or why it was not read) and what is recorded.

## How it works

- **Clock**: the wall clock (`time()`), so a Session's times mean the same after a reload or a client restart.
- **Looted money**: `CHAT_MSG_MONEY`, the player's own messages only ("You loot %s", "Your share of the loot is %s."), read with the client's own texts (`YOU_LOOT_MONEY`, `LOOT_MONEY_SPLIT`, `GOLD_AMOUNT`, `SILVER_AMOUNT`, `COPPER_AMOUNT`; English when a global is missing), so it does not depend on English (not read: a space as thousands separator, coin texts with plural forms). Counted only while the Session runs. Not the change of the gold total (that would include sales and repairs).
- **Reload or logout?** `PLAYER_LOGOUT` fires before both, so the Session only notes when the character left (`leftAt`; on disk it still says "running", its clock standing at the leaving). The first `PLAYER_ENTERING_WORLD` after load decides: `isReloadingUi` true lets it go on, anything else pauses every Session of the account as of its leaving. A running Session that never saw the leaving (a crash) is paused with the time it had when it last resumed.
- Other loot events (`CHAT_MSG_LOOT`, `LOOT_OPENED`, ...) are only watched for `/gd debug`, to see in game what the client sends for looted items (ticket 02).
- **Gold**: `GetMoney()` at `PLAYER_ENTERING_WORLD` and on `PLAYER_MONEY`. Nothing is stored when the gold is secret or the client gives no character name or no date. A 0 read right after entering the world is not believed (the client may not know the gold yet); the gold is read once more 3 seconds later and that read counts, 0 or not.
- **Day**: a whole number, the days from 1970-01-01 to the local calendar date (`date("*t")`, `Ledger.Day`).
- **Change over N days** (today is 1): per character its gold now against its last value on a day up to today minus N, so days without a login do not matter; a character first seen inside the span counts from the first gold ever seen of it (`first`), so the gold it came with is no change. A character not played keeps its last gold in the total.

## GoldDiggerDB

```
version = 1
current = { ["First Surname"] = Session }   -- running or paused, one per character
saved   = { Session, ... }                  -- stopped, oldest first
window  = { point, relPoint, x, y }         -- the Session window's position
ledger  = { version = 1, characters = { ["First Surname"] = { first = copper, days = { [day] = copper } } } }
```

A Session: `state` ("running" | "paused" | "stopped"), `character`, `zone` (where it started), `startedAt`, `stoppedAt`, `banked` (running time before the current stretch), `resumedAt` (start of the current stretch), `leftAt` (the character left the world while it ran), `money` (copper). Times are seconds since 1970.

The Ledger keeps every day (one number per character and day played); nothing is pruned, a later chart can use it. A stored value that is no gold is dropped at load.

## Layout

`Core/` (pure: `Session.lua`, `Sessions.lua`, `MoneyText.lua`, `Format.lua`, `Ledger.lua`), `Adapter/Game.lua` (every client call guarded), `UI/` (`Style.lua`, `SessionWindow.lua`, `Tab.lua`), `Main.lua` (`GoldDiggerDB`, events, `/gd`). Tests: `tests/run.lua` (pure), `tests/smoke.lua` (whole AddOn against a stubbed WoW API).
