# 06: Tab – Gear / Conditions sub-views, the Conditions editor and the zone picker

**What to build:** BetaCarrot's Module Tab redesigned for the 838×489 page as approved in ticket 03: Situation list on the left (scrolls), sub-views **Gear** (today's slot view) and **Conditions** on the right. Conditions editor: add/remove Conditions of the five building blocks, pick values, "not" toggle, "Reset to Preset" for Presets. Zone picker window: search, groups, ticks, "Add current zone", manual entry (name or number). Open World shows no Conditions editor. Rules: `../spec.md`, the approved prototype `D:\T3Code\WoWForever\betacarrot-conditions-prototype.html` and ticket 03's Comments.

**Blocked by:** 05

**Status:** resolved

- [x] UI wired to the pure Settings API from 04; edits take effect at once (re-evaluate).
- [x] Smoke test drives the editor and picker (add Place via list, current zone, manual name, manual ID; not; remove; reset).
- [x] SPEC UI section updated. Tests green, `install.ps1` run, in-game check list for the user.

## Comments

### 2026-12-06 – approved prototype (ticket 03)

Build **variant C** as described in `../spec.md`, "Approved UI (ticket 03, 2026-12-06)":
- Conditions sub-view = fixed grid of all five building blocks (Mounted, Instance Type, Place, Fishing Pole, Gathering), each with **Ignore / Is / Is not** and its values inline; no "add Condition" menu; one Condition per block (Q20). Empty values in red ("Pick at least one").
- Above the grid: tag PRESET / PRESET, CHANGED / OWN SITUATION, the rule text, **Reset to Preset** only while changed.
- Zone picker as a **window** over the right side of the page: search (enUS / deDE / ID), collapsible groups with ticked counts, "Your entries" group, **Add current zone**, manual entry with a one-line message; closes with x, Esc or another Situation.
- Sub-view tabs Gear / Conditions with counts; the chosen one stays when switching Situations; Open World shows a short text under Conditions.
- **Generated hint** under the heading replaces the fixed HINT texts.
- **Paused** switch moves to the footer's right; list 200 px wide, scrolling.

### 2026-12-07 – done (BetaCarrot 2.2.0)

**Files:** new `Core/Editor.lua` (pure: `Hint`, `EntryLabel` / `EntryTag` / `EntryDetail` for chips, `PickerRows`, `AddedMessage`, the grid's texts `BLOCK_NAME` / `BLOCK_DESC` / `VALUES` / `VALUE_NAME`); `Core/Settings.lua` (`SetBlockState`, `ToggleValue`, `AddPlace`, `IsDefaultOrder`; `ResetOrder` shares the order it builds); new `UI/Conditions.lua` (the grid), new `UI/ZonePicker.lua` (the window); `UI/Tab.lua` rewritten (200 px scrolling list of all Situations, heading, generated hint, Gear / Conditions sub-tabs with counts, Paused switch in the footer, `UI.Edited`); `UI/Style.lua` (colours for the editor); TOC (Editor.lua, Conditions.lua, ZonePicker.lua, 2.2.0). Tests: new `tests/editor_spec.lua` (hint for every block, not, never, Open World; chips; picker rows with Your entries, counts, search, collapse, nothing found; messages), `tests/settings_spec.lua` (block state, toggle, add, default order), `tests/harness.lua`, `tests/run.lua`, `tests/smoke.lua` (drives the editor and the picker: sub-views and counts, hint, list entry via search, Add current zone in a listed and an unlisted zone, typed name (Enter), typed number (Add), typed deDE name and list ID tick the entry, Is not, chip x, Your entries, Esc / x / another Situation close the picker, Reset to Preset, value options and the red empty Condition, Ignore, an edit taking effect at once (Carrot off / on), own Situation and Place opening the picker, "+n more", Ignore misclick restore, Open World, list scrolling and following Up / Down). Docs: SPEC (UI section, extension "the Conditions editor (2.2.0)"), README; GLOSSARY unchanged (no new terms).

**Decisions:**
- Hint phrases: "mounted", "in a dungeon or a raid", "in the open world", "in A, B, C +n" (more than four Places), "holding a fishing pole", "hovering ore veins / herbs / skinnable corpses", each with "not"; a Condition without values: "Never active until Place has a value." (several: "until Instance Type and Gathering have values."); typed names in straight quotes (no curly quotes / ellipsis glyphs: unsure in the WoW font; "Zones..." with three dots).
- Is on an ignored Place opens the picker at once (prototype). Ignore keeps the values in the tab until the next reload, so Is / Is not after a misclick brings them back (review finding; saved data still drops the Condition, as Q20 says).
- Chips that do not fit in three lines become "+n more" (opens the picker); long typed names are cut.
- Esc closes the picker when its search or entry box has focus (the search box is focused on open); otherwise Esc closes the whole Hub with the picker. No `SetPropagateKeyboardInput` (protected in combat on modern clients).
- Collapsed groups stay collapsed until the next reload; a search opens every group with a hit.
- The space below the list (40 px) and right of the heading row are left empty for ticket 07 ("+ New", "+ Preset", Rename, Delete, the FIXED tag).

**Review (`/code-review`, high):** fixed – the selected Situation scrolled out of view after Up / Down / Reset, long chip labels not cut, re-clicking the selected row closed the picker, every edit redrew twice, a misclick on Ignore lost all values, two wrong comments, an unused `UI.Selected`.

**Tests:** `test.ps1` all green (BetaCarrot 128 + smoke). `install.ps1` run 2026-12-07.

**In-game check (user):** `/reload`, `/carrot`. (1) The list is wider (200 px), the Paused switch sits in the footer on the right; Paused still works. (2) Under the heading a generated line, e.g. Desert "Active when mounted and in Durotar, The Barrens, Thousand Needles +6." (3) Sub-tabs Gear / Conditions with counts; Gear works as before (click / right-click a slot); the chosen sub-tab stays when you pick another Situation. (4) Conditions of Desert: the five rows, Mounted and Place on Is, nine chips plus "Zones..."; chip tooltips show enUS / deDE and the ID. (5) Undead Area → Zones...: the window over the right side; type "pest" (both Plaguelands with their German names), tick Western Plaguelands; tag PRESET, CHANGED and Reset to Preset appear; "Add current zone" where you stand (message line); type "Booty Bay" + Enter and "1446" + Add; remove a chip with x; Esc in the search box, x and clicking another Situation close the window; Reset to Preset brings the three instances back. (6) Raid: untick Raid in Instance Type → the row turns red ("Pick at least one") and the hint says never active. (7) An edit takes effect at once: e.g. Mounted → Is not while riding takes the Carrot off, Is puts it back. (8) Open World → Conditions shows the short text. Please look for: text running over edges (chips, the Instance Type options in one line, the picker's deDE names), whether the mouse wheel scrolls the list and the picker, and whether Esc in the search box closes only the picker.

