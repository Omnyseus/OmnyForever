# 01: Module and Entry counting (`/lo debug`)

**What to build:** LockedOut exists as a Module: it shows in the Overview with its accent, registers a placeholder Module Tab, and `/lo` opens the Hub on it. It counts **Entries** per character against the **Limit** (see the spec: new vs. same instance, the 60-minute window, battlegrounds not counted) and keeps them in `LockedOutDB` across reloads and restarts. `/lo debug` prints the current count and everything needed to check the platform facts in game.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] New Module AddOn `OmnyForever_LockedOut` with TOC (accent Title, depends on the Core only, account-wide `LockedOutDB`, Omny Group/Category/Icon); the repo's TOC check, install and test scripts cover it.
- [x] Registers with the Core (key/name "LockedOut", accent, Module Tab builder with a placeholder page); shows in the Overview. `/lo` opens the Hub on its tab.
- [x] Pure, test-first Entry store: add an Entry on a new instance, recognise the same instance (by instance ID when known, otherwise same map with no reset in between), a reset makes the next entry new, battlegrounds ignored, per character, window of 60 minutes, count, Free Slots, time until the next Free Slot. Stores time entered and time last left; the "hour runs from" rule is one function (default: entering).
- [x] All game calls and events behind one guarded adapter (instance info, creature GUIDs, the reset system message, the game's refusal message, the clock).
- [x] `/lo debug` prints: the count and each Entry; `GetInstanceInfo` as read; whether a creature GUID could be read and the instance ID in it (or that it is secret); the last reset message seen; the last refusal message seen (text and event), with the count at that moment.
- [x] Smoke test loads Core + LockedOut against a stubbed WoW API and drives enter, leave, re-enter, reset, battleground, second character, time passing, `/lo`, `/lo debug`.
- [x] Root README/SPEC mention the new Module where they list Modules.

**To look at in game:** GUID readable and stable for one instance? Reset message text and event? At which count does the game refuse, and does the Module's count agree? Does the hour run from entering or leaving? Does an alt have its own count (per character vs. account)? Does joining another player's instance count? Is `/lo` free?

## Comments

### 2026-12-09: built (LockedOut 0.1.0), not yet checked in game

**What was built**

- Module `OmnyForever_LockedOut` (TOC, coral red `#F25F5C`, `LockedOutDB` per account, format version 1), registered with the Core with a placeholder Module Tab that shows "Instances n/5, next free in mm:ss". `/lo` opens the Hub on it, `/lo debug` prints the checks.
- `Core/Entries.lua` (pure, test-first): the Entry store per character (first name + surname). `Core/Messages.lua` (pure): tells the game's reset message and its refusal from other messages, by the client's own format strings (`INSTANCE_RESET_SUCCESS`, `TRANSFER_ABORT_TOO_MANY_INSTANCES`) or the English wording.
- `Adapter/Game.lua`: every game call guarded (missing function, unknown event, secret value). Clock: `GetServerTime`, else `time`.
- Tests: 44 pure tests (`tests/run.lua`), smoke test (`tests/smoke.lua`); `test.ps1` green for the whole repo. TOC check, `.pkgmeta`, README, `docs/SPEC.md`, `docs/DEVELOPMENT.md` list the Module.

**Decisions**

- **New or the same instance.** At the loading screen only the instance map is known: same map as the newest Entry, no reset seen and left less than 30 minutes ago is the same Entry, anything else a new one. As soon as a creature's GUID is readable inside (target, mouseover, nameplate), the instance ID in it corrects that: an ID an Entry already has makes the stay that Entry again (the tentative new one is taken back), another ID next to a known one makes a new Entry from the moment of entering.
- **Instance ID** = `<server>-<zone UID>` of a `Creature-0-<server>-<map>-<zone UID>-<npc>-<spawn>` GUID (also `Vehicle`), and only when its map is the instance's map. Only the first ID per stay is used, so the count cannot run away should IDs turn out not to be stable inside one instance; `/lo debug` shows the GUIDs to check that.
- **30 minutes away = new** (not in the spec): the game resets an empty instance by itself, so the same dungeon a day later must count. Assumed value, `Entries.EMPTY_RESET`. A logout counts as leaving.
- **Where in doubt it counts** (one Entry too many rather than a surprise at the portal): any reset message makes the next instance new, whichever dungeon it names; only the newest Entry is compared by map. Both are corrected by a readable instance ID.
- **A reset seen while inside is ignored** (the instance the character stands in cannot be reset).
- **"The hour runs from"** is `Entries.FreesAt` (from entering); the time last left is stored for the other rule.
- **Kept in the store:** Entries older than 60 minutes are dropped on the next entering, but for the newest one (it says which instance the character was in last). Reads filter by the window.
- **Secret surname:** nothing is counted (no second character under the first name alone). No readable instance map: the instance name tells instances apart.
- Not built here (tickets 02, 03): tooltip section, chat warnings, list of Entries, other characters, manual correction. The last reset/refusal messages for `/lo debug` are kept for the session only (a `/reload` clears them).
- `docs/CURSEFORGE.md` (the project page, "five Modules") is left for the release.

**In-game checklist** (after `install.ps1` and a `/reload`; run `/lo debug` at each step and keep the chat output)

1. **`/lo` free?** `/lo` opens the Hub on the LockedOut tab; the Overview lists LockedOut (coral red) as Loaded.
2. **GUID readable and stable?** Enter a dungeon, target or mouse over a few different mobs, `/lo debug`: do the `GUID target/mouseover` lines show a GUID (or `secret`)? Is `instance ID` the same for every mob of this instance? Does the Entry get that ID?
3. **Same instance:** walk out and back in: still 1 Entry, same instance ID.
4. **Reset message:** outside, reset the instance: does `last reset message` show the text and event? (If not, look at the `other message` lines.) Also as a group member when the leader resets. Enter again: a new Entry with another instance ID?
5. **Refusal:** enter new instances until the game refuses: which count does the Module show at that moment (`last refusal message … count n`)? Does it say 5? Text and event of the refusal (or an `other message` line)?
6. **Hour from entering or leaving?** Note when the game lets you in again and compare with "next free in".
7. **Per character or account?** Locked out on the main, can an alt enter? The alt has its own count in `/lo debug`.
8. **Another player's instance:** join an instance a group member opened: does the game count it (compare at the next refusal)?
9. **Empty instance:** leave a dungeon for 30+ minutes without a reset and enter again: is it a fresh instance (new instance ID)?
10. `/reload` inside and a client restart: the count stays.

### 2026-12-09: in-game check (`/lo debug` in Krol'dok Stronghold, a 10-player "party" instance)

- **Creature GUIDs are secret inside the instance** (target and nameplate1: `secret`). The instance ID cannot be read; the fallback rule (same map, no reset seen, left less than 30 minutes ago) is the rule in practice. "waiting for an instance ID" stays true.
- `GetInstanceInfo` is readable (map 3039, type party), the character is read with its surname, the Entry was counted at entering. The client's wording: reset = "%s has been reset.", refusal = "You have entered too many instances recently.".
- Still open: the reset message as seen, the count at the refusal, the hour from entering or leaving, per character or account, another player's instance.

### 2026-12-10: the hour runs from leaving (LockedOut 0.4.0)

**In game:** five Krol'dok runs back to back (left, reset, in again within ~11 s), entered 05:18:54 / 05:31:52 / 05:44:25 / 05:56:11 / 06:08:18, left 05:31:41 / 05:44:14 / 05:56:01 / 06:08:07 / 06:18:28. The game refused at 06:20 while the Module counted 4/5: the first run had freed its slot at 06:18:54 (entered + 60). A council (Fable, Opus, Sonnet, Haiku) agreed: no Entry was missed (the fifth was let in at 4), the Limit of 5 holds, "from entering" is refuted; "from leaving" fits (first run frees 06:31:41). "From the reset" cannot be told apart in this data (reset 5–10 s after leaving each time); an hour longer than 60 minutes from entering is not ruled out by one data point.

**Built:**
- `Entries.FreesAt(entry, now)`: `(left or now) + 60 min`; an Entry added by hand from its time entered. The instance the character stands in never frees its slot; tab and `/lo debug` say "free 60:00 after leaving".
- `Store:Leave` without a stay this session takes Entries never left (a crash inside) as left now.
- `Store:Refused` / `Store:Refusals`: the game's refusals in `LockedOutDB` (newest 10) with the count and `admitted` (when the next new Entry was made). The first refusal below the Limit since the last admission is said in chat (`Status.Refusal`); `/lo debug` lists them.

**To look at in game:** after the next refusal, does `/lo debug` show "at 5/5", and does "a new instance entered next" come ~60 minutes after the oldest run was left? To tell leaving from the reset: stay inside 25+ minutes, leave, reset only 10 minutes later, then run until refused; the first admission is at left + 60 (leaving), reset + 60 (reset) or entered + 60 (neither).
