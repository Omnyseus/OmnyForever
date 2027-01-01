-- SnackBar: the Reagent Strip on screen. A plain icon with its count for each
-- Reagent on the Setup's Reagent Bar that is low (Core/Reagents.lua: Reagents.Shown), nothing
-- while all are plenty. Docked beside the first Bar, at the end it grows to
-- (Layout.Dock), in the Bar's place while that shows nothing, or on its own with an anchor in the Core's layout editor. Which
-- Reagents, where and how it looks is each Setup's own (Store:ReagentSettings).
--
-- Nothing on it is secure: a click uses no item, a right-click makes the
-- Reagent Dismissed. The frame is parented to UIParent and only anchored to
-- the Bar, so it comes, goes and moves in combat too, where the Bar has to
-- wait (tried in game 2026-12-31, wow-data forever/FACTS.md).
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Strip = {}
ns.Strip = Strip

Strip.ANCHOR = "SnackBar.Reagents"

local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"

local frame, border, background
local icons = {}

-- Its settings in Setup i (nil: the one on screen), and the first Bar's when it is
-- docked to that: then it runs as the Bar does.
local function look(i)
  local settings = ns.App.ReagentSettings(i)
  if not settings.reagentsDocked then return settings end
  local bar = ns.Bar.Laid() or ns.App.BarSettings(1)
  settings.orientation, settings.anchor, settings.grow = bar.orientation, bar.anchor, bar.grow
  return settings, bar
end
local shownCount = 0
local descriptor -- of the layout editor, while this Core has one

-- Position ------------------------------------------------------------------------------
-- On its own: saved in UIParent units (the layout editor's), so a change of
-- Scale leaves it where it is.

-- The Strip is never Stacked: it has no times.
local function layoutFor(settings, n)
  return ns.Layout.Compute({ layout = "one", orientation = settings.orientation, size = settings.size, gap = settings.gap }, n)
end

local function sizeNow()
  local settings = look(ns.App.MoveTarget())
  local layout = layoutFor(settings, math.max(1, shownCount))
  local s = settings.scale / 100
  return layout.width * s, layout.height * s
end

local function default()
  return { point = "CENTER", relPoint = "CENTER", x = 0, y = ns.Layout.STRIP_Y }
end

local function place(settings, like)
  frame:ClearAllPoints()
  local bar = like and ns.Bar.Frame()
  if bar then
    local d, ratio = ns.Layout.Dock(like, not ns.Bar.IsShown()), like.scale / settings.scale
    frame:SetPoint(d.point, bar, d.relPoint, d.x * ratio, d.y * ratio)
    return
  end
  local p = ns.App.StripPlace() or default()
  local s = settings.scale / 100 -- offsets are in the frame's own scale
  frame:SetPoint(p.point, UIParent, p.relPoint, p.x / s, p.y / s)
end

-- Saves place p (nil: the default) for Setup i, held by the side that stays put when
-- Reagents come and go (the Anchor setting).
local function save(p, i)
  if p then
    local settings = look(i)
    local w, h = sizeNow()
    p = ns.Layout.Hold(p, ns.Layout.AnchorPoint(settings.orientation, settings.anchor, settings.grow), w, h)
  end
  ns.App.SaveStripPlace(p, i)
  Strip.Update()
  return true
end

function Strip.ResetPosition() return save(nil, ns.App.OnScreen()) end

if OmnyForever and OmnyForever.RegisterAnchor then
  local ok, d = pcall(OmnyForever.RegisterAnchor, Strip.ANCHOR, {
    module = "SnackBar", label = "Reagents", accent = { C.accent[1], C.accent[2], C.accent[3] },
    size = sizeNow, save = function(p) return save(p, ns.App.MoveTarget()) end,
    -- (The editor asks for it first: it is about the Setup open in the tab, as for a Bar.)
    default = function() ns.App.StartPlacing() return default() end,
    read = function() return ns.App.StripPlace(ns.App.MoveTarget()) end,
  })
  descriptor = ok and d or nil
end

-- The editor lists the Strip only while it stands on its own (an anchor
-- cannot be taken back: without `size` and `module` it is left out, as that
-- of a removed Bar).
local function syncAnchor(docked)
  if not descriptor then return end
  descriptor.size = not docked and sizeNow or nil
  descriptor.module = not docked and "SnackBar" or nil
end
syncAnchor(true)
function Strip.SyncAnchor() syncAnchor(ns.App.ReagentSettings(ns.App.MoveTarget()).reagentsDocked) end

-- Icons ---------------------------------------------------------------------------------

local function tooltip(self)
  local r = self.reagent
  if not r then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  local ok = r.itemID and GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, r.itemID)
  if not ok then GameTooltip:AddLine(r.name or ("item " .. r.itemID), 1, 1, 1) end
  local color = r.count > 0 and C.warn or C.empty
  GameTooltip:AddLine(r.count .. " in your bags. Shows at " .. r.showAt .. " or fewer.", color[1], color[2], color[3])
  if r.loose then GameTooltip:AddLine("Not in your ammo slot yet. Click: put it there.", C.warn[1], C.warn[2], C.warn[3], true) end
  GameTooltip:AddLine("Used by " .. (r.ammo and "your bow, gun or crossbow" .. (r.slotted and ": in your ammo slot now" or "") or ns.Reagents.UseText(r)), 1, 1, 1, true)
  if r.ammo then GameTooltip:AddLine(r.slotted and "Right-click: swap to other ammunition you carry." or "Right-click: put it in your ammo slot.", 0.7, 0.7, 0.7, true) end
  GameTooltip:AddLine((r.ammo and "Shift + right-click" or "Right-click") .. ": hide it until the next loading screen.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end

local function newIcon(i)
  local b = CreateFrame("Frame", nil, frame)
  b.reagentIcon = true
  Style.Fill(b, C.line)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 1, -1)
  b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.setBorder = Style.Border(b, C.line, "OVERLAY")
  b.count = Style.Text(b, "NumberFontNormal", C.text)
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b.count:SetJustifyH("RIGHT")
  -- As a low count on the Bar: bigger, with a thick outline.
  local font, size = b.count:GetFont()
  if font then b.count:SetFont(font, size + 2, "THICKOUTLINE") end
  -- Over ammunition that is not in the ammo slot yet.
  b.equip = Style.Text(b, "GameFontNormalSmall", C.empty)
  b.equip:SetPoint("TOP", 0, -2)
  font = b.equip:GetFont()
  if font then b.equip:SetFont(font, 10, "OUTLINE") end
  b.equip:SetText("Equip")
  b:EnableMouse(true)
  b:SetScript("OnEnter", tooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnMouseUp", function(self, button)
    if not self.reagent then return end
    if button == "LeftButton" and self.reagent.loose then return ns.App.EquipAmmo(self.reagent.itemID) end
    if button ~= "RightButton" then return end
    if self.reagent.ammo and not IsShiftKeyDown() then return ns.App.SwapAmmo(self.reagent.itemID) end
    GameTooltip:Hide()
    ns.App.DismissReagent(self.reagent.id)
  end)
  icons[i] = b
  return b
