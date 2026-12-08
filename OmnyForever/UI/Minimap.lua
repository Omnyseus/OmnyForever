-- Omny Forever: the Minimap Button (no external libraries). Click toggles the
-- Hub, drag moves it around the minimap (angle in OmnyForeverDB.minimap).
-- Tooltip: "Omny Forever", one section per Loaded Module that registered a
-- tooltip, the click hint.
local _, ns = ...

local Core = OmnyForever
local C = Core.Style.COLOR

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local RADIUS = 80
local button

local function place()
  local angle = math.rad(OmnyForeverDB.minimap.angle)
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * RADIUS, math.sin(angle) * RADIUS)
end

local function onDragUpdate()
  local mx, my = Minimap:GetCenter()
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  OmnyForeverDB.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
  place()
end

local function showTooltip(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("Omny Forever", C.accent[1], C.accent[2], C.accent[3])
  for _, m in ipairs(Core.Modules()) do
    if m.tooltip then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(m.name, m.accent[1], m.accent[2], m.accent[3])
      m.tooltip(GameTooltip)
    end
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Click: open / close   Drag: move", C.faint[1], C.faint[2], C.faint[3])
  GameTooltip:Show()
end

function MinimapButton.Init()
  button = CreateFrame("Button", "OmnyForeverMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local background = button:CreateTexture(nil, "BACKGROUND")
  background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  background:SetSize(20, 20)
  background:SetPoint("TOPLEFT", 7, -5)

  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(Core.ICON)
  icon:SetSize(17, 17)
  icon:SetPoint("TOPLEFT", 7, -6)

  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")

  button:SetScript("OnClick", function() Core.ToggleHub() end)
  button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", onDragUpdate) end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  button:SetScript("OnEnter", showTooltip)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place()
end
