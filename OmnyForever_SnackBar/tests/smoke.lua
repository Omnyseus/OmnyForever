-- Smoke test: loads the Core and SnackBar in TOC order against a stubbed WoW
-- API and plays an evening: login with nothing tracked (no Bar), a flask and
-- a food added from the tab's bag list, drinking the flask (its Buff shows
-- with its time), eating (the eating Aura, then Well Fed learned and shown),
-- a Buff running out, combat with hidden Auras (a potion used meanwhile gets
-- an Estimate from the full time seen before; a layout change waits for the
-- end of combat), the Stacked Layout with its Timer Bar, vertical, Hide
-- empty, moving and removing Snacks, Forget, dragging an item onto the tab,
-- the Minimap Button tooltip, /snack commands and /snack debug, a reload
-- that keeps everything. Catches wiring errors the pure tests cannot see.
-- Run from the Module folder: luajit tests/smoke.lua
local chat = {}
local function say(line) chat[#chat + 1] = line end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) say(m) end }
_G.print = function(...) say(table.concat({ ... }, " ")) end
_G.SlashCmdList = {}

local clock = 1000
_G.GetTime = function() return clock end
_G.GetServerTime = function() return 1700000000 + clock end
_G.time = _G.GetServerTime
_G.date = function() return "21:00" end

-- Secret values: reading them as a string or comparing them errors.
local SECRET = setmetatable({}, {
  __tostring = function() error("attempt to read a secret value") end,
  __concat = function() error("attempt to concatenate a secret value") end,
  __eq = function() error("attempt to compare a secret value") end,
  __index = function() error("attempt to index a secret value") end,
})
_G.issecretvalue = function(v) return rawequal(v, SECRET) end

-- Events this client knows: ITEM_DATA_LOAD_RESULT is missing on purpose.
local KNOWN_EVENTS = { DISPLAY_SIZE_CHANGED = true, UI_SCALE_CHANGED = true, PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true }
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "UNIT_AURA", "BAG_UPDATE_DELAYED",
  "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UNIT_SPELLCAST_SUCCEEDED", "GET_ITEM_INFO_RECEIVED", "SPELL_DATA_LOAD_RESULT",
  "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "GROUP_ROSTER_UPDATE", "PLAYER_UPDATE_RESTING",
  "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "UNIT_INVENTORY_CHANGED", "REPLACE_ENCHANT",
  "SPELLS_CHANGED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "AUCTION_HOUSE_SHOW", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_SEND_INFO_UPDATE" }) do
  KNOWN_EVENTS[e] = true
end
KNOWN_EVENTS.GLOBAL_MOUSE_DOWN = true

-- Widgets ---------------------------------------------------------------------------

local inCombat = false
local widgets = {}
local Widget = {}
local function newWidget(kind, parent, name, template)
  local w = { kind = kind, parent = parent, name = name, template = template, shown = true, scripts = {}, events = {},
    attributes = {} }
  widgets[#widgets + 1] = w
  return setmetatable(w, { __index = function(_, k)
    if Widget[k] then return Widget[k] end
    if type(k) == "string" and k:match("^%u") then return function() end end
  end })
end
-- A secure frame (or a frame holding one) must not change in combat.
local function secure(w)
  if w.template == "SecureActionButtonTemplate" then return true end
  for _, c in ipairs(widgets) do
    if c.parent == w and c.template == "SecureActionButtonTemplate" then return true end
  end
end
local function guard(w, what)
  if inCombat and secure(w) then error("ADDON_ACTION_BLOCKED: " .. what .. " on a secure frame in combat", 3) end
end
function Widget:RegisterEvent(event)
  if not KNOWN_EVENTS[event] then error("Attempt to register unknown event \"" .. event .. "\"") end
  self.events[event] = true
end
function Widget:RegisterUnitEvent(event, unit)
  if unit ~= "player" then error("unexpected unit") end
  self:RegisterEvent(event)
end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:GetScript(name) return self.scripts[name] end
local function inside(w, root)
  repeat w = w.parent until w == nil or w == root
  return w == root
end
function Widget:Show()
  if self.shown then return end
  guard(self, "Show")
  self.shown = true
  if self.scripts.OnShow then self.scripts.OnShow(self) end
  if not self:IsVisible() then return end
  for _, w in ipairs(widgets) do
    if w.scripts.OnShow and inside(w, self) and w:IsVisible() then w.scripts.OnShow(w) end
  end
end
function Widget:Hide()
  if not self.shown then return end
  guard(self, "Hide")
  self.shown = false
  if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Widget:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Widget:IsShown() return self.shown end
function Widget:IsVisible() return self.shown and (self.parent == nil or self.parent:IsVisible()) end
function Widget:SetSize(w, h) guard(self, "SetSize"); self.sizeW, self.sizeH = w, h end
function Widget:SetWidth(w) self.sizeW = w end
function Widget:SetHeight(h) self.sizeH = h end
function Widget:GetWidth() return self.sizeW or 0 end
function Widget:GetHeight() return self.sizeH or 0 end
function Widget:SetScale(s) guard(self, "SetScale"); self.scale = s end
function Widget:SetAlpha(a) self.alpha = a end
function Widget:SetText(text) self.text = text end
function Widget:GetText() return self.text end
function Widget:SetTexture(t) self.texture = t end
function Widget:SetDesaturated(d) self.desaturated = d end
function Widget:SetTextColor(r, g, b) self.color = { r, g, b } end
function Widget:SetPoint(...) guard(self, "SetPoint"); self.point = { ... } end
function Widget:ClearAllPoints() self.point = nil end
function Widget:SetAllPoints(other) self.allPoints = other end
function Widget:GetPoint() if self.point then return unpack(self.point) end end
function Widget:SetParent(p) self.parent = p end
function Widget:SetHitRectInsets(l, r, t, b) self.hit = { l, r, t, b } end
function Widget:SetFrameLevel(level) self.level = level end
function Widget:GetFrameLevel() return self.level or self.parent and self.parent:GetFrameLevel() + 1 or 1 end
-- A Cooldown frame: whether the game's countdown numbers are switched off on it.
function Widget:SetHideCountdownNumbers(hide) self.hidesNumbers = hide end
-- Where a frame is on screen: only when a test gave it a box.
function Widget:GetLeft() return self.box and self.box[1] end
function Widget:GetRight() return self.box and self.box[2] end
function Widget:GetTop() return self.box and self.box[3] end
function Widget:GetBottom() return self.box and self.box[4] end
function Widget:StartMoving() guard(self, "StartMoving"); self.moving = true end
function Widget:StopMovingOrSizing() self.moving = false end
function Widget:SetAttribute(k, v) guard(self, "SetAttribute"); self.attributes[k] = v end
function Widget:GetAttribute(k) return self.attributes[k] end
function Widget:CreateTexture() return newWidget("Texture", self) end
function Widget:CreateFontString() return newWidget("FontString", self) end
_G.UIParent = newWidget("Frame")
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent, template)
  local w = newWidget(kind, parent, name, template)
  if name then _G[name] = w end
  return w
