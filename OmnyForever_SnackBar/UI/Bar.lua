-- SnackBar: the Bar on screen. One button per Snack (a secure item button: a
-- click uses the Snack, when Click to use is on), in the Layout the player
-- picked (Core/Layout.lua):
--   One Bar: the icon with its count at the bottom right and the Buff's
--     time left on a dark strip at its top; a coloured border while the Buff
--     runs (accent, orange when it runs out soon).
--   Stacked: the Count Bar (icons and counts) with the Timer Bar on top of
--     it, one timer per Snack (a fill that shrinks with the time left, and
--     the time).
-- An icon is grey when none is left in the bags; its count is bigger and
-- orange when low, red at 0. A time with "~" is an Estimate (used while the client hid the
-- Auras). Unlocked, a mover covers the Bar: drag it, right-click locks it.
--
-- Secure buttons cannot be shown, hidden, moved or changed in combat: a
-- change of the Snacks, the Layout or the settings made in combat waits for
-- its end (Bar.Rebuild); the counts, times and colours change at any time
-- (Bar.Update).
--
-- Several Bars (Snacks.MAX_BARS at most): the Setup that shows is split over
-- them (View.Split, by the Bar each Snack sits on). Each Bar is a frame of
-- its own with its own buttons, place and anchor in the layout editor; the
-- settings are the same for all. The first is "OmnyForeverSnackBar" with the
-- anchor "SnackBar.Bar" as ever; Bar n is "OmnyForeverSnackBar<n>" with
-- "SnackBar.Bar<n>". A Bar that was removed keeps its (hidden) frame.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Bar = {}
ns.Bar = Bar

