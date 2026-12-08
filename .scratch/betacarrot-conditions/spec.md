# BetaCarrot – Battleground, a bigger Hub, and Situations built from Conditions

Status: resolved

Terms: BetaCarrot GLOSSARY (Situation, Assignment, Unchanged, Priority, Default Priority, Equipment Slot, Adopting, Gathering Hold …) and the Omny Forever GLOSSARY (Hub, Module Tab). Grilled with the user on 2026-12-06 (German conversation; decisions Q1–Q19 below). Builds on BetaCarrot 1.3.0 (`OmnyForever_BetaCarrot`, Desert and the player-set Priority included).

## Problem Statement

1. In a battleground the Mounted Situation puts the Carrot on a Stick on again, so my battleground gear does not stay on. There is no Situation for battlegrounds.
2. Every Situation is a fixed rule in code. When I want gear for a place or a case BetaCarrot does not know (a zone, a city, "mounted but not in Tanaris"), I have to ask for a new version. I cannot add zones to Desert or Undead Area myself (only the Plaguelands switch exists).
3. The Hub is 600×404; BetaCarrot's tab is already full, and a Conditions editor will not fit.

## Solution

- A new **Battleground** Situation (first, on the current architecture).
- The Omny Forever **Hub grows to 840×560** for every Module; the Core publishes the page size.
- Situations become **data**: each is a list of **Conditions** built from five building blocks. Today's Situations become **Presets** (prefilled, editable, resettable, deletable and re-addable). The player can create, rename and delete their own Situations. Zones are picked from a fixed list, taken from where the player stands, or typed by name or ID.

## Decisions (grilling 2026-12-06)

- **Q1** Battleground ships first as its own small slice on today's architecture; the refactor later turns it into a Preset.
- **Q2** **Battleground** = inside a battleground instance (`instanceType == "pvp"`; WSG, AB, AV alike). No arena. Whether Forever reports `"pvp"` is checked in game with `/carrot debug`.
- **Q3** Default Priority: Fishing > Mining > Herbalism > Skinning > **Battleground** > Desert > Mounted > Undead Area > Raid > Dungeon > Open World. Battleground's Unchanged slots fall through to Mounted (leave a Trinket Slot Unchanged → the Carrot still comes while riding in a BG; set both → it never comes in a BG).
- **Q16** Battleground's default Assignment is empty. Existing characters get Battleground in their own Priority at its default place (the existing `normalizeOrder` rule: directly above the Situation that follows it in the Default Priority).
- **Q4** A Situation is active when **all** its Conditions hold (AND). A Condition with several values holds when **one** of them matches (OR). Every Condition can be **negated** ("not"). No nested AND/OR trees.
- **Q5** Building blocks = exactly those that exist today, nothing new:
  - **Mounted** – on a mount, flight paths do not count.
  - **Instance Type** – one or more of Open World / Dungeon / Raid / Battleground.
  - **Place** – one or more zones / instances / names (see Q7, Q9, Q11, Q17, Q18).
  - **Fishing Pole** – a fishing pole in the Main Hand.
  - **Gathering** – one or more of Mining / Herbalism / Skinning (mouseover detection out of combat, with the 10 s Gathering Hold).
  - No "in combat" block (nothing is swapped in combat anyway).
