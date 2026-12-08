# Arcade – Spec

Grilled with the user 2026-12-06 (Q1–Q21); look and feel designed with Fable the same day. Terms: [GLOSSARY.md](../GLOSSARY.md); Omny Forever terms (Module, Hub, Module Tab): [root GLOSSARY](../../GLOSSARY.md). UI text English. The throwaway HTML prototype that settled "is this fun?" lives on branch `prototype/klassen-duell`.

## Goal

Play something **against another player who has Omny Forever**: v1 has one game, the **Class Duel**, a 1v1 card duel with simultaneous hidden **Picks** and mind games ("he knows that I block …"). Practice against a bot when nobody is around.

## Hard constraints (user)

- Every game works with **2 players**.
- **No guild messages**, ever (neither AddOn messages over GUILD nor chat posts). Only whispers and PARTY/RAID for the lobby.
- **No gold stakes.**

## Class Duel rules

The numbers live in `Core/Rules.lua` (`Rules.CLASSES`, constants) and are the source of truth; the balance test (`tests/bot_spec.lua`) keeps them in shape.

- Two players, **20 health** each. Each picks a **class** first (v1: Warrior, Mage, Rogue, Paladin; the own character's class preselected; hidden until both are ready).
- A class has **six cards**: two **Attacks**, one **Control**, one free **Block**, one **Focus**, one **Special** (once per Duel; it has one of the four types). Cards cost the class's **resource** (Rage, Mana, Energy); the Rogue also has **Combo Points** (0–5). Resources regenerate at the end of every Round (Rage also +1 for each hit dealt or taken).
- Every **Round** both pick one card at the same time, hidden; then both are revealed and resolved:

| mine ↓ / theirs → | Attack | Control | Block | Focus |
|---|---|---|---|---|
| **Attack** | both hit | hits, interrupts | blocked (blocker gets its block bonus) | hits +2 (exposed), their Focus still works |
| **Control** | interrupted | clash, nothing | breaks it: damage **+2 (Guard Break)** + stun (a total Block stops it) | damage + stun, their Focus fizzles |
| **Block** | holds: block bonus | broken (unless total) | nothing | nothing; their Focus works |
| **Focus** | works, takes +2 | fizzles, stunned | works | both work |

- **Stunned** (hit by a Control): next Round you **pick openly first** (the opponent sees your card before picking) and you cannot be stunned again in that Round. The Rogue's Vanish also forces an open Pick (without the immunity).
- **Guard Break** (after the first real Duel, 2026-12-06: blocking every Round paid off): a Control that breaks a Block deals 2 more damage (`Rules.GUARD_BREAK`); the Control cards say "+2 vs Block". A Rogue that keeps breaking a Paladin who blocks every Round wins (test).
- **Enrage** from Round 13: every hit deals 1 more. After **Round 15** more health wins; equal health is a Draw. Both falling in the same Round: the one less deep in the negative wins (equal: Draw).
- Target length 8–12 Rounds: Bot against Bot (2026-12-06, with Guard Break) averages 9.5 Rounds, every class wins 45–54 %, 2.5 % draws.

## Flow (protocol, `Core/Session.lua`, `Core/Protocol.lua`)

- AddOn messages with prefix `OmnyArcade`, format `<version>|<TYPE>|<fields>` (version 1). The version and type come first in every version, so another version is answered with `DEC …|version`; the lobby shows "Other Omny Arcade version".
- **Challenge** (`CHAL`, whisper): the challenger takes seat 1. The challenged gets a popup (Accept / Decline, 30 s, then declined as timeout). Declined at once: already in a Duel or asked by someone else (busy), Do not disturb (dnd), in combat, in an instance; a second Challenge from the same player within 60 s of one that was declined, withdrawn or unanswered ("wait", rematches too). The challenger stops waiting after 35 s (no answer). Withdraw: `CAN`. Both challenging each other at once: the smaller id wins on both sides, one Duel.
- **Commit-reveal** for every hidden Pick (class = Round 0, then each Round): `LOCK` carries a hash of choice + secret salt and a checksum of the Duel so far; once both Locks are in, both `SHOW` choice + salt; each client checks the hash (mismatch or unplayable card: called off as **cheat**) and the checksum (mismatch: called off as **desync**). An open Pick is shown at once; the other side answers after seeing it.
- Both clients resolve the same Picks with the same Rules (lockstep, no host). The reveal stays **5 s**; a Lock of the next Round arriving during it is kept.
- **Pick timer 30 s** (an open-Pick answer: 30 s from when the open card arrives). No Pick in time: the class's free Block is played (marked AUTO / "(timeout)"); **three in a row** = giving up (afk). Silence beyond 30 s + 60 s grace: called off (noresponse).
- **Surrender** (button, asks first; also closing the window during a Duel): the opponent wins (`GG`). Giving up during the class pick, a reload or logout (`PLAYER_LOGOUT`): **called off** without a result (`BYE`); a Challenge sent is withdrawn, one waiting for an answer declined.
- **Rematch** after the Duel: a new Challenge to the same opponent, within 5 min of the end not declined for Do not disturb, combat or an instance (even after the window was closed); clicking Rematch while theirs waits accepts it; a declined rematch goes back to the result.
- **Practice vs Bot**: the **Training Dummy** is a second Session in the same client on a local line (0.15 s delay), so Practice plays the real protocol. It accepts, picks a class at random and thinks 1–3 s per Pick (`Core/Bot.lua`: rules of thumb + chance; counters an open Pick). Practice is never recorded.

## UI (designed with Fable; reworked after the first real Duel)

Feedback 2026-12-06: "not obvious what is happening", block spam. Rework (Fable's Must + Should):
- **Stage middle** says what to do now, big: YOUR TURN (green; "<them> has locked in. Your move."), PICK OPENLY / ANSWER (amber; "<them> plays Evasion. Pick what beats it."), WAITING (dim), with the seconds and the timer bar; at the reveal the keyword, coloured by who won the clash, and the health changes and stuns; at the end VICTORY / DEFEAT / DRAW / CALLED OFF with the reason and Rematch / Close; Surrender asks there (SURRENDER? Yes, surrender / No; before Round 1 it just calls the Duel off).
- **Last Round** on my panel's right side (my panel is 88 high, the window 640×468): the last revealed Round in plain words (`Core/Narrate.lua`: "Your Hammer of Justice breaks Un Ravell's Evasion: 4 damage, Un Ravell is stunned."), my lines green, theirs red; stays until the next reveal. Rules events carry kind, cards, damage and stun for it.
- **Log** grouped by Round ("Round 3 - GUARD BROKEN", then the same plain lines), with a one-line explanation of the game at the top; timeouts said in words.
- **Sides**: me green, the opponent red (panel stripes, slot labels, text). The revealed card that won the clash gets a green frame, the one that lost a red one and fades.
- **Cards**: the footer says what a card beats ("beats Control", "weak to Attack"), a Special shows "1x" (no more tag over the type); against an open card the hand says BEATS IT (green frame) / LOSES TO IT (faded) / no clash. Their locked card shows LOCKED IN on an accent wash, with a sound.
- **Opponent chips**: cost with the resource letter in its colour ("3 E"), the card they played last framed.

Original design:

- **Duel window** 640×438, movable (position per account), title bar "Class Duel", Round, Surrender, X. Top to bottom: opponent panel (class icon, name, health and resource bars, combo pips, up to 3 chips: STUNNED - OPEN PICK, STUN-IMMUNE, NEXT ATTACK x2, AFK n/3, … USED; their six cards as small chips for reference, dimmed when unaffordable), **stage** (my and their slot: "?", LOCKED, OPEN, the revealed cards; the keyword TRADE / BLOCKED / INTERRUPTED / EXPOSED / GUARD BROKEN / FIZZLED / CLASH / STANDOFF and the health changes) beside the **log** (every Round, mouse wheel), my panel (bars, chips, what to do now, seconds and timer bar), my **hand** (six cards 100×116: type stripe and label, icon, cost, name, text, the reason when unplayable; tooltip with the full card). Before Round 1 four class tiles replace stage and log (Ready button). After the Duel: VICTORY / DEFEAT / DRAW / CALLED OFF, Rounds, health left, the reason, Rematch (Accept rematch, Play again in Practice) and Close.
- Card type colours: Attack red `#E5645A`, Control amber `#E8B64C`, Block steel `#9FB4C8`, Focus blue `#5AA9E6`; the type is always written too.
- **Challenge popup** 260×96, top centre (movable): "Bob challenges you to a Class Duel." / "wants a rematch.", Accept / Decline, countdown; a sound.
- **Module Tab** (fills the Core's page, `OmnyForever.PAGE_W`/`PAGE_H`, 838×489 in the 840×560 Hub; since v0.1.2, before centred at 598×333; two columns of 387 px, 16 px from the edges and 32 px between them; the Group list shows 14 rows, the mouse wheel over them scrolls a bigger raid; the Stats list 15 rows, the settings below it): left Practice vs Bot, a name box + Challenge, the group members with their status (Ready + Challenge button, In a Duel, Do not disturb, Other Omny Arcade version, No Omny Arcade; asked by PARTY/RAID PING when the tab shows, Refresh), the Challenge waiting for an answer (Cancel). Right: Stats (W/L/D, % won, streak; Classes | Opponents | Recent), settings: Do not disturb, Sounds (on), Auto-emotes (off: /cheer on a win, /bow on a loss, plain emotes at the current target, real Duels only). Sounds: a Challenge, a Pick made, the reveal, a stun, win, loss.
- Violet accent `#B98CF5`. Slash: **`/oa`** (and `/omnyarcade`) because Polestar Arcade (installed) owns `/arcade`: `/oa`, `/oa duel [name]` (or the target), `/oa practice`, `/oa show`, `/oa ping [name]` (yourself by default: tests the line), `/oa debug`.

## Data

`OmnyArcadeDB` (per account): `settings = { dnd, sounds, emotes }`, `stats = { w, l, d, byClass, byOpponent, recent (20) }`, `duelWindow`, `popup` positions.

## Platform facts (seen in game 2026-12-06)

- **Names**: Forever characters have a surname. `UnitName(unit)` returns first name and surname (retail: name and realm); whispers and AddOn message senders use "First Surname", and there are no realms (EllesmereUI reads names the same way). Arcade joins them with `Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR` (or a space), uses `UnitNameUnmodified` for the player, drops any "-Realm" from senders, compares names without case and writes typed names with capitalised words ("un ravell" → "Un Ravell").
- `RegisterAddonMessagePrefix` returns `0` (success); AddOn whispers and PARTY messages arrive. `C_Timer` timers falling due together do not keep their order: the Practice line has its own ordered queue, and a Show that overtakes its Lock waits for it.
- `SOUNDKIT.IG_QUEST_FAILED` is missing: each sound has fallbacks (`/oa debug` shows the key used).
- The Training Dummy is called `<Training Dummy>`: "Training Dummy" could be a real name on Forever.

## To verify in game (Forever 16001)

- AddOn whispers arrive (`/oa ping` to yourself, then to a friend), also across factions? Message size and the throttle results (3/8/9 are retried).
- `/oa debug`: prefix registered, which SOUNDKIT keys exist, `DoEmote`.
- Spell icon paths of the cards and the class icon atlas (`CLASS_ICON_TCOORDS`).
- Card texts fit on 100×116 at the client's font size.
