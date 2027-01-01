-- SnackBar: the store (pure). Everything SnackBar keeps in SnackBarDB (per
-- account): the Snacks each character tracks, in their order on the Bar; the
-- Learned Buffs (per item, for every character); the settings; each character's Bars and their
-- places. A value that is missing or broken reads as its default.
local _, ns = ...

local Snacks = {}
ns.Snacks = Snacks

Snacks.VERSION = 1
Snacks.MAX = 24 -- Snacks on one Bar of a Setup: two lines (Bag Mode has no limit)
Snacks.MAX_BARS = 4 -- Bars on screen: the first is always there, the others the player adds
Snacks.SETUP_MAX = Snacks.MAX * Snacks.MAX_BARS

-- The Layouts: "one" = One Bar (count and time on each icon), "stacked" =
-- Stacked (the Count Bar with the Timer Bar on top of it).
Snacks.LAYOUTS = { "one", "stacked" }
Snacks.ORIENTATIONS = { "horizontal", "vertical" }
Snacks.GROWS = { "after", "before" } -- where the lines after the first go: below / right of it, or above / left
Snacks.ANCHORS = { "start", "center", "end" } -- the side of the Bar that stays put when it grows or shrinks

-- The settings: their defaults and, for numbers, { min, max, step }.
Snacks.DEFAULTS = {
  layout = "one", orientation = "horizontal",
  anchor = "center", -- left/top ("start"), center or right/bottom ("end"): where the Bar stays when it grows
  grow = "after", -- a second line of Snacks goes below (right of) the first; "before": above (left of) it
  size = 36, gap = 4, scale = 100,
  lowCount = 3, -- a count at or below it is shown as low (0 = never)
  warnSeconds = 120, -- a Buff with this little time left is shown as running out (0 = never)
  shown = true, locked = false, background = true, clickToUse = true, hideEmpty = false,
  hideUsed = false, -- a Snack whose Buff is running is left off the Bar until it runs out (warnSeconds)
  highlightMissing = false, -- a Snack whose Buff is known but not running is marked red
  showOverlap = true, -- a scroll that a class Buff on you (or in the group) replaces is marked
  askReplace = true, -- a weapon Snack asks (Replace popup) before it replaces an enchant on the weapon
  showCooldown = true, -- the item's cooldown as a swipe over its icon, as in the bags
  worthShows = "full", -- the sum the button on a Setup names: "full" (Full buffs) or "wipe" (Per wipe)
  twins = true, -- Twins count as one: a food Snack stands for every food of the very same Well Fed (Gains.Group)
  showReagents = false, -- the Reagent Strip and the Setups' Reagent Bars; off at first: SnackBar is for what one clicks
  reagentsDocked = true, -- where the Reagent Strip starts: beside the first Bar; each Setup has its own (Store:ReagentsDocked)
  ammoUpgrade = false, -- Always upgrade: stronger ammunition sold there takes over from the one bought (Reagents.Upgrade)
  bags = false, -- Bag Mode: the Bar shows every consumable in the bags (Core/Bags.lua), the Setups rest
}
Snacks.RANGES = {
  size = { 24, 56, 2 }, gap = { 0, 12, 1 }, scale = { 50, 200, 10 },
  lowCount = { 0, 20, 1 }, warnSeconds = { 0, 600, 30 },
}
-- The settings a Bar can have for itself, in its Setup's `ownBars`: the first three
-- each in a list of its own by the Bar's number, those marked true together
-- in `looks` ({ [n] = { [key] = value } }). A Bar without its own goes by the
-- common setting. The first three every Bar has for itself: the common ones are
-- those older builds had for all the Bars, no longer shown.
Snacks.BAR_KEYS = { orientation = "directions", anchor = "anchors", grow = "grows",
  layout = true, size = true, gap = true, scale = true, background = true,
  shown = true, hideEmpty = true, hideUsed = true, showCooldown = true, showOverlap = true,
  highlightMissing = true, lowCount = true, warnSeconds = true, clickToUse = true }
Snacks.WORTHS = { "full", "wipe" }
local CHOICES = { layout = Snacks.LAYOUTS, orientation = Snacks.ORIENTATIONS, anchor = Snacks.ANCHORS, grow = Snacks.GROWS,
  worthShows = Snacks.WORTHS }

local function isChoice(key, value)
  for _, v in ipairs(CHOICES[key] or {}) do if v == value then return true end end
  return false
end

-- value fitted into key's range and step, or nil when it is no number.
local function fit(key, value)
  local range = Snacks.RANGES[key]
  value = tonumber(value)
  if not value then return nil end
  local lo, hi, step = range[1], range[2], range[3]
  value = lo + math.floor((value - lo) / step + 0.5) * step
  return math.max(lo, math.min(hi, value))
end

-- value as key can have it (a number fitted into its range), or nil.
local function checked(key, value)
  if CHOICES[key] then return isChoice(key, value) and value or nil end
  if Snacks.RANGES[key] then return fit(key, value) end
  if type(Snacks.DEFAULTS[key]) == "boolean" and type(value) == "boolean" then return value end
end

-- A setting as stored, or its default when the stored one is no valid value.
local function valid(key, value)
  value = checked(key, value)
  if value == nil then return Snacks.DEFAULTS[key] end
  return value
end

local Store = {}
Store.__index = Store

-- The first 0.2.0 kept Everything in my bags per Setup (never released, but
-- tried in game): a Setup that had it on switches the setting on.
local function liftBags(db)
  for _, c in pairs(db.characters) do
    for _, s in ipairs(type(c) == "table" and type(c.setups) == "table" and c.setups or {}) do
      if type(s) == "table" and s.bags ~= nil then
        if s.bags == true then db.settings.bags = true end
        s.bags = nil
      end
    end
  end
end

-- Opens the store on db (SnackBarDB, a table), repairing what is broken.
function Snacks.Open(db)
  db.version = Snacks.VERSION
  if type(db.settings) ~= "table" then db.settings = {} end
  if type(db.characters) ~= "table" then db.characters = {} end
  if type(db.buffs) ~= "table" then db.buffs = {} end
  if type(db.crossedOut) ~= "table" then db.crossedOut = {} end
  liftBags(db)
  -- The places of the shared Bars of older builds are in the Scale of now.
  for _, p in ipairs({ db.position or false, type(db.positions) == "table" and db.positions[2] or false,
    type(db.positions) == "table" and db.positions[3] or false, type(db.positions) == "table" and db.positions[4] or false }) do
    if type(p) == "table" and not p.scale then p.scale = valid("scale", db.settings.scale) end
  end
  return setmetatable({ db = db }, Store)
end

-- The settings, each a valid value (a copy).
function Store:Settings()
  local s = {}
  for key in pairs(Snacks.DEFAULTS) do s[key] = valid(key, self.db.settings[key]) end
  return s
end

-- Sets key to value (fitted into its range); false for an unknown key or an
-- invalid value.
function Store:Set(key, value)
  if Snacks.DEFAULTS[key] == nil then return false end
  if CHOICES[key] and not isChoice(key, value) then return false end
  if Snacks.RANGES[key] then
    value = fit(key, value)
    if not value then return false end
  end
  if type(Snacks.DEFAULTS[key]) == "boolean" and type(value) ~= "boolean" then return false end
  self.db.settings[key] = value
  return true
end

-- One step up (dir 1) or down (dir -1) for a number setting.
function Store:Step(key, dir)
  local range = Snacks.RANGES[key]
  if not range then return false end
  return self:Set(key, valid(key, self.db.settings[key]) + dir * range[3])
end

-- Bag Mode ------------------------------------------------------------------------------

-- Whether the Bar shows every consumable in the bags (the setting `bags`).
function Store:BagMode() return self.db.settings.bags == true end