- **Q12** Special rules belong to the building block, not to a Situation name: the fishing pole stays in the Main Hand for **every** Situation with a Fishing Pole Condition that leaves the Main Hand Unchanged; the Gathering Hold belongs to the Gathering block.
- **Q6** Today's Situations become **Presets**: ordinary Situations with prefilled Conditions (Desert = Mounted + Place {the desert list}, Undead Area = Place {Stratholme, Scholomance, Naxxramas}, Raid = Instance Type {Raid}, …). The player may change their Conditions, reset them to the Preset, delete them and add them again from the Preset list. **Open World** stays fixed: always active, always last, Adopting, no Conditions, cannot be deleted or renamed.
- The Plaguelands switch goes away: the Plaguelands are two Places the player can add to Undead Area.
- **Q11** Place rule: **inside an instance only instance entries match, outside only zone entries match** (so the Badlands do not count in Uldaman, the Plaguelands do not count in Stratholme). This replaces Desert's special rule.
- **Q9** Zones come from (a) a **fixed Zone List** in the AddOn: all Classic zones, dungeons, raids and battlegrounds with uiMapID / instance ID and enUS + deDE names; (b) **"Add current zone"** (map ID, instance ID and zone name of where the player stands); (c) **manual entry**.
- **Q17** Manual entry accepts a number (matched as a uiMapID or an instance ID) or a name (case-insensitive, matched against the zone name **and** the subzone name, in whatever language the player typed).
- **Q18** Typed names also match **subzones** (Booty Bay, Gadgetzan, Light's Hope Chapel). The fixed list and "Add current zone" stay at whole zones and instances.
- **Q10** Zone picker: a window with a **search box** and groups (Eastern Kingdoms, Kalimdor, Dungeons, Raids, Battlegrounds); click adds, picked entries are ticked, a second click removes.
- **Q13** A new own Situation goes to the **top** of the Priority; the player moves it with Up/Down.
- **Q8** Situations with their Conditions are saved **per character** (like Assignments and Priority today). No account-wide definitions (a later "copy from character" is possible).
- **Q14** Migration: Assignments and the player's Priority are kept; today's Situations become their Presets with today's Conditions; if the Plaguelands switch was **on**, Undead Area gets the two Plaguelands zones.
- **Q15/Q19** The whole Hub grows to **840×560** (user: "gerne noch etwas größer"); the Core exposes the page size as a value instead of the hard-coded 598×333 in every Module; the other Modules centre their current layout for now. BetaCarrot's tab gets two sub-views right of the Situation list: **Gear** (today's slot view) and **Conditions** (the editor); below the list "+ New" and "+ Preset"; the list scrolls.
- A **HTML prototype** of the Conditions editor and zone picker comes before the UI is built (local file, see below); the user clicks through it and approves.
- Own decision (user delegates details): every Situation except Open World can be renamed and deleted; a deleted Preset comes back from "+ Preset" with its Preset Conditions and an empty Assignment.

## Approved UI (ticket 03, 2026-12-06)

The user clicked through the prototype `D:\T3Code\WoWForever\betacarrot-conditions-prototype.html` (outside the repo) and approved **variant C** together with all recommended answers. Tickets 04, 06 and 07 build this:

