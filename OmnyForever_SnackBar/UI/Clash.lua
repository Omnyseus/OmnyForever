-- SnackBar: the window that warns when Auto-buy and EllesmereUI's restock would buy
-- the same Reagents, and asks which of the two buys them (App.ResolveClash). It
-- opens when Auto-buy is ticked for one, at a vendor who sells one, and from the
-- Shopping page. Closed without a choice, Auto-buy keeps waiting for these.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Clash = {}
ns.Clash = Clash

local WIDTH, ROW_H, ROWS_Y, FOOT_H = 380, 24, 78, 64
local BAR_H = 29 -- Style.Window's title bar and its border

local window
local rows = {}

local function rowAt(i)
  local row = rows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, window.body)
  row:SetPoint("TOPLEFT", 12, -(ROWS_Y + (i - 1) * ROW_H))
  row:SetPoint("TOPRIGHT", -12, -(ROWS_Y + (i - 1) * ROW_H))
  row:SetHeight(ROW_H)
  row.icon = Style.Icon(row, 18)
  row.icon:SetPoint("LEFT")
  row.numbers = Style.Text(row, "GameFontHighlightSmall", C.dim)
  row.numbers:SetPoint("RIGHT")
  row.numbers:SetJustifyH("RIGHT")
  row.name = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.name:SetPoint("LEFT", 26, 0)
  row.name:SetPoint("RIGHT", row.numbers, "LEFT", -8, 0)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  rows[i] = row
  return row
end

local function choose(who)
  window:Hide()
  ns.App.ResolveClash(who)
end

local function line(text, y, color)
  local t = Style.Text(window.body, "GameFontHighlightSmall", color)
  t:SetPoint("TOPLEFT", 12, -y)
  t:SetWidth(WIDTH - 26)
  t:SetJustifyH("LEFT")
  t:SetText(text)
end

local function create()
  window = Style.Window(WIDTH, 200, "SnackBar  |cffff9d38Two addons buy the same|r", { name = "OmnyForeverSnackBarClash", strata = "DIALOG" })
  window:SetPoint("CENTER", 0, 120)
  if type(UISpecialFrames) == "table" then tinsert(UISpecialFrames, "OmnyForeverSnackBarClash") end -- Escape closes it
  line("EllesmereUI's \"Restock at Vendors\" is set to buy these too. Together you would get too many, so SnackBar"
    .. " does not buy them until you choose.", 10, C.text)
  line("Which one should buy them?", 54, C.accent)
  local own = Style.Button(window.body, "SnackBar buys them", 172, 22, function() choose("snackbar") end)
  own:SetPoint("BOTTOMLEFT", 12, 30)
  local other = Style.Button(window.body, "EllesmereUI buys them", 172, 22, function() choose("ellesmere") end)
  other:SetPoint("BOTTOMRIGHT", -12, 30)
  local note = Style.Text(window.body, "GameFontDisableSmall", C.faint)
  note:SetPoint("BOTTOMLEFT", 12, 10)
  note:SetText("The other one is switched off for these. You can change that in its settings.")
end

-- Shows what clashes now; nothing (and false) when nothing does.
function Clash.Open()
  local list = ns.App.BuyClashes()
  if #list == 0 then
    Clash.Hide()
    return false
  end
  if not window then create() end
  for i = 1, math.max(#rows, #list) do
    local row, c = rowAt(i), list[i]
    row:SetShown(c ~= nil)
    if c then
      local item = ns.App.Item(c.itemID)
      row.icon.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      row.name:SetText(item.name or ("item " .. c.itemID))
      row.numbers:SetText("SnackBar: " .. (c.want and "up to " .. c.want or "full bag") .. "   EllesmereUI: up to " .. c.keep)
    end
  end
  window:SetHeight(BAR_H + ROWS_Y + #list * ROW_H + FOOT_H)
  window:Show()
  window:Raise()
  return true
end

function Clash.Hide() if window then window:Hide() end end

function Clash.IsShown() return window ~= nil and window:IsShown() end
