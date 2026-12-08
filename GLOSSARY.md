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

## Where it is shown

**Hub**:
The Omny Forever window: the **Overview** plus one **Module Tab** per **Loaded Module**.
_Avoid_: Settings window, options, config

**Overview**:
The first tab of the **Hub**: every **Module** of the group with its status as it is since the last reload (**Loaded**, **Disabled**, **Unavailable**) and its tick; a tick asks, then switches the Module and reloads at once.

**Module Tab**:
The page of one **Loaded Module** in the **Hub**. Its size is the Core's page size (838×489 in the 840×560 Hub); a Module never hard-codes it.
_Avoid_: Settings page, panel

**Minimap Button**:
The single Omny Forever button at the minimap. It opens the **Hub**; its tooltip shows a status section per **Loaded Module**.
