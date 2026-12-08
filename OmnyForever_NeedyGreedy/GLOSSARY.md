# NeedyGreedy

A **Module** of Omny Forever that shows, without being asked, who picked what for each item the group rolls on. It only shows; the player still picks in the game's own roll popups.

## Language

**Drop**:
One item the group rolls on. Two copies of the same item are two Drops.
_Avoid_: Loot, roll, item (for the thing being rolled on)

**Pick**:
A player's choice for one **Drop**: **Need**, **Greed** or **Pass**, or **Waiting** while the player has not chosen yet.
_Avoid_: Roll, click, vote, roll type

**Roll**:
The number from 1 to 100 a player gets for a **Drop** after a **Need** or **Greed** **Pick**.
_Avoid_: Pick, choice (a Roll is only ever the number)

**Winner**:
The player who gets a **Drop** once every **Pick** is in.
_Avoid_: Looter, owner

**All Passed**:
The end of a **Drop** that every player passed on: it has no **Winner**.
_Avoid_: No winner, unclaimed

**Boss Kill**:
All **Drops** of one kill of one boss, seen by one character.
_Avoid_: Encounter, run, fight

## Stats

**Stats**:
Numbers about players' **Picks**, **Rolls** and **Wins**, always worked out from the **History**; clearing the History clears them.
_Avoid_: Statistics page, report, leaderboard

**Win**:
A **Drop** a player became the **Winner** of, whatever their **Pick**.
_Avoid_: Loot, won item

**Need Rate**:
The share of a player's **Picks** that were **Need** (likewise **Greed Rate**, **Pass Rate**), counting only **Drops** they picked on; **Waiting** and hidden Picks do not count.
_Avoid_: Need percentage, greed factor

**Need Win Rate**:
A player's **Wins** after a **Need** **Pick** out of all their **Need** **Picks**.
_Avoid_: Win rate, success rate

**Average Roll**:
The mean of all **Rolls** a player actually made (Need or Greed); a fair die gives 50.5.
_Avoid_: Luck, roll average

**Dry Streak**:
A player's **Need** **Picks** in a row without a **Win**; **Greed** and **Pass** do not break it, a **Win** ends it.
_Avoid_: Bad luck streak, losing streak

**Pinned Player**:
A player the account keeps at the top of the **Stats**: the account's own characters by default, and friends pinned by hand.
_Avoid_: Favourite, friend, starred player

## Where it is shown

**Board**:
The window that opens by itself when a **Drop** the player may roll on comes up, shows every running **Drop** with its **Picks**, **Rolls** and **Winner**, and closes again a while after the last one ends.
_Avoid_: Popup, overview, roll frame, roll window

**History**:
Every finished **Drop** the Module has seen, kept for the account across reloads and logouts, with the character of the player who saw it; shown in the Module Tab.
_Avoid_: Log, loot history (that is the game's own record)