- **Q20 – one Condition per building block.** A Situation has at most one Condition of each of the five building blocks (no "Place X and not Place Y"); the OR within a block covers the cases. The model may enforce it (Settings API: set / clear a block instead of add / remove by index).
- **Conditions sub-view = fixed grid (variant C).** All five building blocks always shown, in the order Mounted, Instance Type, Place, Fishing Pole, Gathering. Each row: name and one-line description, a three-way control **Ignore / Is / Is not** (Ignore = no Condition of that block), the values inline (toggle options for Instance Type and Gathering; chips plus a "Zones…" button for Place; just the description for Mounted and Fishing Pole). No add menu, no nested scrolling.
- **Empty values:** a Condition without values (Instance Type, Gathering or Place empty) is shown in red ("Pick at least one") and never holds, so the Situation is inactive.
- **Above the grid:** a tag PRESET / PRESET, CHANGED / OWN SITUATION, a short rule text ("All Conditions must hold. Several values: one of them is enough."), and **Reset to Preset** only while the Conditions differ from the Preset. It resets only the Conditions (name and gear stay).
- **Zone picker = a window** over the right side of the page (Q10): title "Place: <Situation>", search box (enUS, deDE and ID), collapsible groups Eastern Kingdoms / Kalimdor / Dungeons / Raids / Battlegrounds with a count of ticked entries, rows with a tick and the ID; a "Your entries" group on top lists typed and current entries to untick. Footer: **Add current zone** (shows where you stand), manual entry (name or number) with Add / Enter, and a one-line message. Closes with x, Esc or selecting another Situation.
- **Entries:** a typed name or number that is in the Zone List (e.g. "Tanaris", "Tausend Nadeln", "1446") ticks that list entry instead of adding a NAME/ID entry. "Add current zone" ticks the list entry when the zone is in the list; only zones the list does not know become a HERE entry (map ID, instance ID and zone name, no subzone). Typed and current entries are chips with a NAME / ID / HERE tag.
- **Header row:** the name, Up / Down, Reset (only when the order is not the default), and on the right **Rename** / **Delete** (Open World: a FIXED tag instead). Rename is inline in the heading (click the name or "Rename"; Enter saves, Esc cancels; an empty or duplicate name keeps the old one; max 28 characters). Delete asks in a popup inside the Hub.
- **Generated hint:** the line under the heading is generated from the Conditions ("Active when mounted and in Durotar, The Barrens, Thousand Needles +6."; with no Conditions: "No Conditions yet: never active."). It replaces the fixed HINT texts.
- **Sub-views:** "Gear" (today's slot view) and "Conditions", with counts (items set / Conditions). The chosen sub-view stays when switching Situations; "+ New" opens Conditions. Open World keeps the Conditions sub-view with a short text (always active, no Conditions, always last).
- **List:** 200 px wide (was 180), scrolls, no marker for own vs. Preset Situations. Below it **+ New** and **+ Preset (n)** (greyed out when no Preset is deleted; a menu of the deleted Presets).
- **+ New:** "New Situation" (numbered when taken), on top of the Priority, selected, Conditions open, name field focused; never active until it has a Condition.
- **Re-added Preset:** its Preset Conditions, empty gear, back at its Default Priority place (directly above the next existing Situation of the Default Priority, like `normalizeOrder`).
- **Priority Reset with own Situations:** own Situations stay on top in their current order; the Presets go back to the default order below them.
- **Footer:** "Active now: …" on the left; the **Paused** switch moves to the footer's right (where the Plaguelands switch was).

- **Q21 – Battleground's place in a saved Priority (for ticket 04).** Battleground always lands **directly above the higher of Desert and Mounted** in a saved Priority, not blindly above Desert, so Mounted never wins in a battleground. This only matters for characters who changed their order (in the default order Desert is above Mounted anyway). Apply it where Battleground is inserted into a saved order (`normalizeOrder` for a missing key) and once in the v3 → v4 migration (a character whose order already has Battleground below Mounted from 1.4.0 gets it moved up). After that, the player's own Up / Down is kept.

## Implementation notes

- Keep the decision logic pure Lua (Conditions → active Situations → Engine resolution unchanged). `Situations.Detect` keeps its contract (active keys in the player's Priority order). Custom Situations need stable keys (e.g. `Custom1`, `Custom2`, … or generated ids) – Assignments and `db.order` stay keyed by Situation key.
- Existing behaviour for existing characters must not change through the migration (test it: same `world` → same active Situations before and after).
- DB version bump to 4 for the Conditions migration (the Battleground slice needs no bump: a missing key is the marker, as Desert did).
- Zone IDs in the fixed list are unverified on Forever (Classic Era numbering assumed, as for Desert); `/carrot debug` prints map ID, instance ID, zone and subzone so the user can check.
- New terms go into the BetaCarrot GLOSSARY with the ticket that introduces them: Condition, Building Block (pick one word and stick to it), Preset, Place, Zone List.
- Tests: `powershell -ExecutionPolicy Bypass -File test.ps1` in the repo root (LuaJIT on the PATH). Install with `install.ps1`.

## Tickets

`issues/01` … `issues/07`, in order (each is blocked by the one before, except where stated).