-- The items the player keeps off the Bar in Bag Mode, for the account:
-- crossedOut = { [itemID] = true }. They stay so whether owned or not.
function Store:IsCrossedOut(id) return self.db.crossedOut[id] == true end

-- Crosses the item out, or brings it back; returns whether it is crossed out now.
function Store:ToggleCrossedOut(id)
  local on = not self:IsCrossedOut(id)
  self.db.crossedOut[id] = on or nil
  return on
end

-- The item IDs crossed out, sorted.
function Store:CrossedOut()
  local list = {}
  for id, on in pairs(self.db.crossedOut) do
    if type(id) == "number" and id > 0 and on == true then list[#list + 1] = id end
  end
  table.sort(list)
  return list
end

-- Setups --------------------------------------------------------------------------------
--
-- Each character has Setups: { name, snacks (item IDs in their order on the
-- Bar), conditions (Core/Conditions.lua), want (its own Wants, see Store:Want) }, in their order of priority. The
-- Layout and direction are the account's, the same for every Setup. The last is the Default Setup
-- ("Default", default = true): it has no Conditions and shows when no other
-- Setup is active. A Setup can be pinned (`pinned` = its name): it then
-- shows whatever holds. A list from before Setups (`snacks` of the
-- character) becomes the Default Setup's.

Snacks.MAX_SETUPS = 8
Snacks.NAME_MAX = 24
Snacks.BAR_NAME_MAX = 16 -- letters: it stands in three short lines beside the Bar's icons

-- The item IDs of a list, valid and each once, at most SETUP_MAX.
local function cleanList(list)
  local clean, seen = {}, {}
  for _, id in ipairs(type(list) == "table" and list or {}) do
    id = tonumber(id)
    if id and id > 0 and not seen[id] and #clean < Snacks.SETUP_MAX then
      seen[id] = true
      clean[#clean + 1] = id
    end
  end
  return clean
end

-- The Bars of a Setup's Snacks as stored: { [itemID] = 2..MAX_BARS }, only
-- for its Snacks (one on Bar 1 has no entry); nil when all are on Bar 1.
local function cleanBars(bars, snacks)
  if type(bars) ~= "table" then return nil end
  local clean
  for _, id in ipairs(snacks) do
    local n = tonumber(bars[id])
    if n and n == math.floor(n) and n >= 2 and n <= Snacks.MAX_BARS then
      clean = clean or {}
      clean[id] = n
    end
  end
  return clean
end

-- The Bars of a Setup: its `ownBars`, with how many (`bars`, missing = 1), their
-- places (`position`, `positions`), names (`barNames`) and what each has of its
-- own (Snacks.BAR_KEYS), and its Reagent Bar (`reagents`, below). Bag Mode has a set too, of one Bar: `ownBars` of the character.
-- Older builds had one set for the character (the same field) and before that one
-- for the account (the same fields in SnackBarDB itself, never written any
-- more): a Setup without its own starts with a copy of the one it was shown with.
--
-- Below, `i` is the Setup: nil is the Default Setup, 0 stands for Bag Mode.
local function copy(t)
  if type(t) ~= "table" then return nil end
  local new = {}
  for k, v in pairs(t) do new[k] = type(v) == "table" and copy(v) or v end
  return new
end

local function copyBars(from)
  return { bars = from.bars, position = copy(from.position), positions = copy(from.positions),
    barNames = copy(from.barNames), directions = copy(from.directions), anchors = copy(from.anchors), grows = copy(from.grows),
    looks = copy(from.looks), reagents = copy(from.reagents) }
end

-- The character's entry with its Setups repaired, created on first write.
local function character(self, name, create)
  if not name then return nil end
  local c = self.db.characters[name]
  if type(c) ~= "table" then
    if not create then return nil end
    c = {}
    self.db.characters[name] = c
  end
  if type(c.setups) ~= "table" then c.setups = {} end
  local setups, default, names = {}, nil, {}
  for _, s in ipairs(c.setups) do
    if type(s) == "table" and type(s.name) == "string" and s.name ~= "" and not names[s.name:lower()] then
      names[s.name:lower()] = true
      s.snacks = cleanList(s.snacks)
      s.bars = cleanBars(s.bars, s.snacks)
      if type(s.conditions) ~= "table" then s.conditions = {} end
      s.layout, s.orientation = nil, nil -- older builds kept a Layout per Setup
      if s.default then
        s.conditions = {}
        default = default or s
      else
        setups[#setups + 1] = s
      end
    end
  end
  if not default then
    default = { name = "Default", default = true, snacks = cleanList(c.snacks), conditions = {} }
    if names.default then default.name = "Default Setup" end
  end
  c.snacks = nil
  setups[#setups + 1] = default -- the Default is always last
  c.setups = setups
  if type(c.pinned) ~= "string" then c.pinned = nil end
  return c
end

-- The Setups of the character (copies; read-only), or the empty Default.
function Store:Setups(name)
  local c = character(self, name, false)
  local list = {}
  for i, s in ipairs(c and c.setups or { { name = "Default", default = true, snacks = {}, conditions = {} } }) do
    local conditions = {}
    for block, cond in pairs(s.conditions or {}) do
      local values = {}
      for j, v in ipairs(type(cond.values) == "table" and cond.values or {}) do values[j] = v end
      conditions[block] = { negated = cond.negated == true, values = values }
    end
    list[i] = { name = s.name, default = s.default == true, snacks = cleanList(s.snacks), conditions = conditions }
  end
  return list
end

-- What the character saved about its Reagents (Core/Reagents.lua), for
-- writing: { [itemID] = { on, showAt, buy, want } }. `on` is from older builds, now
-- each Setup has its own (Store:ReagentsOn). Without create, nil for a character
-- that has none yet.
function Store:Reagents(name, create)
  local c = character(self, name, create)
  if not c then return nil end
  if type(c.reagents) ~= "table" then
    if not create then return nil end
    c.reagents = {}
    c.autoBuyMoved = self.db.settings.autoBuy == true or nil -- nothing of an older build to move
  end
  return c.reagents
end

-- Older builds had one Auto-buy switch for the account (settings.autoBuy), now
-- each Reagent has its own (Reagents.MoveAutoBuy). Whether that is still to be
-- done for the character: the switch was on and its Reagents are from then.
function Store:AutoBuyToMove(name)
  local c = character(self, name, false)
  return c ~= nil and self.db.settings.autoBuy == true and type(c.reagents) == "table" and not c.autoBuyMoved
end

function Store:SetAutoBuyMoved(name)
  local c = character(self, name, false)
  if c then c.autoBuyMoved = true end
end

-- Setup i of the character for writing (nil when there is none).
local function setup(self, name, i)
  local c = character(self, name, true)
  if not c then return nil end
  return c.setups[i or #c.setups], c
end

-- The index of the Default Setup.
function Store:DefaultIndex(name)
  local c = character(self, name, false)
  return c and #c.setups or 1
end

-- The item IDs of Setup i (default: the Default Setup) in their order on the Bar.
function Store:List(name, i)
  local c = character(self, name, false)
  if not c then return {} end
  local s = c.setups[i or #c.setups]
  return s and cleanList(s.snacks) or {}
end

-- How many Snacks each Bar of Setup i holds: { [n] = count }.
function Store:BarCounts(name, i)
  local counts, barOf = {}, self:BarMap(name, i)
  for n = 1, self:Bars(name, i) do counts[n] = 0 end
  for _, id in ipairs(self:List(name, i)) do counts[barOf(id)] = counts[barOf(id)] + 1 end
  return counts
end

-- The first Bar with room for one more, or nil.
local function roomy(counts)
  for n, count in ipairs(counts) do if count < Snacks.MAX then return n end end
end

-- Adds item ID to the end of Setup i, on Bar `bar` (nil: the first with room).
-- Returns true, or false and why not ("tracked", "invalid", "full": that Bar, or
-- without `bar` every one).
function Store:Add(name, id, i, bar)
  id = tonumber(id)
  if not name or not id or id <= 0 then return false, "invalid" end
  local s = setup(self, name, i)
  if not s then return false, "invalid" end
  for _, v in ipairs(s.snacks) do if v == id then return false, "tracked" end end
  local counts = self:BarCounts(name, i)
  if not counts[bar] then bar = roomy(counts) end
  if not bar or counts[bar] >= Snacks.MAX then return false, "full" end
  s.snacks[#s.snacks + 1] = id
  if bar > 1 then
    s.bars = s.bars or {}
    s.bars[id] = bar
  end
  return true
end

function Store:Remove(name, id, i)
  local s = setup(self, name, i)
  if not s then return false end
  for k, v in ipairs(s.snacks) do
    if v == id then
      self:Remember({ setup = s, id = id, at = k, after = s.snacks[k - 1], bar = self:BarOf(name, id, i) })
      table.remove(s.snacks, k)
      if s.bars then s.bars[id] = nil end
      return true
    end
  end
  return false
end

-- Moves item ID one place towards the start (dir -1) or the end (dir 1).
function Store:Move(name, id, dir, i)
  local s = setup(self, name, i)
  if not s then return false end
  for k, v in ipairs(s.snacks) do
    local j = k + dir
    if v == id and s.snacks[j] then
      s.snacks[k], s.snacks[j] = s.snacks[j], s.snacks[k]
      return true
    end
  end
  return false
end

-- Puts item ID where it was dragged to: `gap` is how many Snacks stand above
-- (before) that place, 0 for the start. Returns whether it moved.
function Store:MoveTo(name, id, gap, i)
  local s = setup(self, name, i)
  if not s or type(gap) ~= "number" then return false end
  for k, v in ipairs(s.snacks) do
    if v == id then
      gap = math.max(0, math.min(#s.snacks, math.floor(gap)))
      local to = gap < k and gap + 1 or gap
      if to == k then return false end
      table.insert(s.snacks, to, table.remove(s.snacks, k))
      return true
    end
  end
  return false
end

-- Puts the Snacks of Setup i in order by keyOf(id) -> rank, name: the lower
-- rank first, then by name; those alike keep their order. Returns whether
-- anything moved.
function Store:Sort(name, i, keyOf)
  local s = setup(self, name, i)
  if not s then return false end
  local entries = {}
  for k, id in ipairs(s.snacks) do
    local rank, text = keyOf(id)
    entries[k] = { id = id, at = k, rank = rank, text = text:lower() }
  end
  table.sort(entries, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.text ~= b.text then return a.text < b.text end
    return a.at < b.at
  end)
  local moved = false
  for k, e in ipairs(entries) do
    moved = moved or e.at ~= k
    s.snacks[k] = e.id
  end
  return moved
end

local function nameTaken(c, text, except)
  for k, s in ipairs(c.setups) do
    if k ~= except and s.name:lower() == text:lower() then return true end
  end
  return false
end

-- A new Setup on top of the priority with the Snacks of Setup `from`, their own
-- Wants and no Conditions (so it is not active until it gets one), named
-- "Setup 2" (the next free number) or `title` (NewSetupWith). It has a copy of the
-- Bars of Setup `like` (default: `from`), where a Snack whose Bar is not among
-- them is on the first. Returns its index (1), or nil when there are MAX_SETUPS already.
function Store:NewSetup(name, from, like, title)
  local c = self:Settle(name)
  if not c or #c.setups >= Snacks.MAX_SETUPS then return nil end
  local source = c.setups[from or #c.setups] or {}
  title = title or self:FreeName(name)
  self:NewSetupWith(name, title, source.snacks, like or from, source.bars)
  local new = character(self, name, false).setups[1]
  for id, amount in pairs(type(source.want) == "table" and source.want or {}) do new.want = new.want or {}; new.want[id] = amount end
  return 1
end

-- "Setup 2": the next number that no Setup is named with.
function Store:FreeName(name)
  local c = character(self, name, true)
  local n = #c.setups + 1
  while nameTaken(c, "Setup " .. n) do n = n + 1 end
  return "Setup " .. n
end

-- A new Setup on top of the priority named `title` ("Fury Raid", then
-- "Fury Raid 2" when taken) holding `ids` (each once; bars: their Bars), with no
-- Conditions, and with Bars like those of Setup `like`, and more when its Snacks need them. Returns its index (1), or nil when there
-- are MAX_SETUPS already.
function Store:NewSetupWith(name, title, ids, like, bars)
  local c = self:Settle(name)
  if not c or #c.setups >= Snacks.MAX_SETUPS or type(title) ~= "string" then return nil end
  title = title:sub(1, Snacks.NAME_MAX)
  local final, n = title, 2
  while nameTaken(c, final) do
    local suffix = " " .. n
    final = title:sub(1, Snacks.NAME_MAX - #suffix) .. suffix
    n = n + 1
  end
  local snacks, seen = {}, {}
  for _, id in ipairs(ids or {}) do
    id = tonumber(id)
    if id and id > 0 and not seen[id] and #snacks < Snacks.SETUP_MAX then
      seen[id] = true
      snacks[#snacks + 1] = id
    end
  end
  table.insert(c.setups, 1, { name = final, snacks = snacks, conditions = {}, ownBars = copyBars((c.setups[like or #c.setups] or c).ownBars or c.ownBars or self.db) })
  local new = c.setups[1]
  new.bars = cleanBars(bars, snacks)
  for id, bar in pairs(new.bars or {}) do if bar > self:Bars(name, 1) then new.bars[id] = nil end end
  -- What is too much for its Bar goes to one with room, or a new one.
  local taken, barOf = {}, self:BarMap(name, 1)
  local counts = self:BarCounts(name, 1)
  for _, id in ipairs(snacks) do
    local bar = barOf(id)
    taken[bar] = (taken[bar] or 0) + 1
    if taken[bar] > Snacks.MAX then
      local to = roomy(counts) or self:AddBar(name, 1)
      counts[bar], counts[to] = counts[bar] - 1, (counts[to] or 0) + 1
      new.bars = new.bars or {}
      new.bars[id] = to > 1 and to or nil
    end
  end
  return 1
end

-- Renames Setup i: false for an empty, too long or taken name.
function Store:RenameSetup(name, i, text)
  local s, c = setup(self, name, i)
  if not s or type(text) ~= "string" then return false end
  text = text:match("^%s*(.-)%s*$")
  if text == "" or #text > Snacks.NAME_MAX or nameTaken(c, text, i) then return false end
  if c.pinned == s.name then c.pinned = text end
  s.name = text
  return true
end

-- Deletes Setup i (never the Default).
function Store:DeleteSetup(name, i)
  local s, c = setup(self, name, i)
  if not s or s.default then return false end
  if c.pinned == s.name then c.pinned = nil end
  table.remove(c.setups, i)
  return true
end

-- Moves Setup i one place up (dir -1) or down (dir 1) in the priority; the
-- Default stays last.
function Store:MoveSetup(name, i, dir)
  local s, c = setup(self, name, i)
  local j = i + dir
  if not s or s.default or not c.setups[j] or c.setups[j].default then return false end
  c.setups[i], c.setups[j] = c.setups[j], c.setups[i]
  return true
end

-- Puts Setup i where it was dragged to in the priority: `gap` is how many
-- Setups stand above that place. The Default stays last and does not move.
function Store:MoveSetupTo(name, i, gap)
  local s, c = setup(self, name, i)
  if not s or not i or s.default or type(gap) ~= "number" then return false end
  gap = math.max(0, math.min(#c.setups - 1, math.floor(gap)))
  local to = gap < i and gap + 1 or gap
  if to == i then return false end
  table.insert(c.setups, to, table.remove(c.setups, i))
  return true
end

-- Sets a Building Block of Setup i to "ignore" (no Condition), "is" or
-- "isnot" (its values kept).
function Store:SetBlock(name, i, block, state)
  local s = setup(self, name, i)
  if not s or s.default or not ns.Conditions.BLOCK[block] then return false end
  if state == "ignore" then
    s.conditions[block] = nil
  else
    local cond = s.conditions[block] or { values = {} }
    cond.negated = state == "isnot"
    s.conditions[block] = cond
  end
  return true
end

-- Adds a value to a Condition of Setup i, or takes it away when it is there.
function Store:ToggleValue(name, i, block, value)
  local s = setup(self, name, i)
  local cond = s and s.conditions[block]
  if not cond or type(value) ~= "string" or value == "" then return false end
  if type(cond.values) ~= "table" then cond.values = {} end
  for k, v in ipairs(cond.values) do
    if v:lower() == value:lower() then
      table.remove(cond.values, k)
      return true
    end
  end
  cond.values[#cond.values + 1] = value
  return true
end

-- The pinned Setup's name, or nil (Setups chosen by their Conditions).
function Store:Pinned(name)
  local c = character(self, name, false)
  return c and c.pinned
end

function Store:SetPinned(name, setupName)
  local c = character(self, name, true)
  if not c then return false end
  if setupName ~= nil and not nameTaken(c, setupName) then return false end
  c.pinned = setupName
  return true
end

-- The Snacks of the account's other characters (every Setup, each once,
-- sorted by item ID), to offer in the tab.
function Store:Others(name)
  local list, seen = {}, {}
  for other in pairs(self.db.characters) do
    if other ~= name then
      for _, s in ipairs(self:Setups(other)) do
        for _, id in ipairs(s.snacks) do
          if not seen[id] then seen[id] = true; list[#list + 1] = id end
        end
      end
    end
  end
  table.sort(list)
  return list
end

-- Every item ID that is a Snack of any character, each once.
function Store:EverySnack()
  local list, seen = {}, {}
  for name in pairs(self.db.characters) do
    for _, s in ipairs(type(name) == "string" and self:Setups(name) or {}) do
      for _, id in ipairs(s.snacks) do
        if not seen[id] then seen[id] = true; list[#list + 1] = id end
      end
    end
  end
  return list
end

-- The account's other characters that have a Snack in a Setup, by name.
function Store:OtherCharacters(name)
  local list = {}
  for other in pairs(self.db.characters) do
    if type(other) == "string" and other ~= name then
      for _, s in ipairs(self:Setups(other)) do
        if #s.snacks > 0 then list[#list + 1] = other break end
      end
    end
  end
  table.sort(list)
  return list
end

-- The Want: how many of a Snack the character likes to carry (0 = none set).
-- The character has one for all its Setups (`want`), and a Setup can have its
-- own instead (`want` of the Setup; 0 is one too). Kept when the Snack leaves
-- its Setups.
Snacks.WANT_MAX = 999

local function wantIn(list, id)
  local n = type(list) == "table" and tonumber(list[id])
  return n and math.max(0, math.min(Snacks.WANT_MAX, math.floor(n))) or nil
end

-- The Wants of the Snack in the Setups that hold it: a list of { setup = its
-- name, want, own = true when it is the Setup's own }.
function Store:SetupWants(name, id)
  local c = character(self, name, false)
  local list = {}
  for _, s in ipairs(c and c.setups or {}) do
    for _, v in ipairs(s.snacks) do
      if v == id then
        local own = wantIn(s.want, id)
        list[#list + 1] = { setup = s.name, want = own or wantIn(c.want, id) or 0, own = own ~= nil }
      end
    end
  end
  return list
end

-- The Want in the Setup named `setupName`; without one, for all Setups: the
-- highest of them, as the same items serve each.
function Store:Want(name, id, setupName)
  local c = character(self, name, false)
  local most
  for _, w in ipairs(self:SetupWants(name, id)) do
    if w.setup == setupName then return w.want end
    most = math.max(most or 0, w.want)
  end
  return not setupName and most or wantIn(c and c.want, id) or 0
end

-- Sets the Want of the Setup named `setupName` alone (amount nil: none of its
-- own any more), or without one the same for every Setup.
function Store:SetWant(name, id, amount, setupName)
  local clear = setupName ~= nil and amount == nil
  amount = tonumber(amount)
  local c = type(id) == "number" and (amount or clear) and character(self, name, true)
  if not c then return false end
  amount = amount and math.max(0, math.min(Snacks.WANT_MAX, math.floor(amount)))
  if setupName then
    for _, s in ipairs(c.setups) do
      if s.name == setupName then
        if type(s.want) ~= "table" then s.want = {} end
        s.want[id] = amount
        return true
      end
    end
    return false
  end
  if type(c.want) ~= "table" then c.want = {} end
  c.want[id] = amount > 0 and amount or nil
  for _, s in ipairs(c.setups) do if type(s.want) == "table" then s.want[id] = nil end end
  return true
end

-- Puts Snack `to` in the place of Snack `id`, with its Want: in the Setup
-- named `setupName` alone, or without one in every Setup that holds `id`.
-- Where `to` already is, `id` just leaves and the higher Want counts. False
-- when no Setup holds `id`.
function Store:Swap(name, id, to, setupName)
  local c = type(id) == "number" and type(to) == "number" and id ~= to and character(self, name, false)
  if not c then return false end
  local done = false
  for _, s in ipairs(c.setups) do
    if not setupName or s.name == setupName then
      local at, has
      for k, v in ipairs(s.snacks) do
        if v == id then at = k elseif v == to then has = true end
      end
      if at then
        done = true
        if has then table.remove(s.snacks, at) else s.snacks[at] = to end
        -- It takes the place on screen too: the Bar `id` was on, unless `to` already has one here.
        if s.bars then
          if not has then s.bars[to] = s.bars[id] end
          s.bars[id] = nil
        end
        -- The Want it had here (the Setup's own, or the one for all Setups)
        -- goes along: as the Setup's own when it is for this Setup alone or
        -- one of the two had one here.
        local idOwn, toOwn = wantIn(s.want, id), wantIn(s.want, to)
        local now = idOwn or wantIn(c.want, id) or 0
        if has then now = math.max(now, toOwn or wantIn(c.want, to) or 0) end
        if type(s.want) == "table" then s.want[id] = nil end
        if setupName or idOwn or toOwn then
          if type(s.want) ~= "table" then s.want = {} end
          s.want[to] = now
        end
      end
    end
  end
  if done and not setupName then
    local most = math.max(wantIn(c.want, id) or 0, wantIn(c.want, to) or 0)
    if type(c.want) ~= "table" then c.want = {} end
    c.want[id], c.want[to] = nil, most > 0 and most or nil
  end
  return done
end

-- Whether SnackBar has written its list in Auctionator: one of that name from
-- before is the player's own, not to be replaced.
-- What one of an item cost at the vendor who last sold it, in copper, or nil.
function Store:VendorPrice(id)
  local p = type(self.db.vendorPrices) == "table" and self.db.vendorPrices[id]
  return type(p) == "number" and p > 0 and p or nil
end
function Store:SetVendorPrice(id, price)
  if type(self.db.vendorPrices) ~= "table" then self.db.vendorPrices = {} end
  self.db.vendorPrices[id] = price
end

function Store:WroteList() return self.db.wroteList == true end
function Store:SetWroteList() self.db.wroteList = true end

-- Learned Buffs ------------------------------------------------------------------------

-- The Learned Buff of an item: { spells = { [spellID] = name }, duration }
-- or nil. duration is the full time of its Buff as last seen (nil unknown).
-- What the account learned wins; an item it learned no spell for falls back
-- to the Known Buff shipped with SnackBar (Core/Known.lua), as a copy, and
-- a time the account has not seen yet to the shipped time (Known.Time).
function Store:Learned(id)
  local b = self:Own(id)
  local known = ns.Known and ns.Known.Of(id)
  if b and next(b.spells) ~= nil then
    if b.duration or not (known and known.duration) then return b end
    local copy = { spells = b.spells, duration = known.duration }
    return copy
  end
  if not known then return b end
  if b and b.duration then known.duration = b.duration end
  return known
end

-- What the account itself learned about the item, without the Known Buff.
function Store:Own(id)
  local b = self.db.buffs[id]
  if type(b) ~= "table" then return nil end
  if type(b.spells) ~= "table" then b.spells = {} end
  if type(b.duration) ~= "number" or b.duration <= 0 then b.duration = nil end
  return b
end

-- Remembers that the item gives the Buff spellID (name for the tab).
function Store:Learn(id, spellID, name)
  if type(id) ~= "number" or type(spellID) ~= "number" then return false end
  local b = self:Own(id) or {}
  b.spells = b.spells or {}
  b.spells[spellID] = type(name) == "string" and name or true
  self.db.buffs[id] = b
  return true
end

-- Remembers the full time of the item's Buff, for the Estimate. A short one
-- (eating, SHORT seconds or less) never replaces a long one kept before.
function Store:SetDuration(id, duration)
  if type(id) ~= "number" or type(duration) ~= "number" or duration <= 0 then return end
  local b = self:Own(id) or { spells = {} }
  local short = ns.Buffs and ns.Buffs.SHORT or 60
  if b.duration and b.duration > short and duration <= short then return end
  b.duration = duration
  self.db.buffs[id] = b
end

-- Eating and drinking Auras: never a Snack's Buff.
local EATING_NAMES = { ["Food"] = true, ["Drink"] = true, ["Food & Drink"] = true, ["Refreshment"] = true }

-- Drops what older builds learned by mistake: an eating or drinking Aura
-- ("Food", "Drink"), one of the player's own spells (isPlayerSpell(spellID),
-- e.g. Lightning Shield after a rum) and, where an item learned several
-- Buffs, the ones that are neither "Well Fed" nor named after the item when
-- such a Buff is among them (Ghost Wolf next to the Squid's Well Fed).
-- With isFood(itemID) (true, false or nil = unknown) and wellFed (the
-- client's name of Well Fed, nil unknown): a Buff of an item that is no
-- Food & Drink is kept only when it is named after the item (a potion learns
-- nothing else: Windfury Totem after a Free Action Potion), and a food's
-- only when it is Well Fed or named after the item (a totem dropped while
-- eating). Forever's Well Fed spells (Known.STATS) count as Well Fed in any
-- language. A Buff stored without its name is kept. An item left without a
-- Buff loses its full time too: it was the wrong Buff's. nameOf(itemID) =
-- the item's name or nil. Returns how many were dropped.
function Store:Clean(isPlayerSpell, nameOf, isFood, wellFed)
  local dropped = 0
  for id, b in pairs(self.db.buffs) do
    if type(b) == "table" and type(b.spells) == "table" then
      local droppedBefore = dropped
      for spellID, name in pairs(b.spells) do
        if (type(name) == "string" and EATING_NAMES[name]) or (isPlayerSpell and isPlayerSpell(spellID)) then
          b.spells[spellID] = nil
          dropped = dropped + 1
        end
      end
      local itemName = nameOf and nameOf(id)
      local function good(spellID, name)
        return name == "Well Fed" or name == wellFed or (itemName ~= nil and name == itemName)
          or (ns.Known ~= nil and ns.Known.Stat(spellID) ~= nil)
      end
      local count, hasGood = 0, false
      for spellID, name in pairs(b.spells) do
        count = count + 1
        if good(spellID, name) then hasGood = true end
      end
      -- Only with the item's name: without it a Buff named after the item
      -- (Dragonbreath Chili) could not be told from a wrong one.
      if count > 1 and hasGood and itemName ~= nil then
        for spellID, name in pairs(b.spells) do
          if not good(spellID, name) then b.spells[spellID] = nil; dropped = dropped + 1 end
        end
      end
      local food = isFood and isFood(id)
      if itemName ~= nil and (food == false or (food == true and wellFed ~= nil)) then
        for spellID, name in pairs(b.spells) do
          local keep = type(name) ~= "string" or name == itemName or (food and good(spellID, name))
          if not keep then b.spells[spellID] = nil; dropped = dropped + 1 end
        end
      end
      if dropped > droppedBefore and next(b.spells) == nil then b.duration = nil end
    end
  end
  return dropped
end

-- Whether the account learned a Buff spell for the item itself: only then
-- has Forget something to drop (a Known Buff alone stays).
function Store:CanForget(id)
  local b = self.db.buffs[id]
  return type(b) == "table" and type(b.spells) == "table" and next(b.spells) ~= nil
end

-- Forgets what was learned about the item's Buff (a Known Buff stays).
function Store:Forget(id)
  local had = self.db.buffs[id] ~= nil
  self.db.buffs[id] = nil
  return had
end

-- Position ------------------------------------------------------------------------------

local function readPosition(p)
  if type(p) == "table" and type(p.point) == "string" then
    return { point = p.point, relPoint = type(p.relPoint) == "string" and p.relPoint or p.point,
      x = tonumber(p.x) or 0, y = tonumber(p.y) or 0 }
  end
end

-- Gives every Setup of the character, and Bag Mode, Bars of its own.
function Store:Settle(name)
  local c = character(self, name, true)
  if not c then return end
  if type(c.ownBars) ~= "table" then c.ownBars = copyBars(self.db) end
  for _, s in ipairs(c.setups) do
    if type(s.ownBars) ~= "table" then s.ownBars = copyBars(c.ownBars) end
  end
  return c
end

local function barsOf(self, name, i, write)
  local c
  if write then c = self:Settle(name) else c = character(self, name, false) end
  if not c then return self.db end
  local s = i ~= 0 and c.setups[i or #c.setups] or nil
  return s and type(s.ownBars) == "table" and s.ownBars or type(c.ownBars) == "table" and c.ownBars or self.db
end

-- The same as long as the same Bars show: another Setup has other ones.
function Store:BarsKey(name, i) return barsOf(self, name, i) end

local function savedPlace(own, n)
  if not n or n == 1 then return own.position end
  return type(own.positions) == "table" and own.positions[n] or nil
end

-- What Bar n has of its own for `key` (BAR_KEYS), or nil.
local function ownValue(own, n, key)
  local field = Snacks.BAR_KEYS[key]
  local list = own[field == true and "looks" or field]
  local value
  if type(list) == "table" then value = list[n] end
  if field == true then
    if type(value) ~= "table" then return nil end
    value = value[key]
  end
  return checked(key, value)
end

-- The position of Bar n (default: the first), in its own scale; nil: its
-- default place. The first Bar's is `position`, as before there were several;
-- the others' are `positions[n]`. The Scale may have changed while other Bars
-- showed, so each position keeps the one it was saved
-- in and is turned into the one now.
function Store:Position(name, n, i)
  local saved = savedPlace(barsOf(self, name, i), n)
  local p = readPosition(saved)
  local was, now = p and tonumber(saved.scale), self:BarSetting(name, n or 1, "scale", i)
  if was and was > 0 and was ~= now then p.x, p.y = p.x * was / now, p.y * was / now end
  return p
end

-- How Bar n was laid out when its position was saved: { orientation, grow }.
-- Changed since then while other Bars showed, it is to turn in its place when
-- it shows (UI/Bar.lua).
function Store:PlacedLook(name, n, i)
  local saved = savedPlace(barsOf(self, name, i), n)
  if type(saved) ~= "table" then saved = {} end
  return { orientation = isChoice("orientation", saved.direction) and saved.direction or self:BarSetting(name, n, "orientation", i),
    grow = isChoice("grow", saved.grow) and saved.grow or self:BarSetting(name, n, "grow", i) }
end

function Store:SetPosition(name, point, relPoint, x, y, n, i)
  if not name then return end
  local own = barsOf(self, name, i, true)
  local p = point ~= nil and { point = point, relPoint = relPoint, x = x, y = y, scale = self:BarSetting(name, n or 1, "scale", i),
    direction = self:BarSetting(name, n or 1, "orientation", i), grow = self:BarSetting(name, n or 1, "grow", i) } or nil
  if not n or n == 1 then own.position = p return end
  if type(own.positions) ~= "table" then
    if not p then return end
    own.positions = {}
  end
  own.positions[n] = p
  if next(own.positions) == nil then own.positions = nil end
end

-- The Reagent Bar of a Setup (and of Bag Mode): `reagents` of its `ownBars` =
-- { on = { [itemID] = true / false }, docked (beside the first Bar), position (UIParent
-- units, false: the default place) }. What is missing there is as older builds had
-- it for all Setups, in the character's Reagents and the account's settings:
-- so every Setup starts with what was shown and where. Its look and direction are
-- among those of the Bars, under REAGENT_BAR in place of a number; without its
-- own it looks like the first Bar.
Snacks.REAGENT_BAR = "reagents"

-- Gives { [itemID] = true / false }, nil while nothing was chosen in the Setup.
function Store:ReagentsOn(name, i, write)
  local own = barsOf(self, name, i, write)
  if type(own.reagents) ~= "table" then
    if not write then return nil end
    own.reagents = {}
  end
  if type(own.reagents.on) ~= "table" then
    if not write then return nil end
    own.reagents.on = {}
  end
  return own.reagents.on
end

-- Those of every Setup of the character and of Bag Mode, for writing.
function Store:AllReagentsOn(name)
  local list = {}
  for i = 0, #self:Settle(name).setups do list[#list + 1] = self:ReagentsOn(name, i, true) end
  return list
end

-- Takes a Reagent off the Reagent Bar of Setup i, for Undo.
function Store:RemoveReagent(name, id, i)
  local on = self:ReagentsOn(name, i, true)
  local s = i ~= 0 and setup(self, name, i) or nil
  if s then self:Remember({ setup = s, reagent = id, was = on[id] }) end
  on[id] = false
end

function Store:ReagentsDocked(name, i)
  local r = barsOf(self, name, i).reagents
  if type(r) == "table" and type(r.docked) == "boolean" then return r.docked end
  return valid("reagentsDocked", self.db.settings.reagentsDocked)
end

function Store:SetReagentsDocked(name, on, i)
  if type(on) ~= "boolean" then return false end
  self:ReagentsOn(name, i, true)
  barsOf(self, name, i, true).reagents.docked = on
  return true
end

-- The place of the Reagent Strip while it stands on its own (nil: its default place).
function Store:StripPosition(name, i)
  local r = barsOf(self, name, i).reagents
  if type(r) == "table" and r.position ~= nil then return readPosition(r.position) end
  return readPosition(self.db.reagentsPosition)
end

function Store:SetStripPosition(name, p, i)
  self:ReagentsOn(name, i, true)
  barsOf(self, name, i, true).reagents.position = p and { point = p.point, relPoint = p.relPoint or p.point, x = p.x or 0, y = p.y or 0 } or false
end

-- The settings as they are for the Reagent Bar (a copy), and which are its own. It
-- shows by the common switch: the first Bar alone can be off.
function Store:ReagentSettings(name, i)
  local own, settings, owns = barsOf(self, name, i), self:BarSettings(name, 1, i), {}
  settings.shown = valid("shown", self.db.settings.shown)
  for key in pairs(Snacks.BAR_KEYS) do
    local value = ownValue(own, Snacks.REAGENT_BAR, key)
    if value ~= nil then settings[key], owns[key] = value, true end
  end
  settings.reagentsDocked = self:ReagentsDocked(name, i)
  return settings, owns
end

-- Bars ----------------------------------------------------------------------------------
--
-- A Setup has 1 to MAX_BARS Bars (barsOf); each of its Snacks sits on one:
-- `bars = { [itemID] = n }` of the Setup, no entry = Bar 1. How they look (the
-- settings) is the account's.

function Store:Bars(name, i)
  local n = i ~= 0 and tonumber(barsOf(self, name, i).bars)
  if not n then return 1 end
  return math.max(1, math.min(Snacks.MAX_BARS, math.floor(n)))
end

-- The name the player gave Bar n (`barNames`, beside the positions), or nil.
function Store:BarName(name, n, i)
  local names = barsOf(self, name, i).barNames
  local text = i ~= 0 and type(names) == "table" and names[n]
  return type(text) == "string" and text ~= "" and text or nil
end

-- Names Bar n; an empty text, or "Bar n" itself, takes the name away. False
-- when it is too long or there is no such Bar.
function Store:NameBar(name, n, text, i)
  if not name or type(text) ~= "string" or type(n) ~= "number" or n < 1 or n > self:Bars(name, i) then return false end
  text = text:gsub("|", ""):match("^%s*(.-)%s*$")
  local _, letters = text:gsub("[^\128-\191]", "") -- not the bytes: an umlaut has two
  if letters > Snacks.BAR_NAME_MAX then return false end
  local own = barsOf(self, name, i, true)
  local names = type(own.barNames) == "table" and own.barNames or {}
  names[n] = text ~= "" and text ~= "Bar " .. n and text or nil
  own.barNames = next(names) ~= nil and names or nil
  return true
end

-- A setting as it is for Bar n: its own (BAR_KEYS), else the common one.
function Store:BarSetting(name, n, key, i)
  local value = ownValue(barsOf(self, name, i), n, key)
  if value == nil then return valid(key, self.db.settings[key]) end
  return value
end

-- All settings as they are for Bar n (a copy), and which of them are its own.
function Store:BarSettings(name, n, i)
  local own, settings, owns = barsOf(self, name, i), self:Settings(), {}
  for key in pairs(Snacks.BAR_KEYS) do
    local value = ownValue(own, n, key)
    if value ~= nil then settings[key], owns[key] = value, true end
  end
  return settings, owns
end

-- Gives Bar n its own (nil: the common one counts again).
function Store:SetBarSetting(name, n, key, value, i)
  local field = Snacks.BAR_KEYS[key]
  if not name or not field then return false end
  if value ~= nil then
    value = checked(key, value)
    if value == nil then return false end
  end
  local own = barsOf(self, name, i, true)
  local place = savedPlace(own, n)
  if type(place) == "table" then -- it was saved as the Bar was until now
    local look = self:PlacedLook(name, n, i)
    place.direction, place.grow = look.orientation, look.grow
    place.scale = place.scale or self:BarSetting(name, n, "scale", i)
  end
  if field == true then
    local looks = type(own.looks) == "table" and own.looks or {}
    local look = type(looks[n]) == "table" and looks[n] or {}
    look[key] = value
    looks[n] = next(look) ~= nil and look or nil
    own.looks = next(looks) ~= nil and looks or nil
    return true
  end
  local list = type(own[field]) == "table" and own[field] or {}
  list[n] = value
  own[field] = next(list) ~= nil and list or nil
  return true
end

-- One more Bar, with no Snacks on it, running as the one before it and else by
-- the common settings; returns its
-- number, or nil at MAX_BARS.
function Store:AddBar(name, i)
  local n = self:Bars(name, i)
  if not name or i == 0 or n >= Snacks.MAX_BARS then return nil end
  barsOf(self, name, i, true).bars = n + 1
  for key, field in pairs(Snacks.BAR_KEYS) do
    if field ~= true then self:SetBarSetting(name, n + 1, key, self:BarSetting(name, n, key, i), i) end
  end
  return n + 1
end

-- All that is Bar n's in `own`, and putting it there (record {}: nothing).
local LISTS = { "positions", "barNames", "directions", "anchors", "grows", "looks" }
local function takeBar(own, n)
  local record = {}
  for _, field in ipairs(LISTS) do record[field] = type(own[field]) == "table" and own[field][n] or nil end
  record.positions = savedPlace(own, n)
  return record
end

local function putBar(own, n, record)
  for _, field in ipairs(LISTS) do
    if field == "positions" and n == 1 then own.position = record.positions
    else
      local list = type(own[field]) == "table" and own[field] or {}
      list[n] = record[field]
      own[field] = next(list) ~= nil and list or nil
    end
  end
end

-- Where the Snacks of Bar n would go when it is removed: { [itemID] = Bar } by the
-- numbers of now, and whether that is more than one Bar. The first Bar (of the first the
-- second) takes them while it has room, then the others; nil when all are too full.
function Store:RemovedTo(name, n, i)
  local counts, barOf, to, first, several = self:BarCounts(name, i), self:BarMap(name, i), {}, n == 1 and 2 or 1, false
  counts[n] = Snacks.MAX
  for _, id in ipairs(self:List(name, i)) do
    if barOf(id) == n then
      local bar = (counts[first] or Snacks.MAX) < Snacks.MAX and first or roomy(counts)
      if not bar then return nil end
      to[id], counts[bar], several = bar, counts[bar] + 1, several or bar ~= first
    end
  end
  return to, several
end

-- Removes the Setup's Bar n (default: the last), not the only one. Its Snacks
-- are on Bar 1 (or where it has room: RemovedTo), its name, position and direction are forgotten; the Bars after
-- it move up one number, with all that is theirs (so of the first Bar the
-- Snacks join those of the second, which is Bar 1 then). Returns its number and
-- how many Snacks went to others, or nil when there is only one Bar or no such Bar, with
-- "full" when the others have no room for its Snacks.
function Store:RemoveBar(name, n, i)
  local count = self:Bars(name, i)
  n = n or count
  if not name or count <= 1 or n < 1 or n > count then return nil end
  local to = self:RemovedTo(name, n, i)
  if not to then return nil, "full" end
  local own = barsOf(self, name, i, true)
  local back, s, ids, barOf, bars = 0, setup(self, name, i), {}, self:BarMap(name, i), {}
  for _, id in ipairs(s.snacks) do
    local bar = to[id] or barOf(id)
    bars[id] = bar > n and bar - 1 or bar
    if to[id] then ids[id], back = bars[id], back + 1 end
  end
  self:Remember({ setup = s, removedBar = n, title = self:BarName(name, n, i) or ("Bar " .. n), ids = ids, record = takeBar(own, n) })
  s.bars = cleanBars(bars, s.snacks)
  for k = n, count do putBar(own, k, k < count and takeBar(own, k + 1) or {}) end
  own.bars = count > 2 and count - 1 or nil
  return n, back
end

-- Copying a Bar to another Setup ----------------------------------------------------------

-- Gives Bar n the look in `record` (takeBar) and leaves it where it is: its place keeps
-- how the Bar was laid out there, so it turns in its place when it shows.
local function relook(self, name, n, i, record)
  local own = barsOf(self, name, i, true)
  local place = savedPlace(own, n)
  if type(place) == "table" then
    local look = self:PlacedLook(name, n, i)
    place.direction, place.grow = look.orientation, look.grow
    place.scale = place.scale or self:BarSetting(name, n, "scale", i)
  end
  record = copy(record)
  record.positions = place
  putBar(own, n, record)
end

-- Where a Bar copied to Setup `to` goes: the first Bar there without Snacks, else a new
-- one (true); nil when there are MAX_BARS with Snacks.
function Store:CopyTarget(name, to)
  local counts = self:BarCounts(name, to)
  for n, count in ipairs(counts) do if count == 0 then return n end end
  if #counts < Snacks.MAX_BARS then return #counts + 1, true end
end

-- Copies Bar n of Setup i, with its Snacks, name and own settings, to Setup `to`: onto
-- CopyTarget, or in place of its Bar `into`, whose Snacks then leave that Setup. A Snack
-- the Setup has on another Bar stays there, as each is in a Setup once. Returns
-- the Bar's number there, how many Snacks stayed on others and whether the Bar is new (it has
-- no place yet), or nil and why not ("same", "full", "there": all its Snacks are on others).
function Store:CopyBar(name, n, i, to, into)
  local source, target = i ~= 0 and setup(self, name, i), to ~= 0 and setup(self, name, to)
  if not source or not target or source == target or n < 1 or n > self:Bars(name, i) then return nil, "same" end
  local at, new = self:CopyTarget(name, to)
  if into and into >= 1 and into <= self:Bars(name, to) then at, new = into, false end
  if not at then return nil, "full" end
  local barOf, there = self:BarMap(name, to), {}
  for _, id in ipairs(target.snacks) do there[id] = barOf(id) end
  local copied, stay, mine = {}, 0, self:BarMap(name, i)
  for _, id in ipairs(source.snacks) do
    if mine(id) == n then
      if there[id] and there[id] ~= at then stay = stay + 1 else copied[#copied + 1] = id end
    end
  end
  if stay > 0 and #copied == 0 then return nil, "there" end
  local entry = { setup = target, from = source, copiedBar = at, new = new, ids = {}, out = {}, title = self:BarName(name, n, i) or ("Bar " .. n) }
  local record = takeBar(barsOf(self, name, i, true), n)
  local own = barsOf(self, name, to, true)
  if new then own.bars = at else entry.record = copy(takeBar(own, at)) end
  relook(self, name, at, to, record)
  -- What was on the Bar goes, unless the copy has it too.
  local keep, left = {}, {}
  for _, id in ipairs(copied) do keep[id] = true end
  for k, id in ipairs(target.snacks) do
    if there[id] == at and not keep[id] then entry.out[#entry.out + 1] = { id = id, at = k } else left[#left + 1] = id end
  end
  local bars = {}
  for _, id in ipairs(left) do bars[id] = there[id] end
  for _, id in ipairs(copied) do
    if not there[id] then
      left[#left + 1], bars[id], entry.ids[id] = id, at, true
    end
  end
  target.snacks, target.bars = left, cleanBars(bars, left)
  self:Remember(entry)
  return at, stay, new == true
end

-- Takes a copied Bar back: the Snacks it brought that are still on it go, those it
-- pushed out return, and its look is as before; a new Bar is removed (what was put on it since
-- goes to the others). Returns false when there is no room.
local function undoCopy(self, name, i, entry)
  local s, n, barOf = entry.setup, entry.copiedBar, self:BarMap(name, i)
  local left, bars, count = {}, {}, 0
  for _, id in ipairs(s.snacks) do
    local bar = barOf(id)
    if not (entry.ids[id] and bar == n) then
      left[#left + 1], bars[id] = id, bar
      if bar == n then count = count + 1 end
    end
  end
  local back = {}
  for _, out in ipairs(entry.out) do if not bars[out.id] then back[#back + 1] = out end end
  if count + #back > Snacks.MAX then return false end
  for _, out in ipairs(back) do
    table.insert(left, math.min(out.at, #left + 1), out.id)
    bars[out.id] = n
  end
  local snacks, was = s.snacks, s.bars
  s.snacks, s.bars = left, cleanBars(bars, left)
  if not entry.new then relook(self, name, n, i, entry.record) return true end
  if not self:RemoveBar(name, n, i) then
    s.snacks, s.bars = snacks, was
    return false
  end
  table.remove(self.removed) -- what RemoveBar remembered
  return true
end

-- Gives Setup `to` the Reagent Bar of Setup i: which Reagents it shows (on = { [itemID] =
-- true / false }) and its look. Where it is on screen stays.
function Store:CopyReagents(name, i, to, on)
  local source, target = i ~= 0 and setup(self, name, i), to ~= 0 and setup(self, name, to)
  if not source or not target or source == target then return false end
  local theirs, own = barsOf(self, name, i, true), barsOf(self, name, to, true)
  local function look(of) return type(of.looks) == "table" and copy(of.looks[Snacks.REAGENT_BAR]) or nil end
  self:Remember({ setup = target, from = source, copiedReagents = true, title = "Reagents",
    on = copy(self:ReagentsOn(name, to)) or {}, look = look(own) })
  self:ReagentsOn(name, to, true)
  own.reagents.on = copy(on)
  own.looks = type(own.looks) == "table" and own.looks or {}
  own.looks[Snacks.REAGENT_BAR] = look(theirs)
  return true
end

-- Undo ----------------------------------------------------------------------------------
--
-- The Snacks and Bars removed, the last one at the end, until the UI reloads
-- (not saved). An entry holds its Setup itself, so a new name or place of it does
-- not matter: { setup, id, at, after (the Snack before it), bar } of a Snack,
-- { setup, removedBar = n, title, ids (its Snacks -> the Bar each went to), record (takeBar) } of a Bar,
-- { setup, reagent = id, was } of a Reagent taken off the Reagent Bar,
-- { setup, from (the Setup it was copied from), copiedBar = n, new, ids (the Snacks it
-- brought), out (those it pushed out), record } of a Bar copied to the Setup,
-- { setup, from, copiedReagents, on, look } of its Reagent Bar.

Snacks.MAX_UNDO = 20

function Store:Remember(entry)
  self.removed = self.removed or {}
  table.insert(self.removed, entry)
  if #self.removed > Snacks.MAX_UNDO then table.remove(self.removed, 1) end
end

-- What Undo would bring back in Setup i: its last entry and where that is in
-- the list, or nil, and the Setup it is about: a copy can be undone from the Setup it
-- was taken from too, while nothing later waits in the one it went to. A Snack or
-- Reagent added again meanwhile is passed over.
function Store:Removed(name, i)
  local s = setup(self, name, i)
  if not s then return nil end
  local c, later = character(self, name, false), {}
  for k = #(self.removed or {}), 1, -1 do
    local entry = self.removed[k]
    if entry.from == s and not later[entry.setup] then
      for j, other in ipairs(c.setups) do if other == entry.setup then return entry, k, j end end
    end
    later[entry.setup] = true
    if entry.setup == s then
      local has = false
      for _, id in ipairs(entry.id and s.snacks or {}) do has = has or id == entry.id end
      if entry.reagent then has = (self:ReagentsOn(name, i) or {})[entry.reagent] ~= false end
      if not has then return entry, k, i or #c.setups end
    end
  end
end

-- Brings it back: a Snack to its Bar, behind the Snack it stood behind (its Want
-- was kept all along); a Bar to its number, with its name, place and direction and
-- those of its Snacks that still are where its removal put them. What was
-- changed since stays. Returns the entry, or nil and why not ("nothing", "full").
function Store:Undo(name, i)
  local entry, k, at = self:Removed(name, i)
  if not entry then return nil, "nothing" end
  i = at
  if entry.copiedBar then
    table.remove(self.removed, k)
    if undoCopy(self, name, i, entry) then return entry, entry.new and entry.copiedBar or nil end
    table.insert(self.removed, k, entry)
    return nil, "full"
  end
  if entry.copiedReagents then
    local own = barsOf(self, name, i, true)
    own.reagents.on = entry.on
    if type(own.looks) == "table" then own.looks[Snacks.REAGENT_BAR] = entry.look end
    table.remove(self.removed, k)
    return entry
  end
  local s = entry.setup
  if entry.reagent then
    self:ReagentsOn(name, i, true)[entry.reagent] = entry.was
    table.remove(self.removed, k)
    return entry
  end
  if entry.id then
    if (self:BarCounts(name, i)[entry.bar] or self:BarCounts(name, i)[1]) >= Snacks.MAX then return nil, "full" end
    local at = math.min(entry.at, #s.snacks + 1)
    for j, id in ipairs(s.snacks) do if id == entry.after then at = j + 1 end end
    table.insert(s.snacks, at, entry.id)
    table.remove(self.removed, k)
    if entry.bar > 1 then self:SetBarOf(name, entry.id, entry.bar, i) end
    return entry
  end
  local count, n = self:Bars(name, i), entry.removedBar
  if count >= Snacks.MAX_BARS then return nil, "full" end
  n = math.min(n, count + 1)
  local own = barsOf(self, name, i, true)
  local back = {}
  for id, bar in pairs(entry.ids) do back[id] = self:BarOf(name, id, i) == bar or nil end
  local bars = {}
  for _, id in ipairs(s.snacks) do
    local bar = self:BarOf(name, id, i)
    bars[id] = back[id] and n or bar >= n and bar + 1 or bar
  end
  for j = count, n, -1 do putBar(own, j + 1, takeBar(own, j)) end
  putBar(own, n, entry.record)
  own.bars = count + 1
  s.bars = cleanBars(bars, s.snacks)
  table.remove(self.removed, k)
  return entry, n
end

-- BarOf of Setup i as a function, for many Snacks at once.
function Store:BarMap(name, i)
  local c = character(self, name, false)
  local s, count = c and c.setups[i or #c.setups], self:Bars(name, i)
  local bars = s and s.bars or {}
  return function(id)
    local n = bars[id]
    return n and n <= count and n or 1
  end
end

-- The Bar the Snack of Setup i (default: the Default Setup) sits on: 1 unless
-- it was put on another Bar that still exists.
function Store:BarOf(name, id, i)
  local c = character(self, name, false)
  local s = c and c.setups[i or #c.setups]
  local n = s and s.bars and s.bars[id]
  return n and n <= self:Bars(name, i) and n or 1
end

-- Puts the Snack of Setup i on Bar n. False when the Setup does not hold it,
-- there is no such Bar or it is there already, with "full" when that Bar has no room.
function Store:SetBarOf(name, id, n, i)
  local s = setup(self, name, i)
  if not s or type(n) ~= "number" or n ~= math.floor(n) or n < 1 or n > self:Bars(name, i) then return false end
  local held = false
  for _, v in ipairs(s.snacks) do held = held or v == id end
  if not held or self:BarOf(name, id, i) == n then return false end
  if self:BarCounts(name, i)[n] >= Snacks.MAX then return false, "full" end
  if n == 1 then
    s.bars[id] = nil
    if next(s.bars) == nil then s.bars = nil end
  else
    s.bars = s.bars or {}
    s.bars[id] = n
  end
  return true
end

-- The Replace popup's position (UIParent units, it has no scale of its
-- own); nil: its default place.
function Store:ReplacePosition() return readPosition(self.db.replacePosition) end

function Store:SetReplacePosition(point, relPoint, x, y)
  if point == nil then self.db.replacePosition = nil return end
  self.db.replacePosition = { point = point, relPoint = relPoint or point, x = x or 0, y = y or 0 }
end

-- The Missing window's position (UIParent units); nil: its default place.
function Store:MissingPosition() return readPosition(self.db.missingPosition) end

function Store:SetMissingPosition(point, relPoint, x, y)
  if point == nil then self.db.missingPosition = nil return end
  self.db.missingPosition = { point = point, relPoint = relPoint or point, x = x or 0, y = y or 0 }
end
