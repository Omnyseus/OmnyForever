# Arcade

A **Module** of Omny Forever for games against other players who have it. v1 has one game, the **Class Duel**.

## Language

**Class Duel** (or **Duel**):
One game of two players, each with a class and its six **Cards**, played in **Rounds** until one falls or Round 15 is over.
_Avoid_: Match, fight, game (for one Duel)

**Challenge**:
The invitation to a **Duel**, sent to one player; accepted, declined or unanswered.
_Avoid_: Invite request, duel request

**Round**:
Both players make one **Pick**, then both are revealed and resolved together.
_Avoid_: Turn (both act at once)

**Pick**:
The card (or, before Round 1, the class) a player chooses for a **Round**. Hidden until both are made, unless it is an **Open Pick**.
_Avoid_: Move, play, choice

**Open Pick**:
A **Pick** made first and shown at once, because the player is **Stunned** (or was made to by Vanish). The other player answers after seeing it.
_Avoid_: Revealed pick, forced pick

**Lock** / **Show**:
The two halves of a hidden **Pick** on the wire: the Lock commits to it (a hash), the Show reveals it once both Locks are in.
_Avoid_: Commit, reveal (in UI text: "locked in", "revealed")

**Card Type**:
Attack, Control, Block or Focus. Attack beats Control, Control beats Block, Block beats Attack; Focus builds up but is exposed.
_Avoid_: Kind, category

**Special**:
The one Card per class that can be played once per **Duel**.
_Avoid_: Ultimate, cooldown

**Stunned**:
Hit by a Control: picks openly next Round and cannot be stunned again in it.
_Avoid_: Stun-locked, CC'd

**Called Off**:
A **Duel** that ended without a result (desync, cheat, no response, reload or logout, giving up before Round 1). Not recorded.
_Avoid_: Aborted (in UI text), cancelled

**Practice**:
A **Duel** against the **Training Dummy**, the bot in the own client. Never recorded.
_Avoid_: Training mode, AI game

**Stats**:
The recorded results of real **Duels** (per account): totals, per class, per opponent, the last 20.
_Avoid_: History, ladder, ranking
