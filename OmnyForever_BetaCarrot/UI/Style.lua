-- BetaCarrot: the Omny Forever Core's flat dark Style in BetaCarrot's orange,
-- plus the item square of the BetaCarrot tab.
local _, ns = ...

local UI = ns.UI or {}
ns.UI = UI

local Style = OmnyForever.NewStyle({
  accent = { 1.0, 0.541, 0.165 },
  accentSoft = { 1.0, 0.690, 0.400 },
  slotEmpty = { 0.106, 0.122, 0.149, 1 },
  slotEmptyLine = { 0.212, 0.243, 0.290, 1 },
  paused = { 1.0, 0.361, 0.302 },               -- "Paused" (tab footer, tooltip section)
  pausedFoot = { 0.243, 0.086, 0.078, 1 },      -- the tab's footer while Paused
  -- The Conditions editor and the zone picker:
  bad = { 1.0, 0.361, 0.302 },                  -- a Condition without values ("Pick at least one")
  ignored = { 0.294, 0.322, 0.361, 1 },         -- the "Ignore" segment when chosen
  negated = { 0.706, 0.278, 0.165, 1 },         -- the "Is not" segment when chosen
  onAccent = { 0.102, 0.071, 0.024 },           -- text on the accent ("Is" chosen)
  chip = { 0.122, 0.141, 0.173, 1 },            -- a Place chip
  picked = { 0.169, 0.129, 0.090, 1 },          -- a ticked value option
  changed = { 0.478, 0.290, 0.133, 1 },         -- PRESET, CHANGED tag, "Zones..." button
  popupLine = { 0.227, 0.255, 0.298, 1 },       -- the zone picker's border
  input = { 0.047, 0.055, 0.071, 1 },           -- search / manual entry boxes
})
UI.Style = Style

-- Item square: icon with a 1px quality border, or an empty slot texture with
-- a dim border. button:SetItem(itemID | nil, emptyTexture)
function Style.ItemButton(parent, size)
  local C = Style.COLOR
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  local bg = Style.Fill(b, C.slotEmpty, "BACKGROUND")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 1, 1)
  b.icon:SetPoint("BOTTOMRIGHT", -1, -1)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- trim the default icon border
  local setBorder = Style.Border(b, C.slotEmptyLine, "OVERLAY")
  local hl = Style.Rect(b, { 1, 1, 1, 0.12 }, "HIGHLIGHT")
  hl:SetAllPoints()
  function b:SetItem(itemID, emptyTexture)
    self.itemID = itemID
    if itemID then
      self.icon:SetTexture(ns.WoW.ItemIcon(itemID))
      self.icon:SetDesaturated(false)
      self.icon:SetAlpha(1)
      local q = Style.QUALITY[ns.WoW.ItemQuality(itemID) or 1] or Style.QUALITY[1]
      setBorder(q[1], q[2], q[3], 1)
    else
      self.icon:SetTexture(emptyTexture)
      self.icon:SetDesaturated(true)
      self.icon:SetAlpha(0.35)
      setBorder(C.slotEmptyLine[1], C.slotEmptyLine[2], C.slotEmptyLine[3], 1)
    end
  end
  b.background = bg
  return b
end
