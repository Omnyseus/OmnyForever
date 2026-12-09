# 01: Module and Session with looted money

**What to build:** GoldDigger exists as a Module: it shows in the Overview with its accent, registers a placeholder Module Tab with a Start button, and `/gd` opens the Hub on it. A **Session** can be started, paused, resumed and stopped (`/gd start|pause|stop` and buttons). While a Session exists, a small movable window shows its running time, **Haul** and **Rate**. In this ticket the Haul is looted money only.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] New Module AddOn `OmnyForever_GoldDigger` with TOC (accent Title, depends on the Core, Auctionator optional, account-wide `GoldDiggerDB`, Omny Group/Category/Icon); the repo's TOC check, install and test scripts cover it.
- [x] Registers with the Core (key/name "GoldDigger", accent, Module Tab builder); shows in the Overview. `/gd` opens the Hub on its tab.
- [x] Pure, test-first Session: start, pause, resume, stop; running time without paused time; one per character; Haul and Rate; survives a reload; paused on logout and still there at the next login of that character.
- [x] Looted money read behind a guarded adapter and added to a running Session only (not while paused).
- [x] Session window: time, Haul, Rate, Pause/Resume, Stop; movable, position remembered; hidden when no Session exists.
- [x] `/gd debug` prints the loot events and messages seen since load (count, last arguments, secret or not) and the Session as stored.
- [x] Smoke test loads Core + GoldDigger against a stubbed WoW API and drives start, loot money, pause, resume, reload, logout/login, stop.
- [x] Root README/SPEC mention the new Module where they list Modules.

**To look at in game:** which event/message carries looted money (solo and the group share) and looted items, in which format, and whether anything is secret; the window while farming; reload and relog with a running Session; is `/gd` free?

## Comments

### 2026-12-09: built (GoldDigger 0.1.0)

**What was built**

- `OmnyForever_GoldDigger` with TOC (lime accent `#B8E04A`, depends on the Core, `OptionalDeps: Auctionator`, `GoldDiggerDB` per account). `tests/tocs.lua` checks it (and now the `OptionalDeps` field of every TOC); `test.ps1`, `install.ps1` and `package.ps1` find it by its TOC; `.pkgmeta` moves it out for the release ZIP.
- Pure Core, test-first: `Core/Session.lua` (states, running time, Haul, Rate, leaving and returning), `Core/Sessions.lua` (one current Session per character and the saved ones, in `GoldDiggerDB`), `Core/MoneyText.lua` (the money of the loot message), `Core/Format.lua` (running time, money). 37 pure tests.
- `Adapter/Game.lua` (clock, character, zone, guarded event registration, the money message), `UI/SessionWindow.lua`, `UI/Tab.lua` (placeholder: state, Start button, number of saved Sessions), `Main.lua` (`/gd`, `/gd start|pause|resume|stop`, `/gd debug`).
- Smoke test: start, looted money (own, group share, another player's, secret), pause, resume, the window's position, reload, loading screen, logout and a second character, `/gd debug`, stop, broken saved variables.
- Docs: `OmnyForever_GoldDigger/docs/SPEC.md` (new), root `README.md`, `docs/SPEC.md`, `docs/DEVELOPMENT.md`.

**Decisions**

- A Session's clock is the wall clock (`time()`), so its times hold across a reload and a client restart.
- Looted money comes from `CHAT_MSG_MONEY`, read with the client's own texts (`YOU_LOOT_MONEY`, `LOOT_MONEY_SPLIT`, `GOLD_AMOUNT`, ...), so a German client works. Unverified on Forever until the in-game check.
- `PLAYER_LOGOUT` fires before a reload too. The Session only notes the leaving (`leftAt`); the first `PLAYER_ENTERING_WORLD` after load decides: `isReloadingUi == true` lets it go on, anything else pauses every Session of the account as of its leaving. On disk a Session left running still says "running" until then.
- Stop already saves the Session in `GoldDiggerDB.saved` (story 3); the list in the tab is ticket 04.
- Added `/gd resume` (the ticket names only start, pause, stop): without it a paused Session could not be resumed from chat.
- Stop has no confirmation.
- Code review (Standards + Spec) fixed: a guild-bank money message was over-counted; stored values that are no Session are dropped at load; `/gd pause` on a paused Session now answers; the Sessions open at the first event of a load.
- Not built, known: a space as thousands separator and plural coin texts (ruRU) are not read; a client that gives no character name keeps one Session under "?".

**In-game checklist**

1. Install (`install.ps1`), `/reload`. GoldDigger shows in the AddOn list and in the Overview in lime. `/gd` opens the Hub on its tab. Is `/gd` free (no other AddOn answers)?
2. `/gd start`: the Session window appears (running, 0:00). Drag it; `/reload`: same place, the Session still running, the time went on.
3. Loot money solo: the Haul grows by exactly the looted amount. Then `/gd debug`: is `CHAT_MSG_MONEY` registered and seen, "not secret", and "last money message = N copper, counted"? If the Haul did not grow, the `last:` text and the "money texts" line say why.
4. In a group: loot money; the Haul grows by the own share only.
5. Loot an item (enemy, chest, herb or ore, skinning), then `/gd debug`: which events were seen (`CHAT_MSG_LOOT`, `LOOT_READY`, `LOOT_OPENED`, `LOOT_SLOT_CLEARED`, `LOOT_CLOSED`), with which last arguments, anything SECRET or NOT REGISTERED? (Needed for ticket 02.)
6. Pause (window button or `/gd pause`): time and Haul stand still, looted money is not counted. Resume: both go on.
7. Sell something to a vendor and repair: the Haul does not change.
8. Log out with a running Session and back in: the Session is there, paused, the time away not counted. Does a `/reload` keep it running (not paused)? If a reload pauses it, the client does not send `isReloadingUi`.
9. Enter an instance or take a boat with a running Session: it keeps running.
10. Another character: no window, its own Session possible.
11. Stop (window button or `/gd stop`): chat prints time, Haul and Rate, the window disappears, the tab says "1 saved Session" and offers Start again.

### 2026-12-09: in-game check (`/gd debug` in Krol'dok Stronghold)

- Confirmed: `CHAT_MSG_MONEY` ("You loot 3 Silver, 8 Copper" read as 308 copper, counted) and `CHAT_MSG_LOOT` ("You receive loot: [Silk Cloth]x2", read as loot x2) are registered, seen and not secret; the client's texts are the expected ones. Bind type is given (0 for Silk Cloth), Auctionator's API is present, the auction price won over the vendor price (1s 97c against 1s 50c). The Ledger's gold equals `GetMoney`. All watched loot events exist.
- Found and fixed (0.5.1): `UnitName("player")` gives the surname as its second result, so the character was kept as "Omny", not "Omny Bonk". `Game.Character` now joins both; Sessions and Ledger kept under the first name alone are carried over at load (`Sessions:Rename`, `Ledger:Rename`).
- Still open: group share, pause, reload and relog with a running Session, the window, the tab.
