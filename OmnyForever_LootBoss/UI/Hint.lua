-- LootBoss: the Hint's banner at the top centre of the screen: one line per
-- Boss hinted and not yet in the Alert, "<Boss> killed - Real not looted
-- yet.", with "No Real" (marks the Boss ✗, as in the Alert) and "x"
-- (dismisses that Hint: no Alert for that kill). It stays until its Bosses
-- join the Alert (or their Real comes); no sound. Only the buttons take the
-- mouse, the bar itself never covers a click. The chat line of the Hint is
-- Main.lua's.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Hint = {}
ns.Hint = Hint

local WIDTH, LINE_H = 460, 28

local banner
local lines = {}

local function line(i)
  if lines[i] then return lines[i] end
  local f = CreateFrame("Frame", nil, banner)
  f:SetSize(WIDTH, LINE_H)
  f:SetPoint("TOPLEFT", 0, -(i - 1) * LINE_H)
  f:EnableMouse(false)
  f.dismiss = Style.Button(f, "x", 20, 20, function(self)
    if self.bossID then ns.App.DismissHint(self.bossID) end
  end)
  f.dismiss:SetPoint("RIGHT", -5, 0)
  f.noReal = Style.Button(f, "No Real", 62, 20, function(self)
    if self.bossID then ns.App.NoReal(self.bossID) end
  end)
  f.noReal:SetPoint("RIGHT", f.dismiss, "LEFT", -4, 0)
  f.noReal:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("No Real from this boss", 1, 1, 1)
    GameTooltip:AddLine("Marks it \"pays no Real\" in the boss list: it never reminds you again.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  f.noReal:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.text = Style.Text(f, "GameFontHighlight", C.text)
  f.text:SetPoint("LEFT", 14, 0)
  f.text:SetPoint("RIGHT", f.noReal, "LEFT", -6, 0)
  f.text:SetJustifyH("CENTER")
  f.text:SetWordWrap(false)
  lines[i] = f
  return f
end

local function create()
  banner = CreateFrame("Frame", "LootBossHint", UIParent)
  banner:SetWidth(WIDTH)
  banner:SetPoint("TOP", UIParent, "TOP", 0, -150)
  banner:SetFrameStrata("HIGH")
  banner:EnableMouse(false)
  Style.Fill(banner, { C.bg[1], C.bg[2], C.bg[3], 0.92 })
  Style.Border(banner, C.line)
  local stripe = Style.Rect(banner, C.accent, "ARTWORK")
  stripe:SetPoint("TOPLEFT", 1, -1)
  stripe:SetPoint("BOTTOMLEFT", 1, 1)
  stripe:SetWidth(3)
  banner:Hide()
end

-- Shows the banner for the Bosses whose Hint shows ({ { id, name }, … }), a
-- line each; hides it when there are none.
function Hint.Refresh(bosses)
  if #bosses == 0 then
    if banner then banner:Hide() end
    return
  end
  if not banner then create() end
  local hex = string.format("|cff%02x%02x%02x", C.accent[1] * 255, C.accent[2] * 255, C.accent[3] * 255)
  for i, boss in ipairs(bosses) do
    local f = line(i)
    f.text:SetText(ns.Reminder.HintText({ boss.name }, hex .. "Real|r"))
    f.noReal.bossID, f.dismiss.bossID = boss.id, boss.id
    f:Show()
  end
  for i = #bosses + 1, #lines do lines[i]:Hide() end
  banner:SetHeight(#bosses * LINE_H + 2)
  banner:Show()
end
