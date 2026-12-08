# 07: Tab – New, Preset, rename, delete

**What to build:** "+ New" (new own Situation at the top of the Priority, named, empty Conditions → never active until it has one; decide and document), "+ Preset" (list of deleted Presets to add back), rename (inline or popup), delete (confirm), as approved in ticket 03. Open World cannot be renamed or deleted. Rules: `../spec.md` (Q6, Q13, own decision), ticket 03's Comments.

**Blocked by:** 06

**Status:** resolved

- [x] Smoke test: create, rename, move, delete (Assignment and order entry gone), re-add a Preset, reload keeps everything.
- [x] README/SPEC/GLOSSARY final pass for the whole feature; PLAN updated. Tests green, `install.ps1` run, in-game check list for the user.

## Comments

### 2026-12-06 – approved prototype (ticket 03)

As in `../spec.md`, "Approved UI (ticket 03, 2026-12-06)":
- **+ New**: "New Situation" (numbered when taken), on top of the Priority, selected, Conditions sub-view open, inline name field focused; never active until it has a Condition (the generated hint says so).
- **+ Preset (n)**: greyed out when no Preset is deleted; otherwise a menu of the deleted Presets; a re-added one comes with its Preset Conditions, empty gear, at its Default Priority place.
- **Rename**: inline in the heading (click the name or "Rename" on the right of the header row; Enter saves, Esc cancels; empty or duplicate keeps the old name; max 28 characters).
- **Delete**: "Delete" on the right of the header row, confirm popup inside the Hub (mentions lost gear; for a Preset that it can come back via + Preset).
- Open World: a FIXED tag instead of Rename / Delete, no Up / Down. Priority Reset keeps own Situations on top.

### 2026-12-07 – done (BetaCarrot 2.3.0)

**Files:** `UI/Tab.lua` (below the list "+ New" and "+ Preset (n)" with its menu on a click catcher; the heading row: click on the name or "Rename" opens an inline box, "Delete" opens a confirm popup on a shade over the tab, a FIXED tag for Open World; the heading cut at 300 px); `Core/Settings.lua` (`RenameSituation` refuses names over 28 characters instead of cutting them; `AddPreset` numbers the name when an own Situation took it; shared `freeName`); `Core/Editor.lua` (`DeleteQuestion`, `PresetButtonLabel`); TOC 2.3.0. Tests: `tests/settings_spec.lua` (rename refuses 29 characters, 28 with umlauts and surrounding spaces pass; a re-added Preset with a taken name is numbered), `tests/editor_spec.lua` (Delete question for a Preset / own Situation, with and without gear; the "+ Preset" label), `tests/smoke.lua` (+ New: numbered name, on top, selected, Conditions open, name in the box; Enter saves trimmed; click on the name; Esc cancels; taken, empty and 29-character names keep the old one; Down while renaming saves then moves; Delete popup text, Cancel, Delete removes Situation, Assignment and order entry and selects the next one; deleting a Preset, "+ Preset (1)", the menu, a click beside it closes it, re-adding it (Conditions, empty gear, above Mounted, selected); Open World FIXED and no click-to-rename; a reload (copied saved table through PLAYER_LOGIN) keeps names, order, gear, Conditions and deletions). Docs: SPEC (UI section; Settings API: rename refuses, AddPreset numbers; new extension "managing Situations (2.3.0)"), GLOSSARY (Situation: unique names, max 28; Preset: "+ Preset", numbered when taken; Own Situation: "+ New", never active without a Condition, does not come back; Open World: cannot be moved, FIXED), README, `docs/PLAN.md` (the series: all tickets built, the collected in-game check).

**Decisions:**
- Rename follows the approved UI: the box takes at most 28 characters (`SetMaxLetters`), and `RenameSituation` refuses a longer name (was: cut to 28, ticket 04) – an empty, taken or too long name keeps the old one without a message (prototype).
- Leaving the rename box saves (as in the prototype a click elsewhere): another Situation, Up / Down, Reset, a sub-view, + New, + Preset, Delete, closing the tab, or the box losing focus; Esc cancels.
- After Delete the Situation that takes the deleted one's place is selected (prototype); a re-added Preset is selected.
- Re-added Preset whose name an own Situation took in between: numbered ("Desert 2"), like "New Situation 2" (review finding; names stay unique).
- Own keys stay "highest + 1": deleting the newest own Situation frees its key for the next one (its Assignment and order entry are gone with it).
- The Delete popup and the "+ Preset" menu are frames on the page (strata DIALOG): the shade / catcher takes the clicks; Esc with the popup open closes the whole Hub (no protected keyboard API), the popup with it.
- The heading is cut at 300 px (measured with an unbound FontString), so Up / Down / Reset never run under Rename / Delete (review finding).

**Review (`/code-review`, high):** fixed – a re-added Preset could share its name with an own Situation, a wide name pushed Up / Down / Reset under Rename / Delete, SPEC still described the old rename.

**Tests:** `test.ps1` all green (BetaCarrot 131 + smoke). `install.ps1` run 2026-12-07.

**In-game check (user, after a client restart):** `/carrot`. (1) Below the list "+ New" and "+ Preset" (greyed out). (2) + New → "New Situation" on top, Conditions open, the name selected in a box: type a name + Enter. Give it a Condition and an item, check it swaps; Up / Down. (3) Click the name → box; Esc cancels; "mounted" or an empty name keeps the old one; a click elsewhere saves; the box stops at 28 characters; a long name does not push Up / Down under Rename / Delete. (4) Delete → popup over the tab naming the gear; Cancel; Delete → gone from the list, the footer and the Minimap tooltip, the next one selected. (5) Delete a Preset (e.g. Raid) → "+ Preset (1)"; the menu lists it; a click beside it closes it; choosing it brings it back (Conditions, empty gear, default place, selected). (6) Open World: FIXED, no Rename / Delete / Up / Down. (7) `/reload` keeps it all. Look for: text over edges (popup, menu, heading box), whether Enter / Esc in the box work and whether the box loses focus when you click a button. The whole series' check: `docs/PLAN.md`.
