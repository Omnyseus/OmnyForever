-- SnackBar: wiring. SnackBarDB, the counts in the bags, the player's Auras
-- and the casts that use a Snack, the Bar, /snack.
local _, ns = ...

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("SnackBar", "2ec4b6")

-- A Loaded Module of Omny Forever with its Module Tab and its section in
-- the Minimap Button tooltip (UI/Tab.lua).
OmnyForever.RegisterModule({
  status = function() return ns.Tab.BarState() end,
  key = "SnackBar", name = "SnackBar", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build, tooltip = ns.Tab.Tooltip,
})

local Game, Snacks, View = ns.Game, ns.Snacks, ns.View

local tracker = ns.Buffs.Tracker()
local items = {} -- itemID -> Game.Item (asked again while its name is missing)
local failed = {} -- itemID -> true: the client said it has no such item
local ASK_AGAIN = 5 -- seconds before a nameless item is asked for again
local counts = {} -- itemID -> count in the bags, as last read
local auraState = "not read yet" -- "readable", "partly secret", "secret", "no API", "not read yet"
local lastLearned -- { itemID, name } for /snack debug

-- Store and settings ----------------------------------------------------------------------

-- Setups ----------------------------------------------------------------------------------

App.active = 1 -- the index of the Setup on the Bar (Evaluate)

function App.Setups()
  if not App.store then return { { name = "Default", default = true, snacks = {}, conditions = {} } } end
  return App.store:Setups(Game.Character())
end

local function choose(character)
  App.DropPlacing()
  local p = App.Placing()
  if p and p.name then return App.MoveTarget() end
  return ns.Conditions.Choose(App.store:Setups(character), Game.World(), App.store:Pinned(character))
end

-- Chooses the Setup the Bar shows from the world as it is now (Core/Conditions.lua).
function App.Evaluate()
  if not App.store then return end
  local character = Game.Character()
  local index = choose(character)
  if index ~= App.active then
    App.active = index
    ns.Bar.Rebuild()
    ns.Strip.Update()
    ns.Tab.Refresh()
  end
end

-- The settings (the same for every Setup).
function App.Settings()
  if App.store then return App.store:Settings() end
  local s = {}
  for k, v in pairs(Snacks.DEFAULTS) do s[k] = v end
  return s
end

local function changed()
  if App.store then
    local character = Game.Character()
    App.active = choose(character)
  end
  ns.Bar.Rebuild()
  ns.Strip.Update()
  ns.Tab.Refresh()
  ns.Missing.Queue() -- a Want may have changed
end
App.Changed = changed

-- A setting (the same for every Setup).
function App.SetSetting(key, value)
  if App.store and App.store:Set(key, value) then changed() end
end

-- /snack lock | unlock: with the Core's layout editor, unlocking opens it with the
-- Bar selected (as Move... and /omny edit do) and locking saves it; without
-- it, the "locked" setting shows or hides the Bar's own mover.
function App.SetLocked(on)
  local core = ns.Bar.Editor()
  if not core then return App.SetSetting("locked", on == true) end
  if on then
    if core.IsEditing() then core.CloseEditor(true) end
  else
    core.OpenEditor(ns.Bar.ANCHOR)
  end
  ns.Tab.Refresh()
end

-- Whether the Bar is locked in place (not while the layout editor is open).
function App.Locked()
  local core = ns.Bar.Editor()
  if core then return core.IsEditing() ~= true end
  return App.Settings().locked
end

function App.StepSetting(key, dir)
  if App.store and App.store:Step(key, dir) then changed() end
end

-- Snacks ----------------------------------------------------------------------------------

-- Bag Mode (setting `bags`): the Bar shows everything in the bags and the
-- Setups rest; which one would show is still followed (App.active).
function App.BagMode()
  local p = App.Placing()
  if p then return p.bags == true end
  return App.store ~= nil and App.store:BagMode()
end

local bagItems = {} -- what was in the bags at the last scan (Game.BagItems)
local sorted -- what App.BagSnacks returns, or nil: to be sorted out anew