-- The Bars made so far, by number: { n, name, frame, bg, border, mover, buttons,
-- scale (the scale it has, nil until its first Rebuild), shown (index ->
-- itemID of its shown buttons, from the last Rebuild), laid, width, height
-- (the settings it was last laid out with, and its size then), held ({ point, x,
-- y } from the screen's bottom left: its place, nil when it is not known that
-- way: just dragged, or the default place), reset (a Reset position waits for
-- the end of combat), renumbered (it stands for another Bar since one before it
-- was removed: its next Rebuild takes that one's place) }.
local bars = {}
local pending = false -- a Rebuild waits for the end of combat
local function setColor(fs, color) fs:SetTextColor(color[1], color[2], color[3]) end

-- The Core's layout editor (Edit layout), when this Core has one: then it
-- moves the Bar, and the Bar's own mover stays hidden.
local function editor()
  local core = OmnyForever
  if core and core.OpenEditor and core.CloseEditor and core.IsEditing then return core end
end
Bar.Editor = editor

-- Position ------------------------------------------------------------------------------

local function restorePosition(bar, settings)
  local frame = bar.frame
  frame:ClearAllPoints()
  local p = ns.App.BarPlace(bar.n) or ns.Layout.DefaultPlace(bar.n)
  p = ns.Layout.Pin(p, settings or ns.App.BarSettings(bar.n))
  frame:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
  bar.held = p.relPoint == "BOTTOMLEFT" and p or nil
end

-- Pins the Bar by its Anchor point (Layout.AnchorPoint) where it is now, so a
-- change of size keeps that side in place. False when the client can't say
-- where the Bar is (not drawn yet). Where it is: as it was last held (`held`),
-- not as the client shows it, which pushes a Bar too long for its place back on
-- the screen; else a Bar that turned near an edge would not find back.
local function reanchor(bar, settings)
  local frame = bar.frame
  local left, right, top, bottom
  if bar.held and bar.width then
    local dx, dy = ns.Layout.PointOf(bar.held.point, 0, bar.width, bar.height, 0)
    left, bottom = bar.held.x - dx, bar.held.y - dy
    right, top = left + bar.width, bottom + bar.height
  else left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom() end
  if not (left and right and top and bottom) then return false end
  local point = ns.Layout.AnchorPoint(settings.orientation, settings.anchor, settings.grow)
  -- By its first line as it is laid out now: that one stays, also when the settings
  -- say from here on that the others go to its other side.
  if bar.laid then
    left, right, top, bottom = ns.Layout.FirstLine(bar.laid, left, right, top, bottom)
    if bar.laid.orientation ~= settings.orientation then
      left, right, top, bottom = ns.Layout.Turn(bar.laid, settings, left, right, top, bottom)
    end
  end
  local x, y = ns.Layout.PointOf(point, left, right, top, bottom)
  frame:ClearAllPoints()
  frame:SetPoint(point, UIParent, "BOTTOMLEFT", x, y)
  bar.held = { point = point, x = x, y = y }
  return true
end

local function savePosition(bar)
  reanchor(bar, ns.App.BarSettings(bar.n))
  local point, _, relPoint, x, y = bar.frame:GetPoint(1)
  if point then ns.App.SaveBarPlace(bar.n, { point = point, relPoint = relPoint, x = x, y = y }) end
end

-- Buttons -------------------------------------------------------------------------------

local function tooltip(button)
  local item = button.itemID and ns.App.Item(button.itemID)
  if not item then return end
  GameTooltip:SetOwner(button, "ANCHOR_TOP")
  -- A Snack that stands for its Twins shows the food a click eats.
  local ok = GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, button.useID or item.itemID)
  if not ok then GameTooltip:AddLine(item.name or ("item " .. item.itemID), 1, 1, 1) end
  GameTooltip:AddLine(ns.App.Line(item.itemID), C.accent[1], C.accent[2], C.accent[3])
  local weapon = ns.App.WeaponLines(item.itemID)
  if weapon then
    for _, line in ipairs(weapon) do GameTooltip:AddLine(line, 1, 1, 1) end
  else
    local overlap = ns.Overlap.Text(ns.App.Overlap(item.itemID))
    if overlap and ns.App.BarSettings(button.ofBar.n).showOverlap ~= false then GameTooltip:AddLine(overlap, C.ask[1], C.ask[2], C.ask[3], true) end
  end
  GameTooltip:Show()
end

-- Around a click on a secure item button (its PreClick and PostClick, on both
-- phases): it names the item by its place with the fewest charges only while
-- the click runs, so the place is never out of date. In combat a button cannot
-- change: there it names just the item, and the game picks which one.
function Bar.PickSlot(b, itemID)
  if not itemID or ns.Game.InCombat() or b:GetAttribute("type") ~= "item" then return end
  local place = ns.Game.FewestSlot(itemID)
  if place then b:SetAttribute("item", place) end
end

function Bar.UnpickSlot(b, itemID)
  if not itemID or ns.Game.InCombat() or b:GetAttribute("type") ~= "item" then return end
  b:SetAttribute("item", "item:" .. itemID)
end

local function newButton(bar, i)
  local frame = bar.frame
  local name = bar.name .. "Button" .. i
  local ok, b = pcall(CreateFrame, "Button", name, frame, "SecureActionButtonTemplate")
  if not ok or not b then b = CreateFrame("Button", name, frame) end
  b.ofBar = bar
  b:RegisterForClicks("AnyUp", "AnyDown")
  b.fill = Style.Fill(b, C.line)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 1, -1)
  b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.setBorder = Style.Border(b, C.line, "OVERLAY")
  b.strip = Style.Rect(b, { 0, 0, 0, 0.6 }, "OVERLAY")
  b.strip:SetPoint("TOPLEFT", 1, -1)
  b.strip:SetPoint("TOPRIGHT", -1, -1)
  b.time = Style.Text(b, "GameFontHighlightSmall", C.text)
  b.time:SetPoint("TOP", 0, -2)
  -- Highlight missing: a second red border just inside the first (2 px in
  -- all), so the icon itself stays untinted and its count readable.
  b.miss = CreateFrame("Frame", nil, b)
  b.miss:SetPoint("TOPLEFT", 1, -1)
  b.miss:SetPoint("BOTTOMRIGHT", -1, 1)
  Style.Border(b.miss, C.empty, "OVERLAY")
  b.miss:Hide()
  -- The item's cooldown (the game's swipe, as in the bags). On the button's
  -- own frame level so the count and time stay readable over it; the
  -- game's countdown numbers are off (the count sits there) but on a
  -- healing or mana potion, a healthstone or a rune (drawCooldown).
  local okCd, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
  if okCd and cd then
    cd:SetAllPoints(b.icon)
    pcall(cd.SetFrameLevel, cd, b:GetFrameLevel())
    pcall(cd.SetHideCountdownNumbers, cd, true)
    pcall(cd.SetDrawEdge, cd, false)
    pcall(cd.SetDrawBling, cd, false)
    cd:Hide()
    b.cooldown = cd
  end
  b.count = Style.Text(b, "NumberFontNormal", C.text)
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b.count:SetJustifyH("RIGHT")
  b.countFont, b.countSize = b.count:GetFont()
  -- The Timer Bar's cell (Stacked), a sibling so it can sit outside the icon.
  local t = CreateFrame("Frame", nil, frame)
  Style.Fill(t, C.panel)
  t.setBorder = Style.Border(t, C.line)
  t.bar = Style.Rect(t, C.accent, "ARTWORK")
  t.text = Style.Text(t, "GameFontHighlightSmall", C.text)
  t.text:SetPoint("CENTER")
  b.timer = t
  b:SetScript("OnEnter", tooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- A weapon Snack whose button applies nothing itself (every weapon has an
  -- enchant, or none takes it): the Replace popup or a word why (Main.lua).
  -- Once per click: only on the phase the secure action runs on (clicks
  -- register on press and release, Game.IsActionPhase).
  -- A click whose plan replaces an enchant ("Ask before replacing" off) has
  -- chosen to replace it: armed before the use. Only that plan: a button
  -- keeps its plan through combat, so "apply to the free main hand" can meet
  -- the enchant its own first click put there; the game's question is then
  -- left to the player. The setting is read again, it may have changed since.
  b:SetScript("PreClick", function(self, _, down)
    Bar.PickSlot(self, self.useID) -- of Twins, the one it uses
    if not ns.Game.IsActionPhase(down) then return end
    local plan = self.plan
    if plan and plan.kind == "apply" and plan.replaces and self.itemID and not ns.App.Settings().askReplace then
      local state = ns.App.Weapon(self.itemID)
      if state and state.enchants[plan.slot] then ns.App.ReplaceConfirmed(self.itemID, plan.slot) end
    end
  end)
  b:SetScript("PostClick", function(self, _, down)
    Bar.UnpickSlot(self, self.useID)
    if not ns.Game.IsActionPhase(down) then return end
    local plan = self.plan
    if not plan or plan.kind == "apply" or not self.itemID then return end
    ns.App.WeaponClick(self.itemID, plan)
  end)
  bar.buttons[i] = b
  return b
end

-- The secure part of a button: what a click uses. A weapon Snack goes on
-- the weapon its plan names (target-slot: main hand first, the off hand once
-- the main hand has an enchant); when it would replace an enchant (and asks
-- first) or no weapon takes it, the button uses nothing and PostClick opens
-- the Replace popup instead. A food that stands for its Twins (Twins count
-- as one) uses `useID`, the one of them View.Use names; b.itemID stays the
-- Snack. Not in combat (Bar.Rebuild, Bar.Update).
local function setAction(b, itemID, clickToUse, useID)
  b.itemID, b.useID = itemID, itemID and (useID or itemID) or nil
  local plan = clickToUse and itemID and ns.App.WeaponPlan(itemID) or nil
  b.plan, b.planKey = plan, plan and ns.Weapons.PlanKey(plan) or nil
  if clickToUse and itemID and (not plan or plan.kind == "apply") then
    b:SetAttribute("type", "item")
    b:SetAttribute("item", "item:" .. b.useID)
    b:SetAttribute("target-slot", plan and plan.slot or nil)
  else
    b:SetAttribute("type", nil)
    b:SetAttribute("item", nil)
    b:SetAttribute("target-slot", nil)
  end
end

-- Draws a button's cell (count, time, colours): safe in combat.
local function draw(b, cell, stacked, vertical)
  b.icon:SetTexture(cell.useIcon or cell.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  b.icon:SetDesaturated(cell.stock == "empty" or cell.covered == true)
  b.icon:SetAlpha((cell.stock == "empty" or cell.covered) and 0.6 or 1)
  -- Doesn't stack: a class Buff replaces it ("class") or one can be asked for ("ask").
  local note = cell.covered and (cell.coveredByClass and "class" or cell.coveredLabel or "other") or (cell.ask and "ask") or nil
  local noteColor = cell.covered and C.dim or C.ask
  local labelColor = cell.coveredColor or noteColor -- a stat label in its colour; the border stays dim
  b.count:SetText(cell.countText)
  -- Low or empty: a bigger count with a thick outline, in orange or red.
  local alarm = cell.stock ~= "ok"
  if b.countFont then
    b.count:SetFont(b.countFont, alarm and b.countSize + 2 or b.countSize, alarm and "THICKOUTLINE" or "OUTLINE")
  end
  -- Charges (wizard and mana oils): the uses left, in the accent colour.
  setColor(b.count, cell.stock == "empty" and C.empty or (cell.stock == "low" and C.warn or (cell.charges and C.accent or C.text)))
  local color = cell.expiring and C.warn or C.accent
  b.miss:SetShown(cell.missing)
  if stacked then
    b.time:Hide()
    b.strip:Hide()
    b.setBorder(C.line[1], C.line[2], C.line[3])
    local t = b.timer
    if cell.active then
      local w, h = t:GetWidth() - 2, t:GetHeight() - 2
      t.bar:ClearAllPoints()
      if vertical then
        t.bar:SetPoint("TOPRIGHT", -1, -1)
        t.bar:SetPoint("BOTTOMRIGHT", -1, 1)
        t.bar:SetWidth(math.max(1, w * cell.fraction))
      else
        t.bar:SetPoint("BOTTOMLEFT", 1, 1)
        t.bar:SetPoint("BOTTOMRIGHT", -1, 1)
        t.bar:SetHeight(math.max(1, h * cell.fraction))
      end
      t.bar:SetVertexColor(color[1], color[2], color[3], 0.55)
      t.bar:Show()
      t.text:SetText(cell.timeText)
      setColor(t.text, cell.expiring and C.warn or C.text)
      t.setBorder(color[1], color[2], color[3])
    elseif note then
      t.bar:Hide()
      t.text:SetText(note)
      setColor(t.text, labelColor)
      t.setBorder(noteColor[1], noteColor[2], noteColor[3])
    elseif cell.missing then
      t.bar:Hide()
      t.text:SetText("!")
      setColor(t.text, C.empty)
      t.setBorder(C.empty[1], C.empty[2], C.empty[3])
    else
      t.bar:Hide()
      t.text:SetText("")
      t.setBorder(C.line[1], C.line[2], C.line[3])
    end
  else
    b.time:SetShown(cell.active or note ~= nil)
    b.strip:SetShown(cell.active or note ~= nil)
    b.time:SetText(note or cell.timeText)
    setColor(b.time, note and labelColor or (cell.expiring and C.warn or C.text))
    if cell.active then b.setBorder(color[1], color[2], color[3])
    elseif note then b.setBorder(noteColor[1], noteColor[2], noteColor[3])
    elseif cell.missing then b.setBorder(C.empty[1], C.empty[2], C.empty[3])
    else b.setBorder(C.line[1], C.line[2], C.line[3]) end
  end
end

-- Mover ---------------------------------------------------------------------------------

local function moverTitle(n)
  local name = ns.App.BarName(n)
  if name ~= "Bar " .. n then return "SnackBar: " .. name end
  return n == 1 and "SnackBar" or ("SnackBar " .. n)
end

local function createMover(bar)
  local frame = bar.frame
  local mover = CreateFrame("Frame", nil, frame)
  bar.mover = mover
  mover:SetAllPoints()
  mover:SetFrameLevel(frame:GetFrameLevel() + 20)
  Style.Fill(mover, { C.accent[1], C.accent[2], C.accent[3], 0.25 }, "OVERLAY")
  local label = Style.Text(mover, "GameFontHighlightSmall", C.text)
  label:SetPoint("CENTER")
  label:SetText(moverTitle(bar.n))
  mover.label = label
  mover:EnableMouse(true)
  mover:RegisterForDrag("LeftButton")
  -- The Bar holds secure buttons: it cannot move in combat.
  local moving = false
  mover:SetScript("OnDragStart", function()
    if ns.Game.InCombat() then
      ns.App.Print("The Bar cannot be moved in combat.")
      return
    end
    moving = true
    bar.held = nil
    frame:StartMoving()
  end)
  mover:SetScript("OnDragStop", function()
    if not moving then return end
    moving = false
    frame:StopMovingOrSizing()
    frame:SetUserPlaced(false) -- SnackBarDB keeps the position
    savePosition(bar)
  end)
  mover:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then ns.App.SetSetting("locked", true) end
  end)
  mover:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(moverTitle(bar.n), C.accent[1], C.accent[2], C.accent[3])
    GameTooltip:AddLine("Drag to move. Right-click to lock.", 1, 1, 1)
    GameTooltip:Show()
  end)
  mover:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Build ---------------------------------------------------------------------------------