end

local function draw(b, r)
  b.reagent = r
  b.icon:SetTexture(r.icon or QUESTION_MARK)
  local none = r.count == 0
  b.icon:SetDesaturated(none)
  b.icon:SetAlpha(none and 0.6 or 1)
  b.count:SetText(tostring(r.count))
  local color = none and C.empty or C.warn
  b.equip:SetShown(r.loose == true)
  b.count:SetTextColor(color[1], color[2], color[3])
  if r.loose then color = C.empty end
  b.setBorder(color[1], color[2], color[3])
end

-- Build ---------------------------------------------------------------------------------

-- Once, at login, after the Bar.
function Strip.Create()
  if frame then return end
  frame = CreateFrame("Frame", "OmnyForeverSnackBarReagents", UIParent)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  background = Style.Fill(frame, C.bg)
  border = CreateFrame("Frame", nil, frame)
  border:SetAllPoints()
  Style.Border(border, C.line)
  frame:Hide()
end

-- Shows the Reagents that are low now, at any time (also in combat).
function Strip.Update()
  if not frame then return end
  local settings, like = look()
  Strip.SyncAnchor()
  local list = settings.shown and ns.App.Settings().showReagents and ns.App.LowReagents() or {}
  shownCount = #list
  local layout = layoutFor(settings, #list)
  if #list > 0 then
    frame:SetScale(settings.scale / 100)
    frame:SetSize(layout.width, layout.height)
    place(settings, like)
    background:SetShown(settings.background)
    border:SetShown(settings.background)
  end
  for i = 1, math.max(#list, #icons) do
    local b, r = icons[i] or newIcon(i), list[i]
    if r then
      b:ClearAllPoints()
      b:SetSize(settings.size, settings.size)
      b:SetPoint("TOPLEFT", frame, "TOPLEFT", layout.cells[i].x, -layout.cells[i].y)
      draw(b, r)
    else
      b.reagent = nil
    end
    b:SetShown(r ~= nil)
  end
  frame:SetShown(#list > 0)
end

function Strip.IsShown() return frame ~= nil and frame:IsShown() end
