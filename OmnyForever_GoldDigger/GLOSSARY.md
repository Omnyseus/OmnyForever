# GoldDigger

A **Module** of Omny Forever that shows what farming earns while it happens and how the account's gold changes over time.

## Language

**Session**:
A measurement the player starts, pauses and stops by hand while farming. It belongs to one character and runs as long as the player likes.
_Avoid_: Run, farm, timer, tracking

**Haul**:
What a **Session** earned: the money looted plus the **Item Value** of every item looted. Vendor sales, auctions, mail, trades, quest rewards and repairs are not part of it.
_Avoid_: Profit, income, earnings, loot

**Item Value**:
What one looted item is worth: its auction house price when it can be traded and a price is known, otherwise its vendor price; never less than its vendor price.
_Avoid_: Price, worth, market value

**Rate**:
A **Session**'s **Haul** per hour of its running time. Paused time does not count.
_Avoid_: Gold per hour, GPH, speed

**Ledger**:
The gold each character of the account held on each day, and what follows from it: the account's total and its change over today, 7 days and 30 days. It records the real gold, whatever its source.
_Avoid_: History, log, statistics, long-term tracking