end
_G.UISpecialFrames, _G.tinsert = {}, table.insert
local tooltip = {}
_G.GameTooltip = {
  SetOwner = function() tooltip = {} end, AddLine = function(_, text) tooltip[#tooltip + 1] = text end,
  AddDoubleLine = function(_, left, right) tooltip[#tooltip + 1] = left .. " | " .. right end,
  Show = function() end, Hide = function() tooltip = {} end,
  ClearAllPoints = function() end, SetPoint = function() end,
}
local timers = {}
local CLOCK_TIMER = { After = function(seconds, fn) timers[#timers + 1] = { at = clock + seconds, fn = fn } end }
_G.C_Timer = CLOCK_TIMER
_G.C_AddOns = {
  GetNumAddOns = function() return 0 end,
  GetAddOnInfo = function() end, IsAddOnLoaded = function() end, GetAddOnDependencies = function() end,
}
_G.InCombatLockdown = function() return inCombat end
-- Hooking the chat's functions taints the chat edit box on Forever.
_G.ChatEdit_InsertLink = function() end
local chatHooked = false
_G.hooksecurefunc = function(a, b)
  local name = type(a) == "string" and a or b
  if type(name) == "string" and name:match("^ChatEdit") then chatHooked = true end
end
local function fireEvent(event, ...)
  for _, f in ipairs(widgets) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end

-- The world ----------------------------------------------------------------------------

_G.UnitName = function(unit) if unit == "player" then return "Omny", "Bonk" end end

-- Where the player is: GetInstanceInfo's type, the zone and subzone, the group, resting, the sets worn.
local where = { type = "none", zone = "Stormwind City", sub = "Trade District", raid = false, group = false, rest = true }
local sets = { { id = 1, name = "Tank", equipped = false }, { id = 2, name = "Fishing", equipped = false } }
_G.GetInstanceInfo = function() return where.zone, where.type, 0, "", 5, 0, false, 0 end
_G.GetRealZoneText = function() return where.zone end
_G.GetSubZoneText = function() return where.sub end
_G.IsInRaid = function() return where.raid end
_G.IsInGroup = function() return where.group or where.raid end
_G.IsResting = function() return where.rest end
_G.C_SpecializationInfo = { GetActiveSpecGroup = function() return where.spec or 1 end }
-- The classes: you and party1..4.
local classes = { player = "WARRIOR" }
_G.UnitClass = function(unit) local c = classes[unit]; if c then return c:lower(), c end end
_G.UnitIsUnit = function(a, b) return a == b end
local SPELL_TEXTS = { [17538] = "Increases Agility by 25 and chance to get a critical hit by 2%. Lasts for 30 min.", [24363] = "" }
local spellsAsked = {}
_G.C_Spell = {
  GetSpellName = function(id) return ({ [1243] = "Power Word: Fortitude" })[id] end,
  GetSpellDescription = function(id) return SPELL_TEXTS[id] end,
  RequestLoadSpellData = function(id) spellsAsked[id] = (spellsAsked[id] or 0) + 1 end,
}
_G.C_EquipmentSet = {
  GetEquipmentSetIDs = function() local ids = {} for i, s in ipairs(sets) do ids[i] = s.id end return ids end,
  GetEquipmentSetInfo = function(id)
    for _, s in ipairs(sets) do if s.id == id then return s.name, 0, s.id, s.equipped end end
  end,
}

local FLASK, FOOD, POTION, BREAD, HEARTH = 13510, 12210, 13444, 4540, 6948
local ITEMS = {
  [FLASK] = { name = "Flask of the Titans", spell = 17626, spellName = "Flask of the Titans", class = 0, quality = 1 },
  [FOOD] = { name = "Roast Raptor", sub = 5, spell = 24800, spellName = "Food", class = 0, quality = 1 },
  [POTION] = { name = "Major Mana Potion", spell = 17531, spellName = "Restore Mana", class = 0, quality = 1 },
  [BREAD] = { name = "Tough Hunk of Bread", sub = 5, spell = 433, spellName = "Food", class = 0, quality = 1 },
  [HEARTH] = { name = "Hearthstone", spell = 8690, spellName = "Hearthstone", class = 15, quality = 1 },
  [13452] = { name = "Elixir of the Mongoose", spell = 17538, spellName = "Elixir of the Mongoose", class = 0, quality = 1 },
  [8932] = { name = "Alterac Swiss", sub = 5, spell = 433, spellName = "Food", class = 0, quality = 1 },
  [10307] = { name = "Scroll of Stamina IV", spell = 12178, spellName = "Stamina", class = 0, quality = 1 },
}
local loaded = { [10307] = true, [FLASK] = true, [FOOD] = true, [POTION] = true, [HEARTH] = true, [13452] = true, [8932] = true } -- BREAD loads later
local CHARGES = { [20749] = 5 } -- Brilliant Wizard Oil: 5 uses per item
local bags = { [FLASK] = 3, [FOOD] = 10, [POTION] = 5, [BREAD] = 20, [HEARTH] = 1 }
local inBank = {}
local slots = { HEARTH, FLASK, FOOD, POTION, BREAD }
_G.C_Item = {
  GetItemCount = function(id, bank, uses)
    return ((bags[id] or 0) + (bank and inBank[id] or 0)) * (uses and (CHARGES[id] or 1) or 1)
  end,
  GetItemInfo = function(id)
    if type(id) == "string" then -- by name: only items the client has cached
      for itemID, i in pairs(ITEMS) do
        if i.name == id and loaded[itemID] then return i.name, "|cffffffff|Hitem:" .. itemID .. "::::|h[" .. i.name .. "]|h|r" end
      end
      return nil
    end
    local i = ITEMS[id]
    if not i or not loaded[id] then return nil end
    return i.name, "link", i.quality, 1, i.level or 1, "Consumable", "x", 20, "", "icon" .. id, 0, i.class, i.sub or 0, i.bind or 0
  end,
  GetItemIconByID = function(id) return "icon" .. id end,
  GetItemSpell = function(id) local i = ITEMS[id]; if i then return i.spellName, i.spell end end,
  GetItemInfoInstant = function(id) local i = ITEMS[id]; if i then return id, "", "", "", "icon", i.class, i.sub or 0 end end,
  RequestLoadItemDataByID = function() end,
}
_G.C_Container = {
  GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
  GetContainerItemID = function(bag, slot) if bag == 0 then return slots[slot] end end,
}
local cursor
_G.GetCursorInfo = function() if cursor then return "item", cursor end end
_G.ClearCursor = function() cursor = nil end

-- The player's buffs: { spellId, name, duration, expirationTime, sourceUnit, auraInstanceID }.
local buffs, hidden, nextAura = {}, false, 1
_G.C_UnitAuras = {
  GetAuraDataByIndex = function(unit, i, filter)
    assert(unit == "player" and filter == "HELPFUL")
    local b = buffs[i]
    if not b then return nil end
    if hidden then
      return { spellId = SECRET, name = SECRET, duration = SECRET, expirationTime = SECRET, auraInstanceID = b.auraInstanceID }
    end
    return b
  end,
}
local function addBuff(spellId, name, duration, source)
  buffs[#buffs + 1] = { spellId = spellId, name = name, duration = duration, expirationTime = duration > 0 and clock + duration or 0,
    sourceUnit = source or "player", auraInstanceID = nextAura }
  nextAura = nextAura + 1
  fireEvent("UNIT_AURA", "player", {})
end
local function dropBuff(name)
  for i, b in ipairs(buffs) do if b.name == name then table.remove(buffs, i) break end end
  fireEvent("UNIT_AURA", "player", {})
end
-- Using an item: one fewer in the bags, its spell cast.
local function use(id)
  bags[id] = bags[id] - 1
  fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", hidden and SECRET or ITEMS[id].spell)
  fireEvent("BAG_UPDATE_DELAYED")
end

-- Load ---------------------------------------------------------------------------------

local function loadAddOn(dir, addonName)
  local ns = {}
  for line in io.lines(dir .. addonName .. ".toc") do
    if line:match("%.lua%s*$") then
      assert(loadfile(dir .. (line:gsub("\\", "/"):gsub("%s+$", ""))))(addonName, ns)
    end
  end
  return ns
end
local snackNs -- SnackBar's addon namespace, of the last login
local function login()
  for _, w in ipairs(widgets) do if w ~= UIParent and w ~= Minimap then w.shown = false end end
  widgets = {}
  loadAddOn("../OmnyForever/", "OmnyForever")
  -- The Debug Window's lines go to chat, so the checks below read them there.
  OmnyForever.ShowDebugWindow = function(_, text) for line in text:gmatch("[^\n]+") do _G.print(line) end end
  snackNs = loadAddOn("", "OmnyForever_SnackBar")
  fireEvent("PLAYER_LOGIN")
  fireEvent("PLAYER_ENTERING_WORLD", true, false)
end

local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end

-- The Bars on screen, as saved.
local function own() return snackNs.App.BarsKey() end
-- Turns Bar n of Setup i (nil: on screen) the other way.
local function turnBar(n, i)
  snackNs.App.SetBarSetting(n, "orientation", snackNs.App.BarSettings(n, i).orientation == "vertical" and "horizontal" or "vertical", i)
end
-- Turns every Bar of the character played.
local function turnAll(direction)
  for n = 1, snackNs.App.Bars() do
    if snackNs.App.BarSettings(n).orientation ~= direction then turnBar(n) end
  end
end

-- The Core's layout editor (Edit layout): hidden while a test drives the
-- module's own mover (as with a Core without the editor), then back; or a
-- recording stand-in for the editor tests.
local savedEditor
local function withoutEditor()
  savedEditor = { OmnyForever.OpenEditor, OmnyForever.CloseEditor, OmnyForever.IsEditing }
  OmnyForever.OpenEditor, OmnyForever.CloseEditor, OmnyForever.IsEditing = nil, nil, nil
end
local function restoreEditor()
  OmnyForever.OpenEditor, OmnyForever.CloseEditor, OmnyForever.IsEditing = savedEditor[1], savedEditor[2], savedEditor[3]
end
local editorCalls = {}
local function stubEditor()
  savedEditor = { OmnyForever.OpenEditor, OmnyForever.CloseEditor, OmnyForever.IsEditing }
  local editing = false
  OmnyForever.OpenEditor = function(id) editorCalls[#editorCalls + 1] = "open " .. tostring(id); editing = true end
  OmnyForever.CloseEditor = function(save) editorCalls[#editorCalls + 1] = "close " .. tostring(save); editing = false end
  OmnyForever.IsEditing = function() return editing end
end
local function anchorOf(id)
  if not OmnyForever.GetAnchors then return nil end
  for _, d in ipairs(OmnyForever.GetAnchors()) do if d.id == id then return d end end
  return false
end
local function near(a, b) return type(a) == "number" and math.abs(a - b) < 1e-6 end
local function chatHas(text)
  for _, l in ipairs(chat) do if l:find(text, 1, true) then return true end end
end
local function minimapTooltip()
  OmnyForeverMinimapButton.scripts.OnEnter(OmnyForeverMinimapButton)
  return table.concat(tooltip, " | ")
end
local function visibleText(text)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w:IsVisible() and w.text == text then return true end
  end
end
local function visibleCount(text)
  local n = 0
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w:IsVisible() and w.text == text then n = n + 1 end
  end
  return n
end
local function visibleStart(text)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w:IsVisible() and type(w.text) == "string" and w.text:sub(1, #text) == text then
      return w
    end
  end
end
local function buttons(label)
  local found = {}
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w:IsVisible() and w.label and w.label.text == label then found[#found + 1] = w end
  end
  return found
end
local function click(button) button.scripts.OnClick(button) end
-- The tab's sub-tabs: "Setups", "Reagents", "Shopping" or "Settings".
local function subTab(label) click(buttons(label)[1]) end
-- A group of the settings.
local function settings(group) subTab("Settings"); click(buttons(group)[1]) end
-- The icon of a Snack on the Setups page, how many there are, and the + square of Bar n.
local function tile(id)
  for _, w in ipairs(widgets) do if rawget(w, "snackTile") and w:IsVisible() and w.itemID == id then return w end end
end
local function tileCount()
  local n = 0
  for _, w in ipairs(widgets) do if rawget(w, "snackTile") and w:IsVisible() then n = n + 1 end end
  return n
end
local function plus(n)
  for _, w in ipairs(widgets) do if rawget(w, "plusOf") == (n or 1) and w:IsVisible() then return w end end
end
-- Opens the picker (for Bar n) at a source: "In your bags" or "Common".
local function openPicker(source, n)
  if #buttons("Common") == 0 then click(plus(n)) end
  click(buttons(source or "In your bags")[1])
end
-- Takes a Snack off the Setup shown, by its details.
local function removeSnack(id)
  if #buttons("Remove") > 0 then click(tile(id)) end
  if #buttons("Remove") == 0 then click(tile(id)) end
  click(buttons("Remove")[1])
end
-- The x of each Bar on the Setups page.
local function removeBars()
  local found = {}
  for n = 1, 4 do
    local square = plus(n)
    if square and square.parent.remove:IsShown() then found[#found + 1] = square.parent.remove end
  end
  return found
end
-- Shows what there is enough of on the Shopping page too.
local function unfold()
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w:IsVisible() and w.label and type(w.label.text) == "string" and w.label.text:find("^%+ %d+ you have enough of") then return click(w) end
  end
end
local function chooseShop(...)
  snackNs.Shop.Choose(...)
  unfold()
end
-- An entry of the menu under The Bar shows.
local function barShows(text)
  local Tab = snackNs.Tab
  click(Tab.barButton)
  for _, e in ipairs(Tab.barMenu.entries) do
    if e:IsVisible() and e.text.text == text then return click(e) end
  end
  error("no entry " .. text, 2)
end
-- The row of Setup `name` in the tab's list of Setups.
local function setupRow(name)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w:IsVisible() and rawget(w, "setupIndex") and w.title.text == name then return w end
  end
end
-- The tab's page (it takes the items dragged onto it).
local function tabPage()
  for _, w in ipairs(widgets) do if w.scripts.OnReceiveDrag then return w end end
end
local function wait(seconds)
  clock = clock + seconds
  local due = {}
  for i = #timers, 1, -1 do if timers[i].at <= clock then due[#due + 1] = table.remove(timers, i).fn end end
  for _, fn in ipairs(due) do fn() end
  for _, w in ipairs(widgets) do
    if w.scripts.OnUpdate and w:IsVisible() then w.scripts.OnUpdate(w, seconds) end
  end
end
local bar = function() return OmnyForeverSnackBar end
-- What a right-click opens: its entries by text (those of a submenu too), and `names` in order.
local function menuOf(open)
  local was, list = _G.MenuUtil, { names = {} }
  local function node()
    local n = {}
    local function put(_, text, a, b) list.names[#list.names + 1] = text; list[text] = b or a or true; return node() end
    n.CreateTitle, n.CreateButton, n.CreateRadio = put, put, put
    return n
  end
  _G.MenuUtil = { CreateContextMenu = function(owner, gen) gen(owner, node()) end }
  open()
  _G.MenuUtil = was
  return list
end
local function barButton(i) return _G["OmnyForeverSnackBarButton" .. i] end
-- The bag icons in the tab, by item ID.
local function bagIcon(id)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w:IsVisible() and w.itemID == id and w.holder then return w end
  end
end
-- The Snacks of Setup i (nil: the Default, last).
local function setupOf(i)
  local setups = SnackBarDB.characters["Omny Bonk"].setups
  return setups[i or #setups]
end
local function snacks(i) return setupOf(i).snacks end

io.write("SnackBar smoke\n")

-- Login, nothing tracked ---------------------------------------------------------------------

login()
local registered = OmnyForever.Modules()
check(#registered == 1 and registered[1].key == "SnackBar" and type(registered[1].tab) == "function",
  "SnackBar registers with the Core: key, name, accent, a Module Tab")
check(type(SnackBarDB) == "table" and SnackBarDB.version == 1, "SnackBarDB exists after login, with its format version")
check(bar() and not bar():IsShown(), "with no Snacks there is no Bar on screen")
check(minimapTooltip():find("SnackBar | No Snacks tracked", 1, true), "the Minimap Button tooltip says no Snacks are tracked")

-- The tab: adding Snacks from the bags --------------------------------------------------------

SlashCmdList.SNACKBAR("")
check(OmnyForeverHub:IsShown() and visibleStart("No Snacks yet.") and plus(1), "/snack opens the Hub on the SnackBar tab, empty but for the + square")
check(#buttons("Common") == 0, "the picker is closed at first")
openPicker()
check(bagIcon(FLASK) and bagIcon(FOOD) and bagIcon(POTION) and bagIcon(BREAD) and not bagIcon(HEARTH),
  "the tab lists the consumables in the bags (not the Hearthstone)")
click(bagIcon(FLASK))
click(bagIcon(FOOD))
check(snacks()[1] == FLASK and snacks()[2] == FOOD, "a click on a bag icon adds it as a Snack, in order")
check(bagIcon(FLASK).onSetup and not bagIcon(POTION).onSetup and tile(FLASK) and tile(FLASK).count.text == "3" and tile(FOOD),
  "a tracked Snack is greyed out in the bag list and has an icon with its count")
click(snackNs.Tab.addArea.close)
check(not bagIcon(POTION) and visibleStart("Click a Snack for details"), "the x closes the picker")
click(tile(FLASK))
check(visibleText("Flask of the Titans") and visibleStart("3 in bags, no Buff"), "a click on an icon shows its name and its state")
check(bar():IsShown() and barButton(1):IsShown() and barButton(2):IsShown(), "the Bar shows the two Snacks")
check(barButton(1):GetAttribute("type") == "item" and barButton(1):GetAttribute("item") == "item:" .. FLASK,
  "a click on a Bar icon uses its Snack (secure item button)")
check(barButton(1).count.text == "3" and barButton(2).count.text == "10", "each icon shows its count")
check(not barButton(1).time:IsShown(), "no Buff, no time")

-- Drinking the flask ---------------------------------------------------------------------------

use(FLASK)
addBuff(17626, "Flask of the Titans", 7200)
wait(0.5)
check(barButton(1).count.text == "2" and barButton(1).time:IsShown() and barButton(1).time.text == "1h59",
  "the flask's count drops and its Buff's time shows on the icon")
check(SnackBarDB.buffs[FLASK] and SnackBarDB.buffs[FLASK].duration == 7200, "the full time of its Buff is kept")

-- Eating: the eating Aura, then Well Fed is learned -----------------------------------------------

use(FOOD)
addBuff(24800, "Food", 30)
wait(1)
check(barButton(2).time.text == "0:29", "while eating the eating Aura's time shows")
wait(10)
addBuff(24799, "Well Fed", 900)
check(chatHas("Roast Raptor gives Well Fed: its Buff is shown from now on."), "Well Fed is learned for the food and said")
check(SnackBarDB.buffs[FOOD].spells[24799] == "Well Fed", "the Learned Buff is kept in SnackBarDB")
wait(20)
dropBuff("Food")
wait(0.5)
check(barButton(2).time.text == "14m", "after eating Well Fed's time shows")
click(tile(FOOD))
check(visibleStart("9 in bags, 14 min left (Well Fed)"), "the tab names the Learned Buff")
check(minimapTooltip():find("Roast Raptor: 9 in bags, 14 min left", 1, true), "the Minimap Button tooltip lists the Snacks")

-- Eating again: the 10 s countdown until Well Fed -----------------------------------------------

use(FOOD)
addBuff(24800, "Food", 30)
wait(3)
check(barButton(2).time.text == "eat 7", "eating a food whose Buff is known counts down the seconds still to eat")
check(minimapTooltip():find("Roast Raptor: 8 in bags, eat 7 s more for the Buff", 1, true), "the tooltip says it too")
wait(7)
check(barButton(2).time.text ~= "eat 0" and not barButton(2).time.text:find("^eat"), "after 10 s the countdown ends")
dropBuff("Food")
wait(0.5)

-- Running out ------------------------------------------------------------------------------------

wait(789.5)
check(barButton(2).time.text == "1:19" and barButton(2).time.color[1] > 0.9 and barButton(2).time.color[3] < 0.5,
  "a Buff with less than 2 minutes left turns orange")
wait(80)
dropBuff("Well Fed")
wait(0.5)
check(not barButton(2).time:IsShown(), "an ended Buff leaves the icon")

-- Combat: the Auras are hidden ---------------------------------------------------------------------

SlashCmdList.SNACKBAR("add " .. POTION)
check(snacks()[3] == POTION and barButton(3):IsShown(), "/snack add <item ID> adds a Snack")
-- What the potion's Buff lasts is known from an earlier use.
use(POTION)
addBuff(17531, "Restore Mana", 120)
wait(130)
dropBuff("Restore Mana")
inCombat = true
fireEvent("PLAYER_REGEN_DISABLED")
hidden = true
use(POTION)
addBuff(17531, "Restore Mana", 120)
wait(0.5)
check(barButton(3).count.text == "3" and barButton(3).time.text == "~1:59",
  "in combat a used Snack gets an Estimate from the full time seen before")
SlashCmdList.SNACKBAR("stacked")
wait(0.5)
check(SnackBarDB.settings.layout == "stacked" and not barButton(1).timer:IsShown(),
  "a Layout change in combat waits (no secure frame changes)")
check(barButton(1).time:IsShown() and barButton(3).time.text == "~1:59",
  "meanwhile the Bar keeps drawing the Layout it is in: the times stay on the icons")
SlashCmdList.SNACKBAR("debug")
check(chatHas("Auras = secret") and chatHas("waiting for the end of combat = true"), "/snack debug says the Auras are hidden")
-- Forever hides the Auras out of combat too (a dungeon): eating is estimated.
use(FOOD)
wait(3)
check(barButton(2).time.text == "eat 7", "a food eaten while the Auras are hidden counts down its eating")
wait(8)
check(barButton(2).time.text == "~14m", "then its Buff runs as an Estimate from the end of the eating")
bags[FOOD] = bags[FOOD] + 1
fireEvent("BAG_UPDATE_DELAYED")
inCombat, hidden = false, false
fireEvent("PLAYER_REGEN_ENABLED")
wait(0.5)

-- Stacked ------------------------------------------------------------------------------------------

check(barButton(1).timer:IsShown() and not barButton(1).time:IsShown(), "after combat the Bar is Stacked: a Timer Bar on top")
check(barButton(1).timer.text.text == "1h42" and barButton(3).timer.text.text == "1:47",
  "the Timer Bar shows each Buff's time, read again after combat")
local ip, tp = barButton(1).point, barButton(1).timer.point
check(ip[5] < tp[5], "the timer sits above its icon")
check(barButton(2).timer.text.text == "", "a Snack without Buff has an empty timer")
SlashCmdList.SNACKBAR("")
check(#buttons("Vertical") == 0, "the Bar's settings are not on the Setups sub-tab")
subTab("Settings")
check(visibleCount("On the Bar: |cff2ec4b6Default|r (automatic)") == 1 and #buttons("+ New Setup") == 0,
  "Settings is a sub-tab of its own; the Hub's status says what the Bar shows, once")
check(#buttons("Low count") == 0 and not visibleText("Low count"), "one group of settings shows at a time")
check(#buttons("Vertical") == 0 and #buttons("Left") == 0 and #buttons("Down") == 0 and visibleStart("A Bar can have its own size"), "what each Bar has of its own is not among them, and the page says where it is")
subTab("Setups")
local function turnButton(n)
  for _, w in ipairs(widgets) do if w.turns == n and w:IsVisible() then return w end end
end
turnButton(1).scripts.OnEnter(turnButton(1))
check(tooltip[1] == "Settings of Bar 1" and tooltip[2]:find("^Runs across"), "the small button of a Bar says how it runs")
click(turnButton(1))
check(#buttons("Vertical") == 1 and #buttons("Left") == 1 and #buttons("Down") == 1 and #buttons("Top") == 0, "it opens the Bar's own settings, in words for a Bar that runs across")
click(buttons("Vertical")[1])
check(#buttons("Top") == 1 and #buttons("Bottom") == 1 and #buttons("Left") == 1 and #buttons("Up") == 0, "turned, they are the words for one that runs down")
click(turnButton(1))
check(#buttons("Vertical") == 0, "another click closes them")
subTab("Settings")
check(snackNs.App.BarSettings(1).orientation == "vertical" and SnackBarDB.settings.orientation ~= "vertical" and barButton(1).timer.point[4] < barButton(1).point[4],
  "Down: the Timer Bar sits left of the icons")
click(buttons("One Bar")[1])
check(barButton(1).time:IsShown() and not barButton(1).timer:IsShown(), "One Bar again from the tab")

-- Settings -------------------------------------------------------------------------------------------

local before = SnackBarDB.settings.size or 36
do
  local plus = buttons("+")[1]
  plus.scripts.OnEnter(plus)
  check(tooltip[1] == "Icon size" and tooltip[2] == "How big the icons are.", "a setting's tooltip says what it does")
  plus.scripts.OnLeave(plus)
  check(#tooltip == 0 and not visibleText("Point at a setting"), "it goes with the mouse, and nothing is said at the bottom")
  local line = plus.parent
  line.scripts.OnEnter(line)
  check(tooltip[1] == "Icon size", "the whole line has it")
  line.scripts.OnLeave(line)
end
click(buttons("+")[1])
check(SnackBarDB.settings.size == before + 2 and barButton(1).sizeW == before + 2, "+ makes the icons bigger")
bags[POTION] = 0
fireEvent("BAG_UPDATE_DELAYED")
check(barButton(3).count.text == "0" and barButton(3).icon.desaturated, "none left: the icon turns grey, its count 0")
SnackBarDB.settings.hideEmpty = true
fireEvent("BAG_UPDATE_DELAYED")
check(barButton(3):IsShown(), "Hide empty keeps an empty Snack while its Buff runs")
wait(130)
dropBuff("Restore Mana")
check(not barButton(3):IsShown(), "Hide empty leaves the empty potion off the Bar")
SnackBarDB.settings.hideEmpty = false
fireEvent("BAG_UPDATE_DELAYED")
check(barButton(3):IsShown(), "and brings it back when switched off")
local function onBar(id)
  for i = 1, 12 do
    local b = barButton(i)
    if b and b:IsShown() and b.itemID == id then return true end
  end
  return false
end
local function flaskEndsIn(seconds)
  for _, b in ipairs(buffs) do if b.name == "Flask of the Titans" then b.expirationTime = clock + seconds end end
  fireEvent("UNIT_AURA", "player", {})
end
check(onBar(FLASK), "the flask with its Buff running is on the Bar")
SnackBarDB.settings.hideUsed = true
fireEvent("BAG_UPDATE_DELAYED")
check(not onBar(FLASK) and onBar(POTION), "Hide used leaves the flask off while its Buff runs, keeps the potion")
flaskEndsIn(100)
wait(0.5)
check(onBar(FLASK), "Hide used brings the flask back once its Buff is running out")
-- Its cooldown swipe comes back with it: drawn from the client's cooldown, so a
-- Snack that was off the Bar shows what is left of it.
local cdStart = clock - 30
_G.C_Container.GetItemCooldown = function(id) if id == FLASK then return cdStart, 120, 1 end return 0, 0, 1 end
local swiped = {}
for i = 1, 12 do
  local b = barButton(i)
  if b and b.cooldown then
    b.cooldown.SetCooldown = function(self, start, duration) swiped[self] = { start, duration } end
  end
end
wait(0.5)
local flaskButton, potionButton
for i = 1, 12 do
  local b = barButton(i)
  if b and b:IsShown() and b.itemID == FLASK then flaskButton = b end
  if b and b:IsShown() and b.itemID == POTION then potionButton = b end
end
check(flaskButton and flaskButton.cooldown and flaskButton.cooldown:IsShown()
  and swiped[flaskButton.cooldown] and swiped[flaskButton.cooldown][1] == cdStart
  and swiped[flaskButton.cooldown][2] == 120, "with Hide used, the flask back on the Bar shows the rest of its cooldown swipe")
check(potionButton and not potionButton.cooldown:IsShown(), "a Snack without a cooldown has no swipe")
-- The game's cooldown numbers: allowed on a healing or mana potion only (the
-- client then shows them by its own option "Show Numbers for Cooldowns").
check(potionButton.cooldown.hidesNumbers == false, "a mana potion's button lets the game write its cooldown numbers")
check(flaskButton.cooldown.hidesNumbers == true, "a flask's button keeps the game's cooldown numbers off")
_G.C_Container.GetItemCooldown = function(id) if id == POTION then return cdStart, 120, 1 end return 0, 0, 1 end
wait(0.5)
check(potionButton.cooldown:IsShown() and swiped[potionButton.cooldown][2] == 120 and potionButton.cooldown.hidesNumbers == false,
  "the potion cooldown runs on the mana potion's button, numbers allowed")
do -- the game's option, switched while it runs
  local was, on = _G.GetCVarBool, false
  _G.GetCVarBool = function(name) if name == "countdownForCooldowns" then return on end return was and was(name) end
  wait(0.5)
  check(potionButton.cooldown.hidesNumbers == true and potionButton.cooldown:IsShown(), "the game's option off: the numbers go at once, the swipe stays")
  on = true
  wait(0.5)
  check(potionButton.cooldown.hidesNumbers == false and flaskButton.cooldown.hidesNumbers == true, "on again: they are back, on the potion only")
  _G.GetCVarBool = was
end
_G.C_Container.GetItemCooldown = function(id) if id == FLASK then return cdStart, 120, 1 end return 0, 0, 1 end
wait(0.5)
SnackBarDB.settings.showCooldown = false
wait(0.5)
check(not flaskButton.cooldown:IsShown(), "Show cooldowns off: no swipe")
SnackBarDB.settings.showCooldown = nil
_G.C_Container.GetItemCooldown = nil
-- Nothing left to show: the Bar hides, and still brings the flask back.
flaskEndsIn(5000)
local lockedBefore, foodBefore = SnackBarDB.settings.locked, bags[FOOD]
SnackBarDB.settings.locked, SnackBarDB.settings.hideEmpty, bags[FOOD] = true, true, 0
fireEvent("BAG_UPDATE_DELAYED")
wait(0.5)
flaskEndsIn(220)
wait(0.5)
check(not bar():IsShown(), "every Snack used or empty: the locked Bar hides")
wait(110) -- no event: only the time runs (Running out at 2 min)
check(bar():IsShown() and onBar(FLASK), "and shows again when the flask's Buff runs out")
flaskEndsIn(5000)
SnackBarDB.settings.locked, SnackBarDB.settings.hideEmpty, bags[FOOD] = lockedBefore, false, foodBefore
SnackBarDB.settings.hideUsed = false
fireEvent("BAG_UPDATE_DELAYED")
wait(0.5)
check(onBar(FLASK) and barButton(3):IsShown(), "switched off: every Snack is back")
check(not barButton(2).miss:IsShown(), "missing Buffs are not highlighted by default")
SlashCmdList.SNACKBAR("")
settings("Warnings")
click(buttons("Highlight missing Buffs")[1] or (function()
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and w:IsVisible() and w.label and w.label.text == "Highlight missing Buffs" then return w end
  end
end)())
wait(0.5)
check(SnackBarDB.settings.highlightMissing == true and barButton(2).miss:IsShown() and barButton(3).miss:IsShown()
  and not barButton(1).miss:IsShown(),
  "Highlight missing Buffs marks the food and the potion (no Buff running), not the running flask")
SnackBarDB.settings.highlightMissing = false
wait(0.5)
withoutEditor() -- the Bar's own mover: a Core without the layout editor
snackNs.App.Changed()
SlashCmdList.SNACKBAR("unlock")
check(SnackBarDB.settings.locked == false and visibleText("SnackBar"), "/snack unlock shows the mover")
local mover
for _, w in ipairs(widgets) do if w.scripts.OnDragStart and w.parent == bar() then mover = w end end
inCombat = true
chat = {}
mover.scripts.OnDragStart(mover)
mover.scripts.OnDragStop(mover)
check(not bar().moving and chatHas("cannot be moved in combat"), "in combat the Bar does not move (StartMoving is protected)")
inCombat = false
mover.scripts.OnDragStart(mover)
check(bar().moving, "out of combat it moves")
mover.scripts.OnDragStop(mover)
check(own().position ~= nil, "and its position is kept")
SlashCmdList.SNACKBAR("lock")
check(SnackBarDB.settings.locked == true, "/snack lock locks it")
restoreEditor()
snackNs.App.Changed()

-- The list: move, forget, remove, drag ---------------------------------------------------------------

SlashCmdList.SNACKBAR("")
subTab("Setups")
snackNs.App.MoveTo(POTION, 1)
check(snacks()[2] == POTION and snacks()[3] == FOOD and barButton(2).itemID == POTION, "a Snack moved up is so on the Bar")
do
  local t = tile(FOOD)
  t.scripts.OnEnter(t)
  check(tooltip[1] ~= nil and table.concat(tooltip, " | "):find("in bags", 1, true), "hovering an icon shows its item tooltip and how many there are")
end
snackNs.App.Forget(FOOD)
check(SnackBarDB.buffs[FOOD] == nil or SnackBarDB.buffs[FOOD].spells[24799] == nil, "Forget drops the Learned Buff")
removeSnack(FLASK)
check(snacks()[1] == POTION and #snacks() == 2, "Remove takes a Snack off")
cursor = BREAD
local page = tabPage()
subTab("Settings")
page.scripts.OnReceiveDrag(page)
check(cursor == BREAD and #snacks() == 2, "an item let go over the Settings sub-tab is not added")
subTab("Setups")
page.scripts.OnReceiveDrag(page)
check(snacks()[3] == BREAD and cursor == nil, "an item dragged onto the Setups sub-tab is added")
click(tile(BREAD))
check(visibleText("item " .. BREAD), "an item the client has not loaded yet is listed by its ID")
loaded[BREAD] = true
fireEvent("GET_ITEM_INFO_RECEIVED", BREAD, true)
wait(1)
check(visibleText("Tough Hunk of Bread"), "its name shows once the client has loaded it")

-- Not owned: Common, by name, by link --------------------------------------------------------

openPicker("Common")
check(bagIcon(13452) and not bagIcon(13452).onSetup and bagIcon(FLASK),
  "Common offers well-known consumables")
do
  local grid
  for _, w in ipairs(widgets) do if rawget(w, "scrollBar") then grid = w end end
  tabPage().OmnyResize(838, 489)
  local bar = grid and grid.scrollBar
  check(bar and bar:IsVisible() and bar.thumb.sizeH > 0 and bar.thumb.sizeH < bar.sizeH,
    "the Common list, longer than the grid, shows a scroll bar")
  grid.scripts.OnMouseWheel(grid, -1)
  local y = bar.thumb.point[#bar.thumb.point] -- SetPoint("TOPLEFT", 0, -offset)
  check(y < 0, "the mouse wheel moves its thumb down")
  grid.scripts.OnMouseWheel(grid, 1)
  -- Dragged by its thumb.
  local saved, cursorY = GetCursorPosition, 400
  bar.GetTop = function() return 400 end
  bar.GetEffectiveScale = function() return 1 end
  _G.GetCursorPosition = function() return 0, cursorY end
  bar.scripts.OnMouseDown(bar, "LeftButton")
  cursorY = -9999
  bar.scripts.OnUpdate(bar)
  bar.scripts.OnMouseUp(bar, "LeftButton")
  y = bar.thumb.point[#bar.thumb.point]
  check(-y + bar.thumb.sizeH == bar.sizeH and not bagIcon(FLASK), "dragging the thumb down shows the end of the Common list")
  _G.GetCursorPosition = saved
  -- Searched.
  local box
  for _, w in ipairs(widgets) do if w.kind == "EditBox" and w.itemBox then box = w end end
  local function typed(text)
    box:SetText(text)
    box.scripts.OnTextChanged(box)
  end
  box.scripts.OnEnter(box)
  local tips = table.concat(tooltip, "\n")
  check(tips:find("Search tips", 1, true) and tips:find("str, sta | has both", 1, true) and tips:find("Escape empties", 1, true),
    "hovering the box says how to search")
  for short in tips:match("Short forms: ([^\n]+)"):gmatch("[^%s,]+") do
    check(short == "crit" or snackNs.Common.SHORT[short] ~= nil, "the tips name a short form that exists: " .. short)
  end
  typed("flask")
  check(bagIcon(FLASK) and not bagIcon(13452), "typing a kind leaves only its icons, from the top")
  local before = #snacks()
  box.scripts.OnEnterPressed(box)
  check(#snacks() == before and box.text == "flask", "Enter does not pick one of several")
  typed("agility")
  check(bagIcon(13452) and not bagIcon(FLASK), "a word of the effect finds an item without it in its name")
  ITEMS[20007], loaded[20007] = { name = "Mageblood Elixir", spell = 24363, spellName = "Mana Regeneration", class = 0, sub = 2, quality = 1 }, true
  wait(60) -- the item is asked for again
  typed("mana per 5")
  typed("mp5")
  check(not bagIcon(20007) and spellsAsked[24363] == 1, "an effect the client has not loaded is asked for once")
  SPELL_TEXTS[24363] = "Regenerate 12 mana per 5 sec for 1 hour."
  fireEvent("SPELL_DATA_LOAD_RESULT", 24363, true)
  wait(1)
  check(bagIcon(20007) and not bagIcon(13452), "and found as soon as it is there")
  typed("agility")
  local add = buttons("Add")[1]
  check(add and add.itemID == 13452 and add.holder.icon.texture == "icon13452", "one icon left: Add shows, with its icon")
  typed("flask")
  check(#buttons("Add") == 0, "several left: no Add")
  typed("Alterac Swiss")
  check(buttons("Add")[1] and buttons("Add")[1].itemID == 8932, "a known item's full name shows Add")
  typed("8932")
  check(buttons("Add")[1] and buttons("Add")[1].itemID == 8932, "so does its ID")
  typed("999999")
  check(#buttons("Add") == 0, "an ID the client does not know shows none")
  typed("Major Mana Potion")
  check(#buttons("Add") == 0, "nor does an item on the Setup already")
  do
    local grey = bagIcon(POTION)
    check(grey and grey.onSetup and grey.holder.icon.desaturated and grey.check:IsShown(),
      "an item on the Setup shows greyed out with a check mark")
    local n = #snacks()
    click(grey)
    grey.scripts.OnEnter(grey)
    check(#snacks() == n and table.concat(tooltip, "\n"):find("Already on this Setup.", 1, true), "a click on it adds nothing, and its tooltip says why")
    box.scripts.OnEnterPressed(box)
    check(#snacks() == n, "nor does Enter")
    typed("agility")
    local free
    for _, w in ipairs(widgets) do if w.kind == "Button" and w:IsVisible() and w.itemID == 13452 and w.check then free = w end end
    check(free and not free.onSetup and not free.holder.icon.desaturated and not free.check:IsShown(), "one not on the Setup shows as before")
  end
  typed("")
  check(#buttons("Add") == 0, "nothing typed: no Add")
  typed("zzz")
  check(visibleText("No Common Snack matches. For any other item type its ID or full name."), "a search without a match says so")
  typed("13452")
  check(bagIcon(13452) and not bagIcon(FLASK), "an item ID leaves that item")
  typed("flask")
  box.scripts.OnEscapePressed(box)
  check(box.text == "", "Escape empties the search")
  typed("")
end
click(bagIcon(13452))
local n = #snacks()
check(snacks()[n] == 13452 and tile(13452).count.text == "0" and tile(13452).art.icon.desaturated, "a Snack you do not own is added and shows 0")
local mongoose
for i = 1, 12 do if barButton(i) and barButton(i).itemID == 13452 then mongoose = barButton(i) end end
check(mongoose and mongoose:IsShown() and mongoose.count.text == "0" and mongoose.icon.desaturated,
  "on the Bar it shows with 0 and a grey icon")
local box
for _, w in ipairs(widgets) do if w.kind == "EditBox" and w.itemBox then box = w end end
box:SetText("Alterac Swiss")
box.scripts.OnEnterPressed(box)
check(snacks()[n + 1] == 8932 and box.text == "", "typing a known item's name adds it")
SlashCmdList.SNACKBAR("add |cffffffff|Hitem:13446::::|h[Major Healing Potion]|h|r")
check(snacks()[n + 2] == 13446, "/snack add takes an item link")
do
  local kept = { unpack(snacks()) }
  chat = {}
  click(buttons("By name")[1])
  local same = true
  for i, id in ipairs(kept) do same = same and snacks()[i] == id end
  check(same and table.concat(chat, " "):find("still loading. Try again", 1, true), "no sorting while a name is still loading")
  -- One the client has no name for at all does not stand in the way.
  for _, id in ipairs(kept) do
    if not C_Item.GetItemInfo(id) then fireEvent("GET_ITEM_INFO_RECEIVED", id, false) end
  end
  click(buttons("By name")[1])
  local names, ordered = {}, true
  for i, id in ipairs(snacks()) do
    names[i] = (C_Item.GetItemInfo(id) or ("item " .. id)):lower()
    ordered = ordered and (i == 1 or names[i - 1] <= names[i])
  end
  check(ordered and #names == #kept and barButton(1).itemID == snacks()[1], "By name sorts the Snacks, on the Bar too")
  click(buttons("By kind")[1])
  local ranks = true
  for i = 2, #snacks() do
    local function rank(id) local _, r = snackNs.Bags.KindOf(id, snackNs.Game.ItemClass(id)); return r end
    ranks = ranks and rank(snacks()[i - 1]) <= rank(snacks()[i])
  end
  check(ranks, "By kind sorts them by kind")
  for i, id in ipairs(kept) do snacks()[i] = id end -- back as they were for what follows
end
chat = {}
box:SetText("Nothing Like This")
box.scripts.OnEnterPressed(box)
check(chatHas("No item found for 'Nothing Like This'") and box.text == "Nothing Like This",
  "an unknown name is refused in chat and stays in the box")

-- Setups and their Conditions --------------------------------------------------------------------

-- The item IDs on the Bar, in order.
local function barItems()
  local list = {}
  local i = 1
  while barButton(i) do
    if barButton(i):IsShown() then list[#list + 1] = barButton(i).itemID end
    i = i + 1
  end
  return list
end
local function same(a, b) return table.concat(a, ",") == table.concat(b, ",") end

-- "+ New Setup" and Create, with what the form suggests: a copy of the Setup shown.
local function newSetup()
  click(buttons("+ New Setup")[1])
  click(buttons("Create")[1])
end

SlashCmdList.SNACKBAR("")
local defaultSnacks = #snacks()
newSetup()
check(#SnackBarDB.characters["Omny Bonk"].setups == 2 and setupOf(1).name == "Setup 2" and #snacks(1) == defaultSnacks,
  "+ New Setup makes a Setup on top with the Snacks of the one shown")
check(visibleText("|cffe64c4cNever shows by itself: it has no Conditions yet.|r"),
  "a Setup without Conditions never shows, and the tab says so")
click(buttons("Rename")[1])
local rename
for _, w in ipairs(widgets) do if w.kind == "EditBox" and w:IsVisible() and w.text == "Setup 2" then rename = w end end
rename:SetText("Raid night")
rename.scripts.OnEnterPressed(rename)
rename.scripts.OnEditFocusLost(rename)
check(setupOf(1).name == "Raid night", "Rename names the Setup")
do
  -- The list of Setups: the highlight is the Setup being edited, the tag the one on the Bar.
  local raid, default = setupRow("Raid night"), setupRow("Default")
  check(raid and default and raid.setupIndex == 1 and default.setupIndex == 2 and not setupRow("Setup 2"),
    "the Setups are listed in their order of priority, the Default last")
  check(raid.sel:IsShown() and not default.sel:IsShown(), "the Setup being edited is highlighted")
  check(default.dot:IsShown() and not raid.dot:IsShown(), "the Setup on the Bar has the dot, apart from the highlight")
  check(raid.never:IsShown() and not default.never:IsShown(), "one that never shows by itself is marked")
  raid.scripts.OnEnter(raid)
  check(table.concat(tooltip, " "):find("it has no Conditions", 1, true), "... and its tooltip says why")
  check(snackNs.Tab.barButton.label.text == "Automatic: Default", "The Bar shows names the choice and what it comes to")
  click(default)
  check(snackNs.Tab.Selected() == 2 and default.sel:IsShown() and not raid.sel:IsShown()
    and visibleText("Shows when no other Setup does."), "a click on a row edits that Setup")
  wait(1)
  click(raid)
  check(snackNs.Tab.Selected() == 1 and not default.sel:IsShown() and default.dot:IsShown(),
    "editing another Setup leaves the one on the Bar where it is")
  local function renameBox()
    for _, w in ipairs(widgets) do if w.kind == "EditBox" and w:IsVisible() and w.text == "Raid night" then return w end end
  end
  check(renameBox() == nil, "one click does not rename")
  wait(1)
  click(raid)
  click(raid)
  local box = renameBox()
  check(box ~= nil, "a double click on a row renames")
  box:SetText("Raid nite")
  box.scripts.OnEditFocusLost(box)
  check(not box:IsShown() and setupOf(1).name == "Raid nite", "a click elsewhere keeps the name typed and closes the box")
  click(buttons("Rename")[1])
  box:SetText("Oops")
  box.scripts.OnEscapePressed(box)
  box.scripts.OnEditFocusLost(box)
  check(not box:IsShown() and setupOf(1).name == "Raid nite", "Escape keeps the old name and closes the box")
  box:SetText("Raid night")
  box:Show()
  box.scripts.OnEditFocusLost(box)
  check(setupOf(1).name == "Raid night", "and back to Raid night")

  -- Always, or Automatic.
  barShows("Always Raid night")
  check(SnackBarDB.characters["Omny Bonk"].pinned == "Raid night" and raid.dot:IsShown() and not default.dot:IsShown()
    and not raid.never:IsShown(), "Always puts a Setup on the Bar whatever its Conditions say")
  check(visibleStart("|cff2ec4b6Always on the Bar|r") and snackNs.Tab.barButton.label.text == "Always Raid night"
    and visibleText("On the Bar: |cff2ec4b6Raid night|r (always)"), "the page says so")
  barShows("Automatic, by Conditions")
  check(SnackBarDB.characters["Omny Bonk"].pinned == nil and default.dot:IsShown() and not raid.dot:IsShown(),
    "Automatic lets the Conditions choose again")
end
removeSnack(snacks(1)[1])
check(#snacks(1) == defaultSnacks - 1 and #snacks() == defaultSnacks,
  "its Snacks are its own: removing one leaves the Default alone")
click(buttons("Conditions")[1])
check(visibleStart("Every row that is not on Ignore must hold.") and visibleText("When Raid night shows") and tileCount() == 0,
  "Change shows the Conditions in place of the Snacks")
click(buttons("Is")[2]) -- the second row: Instance Type
check(visibleText("Pick at least one") and not buttons("Raid")[1].mark:IsShown(), "empty condition warns and offers unchecked options")
click(buttons("Raid")[1])
check(buttons("Raid")[1].mark:IsShown() and not visibleText("Pick at least one"), "chosen option is checked and clears warning")
check(setupOf(1).conditions.InstanceType.values[1] == "Raid", "Is and a value make a Condition")
local function rule(text)
  click(buttons("Done")[1])
  local found = visibleText(text) ~= nil
  click(buttons("Conditions")[1])
  return found
end
check(rule("Shows when: Raid"), "the tab shows the Setup's rule")

where.type, where.zone, where.sub, where.raid, where.rest = "raid", "Molten Core", "", true, false
fireEvent("ZONE_CHANGED_NEW_AREA")
check(setupRow("Raid night").dot:IsShown() and same(barItems(), snacks(1)),
  "entering a raid puts the Raid Setup on the Bar")

-- Equipment set, not, AND.
click(buttons("Is")[6]) -- Equipment Set: Is
check(visibleText("Tank") and visibleText("Fishing"), "the editor offers the game's equipment sets")
click(buttons("Tank")[1])
check(same(barItems(), snacks()), "Raid and the Tank set must both hold: without the set the Default shows")
sets[1].equipped = true
fireEvent("EQUIPMENT_SWAP_FINISHED", true, 1)
check(same(barItems(), snacks(1)), "wearing the Tank set brings the Raid Setup back")
click(buttons("Is not")[6])
check(same(barItems(), snacks()) and rule("Shows when: Raid, not set Tank"),
  "Is not turns the Condition round")
click(buttons("Ignore")[6])
check(setupOf(1).conditions.EquipmentSet == nil and same(barItems(), snacks(1)), "Ignore drops it")

-- Talents: the Talents window's Primary / Secondary.
click(buttons("Is")[1])
click(buttons("Secondary")[1])
check(same(barItems(), snacks()) and rule("Shows when: Secondary talents, Raid"),
  "a Setup for the Secondary talents is not on the Bar while the Primary ones are active")
where.spec = 2
fireEvent("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
check(same(barItems(), snacks(1)), "switching the talents puts it on the Bar")
click(buttons("Ignore")[1])
click(buttons("Is")[1])
check(setupOf(1).conditions.Talents.values[1] == "Secondary", "a misclick on Ignore loses nothing")
click(buttons("Ignore")[1])
where.spec = 1
fireEvent("ACTIVE_TALENT_GROUP_CHANGED", 1, 2)

-- Place.
click(buttons("Is")[7])
do
  local picker = SnackBarZonePicker
  check(picker:IsVisible(), "enabling Place opens the shared zone picker")
  picker.search:SetText("Geschmolzener Kern")
  picker.search.scripts.OnTextChanged(picker.search)
  local raid = picker.rows[2]
  check(raid.label.text == "Molten Core", "German search finds the English raid")
  click(raid)
  check(raid.mark:IsShown() and same(barItems(), snacks(1)), "ticking a raid updates the Setup")
  click(picker.addCurrent)
  check(#setupOf(1).conditions.Place.values == 1, "current zone does not duplicate a selection")
  click(raid)
  check(#setupOf(1).conditions.Place.values == 0 and same(barItems(), snacks()), "unticking removes the raid")
  picker.manual:SetText("Booty Bay")
  picker.manual.scripts.OnEnterPressed(picker.manual)
  check(setupOf(1).conditions.Place.values[1] == "Booty Bay", "custom places stay editable")
  click(picker.close)
  local chip
  for _, w in ipairs(widgets) do if w.remove and w:IsVisible() and w.label.text == "\"Booty Bay\"" then chip = w end end
  click(chip.remove)
  check(#setupOf(1).conditions.Place.values == 0, "the chip's x takes the place out")
  click(buttons("+ Choose zones...")[1])
  click(picker.addCurrent)
  check(setupOf(1).conditions.Place.values[1] == "Molten Core" and same(barItems(), snacks(1)), "Add current zone adds it")
  wait(1)
  click(setupRow("Default"))
  check(not picker:IsShown(), "switching Setups closes the zone picker")
  wait(1)
  click(setupRow("Raid night"))
  click(buttons("Conditions")[1])
  click(buttons("Zones...")[1])
  check(picker:IsShown(), "Zones reopens an existing Place selection")
end
click(buttons("Done")[1])
check(not SnackBarZonePicker:IsShown() and #buttons("Is") == 0 and tileCount() > 0, "Done shows the Setup's Snacks again")

-- Combat: the Setup changes after it.
inCombat = true
fireEvent("PLAYER_REGEN_DISABLED")
where.type, where.zone, where.raid = "none", "Burning Steppes", false
fireEvent("ZONE_CHANGED_NEW_AREA")
check(same(barItems(), snacks(1)), "leaving in combat: the Bar keeps its Setup (secure buttons)")
inCombat = false
fireEvent("PLAYER_REGEN_ENABLED")
check(same(barItems(), snacks()), "after combat the Default is on the Bar")

-- Pin, /snack use, priority, delete.
SlashCmdList.SNACKBAR("use raid night")
check(same(barItems(), snacks(1)) and SnackBarDB.characters["Omny Bonk"].pinned == "Raid night",
  "/snack use pins a Setup whatever its Conditions")
SlashCmdList.SNACKBAR("use auto")
check(same(barItems(), snacks()) and SnackBarDB.characters["Omny Bonk"].pinned == nil, "/snack use auto unpins it")
newSetup()
check(setupOf(1).name == "Setup 3" and setupOf(2).name == "Raid night", "another Setup goes on top")
snackNs.App.MoveSetupTo(1, 2)
snackNs.Tab.Select(2)
check(setupOf(1).name == "Raid night" and setupOf(2).name == "Setup 3" and setupOf(3).name == "Default", "moved down it has a lower priority")
click(buttons("Delete")[1])
check(#SnackBarDB.characters["Omny Bonk"].setups == 3 and visibleStart("Delete the Setup \"Setup 3\"?"),
  "Delete asks first, naming the Setup")
click(buttons("Cancel")[1])
check(#SnackBarDB.characters["Omny Bonk"].setups == 3 and not visibleStart("Delete the Setup"), "Cancel keeps it")
click(buttons("Delete")[1])
click(buttons("Delete")[#buttons("Delete")])
check(#SnackBarDB.characters["Omny Bonk"].setups == 2 and not visibleStart("Delete the Setup"),
  "Delete in the question removes the Setup")
-- While the question is open, chat still works: /snack preset puts a Setup on top.
newSetup()
local asked = setupOf(1).name
click(buttons("Delete")[1])
SlashCmdList.SNACKBAR("preset warrior fury")
click(buttons("Delete")[#buttons("Delete")])
check(#SnackBarDB.characters["Omny Bonk"].setups == 3 and setupOf(1).name == "Fury Raid" and setupOf(2).name == "Raid night"
  and asked ~= "Fury Raid", "Delete removes the Setup it asked about, also when another one was added on top meanwhile")
click(setupRow("Fury Raid"))
click(buttons("Delete")[1])
OmnyForeverHub:Hide()
tabPage().scripts.OnHide(tabPage()) -- the client hides the page with the Hub
SlashCmdList.SNACKBAR("")
check(setupRow("Fury Raid") and not visibleStart("Delete the Setup"), "closing the Hub drops the question")
click(setupRow("Fury Raid"))
click(buttons("Delete")[1])
click(buttons("Delete")[#buttons("Delete")])
click(setupRow("Default"))
check(#buttons("Delete") == 0 and #buttons("Conditions") == 0 and visibleText("Shows when no other Setup does."),
  "the Default Setup can be neither deleted nor given Conditions, and the page says when it shows")

-- Scrolls that don't stack with a class Buff.
do
  local SCROLL = 10307
  bags[SCROLL] = 2
  SnackBarDB.settings.highlightMissing = true
  SlashCmdList.SNACKBAR("add " .. SCROLL)
  fireEvent("BAG_UPDATE_DELAYED")
  local function scrollButton()
    for i = 1, 12 do local b = barButton(i); if b and b:IsShown() and b.itemID == SCROLL then return b end end
  end
  check(scrollButton() ~= nil and scrollButton().time:GetText() ~= "class", "a scroll on the Bar, nothing replaces it")
  where.group, classes.party1 = true, "PRIEST"
  fireEvent("GROUP_ROSTER_UPDATE")
  check(scrollButton().time:GetText() == "ask" and not scrollButton().miss:IsShown(),
    "a Priest joins: the Stamina scroll says ask")
  addBuff(10938, "Power Word: Fortitude", 1800, "party1")
  check(scrollButton().time:GetText() == "class", "Fortitude on you (any rank, by name): the scroll is covered")
  scrollButton().scripts.OnEnter(scrollButton())
  check(tooltip[#tooltip] == "Power Word: Fortitude is on you: this does not stack with it.", "its tooltip says why")
  dropBuff("Power Word: Fortitude")
  where.group, classes.party1 = false, nil
  fireEvent("GROUP_ROSTER_UPDATE")
  check(scrollButton().time:GetText() ~= "ask" and scrollButton().time:GetText() ~= "class", "alone again: a plain scroll")
  SnackBarDB.settings.highlightMissing = false
end

-- Reload ---------------------------------------------------------------------------------------------

local saved = SnackBarDB
fireEvent("PLAYER_LOGOUT")
login()
check(SnackBarDB == saved and #snacks() == 7 and #SnackBarDB.characters["Omny Bonk"].setups == 2 and bar():IsShown(), "after a reload the Snacks and the Bar are back")
SlashCmdList.SNACKBAR("debug")
check(chatHas("events the client does not know = ITEM_DATA_LOAD_RESULT"), "/snack debug names events the client lacks")
check(chatHas("1. Major Mana Potion (item 13444)"), "/snack debug lists the Snacks")

-- Anchor: the side that stays put; its labels follow the direction.
do
  SlashCmdList.SNACKBAR("")
  local frame = OmnyForeverSnackBar
  settings("Shape and size")
  turnAll("horizontal")
  local w, h = frame:GetWidth(), frame:GetHeight()
  frame.box = { 100, 100 + w, 500, 500 - h } -- left, right, top, bottom
  snackNs.App.SetBarSetting(1, "anchor", "end")
  local point, rel, relPoint, x, y = frame:GetPoint(1)
  check(own().anchors[1] == "end" and point == "TOPRIGHT" and rel == UIParent and relPoint == "BOTTOMLEFT"
    and x == 100 + w and y == 500, "Anchor Right pins the Bar by its right side where it is")
  check(own().position and own().position.point == "TOPRIGHT", "and keeps it saved")
  snackNs.App.SetBarSetting(1, "grow", "before")
  check(own().grows[1] == "before" and frame:GetPoint(1) == "BOTTOMRIGHT" and select(5, frame:GetPoint(1)) == 500 - h,
    "After 12: Up holds the Bar by its bottom, so a second row goes above the first")
  snackNs.App.SetBarSetting(1, "grow", "after")
  subTab("Setups")
  snackNs.Tab.Select(nil)
  snackNs.Tab.ToggleSetting(1)
  click(buttons("Center")[1])
  settings("Shape and size")
  check(select(1, frame:GetPoint(1)) == "TOP" and select(4, frame:GetPoint(1)) == 100 + w / 2, "Center: by its middle")
  -- Scale: the offsets are in the Bar's own units, so they shrink as it grows
  -- (the place on screen, offset * scale, stays).
  local plus = buttons("+")[3]
  click(plus)
  local _, _, _, sx, sy = frame:GetPoint(1)
  check(SnackBarDB.settings.scale == 110 and math.abs(sx * 1.1 - 100 - w / 2) < 1e-6 and math.abs(sy * 1.1 - 500) < 1e-6
    and math.abs(own().position.x - sx) < 1e-6, "a bigger Scale keeps the Bar in its place on screen (and saves that)")
  click(buttons("-")[3])
  check(SnackBarDB.settings.scale == 100, "Scale back to 100%")
  frame.box = nil
end

-- Presets: in the form of a new Setup, and /snack preset.
do
  local before = #SnackBarDB.characters["Omny Bonk"].setups
  SlashCmdList.SNACKBAR("")
  subTab("Setups")
  click(buttons("+ New Setup")[1])
  local form = snackNs.Tab.newForm
  local function pick(field, text)
    if field then click(field) end
    for _, e in ipairs(form.menu.entries) do
      if e:IsVisible() and e.text:GetText() == text then return click(e) end
    end
    error("no entry " .. text, 2)
  end
  check(form:IsVisible() and form.snacks.text:GetText() == "Copy of Default" and form.bars.text:GetText() == "Default"
    and form.name:GetText():find("^Setup %d$"), "+ New Setup suggests a name and a copy of the Setup shown, its Bars too")
  click(form.snacks)
  check(form.menu.entries[3].text:GetText() == "PRESETS FOR WARRIOR", "the Snacks can be a copy, none, or a Preset of your class")
  pick(nil, "Presets of all classes...")
  check(form.menu.entries[2].text:GetText() == "Warrior", "all classes: they begin with yours")
  pick(nil, "Shaman")
  pick(nil, "Enhancement Dungeon")
  check(form.name:GetText() == "Enhancement Dungeon", "the name suggested goes with the Preset")
  click(buttons("Create")[1])
  local s = setupOf(1)
  check(s.name == "Enhancement Dungeon" and #s.snacks == 6 and #SnackBarDB.characters["Omny Bonk"].setups == before + 1
    and visibleText("Enhancement Dungeon") and not form:IsShown(), "Create starts that Setup and shows it")
  -- A name of its own, no Snacks, the Bars of another Setup.
  snackNs.App.AddBar(2)
  snackNs.App.NameBar(2, "Food", 2)
  snackNs.App.SetBarSetting(2, "grow", "before", 2)
  local like = setupOf(2).name
  click(buttons("+ New Setup")[1])
  form.name:SetText("Healing")
  form.name.scripts.OnTextChanged(form.name, true)
  pick(form.snacks, "None yet")
  pick(form.bars, like)
  check(form.name:GetText() == "Healing", "a name typed stays")
  click(buttons("Create")[1])
  check(setupOf(1).name == "Healing" and #setupOf(1).snacks == 0 and snackNs.App.Bars(1) == 2 and snackNs.App.BarName(2, 1) == "Food"
    and snackNs.App.BarSettings(2, 1).grow == "before" and setupOf(1).ownBars ~= setupOf(3).ownBars, "none, with a copy of the Bars of another Setup")
  snackNs.App.DeleteSetup(1)
  snackNs.App.RemoveBar(2, 2)
  click(buttons("+ New Setup")[1])
  click(buttons("+ New Setup")[1])
  check(not form:IsShown(), "another click on + New Setup closes the form")
  SlashCmdList.SNACKBAR("preset warrior fury")
  check(setupOf(1).name == "Fury Raid" and #setupOf(1).snacks == 12, "/snack preset warrior fury does the same")
  SlashCmdList.SNACKBAR("preset mage frost dungeon")
  check(setupOf(1).name == "Frost Dungeon", "/snack preset mage frost dungeon: every spec has a Dungeon list")
end

-- /snack add while the Hub is closed: into the Setup on the Bar, not the one
-- the tab showed last. An item the client does not know is asked for once,
-- not on every update.
do
  local function has(list, id) for _, x in ipairs(list) do if x == id then return true end end end
  SlashCmdList.SNACKBAR("")
  check(setupOf(1).name == "Frost Dungeon", "the tab shows the Frost Dungeon Setup")
  OmnyForeverHub:Hide()
  local asked, getInfo = 0, C_Item.GetItemInfo
  C_Item.GetItemInfo = function(id) if id == 999999 then asked = asked + 1 end return getInfo(id) end
  SlashCmdList.SNACKBAR("add 999999")
  check(has(snacks(), 999999) and not has(snacks(1), 999999), "/snack add with the Hub closed adds to the Setup on the Bar")
  fireEvent("GET_ITEM_INFO_RECEIVED", 999999, false)
  local before = asked
  for _ = 1, 5 do fireEvent("BAG_UPDATE_DELAYED") end
  wait(3)
  check(asked == before, "an item the client says does not exist is not asked for again and again")
  C_Item.GetItemInfo = getInfo
end

-- Reset position in combat: the Bar goes back when combat ends.
do
  local frame = OmnyForeverSnackBar
  frame:ClearAllPoints()
  frame:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 50, 60)
  own().position = { point = "LEFT", relPoint = "BOTTOMLEFT", x = 50, y = 60 }
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  SlashCmdList.SNACKBAR("reset")
  check(chatHas("goes back to its place when combat ends") and select(4, frame:GetPoint(1)) == 50,
    "/snack reset in combat says the Bar moves after combat")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  local point, _, _, x, y = frame:GetPoint(1)
  check(point == "TOP" and x == 0 and y == -180 + (SnackBarDB.settings.size + 8) / 2 and own().position == nil, "and after combat it is back")
end

-- Learning without the Bar: a food in the bags that no Setup has learns its Buff too.
do
  local CHEESE = 99123
  ITEMS[CHEESE] = { name = "Smoked Cheese", sub = 5, spell = 435, spellName = "Food", class = 0, quality = 1 }
  loaded[CHEESE] = true
  bags[CHEESE] = 5
  slots[#slots + 1] = CHEESE
  local SWISS = 99124 -- another food casting the same spell, not eaten
  ITEMS[SWISS] = { name = "Old Swiss", sub = 5, spell = 435, spellName = "Food", class = 0, quality = 1 }
  loaded[SWISS] = true
  bags[SWISS] = 3
  slots[#slots + 1] = SWISS
  hidden = false
  fireEvent("BAG_UPDATE_DELAYED")
  local onBar = false
  for _, x in ipairs(snacks()) do if x == CHEESE then onBar = true end end
  check(not onBar, "the cheese is in the bags but on no Setup")
  use(CHEESE)
  addBuff(435, "Food", 30)
  wait(11)
  addBuff(19705, "Well Fed", 900)
  check(SnackBarDB.buffs[CHEESE] and SnackBarDB.buffs[CHEESE].spells[19705] == "Well Fed",
    "a food eaten from the bags, not on the Bar, learns its Well Fed")
  check(not chatHas("Smoked Cheese gives"), "and learns it quietly: it is on no Setup")
  check(not (SnackBarDB.buffs[SWISS] and next(SnackBarDB.buffs[SWISS].spells)), "a food of the same spell left in the bags learns nothing")
end


-- Weapon Snacks: a sharpening stone goes on the main hand, then the off hand;
-- with both enchanted a click asks first (the Replace popup).
do
  local STONE, SWORD, SWORD2, MACE = 12404, 90001, 90002, 90003
  ITEMS[STONE] = { name = "Dense Sharpening Stone", spell = 16138, spellName = "Sharpen Blade V", class = 0, quality = 1 }
  ITEMS[SWORD] = { name = "Sword", class = 2, sub = 7, quality = 3 }
  ITEMS[SWORD2] = { name = "Other Sword", class = 2, sub = 7, quality = 3 }
  ITEMS[MACE] = { name = "Mace", class = 2, sub = 4, quality = 3 }
  loaded[STONE] = true
  bags[STONE] = 8
  local equipped = { [16] = SWORD, [17] = SWORD2 }
  local enchants = {} -- slot -> { id, expires }
  _G.GetInventoryItemID = function(unit, slot) assert(unit == "player"); return equipped[slot] end
  _G.C_PaperDollInfo = { GetTemporaryEnchantmentInfo = function(slot)
    local e = enchants[slot]
    if e and e.expires > clock then
      return { enchantID = e.id, remainingTimeMs = (e.expires - clock) * 1000, chargesRemaining = 0, hasExpirationTime = true }
    end
  end }
  _G.C_TooltipInfo = { GetInventoryItem = function(_, slot)
    local e = enchants[slot]
    return { lines = { { leftText = "Sword" }, e and { leftText = "Sharpened +8 (" .. math.floor((e.expires - clock) / 60) .. " min)" } or nil } }
  end }
  local accepted, dialogHidden = 0, 0
  C_Item.ReplaceEnchant = function() accepted = accepted + 1 end
  _G.StaticPopup_Hide = function(which) assert(which == "REPLACE_ENCHANT"); dialogHidden = dialogHidden + 1 end
  -- A secure item button as the client runs it: press and release each run
  -- PreClick and PostClick (and a hidden button gets no release); the item is
  -- used (on the target-slot, for a weapon Snack) on the phase
  -- ActionButtonUseKeyDown names.
  local keyDown = false
  _G.GetCVarBool = function(name) if name == "ActionButtonUseKeyDown" then return keyDown end end
  local function securePhase(b, down)
    if b.scripts.PreClick then b.scripts.PreClick(b, "LeftButton", down) end
    if down == keyDown and b.attributes.type == "item" then
      local id = tonumber(b.attributes.item:match("item:(%d+)"))
      local slot = b.attributes["target-slot"]
      assert(slot, "a weapon Snack's button names its weapon")
      bags[id] = bags[id] - 1
      -- The game asks during the use when the weapon has an enchant, in the
      -- client's language (a German client here).
      if enchants[slot] and enchants[slot].expires > clock then fireEvent("REPLACE_ENCHANT", "Geschärft +8", "Geschärft +8") end
      enchants[slot] = { id = 1643, expires = clock + 1800 }
      fireEvent("UNIT_INVENTORY_CHANGED", "player")
      fireEvent("BAG_UPDATE_DELAYED")
    end
    if b.scripts.PostClick then b.scripts.PostClick(b, "LeftButton", down) end
  end
  local function secureClick(b)
    securePhase(b, true)
    if b:IsVisible() then securePhase(b, false) end
  end
  hidden = false
  SlashCmdList.SNACKBAR("add " .. STONE)
  SlashCmdList.SNACKBAR("one")
  SnackBarDB.settings.highlightMissing = true
  wait(0.5)
  local b
  for i = 1, 12 do if barButton(i) and barButton(i).itemID == STONE and barButton(i):IsShown() then b = barButton(i) end end
  check(b ~= nil, "a sharpening stone is a Snack on the Bar")
  check(b.attributes.type == "item" and b.attributes["target-slot"] == 16, "with no enchant on either sword it goes on the main hand")
  check(b.miss:IsShown(), "a weapon without an enchant marks the stone missing")
  secureClick(b)
  wait(0.5)
  check(enchants[16] and b.time:IsShown() and b.time.text == "29m", "on the main hand: its time left shows on the icon")
  check(b.attributes["target-slot"] == 17, "the next click goes on the off hand")
  check(b.miss:IsShown(), "still missing while the off hand has none")
  wait(60)
  secureClick(b)
  wait(0.5)
  check(enchants[17] and not b.miss:IsShown(), "both swords enchanted: not missing")
  check(b.time.text == "28m", "the icon shows the one that runs out first")
  check(b.attributes.type == nil and b.attributes["target-slot"] == nil, "with both enchanted the button applies nothing itself")
  b.scripts.OnEnter(b)
  local tip = table.concat(tooltip, " | ")
  check(tip:find("Main hand: Sharpened +8, 28 min left", 1, true) and tip:find("Off hand: Sharpened +8, 29 min left", 1, true)
    and tip:find("Click: asks which enchant to replace", 1, true), "the tooltip lists each weapon's enchant and time")
  secureClick(b)
  local popup = OmnyForeverSnackBarReplacePopup
  check(popup:IsShown(), "a click opens the Replace popup")
  local lines = {}
  for _, w in ipairs(widgets) do if w.kind == "FontString" and w:IsVisible() and type(w.text) == "string" and w.text:find("hand:") then lines[#lines + 1] = w.text end end
  table.sort(lines)
  check(lines[1] == "Main hand: Sharpened +8, 28 min left" and lines[2] == "Off hand: Sharpened +8, 29 min left",
    "the popup shows each weapon's enchant with its time left")
  local replace2 = OmnyForeverSnackBarReplace2
  check(replace2.attributes.type == "item" and replace2.attributes["target-slot"] == 17
    and replace2.attributes.item == "item:" .. STONE, "its Replace button applies the stone to that weapon itself (secure)")
  local before = bags[STONE]
  secureClick(replace2)
  check(bags[STONE] == before - 1 and enchants[17].expires == clock + 1800 and not popup:IsShown(),
    "Replace on the off hand: the stone goes on it, the popup closes")
  check(accepted == 1, "the game's own question during the use is said yes to (used on the release), in any client language")
  wait(1)
  check(dialogHidden == 1, "and its dialog closed once the weapon shows the new enchant")
  fireEvent("REPLACE_ENCHANT", "Sharpened +8", "Sharpened +8")
  check(accepted == 1, "the yes is used up: a second question is left to the player")
  local acceptedBefore = accepted
  fireEvent("REPLACE_ENCHANT", "x", "y")
  check(accepted == acceptedBefore, "and so is any other")
  -- A question that names another weapon Snack's enchant is not this click's.
  snackNs.App.ReplaceConfirmed(STONE, 17)
  fireEvent("REPLACE_ENCHANT", "Sharpened +8", "Brilliant Wizard Oil")
  check(accepted == acceptedBefore, "a question for another known enchant right after Replace is left to the player")
  -- In combat: the button keeps what it had; it can't ask.
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  wait(1)
  secureClick(b)
  check(chatHas("In combat SnackBar can't ask before replacing") and not popup:IsShown(), "in combat a click that would ask says why in chat")
  enchants[16] = nil
  wait(1)
  check(b.attributes.type == nil, "in combat the button's action stays as it was")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  wait(0.5)
  check(b.attributes["target-slot"] == 16, "after combat it goes on the main hand again (its enchant ran out)")
  -- In combat the button keeps "apply: main hand"; a second click meets the
  -- enchant its first click put there. Asking is on: the game's question is
  -- left to the player, never said yes to by SnackBar.
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  local acceptedInCombat = accepted
  secureClick(b)
  wait(0.5)
  secureClick(b)
  check(accepted == acceptedInCombat, "in combat a second click on a stale plan doesn't replace the fresh enchant by itself")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  wait(0.5)
  -- A mace in the off hand: a sharpening stone fits only the main hand.
  equipped[17] = MACE
  enchants[17] = nil
  fireEvent("PLAYER_EQUIPMENT_CHANGED", 17)
  enchants[16] = { id = 1643, expires = clock + 600 }
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  wait(0.5)
  check(b.attributes.type == nil and not b.miss:IsShown(), "a mace in the off hand doesn't count for a sharpening stone")
  -- Asking off: the enchant that runs out first is replaced without a popup.
  SnackBarDB.settings.askReplace = false
  equipped[17] = SWORD2
  enchants[17] = { id = 1643, expires = clock + 300 }
  fireEvent("PLAYER_EQUIPMENT_CHANGED", 17)
  wait(0.5)
  check(b.attributes.type == "item" and b.attributes["target-slot"] == 17, "with Ask before replacing off it replaces the one that runs out first")
  secureClick(b)
  check(accepted == 2, "and says yes to the game's question for it")
  -- Used on the press (ActionButtonUseKeyDown on): Replace works the same.
  keyDown = true
  SnackBarDB.settings.askReplace = nil
  enchants[16] = { id = 1643, expires = clock + 600 }
  enchants[17] = { id = 1643, expires = clock + 900 }
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  wait(0.5)
  secureClick(b)
  check(popup:IsShown(), "used on the press: a click opens the Replace popup once")
  before = bags[STONE]
  secureClick(OmnyForeverSnackBarReplace1)
  check(bags[STONE] == before - 1 and enchants[16].expires == clock + 1800 and not popup:IsShown() and accepted == 3,
    "used on the press: Replace on the main hand puts the stone on, says yes, the popup closes")
  keyDown = false
  -- A weapon Snack of another item class (an oil as Item Enhancement, 8):
  -- still offered from the bags.
  local OIL = 20746
  ITEMS[OIL] = { name = "Lesser Wizard Oil", class = 8, quality = 1 }
  loaded[OIL], bags[OIL] = true, 2
  slots[#slots + 1] = OIL
  fireEvent("BAG_UPDATE_DELAYED")
  SlashCmdList.SNACKBAR("")
  subTab("Setups")
  openPicker()
  check(bagIcon(OIL), "an oil the client files as Item Enhancement is offered from the bags")
  -- A client that lists both layers: Windfury (an imbue) stays next to the stone.
  local imbues = { [16] = { id = 1669, expires = clock + 3600 } }
  C_Item.GetWeaponEnchantInfo = function(weaponSlot)
    local slot = weaponSlot == 0 and 16 or 17
    local list = {}
    local i, e = imbues[slot], enchants[slot]
    if i and i.expires > clock then list[#list + 1] = { hasEnchant = true, enchantType = 3, timeLeft = (i.expires - clock) * 1000, enchantID = i.id } end
    if e and e.expires > clock then list[#list + 1] = { hasEnchant = true, enchantType = 2, timeLeft = (e.expires - clock) * 1000, enchantID = e.id } end
    return list
  end
  enchants[16], enchants[17] = nil, nil
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  wait(0.5)
  check(b.attributes.type == "item" and b.attributes["target-slot"] == 16 and b.miss:IsShown(),
    "Windfury on the main hand: the stone still goes on it (they stack), no popup")
  secureClick(b)
  wait(0.5)
  check(accepted == 3 and b.time.text == "29m" and b.attributes["target-slot"] == 17,
    "no question to say yes to, the stone's own time shows, the off hand is next")
  -- The client hides the list's fields (in combat): enchants of unknown time,
  -- the stone's time from memory, nothing marked missing.
  local listed = C_Item.GetWeaponEnchantInfo
  C_Item.GetWeaponEnchantInfo = function()
    return { { hasEnchant = SECRET, enchantType = SECRET, timeLeft = SECRET, enchantID = SECRET }, SECRET }
  end
  wait(3)
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  wait(0.5)
  check(not b.miss:IsShown() and b.time.text == "~29m", "hidden weapon enchants: no false missing, the stone's time is estimated (~)")
  C_Item.GetWeaponEnchantInfo = listed
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  wait(0.5)
  -- Wizard oil: 5 uses per item, the Bar counts the uses.
  local WIZARD_OIL = 20749
  ITEMS[WIZARD_OIL] = { name = "Brilliant Wizard Oil", spell = 25122, spellName = "Brilliant Wizard Oil", class = 0, quality = 1 }
  loaded[WIZARD_OIL] = true
  bags[WIZARD_OIL] = 3
  OmnyForeverHub:Hide() -- with the tab shut, /snack add goes to the Setup on the Bar
  SlashCmdList.SNACKBAR("add " .. WIZARD_OIL)
  wait(0.5)
  local oilButton
  for i = 1, 12 do if barButton(i) and barButton(i).itemID == WIZARD_OIL and barButton(i):IsShown() then oilButton = barButton(i) end end
  check(oilButton ~= nil and oilButton.count.text == "15", "a wizard oil shows its uses left (3 oils x 5 charges)")
  -- The oil with the fewest charges goes first: by its bag slot, only while the click runs.
  do
    local savedSlots, savedInfo, savedTip = slots, C_Container.GetContainerItemInfo, C_TooltipInfo.GetBagItem
    local charges = { [2] = 5, [4] = 2, [5] = 3 }
    slots = { FLASK, WIZARD_OIL, FOOD, WIZARD_OIL, WIZARD_OIL }
    C_Container.GetContainerItemInfo = function() return { stackCount = 1, isLocked = false } end
    C_TooltipInfo.GetBagItem = function(_, slot) return { lines = { { leftText = "Oil" }, { leftText = charges[slot] .. " Charges" } } } end
    _G.ITEM_SPELL_CHARGES = "%d |4Charge:Charges;"
    _G.Enum = _G.Enum or {}
    local savedTypes, savedManager = Enum.PlayerInteractionType, _G.C_PlayerInteractionManager
    local open
    Enum.PlayerInteractionType = { Merchant = 5, Banker = 8 }
    _G.C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function(t) return t == open end }
    local plan, kind = oilButton.plan, oilButton.attributes.type
    oilButton.plan, oilButton.attributes.type = nil, "item"
    oilButton.attributes.item = "item:" .. WIZARD_OIL
    local function during()
      oilButton.scripts.PreClick(oilButton, "LeftButton", false)
      local item = oilButton.attributes.item
      oilButton.scripts.PostClick(oilButton, "LeftButton", false)
      return item
    end
    check(during() == "0 4", "a click uses the oil with the fewest charges")
    check(oilButton.attributes.item == "item:" .. WIZARD_OIL, "after the click the button names just the item again")
    open = 5
    check(during() == "item:" .. WIZARD_OIL, "at a merchant it never names a bag slot (that would sell the oil)")
    open = nil
    _G.TradeFrame = { IsShown = function() return true end }
    check(during() == "item:" .. WIZARD_OIL, "nor while a trade window is open")
    _G.TradeFrame = nil
    inCombat = true
    check(during() == "item:" .. WIZARD_OIL, "in combat the button stays as it is")
    inCombat = false
    oilButton.plan, oilButton.attributes.type = plan, kind
    if kind ~= "item" then oilButton.attributes.item = nil end
    slots, C_Container.GetContainerItemInfo, C_TooltipInfo.GetBagItem = savedSlots, savedInfo, savedTip
    Enum.PlayerInteractionType, _G.C_PlayerInteractionManager = savedTypes, savedManager
  end
  SlashCmdList.SNACKBAR("debug")
  check(chatHas("imbue 1669"), "/snack debug lists the imbue and the temporary enchant apart")
  check(chatHas("weapon Snack " .. STONE .. ": click = apply:17") and chatHas("replace: "), "/snack debug shows the weapons, the plan and the replace log")
end

-- Edit layout: the Bar and the Replace popup as anchors of the Core's layout editor.
do
  local Bar, Replace, App = snackNs.Bar, snackNs.Replace, snackNs.App
  local d, dr = anchorOf(Bar.ANCHOR), anchorOf(Replace.ANCHOR)
  check(d ~= false and dr ~= false and (d == nil or (d.module == "SnackBar" and d.label:find("^Bar %(") and d.save == Bar.AnchorSave))
    and (dr == nil or (dr.module == "SnackBar" and dr.label == "Replace popup")),
    "the Bar and the Replace popup are registered apart (when the Core has RegisterAnchor)")
  own().position = nil
  SnackBarDB.settings.scale = 150
  App.Changed()
  local frame = bar()
  local w, h = Bar.AnchorSize()
  check(w > 0 and h > 0 and near(w, frame:GetWidth() * 1.5) and near(h, frame:GetHeight() * 1.5),
    "the Bar's size is the Bar of the Setup shown, in UIParent units (Scale 150)")
  local def = Bar.AnchorDefault()
  check(Bar.AnchorRead() == nil and def.point == "TOP" and near(def.x, 0) and near(def.y, (-180 + (SnackBarDB.settings.size + 8) / 2) * 1.5),
    "no saved place: read is nil, the default in UIParent units")
  Bar.AnchorSave({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 150, y = -300 })
  check(near(own().position.x, 100) and near(own().position.y, -200) and frame.point[1] == "TOPLEFT"
    and near(frame.point[4], 100), "save keeps the place in the Bar's own scale and moves it at once")
  local r = Bar.AnchorRead()
  check(r.point == "TOPLEFT" and near(r.x, 150) and near(r.y, -300), "read gives it back in UIParent units")
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  check(Bar.AnchorSave({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 30, y = -60 }) == false
    and near(frame.point[4], 100) and near(own().position.x, 20),
    "in combat save keeps the place but does not move the secure Bar")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  check(near(frame.point[4], 20) and near(frame.point[5], -40), "... it moves when combat ends")
  Bar.AnchorSave(nil)
  check(own().position == nil and frame.point[1] == "TOP" and frame.point[5] == -180 + (SnackBarDB.settings.size + 8) / 2, "save nil: the default place")
  Bar.AnchorSave({ point = "CENTER", relPoint = "CENTER", x = 0, y = 0 })
  check(own().position.point == "TOP" and near(own().position.y, h / 1.5 / 2), "saved by its middle it is held by its first line")
  Bar.AnchorSave(nil)
  SnackBarDB.settings.scale = 100
  App.Changed()

  local popup = _G.OmnyForeverSnackBarReplacePopup
  local pw, ph = Replace.AnchorSize()
  check(pw == 320 and ph == popup:GetHeight() and not popup:IsShown(), "the Replace popup's size has both weapon rows; it does not open")
  local pd = Replace.AnchorDefault()
  check(Replace.AnchorRead() == nil and pd.point == "CENTER" and pd.y == 120, "no saved place: the default above the middle")
  Replace.AnchorSave({ point = "TOP", relPoint = "TOP", x = 5, y = -80 })
  check(SnackBarDB.replacePosition.point == "TOP" and SnackBarDB.replacePosition.y == -80 and popup.point[1] == "TOP"
    and popup.point[5] == -80 and Replace.AnchorRead().x == 5, "save keeps the popup's place and moves it")
  Replace.AnchorSave(nil)
  check(SnackBarDB.replacePosition == nil and popup.point[1] == "CENTER" and popup.point[5] == 120, "save nil: its default place")

  stubEditor()
  App.Changed()
  local mover
  for _, wd in ipairs(widgets) do if wd.scripts.OnDragStart and wd.parent == bar() then mover = wd end end
  local lockedBefore = SnackBarDB.settings.locked
  SlashCmdList.SNACKBAR("unlock")
  check(editorCalls[#editorCalls] == "open SnackBar.Bar" and not App.Locked() and SnackBarDB.settings.locked == lockedBefore
    and not mover:IsShown(), "with the layout editor, /snack unlock opens it with the Bar selected (no own mover)")
  SlashCmdList.SNACKBAR("lock")
  check(editorCalls[#editorCalls] == "close true" and App.Locked(), "/snack lock saves and closes the editor")
  restoreEditor()
  App.Changed()
end

-- A bigger page (the Hub resized): the tab lays itself out anew.
do
  SlashCmdList.SNACKBAR("")
  subTab("Setups")
  local page = tabPage()
  local function icons()
    local n = 0
    for _, w in ipairs(widgets) do if w.kind == "Button" and w:IsVisible() and w.holder then n = n + 1 end end
    return n
  end
  check(type(rawget(page, "OmnyResize")) == "function", "the page has the Hub's resize callback")
  newSetup()
  openPicker("Common")
  local small = icons()
  check(small > 0 and #buttons("Is") == 0 and tileCount() > 0, "at 838 x 489 the picker opens beside the Bar's icons")
  page.OmnyResize(1700, 800)
  check(icons() == small, "on a bigger page it stays as big")
  click(snackNs.Tab.addArea.close)
  check(#buttons("Is") == 7 and plus() ~= nil and #buttons("Conditions") == 0, "with room the Conditions show beside the Bars")
  click(buttons("Is")[2])
  check(setupOf(1).conditions.InstanceType ~= nil, "and work there")
  click(buttons("Is")[#buttons("Is")])
  check(SnackBarZonePicker:IsShown(), "Place opens the zone picker there")
  snackNs.Tab.Select(#snackNs.App.Setups())
  check(#buttons("Is") == 0 and not SnackBarZonePicker:IsShown(), "the Default has none, and the zone picker closes with the Setup")
  snackNs.Tab.Select(1)
  page.OmnyResize(838, 489)
  check(#buttons("Is") == 0, "a smaller page has no room beside them")
  click(buttons("Conditions")[1])
  check(#buttons("Is") == 7 and tileCount() == 0, "there the Conditions take the place of the Snacks")
  click(buttons("Done")[1])
  settings("Shape and size")
  page.OmnyResize(1700, 800)
  check(#buttons("Stacked") == 1, "Settings at the bigger size")
  subTab("Setups")
  do -- while the corner is dragged the page follows, without reading or laying out everything
    local App, held, draws, reads = snackNs.App, true, 0, 0
    local count, price = App.ShoppingCount, snackNs.Auction.Price
    App.ShoppingCount = function() draws = draws + 1; return count() end
    snackNs.Auction.Price = function(...) reads = reads + 1; return price(...) end
    IsMouseButtonDown = function() return held end
    local update = page.scripts.OnUpdate
    local function bar() for _, w in ipairs(widgets) do if w.plus and w.turn and w:IsVisible() then return w:GetWidth() end end end
    local function rules() return #buttons("Is") end
    local function drag()
      held = true
      for i = 1, 30 do page.OmnyResize(1000 + i * 16, 500 + i * 10); update(page, 0.016) end
    end
    local function drop() held = false; update(page, 0.016) end
    page.OmnyResize(1000, 500)
    local narrow = bar()
    check(rules() == 0, "no room for the Conditions yet")
    drag()
    check(rules() == 7 and bar() == narrow, "the Conditions come beside the Bars while the corner is dragged; the boxes stay as wide as their icons")
    local once = reads
    drag()
    check(draws == 0 and reads == once, "reading at most once in a drag")
    drop(); update(page, 0.016)
    check(draws == 1, "letting go lays the whole page out, once")
    check(rules() == 7 and bar() == narrow, "as it was")
    for _, name in ipairs({ "Shopping", "Reagents", "Settings" }) do
      subTab(name)
      page.OmnyResize(838, 489)
      draws, reads = 0, 0
      drag()
      local once = reads
      drag()
      check(draws == 0 and reads == once, name .. " follows and reads at most once in a drag")
      drop()
      check(draws == 1, name .. " is laid out when the corner is let go")
    end
    subTab("Setups")
    IsMouseButtonDown, App.ShoppingCount, snackNs.Auction.Price = nil, count, price
  end
  page.OmnyResize(600, 300)
  openPicker("Common")
  check(icons() == small, "a page below 838 x 489 is laid out as 838 x 489")
  openPicker("In your bags")
  click(snackNs.Tab.addArea.close)
  click(buttons("Delete")[1])
  click(buttons("Delete")[#buttons("Delete")])
end

-- Bag Mode: the switch Everything in my bags, for the whole Bar.
do
  local App = snackNs.App
  local WRIT, SCROLL, JUJU, STONE2 = 264019, 10305, 12451, 2862
  ITEMS[WRIT] = { name = "Craftsman's Writ: Goblin Jumper Cables XL", class = 0, sub = 8, quality = 1 } -- no use
  ITEMS[SCROLL] = { name = "Scroll of Protection IV", spell = 12175, spellName = "Armor", class = 0, sub = 4, quality = 1 }
  ITEMS[JUJU] = { name = "Juju Power", spell = 16323, spellName = "Juju Power", class = 12, quality = 1 }
  ITEMS[STONE2] = { name = "Rough Sharpening Stone", spell = 2828, spellName = "Sharpen Blade", class = 0, sub = 8, quality = 1 }
  ITEMS[FLASK].sub, ITEMS[POTION].sub = 3, 1
  for _, id in ipairs({ WRIT, SCROLL, JUJU, STONE2, FLASK, POTION }) do loaded[id] = true end
  local slotsBefore = slots
  slots = { HEARTH, STONE2, WRIT, SCROLL, POTION, FOOD, JUJU, FLASK }
  bags[WRIT], bags[SCROLL], bags[JUJU], bags[STONE2], bags[FLASK], bags[POTION], bags[FOOD] = 1, 1, 2, 5, 2, 4, 6
  SlashCmdList.SNACKBAR("use auto")
  fireEvent("BAG_UPDATE_DELAYED")
  if not OmnyForeverHub:IsShown() then SlashCmdList.SNACKBAR("") end
  subTab("Setups")
  local wasOnBar = barItems()
  local onBar = App.Setups()[App.active].name
  local function setupsText() -- everything kept about the character's Setups
    local parts = {}
    for _, s in ipairs(App.Setups()) do
      parts[#parts + 1] = s.name .. ":" .. table.concat(s.snacks, ",") .. ":" .. tostring(snackNs.Conditions.Summary(s.conditions))
    end
    return table.concat(parts, "|")
  end
  local kept = setupsText()
  -- The item's icon in the card.
  local function cardIcon(id)
    for _, w in ipairs(widgets) do
      if w.kind == "Button" and w:IsVisible() and rawget(w, "bagItem") and w.itemID == id then return w end
    end
  end
  local function loot(id, n) bags[id] = n; slots[#slots + 1] = id; fireEvent("BAG_UPDATE_DELAYED") end
  local function useUp(id)
    for i, v in ipairs(slots) do if v == id then table.remove(slots, i) end end
    use(id)
  end

  barShows("Everything in my bags")
  local all = { FLASK, JUJU, FOOD, POTION, SCROLL, STONE2 }
  check(same(barItems(), all), "one switch: every consumable in the bags is on the Bar, by kind (the writ and the Hearthstone are not)")
  check(SnackBarDB.settings.bags == true and setupsText() == kept, "it is a setting of the SnackBar, the Setups are as they were")
  check(cardIcon(STONE2).group == "For weapons" and visibleText("6 on the Bar")
    and visibleStart("Click an item or a Reagent to hide it"), "the page turns to it: what is in the bags by kind, and that you can click")
  check(snackNs.Tab.BarState() == "On the Bar: |cff2ec4b6everything in my bags|r", "the Hub's status says so")

  -- Setups rest: neither pinning nor a change of place changes the Bar.
  click(setupRow(setupOf(1).name))
  check(visibleStart("|cff2ec4b6Resting|r") and not setupRow(onBar).dot:IsShown() and snackNs.Tab.barButton.label.text == "Everything in my bags",
    "a Setup says that it rests")
  chat = {}
  SlashCmdList.SNACKBAR("use " .. setupOf(1).name)
  check(same(barItems(), all) and chatHas("is pinned. Your Setups rest while Everything in my bags is on."), "a pinned Setup does not show meanwhile")
  where.type = "raid"
  fireEvent("ZONE_CHANGED_NEW_AREA")
  check(same(barItems(), all), "nor one whose Conditions hold")
  where.type = "none"
  fireEvent("ZONE_CHANGED_NEW_AREA")
  SlashCmdList.SNACKBAR("use auto")
  local function bagsPage()
    for _, w in ipairs(widgets) do
      if w.kind == "Button" and w:IsVisible() and rawget(w, "never") and not rawget(w, "setupIndex") then return click(w) end
    end
  end
  bagsPage()
  local stone = barButton(6)
  check(stone:GetAttribute("type") == "item" or stone.plan ~= nil, "a weapon Snack's button is set up too")

  loot(BREAD, 5)
  check(same(barItems(), { FLASK, JUJU, BREAD, FOOD, POTION, SCROLL, STONE2 }), "what is looted appears at its place")
  useUp(SCROLL)
  check(same(barItems(), { FLASK, JUJU, BREAD, FOOD, POTION, STONE2 }), "what is used up goes, instead of staying with 0")

  -- Combat: the secure buttons wait for its end.
  loot(SCROLL, 1)
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  useUp(SCROLL)
  loot(13452, 1)
  check(same(barItems(), { FLASK, JUJU, BREAD, FOOD, POTION, SCROLL, STONE2 }) and barButton(6).count.text == "0"
    and barButton(6).icon.desaturated, "in combat the Bar stays: the scroll used up shows 0")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  check(same(barItems(), { FLASK, JUJU, 13452, BREAD, FOOD, POTION, STONE2 }),
    "after combat it is gone and the looted elixir is there")

  -- /snack add still goes into a Setup, and says why the Bar does not change.
  OmnyForeverHub:Hide()
  chat = {}
  SlashCmdList.SNACKBAR("add 15869")
  check(chatHas("is in the Setup '" .. onBar .. "'. Your Setups rest") and #barItems() == 7, "/snack add says that the Setups rest")
  App.Remove(15869, App.active)
  SlashCmdList.SNACKBAR("")

  -- Crossing out: the potion stays in the card, off the Bar, for good.
  check(not cardIcon(POTION).cross:IsShown(), "nothing is crossed out at first")
  click(cardIcon(POTION))
  check(same(barItems(), { FLASK, JUJU, 13452, BREAD, FOOD, STONE2 }), "a click on an item in the card takes it off the Bar")
  check(cardIcon(POTION).cross:IsShown() and cardIcon(POTION).bagItem.icon.desaturated and visibleText("6 on the Bar, 1 hidden"),
    "it stays in the card, dimmed with a cross, and is counted apart")
  check(table.concat(tooltip, " "):find("show it again", 1, true), "its tooltip says how to bring it back")
  check(not minimapTooltip():find("Major Mana Potion", 1, true) and snackNs.Tab.BarState():find("(1 hidden)", 1, true),
    "neither the Minimap Button tooltip nor the status count it")
  local potions = bags[POTION]
  for i, v in ipairs(slots) do if v == POTION then table.remove(slots, i) end end
  bags[POTION] = 0
  fireEvent("BAG_UPDATE_DELAYED")
  check(not cardIcon(POTION) and visibleText("6 on the Bar"), "used up it leaves the card")
  chat = {}
  SlashCmdList.SNACKBAR("debug")
  check(chatHas("crossed out by you = Major Mana Potion (item 13444, not in the bags)"), "/snack debug lists it")
  loot(POTION, potions)
  check(cardIcon(POTION).cross:IsShown() and same(barItems(), { FLASK, JUJU, 13452, BREAD, FOOD, STONE2 }), "looted again it is still crossed out")
  inCombat = true
  click(cardIcon(POTION))
  check(same(barItems(), { FLASK, JUJU, 13452, BREAD, FOOD, STONE2 }) and not cardIcon(POTION).cross:IsShown(),
    "brought back in combat: the Bar waits for its end")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  check(same(barItems(), { FLASK, JUJU, 13452, BREAD, FOOD, POTION, STONE2 }), "then the potion is back at its place")

  do -- the same menu as elsewhere, with Hide and Show
    local function menu() return menuOf(function() cardIcon(POTION).scripts.OnClick(cardIcon(POTION), "RightButton") end) end
    menu().Hide()
    check(cardIcon(POTION).cross:IsShown() and #barItems() == 6, "Hide in its menu takes it off the Bar")
    menu().Show()
    check(not cardIcon(POTION).cross:IsShown() and #barItems() == 7, "Show brings it back")
  end

  -- Hide used: a flask whose Buff runs is left off, also here.
  App.SetSetting("hideUsed", true)
  buffs = {}
  addBuff(17626, "Flask of the Titans", 7200)
  check(not barButton(1):IsShown() or barButton(1).itemID ~= FLASK, "Hide used leaves off the flask whose Buff runs")
  App.SetSetting("hideUsed", false)

  -- More than 12: a second row, none left out.
  for i = 1, 14 do
    ITEMS[270000 + i] = { name = "Ration " .. i, sub = 5, spell = 433, spellName = "Food", class = 0, quality = 1 }
    loaded[270000 + i] = true
    bags[270000 + i] = 1
    slots[#slots + 1] = 270000 + i
  end
  local getSlots = C_Container.GetContainerNumSlots
  C_Container.GetContainerNumSlots = function(bag) return bag == 0 and #slots or 0 end
  fireEvent("BAG_UPDATE_DELAYED")
  check(#barItems() == 21 and barButton(13).point[5] < barButton(12).point[5] and barButton(13).point[4] == barButton(1).point[4],
    "21 consumables: all on the Bar, from the 13th on in a second row")
  check(minimapTooltip():find("and 9 more on the Bar", 1, true), "the Minimap Button tooltip lists 12 and says how many more")
  chat = {}
  SlashCmdList.SNACKBAR("debug")
  check(chatHas("in the bags: 21 Snacks for the Bar") and chatHas("Craftsman's Writ: Goblin Jumper Cables XL (item 264019, subclass 8, no use)"),
    "/snack debug names the consumables left out")

  -- A reload keeps the switch and what is crossed out; the first 0.2.0 kept the switch in a Setup.
  click(cardIcon(BREAD))
  login()
  check(#barItems() == 20 and snackNs.App.IsCrossedOut(BREAD), "after a reload everything but the crossed out bread is on the Bar")
  SnackBarDB.settings.bags = nil
  setupOf(1).bags = true
  login()
  App = snackNs.App
  check(App.BagMode() and setupOf(1).bags == nil and #barItems() == 20, "a Setup that had the switch on switches it on for the Bar")
  C_Container.GetContainerNumSlots = getSlots
  slots = slotsBefore
  fireEvent("BAG_UPDATE_DELAYED")
  SlashCmdList.SNACKBAR("")
  check(visibleStart("Click an item or a Reagent to hide it"), "the tab opens on it while it is on")
  barShows("Automatic, by Conditions")
  check(same(barItems(), wasOnBar) and setupsText() == kept and App.Setups()[App.active].name == onBar and setupRow(onBar).dot:IsShown(),
    "switched off: the Setups choose the Bar again, as they were")
end

-- The Shopping List: the Want boxes, the button, /snack shop, Auctionator
-- missing, there, and failing.
do
  SlashCmdList.SNACKBAR("")
  subTab("Setups")
  check(not visibleText("Want"), "the Setups page has no Want boxes")
  local App, Tab = snackNs.App, snackNs.Tab
  for i, s in ipairs(App.Setups()) do if s.default then Tab.Select(i) end end
  for _, id in ipairs(App.AllSnacks()) do App.SetWant(id, 0) end
  App.Add(FLASK)
  App.Add(POTION)
  -- Opens the page with everything unfolded.
  local function shopping()
    subTab("Shopping")
    unfold()
  end
  shopping()
  local function wantBoxes()
    local ids = {}
    for _, w in ipairs(widgets) do if w.wantBox and w:IsVisible() then ids[#ids + 1] = w.parent.itemID end end
    return ids
  end
  local allIDs = App.AllSnacks()
  local shownRows = wantBoxes()
  check(#shownRows < #allIDs and shownRows[1] == allIDs[1] and visibleText((#allIDs - #shownRows) .. " more: scroll with the mouse wheel"),
    "the smallest page shows the first rows and says how many are below")
  for _, w in ipairs(widgets) do
    if w.scripts.OnMouseWheel and w:IsVisible() then for _ = 1, #allIDs do w.scripts.OnMouseWheel(w, -1) end end
  end
  shownRows = wantBoxes()
  check(shownRows[#shownRows] == allIDs[#allIDs], "the wheel scrolls to the last one")
  tabPage().OmnyResize(838, 2400)
  check(#wantBoxes() == #allIDs, "a taller page shows them all")
  bags[FLASK], bags[POTION], inBank[POTION] = 1, 3, 2
  Tab.Refresh()
  local function wantBox(id)
    for _, w in ipairs(widgets) do if w.wantBox and w:IsVisible() and w.parent.itemID == id then return w end end
  end
  local function type_(id, text)
    local b = wantBox(id)
    b.scripts.OnEditFocusGained(b)
    b:SetText(text)
    return b
  end
  local function shop() return buttons("Send to Auctionator")[1] end

  local function totalRow() return visibleStart("Total").parent end

  chat = {}
  click(shop())
  check(chatHas("needs the addon Auctionator"), "without Auctionator the button says what it needs")

  local lists, fail, prices = {}, false, { [POTION] = 2000 }
  _G.Auctionator = { API = { v1 = {
    ConvertToSearchString = function(caller, term)
      assert(caller == "SnackBar" and term.isExact == true)
      return '"' .. term.searchString .. '" x' .. term.quantity
    end,
    CreateShoppingList = function(caller, name, terms)
      assert(caller == "SnackBar")
      if fail then error("no lists today") end
      lists[name] = terms
    end,
    GetAuctionPriceByItemID = function(_, id) return prices[id] end,
    GetShoppingListItems = function(_, name) return lists[name] or error("List does not exist") end,
  } } }
  chat = {}
  click(shop())
  check(chatHas("First set how many you want") and next(lists) == nil, "with no Want set it says where to set one")

  local b = type_(FLASK, "5")
  b.scripts.OnEnterPressed(b)
  check(App.Want(FLASK) == 5 and visibleText("1") and #buttons("Shopping") == 1 and wantBox(FLASK).parent.buy.text == "4"
    and wantBox(FLASK).parent.bags.text == "1" and totalRow().buy.text == "4" and totalRow().cost.text == "no price",
    "a Want typed: the row says how many to buy, the header counts it")
  b = type_(FLASK, "9")
  b.scripts.OnEscapePressed(b)
  check(App.Want(FLASK) == 5 and wantBox(FLASK):GetText() == "5", "Escape leaves the Want as it was")
  -- A list of that name the player made is not SnackBar's to replace.
  lists.SnackBar = { "Peacebloom" }
  chat = {}
  SlashCmdList.SNACKBAR("shop")
  check(lists.SnackBar[1] == "Peacebloom" and #chat == 1 and chatHas("Auctionator has a shopping list 'SnackBar' that is not from SnackBar"),
    "a list 'SnackBar' of the player's own is left alone, and chat says so")
  App.SetWant(FLASK, 0)
  App.SetWant(POTION, 1)
  chat = {}
  SlashCmdList.SNACKBAR("shop")
  check(lists.SnackBar[1] == "Peacebloom" and chatHas("Nothing to buy"), "nor is it emptied when nothing is missing")
  App.SetWant(FLASK, 5)
  App.SetWant(POTION, 0)
  lists.SnackBar = {}
  Tab.Refresh()
  type_(POTION, "20")
  fireEvent("BAG_UPDATE_DELAYED")
  check(wantBox(POTION):GetText() == "20" and App.Want(POTION) == 0, "a refresh does not touch a number being typed")
  chat = {}
  click(shop())
  check(App.Want(POTION) == 20 and table.concat(lists.SnackBar, ","):find('"Flask of the Titans" x4', 1, true)
    and table.concat(lists.SnackBar, ","):find('"Major Mana Potion" x15', 1, true) and #chat == 1
    and chatHas("2 Snacks on the Auctionator list 'SnackBar'."),
    "the button keeps the number being typed, writes the list (the bank counts) and says so in one line")
  local row = wantBox(POTION).parent
  row.scripts.OnEnter(row)
  check(row.bags.text == "3" and row.rest.text == "2" and tooltip[#tooltip] == "Bank | 2" and row.buy.text == "15" and row.cost.text ~= "",
    "the row has what there is (its tooltip: bags and bank), what to buy and its cost")
  check(totalRow().buy.text == "19" and totalRow().cost.text == row.cost.text
    and visibleText("The total leaves out 1 Snack without a price."), "the Total row adds up Buy and cost, a line names what has no price")
  local last = 0
  for _, w in ipairs(widgets) do if w.wantBox and w:IsVisible() then last = math.min(last, w.parent.point[3]) end end
  check(totalRow().point[5] == last - 30, "the Total row is right below the last row")
  inBank[POTION] = 30
  Tab.Refresh()
  check(wantBox(POTION).parent.buy.text == "0" and wantBox(POTION).parent.cost.text:find(" each", 1, true)
    and wantBox(FLASK).parent.cost.text == "no price", "enough with the bank: 0 to buy, the price of one; a missing one without a price says so")
  click(buttons("- Only what is missing")[1])
  check(wantBox(FLASK) and not wantBox(POTION), "what you have enough of can be folded away")
  type_(FLASK, "1")
  click(visibleStart("+ ").parent)
  check(App.Want(FLASK) == 1 and wantBox(POTION), "a click on the line keeps the number being typed, and all are back")
  App.SetWant(FLASK, 5)
  inBank[POTION] = 2

  -- A number typed when the page goes or its row takes another Snack.
  type_(FLASK, "7")
  subTab("Setups")
  check(App.Want(FLASK) == 7, "leaving the page keeps the number being typed")
  subTab("Shopping")
  check(wantBox(FLASK) and #wantBoxes() < #App.AllSnacks(), "opened anew it shows only what is missing")
  shopping()
  local all = App.AllSnacks()
  type_(all[1], "30")
  App.Move(all[1], 1, 1)
  check(App.AllSnacks()[1] ~= all[1] and App.Want(all[1]) == 30 and wantBox(all[1]):GetText() == "30",
    "a number being typed stays with its Snack when the rows move")
  App.SetWant(all[1], 0)
  App.SetWant(FLASK, 5)
  App.SetWant(POTION, 20)

  ITEMS[POTION].bind = 1
  App.Item(POTION).bindType = 1
  chat = {}
  SlashCmdList.SNACKBAR("shop")
  check(#lists.SnackBar == 1 and chatHas("1 Snack on the Auctionator list 'SnackBar', 1 not sold there."), "/snack shop leaves soulbound items out")
  App.Item(POTION).bindType, ITEMS[POTION].bind = 0, nil

  fail, chat = true, {}
  SlashCmdList.SNACKBAR("shop")
  check(chatHas("did not take the shopping list"), "an error of Auctionator is said, not thrown")
  fail = false

  bags[FLASK], bags[POTION] = 5, 40
  chat = {}
  SlashCmdList.SNACKBAR("shop")
  check(#lists.SnackBar == 0 and chatHas("Nothing to buy") and App.ShoppingCount() == 0,
    "with nothing missing the old list is emptied and the header says nothing")

  -- What a Setup is worth: each Snack's row, the Worth button and its pane.
  do
    local MONGOOSE = 13452
    local G3, G4 = "3|cffffd100g|r", "4|cffffd100g|r" -- the g in gold (Style.Coins)
    prices[MONGOOSE] = 30000
    App.Add(MONGOOSE)
    subTab("Setups")
    click(tile(MONGOOSE))
    local state
    for _, w in ipairs(widgets) do if w.kind == "FontString" and w:IsVisible() and type(w.text) == "string" and w.text:find("+25 Agi, +2% crit, " .. G3 .. " each", 1, true) then state = w end end
    check(state, "a Snack's details say what it gives and costs")
    local label = visibleStart("Full buffs")
    check(label and label.text:find("|cffffffff" .. G3, 1, true) and not visibleText("GONE WHEN YOU DIE"),
      "a button names what full buffs cost; its table is closed")
    do -- A right-click changes the sum on the button: Full buffs (the default) or Per wipe.
      local kept
      for _, line in ipairs(App.Worth(snackNs.Tab.Selected()).lines) do if line.part == "kept" then kept = line.itemID end end
      check(kept ~= nil, "the Setup has a Snack that stays through death")
      prices[kept] = 10000
      snackNs.Tab.Refresh()
      local b = label.parent
      check(label.text:find("|cffffffff" .. G4, 1, true) and SnackBarDB.settings.worthShows == nil, "by default it names Full buffs")
      b.scripts.OnEnter(b)
      check(visibleStart("Full buffs (on the button)") and visibleStart("Right-click: the button names Per wipe"),
        "its table marks that sum and says how to change it")
      b.scripts.OnLeave(b)
      b.scripts.OnClick(b, "RightButton")
      check(label.text:find("|cffffffff" .. G3, 1, true) and SnackBarDB.settings.worthShows == "wipe" and not visibleText("GONE WHEN YOU DIE"),
        "a right-click names Per wipe, kept for the account, and opens no pane")
      b.scripts.OnEnter(b)
      check(visibleStart("Per wipe (on the button)") and not visibleStart("Full buffs (on the button)"), "the table marks Per wipe then")
      b.scripts.OnLeave(b)
      b.scripts.OnClick(b, "RightButton")
      check(label.text:find("|cffffffff" .. G4, 1, true) and SnackBarDB.settings.worthShows == "full", "another right-click is back to Full buffs")
      prices[kept] = nil
      snackNs.Tab.Refresh()
    end
    label.parent.scripts.OnEnter(label.parent)
    local tipSum = visibleStart("Per wipe")
    check(visibleText("GONE WHEN YOU DIE") and tipSum and tipSum.parent.price.text:find(G3, 1, true) and visibleText("+25 Agility, +2% crit")
      and visibleStart("WHAT ") and tileCount() > 0,
      "hovering the button shows the same table as a tooltip, over the Snacks")
    label.parent.scripts.OnLeave(label.parent)
    check(not visibleText("GONE WHEN YOU DIE"), "and it goes when the mouse leaves")
    click(label.parent)
    local sum = visibleText("Per wipe") and visibleStart("Per wipe").parent
    check(visibleText("GONE WHEN YOU DIE") and visibleText("STAYS THROUGH DEATH") and sum and sum.price.text:find(G3, 1, true)
      and not sum.price.text:find("without", 1, true) and visibleText("Full buffs (on the button)") and visibleText("+25 Agility, +2% crit")
      and visibleText("no price") and tileCount() == 0,
      "a click opens the table in place of the Snacks: it lists the Snacks by what a death does to them, with stats, prices and the sums")
    local stats = visibleStart("+")
    local shown, first, last = {}, nil, nil
    for _, w in ipairs(widgets) do
      if w.itemID and w.price and w.stats and w:IsVisible() then
        shown[#shown + 1] = w
        if w.itemID == MONGOOSE then first = #shown end
        if w.price.text == "no price" then last = last or #shown end
      end
    end
    check(first == 1 and (last or 99) > 1, "the dearest Snack comes first, those without a price last")
    click(buttons("Done")[1])
    App.Remove(MONGOOSE, Tab.Selected())
    prices[MONGOOSE] = nil
    tabPage().OmnyResize(838, 2400)
    check(tileCount() > 0 and not visibleText("GONE WHEN YOU DIE"), "Done brings the Snacks back")
    shopping()
  end

  -- Shopping for one Setup, and for another character (Syndicator).
  local root
  local function node()
    local n = { items = {} }
    function n:CreateTitle(text) self.items[#self.items + 1] = { text = text, title = true, items = {} } end
    function n:CreateButton(text, fn)
      local child = node()
      child.text, child.fn = text, fn
      self.items[#self.items + 1] = child
      return child
    end
    return n
  end
  _G.MenuUtil = { CreateContextMenu = function(owner, gen) root = node(); gen(owner, root) end }
  local function pick(...)
    local at = root
    for _, text in ipairs({ ... }) do
      local found
      for _, item in ipairs(at.items) do if item.text == text and not item.title then found = item end end
      at = assert(found, "no menu entry " .. text)
    end
    at.fn()
    shopping()
  end
  local store, me = App.store, "Omny Bonk"
  local first = App.Setups()[1]
  click(buttons("All Setups")[1])
  pick(first.name)
  check(#wantBoxes() == #first.snacks and #buttons(first.name) == 1, "the picker shows the Snacks of one Setup")
  store:RenameSetup(me, 1, "Renamed")
  Tab.Refresh()
  check(#wantBoxes() == #App.AllSnacks() and #buttons("All Setups") == 1, "a Setup that is gone falls back to all")
  store:RenameSetup(me, 1, first.name)

  local BANKER = "Hearty Stewpot"
  store:Add(BANKER, POTION)
  store:Add(BANKER, FOOD)
  store:Add(BANKER, FLASK)
  store:SetWant(BANKER, POTION, 30)
  store:SetWant(BANKER, FOOD, 20)
  store:SetWant(BANKER, FLASK, 4)
  click(buttons("All Setups")[1])
  chat = {}
  pick(BANKER .. " (no data)")
  check(chatHas("needs the addon Syndicator"), "without Syndicator the menu says what another character needs")
  local cb = {}
  local data = { details = { character = BANKER }, bags = { { { itemID = POTION, itemCount = 5 }, {}, { itemID = FLASK, itemCount = 4 } } },
    bankTabs = { { slots = { { itemID = POTION, itemCount = 3 } } } },
    mail = { { itemID = POTION, itemCount = 2 }, { itemID = POTION, itemCount = 50, expirationTime = 5 } } }
  _G.Syndicator = { API = {
    GetAllCharacters = function() return { "Omny Bonk-PvE", BANKER .. "-PvE" } end,
    GetByCharacterFullName = function(name) if name == BANKER .. "-PvE" then return data end return { details = { character = me } } end,
  }, CallbackRegistry = { RegisterCallback = function(_, event, fn) cb[event] = fn end } }
  snackNs.Stock.OnChange(function() snackNs.Alts.Forget(); Tab.Refresh() end)
  snackNs.Alts.Forget()
  -- Mine: 12 potions, of which I want 4: 8 to spare. No food to spare: I want all.
  bags[POTION], inBank[POTION], bags[FOOD] = 10, 2, 6
  App.SetWant(POTION, 4)
  App.SetWant(FOOD, 6)
  click(buttons("All Setups")[1])
  pick(BANKER, "All Setups")
  local r = wantBox(POTION).parent
  check(#wantBoxes() == 3 and #buttons(BANKER .. ": All Setups") == 1 and visibleText("Bank & alts") and visibleText("Send"),
    "the picker shows another character's Snacks, with the Send column")
  check(r.bags.text == "5" and r.rest.text == "17" and r.send.text == "8" and r.buy.text == "12",
    "its bags, bank and mail count; my spare ones are to mail, the rest to buy")
  check(wantBox(FOOD).parent.send.text == "0" and wantBox(FOOD).parent.buy.text == "20" and wantBox(FLASK).parent.buy.text == "0",
    "what I want myself is not to mail")
  check(totalRow().send.text == "8" and totalRow().buy.text == "32", "the Total row adds up Send")

  -- With Everything in my bags on, Shopping still goes by the Setups alone.
  do
    local JUJU, slotsBefore = 12451, slots
    local function rows(target)
      local parts = {}
      for i, s in ipairs((App.ShoppingRows(target))) do
        parts[i] = s.itemID .. ":" .. s.want .. ":" .. s.missing .. ":" .. s.send .. ":" .. s.buy
      end
      return table.concat(parts, " ")
    end
    -- The Fury Raid Preset picked above holds the Juju: take it off my Setups.
    for i = 1, #App.Setups() do App.Remove(JUJU, i) end
    slots = { FLASK, FOOD, POTION, JUJU }
    bags[JUJU] = 20
    App.SetWant(JUJU, 18) -- kept from the time it was in a Setup: it is in none now
    store:Add(BANKER, JUJU)
    store:SetWant(BANKER, JUJU, 5)
    local mine, theirs, everyone = rows(), rows({ who = BANKER }), rows({ all = true })
    App.SetSetting("bags", true)
    App.ToggleCrossedOut(POTION)
    fireEvent("BAG_UPDATE_DELAYED")
    check(rows() == mine and rows({ who = BANKER }) == theirs and rows({ all = true }) == everyone and theirs:find(JUJU .. ":5:5:5:0", 1, true),
      "neither Everything in my bags nor a crossed out item changes what is to buy and to send")
    subTab("Shopping")
    chooseShop()
    check(visibleText("Goes by your Setups, also while they rest."), "my own page says that it goes by the Setups")
    App.SetWant(POTION, 50)
    check(Tab.BarState():find("everything in my bags", 1, true) and Tab.BarState():find("(1 hidden)", 1, true) and App.ShoppingCount() == 1,
      "the header says what is on the Bar, the Shopping button what is to buy")
    App.SetWant(POTION, 4)
    App.ToggleCrossedOut(POTION)
    App.SetSetting("bags", false)
    App.SetWant(JUJU, 0)
    store:SetWant(BANKER, JUJU, 0)
    store:Remove(BANKER, JUJU)
    slots, bags[JUJU] = slotsBefore, 0
    fireEvent("BAG_UPDATE_DELAYED")
    chooseShop(BANKER)
  end
  check(App.ShoppingCount() == 0, "the count on the Shopping button stays about my own Snacks")
  -- Mail stays within a faction and a ruleset (Syndicator's realm on Forever).
  do
    local mine = { details = { character = me, faction = "Alliance", realmNormalized = "PvE" } }
    local byName = Syndicator.API.GetByCharacterFullName
    Syndicator.API.GetByCharacterFullName = function(name) return name == BANKER .. "-PvE" and data or mine end
    data.details.faction, data.details.realmNormalized = "Alliance", "PvE"
    Tab.Refresh()
    check(wantBox(POTION).parent.send.text == "8", "one of my faction and ruleset gets mail")
    for _, far in ipairs({ { "Horde", "PvE" }, { "Alliance", "PvP" } }) do
      data.details.faction, data.details.realmNormalized = far[1], far[2]
      Tab.Refresh()
      check(wantBox(POTION).parent.send.text == "0" and wantBox(POTION).parent.buy.text == "20"
        and visibleText("Your mail does not reach this character: another faction or ruleset."), "nothing is to send to one of " .. far[1] .. ", " .. far[2])
      check(App.ShoppingRows({ all = true })[1].send == 0 and #App.MailReceivers() == 0, "nor under All characters and at the mailbox")
    end
    data.details.faction, data.details.realmNormalized = nil, nil
    Syndicator.API.GetByCharacterFullName = byName
    Tab.Refresh()
  end

  type_(POTION, "25")
  chat = {}
  click(shop())
  check(store:Want(BANKER, POTION) == 25 and App.Want(POTION) == 4, "a Want typed there is that character's")
  check(#chat == 1 and chatHas("8 items to mail") and lists.SnackBar[1]:find("x7", 1, true),
    "the button lists what to buy and says what to mail")
  data.mail[1].itemCount = 10
  cb.MailCacheUpdate()
  check(wantBox(POTION).parent.rest.text == "25", "mail sent counts as soon as Syndicator knows")
  data.bankTabs = {}
  Tab.Refresh()
  check(visibleText("Syndicator has not seen this character's bank yet: it is not counted."), "an unseen bank is said")
  chat = {}
  SlashCmdList.SNACKBAR("shop hearty stewpot")
  check(chatHas("8 items to mail"), "/snack shop <character>")
  chat = {}
  SlashCmdList.SNACKBAR("shop nobody")
  check(chatHas("No Setup or other character"), "/snack shop with an unknown name says so")
  type_(FLASK, "9")
  click(buttons(BANKER .. ": All Setups")[1])
  pick("All Setups")
  check(store:Want(BANKER, FLASK) == 9 and App.Want(FLASK) == 5 and not visibleText("Send") and #wantBoxes() == #App.AllSnacks(),
    "back to my own: the number typed stays that character's, no Send column")

  -- All characters: two others, one more that Syndicator never saw.
  local MATE, NEW = "Second Helping", "Zero Portions"
  local mate = { details = { character = MATE }, bags = { { { itemID = POTION, itemCount = 1 } } },
    bankTabs = { { slots = { { itemID = FOOD, itemCount = 90 } } } } }
  data.bankTabs = { { slots = { { itemID = POTION, itemCount = 3 } } } }
  Syndicator.API.GetAllCharacters = function() return { BANKER .. "-PvE", MATE .. "-PvE" } end
  Syndicator.API.GetByCharacterFullName = function(name) return name == MATE .. "-PvE" and mate or data end
  store:Add(MATE, POTION)
  store:Add(MATE, FOOD)
  store:SetWant(MATE, POTION, 11)
  store:SetWant(MATE, FOOD, 5)
  store:SetWant(BANKER, POTION, 23)
  click(buttons("All Setups")[1])
  pick("All characters")
  local function sumRow(id)
    for _, w in ipairs(widgets) do if w.itemID == id and w.sumWant and w:IsVisible() then return w end end
  end
  -- Potions: I have 12 and want 4 (8 spare), one misses 5 (of 23, 18 there), the other 10 (of 11).
  local p = sumRow(POTION)
  check(#wantBoxes() == 0 and #buttons("All characters") == 1 and visibleText("Missing") and not visibleText("Bags"),
    "All characters: the Want is a sum, not typed")
  check(p.sumWant.text == "38" and p.missing.text == "15" and p.send.text == "8" and p.buy.text == "7",
    "my spare potions are shared out once, the rest is bought")
  check(sumRow(FOOD).missing.text == "20" and sumRow(FOOD).buy.text == "20", "what one has too many of does not hide what another lacks")
  p.scripts.OnEnter(p)
  local function tip(text) for _, line in ipairs(tooltip) do if line == text then return true end end end
  check(tip("Omny Bonk: want 4, has 12, 8 to spare") and tip(BANKER .. ": want 23, has 18, missing 5 (5 by mail)")
    and tip(MATE .. ": want 11, has 1, missing 10 (3 by mail)"), "a row's tooltip says who needs what")
  chat = {}
  click(shop())
  local potions = {}
  for _, term in ipairs(lists.SnackBar) do if term:find("Major Mana Potion", 1, true) then potions[#potions + 1] = term end end
  check(#chat == 1 and chatHas("8 items to mail")
    and #potions == 1 and potions[1]:find("x7", 1, true), "the button lists what to buy once, chat stays one line")
  store:Add(NEW, POTION)
  store:SetWant(NEW, POTION, 50)
  Tab.Refresh()
  check(sumRow(POTION).missing.text == "15" and visibleText("Left out, not seen by Syndicator yet: " .. NEW),
    "a character Syndicator never saw is left out, and the page says so")
  chat = {}
  SlashCmdList.SNACKBAR("shop all")
  check(chatHas("8 items to mail") and chatHas("Left out, as Syndicator has not seen them yet: " .. NEW), "/snack shop all")
  SnackBarDB.characters[NEW], mate.bankTabs = nil, nil
  Tab.Refresh()
  check(visibleText("Bank not seen by Syndicator, not counted: " .. MATE), "a bank it never saw is said")

  -- Fill mail: a stand-in for the bags, the cursor and the Send Mail page.
  do
    local old, oldClear = C_Container, ClearCursor
    local bag, hand, mail, sent, room = {}, nil, {}, 0, true
    for i, n in ipairs({ 5, 3, 2 }) do bag[i] = { itemID = POTION, stackCount = n } end
    bag[4] = { itemID = FLASK, stackCount = 1, isBound = true }
    _G.C_Container = setmetatable({
      GetContainerNumSlots = function(b) return b == 0 and 6 or 0 end,
      GetContainerItemID = function(b, slot) return b == 0 and bag[slot] and bag[slot].itemID or nil end,
      GetContainerItemInfo = function(b, slot) return b == 0 and bag[slot] or nil end,
      GetContainerNumFreeSlots = function(b) return b == 0 and room and 2 or 0, 0 end,
      UseContainerItem = function() error("an item must never be used") end,
      SplitContainerItem = function(_, slot, n) hand = { from = slot, n = n } end,
      PickupContainerItem = function(_, slot)
        if hand and hand.n then -- a split part lands a moment later
          local part = hand
          hand = nil
          bag[part.from].isLocked = true
          C_Timer.After(0.25, function()
            local from = bag[part.from]
            from.stackCount, from.isLocked = from.stackCount - part.n, nil
            bag[slot] = { itemID = from.itemID, stackCount = part.n }
          end)
        else hand = { slot = slot } end
      end,
    }, { __index = old })
    _G.CursorHasItem = function() return hand ~= nil end
    _G.ClearCursor = function() hand = nil end
    _G.ClickSendMailItemButton = function(i)
      if not (hand and hand.slot) then return end
      local before = mail[i] -- the game swaps: what was there is on the cursor then
      mail[i] = bag[hand.slot]
      mail[i].isLocked, hand = true, nil
      if before then before.isLocked, hand = nil, { swapped = before } end
    end
    _G.GetSendMailItem = function(i) if mail[i] then return "x", mail[i].itemID, "icon", mail[i].stackCount, 1 end end
    _G.SendMail = function() sent = sent + 1 end
    local open = false
    local function box() local text = ""; return { GetText = function() return text end, SetText = function(_, t) text = t end } end
    CreateFrame("Frame", "MailFrame")
    CreateFrame("Button", "MailFrameTab1", MailFrame).box = { 10, 80, 0, 0 }
    CreateFrame("Button", "MailFrameTab2", MailFrame).box = { 86, 160, 0, 0 }
    for _, t in ipairs({ MailFrameTab1, MailFrameTab2 }) do t.IsEnabled = function(self) return not self.lit end end
    _G.PanelTemplates_SelectTab = function(t) t.lit = true end
    _G.PanelTemplates_DeselectTab = function(t) t.lit = false end
    _G.MailFrameTab_OnClick = function(_, id) open = id == 2; MailFrameTab1.lit, MailFrameTab2.lit = not open, open end
    _G.SendMailFrame = { IsVisible = function() return open end }
    _G.SendMailNameEditBox, _G.SendMailSubjectEditBox = box(), box()
    local function fill() chat = {}; click(buttons("Fill mail")[1]) for _ = 1, 12 do wait(0.1) end end
    local function inMail(id) local n = 0 for _, m in pairs(mail) do if m.itemID == id then n = n + m.stackCount end end return n end

    fill()
    check(chatHas("Open a mailbox and its Send Mail page first.") and next(mail) == nil, "Fill mail with no mail open says so")
    open = true
    fill()
    check(SendMailNameEditBox:GetText() == BANKER and SendMailSubjectEditBox:GetText() == "SnackBar" and inMail(POTION) == 5,
      "Fill mail puts in the first receiver and what is for it")
    check(#chat == 1 and chatHas("Mail to " .. BANKER .. ": 5 items put in. Check it, then click Send. Then fill the next one.") and sent == 0,
      "one line says so, and nothing is sent")
    fill()
    check(inMail(POTION) == 5 and chatHas("in the mail already"), "a second click adds nothing")
    SendMailNameEditBox:SetText("Someone Else")
    fill()
    check(SendMailNameEditBox:GetText() == "Someone Else" and chatHas("There are items in the mail already."), "a mail to someone else is left alone")

    -- Sent: the first has all, the next one misses 10, of which 3 are to spare.
    bag[1], mail = nil, {}
    data.bankTabs[1].slots[1].itemCount, bags[POTION] = 8, 5
    store:SetWant(MATE, POTION, 5)
    bag[2].stackCount = 9
    bag[3] = nil
    fill()
    check(SendMailNameEditBox:GetText() == MATE and inMail(POTION) == 3 and bag[2].stackCount == 6 and sent == 0,
      "then the next receiver, with a part of a stack")
    mail, room = {}, false
    bag[1], bag[3], bag[5], bag[6] = nil, nil, nil, nil
    fill()
    check(next(mail) == nil and chatHas("needs a free bag slot"), "without a free bag slot a stack is not split, and chat says why")
    -- The fifth bag slot may hold a reagent bag (its family is 0 as well), which takes no potion.
    local numSlots, numFree = C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots
    C_Container.GetContainerNumSlots = function(b) return b == 5 and 20 or numSlots(b) end
    C_Container.GetContainerNumFreeSlots = function(b) if b == 5 then return 20, 0 end return numFree(b) end
    fill()
    check(next(mail) == nil and chatHas("needs a free bag slot"), "nor is it put into a reagent bag, which would not take it")
    C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots = numSlots, numFree
    bag = {}
    fill()
    check(next(mail) == nil and chatHas("Take them out of the bank first: the Missing window lists them."), "what is only in the bank is said")
    -- The Missing window: what is still in the bank, and what is to be bought.
    do
      local Missing = snackNs.Missing
      local function lines() return table.concat(Missing.Lines(), "; ") end
      local function has(text) return lines():find(text, 1, true) ~= nil end
      check(Missing.IsShown() and has(MATE .. ": 3 bank, 6 buy; ") and has("Major Mana Potion: 3 bank, 1 buy") and has(BANKER .. ": - bank, 25 buy"),
        "the Missing window opens and lists them under their character: in the bank, and to buy")
      bag = { { itemID = POTION, stackCount = 2 } }
      fireEvent("BAG_UPDATE_DELAYED")
      wait(0.3)
      check(has(MATE .. ": 1 bank, 6 buy; ") and has("Major Mana Potion: 1 bank, 1 buy"), "taking some out of the bank shortens it by itself")
      store:SetWant(MATE, POTION, 3)
      bag = { { itemID = POTION, stackCount = 9 } }
      fireEvent("BAG_UPDATE_DELAYED")
      wait(0.3)
      check(Missing.IsShown() and not has("Major Mana Potion") and has(MATE .. ": - bank, 5 buy"), "an item that is in the bags and not to buy leaves the list")
      store:SetWant(MATE, POTION, 5)
      OmnyForeverSnackBarMissing.point = { "TOP", UIParent, "TOP", 10, -90 }
      for _, w in ipairs(widgets) do if w.scripts.OnDragStop and w.parent == OmnyForeverSnackBarMissing then w.scripts.OnDragStop(w) end end
      Missing.Close()
      SlashCmdList.SNACKBAR("missing")
      check(Missing.IsShown() and SnackBarDB.missingPosition.point == "TOP" and OmnyForeverSnackBarMissing.point[5] == -90,
        "/snack missing opens it again, where it was dragged to")
      Missing.Close()
      bag = {}
    end
    room, bag = true, { { itemID = POTION, stackCount = 9 } }
    chat = {}
    click(buttons("Fill mail")[1])
    open = false
    for _ = 1, 12 do wait(0.1) end
    check(next(mail) == nil and chatHas("The mail was closed"), "closing the mail meanwhile stops it")

    -- The player drops something into the mail while a stack is being split.
    open, bag, mail = true, { { itemID = POTION, stackCount = 9 } }, {}
    SendMailNameEditBox:SetText("")
    chat = {}
    click(buttons("Fill mail")[1])
    mail[1] = { itemID = FOOD, stackCount = 2, isLocked = true }
    for _ = 1, 12 do wait(0.1) end
    check(mail[1].itemID == FOOD and inMail(POTION) == 3 and hand == nil, "what the player puts in meanwhile stays in the mail")

    -- A client that shows what was put in only a moment later: no place is used twice.
    bag, mail = { { itemID = POTION, stackCount = 2 }, { itemID = POTION, stackCount = 1 } }, {}
    SendMailNameEditBox:SetText("")
    local getItem, late = GetSendMailItem, true
    C_Timer.After(0.05, function() late = false end)
    _G.GetSendMailItem = function(i) if not late then return getItem(i) end end
    fill()
    check(inMail(POTION) == 3 and mail[1] and mail[2], "two stacks go into two places")
    _G.GetSendMailItem = getItem

    -- A reply goes out as one to the mail it answers, whoever is in the To: box.
    bag, mail = { { itemID = POTION, stackCount = 9 } }, {}
    SendMailFrame.sendMode = "reply"
    SendMailNameEditBox:SetText("Someone Else")
    fill()
    check(SendMailNameEditBox:GetText() == "Someone Else" and next(mail) == nil and chatHas("This mail is a reply."), "a reply is not filled")
    SendMailFrame.sendMode = "send"
    SendMailNameEditBox:SetText("")
    open, bag = false, { { itemID = POTION, stackCount = 9 } }

    -- The tab at the mailbox.
    check(OmnyForeverSnackBarMailTab == nil, "no tab before the mailbox is open")
    MailFrameTab_OnClick(nil, 1)
    fireEvent("MAIL_SHOW")
    wait(0.2)
    local tab = OmnyForeverSnackBarMailTab
    local function mailRow() for _, w in ipairs(widgets) do if w.mailRow and w:IsVisible() then return w end end end
    local function lit() return (MailFrameTab1.lit and "Inbox " or "") .. (MailFrameTab2.lit and "Send " or "") .. (tab.lit and "SnackBar " or "") end
    check(tab.parent ~= MailFrame and tab.point[2] == MailFrameTab2 and tab.point[4] == 6 and tab.text == "|cff2ec4b6SnackBar|r" and not mailRow(),
      "a tab next to Send Mail, coloured while there is something to send")
    click(tab)
    check(open and lit() == "SnackBar " and tab.text == "SnackBar", "from the Inbox it goes to Send Mail, and only it is lit up")
    check(mailRow().name.text == MATE and mailRow().amount.text == "3 / 3", "its list says who, and how many")
    do
      local line
      for _, w in ipairs(widgets) do if w.label and w:IsVisible() and (w.label.text or ""):find("^Missing: ") then line = w end end
      check(line and line.label.text:find("^Missing: %d+ to buy$") ~= nil, "a last line says how much is missing; nothing is in the bank here")
      click(line)
      check(snackNs.Missing.IsShown() and not mailRow() and lit() == "Send ", "a click on it opens the Missing window and closes the list")
      snackNs.Missing.Close()
      click(tab)
    end
    mailRow().scripts.OnEnter(mailRow())
    check(tip("3x Major Mana Potion"), "its tooltip says what goes in")
    chat = {}
    click(mailRow())
    for _ = 1, 12 do wait(0.1) end
    check(SendMailNameEditBox:GetText() == MATE and inMail(POTION) == 3 and sent == 0 and not mailRow() and lit() == "Send ",
      "a click on a name fills the mail for it, not more, and Send Mail is lit up again")
    click(tab)
    MailFrameTab_OnClick(nil, 2)
    wait(0.1)
    check(not mailRow() and lit() == "Send ", "a click on Send Mail closes the list")
    click(tab)
    MailFrameTab_OnClick(nil, 1)
    wait(0.1)
    check(not mailRow() and lit() == "Inbox ", "so does one on the Inbox")

    -- One Setup of the receiver: MATE misses 3 potions (Default) and 5 food (Raid).
    check(#buttons("Setup") == 0, "no choice of a Setup for a character with one")
    do
      local function run() for _ = 1, 12 do wait(0.1) end end
      local raid = store:NewSetupWith(MATE, "Raid", { FOOD })
      local foodBefore, wantBefore, bankBefore = bags[FOOD], App.Want(FOOD), mate.bankTabs
      mate.bankTabs = nil
      bags[FOOD] = 60
      App.SetWant(FOOD, 6)
      store:Remove(MATE, FOOD, store:DefaultIndex(MATE))
      bag, mail = { { itemID = POTION, stackCount = 9 }, { itemID = FOOD, stackCount = 40 } }, {}
      SendMailNameEditBox:SetText("")
      fireEvent("BAG_UPDATE_DELAYED")
      click(tab)
      local function mateRow() for _, w in ipairs(widgets) do if w.mailRow and w:IsVisible() and w.name.text == MATE then return w end end end
      local all = mateRow().amount.text
      check(all == "8 / 8" and mateRow().setup:IsVisible(), "a character with two Setups has a Setup button, its line counts both")
      click(mateRow().setup)
      check(root.items[2].text == "Raid (5 / 5)" and root.items[3].text == "Default (3 / 3)" and #root.items == 3, "its menu says how many for each Setup")
      chat = {}
      pick("Raid (5 / 5)")
      run()
      check(SendMailNameEditBox:GetText() == MATE and inMail(FOOD) == 5 and inMail(POTION) == 0 and sent == 0 and not mateRow()
        and chatHas("Mail to " .. MATE .. " (Raid): 5 items put in."), "one Setup fills in only its Snacks")
      click(tab)
      click(mateRow().setup)
      pick("Default (3 / 3)")
      run()
      check(inMail(FOOD) == 5 and inMail(POTION) == 3 and sent == 0, "a second Setup joins the first in the same mail")
      click(tab)
      click(mateRow().setup)
      chat = {}
      pick("Raid (5 / 5)")
      run()
      check(inMail(FOOD) == 5 and chatHas("in the mail already"), "the same Setup again adds nothing")
      chat = {}
      App.FillMail({ all = true }, MATE, "Gone")
      check(inMail(FOOD) == 5 and chatHas("Nothing to mail to " .. MATE .. " for Gone."), "a Setup with nothing to send says so, whatever is in the mail")
      -- Another Want in each Setup: Raid wants 5 food, Default 2 of the same.
      store:Add(MATE, FOOD, store:DefaultIndex(MATE))
      store:SetWant(MATE, FOOD, 2, "Default")
      mail, bag = {}, { { itemID = POTION, stackCount = 9 }, { itemID = FOOD, stackCount = 40 } }
      SendMailNameEditBox:SetText("")
      fireEvent("BAG_UPDATE_DELAYED")
      click(tab)
      check(mateRow().amount.text == "8 / 8", "all Setups together: the highest Want, not the sum")
      click(mateRow().setup)
      pick("Default (5 / 5)")
      run()
      check(inMail(FOOD) == 2 and inMail(POTION) == 3, "a Setup is mailed up to its own Want")
      click(tab)
      click(mateRow().setup)
      pick("Raid (5 / 5)")
      run()
      check(inMail(FOOD) == 5, "another one then adds only what it wants more")
      store:Remove(MATE, FOOD, store:DefaultIndex(MATE))
      -- The Shopping page's menu: Fill mail goes by its Setup too.
      mail, bag = {}, { { itemID = POTION, stackCount = 9 }, { itemID = FOOD, stackCount = 40 } }
      SendMailNameEditBox:SetText("")
      chooseShop(MATE, "Raid")
      fill()
      check(inMail(FOOD) == 5 and inMail(POTION) == 0, "Fill mail on the Shopping page takes the Setup picked there")
      chooseShop(nil, nil, true)
      store:Add(MATE, FOOD, store:DefaultIndex(MATE))
      store:DeleteSetup(MATE, raid)
      bags[FOOD], mate.bankTabs = foodBefore, bankBefore
      App.SetWant(FOOD, wantBefore)
      SendMailNameEditBox:SetText("")
    end
    click(tab)
    bag, mail = {}, {}
    fireEvent("BAG_UPDATE_DELAYED")
    wait(0.2)
    check(mailRow().amount.text == "0 / 3", "what is only in the bank shows as not in the bags")
    store:SetWant(MATE, POTION, 0)
    fireEvent("MAIL_SEND_SUCCESS")
    wait(0.2)
    check(visibleText("Nothing to send.") and not mailRow(), "with all sent the list says so")
    fireEvent("MAIL_CLOSED")
    open = false
    check(not visibleText("Nothing to send.") and not tab.lit and tab.text == "SnackBar", "it goes with the mail window")
    store:SetWant(MATE, POTION, 5)
    _G.C_Container, _G.ClearCursor, _G.CursorHasItem = old, oldClear, nil
    MailFrame:Hide()
    _G.MailFrame, _G.MailFrameTab1, _G.MailFrameTab2, _G.MailFrameTab_OnClick = nil, nil, nil, nil
    _G.PanelTemplates_SelectTab, _G.PanelTemplates_DeselectTab = nil, nil
    _G.SendMailFrame, _G.SendMailNameEditBox, _G.SendMailSubjectEditBox = nil, nil, nil
    _G.ClickSendMailItemButton, _G.GetSendMailItem, _G.SendMail = nil, nil, nil
  end

  -- A cheaper Twin: the hint under a food's name, and the swap by a click on it.
  do
    local FLANK, SWIFT = 250069, 250072
    ITEMS[FLANK] = { name = "Flank au Poivre", sub = 5, spell = 433, spellName = "Food", class = 0, quality = 1 }
    ITEMS[SWIFT] = { name = "Swiftstrike Steak", sub = 5, spell = 433, spellName = "Food", class = 0, quality = 1, level = 45 }
    loaded[FLANK], loaded[SWIFT] = true, true
    local function hint()
      for _, w in ipairs(widgets) do
        if w.kind == "Button" and w:IsVisible() and w.label and type(w.label.text) == "string"
          and (w.label.text:find("^Cheaper: ") or w.label.text:find("^On sale: ")) then return w end
      end
    end
    chooseShop()
    App.SetSetting("twins", false) -- only the food picked counts: the hint offers the swap
    local default = App.Setups()[#App.Setups()].name
    App.Add(FLANK, #App.Setups())
    App.SetWant(FLANK, 20)
    prices[FLANK], prices[SWIFT] = 1000, 400
    Tab.Refresh()
    check(hint() and hint().label.text == "Cheaper: Swiftstrike Steak, 60% less" and hint().parent.itemID == FLANK,
      "a food with a cheaper Twin says so under its name")
    hint().scripts.OnEnter(hint())
    check(tooltip[1] == "The same Buff: +20 Agility" and tip("Swiftstrike Steak | " .. snackNs.Style.Coins("4s") .. " each")
      and tip("Click: Swiftstrike Steak takes its place in every Setup, with its Want."), "its tooltip lists the Twins and their prices")
    prices[SWIFT] = 1000
    Tab.Refresh()
    check(not hint(), "none when the Twin costs as much")
    prices[SWIFT], bags[FLANK] = 400, 20
    Tab.Refresh()
    check(not hint(), "nor when nothing is to be bought")
    bags[FLANK], prices[FLANK] = nil, nil
    Tab.Refresh()
    check(hint() and hint().label.text == "On sale: Swiftstrike Steak", "a food without a price names a Twin that has one")
    prices[FLANK] = 1000
    chooseShop(nil, nil, true)
    chat = {}
    click(hint())
    check(App.Want(FLANK) == 20 and #chat == 0, "for all characters the hint only tells")
    chooseShop()
    chat = {}
    click(hint())
    local has = {}
    for _, id in ipairs(App.List(#App.Setups())) do has[id] = true end
    check(has[SWIFT] and not has[FLANK] and App.Want(SWIFT) == 20 and App.Want(FLANK) == 0 and not hint()
      and chatHas("Swiftstrike Steak takes the place of Flank au Poivre in every Setup."), "a click swaps the Twin in, with the Want")
    check(wantBox(SWIFT) and wantBox(SWIFT):GetText() == "20" and default == App.Setups()[#App.Setups()].name, "the page shows the Twin now")
    App.SetWant(SWIFT, 0)
    App.Remove(SWIFT, #App.Setups())
    prices[FLANK], prices[SWIFT] = nil, nil
    App.SetSetting("twins", true)
    Tab.Refresh()
  end

  -- Twins count as one: a food stands for every food of the very same Well Fed.
  do
    local FLANK, SWIFT = 250069, 250072
    local function hint(text)
      for _, w in ipairs(widgets) do
        if w.kind == "Button" and w:IsVisible() and w.label and w.label.text == text then return w end
      end
    end
    local function row()
      for _, r in ipairs((App.ShoppingRows())) do if r.itemID == FLANK then return r end end
    end
    local function onBar()
      for i = 1, 40 do
        local b = barButton(i)
        if b and b:IsShown() and b.itemID == FLANK then return b end
      end
    end
    chooseShop()
    check(snackNs.Snacks.DEFAULTS.twins == true and App.Settings().twins == true, "Twins count as one is on at first")
    App.Add(FLANK, App.active)
    App.SetWant(FLANK, 20)
    prices[FLANK], prices[SWIFT] = 1000, 400
    bags[SWIFT] = 5
    fireEvent("BAG_UPDATE_DELAYED")
    Tab.Refresh()
    -- The Shopping page: counted together, the cheapest bought.
    local r = row()
    check(r.bags == 5 and r.buy == 15 and r.cost == 15 * 400 and r.buys.itemID == SWIFT, "the Twin in the bags counts, and the cheapest is bought")
    check(hint("Buys the cheapest: Swiftstrike Steak") and not hint("Cheaper: Swiftstrike Steak, 60% less"), "the page says which food is bought")
    hint("Buys the cheapest: Swiftstrike Steak").scripts.OnEnter(hint("Buys the cheapest: Swiftstrike Steak"))
    check(tooltip[1] == "The same Buff: +20 Agility" and tip("Swiftstrike Steak  (you have 5) | " .. snackNs.Style.Coins("4s") .. " each")
      and tip("Flank au Poivre | " .. snackNs.Style.Coins("10s") .. " each"), "its tooltip lists the Twins, their prices and how many you have")
    local plan = snackNs.Shopping.Plan((App.ShoppingRows()))
    local bought
    for _, b in ipairs(plan.buy) do if b.itemID == SWIFT then bought = b end end
    check(bought and bought.name == "Swiftstrike Steak" and bought.amount == 15, "the Shopping List looks the cheapest Twin up")
    bags[FLANK] = 20
    fireEvent("BAG_UPDATE_DELAYED")
    Tab.Refresh()
    check(row().buy == 0 and hint("Counts 5 Swiftstrike Steak"), "with enough of them together nothing is bought; the page names the Twin counted")
    -- The Bar: one count, and a click eats the leftovers first.
    local b = onBar()
    check(b and b.count.text == "25", "the Bar counts the food and its Twin together")
    check(b:GetAttribute("item") == "item:" .. SWIFT and b.icon.texture == "icon" .. SWIFT, "a click eats the Twin there are fewer of, and its icon shows")
    do -- its place in the bags is looked up by the Twin it uses, and given back to it
      local was, asked = snackNs.Game.FewestSlot, nil
      snackNs.Game.FewestSlot = function(id) asked = id return "0 9" end
      b.scripts.PreClick(b, "LeftButton", false)
      local during = b:GetAttribute("item")
      b.scripts.PostClick(b, "LeftButton", false)
      snackNs.Game.FewestSlot = was
      check(asked == SWIFT and during == "0 9" and b:GetAttribute("item") == "item:" .. SWIFT, "a click looks for the place of the Twin it eats, not of the food picked")
    end
    b.scripts.OnEnter(b)
    check(tip("25 in bags (20 Flank au Poivre, 5 Swiftstrike Steak), no Buff"), "the tooltip names what is in the bags")
    b.scripts.OnLeave(b)
    -- In combat the button keeps its food; after it the next one.
    inCombat = true
    bags[SWIFT] = nil
    fireEvent("BAG_UPDATE_DELAYED")
    check(b:GetAttribute("item") == "item:" .. SWIFT and b.count.text == "20" and b.icon.texture == "icon" .. SWIFT,
      "in combat the button keeps its food and icon")
    inCombat = false
    fireEvent("PLAYER_REGEN_ENABLED")
    b = onBar()
    check(b:GetAttribute("item") == "item:" .. FLANK and b.icon.texture == "icon" .. FLANK, "after combat a click eats the food picked, the last left")
    -- Both on the Setup: one icon.
    App.Add(SWIFT, App.active)
    local shown = 0
    for _, id in ipairs(App.List()) do if id == FLANK or id == SWIFT then shown = shown + 1 end end
    check(shown == 1 and #App.List(App.active) == #App.List() + 1, "two Twins on a Setup are one icon on the Bar")
    -- The one row of both: a number typed there holds, lower than the Twin's own and none too.
    do
      local setup = App.Setups()[App.active].name
      local function typed(text)
        local box = wantBox(FLANK) or wantBox(SWIFT)
        box.scripts.OnEditFocusGained(box)
        box:SetText(text)
        box.scripts.OnTextChanged(box, true)
        box.scripts.OnEditFocusLost(box)
        return (wantBox(FLANK) or wantBox(SWIFT)):GetText()
      end
      local function apart(a, b) store:SetWant(me, FLANK, a) store:SetWant(me, SWIFT, b) Tab.Refresh() end
      apart(20, 40)
      check(wantBox(FLANK):GetText() == "40", "the row of two Twins shows the higher Want")
      check(typed("30") == "30", "a lower number typed there holds")
      apart(20, 40)
      check(typed("0") == "" and App.Want(SWIFT) == 0, "so does 0")
      apart(20, 40)
      check(typed("") == "" and App.Want(FLANK) == 0 and App.Want(SWIFT) == 0, "and an emptied box")
      -- The Twin on another Setup than the food.
      local i = store:NewSetupWith(me, "Twin", { SWIFT })
      App.Remove(SWIFT, App.active)
      apart(20, 40)
      check(typed("") == "" and App.Want(SWIFT) == 0, "also when the Twin is on another Setup")
      store:SetWant(me, SWIFT, 12, "Twin")
      local wants = App.SetupWants(FLANK)
      check(#wants == 2 and App.SetWant(FLANK, 9, nil, setup) and App.Want(SWIFT, nil, "Twin") == 12,
        "a number for one Setup leaves the Twin on another alone, and the tooltip knows both Setups")
      check(typed("0") == "" and App.Want(SWIFT, nil, "Twin") == 0, "0 under All Setups takes a Setup's own away")
      App.DeleteSetup(i)
      App.SetWant(FLANK, 20)
    end
    -- Well Fed from the Twin is the Snack's Buff.
    bags[SWIFT] = 2
    fireEvent("BAG_UPDATE_DELAYED")
    addBuff(1248420, "Well Fed", 900)
    b = onBar()
    check(App.Cell(FLANK).active and b.time:IsShown() and b.time.text == "15m", "Well Fed of its stat is its Buff")
    dropBuff("Well Fed")
    -- A Twin the character can't eat yet (its level) is neither counted nor eaten.
    _G.UnitLevel = function() return 40 end
    fireEvent("BAG_UPDATE_DELAYED")
    b = onBar()
    check(b.count.text == "20" and b:GetAttribute("item") == "item:" .. FLANK, "a Twin above the character's level is left out on the Bar")
    _G.UnitLevel = nil
    fireEvent("BAG_UPDATE_DELAYED")
    check(onBar().count.text == "22" and onBar():GetAttribute("item") == "item:" .. SWIFT, "and counts again once it can be eaten")
    -- Off: only the food picked counts.
    App.SetSetting("twins", false)
    b = onBar()
    check(b.count.text == "20" and b:GetAttribute("item") == "item:" .. FLANK and App.ShoppingRows()[#App.ShoppingRows()].counted == nil,
      "with the switch off only the food picked counts")
    App.SetSetting("twins", true)
    bags[FLANK], bags[SWIFT], prices[FLANK], prices[SWIFT] = nil, nil, nil, nil
    App.SetWant(FLANK, 0)
    App.Remove(FLANK, App.active)
    fireEvent("BAG_UPDATE_DELAYED")
    Tab.Refresh()
  end

  -- A Want of its own for one Setup, typed on the Shopping page.
  do
    local i = store:NewSetupWith(me, "Dive", { POTION })
    local before = App.Want(POTION)
    local function type_(text)
      local box = wantBox(POTION)
      box.scripts.OnEditFocusGained(box)
      box:SetText(text)
      box.scripts.OnEditFocusLost(box)
    end
    chooseShop(nil, "Dive")
    check(wantBox(POTION):GetText() == tostring(before), "a Setup shows the Want for all Setups at first")
    type_(tostring(before))
    check(not App.SetupWants(POTION)[1].own, "a box only clicked into sets nothing")
    type_("33")
    check(App.Want(POTION, nil, "Dive") == 33 and App.Want(POTION) == 33 and App.Want(POTION, nil, App.Setups()[#App.Setups()].name) == before
      and wantBox(POTION):GetText() == "33", "a number typed for one Setup is for it alone")
    local box = wantBox(POTION)
    box.scripts.OnEnter(box)
    check(tip("Dive: 33"), "its tooltip says the number of each Setup")
    type_("0")
    check(App.Want(POTION, nil, "Dive") == 0 and wantBox(POTION):GetText() == "0" and App.Want(POTION) == before, "0 is a number too")
    type_("")
    check(App.Want(POTION, nil, "Dive") == before and wantBox(POTION):GetText() == tostring(before), "emptied it goes back to the one for all")
    type_("33")
    chooseShop()
    check(wantBox(POTION):GetText() == "33", "All Setups shows the highest")
    type_("7")
    check(App.Want(POTION, nil, "Dive") == 7 and App.Want(POTION) == 7, "a number typed there is for every Setup")
    App.SetWant(POTION, 33, nil, "Dive")
    Tab.Refresh()
    box = wantBox(POTION)
    box.scripts.OnEditFocusGained(box)
    box.scripts.OnTextChanged(box, true) -- the same number typed again
    box.scripts.OnEditFocusLost(box)
    check(App.Want(POTION, nil, App.Setups()[#App.Setups()].name) == 33 and not App.SetupWants(POTION)[1].own,
      "the highest number typed again under All Setups is for every Setup too")
    App.SetWant(POTION, before)
    store:DeleteSetup(me, i)
    chooseShop(nil, nil, true)
  end

  -- The button at the auction house.
  do
    local function ahButton() for _, w in ipairs(widgets) do if rawget(w, "auctionButton") and w:IsVisible() then return w end end end
    fireEvent("AUCTION_HOUSE_SHOW")
    wait(0.1)
    check(not ahButton(), "no auction house window, no button")
    CreateFrame("Frame", "AuctionHouseFrame")
    local v1 = Auctionator.API.v1
    Auctionator.API.v1 = nil
    fireEvent("AUCTION_HOUSE_SHOW")
    wait(0.1)
    check(not ahButton(), "nor without Auctionator")
    Auctionator.API.v1 = v1
    fireEvent("AUCTION_HOUSE_SHOW")
    wait(0.1)
    local ah = ahButton()
    check(ah and ah.parent ~= AuctionHouseFrame, "a button at the auction house, on a frame of our own")
    click(ah)
    local n = snackNs.Shopping.Total((App.ShoppingRows({ who = MATE }))).buy
    check(n > 0 and root.items[2].text:find("^All Setups %(") ~= nil, "its menu says how much is to buy")
    chat, lists.SnackBar = {}, nil
    pick(MATE, "All Setups (" .. n .. " to buy)")
    check(#lists.SnackBar == n and #chat == 1 and chatHas("on the Auctionator list"), "a click writes the list for that character")
    check(#buttons("All characters") == 1, "the Shopping page stays on what it showed")
    AuctionHouseFrame:Hide()
    _G.AuctionHouseFrame = nil
  end

  click(buttons("All characters")[1])
  pick("All Setups")
  check(#buttons("Fill mail") == 0, "no Fill mail for my own Snacks")
  check(#wantBoxes() == #App.AllSnacks() and not visibleText("Missing") and wantBox(POTION).text == "4", "back to my own from all")
  click(buttons("All Setups")[1])
  pick("All characters")
  _G.Syndicator = nil
  Tab.Refresh()
  check(#wantBoxes() == #App.AllSnacks(), "without Syndicator All characters falls back to my own")
  chat = {}
  SlashCmdList.SNACKBAR("shop all")
  check(chatHas("needs the addon Syndicator"), "/snack shop all without Syndicator says what it needs")
  _G.Syndicator = { API = { GetAllCharacters = function() return { BANKER .. "-PvE" } end,
    GetByCharacterFullName = function() return data end } }
  SnackBarDB.characters[MATE] = nil
  Tab.Refresh()

  click(buttons("All Setups")[1])
  pick(BANKER, "All Setups")
  _G.Syndicator = nil
  Tab.Refresh()
  check(#wantBoxes() == #App.AllSnacks(), "without its data the page falls back to my own")
  SnackBarDB.characters[BANKER], _G.MenuUtil = nil, nil
  App.SetWant(FOOD, 0)
  App.SetWant(FLASK, 0)
  App.SetWant(POTION, 0)
  _G.Auctionator = nil
  tabPage().OmnyResize(838, 489)
  subTab("Shopping")
  subTab("Setups")
end

check(not chatHooked, "SnackBar hooks none of the chat's functions")

-- Dragging a Snack or a Setup to another place, and their right-click menus.
do
  local App, Tab = snackNs.App, snackNs.Tab
  local ME = "Omny Bonk"
  local function setupNames()
    local out = {}
    for i, s in ipairs(SnackBarDB.characters[ME].setups) do out[i] = s.name end
    return table.concat(out, ",")
  end
  SlashCmdList.SNACKBAR("")
  subTab("Setups")
  while #SnackBarDB.characters[ME].setups < 4 do newSetup() end
  local names = {}
  for i, s in ipairs(SnackBarDB.characters[ME].setups) do names[i] = s.name end
  local n = #names
  click(setupRow(names[1]))
  local list = SnackBarDB.characters[ME].setups[1]
  list.snacks = { FOOD, POTION, FLASK }
  App.Changed()

  local snackRow = tile
  local tick = Tab.dragDriver
  check(tick ~= nil and not tick:IsShown(), "nothing follows the mouse while no row is held")
  -- The rows of a list are 30 high from 500 down, 200 wide from x = 100.
  local function box(first)
    first.box = { 100, 300, 500, 470 }
    first.sizeW = 200
    first.GetEffectiveScale = function() return 1 end
  end
  local saved, savedCursor, mouseX, mouseY, cursorName = GetCursorPosition, SetCursor, 150, 0, nil
  _G.GetCursorPosition = function() return mouseX, mouseY end
  _G.SetCursor = function(name) cursorName = name; return true end
  local function mouseAt(gap, step) mouseY = 500 - gap * step end
  local function step(row) -- the height the layout gave the rows of its list
    local second
    for _, w in ipairs(widgets) do
      if w ~= row and w.parent == row.parent and w.kind == row.kind and w.point and w.point[1] == "TOPLEFT"
        and row.point and w.point[2] == row.point[2] and (second == nil or w.point[3] > second) and w.point[3] < row.point[3] then
        second = w.point[3]
      end
    end
    return row.point[3] - second
  end

  -- A Snack: the Bars' boxes are as wide as the page and start at x = 100, the first at 500.
  local function boxBars()
    local top = 500
    for n = 1, 4 do
      local square = plus(n)
      if square then
        local row = square.parent
        row.box, row.GetEffectiveScale = { 100, 700, top, top - row.sizeH }, function() return 1 end
        top = top - row.sizeH - 6
      end
    end
    local ghost = buttons("+ Add Bar " .. App.Bars() + 1)[1]
    if ghost then ghost.box, ghost.GetEffectiveScale = { 100, 700, top, top - ghost.sizeH }, function() return 1 end end
  end
  boxBars()
  local function overGap(gap, n) -- before the (gap + 1)-th icon of Bar n
    local b = plus(n).parent.box
    mouseX, mouseY = b[1] + 40 + gap % 12 * 46 + 2, b[3] - 5 - math.floor(gap / 12) * 46 - 20
  end
  local grabbed = snackRow(FLASK)
  grabbed.scripts.OnMouseDown(grabbed, "LeftButton")
  check(tick:IsShown() and not Tab.heldFrame:IsShown(), "a Snack just pressed is not in hand yet")
  tick.scripts.OnUpdate(tick, 0.25)
  check(Tab.heldFrame:IsShown() and cursorName == "UI_MOVE_CURSOR", "held a moment it gets a frame and the arrow cross")
  grabbed.scripts.OnMouseUp(grabbed, "LeftButton")
  check(not Tab.heldFrame:IsShown() and not tick:IsShown() and cursorName == nil, "letting go without moving drops the frame")
  grabbed.scripts.OnMouseDown(grabbed, "LeftButton")
  grabbed.scripts.OnDragStart(grabbed)
  overGap(0)
  tick.scripts.OnUpdate(tick, 0.01)
  check(plus(1).fill.alpha == 0.15, "the + square lights up while a Snack is dragged")
  check(Tab.dropLine:IsShown() and grabbed.alpha == 0.25, "a dragged Snack fades and a line shows where it goes")
  grabbed.scripts.OnDragStop(grabbed)
  check(table.concat(snacks(1), ",") == table.concat({ FLASK, FOOD, POTION }, ",") and not Tab.dropLine:IsShown(),
    "let go at the start it is first")
  grabbed = snackRow(FLASK)
  check(grabbed.alpha == 1, "and no longer faded")
  grabbed.scripts.OnDragStart(grabbed)
  overGap(2)
  tick.scripts.OnUpdate(tick, 0.01)
  grabbed.scripts.OnDragStop(grabbed)
  check(table.concat(snacks(1), ",") == table.concat({ FOOD, FLASK, POTION }, ","), "let go after the second it is second")
  grabbed = snackRow(FLASK)
  grabbed.scripts.OnDragStart(grabbed)
  mouseX = 900
  tick.scripts.OnUpdate(tick, 0.01)
  check(not Tab.dropLine:IsShown(), "beside the Bars there is no line")
  grabbed.scripts.OnDragStop(grabbed)
  check(table.concat(snacks(1), ",") == table.concat({ FOOD, FLASK, POTION }, ",") and snackRow(FLASK).alpha == 1,
    "let go beside them nothing moves")
  grabbed = snackRow(FLASK)
  grabbed.scripts.OnDragStart(grabbed)
  overGap(0)
  tick.scripts.OnUpdate(tick, 0.01)
  subTab("Settings")
  subTab("Setups")
  check(not Tab.dropLine:IsShown() and not tick:IsShown() and table.concat(snacks(1), ",") == table.concat({ FOOD, FLASK, POTION }, ","),
    "another sub-tab ends a drag")
  grabbed.scripts.OnDragStop(grabbed)

  -- The + square: the end of its Bar, and the only place of an empty one. (Run
  -- after the tests of several Bars, which begin with the first one alone.)
  snackNs.barDrags = function()
    local cursorNow = GetCursorPosition
    _G.GetCursorPosition = function() return mouseX, mouseY end
    SlashCmdList.SNACKBAR("")
    subTab("Setups")
    Tab.Select(1)
    tabPage().OmnyResize(838, 489)
    SnackBarDB.characters[ME].setups[1].snacks = { FOOD, FLASK, POTION }
    App.Pin(App.Setups()[1].name) -- the one on the page is on screen too
    App.Changed()
    SlashCmdList.SNACKBAR("bars add")
    check(plus(2) and #removeBars() == 2, "a second Bar has a row with its own + square, and each can be removed")
    -- In the client a frame that takes the mouse at the same level can take a click from the icon it holds.
    local rowLevel = math.max(plus(1).parent:GetFrameLevel(), plus(2).parent:GetFrameLevel())
    local over = true
    for _, b in ipairs({ tile(FOOD), tile(POTION), plus(1), plus(2), removeBars()[1], removeBars()[2], buttons("By kind")[1] }) do
      over = over and b:GetFrameLevel() > rowLevel
    end
    check(over, "icons and buttons lie above the rows of the Bars, which take drops")
    boxBars()
    grabbed = snackRow(FOOD)
    grabbed.scripts.OnDragStart(grabbed)
    overGap(0, 2)
    tick.scripts.OnUpdate(tick, 0.01)
    check(plus(2).fill.alpha == 0.4 and plus(1).fill.alpha == 0.15 and not Tab.dropLine:IsShown(), "the square aimed at is lit most")
    grabbed.scripts.OnDragStop(grabbed)
    check(App.BarOf(FOOD, 1) == 2 and App.BarOf(FLASK, 1) == 1 and plus(2).fill.alpha == 0, "let go on it the Snack is on that Bar")
    boxBars()
    grabbed = snackRow(POTION)
    grabbed.scripts.OnDragStart(grabbed)
    overGap(0, 2)
    tick.scripts.OnUpdate(tick, 0.01)
    grabbed.scripts.OnDragStop(grabbed)
    check(App.BarOf(POTION, 1) == 2 and table.concat(snacks(1), ",") == table.concat({ POTION, FOOD, FLASK }, ","), "before the first of the other Bar: there, in that order")
    boxBars()
    grabbed = snackRow(POTION)
    grabbed.scripts.OnDragStart(grabbed)
    overGap(2, 2)
    tick.scripts.OnUpdate(tick, 0.01)
    grabbed.scripts.OnDragStop(grabbed)
    check(App.BarOf(POTION, 1) == 2 and table.concat(snacks(1), ",") == table.concat({ FOOD, POTION, FLASK }, ","), "on the square of its own Bar it is the last there")
    openPicker("Common", 2)
    check(visibleText("Add to Bar 2") and plus(2).fill.alpha == 0.4, "a click on the square opens the picker for its Bar")
    click(bagIcon(13452))
    check(App.BarOf(13452, 1) == 2 and tile(13452).barNumber == 2, "what is picked goes there")
    cursor = BREAD
    plus(2).scripts.OnReceiveDrag(plus(2))
    check(App.BarOf(BREAD, 1) == 2 and cursor == nil, "and so does an item from the bags dropped on it")
    local area = Tab.addArea
    local was, over = area.point[2], true
    area.IsMouseOver = function() return over end
    area.scripts.OnUpdate(area, 0.01)
    check(area.follow and area.point[2] == was, "while the mouse is over the picker it stays where it is")
    over = false
    area.scripts.OnUpdate(area, 0.01)
    check(not area.follow and area.point[2] > was, "then it follows the + square")
    click(plus(2))
    check(#buttons("Common") == 0, "another click closes it")
    openPicker("Common", 1)
    local row = plus(1).parent
    row.scripts.OnMouseUp(row, "LeftButton")
    check(#buttons("Common") == 0, "and so does a click beside it")
    click(tile(FLASK))
    check(#buttons("More...") == 1, "a click on a Snack shows its card")
    row.scripts.OnMouseUp(row, "LeftButton")
    check(#buttons("More...") == 0, "a click beside it closes that too")
    -- A right-click opens a menu; Remove takes the Snack off at once, Undo brings it back.
    do
      local function right(id)
        return menuOf(function()
          local b = tile(id)
          b.scripts.OnMouseDown(b, "RightButton")
          b.scripts.OnMouseUp(b, "RightButton")
        end)
      end
      local before, barWas = table.concat(snacks(1), ","), App.BarOf(POTION, 1)
      local function undo() return buttons("Undo")[1] end
      while undo() do table.remove(App.store.removed); Tab.Refresh() end
      local menu = right(POTION)
      check(#snacks(1) == 5 and menu.names[1] == "Major Mana Potion" and menu.names[2] == "Details" and menu.names[3] == "Move to Bar"
        and menu.names[#menu.names] == "Remove", "a right-click opens the Snack's menu and removes nothing yet")
      menu.Details()
      check(#buttons("More...") == 1, "Details shows its card")
      inCombat = true
      right(POTION).Remove()
      inCombat = false
      fireEvent("PLAYER_REGEN_ENABLED")
      check(#snacks(1) == 4 and not tile(POTION) and #buttons("More...") == 0, "Remove takes it off at once, also from a menu left open into a fight")
      undo().scripts.OnEnter(undo())
      check(tooltip[2]:find("^Brings .+ back"), "Undo says what it brings back: " .. tooltip[2])
      click(undo())
      check(table.concat(snacks(1), ",") == before and App.BarOf(POTION, 1) == barWas and not undo(), "Undo: the Snack is at its old place")
      -- A Bar with what was on it.
      App.NameBar(1, "Raid food", 1)
      App.SetBarSetting(1, "orientation", "vertical", 1)
      App.SetBarSetting(2, "orientation", "horizontal", 1)
      local bars = {}
      for _, id in ipairs(snacks(1)) do bars[id] = App.BarOf(id, 1) end
      App.RemoveBar(1, 1)
      check(App.Bars(1) == 1 and App.BarName(1, 1) == "Bar 1", "(a Bar is removed)")
      App.AddBar(1)
      App.SetBarOf(FLASK, 2, 1)
      click(undo())
      local kept = true
      for id, n in pairs(bars) do if id ~= FLASK and App.BarOf(id, 1) ~= n then kept = false end end
      check(App.Bars(1) == 3 and App.BarName(1, 1) == "Raid food" and App.BarSettings(1, 1).orientation == "vertical"
        and App.BarSettings(2, 1).orientation == "horizontal" and kept and App.BarOf(FLASK, 1) == 3 and table.concat(snacks(1), ",") == before,
        "Undo brings a Bar back with its name, direction and Snacks; one moved since stays where it is")
      App.RemoveBar(3, 1)
      App.SetBarOf(FLASK, bars[FLASK], 1)
      App.NameBar(1, "", 1)
      App.SetBarSetting(1, "orientation", nil, 1)
      App.SetBarSetting(2, "orientation", nil, 1)
    end
    App.Remove(BREAD, 1)
    App.Remove(13452, 1)
    click(removeBars()[2])
    check(App.Bars() == 2 and visibleText("Remove Bar 2?"), "Remove Bar asks first")
    click(buttons("Cancel")[1])
    check(App.Bars() == 2 and not visibleText("Remove Bar 2?"), "Cancel keeps it")
    click(removeBars()[2])
    do -- the Conditions switch to a new Setup with as many Bars while the question is open
      local other, was = App.store:NewSetupWith(snackNs.Game.Character(), "Meanwhile", { POTION }, 1), Tab.Selected
      local function named(title) for k, v in ipairs(App.Setups()) do if v.name == title then return k end end end
      Tab.Selected = function() return named("Meanwhile") end
      local yes = buttons("Remove")[#buttons("Remove")]
      check(other and App.Bars(named("Meanwhile")) == 2, "another Setup has as many Bars")
      yes.scripts.OnClick(yes)
      check(App.Bars(named("Meanwhile")) == 2, "a switch meanwhile does not take the other Setup's Bar")
      Tab.Selected = was
      App.store:DeleteSetup(snackNs.Game.Character(), named("Meanwhile"))
      Tab.Refresh()
    end
    check(App.Bars() == 1 and App.BarOf(FOOD, 1) == 1 and not plus(2), "Remove takes the Bar away")
    click(buttons("+ Add Bar 2")[1])
    check(App.Bars() == 2 and plus(2), "the empty Bar at the end adds one")
    -- A click on a Bar's name gives it one of its own, used wherever the Bar is named.
    do
      local function name(n, text, how)
        Tab.StartBarName(n)
        local box = Tab.barNameBox
        check(box:IsShown(), "a click on the name opens a box")
        if text then box:SetText(text) end
        box.scripts[how or "OnEnterPressed"](box)
        if box:IsShown() then box.scripts.OnEditFocusLost(box) end
        check(not box:IsShown(), "and it closes again")
      end
      name(2, "Raid food")
      check(App.BarName(2) == "Raid food" and visibleText("Raid food") and not visibleText("Bar 2") and own().barNames[2] == "Raid food",
        "the name typed stands beside the Bar")
      check(anchorOf("SnackBar.Bar2").label:find("^Raid food %("), "Move... lists it by its name")
      click(tile(FOOD))
      check(#buttons("To Raid food") == 1, "the card of a Snack names it")
      click(tile(FOOD))
      click(plus(2))
      check(visibleText("Add to Raid food"), "so does the popup of its + square")
      click(plus(2))
      click(removeBars()[2])
      check(visibleText("Remove Raid food?"), "and the question before it goes")
      click(buttons("Cancel")[1])
      name(2, "Other", "OnEscapePressed")
      check(App.BarName(2) == "Raid food", "Escape keeps the old name")
      name(2, "")
      check(App.BarName(2) == "Bar 2" and visibleText("Bar 2"), "an empty name brings Bar 2 back")
    end
    -- Let go of on the empty Bar a Snack starts a new one.
    boxBars()
    local ghost = buttons("+ Add Bar 3")[1]
    grabbed = snackRow(POTION)
    grabbed.scripts.OnDragStart(grabbed)
    mouseX, mouseY = ghost.box[1] + 300, ghost.box[3] - 20
    tick.scripts.OnUpdate(tick, 0.01)
    check(ghost.fill.alpha == 0.4, "the empty Bar is lit under a Snack")
    grabbed.scripts.OnDragStop(grabbed)
    check(App.Bars() == 3 and App.BarOf(POTION, 1) == 3 and tile(POTION).barNumber == 3, "and starts with it once let go of")
    App.RemoveBar()
    -- The first Bar can go too: the second is Bar 1 then, where it was on screen.
    App.SetBarOf(FOOD, 2, 1)
    SlashCmdList.SNACKBAR("bars add")
    App.SetBarOf(POTION, 3, 1)
    local _, _, _, x2, y2 = OmnyForeverSnackBar2:GetPoint(1)
    local _, _, _, x3, y3 = OmnyForeverSnackBar3:GetPoint(1)
    click(removeBars()[1])
    click(buttons("Remove")[#buttons("Remove")])
    local _, _, _, nx, ny = OmnyForeverSnackBar:GetPoint(1)
    local _, _, _, mx, my = OmnyForeverSnackBar2:GetPoint(1)
    check(App.Bars() == 2 and App.BarOf(FLASK, 1) == 1 and App.BarOf(FOOD, 1) == 1 and App.BarOf(POTION, 1) == 2,
      "the first Bar removed: its Snacks are with those of the second, the third is Bar 2")
    check(near(nx, x2) and near(ny, y2) and near(mx, x3) and near(my, y3), "and both stay where they were on screen")
    App.RemoveBar()
    SlashCmdList.SNACKBAR("reset")
    snackNs.fourBars()
    _G.GetCursorPosition = cursorNow
  end

  -- A full Setup: two lines of icons.
  do
    local App, before = snackNs.App, table.concat(snacks(1), ",")
    tabPage().OmnyResize(838, 489)
    local full = {}
    for i = 1, 24 do
      local id = 280000 + i
      ITEMS[id] = { name = "Stew " .. i, sub = 5, spell = 433, spellName = "Food", class = 0, quality = 1 }
      loaded[id] = true
      full[i] = id
    end
    SnackBarDB.characters[ME].setups[1].snacks = { unpack(full, 1, 23) }
    App.Changed()
    App.Add(full[24], 1)
    check(#snacks(1) == 24 and tileCount() == 24 and tile(full[13]).point[3] < tile(full[1]).point[3],
      "a 24th Snack is taken: two lines of icons")
    check(plus(1) == nil, "a full Bar has no + square")
    chat = {}
    App.Add(FLASK, 1)
    check(#snacks(1) == 24 and chatHas("every Bar of the Setup is full"), "a 25th is not while there is one Bar, and it says why")
    snackNs.fullBars = function() -- up to 24 on each of the four Bars; run at the end
      OmnyForever.OpenHub("SnackBar")
      subTab("Setups")
      setupRow(SnackBarDB.characters[ME].setups[1].name).scripts.OnClick(setupRow(SnackBarDB.characters[ME].setups[1].name), "LeftButton")
      tabPage().OmnyResize(838, 489)
      local had = SnackBarDB.characters[ME].setups[1].snacks
      SnackBarDB.characters[ME].setups[1].snacks = { unpack(full) }
      App.Changed()
      local setup, more = SnackBarDB.characters[ME].setups[1], {}
      for i = 1, 73 do
        local id = 290000 + i
        ITEMS[id] = { name = "Soup " .. i, sub = 5, spell = 433, spellName = "Food", class = 0, quality = 1 }
        loaded[id] = true
        more[i] = id
      end
      local wasActive = App.active
      App.Pin(App.Setups()[1].name)
      App.AddBar(1)
      App.Add(FLASK, 1)
      check(#snacks(1) == 25 and App.BarOf(FLASK, 1) == 2, "with a second Bar the next one goes there")
      chat = {}
      check(not App.SetBarOf(FLASK, 1, 1) and chatHas("Bar 1 is full"), "it can't move onto the full one")
      App.Add(more[73], 1, 1)
      check(#snacks(1) == 25, "nor can one be added there")
      App.Remove(FLASK, 1)
      App.AddBar(1); App.AddBar(1)
      for i = 1, 72 do App.Add(more[i], 1) end
      check(#snacks(1) == 96 and App.BarOf(more[24], 1) == 2 and App.BarOf(more[72], 1) == 4 and tileCount() == 96, "96 Snacks on four Bars")
      check(OmnyForeverSnackBar4Button24:IsShown() and not rawget(_G, "OmnyForeverSnackBar4Button25"), "each has its button, and no more are made")
      local low = 0
      for _, w in ipairs(widgets) do
        if w:IsVisible() and rawget(w, "reagentRow") and w.point then
          low = math.max(low, -w.point[3] + w.sizeH)
        end
      end
      check(low <= 371, "all of them fit into the smallest window: " .. low)
      chat = {}
      App.RemoveBar(2, 1)
      check(App.Bars(1) == 4 and chatHas("no room for its Snacks"), "a Bar whose Snacks fit nowhere else stays, and it says why")
      for i = 1, 24 do App.Remove(more[i + 24], 1) end
      check(App.Bars(1) == 4 and #snacks(1) == 72, "the third Bar is empty now")
      App.RemoveBar(2, 1)
      check(App.Bars(1) == 3 and #snacks(1) == 72 and App.BarOf(more[1], 1) == 2, "with room on another Bar its Snacks go there")
      App.Undo(1)
      check(App.Bars(1) == 4 and App.BarOf(more[1], 1) == 2 and App.BarOf(more[49], 1) == 4 and App.store:BarCounts(ME, 1)[3] == 0, "Undo puts them back")
      setup.bars = nil
      setup.snacks = had
      while App.Bars(1) > 1 do App.RemoveBar(nil, 1) end
      App.store.removed = {}
      App.Pin(nil)
      App.Changed()
    end
    snackNs.fourBars = function()
    -- Four Bars and all 24 still end above the bottom of the smallest page; so does the picker.
      local setup = SnackBarDB.characters[ME].setups[1]
      setup.snacks = { unpack(full) }
      App.Changed()
      for _ = 1, 3 do SlashCmdList.SNACKBAR("bars add") end
      for i = 14, 24 do App.SetBarOf(full[i], 2, 1) end
      click(tile(full[1]))
      local low = 0
      for _, w in ipairs(widgets) do
        if w:IsVisible() and w.point and (rawget(w, "plusOf") and w.parent.point or rawget(w, "hint") and rawget(w, "art")) then
          local own = rawget(w, "plusOf") and w.parent or w
          low = math.max(low, -own.point[3] + own.sizeH)
        end
      end
      check(low <= 489 - 34 - 74, "four Bars, all 24 Snacks and the details fit into the smallest window: " .. low)
      openPicker("Common", 4)
      local area = snackNs.Tab.addArea
      check(plus(4) and plus(1) and bagIcon(13452) and area:GetFrameLevel() > plus(4):GetFrameLevel() + 2,
        "all Bars stay in view, the picker lies above them")
      check(area.point[2] > 0 and -area.point[3] + area:GetHeight() <= 489 - 34 - 74 - 10, "beside the + square and within the page")
      click(plus(4))
            while App.Bars() > 1 do App.RemoveBar() end
    end
    -- Down and Up with two rows on the Bar: the first row keeps its place on screen.
    do
      local frame = bar()
      local s = SnackBarDB.settings
      local keep = { grow = s.grow, orientation = s.orientation, layout = s.layout, hideUsed = s.hideUsed, hideEmpty = s.hideEmpty,
        anchor = s.anchor, scale = s.scale, shown = s.shown }
      local position, selected, pinned = own().position, App.active, App.Pinned()
      turnAll("horizontal")
      s.grow, s.orientation, s.layout, s.hideUsed, s.hideEmpty, s.anchor, s.scale = "after", "horizontal", "one", false, false, "center", 100
      App.Pin(App.Setups()[1].name)
      App.Changed()
      -- The box on screen, from the point the Bar is held by.
      local function place()
        local point, _, _, x, y = frame:GetPoint(1)
        local w, h = frame:GetWidth(), frame:GetHeight()
        local top = point:find("TOP") and y or point:find("BOTTOM") and y + h or y + h / 2
        frame.box = { x - w / 2, x + w / 2, top, top - h }
      end
      local function firstRow() return frame.box[3] + barButton(1).point[5] end
      frame.box = { 100, 100 + frame:GetWidth(), 500, 500 - frame:GetHeight() }
      App.Changed()
      place()
      local was = firstRow()
      check(barButton(13):IsShown() and barButton(13).point[5] < barButton(1).point[5], "a full Setup has its second row below the first")
      for _ = 1, 2 do
        App.SetBarSetting(1, "grow", "before")
        place()
        check(near(firstRow(), was) and barButton(13).point[5] > barButton(1).point[5], "After 12 Up: the second row jumps above, the first stays")
        App.SetBarSetting(1, "grow", "after")
        place()
        check(near(firstRow(), was) and barButton(13).point[5] < barButton(1).point[5], "and Down again: the first row has not moved")
      end
      -- Turned and back, near the bottom of the screen, where the client pushes the
      -- long column up: the Bar is where it was, whatever the client says.
      local function icon(i) -- its middle, from the point the Bar is held by
        local point, _, _, x, y = frame:GetPoint(1)
        local left, top = x, y
        if point:find("RIGHT") then left = x - frame:GetWidth() elseif not point:find("LEFT") then left = x - frame:GetWidth() / 2 end
        if point:find("BOTTOM") then top = y + frame:GetHeight() elseif not point:find("TOP") then top = y + frame:GetHeight() / 2 end
        return left + barButton(i).point[4] + s.size / 2, top + barButton(i).point[5] - s.size / 2
      end
      for _, grow in ipairs({ "after", "before" }) do
        for anchor, k in pairs({ start = 1, center = 0, ["end"] = 12 }) do
          App.SetBarSetting(1, "grow", grow)
          App.SetBarSetting(1, "anchor", anchor)
          local _, _, _, x, y = frame:GetPoint(1)
          local ix, iy = icon(math.max(k, 1))
          frame.box = { 0, 1, 1, 0 }
          turnAll("vertical")
          local vx, vy = icon(math.max(k, 1))
          local stays = k == 0 or near(ix, vx) and near(iy, vy)
          turnAll("horizontal")
          check(stays and near(select(4, frame:GetPoint(1)), x) and near(select(5, frame:GetPoint(1)), y),
            "Vertical and back, Anchor " .. anchor .. ", " .. grow .. ": the Bar turns in its place")
        end
      end
      frame.box = nil
      for key, value in pairs(keep) do s[key] = value end
      App.Pin(pinned)
      own().position = position
      App.Changed()
    end

    -- Worth: every line can be reached, the sums stay.
    click(visibleStart("Full buffs").parent)
    local function worthRows()
      local seen, count = {}, 0
      for _, w in ipairs(widgets) do
        if w.itemID and w.price and w.stats and w:IsVisible() then seen[w.itemID] = true; count = count + 1 end
      end
      return seen, count
    end
    local seen, count = worthRows()
    check(Tab.worthBar:IsVisible() and count < 24, "the Worth pane of a full Setup scrolls")
    local panel = Tab.worthBar.parent
    for _ = 1, 30 do
      panel.scripts.OnMouseWheel(panel, -1)
      for id in pairs((worthRows())) do seen[id] = true end
    end
    local all = true
    for _, id in ipairs(full) do all = all and seen[id] == true end
    check(all, "to its last Snack")
    click(buttons("Done")[1])
    local worthButton = visibleStart("Full buffs").parent
    worthButton.scripts.OnEnter(worthButton)
    check(visibleText("click to see them all"), "its tooltip says how many it leaves out")
    worthButton.scripts.OnLeave(worthButton)

    local back = {}
    for id in before:gmatch("%d+") do back[#back + 1] = tonumber(id) end
    SnackBarDB.characters[ME].setups[1].snacks = back
    App.Changed()
  end

  -- A Setup: the tab goes on editing the one it edited.
  local firstSetup = setupRow(names[1])
  mouseX = 150
  box(firstSetup)
  local h = step(firstSetup)
  grabbed = setupRow(names[2])
  grabbed.scripts.OnDragStart(grabbed)
  mouseAt(0, h)
  tick.scripts.OnUpdate(tick, 0.01)
  grabbed.scripts.OnDragStop(grabbed)
  check(setupNames():sub(1, #names[2] + #names[1] + 1) == names[2] .. "," .. names[1] and Tab.Selected() == 2,
    "a Setup dragged to the top has the highest priority; the one edited stays the one edited")
  grabbed = setupRow(names[2])
  grabbed.scripts.OnDragStart(grabbed)
  mouseAt(n, h) -- over the Default
  tick.scripts.OnUpdate(tick, 0.01)
  grabbed.scripts.OnDragStop(grabbed)
  local function all() return SnackBarDB.characters[ME].setups end
  local db = all()
  check(db[n - 1].name == names[2] and db[n].default == true and Tab.Selected() == 1, "dragged onto the Default it is the last before it")
  local before = setupNames()
  grabbed = setupRow("Default")
  grabbed.scripts.OnMouseDown(grabbed, "LeftButton")
  check(not tick:IsShown(), "the Default cannot be picked up")
  grabbed.scripts.OnDragStart(grabbed)
  mouseAt(0, h)
  grabbed.scripts.OnDragStop(grabbed)
  check(setupNames() == before, "nor dragged")
  firstSetup.box = nil
  _G.GetCursorPosition, _G.SetCursor = saved, savedCursor

  -- The menus.
  local function node()
    local nd = { items = {} }
    function nd:CreateTitle(text) self.items[#self.items + 1] = { title = text } end
    function nd:CreateButton(text, fn)
      local child = node()
      child.text, child.fn = text, fn
      self.items[#self.items + 1] = child
      return child
    end
    return nd
  end
  local root
  local function texts(nd)
    local out = {}
    for _, e in ipairs(nd.items) do out[#out + 1] = e.text or ("[" .. e.title .. "]") end
    return table.concat(out, ",")
  end
  local function choose(nd, text)
    for _, e in ipairs(nd.items) do if e.text == text then return e.fn and e.fn() or e end end
    error("no menu entry " .. text, 2)
  end
  local row = snackRow(FLASK)
  root = nil
  local function more(id) -- opens the menu in the details of a Snack
    if #buttons("More...") == 0 or not tile(id).ring:IsShown() then click(tile(id)) end
    click(buttons("More...")[1])
  end
  more(FLASK)
  check(root == nil, "without the game's menus More... does nothing")
  _G.MenuUtil = { CreateContextMenu = function(owner, gen) root = node(); gen(owner, root) end }
  row.scripts.OnMouseUp(row, "LeftButton")
  check(root == nil, "a left click on a Snack opens no menu")
  more(FLASK)
  check(texts(root):find("Move to top,Move to bottom,Copy to", 1, true) and texts(root):sub(-6) == "Remove",
    "More... opens the menu of the Snack: " .. texts(root))
  choose(root, "Move to bottom")
  check(snacks(1)[3] == FLASK, "Move to bottom")
  more(FLASK)
  check(not texts(root):find("Move to bottom", 1, true), "the last Snack has no Move to bottom")
  choose(root, "Move to top")
  check(snacks(1)[1] == FLASK, "Move to top")
  db = all()
  db[2].snacks = {}
  App.Changed()
  more(FLASK)
  choose(choose(root, "Copy to"), db[2].name)
  db = all()
  check(db[2].snacks[1] == FLASK and #snacks(1) == 3, "Copy to puts the Snack on another Setup and keeps it here")
  choose(root, "Remove")
  check(#snacks(1) == 2 and snackRow(FLASK) == nil, "Remove")
  App.Add(FLASK, 1)
  row = snackRow(FLASK)
  row.scripts.OnMouseUp(row, "RightButton")
  choose(root, "Remove")
  check(#snacks(1) == 2 and snackRow(FLASK) == nil, "a right-click opens the same menu")

  local third = db[3].name
  row = setupRow(third)
  row.scripts.OnClick(row, "RightButton")
  check(texts(root) == "[" .. third .. "],Always show it,Rename,Duplicate,Move to top,Move to bottom,Delete" and Tab.Selected() == 1,
    "a right-click on a Setup opens its menu and chooses nothing: " .. texts(root))
  choose(root, "Move to top")
  db = all()
  check(db[1].name == third and Tab.Selected() == 2, "Move to top from the menu")
  choose(root, "Always show it")
  check(App.Pinned() == third, "Always show it from the menu")
  row = setupRow(third)
  row.scripts.OnClick(row, "RightButton")
  check(texts(root):find("Automatic again", 1, true) and not texts(root):find("Move to top", 1, true), "pinned and first: Automatic again, no Move to top")
  choose(root, "Automatic again")
  check(App.Pinned() == nil, "Automatic again")
  choose(root, "Move to bottom")
  db = all()
  check(db[#db - 1].name == third, "Move to bottom stops above the Default")
  local count = #db
  choose(root, "Duplicate")
  db = all()
  check(#db == count + 1 and Tab.Selected() == 1 and #db[1].snacks == #db[count].snacks, "Duplicate starts a Setup with its Snacks and edits it")
  choose(root, "Delete")
  check(visibleText("Delete the Setup \"" .. third .. "\"?"), "Delete asks first")
  click(buttons("Cancel")[1])
  row = setupRow("Default")
  row.scripts.OnClick(row, "RightButton")
  check(not texts(root):find("Delete", 1, true) and not texts(root):find("Move", 1, true), "the Default can be neither moved nor deleted")
  _G.MenuUtil = nil
  -- Back to one Setup beside the Default for what follows.
  while #all() > 2 do App.DeleteSetup(1) end
  Tab.Select(nil)
end

-- Reagents: Shopping lists the class's Reagents with Low at, Auto-buy and Want, kept for the
-- character; which of them show is each Setup's own, on its Reagent Bar.
do
  local App, Tab = snackNs.App, snackNs.Tab
  local ANKH, FISH_OIL = 17030, 17058
  SlashCmdList.SNACKBAR("")
  check(#buttons("Reagents") == 0, "there is no page Reagents")
  check(App.Settings().showReagents == false, "low Reagents do not show until the player wants them")
  App.SetSetting("showReagents", true)
  subTab("Shopping")
  click(buttons("Reagents")[1])
  check(visibleText("The spells of your class use up no items, and you wear no weapon that shoots.") and #App.ReagentRows() == 0, "a warrior has no Reagents, and the page says so")
  classes.player = "SHAMAN"
  ITEMS[ANKH] = ITEMS[ANKH] or { name = "Ankh", class = 5, quality = 1 }
  local spells = { [20608] = true, [546] = true } -- Reincarnation, Water Walking
  _G.IsPlayerSpell = function(id) return spells[id] == true end
  bags[ANKH] = 3
  Tab.Refresh()
  local function row(id)
    for _, r in ipairs(App.ReagentRows()) do if r.id == id then return r end end
  end
  -- What the character saved about its Reagents as an older build left it, or nothing.
  local function forget(saved)
    local c = SnackBarDB.characters[snackNs.Game.Character()]
    c.reagents = saved
    for _, s in ipairs(c.setups) do s.ownBars.reagents = nil end
    c.ownBars.reagents = nil
  end
  local function reagentPage()
    subTab("Shopping")
    click(buttons("Reagents")[1])
  end
  local function widget(id, mark)
    if OmnyForeverHub:IsShown() then
      local there = false
      for _, w in ipairs(widgets) do there = there or w.reagentBox and w.parent:IsVisible() end
      if not there then reagentPage() end
    end
    for _, w in ipairs(widgets) do
      if (w.reagentBox == mark or (mark == "buy" and w.buySwitch)) and w:IsVisible() and w.parent.itemID == id then return w end
    end
  end
  check(#App.ReagentRows() == 3 and not visibleText("The spells of your class use up no items, and you wear no weapon that shoots."), "a shaman has three")
  check(row(ANKH).on and not row(ANKH).low and row(ANKH).showAt == 1 and not row(FISH_OIL).on, "the Ankh is followed, as Reincarnation is known; Fish Oil is not")
  check(widget(ANKH, "showAt"):GetText() == "1" and widget(ANKH, "want"):GetText() == "", "its row shows Low at 1 and no Want")
  local function type_(id, field, text)
    local b = widget(id, field)
    b.scripts.OnEditFocusGained(b)
    b:SetText(text)
    b.scripts.OnEnterPressed(b)
  end
  type_(ANKH, "showAt", "3")
  type_(ANKH, "want", "10")
  check(row(ANKH).showAt == 3 and row(ANKH).want == 10 and row(ANKH).low, "typed numbers are kept: with Show at 3 the three Ankhs are low")
  App.SetReagent(FISH_OIL, "on", true)
  check(row(FISH_OIL).on and row(FISH_OIL).low, "putting it on follows Fish Oil, low with none in the bags")
  -- Spells not learned yet: the ticks stay, but nothing shows and the page says why.
  local onStrip = function(id)
    for _, w in ipairs(widgets) do if w.reagentIcon and w:IsVisible() and w.reagent and w.reagent.id == id then return true end end
    return false
  end
  local getSpell = _G.C_Spell
  _G.C_Spell = setmetatable({ GetSpellLevelLearned = function(id) return id == 20608 and 30 or 0 end }, { __index = getSpell })
  check(onStrip(ANKH) and onStrip(FISH_OIL), "with the spells known both are on the Strip")
  spells = {}
  fireEvent("SPELLS_CHANGED")
  check(not onStrip(ANKH) and not onStrip(FISH_OIL), "without them neither is, ticked or not")
  check(visibleText("Not learned yet: Reincarnation, level 30") and visibleText("Not learned yet: Water Walking"), "the page names the spell, and its level when known")
  check(row(FISH_OIL).on, "it stays on")
  spells = { [21169] = true, [546] = true }
  fireEvent("SPELLS_CHANGED")
  check(onStrip(ANKH) and onStrip(FISH_OIL) and not visibleText("Not learned yet: Reincarnation, level 30"), "once learned they show by themselves, at any rank")
  _G.C_Spell = getSpell
  spells = { [20608] = true, [546] = true }
  App.SetReagent(ANKH, "on", false)
  check(not row(ANKH).on, "taking it off stops following the Ankh")
  type_(ANKH, "showAt", "")
  check(row(ANKH).showAt == 1, "an emptied Show at goes back to the shipped number")
  local saved = SnackBarDB.characters[snackNs.Game.Character()].reagents
  local setupOn = App.store:ReagentsOn(snackNs.Game.Character(), App.OnScreen())
  check(saved[ANKH].want == 10 and saved[ANKH].showAt == nil and saved[ANKH].on == nil and setupOn[ANKH] == false and setupOn[FISH_OIL] == true,
    "the numbers are saved for the character, what shows for the Setup")
  check(#App.Setups() >= 1 and not Tab.BarState():find("Reagent"), "the Setups and the Hub status are untouched")

  -- The Reagent Strip: beside the Bar, only what is low, in combat too.
  forget(nil)
  OmnyForeverHub:Hide()
  App.SetSetting("shown", true)
  local strip = OmnyForeverSnackBarReagents
  local function onStrip()
    local parts = {}
    for _, w in ipairs(widgets) do
      if w.reagentIcon and w:IsVisible() then parts[#parts + 1] = w.reagent.id .. "x" .. w.count.text end
    end
    return table.concat(parts, ",")
  end
  do -- a Setup without Snacks: in the Bar's place, in its middle, and beside it again with one
    local cells, held = App.Cells, bags[ANKH]
    App.Cells = function() return {} end
    bags[ANKH] = 1
    fireEvent("BAG_UPDATE_DELAYED")
    snackNs.Bar.Update()
    local p = strip.point
    check(strip:IsShown() and not OmnyForeverSnackBar:IsShown() and p[1] == p[3] and p[4] == 0,
      "while the first Bar shows nothing the Reagents stand in its place")
    App.Cells = cells
    snackNs.Bar.Update()
    check(OmnyForeverSnackBar:IsShown() and strip.point[1] ~= strip.point[3], "... and beside it once it shows a Snack")
    bags[ANKH] = held
    fireEvent("BAG_UPDATE_DELAYED")
  end
  local function iconOf(id)
    for _, w in ipairs(widgets) do if w.reagentIcon and w:IsVisible() and w.reagent.id == id then return w end end
  end
  local function carry(n) bags[ANKH] = n; fireEvent("BAG_UPDATE_DELAYED") end
  carry(2)
  check(not strip:IsShown(), "two Ankhs with Show at 1: no Strip")
  carry(1)
  App.SetSetting("showReagents", false)
  check(not strip:IsShown(), "Show low Reagents off: nothing of them on screen")
  SlashCmdList.SNACKBAR("")
  subTab("Setups")
  check(not Tab.reagents.row:IsShown(), "... nor on the Setups page")
  App.SetSetting("showReagents", true)
  check(Tab.reagents.row:IsShown(), "on: the row is back at once")
  OmnyForeverHub:Hide()
  check(strip:IsShown() and onStrip() == ANKH .. "x1" and strip.point[2] == OmnyForeverSnackBar and strip.parent == UIParent,
    "at Show at the Ankh appears beside the Bar, on a frame that is no part of it")
  local warn, empty = snackNs.Style.COLOR.warn, snackNs.Style.COLOR.empty
  check(iconOf(ANKH).count.color[1] == warn[1] and iconOf(ANKH).template == nil, "its count is orange, and nothing on it is secure")
  carry(5)
  check(not strip:IsShown() and onStrip() == "", "with five again it goes")
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  carry(0)
  check(strip:IsShown() and onStrip() == ANKH .. "x0" and iconOf(ANKH).count.color[1] == empty[1] and iconOf(ANKH).icon.desaturated,
    "in combat it comes at once: none left, red and grey")
  App.SetReagent(FISH_OIL, "on", true)
  check(onStrip() == ANKH .. "x0," .. FISH_OIL .. "x0", "a second low one stands beside it")
  do -- Fish Oil is not sold by vendors: no Auto-buy, its Want is for the auction house.
    SlashCmdList.SNACKBAR("")
    check(widget(ANKH, "buy") and not widget(FISH_OIL, "buy") and widget(FISH_OIL, "want"), "Fish Oil has a Want but no Auto-buy")
    App.SetReagent(FISH_OIL, "want", 20)
    local found
    for _, r in ipairs((App.ShoppingRows())) do if r.itemID == FISH_OIL then found = r end end
    check(found and found.buy == 20 and found.note == "Reagent, as on the Reagents side", "what is missing of it is on the Shopping page")
    subTab("Shopping")
    click(buttons("Snacks")[1])
    check(visibleText("Reagent, as on the Reagents side"), "... and says where it comes from")
    -- What is in the bank counts, and the page says so.
    inBank[FISH_OIL] = 20
    Tab.Refresh()
    check(App.ReagentRows()[3].bank == 20 or App.ReagentRows()[2].bank == 20, "the row knows of the 20 in the bank")
    for _, r in ipairs((App.ShoppingRows())) do if r.itemID == FISH_OIL then found = r end end
    check(found.missing == 0, "with them nothing is missing")
    reagentPage()
    local line = widget(FISH_OIL, "want").parent
    check(line.bags.text == "0" and line.rest.text == "20" and line.missing.text == "0", "the page says where they are, and there is none to buy")
    App.SetReagent(ANKH, "want", 8)
    inBank[ANKH] = 4
    Tab.Refresh()
    local ankh = widget(ANKH, "want").parent
    check(ankh.bags.text == "0" and ankh.rest.text == "4" and ankh.missing.text == "8", "of one a vendor sells the bags lack all 8: the bank does not count for Auto-buy")
    for _, w in ipairs(widgets) do if w.headTip == "Buy" and w:IsVisible() then w.scripts.OnEnter(w) end end
    check(tooltip[2]:find("bank", 1, true), "... and the heading says so")
local function plain(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    check(plain(ankh.cost.text) == "1g 60s" and line.cost.text == "no price", "8 Ankhs cost 1g 60s, oil without a scan has no price: " .. ankh.cost.text .. ", " .. line.cost.text)
    App.store:SetVendorPrice(ANKH, 1800)
    App.SetReagent(ANKH, "want", 0)
    Tab.Refresh()
    check(plain(ankh.cost.text) == "18s each", "with none to buy the price of one, as the vendor last asked")
    SnackBarDB.vendorPrices[ANKH] = nil
    App.SetReagent(ANKH, "want", 8)
    Tab.Refresh()
    -- Other characters: shown with the bank, each in the tooltip, never counted for Buy.
    SnackBarDB.owned["Deep Pockets"] = { faction = "Alliance", bags = { [ANKH] = 2, [FISH_OIL] = 30 }, bank = { [ANKH] = 1 } }
    SnackBarDB.owned["Far Away"] = { faction = "Horde", bags = { [ANKH] = 9 }, bank = {} }
    _G.UnitFactionGroup = function() return "Alliance" end
    snackNs.Alts.Forget()
    inBank[FISH_OIL] = nil
    Tab.Refresh()
    check(ankh.rest.text == "7" and ankh.missing.text == "8" and line.rest.text == "30" and line.missing.text == "20",
      "what an alt has is shown with the bank and not taken off Buy, one mail does not reach is left out")
    tooltip = {}
    ankh.scripts.OnEnter(ankh)
    local said = table.concat(tooltip, "|")
    check(said:find("Bank | 4|Deep Pockets | 3|Far Away (your mail does not reach it) | 9", 1, true), "the tooltip names the bank and each alt")
    bags[ANKH] = 3
    fireEvent("BAG_UPDATE_DELAYED")
    wait(2)
    check(SnackBarDB.owned["Omny Bonk"].bags[ANKH] == 3 and SnackBarDB.owned["Omny Bonk"].bank[ANKH] == 4, "this character's own counts are kept for the others")
    bags[ANKH] = nil
    SnackBarDB.owned["Deep Pockets"], SnackBarDB.owned["Far Away"], _G.UnitFactionGroup = nil, nil, nil
    snackNs.Alts.Forget()
    fireEvent("BAG_UPDATE_DELAYED")
    inBank[ANKH] = nil
    App.SetReagent(ANKH, "want", nil)
    inBank[FISH_OIL] = 5
    for _, r in ipairs((App.ShoppingRows())) do if r.itemID == FISH_OIL then found = r end end
    check(found.missing == 15, "with 5 there 15 are missing")
    inBank[FISH_OIL] = nil
    App.SetReagent(FISH_OIL, "want", nil)
    SlashCmdList.SNACKBAR("")
  end
  local icon = iconOf(ANKH)
  icon.scripts.OnEnter(icon)
  check(tooltip[#tooltip - 2] == "0 in your bags. Shows at 1 or fewer." and tooltip[#tooltip - 1] == "Used by Reincarnation", "its tooltip says how many and what for")
  icon.scripts.OnMouseUp(icon, "LeftButton")
  check(iconOf(ANKH) ~= nil, "a left-click does nothing")
  icon.scripts.OnMouseUp(icon, "RightButton")
  check(onStrip() == FISH_OIL .. "x0", "a right-click takes it off, in combat too; the other one stays")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  carry(0)
  check(not iconOf(ANKH), "it stays off while the bags change")
  fireEvent("PLAYER_ENTERING_WORLD", false, false)
  check(iconOf(ANKH) ~= nil, "after a loading screen it is back")
  App.DismissReagent(ANKH)
  App.SetReagent(ANKH, "on", false)
  App.SetReagent(ANKH, "on", true)
  check(iconOf(ANKH) ~= nil, "or once it is ticked anew on the page")
  -- A count the client hides raises no alarm: the last one stands.
  carry(5)
  local getCount = C_Item.GetItemCount
  C_Item.GetItemCount = function(id, ...) if id == ANKH then return SECRET end return getCount(id, ...) end
  fireEvent("BAG_UPDATE_DELAYED")
  check(not iconOf(ANKH), "a hidden count is not taken for none")
  C_Item.GetItemCount = getCount
  carry(0)
  App.SetSetting("shown", false)
  check(not strip:IsShown(), "with SnackBar off the screen the Strip is off too")
  App.SetSetting("shown", true)
  -- At a place of its own.
  local d = anchorOf("SnackBar.Reagents")
  if d then
    check(d.size == nil and d.module == nil, "beside the Bar the layout editor does not list it")
    App.SetBarSetting("reagents", "reagentsDocked", false)
    check(d.module == "SnackBar" and strip.point[2] == UIParent and strip.point[5] == -232 and d.read() == nil, "on its own it has a default place and an anchor")
    App.SetSetting("scale", 200)
    d.save({ point = "CENTER", relPoint = "CENTER", x = 100, y = 40 })
    local w, h = d.size()
    local p = App.StripPlace()
    local x, y = p.x, p.y
    if p.point:find("LEFT") then x = x + w / 2 elseif p.point:find("RIGHT") then x = x - w / 2 end
    if p.point:find("TOP") then y = y - h / 2 elseif p.point:find("BOTTOM") then y = y + h / 2 end
    check(near(x, 100) and near(y, 40) and near(strip.point[4], p.x / 2) and near(strip.point[5], p.y / 2), "the editor moves it, whatever the Scale")
    App.SetSetting("scale", 100)
    check(near(strip.point[4], p.x), "... and a change of Scale leaves it there")
    SlashCmdList.SNACKBAR("")
    subTab("Setups")
    Tab.ToggleSetting("reagents")
    check(Tab.barPanel:IsVisible() and #buttons("Move...") > 0 and visibleText("Beside the first Bar") and visibleText("Stays put"), "its settings offer Move... and its direction")
    App.SetBarSetting("reagents", "reagentsDocked", true)
    check(not visibleText("Stays put"), "beside the Bar it runs as that does")
    App.SetBarSetting("reagents", "reagentsDocked", false)
    Tab.ClosePopups()
    SlashCmdList.SNACKBAR("reset")
    check(App.StripPlace() == nil and strip.point[5] == -232, "/snack reset puts it back")
    App.SetBarSetting("reagents", "reagentsDocked", true)
    check(strip.point[2] == OmnyForeverSnackBar and d.module == nil, "and back beside the Bar")
  end
  chat = {}
  SlashCmdList.SNACKBAR("debug")
  check(chatHas("Reagents shown = item " .. ANKH .. " 0 (at 1)"), "/snack debug names them")
  -- A wide page has both sides of Shopping next to each other.
  do
    SlashCmdList.SNACKBAR("")
    subTab("Shopping")
    local page = tabPage()
    local function both()
      local snack, reagent = visibleText("Total") or visibleText("Snack"), visibleText("Low at")
      return snack and reagent
    end
    page.OmnyResize(1387, 600)
    check(not both() and #buttons("Reagents") > 0 and buttons("Reagents")[1]:IsVisible(), "a page too narrow for both has the two buttons")
    page.OmnyResize(1388, 600)
    check(both() and not (buttons("Reagents")[1] and buttons("Reagents")[1]:IsVisible()), "a wide one shows both, without the buttons")
    type_(ANKH, "want", "7")
    check(row(ANKH).want == 7 and both(), "a Want can be typed there")
    classes.player = "WARRIOR"
    Tab.Refresh()
    check(not both(), "a class without Reagents has the Snacks alone")
    classes.player = "SHAMAN"
    Tab.Refresh()
    check(both(), "... and with them both again")
    App.SetReagent(ANKH, "want", nil)
    page.OmnyResize(838, 489)
    check(not both(), "narrow again: one side")
    OmnyForeverHub:Hide()
  end
  -- The Reagent Bar on the Setups page: below the Bars, each Setup its own.
  do
    forget({ [ANKH] = { want = 10 }, [FISH_OIL] = { on = true } }) -- as an older build left it
    local bag = App.BagMode()
    App.SetSetting("bags", false)
    OmnyForeverHub:SetSize(1, 1)
    SlashCmdList.SNACKBAR("")
    subTab("Setups")
    local function on(i)
      local ids = {}
      for _, r in ipairs(App.ReagentRows(i)) do if r.on then ids[#ids + 1] = r.id end end
      return table.concat(ids, ",")
    end
    local function tiles()
      local list = {}
      for _, w in ipairs(widgets) do if w.reagentTile and w:IsVisible() then list[#list + 1] = w end end
      return list
    end
    local function lines()
      local list = {}
      for _, w in ipairs(widgets) do if w.reagentLine and w:IsVisible() then list[#list + 1] = w end end
      return list
    end
    local snacks, bars = #App.List(), App.Bars()
    check(Tab.reagents.row:IsVisible() and #tiles() == 2 and tiles()[1].reagent.id == ANKH and tiles()[2].reagent.id == FISH_OIL,
      "the row starts with what was shown before: the known spell's Ankh and the ticked Fish Oil")
    local first = Tab.Selected()
    local i = App.NewSetup(0, first, "Other")
    first = first + 1
    check(on(i) == on(first), "a new Setup has the same")
    Tab.Select(first)
    -- The + square.
    click(Tab.reagents.row.plus)
    check(#lines() == 1 and visibleText("Show once it is low"), "the + square lists the one that is not on it")
    local third = lines()[1].reagent.id
    click(lines()[1])
    check(#tiles() == 3 and #lines() == 0 and not Tab.reagents.row.plus:IsShown(), "a click puts it on; with all on it there is no + square")
    check(on(i) == ANKH .. "," .. FISH_OIL, "the other Setup is as it was")
    check(#App.List() == snacks and App.Bars() == bars, "it counts neither as a Snack nor as a Bar")
    -- Right-click: a menu; Undo.
    local menu = menuOf(function() tiles()[1].scripts.OnClick(tiles()[1], "RightButton") end)
    check(#menu.names == 3 and menu.names[2] == "Numbers on Shopping" and on(first):find(tostring(ANKH)), "a right-click opens its menu")
    menu.Remove()
    check(#tiles() == 2 and not on(first):find(tostring(ANKH)) and on(i):find(tostring(ANKH)), "Remove takes it off this Setup only")
    check(App.UndoText(first) == (App.Item(ANKH).name or "item " .. ANKH), "Undo names it")
    App.Undo(first)
    check(#tiles() == 3, "... and brings it back")
    App.SetReagent(third, "on", false, first)
    Tab.Refresh()
    -- Dropped from the bags.
    local cursor = snackNs.Game.CursorItem
    snackNs.Game.CursorItem = function() return third end
    Tab.reagents.row.scripts.OnReceiveDrag(Tab.reagents.row)
    check(#tiles() == 3, "one dropped from the bags is put on")
    chat = {}
    snackNs.Game.CursorItem = function() return FLASK end
    Tab.reagents.row.scripts.OnReceiveDrag(Tab.reagents.row)
    snackNs.Game.CursorItem = cursor
    check(#tiles() == 3 and #App.List() == snacks and chatHas("none of the Reagents"), "what is no Reagent is not")
    -- Its look: that of the first Bar until it has its own.
    App.SetBarSetting(1, "size", 44, first)
    check(App.ReagentSettings(first).size == 44, "it is as big as the first Bar's icons")
    App.SetBarSetting("reagents", "size", 30, first)
    check(App.ReagentSettings(first).size == 30 and App.BarSettings(1, first).size == 44 and App.ReagentSettings(i).size ~= 30, "its own size is its own")
    App.StepBarSetting("reagents", "size", 1, first)
    check(App.ReagentSettings(first).size == 32, "... and steps")
    App.SetBarSetting("reagents", "size", nil, first)
    App.SetBarSetting(1, "size", nil, first)
    Tab.ToggleSetting("reagents")
    for _, b in ipairs(Tab.barPanel.tabs) do click(b) check(Tab.barPanel:IsVisible(), "its settings open at " .. b.label.text) end
    Tab.ToggleSetting(1)
    check(visibleText("Direction") and not visibleText("Place"), "a Bar's own are others")
    Tab.ClosePopups()
    -- A low page: the row gets smaller rather than run out of it.
    check(Tab.reagents.row.top + Tab.reagents.row:GetHeight() <= 489 - 34 - 74 - 10, "it fits on the smallest page")
    Tab.Select(i)
    for _ = App.Bars(i) + 1, 4 do App.AddBar(i) end
    for _, id in ipairs({ unpack(App.List(first)) }) do App.Add(id, i) end
    check(Tab.reagents.row.top + Tab.reagents.row:GetHeight() <= 489 - 34 - 74 - 10, "... with four Bars too")
    while App.Bars(i) > 1 do App.RemoveBar(nil, i) end
    Tab.Select(first)
    -- On screen it changes with the Bars: in a fight not before them.
    OmnyForeverHub:Hide()
    carry(0)
    App.Pin(App.Setups()[first].name)
    for id in on(first):gmatch("%d+") do App.SetReagent(tonumber(id), "on", false, i) end
    check(strip:IsShown() and onStrip():find(tostring(ANKH)), "the Setup on screen shows its Reagents")
    inCombat = true
    fireEvent("PLAYER_REGEN_DISABLED")
    App.Pin(App.Setups()[i].name)
    check(strip:IsShown() and onStrip():find(tostring(ANKH)), "another Setup due in a fight waits, as its Bars do")
    inCombat = false
    fireEvent("PLAYER_REGEN_ENABLED")
    check(not strip:IsShown(), "after it the other Setup shows, which has none")
    App.Pin(nil)
    -- Everything in my bags has its own.
    App.SetSetting("bags", true)
    check(strip:IsShown(), "Everything in my bags starts with them too")
    SlashCmdList.SNACKBAR("")
    subTab("Setups")
    barShows("Everything in my bags")
    do
      check(Tab.BarsOpen() == 0 and Tab.bagReagents.row:IsVisible() and #tiles() == 2, "its page has the row")
      click(Tab.bagReagents.row.turn)
      check(visibleText("Reagent settings") and not visibleText("Bar settings"), "its small button shows its settings in place of the Bar's")
      click(Tab.bagRow.turn)
      check(visibleText("Bar settings") and not visibleText("Reagent settings"), "the one of the items brings those back")
      -- A click hides a Reagent, as it does an item; it stays where it is.
      local id = tiles()[1].reagent.id
      local function onSetups()
        local list = {}
        for k = 1, #App.Setups() do for _, r in ipairs(App.ReagentRows(k)) do list[#list + 1] = tostring(r.on) end end
        return table.concat(list, ",")
      end
      local before = onSetups()
      click(tiles()[1])
      check(#tiles() == 2 and tiles()[1].cross:IsShown() and tiles()[1].reagent.id == id and tiles()[1].reagent.hidden,
        "a click hides a Reagent, it stays on the page")
      check(onSetups() == before, "the Setups keep theirs")
      click(tiles()[1])
      check(#tiles() == 2 and not tiles()[1].cross:IsShown(), "another click shows it again")
      menuOf(function() tiles()[1].scripts.OnClick(tiles()[1], "RightButton") end).Hide()
      check(tiles()[1].cross:IsShown(), "so does Hide in its menu")
      menuOf(function() tiles()[1].scripts.OnClick(tiles()[1], "RightButton") end).Show()
      check(not tiles()[1].cross:IsShown(), "... and Show")
      -- The settings of its Bar are on the page: below the Reagents, or beside the icons.
      local own, row = Tab.bagSettings, Tab.bagReagents.row
      local tabs, pages = own.bar.tabs, own.bar.pages
      local was = { Tab.PageSize() }
      tabPage().OmnyResize(838, 489)
      check(own:IsVisible() and -own.point[3] >= -row.point[3] + row.sizeH and -own.point[3] + own.sizeH <= 489 - 34,
        "its settings show below the Reagents, within the smallest window: " .. -own.point[3] + own.sizeH)
      click(tabs[2])
      check(pages[2][5]:IsVisible() and -pages[2][5].point[3] + pages[2][5].sizeH <= own.sizeH, "all five lines fit")
      click(tabs[1])
      tabPage().OmnyResize(1300, 600)
      check(own.point[2] >= 594 and own.point[3] == -74, "with room they show beside the icons")
      tabPage().OmnyResize(was[1], was[2])
    end
    App.SetSetting("bags", bag)
    App.DeleteSetup(i)
    Tab.Select(nil)
    forget(nil)
    OmnyForeverHub:Hide()
    carry(0)
  end
  classes.player, _G.IsPlayerSpell, bags[ANKH] = "WARRIOR", nil, nil
  App.SetReagent(FISH_OIL, "on", false)
  check(not strip:IsShown(), "a class without Reagents has no Strip")
  -- Ammunition: the item in the ammo slot, for who wears a weapon that shoots.
  local ARROW, SHARP, BOW = 2512, 2515, 2504
  ITEMS[ARROW] = { name = "Rough Arrow", class = 6, sub = 2, quality = 1 }
  ITEMS[3464] = { name = "Feathered Arrow", class = 6, sub = 2, quality = 1 }
  ITEMS[SHARP] = { name = "Sharp Arrow", class = 6, sub = 2, quality = 1 }
  ITEMS[BOW] = { name = "Worn Shortbow", class = 2, sub = 2, quality = 1 }
  loaded[ARROW], loaded[SHARP], loaded[BOW], loaded[3464] = true, true, true, true
  local worn, getInventory = { [18] = BOW, [0] = ARROW }, _G.GetInventoryItemID
  _G.GetInventoryItemID = function(_, slot) return worn[slot] end
  local level = 10
  local getLevel = _G.UnitLevel
  _G.UnitLevel = function() return level end
  local FEATHERED = 3464 -- needs no level, so it is always listed
  local function rowIDs()
    local ids = {}
    for _, r in ipairs(App.ReagentRows()) do ids[#ids + 1] = r.id end
    return table.concat(ids, ",")
  end
  bags[ARROW], bags[SHARP] = 100, 0
  fireEvent("PLAYER_EQUIPMENT_CHANGED", 18, true)
  check(rowIDs() == "3464,2515,2512" and not row(ARROW).on and not strip:IsShown(), "a warrior with a bow has a row for each kind of arrow usable at level 10, none followed from the start")
  level = 9
  check(rowIDs() == "3464,2512", "at level 9 not the Sharp Arrow")
  level = 10
  classes.player = "HUNTER"
  fireEvent("BAG_UPDATE_DELAYED")
  check(onStrip() == "2512x100" and iconOf(ARROW).reagent.name == "Rough Arrow", "a hunter sees the 100 arrows of the slot: at 200 or fewer they show")
  worn[0], bags[SHARP] = SHARP, 900
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  check(not strip:IsShown() and row(SHARP).count == 900 and row(SHARP).on and not row(ARROW).on, "other arrows in the slot: those are followed")
  -- The slot's own arrows are used up: others carried are to be equipped.
  worn[0], bags[ARROW] = ARROW, 0
  fireEvent("BAG_UPDATE_DELAYED")
  check(onStrip() == "2515x900" and iconOf(SHARP).equip:IsShown() and iconOf(SHARP).equip.text == "Equip", "none left of those in the slot: the ones carried show, to equip, although 900 are plenty")
  iconOf(SHARP).scripts.OnEnter(iconOf(SHARP))
  check(tooltip[3] == "Not in your ammo slot yet. Click: put it there.", "... and the tooltip says why")
  local equipped = {}
  C_Item.EquipItemByName = function(id)
    if inCombat then error("ADDON_ACTION_BLOCKED") end
    equipped[#equipped + 1] = id
  end
  local function press(id, button) iconOf(id).scripts.OnMouseUp(iconOf(id), button) end
  press(SHARP, "LeftButton")
  check(equipped[1] == SHARP and #equipped == 1, "a left-click puts them in the slot")
  inCombat, chat = true, {}
  fireEvent("PLAYER_REGEN_DISABLED")
  press(SHARP, "LeftButton")
  check(#equipped == 1 and chatHas("after the fight"), "in a fight the click waits, and the chat says so")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  check(#equipped == 2, "... until the fight is over")
  fireEvent("PLAYER_REGEN_ENABLED")
  check(#equipped == 2, "... once")
  -- Both kinds carried: the stronger one shows until it is in the slot, and a right-click swaps.
  local shift, wasShift = false, _G.IsShiftKeyDown
  _G.IsShiftKeyDown = function() return shift end
  bags[ARROW], equipped = 300, {}
  fireEvent("BAG_UPDATE_DELAYED")
  check(onStrip() == "2515x900" and iconOf(SHARP).equip:IsShown(), "with Rough Arrows in the slot the stronger ones carried show, to equip")
  press(SHARP, "RightButton")
  check(equipped[1] == SHARP, "a right-click equips them too")
  level = 9
  fireEvent("BAG_UPDATE_DELAYED")
  check(not strip:IsShown() and row(SHARP) ~= nil, "below their level they are listed, as they are carried, but not to equip")
  level = 10
  worn[0], equipped = SHARP, {}
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  check(not strip:IsShown(), "with the stronger ones in the slot nothing is left to do")
  SlashCmdList.SNACKBAR("")
  reagentPage()
  local function pageRow(id) return widget(id, "want").parent end
  check(pageRow(SHARP).spells.text == "In your ammo slot" and pageRow(ARROW).spells.text == "+1.5 damage per second", "the page says which one is in the slot")
  pageRow(ARROW).scripts.OnMouseUp(pageRow(ARROW), "RightButton")
  pageRow(SHARP).scripts.OnMouseUp(pageRow(SHARP), "RightButton")
  check(equipped[1] == ARROW and equipped[2] == ARROW, "a right-click on a row equips it, on the one in the slot the next kind")
  equipped, chat = {}, {}
  pageRow(FEATHERED).scripts.OnMouseUp(pageRow(FEATHERED), "RightButton")
  check(#equipped == 0 and chatHas("You carry no"), "one that is not carried is said")
  bags[ARROW], chat = 0, {}
  pageRow(SHARP).scripts.OnMouseUp(pageRow(SHARP), "RightButton")
  check(#equipped == 0 and chatHas("no other ammunition"), "with one kind only the chat says so")
  OmnyForeverHub:Hide()
  worn[0], shift = ARROW, true
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  press(SHARP, "RightButton")
  check(iconOf(SHARP) == nil and #equipped == 0, "Shift + right-click dismisses it")
  _G.IsShiftKeyDown = wasShift
  fireEvent("PLAYER_ENTERING_WORLD", false, false)
  C_Item.EquipItemByName = nil
  -- An empty slot, a hidden one, and what an older build saved.
  bags[ARROW], bags[SHARP], worn[0] = 100, 0, nil
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  check(onStrip() == "2512x100" and iconOf(ARROW).reagent.loose, "an empty slot with arrows in the bags: those are to be equipped")
  worn[0] = SECRET
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  check(not strip:IsShown(), "a slot the client hides raises no alarm")
  worn[0] = ARROW
  local mine = SnackBarDB.characters[snackNs.Game.Character()]
  forget({ [0] = { on = true, showAt = 50, want = 300 } })
  fireEvent("UNIT_INVENTORY_CHANGED", "player")
  check(not strip:IsShown() and row(ARROW).showAt == 50 and row(ARROW).want == 300 and mine.reagents[0] == nil, "the numbers of the one row of older builds go to the kind in the slot")
  -- Auto-buy: a vendor with arrows (200 for 10c), a quiver with 6 slots.
  do
    local container = _G.C_Container
    local calls, arrived, open, quiver = {}, 0, true, 6
    local lands = function() return true end -- whether the game sells the next call
    _G.C_Container = setmetatable({
      GetContainerNumSlots = function(b) return b == 0 and 16 or b == 1 and quiver or 0 end,
      GetContainerNumFreeSlots = function(b) return 0, b == 1 and quiver > 0 and 1 or 0 end,
      GetContainerItemID = function(b, s) if b == 1 and s == 1 then return ARROW end end,
      GetContainerItemInfo = function(b, s) if b == 1 and s == 1 then return { itemID = ARROW, stackCount = 100 } end end,
    }, { __index = container })
    _G.GetMoney = function() return 100000 end
    _G.GetMerchantNumItems = function() return 2 end
    _G.GetMerchantItemID = function(i) return i == 2 and ARROW or 159 end
    _G.GetMerchantItemMaxStack = function(i) return i == 2 and 200 or 20 end
    _G.C_MerchantFrame = { GetItemInfo = function(i)
      return { name = i == 2 and "Rough Arrow" or "Refreshing Spring Water", price = 10, stackCount = i == 2 and 200 or 5, numAvailable = -1, isPurchasable = true, isUsable = true, hasExtendedCost = false }
    end }
    _G.BuyMerchantItem = function(i, n)
      calls[#calls + 1] = i .. "x" .. n
      local ok = lands(#calls)
      snackNs.Game.After(0.3, function() if ok then bags[ARROW] = bags[ARROW] + n; arrived = arrived + n end end)
    end
    local function visit()
      calls, arrived, chat = {}, 0, {}
      fireEvent("MERCHANT_SHOW")
      for _ = 1, 100 do wait(0.1) end
    end
    bags[ARROW] = 100
    App.SetReagent(ARROW, "want", 700)
    visit()
    check(#calls == 0 and #chat == 0, "Auto-buy is off from the start: a vendor visit buys nothing")
    SlashCmdList.SNACKBAR("")
    check(not widget(ARROW, "buy").ticked and visibleText("Auto-buy") and visibleText("Low at"), "Shopping has Low at and Auto-buy, off at first")
    check(not widget(FEATHERED, "buy") and widget(FEATHERED, "want"), "arrows no vendor sells have a Want but no Auto-buy")
    click(widget(ARROW, "buy"))
    check(row(ARROW).buy and #calls == 0, "its box turns it on")
    fireEvent("MERCHANT_SHOW")
    check(#calls == 1, "a visit starts with one call; the next waits for the bags")
    for _ = 1, 100 do wait(0.1) end
    check(table.concat(calls, ",") == "2x100,2x200,2x200,2x100" and bags[ARROW] == 700, "the started stack first, then full stacks, up to the Want")
    check(chatHas("Bought 600 Rough Arrow for 30c."), "the chat says what and for how much")
    visit()
    check(#calls == 0 and #chat == 0, "with the Want in the bags the next visit is silent")
    bags[ARROW] = 100
    lands = function(n) return n == 1 end
    visit()
    check(#calls == 2 and chatHas("Bought 100 Rough Arrow for 5c. Not bought: 500 Rough Arrow (the game did not sell it)."),
      "a call that brings nothing ends it, and the chat says so")
    lands = function() return true end
    do -- the player changes the vendor's filter during the purchase
      local at = _G.GetMerchantItemID
      bags[ARROW], calls, arrived, chat = 100, {}, 0, {}
      fireEvent("MERCHANT_SHOW")
      _G.GetMerchantItemID = function(i) return i == 2 and 159 or ARROW end
      for _ = 1, 100 do wait(0.1) end
      check(table.concat(calls, ",") == "2x100" and chatHas("Not bought: 500 Rough Arrow"), "another item in that row by now: it is not bought")
      _G.GetMerchantItemID = at
    end
    bags[ARROW] = 100
    local box = widget(ARROW, "want")
    box.scripts.OnEditFocusGained(box)
    box:SetText("300")
    visit()
    check(#calls == 2 and bags[ARROW] == 300 and row(ARROW).want == 300, "a Want still being typed when the vendor opens counts")
    App.SetReagent(ARROW, "want", 700)
    bags[ARROW], calls, chat = 100, {}, {}
    fireEvent("MERCHANT_SHOW")
    fireEvent("MERCHANT_CLOSED")
    for _ = 1, 50 do wait(0.1) end
    check(#calls == 1 and chatHas("(the vendor closed)"), "closing the vendor stops it")
    check(snackNs.Vendor.HasAmmoBag(false) and not snackNs.Vendor.HasAmmoBag(true), "a quiver is no bag for bullets")
    click(buttons("Fill ammo bag")[1])
    check(row(ARROW).fill and visibleText("full bag"), "with a quiver on, Fill ammo bag takes the place of the number")
    bags[ARROW] = 100
    visit()
    check(#calls == 6 and arrived == 1100, "it buys exactly what the quiver takes: five empty slots and the rest of a started stack")
    -- Two kinds followed: each up to its own Want, and the stronger one fills the quiver.
    local info, buy = C_MerchantFrame.GetItemInfo, _G.BuyMerchantItem
    _G.GetMerchantNumItems = function() return 3 end
    _G.GetMerchantItemID = function(i) return i == 3 and SHARP or i == 2 and ARROW or 159 end
    _G.GetMerchantItemMaxStack = function(i) return i == 1 and 20 or 200 end
    C_MerchantFrame.GetItemInfo = function(i)
      if i ~= 3 then return info(i) end
      return { name = "Sharp Arrow", price = 50, stackCount = 200, numAvailable = -1, isPurchasable = true, isUsable = true, hasExtendedCost = false }
    end
    _G.BuyMerchantItem = function(i, n)
      if i ~= 3 then return buy(i, n) end
      calls[#calls + 1] = i .. "x" .. n
      if lands(#calls) then snackNs.Game.After(0.3, function() bags[SHARP] = bags[SHARP] + n end) end
    end
    App.SetReagent(0, "fill", false)
    bags[ARROW], bags[SHARP] = 700, 0
    visit()
    check(#calls == 0, "arrows without Auto-buy are left alone")
    check(App.store:VendorPrice(SHARP) == 50 / 200 and App.store:VendorPrice(159) == nil, "what the vendor asks for ammunition is kept, not for other goods")
    App.SetReagent(SHARP, "on", true)
    App.SetReagent(SHARP, "buy", true)
    App.SetReagent(SHARP, "want", 250)
    bags[ARROW] = 600
    visit()
    check(table.concat(calls, ",") == "3x200,3x50,2x100" and bags[SHARP] == 250 and bags[ARROW] == 700, "each ticked kind up to its own Want")
    App.SetReagent(0, "fill", true)
    bags[SHARP] = 0
    visit()
    check(#calls == 5 and calls[1] == "3x200" and bags[SHARP] == 1000, "Fill ammo bag goes to the stronger one")
    quiver, bags[SHARP] = 1, 0
    visit()
    check(#calls == 0 and chatHas("Not bought: Sharp Arrow (your ammo bag is full)."), "a quiver full of others is said")
    quiver = 0
    Tab.Refresh()
    check(not row(ARROW).fill and #buttons("Fill ammo bag") == 0 and row(ARROW).want == 700, "without a quiver the number holds")
    -- Always upgrade: off from the start; on, the Sharp Arrows take over.
    App.SetReagent(0, "fill", false)
    App.SetReagent(SHARP, "on", false)
    App.SetReagent(SHARP, "buy", false)
    App.SetReagent(SHARP, "want", "")
    bags[ARROW], bags[SHARP] = 100, 0
    visit()
    check(bags[ARROW] == 700 and bags[SHARP] == 0, "without Always upgrade the ticked arrows are bought although stronger ones are sold")
    click(buttons("Always upgrade")[1])
    bags[ARROW], bags[SHARP] = 100, 0
    local get = _G.GetMoney
    _G.GetMoney = function() return 0 end
    visit()
    check(#calls == 0 and not row(SHARP).buy and row(ARROW).buy, "with it, no money for them changes nothing")
    _G.GetMoney, lands = get, function() return false end
    visit()
    check(calls[1] == "3x200" and not row(SHARP).buy and row(ARROW).buy, "... nor does a buy that fails")
    _G.GetMoney, lands = get, function() return true end
    visit()
    check(bags[SHARP] == 700 and bags[ARROW] == 100, "with the money the stronger ones are bought up to the same Want")
    check(row(SHARP).on and row(SHARP).buy and row(SHARP).want == 700 and not row(ARROW).on and not row(ARROW).buy and row(ARROW).want == 700, "... and ticked in place of the old ones")
    check(chatHas("Auto-buy now buys Sharp Arrow in place of Rough Arrow."), "... and the chat says so")
    visit()
    check(#calls == 0 and #chat == 0, "the next visit is silent")
    App.SetSetting("ammoUpgrade", false)
    -- Arrows no vendor sells go on the Shopping page and the Auctionator list.
    local function shopRowOf(target)
      for _, r in ipairs((App.ShoppingRows(target))) do if r.itemID == FEATHERED then return r end end
    end
    check(not shopRowOf(), "without a Want not on the Shopping page")
    App.SetReagent(FEATHERED, "want", 400)
    check(not row(FEATHERED).on, "a Want alone does not tick Show")
    bags[FEATHERED], inBank[FEATHERED] = 50, 100
    local r = shopRowOf()
    check(r and r.want == 400 and r.missing == 250 and r.buy == 250, "with a Want: missing is what bags and bank lack")
    check(not shopRowOf({ setup = App.Setups()[1].name }), "... not in the list of one Setup")
    local sold = false
    for _, other in ipairs((App.ShoppingRows())) do sold = sold or other.itemID == SHARP or other.itemID == ARROW end
    check(row(SHARP).on and row(SHARP).want and not sold, "arrows a vendor sells stay off it")
    local lists = {}
    _G.Auctionator = { API = { v1 = {
      ConvertToSearchString = function(_, term) return term.searchString .. " x" .. term.quantity end,
      CreateShoppingList = function(_, name, terms) lists[name] = terms end,
      GetAuctionPriceByItemID = function() return 3 end,
      GetShoppingListItems = function(_, name) return lists[name] or error("List does not exist") end,
    } } }
    chat = {}
    App.WriteShoppingList()
    local list = table.concat(lists.SnackBar or {}, ",")
    check(list:find("Feathered Arrow x250", 1, true) and chatHas("on the Auctionator list 'SnackBar'"), "the list asks for the 250 missing: " .. list)
    subTab("Shopping")
    click(buttons("Snacks")[1])
    for _, w in ipairs(widgets) do
      if w.scripts.OnMouseWheel and w:IsVisible() then for _ = 1, 60 do w.scripts.OnMouseWheel(w, -1) end end
    end
    local box
    for _, w in ipairs(widgets) do if w.wantBox and w:IsVisible() and w.parent.itemID == FEATHERED then box = w end end
    check(box and box:GetText() == "400" and visibleText("Ammunition, as on the Reagents side"), "its row on the page says where it comes from")
    box.scripts.OnEnter(box)
    check(tooltip[2]:find("Reagents side", 1, true), "... and so does the tooltip of its Want")
    box.scripts.OnEditFocusGained(box)
    box:SetText("150")
    box.typed = true
    box.scripts.OnEnterPressed(box)
    check(row(FEATHERED).want == 150 and shopRowOf().buy == 0, "a number typed there is the one of the Reagents page")
    -- As a Snack too (the hunter Presets have arrows): one row, its own Want, the higher of both counts.
    do
      App.Add(FEATHERED, 1)
      local n = 0
      for _, other in ipairs((App.ShoppingRows())) do if other.itemID == FEATHERED then n = n + 1 end end
      local both = shopRowOf()
      check(n == 1 and not both.ammo and both.want == 0 and both.missing == 0 and both.reagentWant == 150, "arrows that are a Snack too have one row")
      bags[FEATHERED] = 10
      check(shopRowOf().missing == 40, "... and the Want as a Reagent still counts")
      App.SetWant(FEATHERED, 300)
      check(App.Want(FEATHERED) == 300 and row(FEATHERED).want == 150 and shopRowOf().missing == 190, "the Snack's Want is its own, the higher one counts")
      App.SetWant(FEATHERED, 20, nil, App.Setups()[1].name)
      check(shopRowOf({ setup = App.Setups()[1].name }).want == 20 and row(FEATHERED).want == 150, "... in one Setup too")
      local all = shopRowOf({ all = true })
      check(all and all.parts[1].want == 150, "... and for all characters")
      App.Remove(FEATHERED, 1)
      App.SetWant(FEATHERED, 0)
      bags[FEATHERED] = 50
      check(shopRowOf().ammo and shopRowOf().want == 150, "off the Setup it is the Reagents' row again")
    end
    -- EllesmereUI's restock set to buy arrows too: SnackBar waits for a choice.
    do
      local cfg = { enabled = true, on = true }
      local AMMO_ENTRY = { key = "ammo" }
      _G.EllesmereUI = { _Restock = {
        Get = function(k) return cfg[k] end,
        ClassGoods = function() return { { key = "water" }, AMMO_ENTRY, { key = 17030, id = 17030 } }, "HUNTER" end,
        Wanted = function(_, e) return e == AMMO_ENTRY and cfg.on end,
        Keep = function() return 1000 end,
        SetEntry = function(_, e, field, v) assert(e == AMMO_ENTRY and field == "on"); cfg.on = v end,
      } }
      local Clash = snackNs.Clash
      for _, r in ipairs(App.ReagentRows()) do if r.ammo then App.SetReagent(r.id, "buy", false) end end
      App.SetReagent(snackNs.Reagents.AMMO, "fill", false)
      App.SetSetting("ammoUpgrade", false)
      App.SetReagent(ARROW, "want", 700)
      lands = function() return true end
      bags[ARROW] = 500
      visit()
      check(#calls == 0 and not Clash.IsShown(), "without Auto-buy there is no clash")
      SlashCmdList.SNACKBAR("")
      reagentPage()
      check(not visibleText("Choose who buys"), "... and none on the page")
      click(widget(ARROW, "buy"))
      check(Clash.IsShown() and visibleText("Choose who buys") and visibleText("EllesmereUI buys this too: waits for your choice")
        and visibleText("SnackBar: up to 700   EllesmereUI: up to 1000"), "ticking Auto-buy warns and asks")
      Clash.Hide()
      visit()
      check(#calls == 0 and Clash.IsShown(), "without a choice a vendor visit buys none of it and asks again")
      click(buttons("SnackBar buys them")[1])
      for _ = 1, 50 do wait(0.1) end
      check(cfg.on == false and row(ARROW).buy and bags[ARROW] == 700 and not Clash.IsShown() and not visibleText("Choose who buys"),
        "SnackBar chosen: it is off in EllesmereUI, and what is missing is bought at once")
      cfg.on, bags[ARROW] = true, 500
      visit()
      click(buttons("EllesmereUI buys them")[1])
      for _ = 1, 50 do wait(0.1) end
      check(cfg.on and not row(ARROW).buy and bags[ARROW] == 500 and not Clash.IsShown(), "EllesmereUI chosen: the tick is gone and SnackBar buys none")
      App.SetReagent(ARROW, "buy", true)
      cfg.enabled = false
      visit()
      check(bags[ARROW] == 700 and not Clash.IsShown(), "with its restock off SnackBar buys as ever")
      cfg.enabled, bags[ARROW] = true, 500
      _G.EllesmereUI._Restock.ClassGoods = function() error("changed") end
      visit()
      check(bags[ARROW] == 700 and not Clash.IsShown(), "a restock that changed its workings is no clash and no error")
      _G.EllesmereUI = nil
    end
    -- What the one switch of older builds bought keeps being bought.
    local me = SnackBarDB.characters[snackNs.Game.Character()]
    forget({ [ARROW] = { on = true, want = 5 }, [SHARP] = { want = 5 } })
    SnackBarDB.settings.autoBuy = true
    check(row(ARROW).buy and not row(SHARP).buy, "the old switch is moved to the rows it bought")
    App.SetReagent(ARROW, "buy", false)
    App.SetReagent(SHARP, "on", true)
    check(not row(ARROW).buy and not row(SHARP).buy, "... once")
    SnackBarDB.settings.autoBuy, me.autoBuyMoved = nil, nil
    _G.Auctionator = nil
    bags[FEATHERED], inBank[FEATHERED] = nil, nil
    OmnyForeverHub:Hide()
    _G.C_Container = container
    for _, name in ipairs({ "GetMoney", "GetMerchantNumItems", "GetMerchantItemID", "GetMerchantItemMaxStack", "C_MerchantFrame", "BuyMerchantItem" }) do _G[name] = nil end
  end
  worn[18] = nil
  fireEvent("PLAYER_EQUIPMENT_CHANGED", 18, false)
  check(#App.ReagentRows() == 0, "without the bow it is gone")
  _G.GetInventoryItemID, classes.player = getInventory, "WARRIOR"
  _G.UnitLevel = getLevel
  SlashCmdList.SNACKBAR("")
  forget(nil)
  subTab("Setups")
end

-- Several Bars: added by hand, the Setup split over them, each with its own place.
do
  local App, Bar, Tab = snackNs.App, snackNs.Bar, snackNs.Tab
  local ME = "Omny Bonk"
  local function labelOf(id) return (anchorOf(id).label:gsub(" %(.*", "")) end -- without the Setup's name
  OmnyForeverHub:Hide()
  for _, key in ipairs({ "bags", "hideEmpty", "hideUsed" }) do App.SetSetting(key, false) end
  App.SetSetting("shown", true)
  App.SetSetting("clickToUse", true)
  App.Pin(nil)
  for _, id in ipairs({ FLASK, FOOD, POTION }) do App.store:Add(ME, id, App.active) end
  App.Changed()
  local list = App.List()
  local a, b, c = list[1], list[2], list[3]
  local function shownOn(frame)
    local ids = {}
    for _, w in ipairs(widgets) do
      if w.parent == frame and w.template == "SecureActionButtonTemplate" and w:IsShown() then ids[#ids + 1] = w.itemID end
    end
    return table.concat(ids, ",")
  end
  local placeBefore = own().position
  check(#list >= 3 and App.Bars() == 1 and OmnyForeverSnackBar2 == nil and own().bars == nil
    and (not OmnyForever.GetAnchors or anchorOf(Bar.AnchorID(2)).module == nil and anchorOf(Bar.AnchorID(2)).size == nil) and labelOf(Bar.ANCHOR) == "Bar" and shownOn(bar()) == table.concat(list, ","),
    "one Bar as ever: every Snack on it, no second frame, and its anchor is out of the editor")

  chat = {}
  SlashCmdList.SNACKBAR("bars add")
  local bar2 = OmnyForeverSnackBar2
  check(App.Bars() == 2 and chatHas("Bar 2 is added") and bar2 ~= nil and not bar2:IsShown()
    and shownOn(bar()) == table.concat(list, ","), "a Bar added by hand is empty and not on screen; the Snacks stay on the first")
  local d2 = anchorOf("SnackBar.Bar2")
  check(d2 and labelOf("SnackBar.Bar2") == "Bar 2" and d2.module == "SnackBar" and labelOf(Bar.ANCHOR) == "Bar 1"
    and bar2.point[1] == "TOP" and bar2.point[5] == -105 and d2.default().y == -105 and d2.read() == nil,
    "it has its own anchor in the layout editor and stands a row above the first until moved")
  local w2, h2 = d2.size()
  check(w2 > 0 and h2 > 0, "empty, its stand-in in the editor is one icon big")

  check(App.SetBarOf(b, 2) and bar2:IsShown() and shownOn(bar2) == tostring(b) and not shownOn(bar()):find(tostring(b), 1, true)
    and OmnyForeverSnackBar2Button1.attributes.item == "item:" .. b and barButton(1).itemID == a and barButton(2).itemID == c,
    "a Snack put on Bar 2 shows there (and is used from there); the others close the gap on the first")
  check(table.concat(App.List(), ",") == table.concat(list, ","), "the Setup's list and order stay as they are")

  d2.save({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 40, y = -50 })
  check(bar2.point[1] == "TOPLEFT" and bar2.point[4] == 40 and own().positions[2].y == -50 and own().position == placeBefore
    and bar().point[1] ~= "TOPLEFT" and d2.read().x == 40, "the editor moves Bar 2 alone; the first keeps its place")

  -- In combat nothing secure changes: the Snack moves, and a Bar appears, when it ends.
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  App.SetBarOf(c, 2)
  SlashCmdList.SNACKBAR("bars add")
  wait(0.5)
  check(barButton(2).itemID == c and barButton(2):IsShown() and shownOn(bar2) == tostring(b) and Bar.Pending()
    and OmnyForeverSnackBar3 == nil and App.Bars() == 3, "in combat a change of Bars waits")
  check(d2.save({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 60, y = -70 }) == false and bar2.point[4] == 40
    and own().positions[2].x == 60, "... and a Bar moved in the editor keeps its place on screen")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  check(shownOn(bar2) == b .. "," .. c and shownOn(bar()):find(tostring(a), 1, true) and not shownOn(bar()):find(tostring(c), 1, true)
    and OmnyForeverSnackBar3 ~= nil and not OmnyForeverSnackBar3:IsShown() and bar2.point[4] == 60 and not Bar.Pending(),
    "when combat ends the Snack is on Bar 2, Bar 2 at its new place and Bar 3 exists (empty)")

  -- Turned and back each Bar is in its place, also where the client pushes it back on the screen.
  do
    local turned = App.BarSettings(2).orientation
    d2.save({ point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 700, y = 90 })
    turnAll("horizontal")
    local _, _, _, x, y = bar2:GetPoint(1)
    bar2.box = { 0, 1, 1, 0 }
    turnAll("vertical")
    check(select(5, bar2:GetPoint(1)) ~= y, "Bar 2 turns")
    turnAll("horizontal")
    check(near(select(4, bar2:GetPoint(1)), x) and near(select(5, bar2:GetPoint(1)), y) and near(own().positions[2].x, x),
      "... and back it is where it was")
    bar2.box = nil
    turnAll(turned)
    -- One Bar down, the other across: each on its own, and back in its place.
    local one = App.BarSettings(1).orientation
    if App.BarSettings(2).orientation == "vertical" then turnBar(2) end
    local w, x2, y2 = bar():GetWidth(), select(4, bar2:GetPoint(1))
    turnBar(2)
    check(App.BarSettings(2).orientation == "vertical" and App.BarSettings(1).orientation == one and bar():GetWidth() == w
      and bar2:GetHeight() > bar2:GetWidth(), "turning Bar 2 leaves Bar 1 as it is")
    turnBar(2)
    check(near(select(4, bar2:GetPoint(1)), x2) and near(select(5, bar2:GetPoint(1)), y2), "... and turned back it is where it was")
    d2.save({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 60, y = -70 })
  end

  -- Hide used and Hide empty go by Snack, whichever Bar it is on.
  local kept = bags[b]
  bags[b] = 0
  fireEvent("BAG_UPDATE_DELAYED")
  App.SetSetting("hideEmpty", true)
  check(App.Cell(b).active or shownOn(bar2) == tostring(c), "Hide empty leaves a Snack out on its own Bar")
  check(not App.Cell(b).active, "(the Snack tried had no Buff running)")
  App.SetSetting("hideEmpty", false)
  bags[b] = kept
  fireEvent("BAG_UPDATE_DELAYED")

  -- Bag Mode: everything on the first Bar, the others rest with the Setups.
  App.SetSetting("bags", true)
  check(not bar2:IsShown() and bar():IsShown() and App.BarOf(b) == 1 and App.BarOf(b, App.active) == 2,
    "in Bag Mode everything is on the first Bar; the Setup keeps who sits where")
  App.SetSetting("bags", false)
  check(bar2:IsShown() and shownOn(bar2) == b .. "," .. c, "... and the Bars are back with the Setups")

  -- The tab: the Bar's number in the row, the menu, the Bars row on the Bar page.
  SlashCmdList.SNACKBAR("")
  subTab("Setups")
  Tab.Select(App.active)
  local rowOf = tile
  local row
  check(rowOf(a).barNumber == 1 and rowOf(b).barNumber == 2 and visibleText("Bar 2"), "with several Bars each has its row of icons")
  click(rowOf(a))
  click(buttons("To Bar 2")[1])
  check(App.BarOf(a) == 2 and rowOf(a).barNumber == 2, "To Bar 2 puts the Snack clicked on the next Bar")
  click(buttons("To Bar 3")[1])
  click(buttons("To Bar 1")[1])
  check(App.BarOf(a) == 1, "... and round to the first again")
  local root
  local function node()
    local nd = { items = {} }
    function nd:CreateTitle(text) self.items[#self.items + 1] = { title = text } end
    function nd:CreateButton(text, fn)
      local child = node()
      child.text, child.fn = text, fn
      self.items[#self.items + 1] = child
      return child
    end
    function nd:CreateRadio(text, isOn, set) self.items[#self.items + 1] = { text = text, isOn = isOn, fn = set } end
    return nd
  end
  local function entry(nd, text)
    for _, e in ipairs(nd.items) do if e.text == text then return e end end
  end
  _G.MenuUtil = { CreateContextMenu = function(owner, gen) root = node(); gen(owner, root) end }
  do -- what the Hub's Move... lists: the Bars in a row, then the rest
    local names = {}
    for _, d in ipairs(OmnyForever.GetAnchors()) do if d.module == "SnackBar" then names[#names + 1] = d.label:gsub(" %(.*", "") end end
    local listed = table.concat(names, ",")
    check(listed:find("^Bar 1,Bar 2,Bar 3,") and listed:sub(-13) == "Replace popup", "Move... lists the Bars first: " .. listed)
  end
  if not rowOf(a).ring:IsShown() then click(rowOf(a)) end
  click(buttons("More...")[1])
  local on = entry(root, "Move to Bar")
  check(on and #on.items == 3 and entry(on, "Bar 1").isOn() and not entry(on, "Bar 3").isOn(), "the menu offers Move to Bar > each Bar")
  entry(on, "Bar 3").fn()
  check(App.BarOf(a) == 3 and OmnyForeverSnackBar3:IsShown() and shownOn(OmnyForeverSnackBar3) == tostring(a),
    "picking a Bar there puts the Snack on it")
  _G.MenuUtil = nil

  check(visibleText("Bar 3") and #removeBars() == 3, "the page shows three Bars; each can be removed")
  -- Removing the last Bar: its Snacks are on Bar 1 again, its anchor leaves the editor.
  chat = {}
  SlashCmdList.SNACKBAR("bars remove")
  check(App.Bars() == 2 and App.BarOf(a) == 1 and not OmnyForeverSnackBar3:IsShown() and chatHas("Bar 3 is removed")
    and anchorOf("SnackBar.Bar3").size == nil and anchorOf("SnackBar.Bar3").module == nil and visibleText("Bar 2") and not visibleText("Bar 3"),
    "removing the last Bar puts its Snacks on Bar 1 and takes its anchor out of the editor")
  SlashCmdList.SNACKBAR("bars remove")
  check(App.Bars() == 1 and shownOn(bar()) == table.concat(list, ",") and not bar2:IsShown() and own().bars == nil
    and own().positions == nil and setupOf(App.active).bars == nil and labelOf(Bar.ANCHOR) == "Bar"
    and anchorOf("SnackBar.Bar2").size == nil, "back to one Bar: SnackBarDB is as it was before there were several")
  chat = {}
  SlashCmdList.SNACKBAR("bars remove")
  check(App.Bars() == 1 and chatHas("The first Bar stays"), "the first Bar cannot be removed")
  SlashCmdList.SNACKBAR("bars add")
  check(bar2.point[1] == "TOP" and bar2.point[5] == -105 and not bar2:IsShown() and anchorOf("SnackBar.Bar2").module == "SnackBar"
    and type(anchorOf("SnackBar.Bar2").size) == "function", "a Bar added again starts empty at its default place, back in the editor")
  for _ = 1, 2 do SlashCmdList.SNACKBAR("bars add") end
  chat = {}
  SlashCmdList.SNACKBAR("bars add")
  check(App.Bars() == 4 and chatHas("4 Bars already"), "four Bars at most")
  while App.Bars() > 1 do App.RemoveBar() end

  -- A Bar can have its own of the common settings.
  do
    App.AddBar()
    App.SetBarOf(b, 2)
    OmnyForever.OpenHub("SnackBar")
    subTab("Setups")
    Tab.Select(nil)
    local function control(key) -- the line of the panel
      for _, page in ipairs(Tab.barPanel.pages) do
        for _, line in ipairs(page) do if line.key == key and line:IsVisible() then return line end end
      end
    end
    local function page(name) click(Tab.barPanel.tabs[name]) end
    Tab.ToggleSetting(2)
    page(2)
    local size, w = SnackBarDB.settings.size or 36, bar():GetHeight()
    check(control("size") and not control("size").dot:IsShown() and not control("size").reset:IsShown(), "at first a Bar goes by the common settings")
    for _ = 1, 2 do click(buttons("+")[1]) end
    check(App.BarSettings(2).size == size + 4 and App.BarSettings(1).size == size and OmnyForeverSnackBar2Button1:GetWidth() == size + 4
      and barButton(1):GetWidth() == size and bar():GetHeight() == w, "its own icon size changes this Bar alone")
    check(control("size").dot:IsShown() and control("size").reset:IsShown() and Tab.barPanel.tabs[2].dot:IsShown() and not Tab.barPanel.tabs[4].dot:IsShown(),
      "it has a dot and an x, its page a dot")
    App.SetSetting("size", 50)
    check(barButton(1):GetWidth() == 50 and OmnyForeverSnackBar2Button1:GetWidth() == size + 4, "the common size leaves it alone")
    settings("Shape and size")
    check(visibleText("Bar 2 has its own"), "the Settings page says which Bar has its own")
    subTab("Setups")
    Tab.ToggleSetting(2)
    click(control("size").reset)
    check(App.BarSettings(2).size == 50 and own().looks == nil and not control("size").dot:IsShown(), "the x brings the common one back")
    App.SetSetting("size", size)
    -- Its own Scale: the place on screen stays, in the editor's units too.
    d2.save({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 60, y = -70 })
    local function near2(v, to) return math.abs(v - to) < 1e-6 end
    App.SetBarSetting(2, "scale", 200)
    bar2.box = nil
    check(bar2.scale == 2 and bar().scale ~= 2 and near2(d2.read().x, 60) and near2(d2.read().y, -70), "its own Scale leaves it where it is")
    App.SetBarSetting(2, "scale", nil)
    check(near2(d2.read().x, 60) and near2(select(4, bar2:GetPoint(1)), 60), "and back")
    -- What shows and warns.
    page(3)
    click(control("shown").switch)
    check(not bar2:IsShown() and bar():IsShown() and not App.BarSettings(2).shown, "Show this Bar off hides it alone")
    for t = 2, 5 do
      page(t)
      for _, line in ipairs(Tab.barPanel.pages[t]) do
        local s = line.switch
        check(not s or s.hit[2] == 0 and line.reset:GetFrameLevel() > s:GetFrameLevel(), line.key .. ": a click on the x is not one on the switch")
      end
    end
    page(3)
    click(control("shown").reset)
    check(bar2:IsShown(), "... until it follows the common switch again")
    local kept = bags[b]
    bags[b] = 0
    fireEvent("BAG_UPDATE_DELAYED")
    App.SetBarSetting(2, "hideEmpty", true)
    check(shownOn(bar2) == "", "Hide empty for one Bar")
    App.SetBarSetting(2, "hideEmpty", nil)
    bags[b] = 7
    fireEvent("BAG_UPDATE_DELAYED")
    App.SetBarSetting(2, "lowCount", 8)
    check(App.Cell(b).stock == "low" and App.Cell(b, 1).stock == "ok", "Low count for one Bar")
    App.SetBarSetting(2, "lowCount", nil)
    bags[b] = kept
    fireEvent("BAG_UPDATE_DELAYED")
    App.SetBarSetting(2, "clickToUse", false)
    check(OmnyForeverSnackBar2Button1.attributes.type == nil and barButton(1).attributes.type == "item", "a Bar only to look at")
    -- In combat nothing secure changes.
    inCombat = true
    fireEvent("PLAYER_REGEN_DISABLED")
    App.SetBarSetting(2, "size", 24)
    App.SetBarSetting(2, "clickToUse", nil)
    wait(0.5)
    check(OmnyForeverSnackBar2Button1:GetWidth() == size and Bar.Pending(), "in combat it waits")
    inCombat = false
    fireEvent("PLAYER_REGEN_ENABLED")
    check(OmnyForeverSnackBar2Button1:GetWidth() == 24 and OmnyForeverSnackBar2Button1.attributes.type == "item", "and is there after it")
    App.RemoveBar(2)
    check(own().looks == nil, "a Bar removed takes its own settings along")
    App.Undo()
    check(App.BarSettings(2).size == 24, "Undo brings them back")
    Tab.ClosePopups()
    App.RemoveBar(2)
  end

  -- Each Setup has its own Bars.
  do
    local other = App.active == 1 and 2 or 1
    if not App.Setups()[other] then App.NewSetup(1); other = App.active == 1 and 2 or 1 end
    local here, there = App.Setups()[App.active].name, App.Setups()[other].name
    while App.Bars(other) > 1 do App.RemoveBar(nil, other) end
    local d1 = anchorOf(Bar.ANCHOR)
    OmnyForeverHub:Hide()
    d1.save({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 11, y = -12 })
    App.AddBar(other)
    App.NameBar(1, "Elsewhere", other)
    App.SetBarOf(App.List(other)[1], 2, other)
    check(App.Bars() == 1 and App.Bars(other) == 2 and labelOf(Bar.ANCHOR) == "Bar" and not bar2:IsShown() and bar().point[4] == 11,
      "Bars of another Setup change nothing on screen")
    -- Move... from the page of the other Setup: its Bars come on screen until the editor closes.
    SlashCmdList.SNACKBAR("")
    subTab("Setups")
    Tab.Select(other)
    check(d1.label == "Elsewhere (" .. there .. ")" and anchorOf("SnackBar.Bar2").module == "SnackBar", "Move... names the Setup open in the tab")
    stubEditor()
    d1.default() -- as the editor does before it opens
    OmnyForever.OpenEditor(Bar.ANCHOR)
    OmnyForeverHub:Hide()
    wait(0.5)
    check(App.Setups()[App.active].name == there and bar2:IsShown() and App.MoveTarget() == other, "the Setup to be placed is on screen")
    d1.save({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 70, y = -80 })
    check(bar().point[4] == 70, "its Bar moves")
    -- A fight: the right Setup is back before the client locks the buttons.
    fireEvent("PLAYER_REGEN_DISABLED")
    check(App.Setups()[App.active].name == here and not bar2:IsShown() and bar().point[4] == 11 and App.MoveTarget() == other,
      "combat brings the Setup back that belongs there, at its own place")
    inCombat = true
    wait(0.5)
    inCombat = false
    fireEvent("PLAYER_REGEN_ENABLED")
    check(App.Setups()[App.active].name == there and bar().point[4] == 70, "after it the placing goes on")
    OmnyForever.CloseEditor(true)
    wait(0.5)
    check(App.Setups()[App.active].name == here and bar().point[4] == 11 and not bar2:IsShown(), "closed, the Bars are as before")
    -- The Setup changes in combat: the Bars wait.
    App.Pin(there)
    check(bar().point[4] == 70 and bar2:IsShown(), "another Setup: its own Bars at their own places")
    inCombat = true
    fireEvent("PLAYER_REGEN_DISABLED")
    App.Pin(here)
    wait(0.5)
    check(bar().point[4] == 70 and bar2:IsShown() and Bar.Pending(), "in combat nothing moves")
    inCombat = false
    fireEvent("PLAYER_REGEN_ENABLED")
    check(bar().point[4] == 11 and not bar2:IsShown(), "when it ends the Bars of the new Setup stand at their places")
    -- Turned while it does not show, a Bar turns in its place when it does.
    App.Pin(there)
    turnBar(1)
    local tx, ty = select(4, bar():GetPoint(1)), select(5, bar():GetPoint(1))
    turnBar(1)
    App.Pin(here)
    turnBar(1, other)
    App.Pin(there)
    check(near(select(4, bar():GetPoint(1)), tx) and near(select(5, bar():GetPoint(1)), ty), "turned out of sight it stands as if turned in sight")
    turnBar(1)
    check(App.store:NewSetup(ME, other) == 1 and App.Bars(1) == 2 and App.BarName(1, 1) == "Elsewhere", "a copy of a Setup has its Bars")
    App.store:DeleteSetup(ME, 1)
    while App.Bars(other) > 1 do App.RemoveBar(nil, other) end
    App.Pin(nil)
    restoreEditor()
  end
  snackNs.barDrags()
  OmnyForeverHub:Hide()
end

snackNs.fullBars()

-- A Bar copied to another Setup, by the menu of its name or its row.
do
  local App, Tab, ME = snackNs.App, snackNs.Tab, "Omny Bonk"
  OmnyForever.OpenHub("SnackBar")
  subTab("Setups")
  local sizeW, sizeH = UIParent.sizeW, UIParent.sizeH
  UIParent:SetSize(1600, 900)
  App.Pin(nil)
  local A, B = App.NewSetup(0, 1, "Copy A"), nil
  B = App.NewSetup(0, 1, "Copy B")
  A = B == 1 and 2 or 1
  Tab.Select(A)
  App.Add(FLASK, A); App.Add(FOOD, A)
  App.Add(POTION, B)
  App.SetBarSetting(1, "size", 48, A)
  App.SaveBarPlace(1, { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }, A)
  App.SaveBarPlace(1, { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }, B)
  App.Changed()
  local function row()
    for _, w in ipairs(widgets) do if rawget(w, "turns") == 1 and w:IsVisible() then return w.parent end end
  end
  local function menu(by) return menuOf(function() by.scripts[by == row() and "OnMouseUp" or "OnClick"](by, "RightButton") end) end
  check(menu(row())["Copy Bar to"] and menu(row().name)["Copy Bar to"] and not menu(row())["Copy A"], "the menu of a Bar's row and of its name offers the other Setups")
  chat = {}
  menu(row())["Copy B"]()
  check(App.Bars(B) == 2 and #App.List(B) == 3 and App.BarOf(FLASK, B) == 2 and App.BarSettings(2, B).size == 48 and chatHas("is copied to the Setup 'Copy B'"),
    "the copy is a new Bar there, with its Snacks and its size")
  local p = App.BarPlace(2, B)
  check(math.abs(p.y) >= 36 and p.x == 0, "it stands beside the Bar it would cover: " .. p.y)
  check(Tab.undo:IsShown() and App.UndoLine(A):find("Copy B", 1, true), "Undo is there on the page it was copied from")
  click(Tab.undo)
  check(App.Bars(B) == 1 and #App.List(B) == 1 and not Tab.undo:IsShown(), "and takes the copy back")
  -- Four Bars with Snacks: one to replace.
  for n = 2, 4 do App.AddBar(B); App.Add(({ 0, 20749, 13446, 10307 })[n], B, n) end
  check(App.CopyReplaces(B), "four Bars with Snacks")
  menu(row())["In place of Bar 3"]()
  check(App.Bars(B) == 4 and App.BarOf(FLASK, B) == 3 and #App.List(B) == 5, "the copy takes the place of Bar 3")
  App.Undo(A)
  check(#App.List(B) == 4 and App.BarOf(13446, B) == 3, "Undo brings its Snacks back")
  -- Shown on screen, in a fight.
  App.Pin("Copy B")
  inCombat = true
  fireEvent("PLAYER_REGEN_DISABLED")
  App.CopyBar(1, A, B, 1)
  check(OmnyForeverSnackBarButton1.itemID == POTION, "in combat the Bar on screen stays")
  inCombat = false
  fireEvent("PLAYER_REGEN_ENABLED")
  check(OmnyForeverSnackBarButton1.itemID == FLASK and OmnyForeverSnackBarButton2.itemID == FOOD, "after it the copy is there")
  App.Undo(B)
  check(OmnyForeverSnackBarButton1.itemID == POTION, "and Undo shows the one before")
  if #App.ReagentRows(A) > 0 then
    App.CopyReagents(A, B)
    check(App.UndoLine(A):find("Reagents", 1, true), "the Reagents are copied too")
    App.Undo(A)
  end
  App.Pin(nil)
  App.DeleteSetup(2); App.DeleteSetup(1)
  Tab.Select(nil)
  UIParent:SetSize(sizeW or 0, sizeH or 0)
end

do -- What's New: each link of SnackBar's news lands on something on screen
  local news = OmnyForever.News("SnackBar")
  local count = 0
  for target in pairs(news.targets) do
    count = count + 1
    check(OmnyForever.OpenNewsTarget("SnackBar", target), "the news link '" .. target .. "' opens its place on the page")
  end
  check(count == 2, "SnackBar's news has two targets")
  OmnyForever.OpenHub("SnackBar")
end

io.write("\nsmoke passed\n")
