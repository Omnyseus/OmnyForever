# NeedyGreedy Stats – who wins, who needs, who is unlucky

Status: ready-for-agent

Terms: NeedyGreedy GLOSSARY (Drop, Pick, Roll, Winner, Boss Kill, History, Stats, Win, Need Rate, Need Win Rate, Average Roll, Dry Streak, Pinned Player) and the Omny Forever GLOSSARY (Module Tab). Grilled 2026-12-05. Builds on the finished NeedyGreedy feature (`.scratch/needygreedy/`).

## Problem Statement

NeedyGreedy now keeps every finished Drop in the History, but I can only scroll through it Drop by Drop. I want to see at a glance how my current character fares (how often I need, how often I win when I need, whether my rolls are lucky, how long I have gone without a win) and how the players I run with compare, without wading through everybody I ever grouped with once.

## Solution

The NeedyGreedy Module Tab gets a switch **History | Stats**. Stats shows a **You** card for the logged-in character and a table of every player in the History with Drops, Wins, Need Rate, Need Win Rate and Average Roll, sortable by any column. Players can be pinned: the account's own characters are pinned automatically, friends by hand; pinned players stand on top, and "Pinned only" hides everybody else. All Stats are worked out from the History, so they are always in line with it.

## User Stories

1. As a player, I want a History | Stats switch in the NeedyGreedy tab, so that I can flip between the Drops and the numbers.
2. As a player, I want the tab to remember which of the two I looked at last, so that it opens where I left it.
3. As a player, I want the settings row (close delay, Preview, Clear History) the same in both views, so that nothing moves around.
4. As a player, I want a You card for my logged-in character, so that I see my own numbers first.
5. As a player, I want the You card to show how many Drops I picked on and how many I won, so that I know my haul.
6. As a player, I want my Need Rate, Greed Rate and Pass Rate, so that I see how greedy I play.
7. As a player, I want my Need Win Rate, so that I know how often a Need pays off.
8. As a player, I want my Average Roll next to the fair 50.5, so that I can tell whether my dice are lucky.
9. As a player, I want my current and my longest Dry Streak, so that I can moan about my bad luck with numbers.
10. As a player whose character has no Drops yet, I want the You card to say "No Drops yet for <Name>", so that an empty card makes sense.
11. As a player, I want a table of every player in the History, so that I can compare myself with the others.
12. As a player, I want the table to show per player: name in class colour, Drops, Wins, Need %, Need Win %, Ø Roll, so that the key numbers are side by side.
13. As a player, I want the table sorted by Wins by default, so that the luckiest stand on top.
14. As a player, I want to click a column header to sort by that column (again to reverse), so that I can rank by any number.
15. As a player, I want percentages of players with fewer than 5 Drops in grey, so that I don't over-read tiny samples.
16. As a player, I want "–" as Ø Roll for a player who never actually rolled, so that a missing number is not read as 0.
17. As a player, I want the table to scroll with the mouse wheel, so that a long list stays usable.
18. As a player, I want to pin a player with a pin icon in front of their name, so that the people I care about stay in view.
19. As a player, I want pinned players on top, separated by a thin line, so that my group stands out.
20. As a player, I want the sorting to apply within the pinned block and within the rest, so that pinning does not break the ranking.
21. As a player, I want a "Pinned only" switch that hides everybody else and is remembered, so that strangers from random groups don't clutter the table.
22. As a player, I want my own characters pinned automatically the first time they show up, so that I don't have to pin each alt by hand.
23. As a player, I want a character I unpinned to stay unpinned, so that the automatic pin does not fight me.
24. As a player, I want the pins saved for my account, so that every character sees the same pinned players.
25. As a player, I want the Stats to follow the History at once (a new Drop, Clear History), so that the numbers are never stale.
26. As a player, I want the same name treated as the same player across days and instances, so that a friend's numbers add up.

## Implementation Decisions

- **Stats are derived, never stored**: a pure Stats module works them out from the History's stored Drops (format v1: players with name, class, Pick, Roll, isWinner; the seeing character; the time). Clear History therefore clears the Stats.
- **Per player** (keyed by name; same name = same player): Drops (Drops with a Need, Greed or Pass Pick; Waiting and hidden Picks do not count), Wins (Winner of a Drop, any Pick), Need/Greed/Pass Rate (share of those Picks), Need Win Rate (Wins after Need / Need Picks), Average Roll (mean of actual Rolls; none → no value), Dry Streak current and longest (Need Picks in a row without a Win, in time order; Greed and Pass do not break it, a Win ends it). Both Need roll states count as Need, as on the Board.
- **You** = the logged-in character (matched by name to the players of the Drops); not merged across the account's characters. No character filter.
- **Table**: columns Player, Drops, Wins, Need %, Need Win %, Ø Roll; default sort Wins (descending), header click sorts, a second click reverses; percentages greyed under 5 Drops; mouse-wheel scroll; class colours as on the Board.
- **Pinned Players**: saved per account in `NeedyGreedyDB`; pin icon per row toggles; pinned block on top with a separator, sort inside both blocks; "Pinned only" switch saved per account. Own characters (any character that has seen a Drop, i.e. the History's seeing characters, and the logged-in one) are auto-pinned once; an unpinned own character is remembered as such and not re-pinned.
- **View switch**: History | Stats at the top of the tab's content area, the last choice saved per account; the settings row stays above both.
- The tab follows the History live (as the History list already does).

## Testing Decisions

- Good tests check outside behaviour: the numbers the Stats module returns for a given History, and what the tab shows (texts, order, grey values, pins) — not internals.
- **Seam 1 – pure Stats (test-first, `/tdd`)**: rates, Need Win Rate, Average Roll with and without Rolls, Dry Streak across Greed/Pass and Wins in time order, hidden/Waiting Picks excluded, sorting and the pinned/rest split, auto-pin rules. Prior art: NeedyGreedy's `tests/run.lua` specs (Drop, History, History kills).
- **Seam 2 – the Module's smoke test**: drive the tab through the Core's Hub against the stubbed WoW API: switch views (remembered), You card (with and without Drops), table order and header sorting, grey under 5 Drops, pin/unpin, auto-pin and the remembered unpin, "Pinned only", live update on a new Drop and on Clear History. Prior art: NeedyGreedy's `tests/smoke.lua`.

## Out of Scope

- Item statistics (how often an item dropped, who got it) and anything in item tooltips.
- Filters by character, instance or time period.
- Pinning from the Board or the History cards.
- Merging the account's characters into one "You".
- Recognising renamed players or the same person on different characters.

## Further Notes

- Greed Rolls only happen when nobody needed, so many Greed Picks have no Roll: Average Roll counts actual Rolls only.
- Player names on WoW Forever can contain spaces ("Omny Bonk"); the seeing character is stored as "Name-Realm" while the loot history gives player names — match by the name part.
