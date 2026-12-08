# UwUnravelator

A WoW Forever AddOn that unravels a crafted item into the reagents it is made from and shows what those reagents cost at the auction house.

## Language

**Crafted Item**:
An item that at least one **Recipe** creates. Only Crafted Items get a **Breakdown**.
_Avoid_: Craftable, product

**Recipe**:
A profession spell that turns **Reagents** into a **Crafted Item**. Every Recipe counts, whether or not the player knows it.
_Avoid_: Pattern, plan, schematic, formula (those are the items that teach a Recipe)

**Yield**:
How many **Crafted Items** one cast of a **Recipe** creates (e.g. 5 for Dense Sharpening Stone). Prices are always shown per single Crafted Item.

**Reagent**:
An item a **Recipe** consumes, together with the quantity it needs.
_Avoid_: Mat, material, component, ingredient

**Intermediate**:
A **Reagent** that is itself a **Crafted Item** (e.g. Thorium Bar, made from Thorium Ore). It is resolved one level deep. It is bought unless the player made a **Craft Choice** for it (or it cannot be bought).
_Avoid_: Sub-recipe, nested reagent

**Craft Choice**:
The player's decision to Craft an **Intermediate** instead of buying it. Off by default, remembered per Intermediate, and applies wherever that Intermediate is a Reagent.
_Avoid_: Craft mode, override

**Unit Price**:
The price of one **Reagent**: the cheaper of **AH** and **Vendor**, or **Craft** for an **Intermediate** with a **Craft Choice**.

**Price Source**:
Where a **Unit Price** comes from: **AH** (last scanned auction price), **Vendor** (merchant buy price) or **Craft** (crafting an **Intermediate** from its own Reagents).

**Line Total**:
Quantity × **Unit Price** of one **Reagent** in a **Breakdown**.

**Unpriced Reagent**:
A **Reagent** with no **Price Source** at all. Shown as "?"; it makes the **Craft Cost** a lower bound.

**Craft Cost**:
The sum of all **Line Totals**, divided by the **Yield**: what one **Crafted Item** costs to make.
_Avoid_: Mat cost, material price

**AH Price**:
The last scanned auction price of the **Crafted Item** itself.

**Margin**:
**AH Price** minus **Craft Cost**. Positive means crafting is cheaper than buying.
_Avoid_: Profit (selling is not the only use)

**Stale Price**:
An **AH** price whose last scan is 3 or more days old. Marked with its age.

**Breakdown**:
The full listing for one **Crafted Item**: every **Reagent** with quantity, **Unit Price**, **Price Source** and **Line Total**, then **Craft Cost**, **AH Price** and **Margin**.

**Summary**:
The short form of a **Breakdown**: only **Craft Cost**, **AH Price** and **Margin**.

## Where it is shown

**Item Tooltip**:
Any tooltip of a **Crafted Item**. Shows the **Summary**; with Shift held, the whole **Breakdown**.

**Breakdown Panel**:
A panel docked to the auction house window that shows the **Breakdown** of the item selected in the search results, and can search the auction house for its **Reagents**.
