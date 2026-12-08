# 01: Battleground Situation

**What to build:** A new fixed Situation **Battleground** in `OmnyForever_BetaCarrot`, active inside a battleground instance (`world.instanceType == "pvp"`). Default Priority: Fishing > Mining > Herbalism > Skinning > Battleground > Desert > Mounted > Undead Area > Raid > Dungeon > Open World. Empty default Assignment. Existing characters get it in their saved Priority at its default place (existing `normalizeOrder` rule), no DB version bump. Tab description: "Active inside a battleground (WSG, AB, AV)". Rules: `../spec.md` (Q1, Q2, Q3, Q16).

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Test-first (`tests/situations_spec.lua`, `settings_spec.lua`): detected in `pvp`, not elsewhere; order with Mounted (Unchanged slots fall through to Mounted); a saved Priority without Battleground gets it directly above Desert; fresh and old characters get an empty Battleground Assignment.
- [x] Tab label/description, tooltip and `/carrot debug` show it.
- [x] GLOSSARY (Battleground, Default Priority list), SPEC (extension section), README. Version 1.4.0.
- [x] Tests green (`test.ps1`), `install.ps1` run.
- [x] Note the in-game check for the user: enter WSG/AB/AV → `/carrot debug` shows instance type `pvp` and "Battleground" active.

## Comments

### 2026-12-06 – done (BetaCarrot 1.4.0)

**Files**
- `OmnyForever_BetaCarrot/Core/Situations.lua` – `Battleground` in `ORDER` (between Skinning and Desert), `LABEL`, detection `world.instanceType == "pvp"`.
- `OmnyForever_BetaCarrot/UI/Tab.lua` – hint "Active inside a battleground (WSG, AB, AV)"; sidebar rows 28 → 26 px.
- `OmnyForever_BetaCarrot/tests/situations_spec.lua`, `tests/settings_spec.lua` – new tests (pvp only, not arena; falls through to Mounted; saved 1.3.0 Priority gets it directly above Desert; empty Assignment for fresh and old characters), default-Priority lists updated.
- `OmnyForever_BetaCarrot/tests/smoke.lua` – order indices shifted by one; Battleground in tooltip, tab row + hint and `/carrot debug`; the smoke clock is moved past the Gathering Hold so the check does not depend on CPU time.
- `GLOSSARY.md` (Battleground, Default Priority), `docs/SPEC.md` (extension section), `README.md`, TOC 1.4.0.
- Settings.lua needed no change: `normalizeOrder` and the Assignment fill-in loop already handle a new Situation in `ORDER`.

**Decisions beyond the spec**
- Sidebar row height 26 px (was 28) so 11 Situations fit the 299 px above the footer on today's 598×333 page; ticket 02 grows the Hub.
- Review note (kept to Q16, not changed): a player who moved Mounted above Desert gets Battleground directly above Desert, i.e. below Mounted, so Mounted would still win the Trinket Slots in a BG until the player moves Battleground up. Written into SPEC; the user may want Battleground above whichever of Desert/Mounted is higher – decide if it matters.
- `/carrot debug` already printed the instance type (`GetInstanceInfo() ... type=`); no change needed there.

**In-game check for the user**
Enter WSG, AB or AV → `/carrot debug` shows `type=pvp` in the GetInstanceInfo line and "Battleground" in "Active Situations"; the BetaCarrot tab shows the green dot at Battleground and the Situation list (11 rows) fits without overlapping the footer. Mount up inside: with an empty Battleground Assignment the Carrot still comes.
