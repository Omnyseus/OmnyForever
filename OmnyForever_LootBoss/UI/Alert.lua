-- LootBoss: the Alert window. One row per Boss in the Alert ("<Boss>: Real
-- not looted!", its dungeon, a "No Real from this boss" button) and a Close
-- button; which Bosses it lists is the Reminder's (Core/Reminder.lua), the
-- sound Main.lua's. Hidden while empty. Movable by its title bar; the
-- position is kept in LootBossDB.alert (per account).
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Alert = {}
ns.Alert = Alert

local WIDTH, PAD, TITLE_H, ROW_H, FOOT_H = 360, 8, 24, 38, 34

local frame, closeButton
local rows = {} -- row frames, reused

-- Position ----------------------------------------------------------------------------

local function savePosition()
  if type(LootBossDB) ~= "table" then return end
  local point, _, relPoint, x, y = frame:GetPoint(1)
  LootBossDB.alert = { point = point, relPoint = relPoint, x = x, y = y }
end

-- The saved position, else the top of the screen below the Hint's banner.
local function restorePosition()
  frame:ClearAllPoints()
  local p = type(LootBossDB) == "table" and LootBossDB.alert
  if type(p) == "table" and type(p.point) == "string" then
    frame:SetPoint(p.point, UIParent, p.relPoint or p.point, tonumber(p.x) or 0, tonumber(p.y) or 0)
  else
    frame:SetPoint("TOP", UIParent, "TOP", 0, -190)
  end
end

-- Frame ---------------------------------------------------------------------------------

local function createTitle()
  local title = CreateFrame("Frame", nil, frame)
  title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(TITLE_H)
  Style.Fill(title, C.title)
  title:EnableMouse(true)
  title:RegisterForDrag("LeftButton")
  title:SetScript("OnDragStart", function() frame:StartMoving() end)
  title:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    frame:SetUserPlaced(false) -- LootBossDB keeps the position, not the layout cache
    savePosition()
  end)
  local name = Style.Text(title, "GameFontNormal", C.accent)
  name:SetPoint("LEFT", PAD + 2, 0)
  name:SetText("LootBoss")
  local what = Style.Text(title, "GameFontHighlightSmall", C.warn)
  what:SetPoint("LEFT", name, "RIGHT", 8, 0)
  what:SetText("Real not looted")
end

local function row(i)
  if rows[i] then return rows[i] end
  local f = CreateFrame("Frame", nil, frame)
  f:SetSize(WIDTH - 2 * PAD, ROW_H - 4)
  f:SetPoint("TOPLEFT", PAD, -TITLE_H - 4 - (i - 1) * ROW_H)
  Style.Fill(f, C.panel)
  Style.Border(f, C.line)
  f.name = Style.Text(f, "GameFontHighlightSmall", C.text)
  f.name:SetPoint("TOPLEFT", 8, -5)
  f.name:SetWidth(WIDTH - 2 * PAD - 170)
  f.name:SetJustifyH("LEFT")
  f.name:SetWordWrap(false)
  f.dungeon = Style.Text(f, "GameFontDisableSmall", C.dim)
  f.dungeon:SetPoint("BOTTOMLEFT", 8, 5)
  f.dungeon:SetWidth(WIDTH - 2 * PAD - 170)
  f.dungeon:SetJustifyH("LEFT")
  f.dungeon:SetWordWrap(false)
  f.noReal = Style.Button(f, "No Real from this boss", 148, 20, function(self)
    if self.bossID then ns.App.NoReal(self.bossID) end
  end)
  f.noReal:SetPoint("RIGHT", -7, 0)
  f.noReal:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("No Real from this boss", 1, 1, 1)
    GameTooltip:AddLine("Marks it \"pays no Real\" in the boss list: it never reminds you again.", 0.7, 0.7, 0.7, true)
    GameTooltip:AddLine("A Real from it later undoes this by itself.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  f.noReal:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = f
  return f
end

local function create()
  frame = CreateFrame("Frame", "LootBossAlert", UIParent)
  frame:SetWidth(WIDTH)
  frame:SetFrameStrata("HIGH")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:Hide()
  Style.Fill(frame, C.bg)
  Style.Border(frame, C.warn, "OVERLAY")
  createTitle()
  closeButton = Style.Button(frame, "Close", 70, 22, function() ns.App.CloseReminder() end)
  closeButton:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  local hint = Style.Text(frame, "GameFontDisableSmall", C.faint)
  hint:SetPoint("BOTTOMLEFT", PAD + 2, PAD + 5)
  hint:SetText("Loot the corpse, or close this.")
  frame:SetScript("OnShow", restorePosition)
end

-- Shows the Alert with the Bosses in it ({ { id, name, dungeon }, … }, from
-- Reminder:Alert), or hides it when there are none.
function Alert.Refresh(bosses)
  if #bosses == 0 then
    if frame then frame:Hide() end
    return
  end
  if not frame then create() end
  for i, boss in ipairs(bosses) do
    local f = row(i)
    f.name:SetText(boss.name .. ": Real not looted!")
    f.dungeon:SetText(boss.dungeon or "")
    f.noReal.bossID = boss.id
    f:Show()
  end
  for i = #bosses + 1, #rows do rows[i]:Hide() end
  frame:SetHeight(TITLE_H + 4 + #bosses * ROW_H + FOOT_H)
  frame:Show()
end
