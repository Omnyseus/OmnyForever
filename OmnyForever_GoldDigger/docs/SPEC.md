# GoldDigger: spec

Terms: [GLOSSARY](../GLOSSARY.md). Feature spec and tickets: `.scratch/golddigger/` (grilled 2026-12-09). This file says what is built.

## Built so far (0.1.0, ticket 01)

- **Module**: registers with the Core (key and name "GoldDigger", lime accent `#B8E04A`, a Module Tab, no Minimap Button tooltip section). `GoldDiggerDB` per account. Auctionator is an optional dependency (not used yet).
- **Session**: started, paused, resumed and stopped by hand (`/gd start|pause|resume|stop`, the tab's Start button, the Session window's buttons). One per character. Its running time leaves paused time out; its **Haul** is this far the looted money; its **Rate** is the Haul per hour of running time.
- **Reload and logout**: a Session survives a `/reload` running (the reload counts). After a logout or disconnect it is paused as of the leaving and is there, paused, when that character logs in again.
- **Stop** saves the Session in `GoldDiggerDB.saved` (the list in the tab comes with ticket 04).
- **Session window**: shown only while the character has a Session: running time, Haul, Rate, Pause/Resume, Stop. Movable by its title bar, position per account.
- **Module Tab**: a placeholder: the Session's state, a Start button, the number of saved Sessions.
- `/gd` opens the Hub on the tab; `/gd debug` prints the loot events seen since load (registered or not, count, last arguments, secret or not), the money texts, the last money message and the Session as stored.

## How it works

- **Clock**: the wall clock (`time()`), so a Session's times mean the same after a reload or a client restart.
- **Looted money**: `CHAT_MSG_MONEY`, the player's own messages only ("You loot %s", "Your share of the loot is %s."), read with the client's own texts (`YOU_LOOT_MONEY`, `LOOT_MONEY_SPLIT`, `GOLD_AMOUNT`, `SILVER_AMOUNT`, `COPPER_AMOUNT`; English when a global is missing), so it does not depend on English (not read: a space as thousands separator, coin texts with plural forms). Counted only while the Session runs. Not the change of the gold total (that would include sales and repairs).
- **Reload or logout?** `PLAYER_LOGOUT` fires before both, so the Session only notes when the character left (`leftAt`; on disk it still says "running", its clock standing at the leaving). The first `PLAYER_ENTERING_WORLD` after load decides: `isReloadingUi` true lets it go on, anything else pauses every Session of the account as of its leaving. A running Session that never saw the leaving (a crash) is paused with the time it had when it last resumed.
- Other loot events (`CHAT_MSG_LOOT`, `LOOT_OPENED`, ...) are only watched for `/gd debug`, to see in game what the client sends for looted items (ticket 02).

## GoldDiggerDB

```
version = 1
current = { ["First Surname"] = Session }   -- running or paused, one per character
saved   = { Session, ... }                  -- stopped, oldest first
window  = { point, relPoint, x, y }         -- the Session window's position
```

A Session: `state` ("running" | "paused" | "stopped"), `character`, `zone` (where it started), `startedAt`, `stoppedAt`, `banked` (running time before the current stretch), `resumedAt` (start of the current stretch), `leftAt` (the character left the world while it ran), `money` (copper). Times are seconds since 1970.

## Layout

`Core/` (pure: `Session.lua`, `Sessions.lua`, `MoneyText.lua`, `Format.lua`), `Adapter/Game.lua` (every client call guarded), `UI/` (`Style.lua`, `SessionWindow.lua`, `Tab.lua`), `Main.lua` (`GoldDiggerDB`, events, `/gd`). Tests: `tests/run.lua` (pure), `tests/smoke.lua` (whole AddOn against a stubbed WoW API).
