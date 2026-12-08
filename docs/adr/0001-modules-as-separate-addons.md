# 0001 – Modules are separate AddOns in one TOC Group, not folders inside one AddOn

## Context
Omny Forever bundles BetaCarrot and UwUnravelator (and later more) as Modules the player can switch on and off. Alternatives were: (a) one AddOn folder with the Modules as subfolders and an own on/off switch per Module in Omny's settings, or (b) one AddOn per Module, grouped in the AddOn list like AtlasLoot Forever and EllesmereUI do.

## Decision
(b): one Core AddOn `OmnyForever` plus one AddOn per Module (`OmnyForever_<Module>`), each with `## Dependencies: OmnyForever` (plus its own requirements), `## Group: OmnyForever` and `## Category: Omny Forever`. A Module is switched on and off with the game's own AddOn enable state (AddOn list or the Hub's Overview, both per character); no own switch, no `LoadOnDemand`.

_Note (2026-12-05, Slice 2):_ "both per character" does not hold: WoW Forever does not keep per-character enable states (a per-character disable does not stick over a reload, and the enable state shows no change before the reload). The Overview therefore switches a Module for all characters and reloads at once.

## Consequences
- Switching a Module on or off takes a reload; a Disabled Module costs nothing at runtime and needs no stop/unhook logic.
- Missing requirements (UwUnravelator without Auctionator/AtlasLoot) are handled by the game: the Module stays unloaded and shows as Unavailable.
- Modules cannot share a private addon namespace; the Core exposes a global `OmnyForever` table that Modules use.
- Each Module keeps its own SavedVariables (`BetaCarrotDB` per character, `UwUnravelatorDB` per account).