-- The consumables in the bags (Core/Bags.lua): { all = every one, shown =
-- those not crossed out (the Bar's in Bag Mode), kinds = { [itemID] = its
-- kind (Bags.KINDS) } }. An item the client has not loaded yet may not say
-- its use: asked again until it has.
function App.BagSnacks()
  if sorted then return sorted end
  local loading = false
  for _, entry in ipairs(bagItems) do
    if entry.consumable then
      local item = App.Item(entry.itemID)
      entry.usable = item.spellID ~= nil or item.spellName ~= nil
      if not item.name and not failed[entry.itemID] then loading = true end
    end
  end
  local all, kinds = ns.Bags.List(bagItems)
  local shown = {}
  for _, id in ipairs(all) do
    if not App.IsCrossedOut(id) then shown[#shown + 1] = id end
  end
  local result = { all = all, shown = shown, kinds = kinds }
  if not loading then sorted = result end
  return result
end

function App.IsCrossedOut(itemID) return App.store ~= nil and App.store:IsCrossedOut(itemID) end

-- Keeps the item off the Bar in Bag Mode from now on, or brings it back.
function App.ToggleCrossedOut(itemID)
  if not App.store then return end
  App.store:ToggleCrossedOut(itemID)
  sorted = nil
  changed()
end

-- The Snacks of Setup i in their order; without i the Snacks of the Bar: in
-- Bag Mode what is in the bags, else those of the Setup that shows.
function App.List(i)
  if not App.store then return {} end
  if not i and App.BagMode() then return App.BagSnacks().shown end
  local list = App.store:List(Game.Character(), i or App.active)
  if i or not App.Settings().twins then return list end
  -- Twins count as one: of two Twins on the Setup the Bar shows the first.
  local shown, seen = {}, {}
  for _, id in ipairs(list) do
    local key = ns.Gains.Key(id)
    if not seen[key] then seen[key] = true; shown[#shown + 1] = id end
  end
  return shown
end

-- Twins count as one (setting `twins`): the foods a Snack stands for, itself
-- among them (Gains.Group), or nil when it stands for itself alone.
local function groupOf(id, settings)
  if not (settings or App.Settings()).twins then return nil end
  return ns.Gains.Group(id)
end
App.Group = groupOf

-- Bars: a Setup has 1 to Snacks.MAX_BARS of its own; each of its Snacks sits on
-- one. Below, `i` is the Setup: nil is what shows on screen, 0 Bag Mode.

function App.OnScreen() return App.BagMode() and 0 or App.active end

function App.Bars(i) return App.store and App.store:Bars(Game.Character(), i or App.OnScreen()) or 1 end

local function ownName(n, i) return App.store and App.store:BarName(Game.Character(), n, i or App.OnScreen()) end

-- What Bar n is called: the name the player gave it, else "Bar n".
function App.BarName(n, i) return ownName(n, i) or ("Bar " .. n) end

-- The same as a title: "Bar" for the only one without a name.
function App.BarTitle(n, i) return ownName(n, i) or (App.Bars(i) == 1 and "Bar" or ("Bar " .. n)) end

-- The title with the Setup it belongs to, when there is a choice.
function App.BarTitleOf(n, i)
  i = i or App.OnScreen()
  local setups = App.Setups()
  if i == 0 then return App.BarTitle(n, i) .. " (my bags)" end
  return App.BarTitle(n, i) .. (#setups > 1 and setups[i] and (" (" .. setups[i].name .. ")") or "")
end

-- The settings as they are for Bar n.
function App.BarSettings(n, i)
  if not App.store then return App.Settings() end
  return (App.store:BarSettings(Game.Character(), n, i or App.OnScreen()))
end

-- Which of them are its own: { [key] = true }.
function App.BarOwn(n, i)
  return App.store and select(2, App.store:BarSettings(Game.Character(), n, i or App.OnScreen())) or {}
end

-- The Setup whose Bars are on screen: in combat still the one before, when another
-- is due (App.OnScreen). The Reagent Strip changes together with them.
function App.StripSetup()
  local due, shown = App.OnScreen(), ns.Bar.ShownKey()
  if not App.store or not shown or App.store:BarsKey(Game.Character(), due) == shown then return due end
  for i = 0, #App.Setups() do if App.store:BarsKey(Game.Character(), i) == shown then return i end end
  return due
end

-- The settings as they are for the Reagent Bar of Setup i, and which are its own.
function App.ReagentSettings(i)
  if not App.store then return App.Settings(), {} end
  return App.store:ReagentSettings(Game.Character(), i or App.StripSetup())
end

-- The place of the Strip on its own (nil: the default one), and saving it.
function App.StripPlace(i) return App.store and App.store:StripPosition(Game.Character(), i or App.StripSetup()) end
function App.SaveStripPlace(p, i) if App.store then App.store:SetStripPosition(Game.Character(), p, i or App.StripSetup()) end end

-- The Bars that have their own `key`, of every Setup and Bag Mode: a list of titles
-- with their Setup, and the name of the first.
function App.BarsWithOwn(key)
  local list, first = {}, nil
  for i = 0, #App.Setups() do
    for n = 1, App.Bars(i) do
      if App.BarOwn(n, i)[key] then
        list[#list + 1] = App.BarTitleOf(n, i)
        first = first or (i == 0 and list[1] or App.BarName(n, i))
      end
    end
    if select(2, App.ReagentSettings(i))[key] then
      list[#list + 1] = "Reagents (" .. (i == 0 and "my bags" or App.Setups()[i].name) .. ")"
      first = first or list[#list]
    end
  end
  return list, first
end

-- Bar n's saved place, how it was laid out there, and saving it (p nil: the default place).
function App.BarPlace(n, i) return App.store and App.store:Position(Game.Character(), n, i or App.OnScreen()) end
function App.PlacedLook(n) return App.store and App.store:PlacedLook(Game.Character(), n, App.OnScreen()) or {} end
function App.SaveBarPlace(n, p, i)
  if not App.store then return end
  App.store:SetPosition(Game.Character(), p and p.point, p and p.relPoint, p and p.x, p and p.y, n, i or App.OnScreen())
end

-- Another value as soon as the Bars on screen are those of another Setup.
function App.BarsKey() return App.store and App.store:BarsKey(Game.Character(), App.OnScreen()) end

-- Gives Bar n its own setting (Snacks.BAR_KEYS); nil: the common one again. n =
-- Snacks.REAGENT_BAR is the Reagent Bar, which has "reagentsDocked" too.
function App.SetBarSetting(n, key, value, i)
  i = i or App.OnScreen()
  if App.store and n == Snacks.REAGENT_BAR then
    local done
    if key == "reagentsDocked" then done = App.store:SetReagentsDocked(Game.Character(), value, i)
    else done = App.store:SetBarSetting(Game.Character(), n, key, value, i) end
    if done then App.Changed() end
    return
  end
  if not App.store or n < 1 or n > App.Bars(i) then return end
  if App.store:SetBarSetting(Game.Character(), n, key, value, i) then App.Changed() end
end

-- One step up or down for a number, from what counts for the Bar now.
function App.StepBarSetting(n, key, dir, i)
  local settings = n == Snacks.REAGENT_BAR and App.ReagentSettings(i or App.OnScreen()) or App.BarSettings(n, i)
  App.SetBarSetting(n, key, settings[key] + dir * Snacks.RANGES[key][3], i)
end

function App.NameBar(n, text, i)
  if not App.store then return false end
  if not App.store:NameBar(Game.Character(), n, text, i or App.OnScreen()) then
    App.Print("That name is too long (" .. Snacks.BAR_NAME_MAX .. " letters at most).")
    return false
  end
  App.Changed()
  return true
end

-- The Bar the Snack sits on: in Setup i, or without i on screen now (in Bag
-- Mode everything is on the first Bar).
function App.BarOf(itemID, i)
  if not App.store or (not i and App.BagMode()) then return 1 end
  return App.store:BarOf(Game.Character(), itemID, i or App.active)
end

-- App.BarOf as a function, for many Snacks at once.
function App.BarMap(i)
  if not App.store or (not i and App.BagMode()) then return function() return 1 end end
  return App.store:BarMap(Game.Character(), i or App.active)
end

-- Whether Bar n of Setup i has all the Snacks it can take.
function App.BarFull(n, i)
  return App.store ~= nil and (App.store:BarCounts(Game.Character(), i or App.active)[n] or 0) >= Snacks.MAX
end

-- Puts the Snack of Setup i (nil: the one on the Bar) on Bar n; says so when that is full.
function App.SetBarOf(itemID, n, i)
  if not App.store then return false end
  i = i or App.active
  local ok, why = App.store:SetBarOf(Game.Character(), itemID, n, i)
  if ok then App.Changed()
  elseif why == "full" then App.Print(App.BarName(n, i) .. " is full: a Bar takes " .. Snacks.MAX .. " Snacks.") end
  return ok
end

-- One more Bar for Setup i (empty until a Snack is put on it); says so in chat.
function App.AddBar(i)
  if not App.store then return end
  i = i or App.OnScreen()
  if i == 0 then return App.Print("Everything in my bags has one Bar.") end
  local n = App.store:AddBar(Game.Character(), i)
  if not n then
    App.Print("There are " .. Snacks.MAX_BARS .. " Bars already.")
    return
  end
  App.Changed()
  App.Print("Bar " .. n .. " is added to the Setup '" .. App.Setups()[i].name .. "'. On the Setups page click its + square or drag"
    .. " Snacks onto it, then place it with Move..." .. (Game.InCombat() and " It shows when combat ends." or ""))
  return n
end

-- Where the Snacks of Bar n go when it is removed (Store:RemovedTo).
function App.RemovedTo(n, i) return App.store:RemovedTo(Game.Character(), n, i) end

-- Removes Setup i's Bar n (nil: the last); its Snacks are on Bar 1. The Bars
-- after it stay where they are on screen and move up one number.
function App.RemoveBar(n, i)
  if not App.store then return end
  local shown = App.OnScreen()
  i = i or shown
  local count = App.Bars(i)
  n = n or count
  for k = n + 1, count do
    if not App.BarPlace(k, i) then App.SaveBarPlace(k, i == shown and ns.Bar.Place(k) or ns.Layout.DefaultPlace(k), i) end
  end
  local name = App.BarName(n, i)
  local _, several = App.store:RemovedTo(Game.Character(), n, i)
  local removed, back = App.store:RemoveBar(Game.Character(), n, i)
  if not removed then
    App.Print(back == "full" and (name .. " stays: the other Bars have no room for its Snacks. Remove some first.") or "The first Bar stays.")
    return
  end
  if i == shown and n < count then ns.Bar.Renumbered(n) end
  App.Changed()
  App.Print(name .. " is removed." .. (n < count and (" The Bars after it moved up one number"
    .. (n == 1 and ", and its Snacks are with those of the next one." or ".")) or "") .. (back > 0 and (" Its Snacks are on "
    .. (several and "the other Bars" or App.BarName(1, i)) .. " again (" .. back .. ").") or ""))
  return n
end

-- Where the copy `n` of Bar `from` of Setup i stands in Setup `to`: where the Bar
-- does, or beside the Bars there that it would cover.
local function placeCopy(from, i, n, to)
  local Layout, w, h = ns.Layout, UIParent:GetWidth(), UIParent:GetHeight()
  local function placed(bar, at)
    local settings = App.BarSettings(bar, at)
    local p = App.BarPlace(bar, at) or Layout.Pin(Layout.DefaultPlace(bar), settings)
    local layout = Layout.Compute(settings, math.max(1, App.store:BarCounts(Game.Character(), at)[bar]))
    return p, Layout.Box(p, layout.width, layout.height, settings.scale / 100, w, h), settings
  end
  local p, box, settings = placed(from, i)
  local others = {}
  for k = 1, App.Bars(to) do if k ~= n then others[#others + 1] = select(2, placed(k, to)) end end
  local dx, dy = Layout.Clear(box, others, w, h, settings.orientation == "vertical")
  local scale = settings.scale / 100
  App.SaveBarPlace(n, { point = p.point, relPoint = p.relPoint, x = p.x + dx / scale, y = p.y + dy / scale }, to)
end

-- Copies Bar n of Setup i to Setup `to`, in place of its Bar `into` if given (Store:CopyBar).
function App.CopyBar(n, i, to, into)
  if not App.store then return end
  local name, setup = App.BarName(n, i), App.Setups()[to] and App.Setups()[to].name
  local done, stay, new = App.store:CopyBar(Game.Character(), n, i, to, into)
  if not done then
    if stay == "there" then App.Print("All Snacks of " .. name .. " are in the Setup '" .. setup .. "' already, on its other Bars.")
    elseif stay == "full" then App.Print("'" .. setup .. "' has " .. Snacks.MAX_BARS .. " Bars already. Choose one to replace.") end
    return
  end
  if new then placeCopy(n, i, done, to) end
  App.Changed()
  App.Print(name .. " is copied to the Setup '" .. setup .. "'" .. (into and ", in place of Bar " .. into or "") .. "."
    .. (stay > 0 and (" " .. stay .. " of its Snacks " .. (stay == 1 and "was" or "were") .. " there already and stay" .. (stay == 1 and "s" or "") .. " on another Bar.") or "")
    .. (Game.InCombat() and to == App.OnScreen() and " It shows when combat ends." or ""))
  return done
end

-- Whether a copy needs a Bar of Setup `to` to replace.
function App.CopyReplaces(to) return App.store:CopyTarget(Game.Character(), to) == nil end

-- Gives Setup `to` the Reagents of Setup i.
function App.CopyReagents(i, to)
  if not App.store then return end
  local on = {}
  for _, r in ipairs(App.ReagentRows(i)) do on[r.id] = r.on end
  if not App.store:CopyReagents(Game.Character(), i, to, on) then return end
  App.Changed()
  App.Print("The Setup '" .. App.Setups()[to].name .. "' shows the same Reagents now.")
end

-- What Undo would do in Setup i, as a sentence, or nil.
function App.UndoLine(i)
  local entry, _, to = nil, nil, nil
  if App.store then entry, _, to = App.store:Removed(Game.Character(), i or App.active) end
  if not entry then return nil end
  if not entry.from then return "Brings " .. App.UndoText(i) .. " back to its old place." end
  return "Takes the copy of " .. entry.title .. " out of the Setup '" .. App.Setups()[to].name .. "' again."
end

-- What Undo would bring back in Setup i, in words ("Major Mana Potion"), or nil.
function App.UndoText(i)
  local entry = App.store and App.store:Removed(Game.Character(), i or App.active)
  if not entry then return nil end
  local id = entry.id or entry.reagent
  return id and (App.Item(id).name or ("item " .. id)) or entry.title
end

-- Brings back the Snack, Bar or Reagent removed last from Setup i.
function App.Undo(i)
  if not App.store then return end
  i = i or App.active
  local entry, _, at = App.store:Removed(Game.Character(), i)
  i = at or i -- a copy may be in another Setup
  local shown = i == App.OnScreen()
  for k = entry and (entry.removedBar or entry.new and entry.copiedBar) or 5, App.Bars(i) do -- those after it stay where they are
    if not App.BarPlace(k, i) then App.SaveBarPlace(k, shown and ns.Bar.Place(k) or ns.Layout.DefaultPlace(k), i) end
  end
  local done, n = App.store:Undo(Game.Character(), i)
  if not done then
    App.Print(n == "nothing" and "There is nothing to undo." or entry.from and "There is no room for the Snacks that were there. Remove some first." or entry.id and ("Its Bar is full (" .. Snacks.MAX .. " Snacks). Remove one or move it to another Bar first.")
      or ("There are " .. Snacks.MAX_BARS .. " Bars already. Remove one first."))
    return
  end
  if n and shown then ns.Bar.Renumbered(n) end
  App.Changed()
  if done.from then App.Print("The Setup '" .. App.Setups()[i].name .. "' is as it was before the copy of " .. done.title .. ".") end
end

-- Placing: while the layout editor is open the Bars on screen are those that are
-- moved: of the Setup open in the tab when Move... was clicked there, else those
-- that showed. They stay until it closes, whatever the Conditions say. In combat
-- the right Setup is back; what was moved so far still goes to its own.
local placing -- { name } of a Setup or { bags = true }
local fighting = false

-- The Setup whose Bars Move... moves.
function App.MoveTarget()
  if placing then
    if placing.bags then return 0 end
    for i, s in ipairs(App.Setups()) do if s.name == placing.name then return i end end
  end
  return ns.Tab.BarsOpen() or App.OnScreen()
end

local starting = false -- the editor is about to open

function App.StartPlacing()
  local core = ns.Bar.Editor()
  if placing or not core or core.IsEditing() or Game.InCombat() then return end
  local i = App.MoveTarget()
  local other = i ~= App.OnScreen()
  local s = App.Setups()[i]
  placing = i == 0 and { bags = true } or s and { name = s.name } or nil
  starting = true
  if other then App.Changed() end
  starting = false
end

-- Ends it when the editor is not open (any more). Whether it was on until now.
function App.DropPlacing()
  if not placing or starting then return false end
  local core = ns.Bar.Editor()
  if core and core.IsEditing() then return false end
  placing = nil
  return true
end

-- Called all the time (Bar.Create's tick): the editor does not tell when it closes.
function App.CheckPlacing()
  if App.DropPlacing() then App.Changed() end
end

function App.Fighting(on)
  fighting = on
  if placing then App.Changed() end
end

function App.Placing() return not fighting and placing or nil end

-- Every Snack of every Setup of the character and of the Bar, each once
-- (their counts and Buffs are followed whichever Setup shows).
function App.AllSnacks()
  local list, seen = {}, {}
  local function add(ids)
    for _, id in ipairs(ids) do
      if not seen[id] then seen[id] = true; list[#list + 1] = id end
    end
  end
  for _, s in ipairs(App.Setups()) do add(s.snacks) end
  add(App.List())
  return list
end

-- The consumables SnackBar watches to learn their Buffs and to see them used:
-- every Snack of the Setups plus each consumable seen in the bags this session
-- (kept once seen, so the last one eaten still learns, and counts 0 while the
-- Bar in Bag Mode waits for the end of combat). Learning needs no Bar.
local bagSeen, bagOrder = {}, {}
local function scanBags()
  bagItems, sorted = Game.BagItems(), nil
  for _, entry in ipairs(bagItems) do
    local id = entry.itemID
    if not bagSeen[id] and (entry.consumable or ns.Bags.Kind(entry)) then
      bagSeen[id] = true
      bagOrder[#bagOrder + 1] = id
    end
  end
end

function App.Watched()
  local list, seen = {}, {}
  for _, id in ipairs(App.AllSnacks()) do seen[id] = true; list[#list + 1] = id end
  -- The Twins of the Snacks too: eaten in a Snack's place, their count and Buff are its.
  if App.Settings().twins then
    for i = 1, #list do
      for _, id in ipairs(ns.Gains.Group(list[i]) or {}) do
        if not seen[id] then seen[id] = true; list[#list + 1] = id end
      end
    end
  end
  for _, id in ipairs(bagOrder) do
    if not seen[id] then seen[id] = true; list[#list + 1] = id end
  end
  return list
end

-- The item (Game.Item). One whose name the client has not loaded yet is
-- asked for again at most every ASK_AGAIN seconds (for a client without the
-- events that say it loaded), and never once the client said it has none.
function App.Item(itemID)
  local item = items[itemID]
  if item and (item.name or failed[itemID]) then return item end
  local now = Game.Now()
  if not item or now - (item.askedAt or 0) >= ASK_AGAIN then
    item = Game.Item(itemID)
    item.askedAt = now
    items[itemID] = item
  end
  return item
end

local function readCount(itemID)
  local info = ns.Weapons.Info(itemID)
  local before, now = counts[itemID], Game.Count(itemID, info ~= nil and info.charges ~= nil)
  counts[itemID] = now
  return before, now
end

local function count(itemID)
  if counts[itemID] == nil then readCount(itemID) end
  return counts[itemID]
end

-- Whether the Snack is known to give a Buff: a Buff longer than eating was
-- seen (its full time is kept), learned, or shipped with SnackBar (a Known
-- Buff or its time, Core/Known.lua). A healing potion never is, nor plain
-- water (its drinking is no Buff to miss).
function App.KnownBuff(itemID)
  local learned = App.store and App.store:Learned(itemID)
  return learned ~= nil and ((learned.duration ~= nil and learned.duration > ns.Buffs.SHORT) or next(learned.spells) ~= nil)
end

-- What Setup i is worth (Gains.Work): the stats its Buffs give together and
-- what a wipe costs, by Auctionator's last scan (no price without it).
function App.Worth(i)
  local rows = {}
  for n, id in ipairs(App.List(i)) do
    local weapon = ns.Weapons.State(id, App.WeaponSlots())
    rows[n] = { itemID = id, price = ns.Auction.Price(id), buff = App.KnownBuff(id), slots = weapon and weapon.eligible or nil }
  end
  return ns.Gains.Work(rows)
end

-- Stacking (Core/Overlap.lua): the last readable Auras (in combat they may
-- be hidden: the last ones stand), the classes of you and your group, the
-- client's names of the class Buffs.
local lastAuras, groupClasses, spellNames
local itemSpells, itemSpellsAt -- the grouped items' own spells, and when they were collected

local function overlapNames()
  if not spellNames then
    spellNames = {}
    for _, kind in ipairs(ns.Overlap.KINDS) do
      for _, id in ipairs(kind.buffs) do spellNames[id] = Game.SpellName(id) end
    end
  end
  return spellNames
end

-- What replaces Snack itemID's Buff now (Overlap.Check), or nil.
function App.Overlap(itemID)
  if not ns.Overlap.KindOf(itemID) then
    -- Another food's Well Fed (a Buff of the same name as the Learned one).
    return ns.Overlap.SameName(App.store and App.store:Learned(itemID), lastAuras)
  end
  groupClasses = groupClasses or Game.GroupClasses()
  -- Collected once per frame (GetTime stands still in one), not once per Snack.
  local now = Game.Now()
  if itemSpellsAt ~= now then
    itemSpells, itemSpellsAt = {}, now
    for _, id in ipairs(ns.Overlap.GroupItems()) do itemSpells[id] = App.Item(id).spellID end
  end
  return ns.Overlap.Check(itemID, lastAuras, overlapNames(), groupClasses, itemSpells)
end

-- Weapons (Core/Weapons.lua) ------------------------------------------------------------------

-- The main and off hand as last read (read again at most every READ_WEAPONS
-- seconds, at once after a change). An enchant whose time the client hides
-- counts down from the last time read ("~").
local READ_WEAPONS = 0.25
local weaponSlots, weaponsReadAt
local lastEnchant = {} -- slot -> { id, expires } as last read with a time
local replaceLog = {} -- what happened around replacing, for /snack debug
App.replaceConfirmed = nil -- { at, itemID, slot }: the player said Replace on the popup

function App.WeaponsChanged() weaponsReadAt = nil end

function App.WeaponSlots()
  local now = Game.Now()
  if weaponSlots and weaponsReadAt and now - weaponsReadAt < READ_WEAPONS and now >= weaponsReadAt then return weaponSlots end
  weaponSlots, weaponsReadAt = Game.WeaponSlots(), now
  -- One memory per weapon and layer (an imbue and a temporary enchant).
  local function estimate(key, e)
    if e and e.remaining then
      lastEnchant[key] = { id = e.id, expires = now + e.remaining }
    elseif e then
      local last = lastEnchant[key]
      if last and (e.id == nil or e.id == last.id) and last.expires > now then
        e.id, e.remaining, e.estimated = last.id, last.expires - now, true
      end
    else
      lastEnchant[key] = nil
    end
  end
  for _, s in ipairs(weaponSlots) do
    if s.layers then
      estimate(s.slot .. ":imbue", s.layers.imbue)
      estimate(s.slot .. ":temporary", s.layers.temporary)
    else
      estimate(s.slot, s.enchant)
    end
  end
  return weaponSlots
end

-- Weapons.State of a weapon Snack, or nil for any other Snack.
function App.Weapon(itemID)
  if not ns.Weapons.Info(itemID) then return nil end
  return ns.Weapons.State(itemID, App.WeaponSlots())
end

-- What a click on a weapon Snack does now (Weapons.Plan), or nil.
function App.WeaponPlan(itemID)
  local state = App.Weapon(itemID)
  if not state then return nil end
  return ns.Weapons.Plan(state, App.Settings().askReplace)
end

local function weaponTimer(state)
  local t = state and state.timer
  if not t then return nil end
  local estimated = false
  for slot in pairs(state.own) do
    local e = state.enchants[slot]
    if e and e.estimated then estimated = true end
  end
  return { remaining = t.remaining, duration = t.duration, estimated = estimated }
end

-- The lines the Bar's tooltip adds for a weapon Snack: each weapon it fits
-- with its enchant, and what a click does.
function App.WeaponLines(itemID)
  local state = App.Weapon(itemID)
  if not state then return nil end
  local lines = {}
  if #state.eligible == 0 then
    lines[1] = "No weapon you wear takes it."
    return lines
  end
  for _, slot in ipairs(state.eligible) do
    local e = state.enchants[slot]
    local text = ns.Weapons.SLOT_NAMES[slot] .. ": "
    if not e then text = text .. "no enchant"
    else
      text = text .. ns.Weapons.EnchantName(e.id, Game.WeaponEnchantText(slot, ns.Weapons.IsOurName))
        .. (e.remaining and (", " .. (e.estimated and "about " or "") .. ns.Format.LongTime(e.remaining) .. " left") or "")
    end
    lines[#lines + 1] = text
  end
  local plan = ns.Weapons.Plan(state, App.Settings().askReplace)
  if plan.kind == "apply" then
    local e = state.enchants[plan.slot]
    lines[#lines + 1] = "Click: on the " .. ns.Weapons.SLOT_NAMES[plan.slot]:lower() .. (e and " (replaces its enchant)" or "")
  elseif plan.kind == "ask" then
    lines[#lines + 1] = "Click: asks which enchant to replace"
  end
  return lines
end

-- A click on a weapon Snack whose button applies nothing itself (Bar.lua):
-- the Replace popup, or why not.
function App.WeaponClick(itemID, plan)
  local name = App.Item(itemID).name or ("item " .. itemID)
  if not plan or plan.kind == "none" then
    App.Print("No weapon you wear takes " .. name .. ".")
    return
  end
  if plan.kind ~= "ask" then return end
  if Game.InCombat() then
    local parts = {}
    for _, line in ipairs(App.WeaponLines(itemID) or {}) do
      if not line:match("^Click") then parts[#parts + 1] = line end
    end
    App.Print("In combat SnackBar can't ask before replacing: " .. table.concat(parts, "; ")
      .. ". Use " .. name .. " after combat, or from your bags.")
    return
  end
  ns.Replace.Open(itemID)
end

-- The player chose to replace an enchant: Replace on the popup, or a Bar
-- click that goes on a weapon with an enchant while "Ask before replacing" is
-- off. Armed in PreClick, before the item is used, as the game asks its own
-- "Do you want to replace ...?" during the use. That question is said yes to
-- only within REPLACE_WINDOW seconds, and only once: the first question uses
-- it up (or it is dropped when the window ends). The enchant names in the
-- question are the client's own language, so they need not match; only one
-- known as another weapon Snack's enchant (English clients) is not ours.
local REPLACE_WINDOW = 2
function App.ReplaceConfirmed(itemID, slot)
  App.replaceConfirmed = { at = Game.Now(), itemID = itemID, slot = slot }
  replaceLog[#replaceLog + 1] = string.format("%.1f Replace chosen: item %s on slot %s", Game.Now(), tostring(itemID), tostring(slot))
end

local function onReplaceEnchant(existing, replacement)
  local c = App.replaceConfirmed
  App.replaceConfirmed = nil -- one question uses it up, whichever it is
  local now = Game.Now()
  local info = c and ns.Weapons.Info(c.itemID)
  local another = info ~= nil and replacement ~= info.name and ns.Weapons.IsOurName(replacement)
  local ours = c ~= nil and now >= c.at and now - c.at <= REPLACE_WINDOW and not another
  replaceLog[#replaceLog + 1] = string.format("%.1f game asked: replace '%s' with '%s' -> %s", Game.Now(),
    tostring(existing), tostring(replacement), ours and "said yes (popup)" or "left to you")
  if not ours then return end
  Game.ReplaceEnchant()
  -- Its dialog is closed only once the weapon shows the new enchant (fresh
  -- time): if the yes didn't take, the dialog stays for the player.
  Game.After(0.5, function()
    App.WeaponsChanged()
    local info = ns.Weapons.Info(c.itemID)
    local state = App.Weapon(c.itemID)
    local e = state and state.enchants[c.slot]
    local fresh = info and e and e.id == info.enchant and e.remaining and e.remaining >= info.duration - 10
    replaceLog[#replaceLog + 1] = string.format("%.1f after the yes: %s", Game.Now(),
      fresh and "the new enchant is on, dialog closed" or "no new enchant yet, dialog left open")
    if fresh then Game.HideReplaceDialog() end
  end)
end

-- What the Bar shows for each Snack (Core/View.lua) ----------------------------------------

-- Whether the character can eat the food at its level (the client names the
-- level an item needs; true when either is unknown).
local function canEat(id)
  local need, level = App.Item(id).minLevel, Game.Level()
  return not (need and level and need > level)
end

-- A food Snack that stands for its Twins (Twins count as one; not in Bag
-- Mode, where every item in the bags has its own icon): the count is all of
-- them in the bags, the Buff of any is its Buff, and a click eats the one
-- View.Use names (cell.use, with cell.useIcon; cell.twins = those in the bags).
local function groupCell(id, group, settings, now)
  local members, inBags, total, timer, eat, known = {}, {}, 0, nil, nil, false
  for _, m in ipairs(group) do
    local n, usable = count(m), canEat(m)
    if not usable then n = 0 end -- not counted: it can't be eaten yet
    total = total + n
    members[#members + 1] = { itemID = m, count = n, usable = usable }
    if n > 0 then inBags[#inBags + 1] = { itemID = m, count = n, name = App.Item(m).name } end
    timer = View.Longer(timer, tracker:Timer(m, now))
    eat = eat or tracker:EatLeft(m, now)
    known = known or App.KnownBuff(m)
  end
  local cell = View.Cell(App.Item(id), total, timer, settings, eat, known, App.Overlap(id))
  cell.use, cell.twins = View.Use(id, members), inBags
  cell.useIcon = cell.use ~= id and App.Item(cell.use).icon or nil
  return cell, timer
end

local function cellOf(id, settings, now)
  local weapon = App.Weapon(id)
  if weapon then
    local timer = weaponTimer(weapon)
    return View.Cell(App.Item(id), count(id), timer, settings, nil, true, nil, weapon), timer
  end
  local group = not App.BagMode() and groupOf(id, settings)
  if group then return groupCell(id, group, settings, now) end
  local timer = tracker:Timer(id, now)
  return View.Cell(App.Item(id), count(id), timer, settings, tracker:EatLeft(id, now), App.KnownBuff(id), App.Overlap(id)), timer
end

-- By the settings of the Bar each sits on.
function App.Cells()
  local by, now, cells, barOf = {}, Game.Now(), {}, App.BarMap()
  for _, id in ipairs(App.List()) do
    local n = barOf(id)
    by[n] = by[n] or App.BarSettings(n)
    cells[#cells + 1] = (cellOf(id, by[n], now))
  end
  return cells
end

-- One Snack's cell, on Bar n of Setup i (without them: where it is on screen).
-- settings: that Bar's, when they are at hand.
function App.Cell(itemID, n, i, settings)
  return (cellOf(itemID, settings or App.BarSettings(n or App.BarOf(itemID), i), Game.Now()))
end

-- "12 in bags, 1 h 59 min left".
function App.Line(itemID, n, i)
  local cell, timer = cellOf(itemID, App.BarSettings(n or App.BarOf(itemID), i), Game.Now())
  return View.Line(cell, timer)
end

-- The Learned Buff's name(s) of a Snack, or nil.
function App.LearnedText(itemID)
  local learned = App.store and App.store:Learned(itemID)
  if not learned then return nil end
  local names = {}
  for spellID, name in pairs(learned.spells) do names[#names + 1] = type(name) == "string" and name or ("spell " .. spellID) end
  table.sort(names)
  return #names > 0 and table.concat(names, ", ") or nil
end

-- The Auras ---------------------------------------------------------------------------------

local function trackedSnacks()
  local list = {}
  for _, id in ipairs(App.Watched()) do
    local item = App.Item(id)
    list[#list + 1] = { itemID = id, name = item.name, spellID = item.spellID, spellName = item.spellName, food = item.food }
  end
  return list
end

-- Reads the player's Auras when the client lets it: the timers, new
-- Learned Buffs (said in chat), the full time of each running Buff.
local function readAuras()
  if not App.store then return end
  local auras, why, hidden = Game.Auras()
  if not auras then
    auraState = why
    return
  end
  local partial = hidden > 0
  auraState = partial and "partly secret" or "readable"
  if not partial then lastAuras = auras end
  local store = App.store
  local learned, durations = tracker:Read(trackedSnacks(), auras, Game.Now(), function(id) return store:Learned(id) end,
    partial)
  local onBar = {}
  for _, id in ipairs(App.AllSnacks()) do onBar[id] = true end
  for _, l in ipairs(learned) do
    store:Learn(l.itemID, l.spellId, l.name)
    lastLearned = { itemID = l.itemID, name = l.name }
    -- Said in chat only for a Snack on a Setup; the rest learn quietly (/snack debug).
    if onBar[l.itemID] then App.Print((App.Item(l.itemID).name or ("item " .. l.itemID)) .. " gives " .. (l.name or ("spell " .. l.spellId))
      .. ": its Buff is shown from now on.") end
  end
  for _, d in ipairs(durations) do store:SetDuration(d.itemID, d.duration) end
  ns.Bar.Update()
end

-- Keeps what this character has of every item Shopping can list on any character, for the
-- others' column "Bank & alts" (Adapter/Alts.lua). Once a second at most: bags change often.
local recording
local function record()
  if recording or not App.store then return end
  recording = true
  local function run()
    recording = nil
    local ids, seen = {}, {}
    local function add(id)
      if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
    for _, id in ipairs(App.store:EverySnack()) do
      for _, twin in ipairs(ns.Gains.Group(id) or { id }) do add(twin) end
    end
    for _, list in pairs(ns.Reagents.LIST) do for _, e in ipairs(list) do add(e.id) end end
    for id in pairs(ns.Reagents.ARROWS) do add(id) end
    for id in pairs(ns.Reagents.BULLETS) do add(id) end
    for _, id in ipairs(bagOrder) do add(id) end
    ns.Alts.Record(App.store.db, ids)
  end
  if C_Timer and C_Timer.After then C_Timer.After(1, run) else run() end
end

-- Who else of the account has some of the items (Alts.Of).
function App.OnAlts(ids, but)
  if not App.store then return 0, {} end
  return ns.Alts.Of(App.store.db, ids, but)
end

-- The counts in the bags: a Snack whose count dropped by one was used; while
-- the Auras are hidden its Buff gets an Estimate.
local function readCounts()
  local now = Game.Now()
  scanBags()
  for _, id in ipairs(App.Watched()) do
    local before, after = readCount(id)
    if before and after == before - 1 then
      tracker:Used(id, now, "count " .. before .. ">" .. after)
      readAuras() -- are the Auras readable right now?
      if auraState ~= "readable" then
        local learned = App.store and App.store:Learned(id)
        -- Not when its Buff was just read anew among the readable Auras.
        local t = tracker:Timer(id, now)
        local fresh = t and not t.estimated and (t.permanent or t.remaining >= (learned and learned.duration or 0) - 3)
        if learned and learned.duration and not fresh then
          tracker:Estimate(id, now, learned.duration, ns.Buffs.Eaten(App.Item(id), learned))
        end
      end
    end
  end
  ns.Bar.Update()
  ns.Tab.Refresh()
  record()
end

-- Changing the Snacks ---------------------------------------------------------------------------

local REFUSED = {
  tracked = "is tracked already.", full = "cannot be added: every Bar of the Setup is full (" .. Snacks.MAX .. " Snacks each). Add a Bar or remove a Snack first.",
  invalid = "is no item.",
}

-- Said after a change of the Setups that the Bar does not show in Bag Mode.
local RESTING = "Your Setups rest while Everything in my bags is on."

-- Adds the item to Setup i (nil: the one the tab shows while it is open,
-- else the one on the Bar), on Bar `bar` when given.
function App.Add(itemID, i, bar)
  if not App.store then return end
  i = i or (ns.Tab.Visible() and ns.Tab.Selected()) or App.active
  local ok, why = App.store:Add(Game.Character(), itemID, i, bar)
  if not ok then
    App.Print((App.Item(itemID).name or ("item " .. tostring(itemID))) .. " "
      .. (why == "full" and bar and "cannot be added: " .. App.BarName(bar, i) .. " is full (" .. Snacks.MAX .. " Snacks)." or REFUSED[why]))
    return
  end
  readCount(itemID)
  readAuras()
  changed()
  if App.BagMode() and not ns.Tab.Visible() then -- the tab itself says they rest
    App.Print((App.Item(itemID).name or ("item " .. itemID)) .. " is in the Setup '" .. App.Setups()[i].name .. "'. " .. RESTING)
  end
end

function App.Remove(itemID, i)
  if App.store and App.store:Remove(Game.Character(), itemID, i or App.active) then changed() end
end

function App.Move(itemID, dir, i)
  if App.store and App.store:Move(Game.Character(), itemID, dir, i or App.active) then changed() end
end

-- Puts the item where it was dragged to: `gap` Snacks stand above that place.
function App.MoveTo(itemID, gap, i)
  if App.store and App.store:MoveTo(Game.Character(), itemID, gap, i or App.active) then changed() return true end
  return false
end

local function kindOf(itemID) return ns.Bags.KindOf(itemID, Game.ItemClass(itemID)) end

-- Puts the Snacks of Setup i in order: by "kind" (flasks, elixirs, food ...,
-- within a kind by name) or by "name". Not before every name is loaded: one
-- without it would end up in the wrong place and stay there.
function App.Sort(by, i)
  local loading = 0
  for _, id in ipairs(App.List(i or App.active)) do
    if not App.Item(id).name and not failed[id] then loading = loading + 1 end
  end
  if loading > 0 then
    return App.Print(loading .. (loading == 1 and " item is" or " items are") .. " still loading. Try again in a moment.")
  end
  local function key(id)
    local rank = 0
    if by == "kind" then rank = select(2, kindOf(id)) end
    return rank, App.Item(id).name or ("item " .. id)
  end
  if App.store and App.store:Sort(Game.Character(), i or App.active, key) then changed() end
end

-- What the item does, for the search: "" while the client has not loaded it.
-- It is asked for once, and the picker searches again when it is there.
local effects, asked, searchDue = {}, {}, false
local function effectOf(itemID)
  local spellID = App.Item(itemID).spellID
  if not spellID then return "" end
  if not effects[spellID] then
    local text = Game.SpellText(spellID)
    if text then effects[spellID] = ns.Common.EffectWords(text)
    elseif not asked[spellID] then
      asked[spellID] = true
      Game.LoadSpell(spellID)
    end
  end
  return effects[spellID] or ""
end

-- Many arrive at once: one refresh for all of them.
local function effectLoaded(spellID)
  if type(spellID) ~= "number" or not asked[spellID] or effects[spellID] or searchDue then return end
  searchDue = true
  Game.After(0.2, function()
    searchDue = false
    ns.Tab.Refresh()
  end)
end

-- What a search in the picker looks through: the item's name, its kind and what it does.
function App.SearchWords(itemID)
  local kind = kindOf(itemID)
  return (App.Item(itemID).name or "") .. " " .. kind.key .. " " .. (kind.label or "") .. " " .. effectOf(itemID)
end

-- Whether Forget has something to drop (a Buff the account learned itself).
function App.CanForget(itemID) return App.store ~= nil and App.store:CanForget(itemID) end

-- Forgets the Learned Buff: the next new Aura after using it is learned anew.
function App.Forget(itemID)
  if App.store and App.store:Forget(itemID) then
    readAuras()
    changed()
  end
end

-- The Snacks of Setup i as a set: { [itemID] = true }.
local function trackedOn(i)
  local tracked = {}
  for _, id in ipairs(App.List(i)) do tracked[id] = true end
  return tracked
end

-- The consumables in the bags, weapon Snacks (Core/Weapons.lua) of any item
-- class among them, and which of them are on the Setup already ({ [id] = true }):
-- the picker shows those greyed out.
function App.BagCandidates(i)
  local tracked, list = trackedOn(i), {}
  for _, entry in ipairs(Game.BagItems()) do
    local id = entry.itemID
    if entry.consumable or ns.Weapons.Info(id) then list[#list + 1] = id end
  end
  return list, tracked
end

-- Consumables to add without owning one: the Snacks of the account's other
-- characters, then the Common Snacks (Core/Common.lua), and which of them are
-- on the Setup already.
function App.CommonCandidates(i)
  local others = App.store and App.store:Others(Game.Character()) or {}
  return ns.Common.Offer(others, {}), trackedOn(i)
end

-- The item ID a typed text names: an item link (shift-click), an item ID, or
-- the name of an item the client knows; else nil.
function App.FindText(text)
  local id = ns.Common.ParseID(text)
  if not id and type(text) == "string" and text:match("%S") then id = Game.ItemByName(text:match("^%s*(.-)%s*$")) end
  return id
end

-- Adds the item a typed text names. Returns true when one was found.
function App.AddText(text, bar)
  local id = App.FindText(text)
  if not id then
    App.Print("No item found for '" .. tostring(text) .. "'. Shift-click the item, or type its item ID.")
    return false
  end
  App.Add(id, nil, bar)
  return true
end

-- The item dragged onto the tab, if any: added, to Bar `bar` when given.
function App.Drop(bar)
  local id = Game.CursorItem()
  if not id then return end
  Game.ClearCursor()
  App.Add(id, nil, bar)
end

-- The Shopping List (Core/Shopping.lua) -----------------------------------------------------

-- A target says whose Snacks are shopped for: { who = another character's name
-- (nil: the one you play), setup = the name of one Setup (nil: all) }, or
-- { all = true }: every character of the account, the one you play included.
local OWN = {}

-- How many of the Snack the character (nil: yours) wants to carry (0 = none
-- set), in one Setup (its name) or for all of them (Store:Want).
function App.Want(itemID, who, setup) return App.store and App.store:Want(who or Game.Character(), itemID, setup) or 0 end

-- reagent: the row is ammunition from the Reagents, whose Want is theirs, for
-- all Setups (ammunition can be a Snack too: then it has a Want of its own).
-- Twins on the Setups are one row while they count as one, and the highest of
-- their Wants shows (wantOf): the number goes to each of them, else another's
-- old one would show again.
function App.SetWant(itemID, amount, who, setup, reagent)
  if reagent then return App.SetReagent(itemID, "want", amount) end
  if not App.store then return false end
  who = who or Game.Character()
  local done = App.store:SetWant(who, itemID, amount, setup)
  for _, id in ipairs(App.TwinSnacks(itemID, who, setup)) do
    if id ~= itemID then App.store:SetWant(who, id, amount, setup) end
  end
  return done
end

-- The Snack and, while Twins count as one, its Twins that are Snacks of the
-- character as well: in the Setup named `setup`, or without one in any.
function App.TwinSnacks(itemID, who, setup)
  local list = { itemID }
  local group = App.Settings().twins and ns.Gains.Group(itemID) or {}
  for _, id in ipairs(group) do
    if id ~= itemID then
      for _, w in ipairs(App.store:SetupWants(who or Game.Character(), id)) do
        if not setup or w.setup == setup then list[#list + 1] = id break end
      end
    end
  end
  return list
end

-- Reagents ------------------------------------------------------------------------------

-- The Reagents of your class as the pages and the Strip show them (Reagents.Rows),
-- each with name, icon and quality, `on` as in Setup i (nil: the one on screen, 0
-- Bag Mode); {} for a class without.
-- A count the client hides keeps the last one it told; one it never told is
-- taken as plenty (no false alarm).
local reagentCounts = {}
local function reagentCount(id)
  reagentCounts[id] = Game.CountIfKnown(id) or reagentCounts[id] or ns.Reagents.MAX + 1
  return reagentCounts[id]
end

local function shoots(classID, subclassID)
  return classID == ns.Reagents.WEAPON_CLASS and ns.Reagents.SHOOTS[subclassID] == true
end

-- The ammunition of who wears a weapon that shoots, as Reagents.Rows takes it,
-- with carried = the kinds to swap to; nil without, or while the client hides it.
local function readAmmo()
  local ammo = Game.Ammo(shoots)
  if not ammo or not ammo.known then return nil end
  local gun, level, slotID = ammo.weapon == ns.Reagents.GUN, Game.Level() or 60, ammo.itemID
  local list = ns.Reagents.AmmoList(gun, level, function(id) return Game.CountIfKnown(id) or 0 end, slotID)
  for _, id in ipairs(list) do reagentCount(id) end
  local carried = ns.Reagents.CarriedAmmo(gun, level, list, function(id) return Game.CountIfKnown(id) or 0 end)
  return {
    list = list, slot = slotID, carried = carried, bag = ns.Vendor.HasAmmoBag(gun),
    loose = ns.Reagents.BetterAmmo(gun, carried, slotID, slotID and reagentCounts[slotID] or 0),
  }
end

function App.ReagentRows(i)
  local class = Game.PlayerClass()
  local list, ammo = ns.Reagents.For(class), readAmmo()
  if #list == 0 and not ammo then return {} end
  for _, e in ipairs(list) do reagentCount(e.id) end
  local saved = App.store and App.store:Reagents(Game.Character()) or nil
  if saved and ammo then ns.Reagents.MoveAmmo(saved, ammo.slot) end
  local on = ns.Reagents.DefaultOn(class, Game.IsPlayerSpell)
  -- (A hunter's ammunition is only known with the weapon.)
  if saved and App.store:AutoBuyToMove(Game.Character()) and (ammo or not ns.Reagents.AMMO_CLASS[class]) then
    ns.Reagents.MoveAutoBuy(saved, ns.Reagents.Rows(class, saved, reagentCounts, on, ammo))
    App.store:SetAutoBuyMoved(Game.Character())
  end
  local rows = ns.Reagents.Rows(class, saved, reagentCounts, on, ammo,
    App.store and App.store:ReagentsOn(Game.Character(), i or App.StripSetup()))
  ns.Reagents.MarkUnlearned(rows, Game.KnowsSpell, Game.SpellLevel)
  for _, r in ipairs(rows) do
    local item = App.Item(r.itemID)
    r.name, r.icon, r.quality = item.name, item.icon, item.quality
    r.bank = math.max(0, Game.Owned(r.itemID) - Game.Count(r.itemID))
  end
  return rows
end

-- What one of a row of App.ReagentRows costs where it comes from, in copper (nil: not known),
-- and whether a vendor asked that (not the price of the client's data).
function App.ReagentPrice(r)
  local source = ns.Reagents.Source(r)
  if source == "auction" then return ns.Auction.Price(r.itemID) end
  if source ~= "vendor" then return nil end
  local seen = App.store and App.store:VendorPrice(r.itemID)
  return seen or ns.Reagents.VENDOR_PRICE[r.itemID], seen ~= nil
end

-- Sets what you chose for a Reagent: field "on", "buy" or "fill" (true / false), "showAt"
-- or "want" (a number; empty goes back to the shipped one or to none). "on" is for Setup i
-- (nil: the one on screen), the others for all. False when the value does not fit.
local dismissed = {} -- itemID -> true: off the Strip until the next loading screen
local function setReagent(itemID, field, value, i)
  if not App.store then return false end
  local saved = App.store:Reagents(Game.Character(), true)
  if not saved then return false end
  if field == "on" then
    if type(value) ~= "boolean" then return false end
    App.store:ReagentsOn(Game.Character(), i or App.StripSetup(), true)[itemID] = value
    return true
  end
  if field == "buy" then return ns.Reagents.SetBuy(saved, itemID, value) end
  if field == "showAt" then return ns.Reagents.SetShowAt(saved, itemID, value) end
  if field == "want" then return ns.Reagents.SetWant(saved, itemID, value) end
  if field == "fill" then return ns.Reagents.SetFill(saved, value) end
  return false
end

function App.SetReagent(itemID, field, value, i)
  local done = setReagent(itemID, field, value, i)
  if done and field == "on" then dismissed[itemID] = nil end -- ticked again: shown again
  if done then ns.Strip.Update() end
  return done
end

-- Takes a Reagent off the Reagent Bar of Setup i; Undo brings it back.
function App.RemoveReagent(itemID, i)
  if not App.store then return end
  App.store:RemoveReagent(Game.Character(), itemID, i)
  App.Changed()
end

-- Puts the item held with the mouse on the Reagent Bar of Setup i, if it is a Reagent.
function App.DropReagent(i)
  local id = Game.CursorItem()
  if not id then return end
  Game.ClearCursor()
  for _, r in ipairs(App.ReagentRows(i)) do
    if r.id == id then
      App.SetReagent(id, "on", true, i)
      return ns.Tab.Refresh()
    end
  end
  App.Print((App.Item(id).name or "That") .. " is none of the Reagents your spells or weapon use up.")
end

-- The Reagents on the Strip: on the Reagent Bar of the Setup on screen, low and not Dismissed.
function App.LowReagents() return ns.Reagents.Shown(App.ReagentRows(), dismissed) end

-- Puts carried ammunition into the ammo slot; in a fight, once it is over.
local equipLater -- { itemID, slot = what was in the slot at the click }
function App.EquipAmmo(itemID)
  if not Game.InCombat() then return Game.Equip(itemID) end
  local ammo = Game.Ammo(shoots)
  equipLater = { itemID = itemID, slot = ammo and ammo.itemID }
  App.Print((App.Item(itemID).name or "It") .. " goes into your ammo slot after the fight: until then only you can put it there, from your bags.")
end

-- Puts this kind into the ammo slot, or the next one carried when it is there already.
function App.SwapAmmo(itemID)
  local ammo = readAmmo()
  if not ammo then return end
  if itemID == ammo.slot then
    itemID = ns.Reagents.NextAmmo(ammo.carried, ammo.slot)
    if not itemID then return App.Print("You carry no other ammunition that you can use.") end
  else
    local carried = false
    for _, id in ipairs(ammo.carried) do carried = carried or id == itemID end
    if not carried then return App.Print("You carry no " .. (App.Item(itemID).name or "such ammunition") .. " that you can use.") end
  end
  App.EquipAmmo(itemID)
end

-- After a fight: what was clicked during it, unless the player changed the slot since.
local function equipWaiting()
  local wait = equipLater
  equipLater = nil
  local ammo = wait and Game.Ammo(shoots)
  if ammo and ammo.known and ammo.itemID == wait.slot and (Game.CountIfKnown(wait.itemID) or 0) > 0 then Game.Equip(wait.itemID) end
end

-- Takes a Reagent off the Strip until the next loading screen.
function App.DismissReagent(itemID)
  dismissed[itemID] = true
  ns.Strip.Update()
end

-- What both Auto-buy and EllesmereUI's restock would buy (Reagents.Clashes).
function App.BuyClashes(rows) return ns.Reagents.Clashes(rows or App.ReagentRows(), ns.Ellesmere.Goods()) end

-- Auto-buy: a vendor opened. Buys the Reagents with Auto-buy up to their Want, once
-- per opening, and says in the chat what came of it. What EllesmereUI would buy too
-- waits until the player has chosen who buys it: both count the bags before
-- either purchase is in them, so together they buy too much.
local atVendor = false
local function autoBuy()
  if not App.store or ns.Vendor.IsBuying() then return end
  ns.ReagentTab.Commit() -- a Want still being typed counts
  local rows, vendor, names = App.ReagentRows(), ns.Vendor.Rows(), {}
  for _, v in ipairs(vendor) do
    names[v.itemID] = v.name
    if v.price > 0 and not v.other and ns.Reagents.VENDOR_PRICE[v.itemID] then App.store:SetVendorPrice(v.itemID, v.price / v.bundle) end
  end
  local clashes = App.BuyClashes(rows)
  rows = ns.Reagents.HoldClashes(rows, clashes)
  for _, c in ipairs(clashes) do
    if names[c.itemID] then
      ns.Clash.Open()
      break
    end
  end
  local money, bags = ns.Vendor.Money(), ns.Vendor.Bags()
  local up = App.Settings().ammoUpgrade and ns.Reagents.Upgrade(rows, vendor, Game.Level() or 0)
  local plan = up and ns.Reagents.BuyPlan(vendor, up.rows, money, bags)
  local result = up and ns.Reagents.UpgradeResult(plan, up)
  if not result then plan = ns.Reagents.BuyPlan(vendor, rows, money, bags) end
  local who = Game.Character()
  ns.Vendor.Buy(plan.buys, function(bought)
    -- Only what is in the bags takes over: a buy that failed changes nothing.
    local saved = (result == "has" or result and (bought[up.to] or 0) > 0) and App.store:Reagents(who, true)
    if saved then
      ns.Reagents.ApplyUpgrade(saved, up, App.store:AllReagentsOn(who))
      dismissed[up.to] = nil
      App.Print("Auto-buy now buys " .. (names[up.to] or "stronger ammunition") .. " in place of "
        .. (App.Item(up.from).name or "the weaker one") .. ".")
      ns.Strip.Update()
      ns.Tab.Refresh()
    end
    local text = ns.Reagents.BuyText(plan, bought, function(id) return names[id] or ("item " .. id) end, ns.Shopping.Money)
    if text then App.Print(text) end
  end)
end

-- The player's choice for what clashes now: who = "snackbar" switches those goods
-- off in EllesmereUI's restock, "ellesmere" takes the tick from Auto-buy.
-- With a vendor open SnackBar then buys what is still missing. False when
-- EllesmereUI did not take it.
function App.ResolveClash(who)
  local done = true
  for _, c in ipairs(App.BuyClashes()) do
    if who == "ellesmere" then App.SetReagent(c.itemID, "buy", false)
    elseif not ns.Ellesmere.SwitchOff(c.key) then done = false end
  end
  if not done then App.Print("EllesmereUI did not take the change. Switch it off there: Restock at Vendors.") end
  ns.Tab.Refresh()
  if done and who == "snackbar" and atVendor then autoBuy() end
  return done
end

-- The Want of the Snack in each Setup that holds it (Store:SetupWants), or a
-- Twin that counts as it: of two in a Setup the higher.
function App.SetupWants(itemID, who)
  if not App.store then return {} end
  who = who or Game.Character()
  local by, list = {}, {}
  for _, id in ipairs(App.TwinSnacks(itemID, who)) do
    for _, w in ipairs(App.store:SetupWants(who, id)) do
      local seen = by[w.setup]
      if seen then seen.want, seen.own = math.max(seen.want, w.want), seen.own or w.own
      else by[w.setup] = w end
    end
  end
  for _, s in ipairs(App.store:Setups(who)) do list[#list + 1] = by[s.name] end
  return list
end

-- Whom one can shop for: setups = the names of your own Setups, others = {
-- { name, setups, known = whether Syndicator saw the character } }, all =
-- whether it saw one of them, so that all can be shopped for at once.
function App.ShopTargets()
  local function names(setups)
    local list = {}
    for i, s in ipairs(setups) do list[i] = s.name end
    return list
  end
  local targets = { setups = names(App.Setups()), others = {}, all = false }
  for i, name in ipairs(App.store and App.store:OtherCharacters(Game.Character()) or {}) do
    targets.others[i] = { name = name, setups = names(App.store:Setups(name)), known = ns.Stock.Knows(name) }
    targets.all = targets.all or targets.others[i].known
  end
  return targets
end

-- The Snacks of the target, each once: those of the Setups. Bag Mode and what
-- is Crossed out are about the Bar only (so not App.AllSnacks here).
-- With Twins count as one a Snack whose Twin came before is left out: the
-- second result names for each Snack listed the Snacks it stands for here
-- (itself, and those Twins).
local function shopSnacks(target)
  if not App.store then return {}, {} end
  local list, seen, merged, byKey = {}, {}, {}, {}
  local grouped = App.Settings().twins
  for _, s in ipairs(App.store:Setups(target.who or Game.Character())) do
    if not target.setup or s.name == target.setup then
      for _, id in ipairs(s.snacks) do
        if not seen[id] then
          seen[id] = true
          local key = grouped and ns.Gains.Key(id) or id
          if byKey[key] then table.insert(byKey[key], id)
          else
            byKey[key] = { id }
            merged[id], list[#list + 1] = byKey[key], id
          end
        end
      end
    end
  end
  return list, merged
end

-- One ID for a Snack and its Twins while Twins count as one, else its own.
local function keyOf(id) return App.Settings().twins and ns.Gains.Key(id) or id end

-- The foods a row stands for: the Snack with its Twins, or itself alone.
local function membersOf(id) return groupOf(id) or { id } end

local function sumOf(ids, fn)
  local n = 0
  for _, id in ipairs(ids) do n = n + (fn(id) or 0) end
  return n
end

-- The Want of the Snacks a row stands for: the highest, as the same items serve each.
local function wantOf(ids, who, setup)
  local most = 0
  for _, id in ipairs(ids or {}) do most = math.max(most, App.Want(id, who, setup)) end
  return most
end

-- What a row shows of the Snack itself.
local function shopRow(id)
  local item = App.Item(id)
  return { itemID = id, name = item.name, icon = item.icon, quality = item.quality, bindType = item.bindType,
    price = ns.Auction.Price(id) }
end

-- Adds to a worked row its Twins that have a price or are owned ({ itemID,
-- name, price, owned, notSold }; owned(id): how many the one shopped for has,
-- nil when it is for several) and, while some are to be bought, the Twin that
-- is cheaper (Shopping.Cheaper).
local function addTwins(row, owned)
  local twins = {}
  for _, id in ipairs(ns.Gains.Twins(row.itemID)) do
    local price, has = ns.Auction.Price(id), owned and owned(id) or 0
    if price or has > 0 then
      local item = App.Item(id)
      twins[#twins + 1] = { itemID = id, name = item.name or ("item " .. id), price = price, owned = has,
        notSold = ns.Shopping.NotSold(item.bindType) }
    end
  end
  row.twins = twins
  row.cheaper = row.buy > 0 and ns.Shopping.Cheaper(row.price, twins) or nil
  return row
end

-- Prepares a row that stands for a Snack and its Twins (`group`), before it
-- is worked: its price is that of the cheapest of them, which is the one to
-- buy (row.buys when it is not the Snack itself; row.ownPrice = the Snack's).
-- row.twins as addTwins gives them (owned(id): how many the one shopped for
-- has), row.counted = true; with `mail`, row.mail = what you own of each, to
-- send (Mail.Receivers).
local function groupRow(row, group, owned, mail)
  local members, twins = {}, {}
  for _, id in ipairs(group) do
    local item = App.Item(id)
    local m = { itemID = id, name = item.name, price = ns.Auction.Price(id), bindType = item.bindType,
      notSold = ns.Shopping.NotSold(item.bindType), owned = owned and owned(id) or 0 }
    members[#members + 1] = m
    if id ~= row.itemID and (m.price or m.owned > 0) then
      twins[#twins + 1] = { itemID = id, name = m.name or ("item " .. id), price = m.price, owned = m.owned, notSold = m.notSold }
    end
  end
  row.ownPrice, row.twins, row.counted = row.price, twins, true
  local best = ns.Shopping.Cheapest(row.itemID, members)
  if best then
    row.price, row.bindType = best.price, best.bindType
    if best.itemID ~= row.itemID then row.buys = { itemID = best.itemID, name = best.name } end
  end
  if mail then
    row.mail = {}
    for i, m in ipairs(members) do row.mail[i] = { itemID = m.itemID, name = m.name, owned = Game.Owned(m.itemID) } end
  end
  return row
end

-- The rows of the Reagents to look up at the auction house (Reagents.ForAuction),
-- not worked yet: { ..., ammo = true (ammunition or not), note }. Only of the character you play. Ammunition
-- that is a Snack too has one row, the Snack's: asSnack(itemID, want) says
-- whether there is one and takes the Reagents' Want to it.
local function ammoRows(asSnack)
  local list = {}
  for _, r in ipairs(ns.Reagents.ForAuction(App.ReagentRows())) do
    if not asSnack(r.itemID, r.want) then
      local row = shopRow(r.itemID)
      row.key, row.ammo, row.twins, row.want = r.itemID, true, {}, r.want
      row.note = (r.ammo and "Ammunition" or "Reagent") .. ", as on the Reagents side"
      list[#list + 1] = row
    end
  end
  return list
end

-- The rows for every character at once (Shopping.WorkAll): your Snacks first,
-- then those only others have. The second result: { all = true, unseen = the
-- characters left out as Syndicator never saw them, noBank = those whose bank
-- it never saw }.
local function allRows()
  local list, byID, stock = {}, {}, { all = true, unseen = {}, noBank = {} }
  local function rowOf(id)
    local key = keyOf(id)
    local row = byID[key]
    if not row then
      row = shopRow(id)
      row.key, row.group = key, membersOf(id)
      -- What you own can be mailed even when it is no Snack of yours.
      row.parts = { { name = Game.Character(), want = 0, owned = sumOf(row.group, Game.Owned), me = true } }
      byID[key], list[#list + 1] = row, row
    end
    return row
  end
  local own, merged = shopSnacks(OWN)
  for _, id in ipairs(own) do rowOf(id).parts[1].want = wantOf(merged[id]) end
  for _, name in ipairs(App.store and App.store:OtherCharacters(Game.Character()) or {}) do
    local theirs = ns.Stock.Of(name)
    if not theirs then stock.unseen[#stock.unseen + 1] = name
    else
      if not theirs.bankSeen then stock.noBank[#stock.noBank + 1] = name end
      local snacks, theirMerged = shopSnacks({ who = name })
      for _, id in ipairs(snacks) do
        local row = rowOf(id)
        row.parts[#row.parts + 1] = { name = name, want = wantOf(theirMerged[id], name),
          owned = sumOf(row.group, function(m) return (theirs.bags[m] or 0) + (theirs.away[m] or 0) end), far = not theirs.reached }
      end
    end
  end
  local ammo = ammoRows(function(id, want)
    local mine = byID[id] and byID[id].parts[1]
    if mine then mine.want = math.max(mine.want, want) end
    return mine ~= nil
  end)
  for _, row in ipairs(list) do
    if #row.group > 1 then ns.Shopping.WorkAll(groupRow(row, row.group, nil, true))
    else addTwins(ns.Shopping.WorkAll(row)) end
  end
  for _, row in ipairs(ammo) do
    row.group = { row.itemID }
    row.parts = { { name = Game.Character(), want = row.want, owned = Game.Owned(row.itemID), me = true } }
    list[#list + 1] = ns.Shopping.WorkAll(row)
  end
  return list, stock
end

-- The rows of the Shopping page for the target (Shopping.Work), each with
-- icon and quality too. For another character `spare` is what you own beyond
-- your own Want. The second result is what Syndicator knows of that
-- character (Stock.Of); without it there are no rows, as all would seem missing.
function App.ShoppingRows(target)
  target = target or OWN
  if target.all then return allRows() end
  local who, list, stock = target.who, {}, nil
  local mine = {} -- your own Want of each Snack (by keyOf), nil when it is none of yours
  if who then
    stock = ns.Stock.Of(who)
    if not stock then return list, nil end
    local own, merged = shopSnacks(OWN)
    for _, id in ipairs(own) do mine[keyOf(id)] = wantOf(merged[id]) end
  end
  local snacks, merged = shopSnacks(target)
  local reagentWant, ammo = {}, {} -- a Setup holds Snacks only
  if not who and not target.setup then
    local snack = {}
    for _, id in ipairs(snacks) do snack[id] = true end
    ammo = ammoRows(function(id, want)
      if snack[id] then reagentWant[id] = want end
      return snack[id] == true
    end)
  end
  for i, id in ipairs(snacks) do
    local row, group = shopRow(id), membersOf(id)
    local owned = sumOf(group, Game.Owned)
    row.key = keyOf(id)
    row.want = wantOf(merged[id], who, target.setup)
    row.reagentWant = reagentWant[id]
    if who then
      row.bags = sumOf(group, function(m) return stock.bags[m] end)
      row.bank = sumOf(group, function(m) return stock.away[m] end)
      row.spare = stock.reached and math.max(0, owned - (mine[row.key] or 0)) or 0
    else
      row.bags = sumOf(group, Game.Count)
      row.bank = math.max(0, owned - row.bags)
    end
    row.alts, row.altList = App.OnAlts(group, who)
    local has = who and function(twin) return (stock.bags[twin] or 0) + (stock.away[twin] or 0) end or Game.Owned
    if #group > 1 then list[i] = ns.Shopping.Work(groupRow(row, group, has, who ~= nil))
    else list[i] = addTwins(ns.Shopping.Work(row), has) end
  end
  for _, row in ipairs(ammo) do
    row.bags = Game.Count(row.itemID)
    row.bank = math.max(0, Game.Owned(row.itemID) - row.bags)
    row.alts, row.altList = App.OnAlts({ row.itemID })
    list[#list + 1] = ns.Shopping.Work(row)
  end
  return list, stock
end

-- Puts the Twin `to` in the place of the Snack, with its Want: for the
-- character (nil: yours), in the Setup named `setup` or in all that hold it.
function App.SwapSnack(itemID, to, who, setup)
  if not (App.store and App.store:Swap(who or Game.Character(), itemID, to, setup)) then return false end
  if not who then
    readCount(to)
    readAuras()
  end
  changed()
  return true
end

-- How many of your own Snacks are to be bought (the Hub's status).
function App.ShoppingCount() return ns.Shopping.Total(App.ShoppingRows()).buy end

-- Puts what is missing on the Auctionator list and says so in one line of
-- chat: the page has the details. More only when something is not on the list.
function App.WriteShoppingList(target)
  target = target or OWN
  if not ns.Auction.Available() then
    App.Print("The shopping list needs the addon Auctionator.")
    return
  end
  ns.ReagentTab.Commit() -- a Want still being typed counts
  local rows, stock = App.ShoppingRows(target)
  if target.who and not stock then
    App.Print(App.StockMissing(target.who))
    return
  end
  local plan, total = ns.Shopping.Plan(rows), ns.Shopping.Total(rows)
  local list = ns.Shopping.LIST
  if total.wanted == 0 then
    App.Print("First set how many you want of a Snack: the Want boxes on the Shopping page (/snack).")
    return
  end
  local line = "Nothing to buy"
  local foreign = not App.store:WroteList() and ns.Auction.HasItems(list)
  if #plan.buy > 0 then
    if foreign then
      App.Print("Auctionator has a shopping list '" .. list .. "' that is not from SnackBar. Rename or delete it there, then try again.")
      return
    end
    local ok, err = ns.Auction.Write(list, plan.buy)
    if not ok then
      App.Print("Auctionator did not take the shopping list: " .. err)
      return
    end
    App.store:SetWroteList()
    line = #plan.buy .. " " .. ns.Shopping.Noun(rows, #plan.buy) .. " on the Auctionator list '" .. list .. "'"
  elseif plan.unnamed == 0 and not foreign then
    ns.Auction.Clear(list) -- no old amounts left to buy by mistake
  end
  if total.send > 0 then line = line .. ", " .. total.send .. (total.send == 1 and " item" or " items") .. " to mail" end
  if plan.notSold > 0 then line = line .. ", " .. plan.notSold .. " not sold there" end
  if #plan.buy > 0 or plan.unnamed == 0 then App.Print(line .. ".") end
  if plan.unnamed > 0 then
    App.Print(plan.unnamed .. (plan.unnamed == 1 and " item is" or " items are")
      .. " still loading and not on the list. Try again in a moment.")
  end
  if target.all and #stock.unseen > 0 then
    App.Print("Left out, as Syndicator has not seen them yet: " .. table.concat(stock.unseen, ", ") .. ".")
  end
end

-- What another character misses of the Snacks in one of its Setups: item ID
-- (keyOf: one for a Snack and its Twins while they count as one) -> how many. `stock` is what it owns (Stock.Of).
local function setupMissing(who, setup, stock)
  local missing = {}
  local snacks, merged = shopSnacks({ who = who, setup = setup })
  for _, id in ipairs(snacks) do
    local owned = sumOf(membersOf(id), function(m) return (stock.bags[m] or 0) + (stock.away[m] or 0) end)
    missing[keyOf(id)] = math.max(0, wantOf(merged[id], who, setup) - owned)
  end
  return missing
end

-- How much of what the rows for all characters send is at hand (Mail.Cover):
-- in the bags, or in the mail being written.
local function cover(rows)
  local counts, attached, to = {}, nil, nil
  for _, s in ipairs(ns.Mailbox.Stacks()) do counts[s.itemID] = (counts[s.itemID] or 0) + s.count end
  if ns.Mailbox.IsOpen() then attached, to = ns.Mailbox.Attached(), ns.Mailbox.Receiver() end
  return ns.Mail.Cover(ns.Mail.Receivers(rows), counts, attached, to)
end

-- What is not at hand for each character mail goes to (Mail.Missing): what is
-- still in your bank, and what is to be bought. For the Missing window.
function App.MailMissing()
  local rows = App.ShoppingRows({ all = true })
  return ns.Mail.Missing(rows, cover(rows))
end

-- Everyone something is to be sent to, for the tab at the mailbox (see
-- Mail.Cover for what each has). One with more than one Setup has setups too:
-- the same for each of them (Mail.BySetup).
function App.MailReceivers()
  local list = cover((App.ShoppingRows({ all = true })))
  for _, receiver in ipairs(list) do
    local setups = App.store:Setups(receiver.name)
    local stock = #setups > 1 and ns.Stock.Of(receiver.name)
    if stock then
      for _, s in ipairs(setups) do s.missing = setupMissing(receiver.name, s.name, stock) end
      receiver.setups = ns.Mail.BySetup(receiver, setups)
    end
  end
  return list
end

-- Fills the open mail with what is to send to the target, or for all
-- characters to the first one something in the bags is for, or to `only` (a
-- name), of which `setup` (the name of one of its Setups) takes only what is
-- missing for that Setup. Never sends it.
function App.FillMail(target, only, setup)
  local Mailbox = ns.Mailbox
  if Mailbox.IsBusy() then return end
  if not Mailbox.IsOpen() then return App.Print("Open a mailbox and its Send Mail page first.") end
  if Mailbox.IsReply() then return App.Print("This mail is a reply. Click Inbox and Send Mail for a new one, then fill it.") end
  if Game.InCombat() then return App.Print("The mail can be filled after combat.") end
  if Mailbox.CursorFull() then return App.Print("Put down the item on your cursor first.") end
  local receivers = ns.Mail.Receivers((App.ShoppingRows(target)), target.who)
  if only then
    local one = {}
    for _, to in ipairs(receivers) do
      if to.name == only then
        local stock = setup and ns.Stock.Of(only)
        if setup then to.needs = stock and ns.Mail.Only(to.needs, setupMissing(only, setup, stock)) or {} end
        if #to.needs > 0 then one[1] = to end
      end
    end
    receivers = one
    if #one == 0 then return App.Print("Nothing to mail to " .. only .. (setup and " for " .. setup or "") .. ".") end
  end
  local attached, items, free = Mailbox.Attached()
  if items > 0 then -- this mail is someone's already
    local now, mine = Mailbox.Receiver(), nil
    for _, to in ipairs(receivers) do if to.name:lower() == now:lower() then mine = to end end
    if not mine then return App.Print("There are items in the mail already. Send it or take them out first.") end
    receivers = { mine }
  end
  if #receivers == 0 then return App.Print("Nothing to mail.") end
  local stacks, short = Mailbox.Stacks(), 0
  for i, to in ipairs(receivers) do
    local plan = ns.Mail.Pick(to.needs, stacks, #free, attached)
    if #plan.picks > 0 then
      Mailbox.Fill(to.name, plan.picks, function(put, problem)
        if problem == "closed" then return App.Print("The mail was closed or its receiver changed: check what is in it.") end
        local line = "Mail to " .. to.name .. (setup and " (" .. setup .. ")" or "") .. ": " .. put .. (put == 1 and " item" or " items") .. " put in."
        if put > 0 then line = line .. " Check it, then click Send." end
        if problem == "full" then line = line .. " Splitting a stack needs a free bag slot."
        elseif put < plan.items then line = line .. " " .. (plan.items - put) .. " could not be put in." end
        if put > 0 and (plan.later > 0 or i < #receivers) then line = line .. " Then fill the next one." end
        if plan.short > 0 then
          line = line .. " Not in your bags: " .. plan.short .. " (see the Missing window)."
          ns.Missing.Open()
        end
        App.Print(line)
      end)
      return
    end
    if plan.later > 0 then return App.Print("The mail is full. Send it, then fill the next one.") end
    short = short + plan.short
  end
  if short > 0 then ns.Missing.Open() end
  App.Print(short > 0 and ("Not in your bags: " .. short .. (short == 1 and " item" or " items") .. " to mail. Take them out of the bank first: the Missing window lists them.")
    or "All there is to mail is in the mail already.")
end

-- Why nothing can be said about another character's items.
function App.StockMissing(who)
  if not ns.Stock.Available() then return "Shopping for another character needs the addon Syndicator, which records what it owns." end
  return "Syndicator has not seen " .. who .. " yet: log in with that character once."
end

-- /snack shop [Setup, character or all]: your own Setup of that name, else a
-- character of the account, else every character for "all".
function App.ShopCommand(text)
  if text == "" then return App.WriteShoppingList() end
  local targets = App.ShopTargets()
  for _, name in ipairs(targets.setups) do
    if name:lower() == text:lower() then return App.WriteShoppingList({ setup = name }) end
  end
  for _, other in ipairs(targets.others) do
    if other.name:lower() == text:lower() then return App.WriteShoppingList({ who = other.name }) end
  end
  if text:lower() == "all" and #targets.others > 0 then
    if targets.all then return App.WriteShoppingList({ all = true }) end
    return App.Print(App.StockMissing(targets.others[1].name))
  end
  App.Print("No Setup or other character with Snacks named '" .. text .. "'.")
end

-- Events ------------------------------------------------------------------------------------

-- Events after which another Setup may hold (Core/Conditions.lua).
local WORLD_EVENTS = {}
for _, e in ipairs(Game.WORLD_EVENTS) do WORLD_EVENTS[e] = true end

-- Setup actions of the tab --------------------------------------------------------------------

local function character() return Game.Character() end

-- A new Setup from Setup `from`; returns its index.
-- "Setup 3": the name a new Setup gets on its own.
function App.FreeSetupName() return App.store and App.store:FreeName(character()) or "Setup" end

function App.NewSetup(from, like, title)
  if not App.store then return nil end
  local i = App.store:NewSetup(character(), from, like, title)
  if not i then App.Print("At most " .. Snacks.MAX_SETUPS .. " Setups.") return nil end
  changed()
  return i
end

-- A new Setup from a Preset (Core/Presets.lua): kind "raid" or "dungeon".
-- Returns its index, or nil.
function App.ApplyPreset(preset, kind, like, name)
  if not App.store or not preset then return nil end
  local ids, title = ns.Presets.Items(preset, kind)
  if not ids then return nil end
  local i = App.store:NewSetupWith(character(), name or title, ids, like or App.active)
  if not i then App.Print("At most " .. Snacks.MAX_SETUPS .. " Setups.") return nil end
  local s = App.store:Setups(character())[i]
  App.Print("New Setup '" .. s.name .. "' from the " .. (ns.Presets.CLASS_NAMES[preset.class] or preset.class) .. " "
    .. preset.spec .. " Preset (" .. ns.Presets.SOURCE .. "). Give it Conditions or Pin it to show it.")
  changed()
  return i
end

-- The player's class file name ("SHAMAN"), or nil.
function App.PlayerClass() return Game.PlayerClass() end

function App.RenameSetup(i, text)
  if not App.store then return false end
  if not App.store:RenameSetup(character(), i, text) then
    App.Print("That name is empty, too long (" .. Snacks.NAME_MAX .. " letters at most) or taken.")
    return false
  end
  changed()
  return true
end

function App.DeleteSetup(i)
  if App.store and App.store:DeleteSetup(character(), i) then changed() return true end
  return false
end

function App.MoveSetup(i, dir)
  if App.store and App.store:MoveSetup(character(), i, dir) then changed() return true end
  return false
end

-- Puts Setup i where it was dragged to: `gap` Setups stand above that place.
function App.MoveSetupTo(i, gap)
  if App.store and App.store:MoveSetupTo(character(), i, gap) then changed() return true end
  return false
end

function App.SetBlock(i, block, state)
  if App.store and App.store:SetBlock(character(), i, block, state) then changed() end
end

function App.ToggleValue(i, block, value)
  if App.store and App.store:ToggleValue(character(), i, block, value) then changed() end
end

-- Pins Setup `name` (nil: Setups chosen by their Conditions again).
function App.Pin(name)
  if App.store and App.store:SetPinned(character(), name) then changed() return true end
  return false
end

function App.Pinned() return App.store and App.store:Pinned(character()) end

local cleaned -- how many wrong Learned Buffs were dropped this session (nil before the first loading screen)

local frame = CreateFrame("Frame")
local registered = Game.Watch(frame)
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    -- Per account: every character's Snacks, the Learned Buffs, the settings (Core/Snacks.lua).
    if type(SnackBarDB) ~= "table" then SnackBarDB = {} end
    App.store = Snacks.Open(SnackBarDB)
    ns.Reagents.Clean(App.store:Reagents(Game.Character())) -- repairs what this character saved
    App.store:Settle(Game.Character()) -- before the Bars go by what it holds
    ns.Bar.Create()
    ns.Strip.Create()
    ns.Replace.Create()
    ns.MailMenu.Create()
    ns.AuctionMenu.Create()
    ns.Stock.OnChange(function() ns.Alts.Forget(); ns.Tab.Refresh(); ns.MailMenu.Queue(); ns.Missing.Queue() end)
  elseif event == "PLAYER_ENTERING_WORLD" then
    if App.store then
      -- At every loading screen: drop Buffs older builds learned by mistake
      -- (Food, a class spell, a totem after a potion or while eating). An
      -- item whose name the client has not loaded yet keeps its other Buffs
      -- until a later loading screen knows it.
      tracker.wellFed = Game.SpellName(ns.Known.WELL_FED)
      cleaned = (cleaned or 0) + App.store:Clean(Game.IsPlayerSpell, function(id) return App.Item(id).name end,
        Game.IsFood, tracker.wellFed)
    end
    counts, groupClasses, spellNames = {}, nil, nil
    dismissed = {}
    readCounts() -- every watched count (Bar and bags), none taken as used
    readAuras()
    changed()
  elseif event == "UNIT_AURA" then
    local unit = ...
    if unit == "player" then readAuras() end
  elseif event == "BAG_UPDATE_DELAYED" then
    readCounts()
    ns.Bar.UpdateCooldowns()
    ns.Strip.Update()
  elseif event == "BAG_UPDATE_COOLDOWN" then
    ns.Bar.UpdateCooldowns()
  elseif event == "MERCHANT_SHOW" then
    atVendor = true
    autoBuy()
  elseif event == "MERCHANT_CLOSED" then
    atVendor = false
    ns.Vendor.Stop(true)
  elseif event == "SPELLS_CHANGED" then
    ns.Strip.Update() -- which Reagents show goes by the spells known
    ns.ReagentTab.Refresh()
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    -- Not used to tell what was eaten: on Forever the cast spell need not be
    -- the item's own (Cooked Crab Claw casts 433, Darnassian Bleu's spell),
    -- so only the count that drops (BAG_UPDATE_DELAYED) says which item it was.
  elseif WORLD_EVENTS[event] then
    if event == "PLAYER_EQUIPMENT_CHANGED" then
      App.WeaponsChanged()
      ns.Strip.Update() -- the ammunition or the weapon that shoots it
    end
    if event == "GROUP_ROSTER_UPDATE" then
      groupClasses = nil
      ns.Bar.Update()
    end
    App.Evaluate()
    -- The client may still name the old talents while it tells of the switch.
    if event == "ACTIVE_TALENT_GROUP_CHANGED" and C_Timer and C_Timer.After then C_Timer.After(0.5, App.Evaluate) end
  elseif event == "WEAPON_ENCHANT_CHANGED" or event == "UNIT_INVENTORY_CHANGED" then
    App.WeaponsChanged()
    ns.Bar.Update()
    ns.Strip.Update()
  elseif event == "REPLACE_ENCHANT" then
    onReplaceEnchant(...)
  elseif event == "PLAYER_REGEN_DISABLED" then
    ns.Replace.Hide() -- holds secure buttons: closed before combat locks it
    App.Fighting(true) -- the same for the Bars of another Setup, shown to be placed
    ns.Bar.Update()
  elseif event == "PLAYER_REGEN_ENABLED" then
    App.Fighting(false)
    readAuras()
    ns.Bar.CombatEnded()
    ns.Strip.Update() -- it waited with the Bars of another Setup
    equipWaiting()
  elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
    local id, success = ...
    if type(id) == "number" and items[id] and not items[id].name then
      if success == false then
        failed[id] = true
        return
      end
      items[id] = nil
      ns.Bar.Update()
      ns.Strip.Update()
      ns.Tab.Refresh()
    end
  elseif event == "SPELL_DATA_LOAD_RESULT" then
    effectLoaded(...)
  end
end)

-- /snack debug -----------------------------------------------------------------------------

local function debugLines(print)
  local settings = App.Settings()
  print("  character = " .. tostring(Game.Character()) .. ", in combat = " .. tostring(Game.InCombat()))
  print("  Auras = " .. auraState .. ", Bar shown = " .. tostring(ns.Bar.IsShown())
    .. ", waiting for the end of combat = " .. tostring(ns.Bar.Pending()))
  local setups = App.Setups()
  local w = Game.World()
  print("  " .. (App.BagMode() and "Setup, resting = " or "Setup on the Bar = ") .. tostring(setups[App.active] and setups[App.active].name) .. ", pinned = "
    .. tostring(App.Pinned()) .. "; world: " .. tostring(w.instanceType) .. ", " .. tostring(w.zoneText) .. " / "
    .. tostring(w.subZoneText) .. ", " .. tostring(w.group) .. ", resting " .. tostring(w.resting) .. ", mounted "
    .. tostring(w.mounted) .. ", talents " .. tostring(w.talents))
  print("  everything in my bags = " .. tostring(App.BagMode()))
  if App.BagMode() then
    local bags, left, crossed = App.BagSnacks(), {}, {}
    for _, entry in ipairs(bagItems) do
      if entry.consumable and not ns.Bags.Kind(entry) then
        left[#left + 1] = tostring(App.Item(entry.itemID).name) .. " (item " .. entry.itemID .. ", subclass " .. tostring(entry.subclassID)
          .. (entry.usable and "" or ", no use") .. ")"
      end
    end
    for _, id in ipairs(App.store:CrossedOut()) do
      crossed[#crossed + 1] = tostring(App.Item(id).name) .. " (item " .. id .. (bags.kinds[id] and "" or ", not in the bags") .. ")"
    end
    print("  in the bags: " .. #bags.shown .. " Snacks for the Bar; consumables left out = " .. (#left > 0 and table.concat(left, ", ") or "none"))
    print("  crossed out by you = " .. (#crossed > 0 and table.concat(crossed, ", ") or "none"))
  end
  print("  layout = " .. settings.layout .. ", " .. App.BarSettings(1).orientation .. ", size " .. settings.size
    .. ", scale " .. settings.scale .. "%, locked = " .. tostring(settings.locked))
  if App.Bars() > 1 then
    local on = {}
    for n = 1, App.Bars() do on[n] = "Bar " .. n .. " " .. App.BarSettings(n).orientation .. (ns.Bar.IsShown(n) and " shown" or " not shown") end
    print("  bars = " .. App.Bars() .. ": " .. table.concat(on, ", "))
  end
  local low, gone, buys = {}, {}, {}
  for _, r in ipairs(App.ReagentRows()) do
    if r.on then low[#low + 1] = (r.name or ("item " .. r.itemID)) .. " " .. r.count .. " (at " .. r.showAt .. (r.unlearned and ", not learned" or "") .. ")" end
    if r.buy then buys[#buys + 1] = (r.name or ("item " .. r.itemID)) .. " " .. (r.fill and "full bag" or r.want or "without a Want") end
    if dismissed[r.id] then gone[#gone + 1] = r.name or ("item " .. r.itemID) end
  end
  if #low > 0 or #buys > 0 then
    print("  Reagents shown = " .. table.concat(low, ", ") .. "; dismissed = " .. (#gone > 0 and table.concat(gone, ", ") or "none")
      .. "; Strip shown = " .. tostring(ns.Strip.IsShown()) .. ", beside the Bar = " .. tostring(App.ReagentSettings().reagentsDocked)
      .. ", Auto-buy = " .. (#buys > 0 and table.concat(buys, ", ") or "none") .. ", Always upgrade = " .. tostring(settings.ammoUpgrade))
  end
  for i, id in ipairs(App.List()) do
    local item = App.Item(id)
    local learned = App.store and App.store:Learned(id)
    print(string.format("  %d. %s (item %d%s): spell %s '%s', learned %s, full time %s, %s", i, tostring(item.name), id,
      App.Bars() > 1 and (", Bar " .. App.BarOf(id)) or "",
      tostring(item.spellID), tostring(item.spellName), App.LearnedText(id) or "none",
      learned and learned.duration and ns.Format.LongTime(learned.duration) or "unknown", App.Line(id)))
    print("     " .. tracker:Debug(id, Game.Now()))
  end
  print("  wrong Learned Buffs dropped this session = " .. tostring(cleaned))
  local function enchantText(e)
    return e and (tostring(e.id) .. ", " .. tostring(e.remaining and math.floor(e.remaining) or "?") .. " s") or "none"
  end
  for _, w in ipairs(Game.WeaponSlots()) do
    local how = w.layers and ("imbue " .. enchantText(w.layers.imbue) .. ", temporary " .. enchantText(w.layers.temporary))
      or ("one enchant (client lists no layers) " .. enchantText(w.enchant))
    print(string.format("  %s: item %s (class %s/%s), %s, tooltip '%s'", ns.Weapons.SLOT_NAMES[w.slot], tostring(w.itemID),
      tostring(w.gear and w.gear.classID), tostring(w.gear and w.gear.subclassID), how, tostring(Game.WeaponEnchantText(w.slot))))
  end
  for _, id in ipairs(App.List()) do
    local plan = App.WeaponPlan(id)
    if plan then print("  weapon Snack " .. id .. ": click = " .. ns.Weapons.PlanKey(plan)) end
  end
  for _, line in ipairs(replaceLog) do print("  replace: " .. line) end
  for _, line in ipairs(tracker.trace or {}) do print("  new Buff: " .. line) end
  if lastLearned then print("  last learned: item " .. lastLearned.itemID .. " -> " .. tostring(lastLearned.name)) end
  local auras, why, hidden = Game.Auras()
  if not auras then
    print("  buffs now = " .. tostring(why) .. " (" .. tostring(hidden) .. " hidden by the client)")
  else
    if hidden > 0 then print("  " .. hidden .. " buffs are hidden by the client; the readable ones:") end
    local parts = {}
    for _, a in ipairs(auras) do
      local d = tonumber(a.duration) or 0
      parts[#parts + 1] = tostring(a.name) .. " (" .. tostring(a.spellId) .. ", " .. (d > 0 and (math.floor(d + 0.5) .. " s") or "no end")
        .. ", from " .. tostring(a.source or "?") .. ")"
    end
    print("  buffs now = " .. (#parts > 0 and table.concat(parts, ", ") or "none"))
  end
  local missing = {}
  for _, event in ipairs(Game.EVENTS) do
    if not registered[event] then missing[#missing + 1] = event end
  end
  print("  events the client does not know = " .. (#missing > 0 and table.concat(missing, ", ") or "none"))
end

local function debugDump(...) OmnyForever.Debug("SnackBar", "OmnyForever_SnackBar", App.Print, debugLines, ...) end

-- Slash command ----------------------------------------------------------------------------

local HELP = "/snack - open the SnackBar tab, /snack use <Setup>|auto - pin a Setup or choose by Conditions, /snack lock|unlock - the Bar's position, /snack one|stacked - the Layout,"
  .. " /snack add <item link, ID or name> - track an item, /snack preset <class> <spec> [dungeon] - a Setup from a Preset, /snack shop [Setup, character or all] - what is missing on an Auctionator shopping list, /snack bars add|remove - one more Bar or one less, /snack missing - what is to take out of the bank or to buy for your other characters, /snack reset - the Bar back to its place, /snack debug"

SLASH_SNACKBAR1 = "/snack"
SLASH_SNACKBAR2 = "/snackbar"
SlashCmdList.SNACKBAR = function(msg)
  msg = msg or ""
  local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then OmnyForever.OpenHub("SnackBar")
  elseif cmd == "lock" or cmd == "unlock" then App.SetLocked(cmd == "lock")
  elseif cmd == "one" or cmd == "stacked" then App.SetSetting("layout", cmd)
  elseif cmd == "reset" then
    local several = App.Bars() > 1
    ns.Strip.ResetPosition()
    if ns.Bar.ResetPosition() then App.Print(several and "The Bars are back at their places." or "The Bar is back at its place.")
    else App.Print(several and "The Bars go back to their places when combat ends." or "The Bar goes back to its place when combat ends.") end
  elseif cmd == "bars" then
    local word = rest:lower()
    local i = ns.Tab.BarsOpen() or App.OnScreen() -- as /snack add: the Setup open in the tab, else the one on screen
    if word == "add" then App.AddBar(i)
    elseif word == "remove" then App.RemoveBar(nil, i)
    else App.Print(App.Bars(i) .. " of " .. Snacks.MAX_BARS .. " Bars. /snack bars add - one more, /snack bars remove - the last one"
      .. " (its Snacks go back to Bar 1).") end
  elseif cmd == "add" then
    if rest ~= "" then App.AddText(rest) else App.Print("/snack add <item link, item ID or name>") end
  elseif cmd == "shop" then App.ShopCommand(rest)
  elseif cmd == "missing" then
    if App.ShopTargets().all then ns.Missing.Open() else App.Print("The Missing window is about what your other characters are to get by mail: none is known yet.") end
  elseif cmd == "use" then
    if rest == "" or rest:lower() == "auto" then
      App.Pin(nil)
      App.Print("Setups are chosen by their Conditions." .. (App.BagMode() and (" " .. RESTING) or ""))
    else
      local found
      for _, s in ipairs(App.Setups()) do if s.name:lower() == rest:lower() then found = s.name end end
      if found and App.Pin(found) then
        App.Print(App.BagMode() and (found .. " is pinned. " .. RESTING) or ("Showing " .. found .. " until /snack use auto."))
      else App.Print("No Setup named '" .. rest .. "'.") end
    end
  elseif cmd == "preset" then
    -- /snack preset <class> <spec> [dungeon]
    local words = {}
    for w in rest:gmatch("%S+") do words[#words + 1] = w end
    local kind = "raid"
    if words[#words] and (words[#words]:lower() == "dungeon" or words[#words]:lower() == "raid") then
      kind = table.remove(words):lower()
    end
    local class = table.remove(words, 1)
    local preset = class and ns.Presets.Find(class, table.concat(words, " "))
    if not preset then
      local names = {}
      for _, p in ipairs(ns.Presets.LIST) do names[#names + 1] = p.class:lower() .. " " .. p.spec:lower() end
      App.Print("/snack preset <class> <spec> [dungeon], e.g. /snack preset shaman enhancement. Presets: "
        .. table.concat(names, ", "))
    elseif not ns.Presets.Items(preset, kind) then
      App.Print("The " .. preset.spec .. " Preset has no " .. kind .. " list.")
    else
      local i = App.ApplyPreset(preset, kind)
      if i and ns.Tab.Select then ns.Tab.Select(i) end
    end
  elseif cmd == "debug" then debugDump()
  else App.Print(HELP) end
end

-- Runs fn(...) with what the pages show read only once: what these App functions
-- returned stays in `read`, which the caller keeps for as long as that may count
-- (the drag of the Hub's corner). Outside of fn they read anew as ever.
do
  local still
  for _, name in ipairs({ "ShoppingRows", "ReagentRows", "BuyClashes", "ShopTargets", "Worth", "BagSnacks", "Cell" }) do
    local get = App[name]
    App[name] = function(...)
      if not still then return get(...) end
      local a, b, c = ...
      local at = still
      for _, key in ipairs({ name, a == nil and "" or a, b == nil and "" or b, c == nil and "" or c }) do
        at[key] = at[key] or {}
        at = at[key]
      end
      if not at.known then at.known, at.first, at.second = true, get(...) end
      return at.first, at.second
    end
  end

  function App.Still(read, fn, ...)
    still = read
    local ok, err = pcall(fn, ...)
    still = nil
    if not ok then error(err, 0) end
  end
end
