# SnackBar

A **Module** of Omny Forever that shows the consumables the player picked on one bar on screen: how many are left in the bags and how long their buffs still run.

## Language

**Snack**:
A consumable (potion, elixir, flask, food, scroll …) the player picked to be shown on the **Bar**. Picked per character, up to 24 on each **Bar** of a **Setup**, in the order the player sets; or, in **Bag Mode**, every consumable in the bags.
A Snack need not be in the bags: one the player does not own shows with 0.
_Avoid_: Consumable (for a picked one), tracked item, reagent (a **Reagent** is something else)

**Reagent**:
An item a spell of the character's class uses up (Ankh, Symbol of Kings, a candle, Flash Powder ...), from the list shipped in `Core/Reagents.lua` (Forever's client data: the reagents of the spells a class learns). No **Snack**: it has no **Buff**, is not clicked and does not count toward the 24 of a **Bar**. Each Setup says on its **Reagent Bar** which of them it shows; the Shopping page (part Reagents) lists those of the class with the same columns as the **Snacks**, Bags, Bank & alts (only shown: what is on other characters is never taken off Buy), Want and Buy, and with Auto-buy and Low at, the same in every Setup. Buy is what the bags lack for one a vendor sells (the bank does not count for **Auto-buy**), and what bags and bank lack for one from the auction house. About is what Buy costs where it comes from (a vendor, or the auction house by Auctionator's last scan), or the price of one with nothing to buy; Reagents never count for Full buffs or Per wipe. One is low once the bags hold **Low at** or fewer, also at 0, and then shows on the **Reagent Strip** if the Setup on screen has it. On it from the start: the Reagents of the highest rank the character knows of each spell (the Ironwood Seed, not the four seeds of the lower ranks of Rebirth); not the materials of a rogue's poisons, nor the Reagents of travel spells (Light Feather, Shiny Fish Scales, Fish Oil) until the player puts them on. While the character knows none of the spells that use one, at no rank, it stays off the Strip even when the Setup has it; it is greyed and names the spell and its level (Not learned yet). Auto-buy and the Shopping page are not affected, nor are poison materials (recipes). Its numbers are kept per character. It can have a Want of its own, typed in its row on the Shopping page (part Reagents); Soul Shards take none, as they are made by a spell and bind. Light Feather, Shiny Fish Scales, Fish Oil, Blinding Powder and Fadeleaf are not sold by vendors either, but trade: they have no Auto-buy, their row says Auction house, and what is missing to the Want is on the **Shopping List**, as for such **Ammunition**.
_Avoid_: Snack, material, component

**Low at**:
The count from which a **Reagent** is low: at or below it. One number per Reagent, starting at about a fifth of a full stack (at least 1; Soul Shards 2); 0 means only once there is none left. An emptied box goes back to the shipped number.
_Avoid_: Show at (its older name), Low count (that setting colours the count of a Snack), threshold, minimum

**Ammunition**:
The arrows (bow, crossbow) or bullets (gun) of a character who wears a weapon that shoots: a **Reagent** row for each kind it can use at its level, and for any it carries, the strongest first, each with its own Low at (200 at the start) and Want. A kind no vendor is known to sell says whether the auction house can have it (it does not bind). The one in the ammo slot is marked, and it alone is on the **Reagent Bar** from the start, for hunters only, as other classes often wear a bow for its stats. A stronger kind carried, or any once the slot's is used up, is marked Equip on the **Reagent Strip** whatever its count: a left-click puts it in the slot, in a fight once that is over. A right-click on its icon or row puts that kind in the slot, or the next one carried when it is there already; Shift + right-click dismisses it. Thrown weapons have none.
_Avoid_: Ammo (in texts), projectile

**Reagent Bar**:
Only with the setting Show low Reagents, which is off at first, as is the **Reagent Strip**; Shopping and **Auto-buy** do not depend on it. The row below the **Bars** of a **Setup** on the Setups page (and of **Bag Mode**) with the **Reagents** it shows once they are low: put on with its + square or dropped from the bags, taken off with Remove in the menu a right-click opens (Undo brings it back). It is no Bar: always there, counted neither among the Bars nor as Snacks, in the fixed order of the list. A new Setup copies it with the Bars of the one it copies; every Setup starts with what older builds showed for all. Not there for a character without Reagents.
_Avoid_: fifth Bar, Show (the tick box it replaced)

**Reagent Strip**:
What the **Reagent Bar** looks like on screen: the icons of its **Reagents** that are low, each with its count (orange, red at 0); nothing while all are plenty. Beside the first **Bar**, at the end it grows to and in line with its first line of Snacks, or at a place of its own (the small button on the Reagent Bar: Beside the first Bar off, then Move...). Each Setup has its own place, direction, size and background; without its own it is as the first Bar. Not secure: it comes and goes in combat too, but which Setup's it is changes together with the Bars, after combat. Off with the common Show the Bars, unless it has its own.
_Avoid_: warning

**Auto-buy**:
At a vendor, buying the **Reagents** with Auto-buy ticked up to their Want, once each time the vendor opens; each has its own box, off until the player ticks it (Shopping page, part Reagents), whether a Setup shows it or not. Soul Shards, and the Reagents and **Ammunition** no vendor is known to sell, have no box. (Older builds had one switch for the account; what it bought is ticked.) Exactly the Want, as a vendor sells part of a bundle too; only for money, within the money, the bag space and the vendor's stock. One chat line says what the bags then hold more, the cost, and what was left out and why. What EllesmereUI's own restock ("Restock at Vendors") is set to buy too is left out until the player has chosen which addon buys it, in a window that opens when the box is ticked and at a vendor who sells it.
_Avoid_: Restock, auto-shop, purchase

**Always upgrade**:
A switch for **Auto-buy**, off until the player switches it on (one for the account): when a vendor sells stronger **Ammunition** the character can use at its level, that is bought in place of the strongest kind with Auto-buy ticked and a Want (or that fills the ammo bag). Auto-buy goes over to it with the Want, unless it has its own, and so do its place on the **Reagent Bar** of every Setup that shows the old kind, and Low at; the old kind keeps its numbers. Nothing changes until some of the stronger kind is in the bags, so without the money or room the old one is still bought. It does not equip.
_Avoid_: Auto-upgrade, best ammo

**Fill ammo bag**:
In place of the Wants of **Ammunition**: as much of the strongest kind with Auto-buy ticked that the vendor sells as the worn quiver or ammo pouch still takes. Other ammunition in it counts as taken. Only offered while one is worn; without it the typed numbers hold again.
_Avoid_: Fill quiver, max

**Dismissed**:
A **Reagent** taken off the **Reagent Strip** with a right-click until the next loading screen (or until it is put on the **Reagent Bar** anew). It counts for all Setups. Not saved.
_Avoid_: Hidden, ignored, crossed out (that is **Bag Mode**'s)

**Want**:
How many of a **Snack** the character likes to carry, typed on the Shopping page, empty for none: one number for every **Setup**, or a Setup's own in its place (0 is one too). For all Setups together the highest counts, as the same items serve each. Kept when the Snack leaves its Setups. **Bag Mode** and **Crossed out** are about the **Bar** only: Shopping goes by the Setups also while they rest. While **Twins** count as one, Twins on the **Setups** share one row: it shows the highest of their Wants, and a number typed there goes to each of them.
_Avoid_: Target, goal, quota, low count (that is the setting that colours a count)

**Shopping List**:
What the character is short of: each **Snack** of every **Setup** whose **Want** is above what is in the bags and the bank (items, not charges), with the missing amount. The Shopping page (part Snacks) lists those that are short, the others below on a click, with Want, what is missing and about what it costs (Auctionator's last scan); Send to Auctionator (or `/snack shop`) writes it to Auctionator's shopping list "SnackBar" in place of the last one (never of a list of that name the player made); it does not follow what is bought until written again. Soulbound and quest items are left out. **Ammunition** with a Want that vendors don't sell (Feathered Arrow) is on it too, shown or not, for the character played, but not in the list of a single Setup. When it is a Snack too it has one line there, by the higher Want. Needs Auctionator. It can be for one Setup, for another character of the account, or for all of them at once; the SnackBar button at the auction house window offers the same choice.
_Avoid_: Restock list, order

**Twin**:
Another food whose Well Fed gives the very same stats as a **Snack**'s (Swiftstrike Steak for Flank au Poivre, both +20 Agility), so one can be eaten for the other; from Forever's client data (`Gains.Twins`). Only food: flasks, elixirs and scrolls have none. On the Shopping page a Snack that is to be bought names the Twin that costs less (Auctionator's last scan, by how much), or for a Snack without a price a Twin that is on sale; its tooltip lists the Twins with price and how many are owned. A click puts that Twin in the Snack's place with its **Want**, in every **Setup** or in the one picked; for all characters at once it only tells. With **Twins count as one** (Settings, on at first) a Snack stands for its Twins too: the Bar counts them together and shows one icon for two Twins, a click eats the one with the fewest left in the bags, be it the Snack picked or a Twin (of two alike the Snack picked), and the **Shopping List** counts them together and buys the cheapest. Off, nothing is counted or bought across Twins.
_Avoid_: Alternative, substitute, equivalent

**Send**:
Shopping for another character: how many of a missing **Snack** the character you play can mail to it, that is what it owns (bags and bank) beyond its own **Want**; none to a character of another faction or ruleset, as mail does not go there. Only the rest is bought. For all characters at once it is shared out in the order of their names, each item once. What the other character owns (bags, bank, mail) is as Syndicator last recorded it; without Syndicator only your own Snacks can be shopped for.
_Avoid_: Transfer, spare, here

**Fill mail**:
Puts what is to **Send** from the bags into the game's open Send Mail page, with the receiver. It never sends the mail: that is the player's click. Also on the SnackBar tab of the mail window, one line for each character; there, and on the Shopping page, it can be only for one **Setup** of the receiver: what it misses for that Setup, by its **Want** there.
_Avoid_: Auto mail, send mail

**Missing window**:
A window of its own that lists what is not at hand of what the other characters are to get by mail, one line for each item under its character. **Bank**: how many of what is to **Send** are neither in the bags nor in the mail being written, so in the bank of the character you play. **Buy**: how many the character misses beyond what can be sent. Opened by **Fill mail** when items are not in the bags, by the last line of the SnackBar tab's list at the mail window and by `/snack missing`; it stays open away from the mailbox and reads the bags anew as they change. All **Setups** of a character together; not the character you play, one mail does not reach, or bound items.
_Avoid_: Bank list, to-do list

**Common Snacks**:
Well-known consumables of the original game (flasks, elixirs, potions, food, oils, juju, scrolls), listed in the tab with the Snacks of the account's other characters, so a Snack can be picked without owning one.

**Setup**:
A named set of **Snacks**, per character (with **Bars** of its own; the **Layout** and other settings are common, unless a Bar has its own), at most 8, in an order of priority. The **Bar** shows one Setup: the highest whose **Conditions** all hold, else the **Default Setup**, or the **Pinned** one. A change of Setup in combat waits for its end.
_Avoid_: Profile, loadout, preset, page

**Default Setup**:
The last **Setup** of a character ("Default"): it has no **Conditions**, cannot be deleted and shows when no other Setup does. The Snacks of SnackBar 0.1 before Setups are its Snacks.

**Bag Mode**:
The setting "Everything in my bags" (off by default, for the account like the other settings; chosen under The Bar shows on the Setups page): the **Snacks** on the **Bar** are every consumable in the bags right now but the **Crossed out** ones, with nothing to pick and no limit. Meanwhile the **Setups** rest: whatever their **Conditions** say and whichever is **Pinned**, they don't show; they are kept, can be edited, and choose the Bar again when it is off. What is looted appears, what is used up goes (it never stays with 0; in combat it does until combat ends). Fixed order by kind: flasks, elixirs, food and drink, potions, scrolls, for weapons, bandages, explosives, other; within a kind by item ID, so icons don't jump (`Core/Bags.lua`). The item class Consumable is not enough: enchants, armor kits, scopes, writs, care packages and tools that stay are left out, **Weapon Snacks**, Juju and runes the client files elsewhere are in. More than 12 go on in a second row (or column), as with a **Setup**; After 12 (see **Anchor**) says on which side.
_Avoid_: Automatic (that is the Conditions choosing the Setup), auto mode, Bag Setup

**Crossed out**:
A consumable the player keeps off the **Bar** in **Bag Mode**, by a click on it (or Hide in its menu) under Everything in my bags on the Setups page; another click (or Show) brings it back. The page calls it hidden. A **Reagent** is hidden there the same way, for Bag Mode's **Reagent Bar** alone, per character. Per item for the account, for good: also when it is used up and looted again. It stays on that page, dimmed with a cross, and counts nowhere as on the Bar. It does not concern the Snacks of a **Setup**.
_Avoid_: excluded, blacklist

**Condition**:
One requirement of a **Setup**, as in BetaCarrot: a **Building Block**, its values and whether it is negated (Ignore / Is / Is not). All Conditions of a Setup must hold (AND); one with several values holds when one of them matches (OR). A Condition that needs values but has none never holds, and a Setup without Conditions never shows (but the Default).
_Avoid_: Rule, filter, trigger

**Building Block**:
One of the kinds of **Condition**. Shared with BetaCarrot (see the Core's GLOSSARY): **Talents** (Primary, Secondary; 0.4.0), **Instance Type** (Open World, Dungeon, Raid, Battleground), **Group** (Solo, Party, Raid), **Resting** (an inn or a city), **Mounted** (0.4.0) and **Place**. SnackBar's own: **Equipment Set** (a Blizzard equipment set worn completely). A **Place** here is kept as text (zone or subzone names, any case).

**Pinned**:
A **Setup** the player put on the Bar by hand ("Always <Setup>" under The Bar shows, `/snack use <name>`): it shows whatever the **Conditions** say until Automatic is chosen again (`/snack use auto`). The page says "Always", not pinned.

**Buff**:
The effect a **Snack** gives the player, as the client lists it among the player's Auras, with its time left. Found by the item's own spell (its ID; its name only for a Buff longer than a minute, as every food casts "Food") or by a **Learned Buff**.
_Avoid_: Aura (that is any of the player's buffs), effect, timer

**Weapon Snack**:
A **Snack** that puts a temporary enchant on a weapon (or shield) instead of a **Buff** on the player: sharpening stones, weightstones, oils, poisons, imbue scrolls, fishing lures, shield coatings (`Core/Weapons.lua`, from Forever's client data: the enchant it gives, how long, the weapon types it fits). A weapon holds two at once on Forever, an imbue (poisons, imbue scrolls, Shaman weapon imbues) and a temporary enchant (stones, oils, lures); a Weapon Snack counts only the enchant of its own kind ("enchant" below). Its time is the enchant's on the weapons it fits (the shortest). Wizard and mana oils hold 5 charges each and don't stack: their count is the charges left in the bags, and out of combat a click uses the one with the fewest first. A click puts it on the main hand, on the off hand once the main hand has an enchant; when every weapon it fits has one, it opens the **Replace popup**. It is a **Missing Buff** while a weapon it fits has no enchant; "other" while every one has another enchant.
_Avoid_: Weapon buff, imbue (that is one kind)

**Replace popup**:
What a click on a **Weapon Snack** opens when it would replace an enchant: each weapon it fits with its enchant and time left, a Replace button per weapon (the secure button that applies the Snack) and Cancel. Setting "Ask before replacing" (on); off, the enchant that runs out first is replaced. Not in combat: the click says so in chat. When the game asks "Do you want to replace ...?" while a Replace (or a Bar click with asking off that was meant to replace) puts the Snack on, SnackBar says yes once (not when it names another known Weapon Snack's enchant) and closes that dialog when the weapon shows the new enchant.

**Learned Buff**:
A **Buff** that comes from another spell than the item casts (food casts "Food", the Buff is "Well Fed"): the first new (or refreshed) Aura of the player longer than a minute within 45 seconds of using the Snack, while the Snack is being eaten (its eating Aura runs: one of its own spell, or on Forever a short Aura that began with the use; for 2 s at least) and has no Buff longer than a minute. Only Food & Drink is eaten, and a food learns only an Aura named Well Fed (in the client's language) or after the item: a potion learns nothing (its own short Buff is no eating), nor does a totem dropped while eating, nor food eaten together with a drink (which one gave it?). Learned for any food in the bags, on the Bar or not. Kept per item for the account; "Forget" in the tab drops it, the next use learns it again. Until an item is learned, a **Known Buff** stands in.

**Known Buff**:
A **Learned Buff** shipped with SnackBar (Core/Known.lua), from Buffs learned in game on Forever, so a food is matched before the account has eaten it, and the full time of every potion, elixir, flask and scroll with a Buff longer than a minute (from Forever's client data), so a Snack fresh from the mail is a **Missing Buff** and gets an **Estimate** before the account has seen its Buff. A Learned Buff of the account's own wins ("Forget" goes back to it), and so does a time the account has seen itself.

**Eating countdown**:
While the player eats a food whose **Learned Buff** is known, the seconds still to eat until the Buff comes (10 s after starting), shown as "eat 7" instead of its time. It ends when the 10 s are up or the player stops eating.

**Missing Buff**:
A **Snack** known to give a **Buff** (one longer than a minute was seen, or one was learned, or SnackBar ships its time; plain water's drinking is none) whose Buff is not running. With "Highlight missing Buffs" on (off by default) the Bar marks it red: a double red border on its icon, a red "!" in its timer (Stacked).

**Covered**:
A scroll whose **Buff** a class Buff of the same stat on you replaces (they don't stack): Scroll of Stamina with Power Word: Fortitude, Intellect with Arcane Intellect, Spirit with Divine Spirit (`Core/Overlap.lua`). Single-stat Intellect and Spirit elixirs count the same way; a two-stat elixir is Covered only when both its stats are replaced, else its tooltip says which part no longer counts. The Bar shows it grey with "class". With no such Buff on you but a class that casts it in your group (or you are one), it shows "ask" in blue. Of two elixirs of one stat only the stronger counts (the Strength and Agility scrolls and Juju Power count as elixirs of their stat): a weaker or as strong one is Covered while the other's Buff is on you ("other"), a stronger one's tooltip says it replaces the weaker. Each stat of a two-stat elixir (crit included) is checked on its own. Snacks that don't stack with each other whatever their stat (one attack power drink, one Blasted Lands buff) are Covered while another's Buff is on you: "other". Neither is a **Missing Buff**. Switch: "Show what doesn't stack" (on by default).

**Anchor**:
The side of the **Bar** that stays in place when it grows or shrinks (Hide empty, another **Setup**): Left, Center or Right; Top, Center or Bottom down the screen. One for the account (setting `anchor`: start, center, end). The first line stays put as well: **After 12** says whether further lines go down or up from it, right or left of it down the screen (setting `grow`: after, before; one for the account too).

**Preset**:
A ready list of **Snacks** for a class and spec (`Core/Presets.lua`, from Icy Veins' WoW Forever consumables guides, read 2026-12-25 and trimmed to 12 Snacks, one line of the **Bar**, by one rule), with a cheap Dungeon list for some. Optional: picking one under + New Setup, From a Preset (or `/snack preset`) starts a new **Setup** with it, which has no **Conditions** yet.

**Gains**:
The stats the **Buffs** (and weapon enchants) of a **Setup**'s Snacks give together, as far as the game's data says (`Core/Gains.lua`): of Snacks that fill one slot (a flask, a Well Fed, alcohol, an attack power drink, a Blasted Lands buff) only the first of the Setup counts, of two elixirs or scrolls of one stat the stronger; of oils or stones, and of imbues, one for each weapon held that takes them (both poisons of a rogue; the only stone of a Setup goes on both weapons and counts twice). Class Buffs are not looked at. A Snack's show in its details once it is clicked, the sum on the page What <Setup> is worth.
_Avoid_: Bonus, stat weights, value

**Wipe Cost**:
What it costs to buff up again after a death: one of each **Snack** of the **Setup** whose **Buff** ends when you die, at Auctionator's last price ("Per wipe"; a Snack without a price is left out of the sum). The sum button beside the Setup's name names the cost of full buffs or, after a right-click, this one (setting `worthShows`: full or wipe, for the account); a click opens the page What <Setup> is worth, which lists the Snacks by what a death does to them. Flasks stay through death and a weapon keeps its enchant: they only count for "Full buffs", one of each Snack with a Buff or enchant (an oil: one charge). A Snack without a lasting Buff (a potion, also one whose Buff lasts a few minutes: Stoneshield, the Protection and slaying potions) counts for neither, nor one whose slot another Snack of the Setup fills.
_Avoid_: Death cost, upkeep, cost per pull

**Estimate**:
A **Buff**'s time while the client hides the player's Auras (in combat; on Forever also out of combat in a dungeon): the full time of that Buff seen before, counted from the moment the Snack's count dropped, for a food from the end of its 10 s of eating (counted down first). Shown with "~". Replaced by the real time as soon as the Auras can be read.
_Avoid_: Guess, prediction

**Hide used**:
Setting (off by default): a **Snack** whose **Buff** (or weapon enchant) is running is left off the **Bar** and comes back once it is running out (setting Running out, `warnSeconds`; at never: once it has ended). While eating it still shows (the Buff is not there yet). As the Bar's buttons are secure, a change in combat waits for its end.

**Bar**:
The frame on screen that shows the **Snacks**. Moved with the Hub's Move... > Bar (the layout editor) or `/snack unlock`; a click on a Snack uses it when "Click to use" is on. With "Show cooldowns" (on) each icon carries the game's cooldown swipe, as in the bags: the short wait after any use, the shared potion cooldown, a food's own. On a healing or mana potion, a healthstone or a Demonic or Dark Rune (`Known.Restores`: also Rejuvenation Potions and Draughts; no mana gems, teas or other potions) the game writes the seconds left in numbers too, when its own option "Show Numbers for Cooldowns" is on; SnackBar has no setting for that.
Each **Setup** has one to four Bars of its own: how many, their places, their names (a click on the name on the Setups page; else "Bar 1" and so on) and, in the popup of the small button at the right of a Bar's box, whether it runs across or down the screen, the side that stays put and where the icons after 12 go. **Bag Mode** has one Bar of its own. A single Bar is copied to another Setup with the menu of its name or its row (Copy Bar to): its Snacks, name and own settings go onto the first Bar there without Snacks, else onto a new one, or with four in place of one; a Snack that Setup has on another Bar stays there. Undo takes the copy back from either Setup. A Setup that had none yet starts with a copy of those the character, or the account, had in older builds; a new Setup copies those of the Setup chosen under Bars like. The common settings (Settings) count for every Bar of the account; in the same popup a Bar can have its own of Shape and size, What shows, Warnings and Click to use, marked with a dot, until the x beside the value brings the common one back.
_Avoid_: Window, frame, tracker

**Layout**:
How the **Bar** shows its **Snacks**, horizontal or vertical:
- **One Bar**: one icon per Snack with its count and its Buff's time on the icon.
- **Stacked**: two bars, the **Count Bar** (icons and counts) with the **Timer Bar** on top of it (one timer per Snack, lined up with its icon; down: the Timer Bar sits left of the icons).
_Avoid_: Mode, style, split bar
