# Omny Forever

A family of WoW Forever AddOns: one **Core** and several **Modules** that the player switches on and off one by one, shown together under one heading in the AddOn list.

## Language

**Module**:
An AddOn of the Omny Forever group that brings one game feature (e.g. BetaCarrot, UwUnravelator) and that the player ticks or unticks on its own (in the AddOn list or the **Overview**), for all characters; the switch takes effect with a reload.
_Avoid_: Plugin, sub-addon, feature, component, extension

**Core**:
The AddOn every **Module** depends on. It has no game feature of its own; it holds the **Hub**, the **Minimap Button** and the shared look.
_Avoid_: Base, framework, main AddOn, Omny (for the Core alone)

## Module status

**Loaded Module**:
A **Module** that is ticked and running since the last reload.

**Disabled Module**:
A **Module** that is not running since the last reload because the player unticked it. Not to be confused with a Module pausing itself (e.g. BetaCarrot's **Paused**), which needs no reload.
_Avoid_: Off, inactive, turned off

**Unavailable Module**:
A ticked **Module** that cannot load: another AddOn it needs is missing, unticked or cannot load itself (e.g. UwUnravelator without Auctionator), or the client refuses the Module itself (e.g. out of date).
_Avoid_: Broken, failed

## Conditions

**Condition**:
One requirement, in BetaCarrot of a **Situation**, in SnackBar of a **Setup**: a **Building Block**, its values and whether it is negated (Ignore / Is / Is not). Both Modules use the same ones, by the same rules (all must hold; of several values one is enough) and in the same editor; the Core holds them since 0.6.0. DingDong's Conditions are its own.
_Avoid_: Rule, filter, trigger

**Building Block**:
One kind of **Condition**. Shared: **Talents** (Primary or Secondary, the player's two sets of talents as the Talents window names them), **Instance Type** (Open World, Dungeon, Raid, Battleground), **Group** (Solo, Party, Raid), **Resting** (an inn or a city), **Mounted** (flight paths do not count) and **Place**. Only in BetaCarrot: Fishing Pole, Gathering. Only in SnackBar: Equipment Set (in BetaCarrot it would switch itself on and off without end: a Situation that puts on gear breaks the set it depends on).
_Avoid_: Condition type, criterion; for Talents: spec, talent group, dual spec

## Where it is shown

**Hub**:
The Omny Forever window: the **Overview** plus one **Module Tab** per **Loaded Module**.
In combat it is **Locked**: greyed, its pages readable but not usable; moving and closing it and the sidebar stay in use.
_Avoid_: Settings window, options, config

**Overview**:
The first tab of the **Hub**: every **Module** of the group with its status as it is since the last reload (**Loaded**, **Disabled**, **Unavailable**) and its tick; a tick asks, then switches the Module and reloads at once.

**Module Tab**:
The page of one **Loaded Module** in the **Hub**. Its size is the Core's page size (838×489 in the 840×560 Hub); a Module never hard-codes it.
_Avoid_: Settings page, panel

**Minimap Button**:
The single Omny Forever button at the minimap. It opens the **Hub**; its tooltip shows a status section per **Loaded Module**.

**What's New**:
The Core's window with the **News** of the Core and the **Loaded Modules**. It opens by itself once after an update (unless "Show after updates" is unticked), never in combat or in an instance; `/omny news` and the **Overview** open it by hand.
_Avoid_: Changelog (that is `CHANGELOG.md`), release notes, patch notes

**News**:
What a **Module** (or the Core) tells the player about its versions, a few short lines each, every line with a headline. The first one is shown large. A link in a line shows as a button to a **News Target**.

**News Target**:
A place in a **Module Tab** or the **Overview** that a link in the **News** opens and highlights; each Module names its own.

**Debug Window**:
The Core's window that every debug command (`/omny debug`, `/gd debug`, `/snack debug`, ...) fills instead of chat: a header line (Module, version, client, time) and the command's lines as plain text, selected when it opens so Ctrl+C copies it whole. Chat gets one line saying so.
_Avoid_: Debug popup, copy box, log window
