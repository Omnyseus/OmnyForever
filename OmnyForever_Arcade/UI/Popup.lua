-- Arcade: the Challenge popup (260x96): "Bob challenges you to a Class Duel",
-- Accept / Decline and the time left to answer. Movable, position per
-- account in OmnyArcadeDB.popup; top centre by default. Only one at a time.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Popup = {}
ns.Popup = Popup

local W, H = 260, 96
local frame, icon, text, seconds, timer

local function S() return ns.App.session end

local function savePosition(point, relPoint, x, y)
  if type(OmnyArcadeDB) == "table" then OmnyArcadeDB.popup = { point = point, relPoint = relPoint, x = x, y = y } end
end

local function build()
  frame = CreateFrame("Frame", "OmnyArcadeChallengePopup", UIParent)
  frame:SetSize(W, H)
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  Style.Fill(frame, C.bg)
  Style.Border(frame, C.accent)
  frame:Hide()
  local bar = Style.TitleBar(frame, "Arcade - Challenge", 20)
  Style.Movable(frame, bar, savePosition)
  seconds = Style.Text(bar, "GameFontHighlightSmall", C.dim)
  seconds:SetPoint("RIGHT", -8, 0)
  local holder = CreateFrame("Frame", nil, frame)
  holder:SetSize(28, 28)
  holder:SetPoint("TOPLEFT", 10, -28)
  icon = holder:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  text = Style.Text(frame, "GameFontHighlightSmall", C.text)
  text:SetPoint("TOPLEFT", 46, -28)
  text:SetWidth(W - 56)
  text:SetJustifyH("LEFT")
  local accept = Style.Button(frame, "Accept", 112, 24, function() ns.App.AcceptChallenge() end)
  accept:SetPoint("BOTTOMLEFT", 12, 10)
  local wash = Style.Rect(accept, { C.accent[1], C.accent[2], C.accent[3], 0.35 }, "BORDER")
  wash:SetAllPoints()
  local decline = Style.Button(frame, "Decline", 112, 24, function() S():DeclineChallenge() end)
  decline:SetPoint("BOTTOMRIGHT", -12, 10)
  timer = Style.Bar(frame, W - 2, 2)
  timer:SetPoint("BOTTOMLEFT", 1, 1)
  timer:SetColor(C.accent)
  local elapsed = 0
  frame:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.2 then return end
    elapsed = 0
    Popup.Refresh()
  end)
  local p = type(OmnyArcadeDB) == "table" and OmnyArcadeDB.popup
  if type(p) == "table" and p.point then
    frame:SetPoint(p.point, UIParent, p.relPoint or p.point, p.x or 0, p.y or 0)
  else
    frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
  end
end

-- Shows or hides the popup for the Challenge to answer. A rematch shows in the
-- Duel window instead while it is open.
function Popup.Refresh()
  local inv = S().incoming
  local inWindow = inv and inv.rematch and ns.Duel.IsShown()
  if not inv or inWindow then
    if frame then frame:Hide() end
    return
  end
  if not frame then build() end
  if not frame:IsShown() then
    frame:Show()
    ns.App.Sound("challenge")
  end
  local name = Style.Short(inv.from)
  Style.SetClassIcon(icon, nil)
  icon:SetTexture("Interface\\Icons\\Ability_DualWield")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  text:SetText(Style.Colored(name, C.accent) .. (inv.rematch and " wants a rematch." or " challenges you to a Class Duel."))
  local left = math.max(0, inv.deadline - ns.Game.Now())
  seconds:SetText(tostring(math.ceil(left)))
  timer:SetValue(left, ns.Session.REPLY_TIME)
end
