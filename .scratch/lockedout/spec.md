# LockedOut – how many instances are left this hour

Status: ready-for-agent

Terms: LockedOut GLOSSARY (Limit, Entry, Free Slot) and the Omny Forever GLOSSARY (Module, Core, Hub, Module Tab, Overview, Minimap Button). Grilled 2026-12-09.

## Problem Statement

WoW Forever currently lets a character enter only 5 new instances per hour. The game does not show how many I have used. I find out when it refuses me at the portal, and then I do not know how long I have to wait.

## Solution

A new Omny Forever Module, **LockedOut**. It counts each new instance a character enters as an **Entry** against the **Limit**. The Minimap Button tooltip shows how many are used and when the next **Free Slot** comes ("Instances 3/5, next free in 12:34"). A chat line warns at 4/5 and at 5/5. Its **Module Tab** lists the Entries with the time each one frees up, shows my other characters, and lets me correct the count by hand.

## User Stories

1. As a player, I want every new instance I enter counted as an Entry, so that I know where I stand against the Limit.
2. As a player, I want walking out of an instance and back into the same one (death, selling) not counted again, so that the count matches the game's.
3. As a player, I want entering after a reset counted as a new Entry, even when it is the same dungeon.
4. As a player, I want battlegrounds not counted.
5. As a player, I want an Entry to free its slot 60 minutes after I last left it, so that the count goes down by itself (settled in game 2026-12-10, see ticket 01).
6. As a player, I want the count kept per character, so that my alt's runs do not count for my main.
7. As a player, I want Entries kept across reloads, logouts and client restarts, so that a disconnect does not reset the count.
8. As a player, I want the Minimap Button tooltip to show "Instances n/5" and the time until the next Free Slot, so that I see it without opening anything.
9. As a player, I want a chat warning when I reach 4/5, so that I know only one Entry is left.
10. As a player, I want a chat warning when I reach 5/5 that says when the next Free Slot comes, so that I do not reset and stand locked out in front of the portal.
11. As a player, I want a LockedOut tab in the Hub listing each Entry with its instance name, when I entered and when it frees up.
12. As a player, I want the tab to show my other characters with their count, so that I can pick the one who can still enter.
13. As a player, I want to remove an Entry or add one by hand, so that I can fix a wrong count.
14. As a player, I want `/lo` to open the Hub on the LockedOut tab.
15. As a player testing the Module, I want `/lo debug` to print what the client gives (instance info, whether creature GUIDs can be read and carry an instance ID, the reset message, the game's refusal message), so that the open platform facts can be checked in game.
16. As a player, I want LockedOut listed in the Overview and switched on or off there like the other Modules.

## Implementation Decisions

- **New Module** `OmnyForever_LockedOut` (ADR 0001), depends only on the Core, account-wide SavedVariables `LockedOutDB`, its own accent colour (one no other Module uses). It registers with the Core with key and name "LockedOut", the accent, a Module Tab builder and a Minimap Button tooltip section. Slash command `/lo` (check in game that it is free).
- **The game has no API for the count.** The Module counts by itself.
- **Telling a new instance from the same one.** Preferred: the instance ID inside creature GUIDs (read from a target, mouseover or nameplate inside the instance). Fallback when GUIDs cannot be read (secret values, no creature seen yet): same instance map as the last Entry with no reset seen in between is the same Entry. A reset is seen through the game's reset system message. Ticket 01 verifies in game which of these the client supports.
- **Entry store (pure)**: per character a list of Entries, each with instance name, instance map ID, instance ID when known, time entered and time last left. Both times are stored because it is not yet known whether the game's hour runs from entering or from leaving; the counting rule is one function, `Entries.FreesAt`: from leaving (settled in game 2026-12-10, ticket 01); the instance the character stands in never frees its slot, an Entry added by hand counts from its time entered. Entries older than the window are dropped when read. Carries a format version.
- **Per character, account-readable.** Stored per character (first name + surname, see the Forever platform facts: no realms) in the account-wide `LockedOutDB`, so the tab can list all characters and the rule can become account-wide by summing if the in-game check shows that.
- **Time** is the real clock (server/epoch time), not session uptime, so Entries survive a client restart.
- **Adapter** around all game calls and events, each guarded (missing functions, unknown events, secret values never error).
- **Warnings** go to chat through the Core's Printer, once per reached count (not again on a reload).
- **Module Tab UI**: same page size and flat look as the other Module Tabs: the current character's Entries with a countdown each, a remove button per Entry, an "Add Entry" button, and the other characters with "n/5, next free in …".
- **Module Tab, decided in ticket 03:**
  - The Entries are listed with the one that frees first on top. The countdowns run while the tab is shown; an Entry that frees its slot disappears.
  - **Other characters:** only those with at least one counted Entry are listed (by name, "n/5, next free in …"). A character not listed has all 5 Free Slots; the tab says so. So a deleted or long unused character leaves the list by itself.
  - **Remove** marks the Entry as not counting instead of deleting it: it still says which instance the character was in, so walking back into that instance is not counted again. It is dropped from the store once another instance is the newest.
  - **Add Entry** adds an Entry named "Added by hand", entered now (the real time is unknown; the latest possible one frees the slot last). It is refused, with a chat line, when no Free Slot is left. It is no instance the character was seen in: it does not decide whether the next instance is new.
  - The tab reads counts and free times only through the Entry store, so a change of the counting rule changes nothing in the tab.
- **Tooltip and warnings, decided in ticket 02:**
  - The tooltip section is two lines, "Instances n/5" and, with at least one counted Entry, "next free in mm:ss"; "Instances ?/5" while the character's name cannot be read. It is read when the tooltip opens and does not tick while it stays open.
  - A warning is due when the count **rises** to 4/5 ("Instances 4/5: one Free Slot left.") or to 5/5 ("Instances 5/5: the Limit is reached. Next Free Slot in mm:ss."; an Entry counted beyond the Limit says the same with its count, "Instances 6/5: …"). Nothing is remembered for this: a reload, the same instance again or an Entry freeing its slot do not raise the count. A count that falls and is reached again (a slot freed, a new instance entered) is warned of again.
  - An Entry counted from an instance ID seen inside (not at the loading screen) is warned of the same way.
  - **Correction.** An Entry counted in doubt at the loading screen (back into an earlier instance after another one, after a reset, after 30 minutes away) is warned of at once. When the instance ID seen inside takes that Entry back, a chat line corrects the warning: "Instances 4/5: this instance was counted already, it is not a new Entry." The Entry found by its ID then becomes the newest stored one, so a reload inside neither counts nor warns again.
  - **Add Entry warns of nothing**: the player is looking at the count in the tab. Entries added by hand count for the warning of the next instance entered.
  - Tooltip and warnings read the count and the time only through the Entry store (`Count`, `NextFreeIn`) and `Entries.LIMIT`.
- UI text in English.

## Testing Decisions

- Tests check behaviour from the outside: what ends up in `LockedOutDB`, what the tooltip section and the tab show, what is printed.
- **Seam 1 – game boundary (smoke test)**: load the Core and LockedOut in TOC order against a stubbed WoW API; drive entering, leaving, re-entering, a reset, a battleground, a second character, time passing, `/lo`, `/lo debug`. Prior art: each Module's `tests/smoke.lua`.
- **Seam 2 – the pure Core (test-first with `/tdd`)**: the Entry store and the counting rule (new vs. same, window, Free Slots, next free time, manual correction). Prior art: `tests/run.lua` with the shared harness in each Module.
- Every ticket ends with an in-game check.

## Out of Scope

- A window of its own on the screen (later, if the tooltip is not enough).
- Raid saves (weekly lockouts), daily heroic locks.
- Blocking or delaying an instance reset.
- Sharing Entries with group members.

## Further Notes

- Assumed and to be verified in ticket 01: the Limit is 5 per 60 minutes per character (the user's guess), rolling, dungeons and raids count; joining an instance another group member opened counts too.
- Platform facts: characters have surnames, there are no realms; `C_Timer.After` timers falling due together fire out of order.