-- Bar n's frame, hidden at its saved place (never made in combat: Rebuild).
local function createBar(n)
  local name = n == 1 and "OmnyForeverSnackBar" or ("OmnyForeverSnackBar" .. n)
  local frame = CreateFrame("Frame", name, UIParent)
  local bar = { n = n, name = name, frame = frame, buttons = {}, shown = {} }
  frame:SetFrameStrata("MEDIUM")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  bar.bg = Style.Fill(frame, C.bg)
  bar.border = CreateFrame("Frame", nil, frame)
  bar.border:SetAllPoints()
  Style.Border(bar.border, C.line)
  createMover(bar)
  restorePosition(bar)
  frame:Hide()
  bars[n] = bar
  return bar
end

function Bar.Create()
  if bars[1] then return end
  createBar(1)
  -- The tick runs on a frame of its own: with Hide used every Snack can be
  -- off the Bar (hidden), and one must come back when its Buff runs out.
  local ticker = CreateFrame("Frame")
  local waited = 0
  ticker:SetScript("OnUpdate", function(_, elapsed)
    waited = waited + elapsed
    if waited < 0.2 then return end
    waited = 0
    ns.App.CheckPlacing()
    Bar.Update()
  end)
end

-- Lays one Bar out anew for its cells (nil: the Bar was removed, nothing
-- shows): the buttons, their places and actions, its size, scale and
-- visibility. Never in combat.
local function rebuildBar(bar, settings, cells)
  local frame, buttons = bar.frame, bar.buttons
  local there = cells ~= nil
  cells = cells or {}
  local layout = ns.Layout.Compute(settings, #cells)
  -- Another Bar than before stands here (its number changed, it was gone, another
  -- Setup shows): it takes its own place, laid out as it was when that was saved.
  if there and (bar.renumbered or bar.there == false) then
    local was = ns.App.BarSettings(bar.n)
    for key, value in pairs(ns.App.PlacedLook(bar.n)) do was[key] = value end
    local then_ = ns.Layout.Compute(was, #cells)
    bar.scale = settings.scale / 100
    frame:SetScale(bar.scale)
    restorePosition(bar, was)
    frame:SetSize(then_.width, then_.height)
    bar.width, bar.height, bar.laid = then_.width, then_.height, was
  end
  bar.there, bar.renumbered = there, nil
  -- Keep the Anchor side in place across the change of size and of scale
  -- (and save it). The offsets are in the Bar's own scale: after a change of
  -- Scale they are turned so its place on screen stays. At login the saved
  -- ones already are in the saved scale.
  local scale = settings.scale / 100
  local placed = reanchor(bar, settings)
  frame:SetScale(scale)
  if placed and bar.scale and bar.scale ~= scale then
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    x, y = ns.Layout.Rescale(x, y, bar.scale, scale)
    frame:ClearAllPoints()
    frame:SetPoint(point, rel, relPoint, x, y)
    bar.held = { point = point, x = x, y = y }
  end
  bar.scale = scale
  if there and placed and ns.App.BarPlace(bar.n) then
    local point, _, relPoint, x, y = frame:GetPoint(1)
    ns.App.SaveBarPlace(bar.n, { point = point, relPoint = relPoint, x = x, y = y })
  end
  frame:SetSize(layout.width, layout.height)
  bar.width, bar.height = layout.width, layout.height
  bar.laid = settings
  bar.bg:SetShown(settings.background)
  bar.border:SetShown(settings.background)
  local stacked = settings.layout == "stacked"
  bar.shown = {}
  for i = 1, math.max(#cells, #buttons) do
    local cell, place = cells[i], layout.cells[i]
    local b = buttons[i] or (cell and newButton(bar, i))
    if b then
      if cell then
        b:ClearAllPoints()
        b:SetSize(settings.size, settings.size)
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", place.x, -place.y)
        b.strip:SetHeight(math.max(10, math.floor(settings.size * 0.36)))
        setAction(b, cell.itemID, settings.clickToUse, cell.use)
        b:Show()
        local t = b.timer
        if stacked then
          t:ClearAllPoints()
          t:SetSize(place.timer.w, place.timer.h)
          t:SetPoint("TOPLEFT", frame, "TOPLEFT", place.timer.x, -place.timer.y)
          t:Show()
        else
          t:Hide()
        end
        bar.shown[i] = cell.itemID
      else
        setAction(b, nil, false)
        b:Hide()
        b.timer:Hide()
      end
    end
  end
  local unlocked = not settings.locked and not editor()
  bar.mover:SetShown(unlocked)
  frame:SetShown(there and settings.shown and #ns.App.List() > 0 and (#cells > 0 or unlocked))
end

-- The cells the Bars show now, by Bar (View.Split), each by its own Hide empty and
-- Hide used, and all cells.
local function split()
  local all = ns.App.Cells()
  local byBar = ns.View.Split(all, ns.App.BarMap(), ns.App.Bars())
  for n, cells in ipairs(byBar) do byBar[n] = ns.View.Shown(cells, ns.App.BarSettings(n)) end
  return byBar, all
end

local syncAnchors
local shownBars -- App.BarsKey of the last Rebuild

-- Lays the Bars out anew from the Snacks and settings (rebuildBar), making
-- the frame of a Bar that was added and emptying that of one removed. In
-- combat it waits for the end (Bar.CombatEnded). Then draws them.
function Bar.Rebuild()
  if not bars[1] then return end
  syncAnchors()
  if ns.Game.InCombat() then
    pending = true
    return
  end
  pending = false
  local byBar = split()
  local key = ns.App.BarsKey()
  if shownBars and shownBars ~= key then Bar.Renumbered(1) end
  shownBars = key
  local was = Bar.IsShown()
  for n = 1, math.max(#byBar, #bars) do
    local bar = bars[n] or (byBar[n] and createBar(n))
    if bar then rebuildBar(bar, ns.App.BarSettings(n), byBar[n]) end
  end
  if was ~= Bar.IsShown() then ns.Strip.Update() end -- beside the first Bar, or in its place
  Bar.Update()
end

-- Whether cells are the Snacks the Bar shows now, in the same order.
local function same(bar, cells)
  if #cells ~= #bar.shown then return false end
  for i, cell in ipairs(cells) do
    if bar.shown[i] ~= cell.itemID then return false end
  end
  return true
end

-- Sets a button's cooldown swipe from the client (Game.Cooldown), or clears it.
-- On a healing or mana potion, a healthstone or a Demonic or Dark Rune
-- (Known.Restores) the game writes the seconds left on it while its own option
-- "Show Numbers for Cooldowns" is on. The option is read with each
-- Update, so switching it counts at once, also while a cooldown runs. A button serves
-- another Snack after a Rebuild, so this is set again whenever it changes.
local function drawCooldown(b, show)
  local cd = b.cooldown
  if not cd then return end
  local numbers = b.itemID ~= nil and ns.Known.Restores(b.itemID) ~= nil and ns.Game.CooldownNumbers()
  if cd.numbers ~= numbers and pcall(cd.SetHideCountdownNumbers, cd, not numbers) then cd.numbers = numbers end
  local start, duration = nil, nil
  if show and b.itemID then start, duration = ns.Game.Cooldown(b.useID or b.itemID) end
  if start then
    pcall(cd.SetCooldown, cd, start, duration)
    cd:Show()
  else
    pcall(cd.Clear, cd)
    cd:Hide()
  end
end

-- The cooldown swipes of the shown buttons (BAG_UPDATE_COOLDOWN, a use).
function Bar.UpdateCooldowns()
  for _, bar in ipairs(bars) do
    if bar.frame:IsShown() then
      local show = ns.App.BarSettings(bar.n).showCooldown ~= false
      for i in ipairs(bar.shown) do
        if bar.buttons[i] then drawCooldown(bar.buttons[i], show) end
      end
    end
  end
end

-- Draws the counts, times and colours of the shown buttons (any time). A
-- Snack that should now appear or go (Hide empty, Hide used, another Bar), or
-- a Bar added or removed, asks for a Rebuild.
function Bar.Update()
  if not bars[1] then return end
  local byBar, all = split()
  local differs = false
  for n = 1, math.max(#byBar, #bars) do
    differs = differs or not bars[n] or not same(bars[n], byBar[n] or {})
  end
  if differs then
    if not ns.Game.InCombat() then return Bar.Rebuild() end
    pending = true
  end
  -- Each shown button draws its own Snack: in combat a Snack Hide empty
  -- would drop, or one of a Setup no longer chosen, stays until it ends.
  local byID = {}
  for _, cell in ipairs(all) do byID[cell.itemID] = cell end
  local combat = ns.Game.InCombat()
  for _, bar in ipairs(bars) do
    if bar.frame:IsShown() then
      -- As the buttons were last placed: a change made in combat is drawn only once
      -- the Rebuild after combat places it.
      local settings = ns.App.BarSettings(bar.n)
      local laid = bar.laid or settings
      local stacked, vertical = laid.layout == "stacked", laid.orientation == "vertical"
      for i, itemID in ipairs(bar.shown) do
        local b, cell = bar.buttons[i], byID[itemID] or ns.App.Cell(itemID)
        if b and cell then
          draw(b, cell, stacked, vertical)
          drawCooldown(b, settings.showCooldown ~= false)
          -- The food a click eats changes as the Twins in the bags come and go
          -- (Twins count as one): out of combat only; in combat the button keeps
          -- its food and icon until it ends.
          local use = cell.use or itemID
          if use ~= b.useID then
            if combat then
              pending = true
              b.icon:SetTexture(ns.App.Item(b.useID).icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            else
              setAction(b, itemID, settings.clickToUse, use)
            end
          end
          -- A weapon Snack's target changes as enchants come and go: out of combat only.
          if cell.weapon and not combat and settings.clickToUse then
            local plan = ns.App.WeaponPlan(itemID)
            if plan and ns.Weapons.PlanKey(plan) ~= b.planKey then setAction(b, itemID, true) end
          end
        end
      end
    end
  end
end

-- The end of combat: a Reset position and a Rebuild that waited run now.
function Bar.CombatEnded()
  for _, bar in ipairs(bars) do
    if bar.reset then restorePosition(bar) end
    bar.reset = nil
  end
  if pending then Bar.Rebuild() end
end

-- Puts Bar n back to its default place (without n: every Bar). In combat
-- they move when combat ends: false then.
function Bar.ResetPosition(n)
  local now = true
  for k = n or 1, n or ns.App.Bars() do
    ns.App.SaveBarPlace(k, nil)
    local bar = bars[k]
    if bar then
      if ns.Game.InCombat() then
        bar.reset = true
        now = false
      else
        restorePosition(bar)
      end
    end
  end
  return now
end

-- Where Bar n is held now, as its position is saved; nil while it was never made.
function Bar.Place(n)
  local bar = bars[n]
  if not bar then return end
  local point, _, relPoint, x, y = bar.frame:GetPoint(1)
  return point and { point = point, relPoint = relPoint or point, x = x or 0, y = y or 0 } or nil
end

-- How the first Bar runs on screen: in combat still as before a change.
-- App.BarsKey of the Bars on screen: in combat those of another Setup wait.
function Bar.ShownKey() return shownBars end

function Bar.Laid() return bars[1] and bars[1].laid end

-- Bar n was removed: it and those after it take the places saved for them now.
function Bar.Renumbered(n)
  for k = n, #bars do bars[k].renumbered = true end
end

-- Whether Bar n (default: the first) is on screen (for /snack debug).
function Bar.IsShown(n)
  local bar = bars[n or 1]
  return bar ~= nil and bar.frame:IsShown()
end
function Bar.Pending() return pending end

-- Bar n's frame (default: the first), or nil while it was never made: for
-- what docks to a Bar.
function Bar.Frame(n)
  local bar = bars[n or 1]
  return bar and bar.frame
end

-- Edit layout (OmnyForever.RegisterAnchor) ---------------------------------------------
-- A Bar's place in the Core's layout editor. The editor speaks in
-- UIParent units; the saved offsets are in the Bar's own scale (Scale), so
-- they are turned both ways. Its size is the Bar of the Setup shown now (at
-- least one icon, also while no Snack shows): the editor draws its
-- stand-in, no button changes. Saved, the Bar is pinned by its Anchor side
-- again (savePosition), so it keeps growing from there. In combat the Bar
-- (secure buttons) moves when combat ends.
--
-- The anchors of all the Bars there can be are registered when this file loads,
-- as the Core asks: it lists them in that order, so the Bars stand one below
-- the other in the Hub's Move..., before the Reagent Strip and the Replace
-- popup. The Core cannot take an anchor back: one of a Bar that is not there
-- has no `size` and `module`, so the editor (which skips a descriptor without
-- a size) and Move... (which lists a Module's) leave it out, and gets them
-- when the Bar is added.
Bar.ANCHOR = "SnackBar.Bar"

-- The anchor's id of Bar n.
function Bar.AnchorID(n) return (not n or n == 1) and Bar.ANCHOR or (Bar.ANCHOR .. n) end

local function scaleNow(n) return ns.App.BarSettings(n, ns.App.MoveTarget()).scale / 100 end

local function scaled(p, s)
  return { point = p.point, relPoint = p.relPoint or p.point, x = (p.x or 0) * s, y = (p.y or 0) * s }
end

-- They are the Bars of the Setup that Move... is about (App.MoveTarget), which the
-- editor finds on screen once it is open (App.StartPlacing).
local function anchorSize(n)
  local settings = ns.App.BarSettings(n, ns.App.MoveTarget())
  local count = #(split()[n] or {})
  -- Nothing shows (Hide empty, Hide used, no Snack on it): the Snacks it holds, one at least.
  if count == 0 then count = math.max(1, #(ns.View.Split(ns.App.Cells(), ns.App.BarOf, ns.App.Bars())[n] or {})) end
  local layout = ns.Layout.Compute(settings, count)
  local s = settings.scale / 100
  return layout.width * s, layout.height * s
end

local function anchorRead(n)
  local p = ns.App.BarPlace(n, ns.App.MoveTarget())
  return p and scaled(p, scaleNow(n)) or nil
end

-- The editor asks for it first, before it says that it is open.
local function anchorDefault(n)
  ns.App.StartPlacing()
  return scaled(ns.Layout.Pin(ns.Layout.DefaultPlace(n), ns.App.BarSettings(n, ns.App.MoveTarget())), scaleNow(n))
end

-- Saves position p (UIParent units; nil: the default place) and moves Bar n there.
local function anchorSave(n, p)
  if not p then return Bar.ResetPosition(n) end
  local s = scaleNow(n)
  local w, h = anchorSize(n)
  local settings = ns.App.BarSettings(n, ns.App.MoveTarget())
  p = ns.Layout.Pin(scaled(p, 1 / s), settings, (settings.orientation == "vertical" and w or h) / s)
  local i = ns.App.MoveTarget()
  ns.App.SaveBarPlace(n, p, i)
  if i ~= ns.App.OnScreen() then return true end -- in combat: it is there when it shows
  local bar = bars[n]
  if not bar then return true end
  if ns.Game.InCombat() then
    bar.reset = true -- restorePosition when combat ends
    return false
  end
  restorePosition(bar)
  savePosition(bar)
  return true
end

-- The first Bar's, by name (the Reagent Strip and the tests go by them).
function Bar.AnchorSize() return anchorSize(1) end
function Bar.AnchorRead() return anchorRead(1) end
function Bar.AnchorDefault() return anchorDefault(1) end
function Bar.AnchorSave(p) return anchorSave(1, p) end

local descriptors = {} -- n -> the descriptor registered for Bar n

local function register(n)
  local size = n == 1 and Bar.AnchorSize or function() return anchorSize(n) end
  local ok, d = pcall(OmnyForever.RegisterAnchor, Bar.AnchorID(n), {
    module = "SnackBar",
    label = n == 1 and "Bar" or ("Bar " .. n),
    accent = { C.accent[1], C.accent[2], C.accent[3] },
    size = size,
    read = n == 1 and Bar.AnchorRead or function() return anchorRead(n) end,
    default = n == 1 and Bar.AnchorDefault or function() return anchorDefault(n) end,
    save = n == 1 and Bar.AnchorSave or function(p) return anchorSave(n, p) end,
  })
  if ok and d then
    d.barSize = size
    descriptors[n] = d
  end
end

-- The anchors as the Bars of App.MoveTarget are now: one for each Bar there is, none shown for
-- a Bar that was removed, each by its name (App.BarTitleOf).
syncAnchors = function()
  for n, bar in pairs(bars) do
    if bar.mover then bar.mover.label:SetText(moverTitle(n)) end
  end
  if not (OmnyForever and OmnyForever.RegisterAnchor) then return end
  local target = ns.App.MoveTarget()
  local count = ns.App.Bars(target)
  for n = 1, ns.Snacks.MAX_BARS do
    local there = n <= count
    local d = descriptors[n]
    if d then
      d.size = there and d.barSize or nil
      d.module = there and "SnackBar" or nil
      d.label = ns.App.BarTitleOf(n, target)
    end
  end
end

function Bar.SyncAnchors() syncAnchors() end

if OmnyForever and OmnyForever.RegisterAnchor then
  for n = 1, ns.Snacks.MAX_BARS do
    register(n)
    local d = descriptors[n]
    if d and n > 1 then d.size, d.module = nil, nil end -- until there is that Bar
  end
end
