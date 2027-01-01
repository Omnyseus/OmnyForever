-- YardSale: the button in the vendor's window, in the strip along its bottom edge
-- left of the player's money, which is empty at ordinary vendors (measured
-- 2027-01-01: 208 x 22 from the left; below the window other AddOns put buttons).
-- Its tooltip names what the next press sells.
local _, ns = ...

local Style = ns.Style
local Text, Batch = ns.Text, ns.Batch

local Button = {}
ns.Button = Button

local button
local items = {}
local continues = false -- a Batch was already sold at this visit

-- The line above the total, in the middle of an empty row. It is a texture of the
-- tooltip itself: a frame of our own lay under the tooltip's background however high its
-- level was (seen in game at 500 and at 9000, 2027-01-01). Others use the tooltip too, so
-- the line goes whenever the tooltip is cleared or hidden.
local sum
local function hideSum() if sum then sum:Hide() end end
local function hideTooltip()
  hideSum()
  if GameTooltip then GameTooltip:Hide() end
end

local function drawSum(row)
  local text = _G["GameTooltipTextLeft" .. row]
  local width = ns.Game.Number(GameTooltip:GetWidth())
  if not (text and width) then return end
  if not sum then
    sum = Style.Rect(GameTooltip, { 0.6, 0.6, 0.6, 1 }, "OVERLAY")
    GameTooltip:HookScript("OnTooltipCleared", hideSum)
    GameTooltip:HookScript("OnHide", hideSum)
  end
  sum:SetSize(width - 20, 1) -- the tooltip keeps 10 free on each side
  sum:ClearAllPoints()
  sum:SetPoint("LEFT", text, "LEFT")
  sum:Show()
end

local function showTooltip()
  hideSum()
  if not button:IsVisible() or not GameTooltip then return end
  GameTooltip:SetOwner(button, "ANCHOR_BOTTOMRIGHT")
  GameTooltip:AddLine("YardSale", 1, 1, 1)
  if button.square then GameTooltip:AddLine(button.label:GetText(), 1, 0.82, 0) end -- the square has no room for it
  local worth, row = 0, nil
  for i = 1, math.min(#items, Batch.LIMIT) do
    local item = items[i]
    local price = item.vendor * item.count -- of the whole stack, so the lines add up to the sum below
    worth = worth + price
    local c = Style.QUALITY[item.quality or 1] or Style.QUALITY[1]
    GameTooltip:AddDoubleLine((item.name or "?") .. (item.count > 1 and " x" .. item.count or "") .. "  |cff999999" .. Text.WHY[item.why] .. "|r", Text.Column(price),
      c[1], c[2], c[3], 1, 1, 1)
  end
  if #items > 0 then
    GameTooltip:AddLine(" ")
    row = GameTooltip:NumLines()
    GameTooltip:AddDoubleLine("Total", Text.Column(worth), 1, 0.82, 0, 1, 0.82, 0)
    GameTooltip:AddLine("The vendor's Buyback holds them all.", 0.6, 0.6, 0.6)
  end
  if #items > Batch.LIMIT then
    GameTooltip:AddLine((#items - Batch.LIMIT) .. " more wait for the next press.", 0.6, 0.6, 0.6)
  end
  if continues and #items > 0 then
    GameTooltip:AddLine("Look at Buyback first: these push the items you just sold out of it.", 1, 0.82, 0, true)
  end
  GameTooltip:AddLine("Right-click: choose what is sold.", 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
  if row then drawSum(row) end
end

-- EllesmereUI's vendor window fills the strip with its own footer: square buttons on
-- the left, the money on the right. The footer has no name, its money has. Asked
-- whether it is shown, not visible: the window itself may open later.
local function ellesmereFooter()
  local funds = _G.EUI_MerchantListFunds
  local footer = type(funds) == "table" and funds:GetParent()
  return footer and footer:IsShown() and footer or nil
end

local SQUARE, GAP = 30, 5 -- EllesmereUI's buttons in that footer
local ACTIONS = { "MerchantRepairItemButton", "MerchantRepairAllButton", "MerchantGuildBankRepairButton", "MerchantSellAllJunkButton" }

local function shown(name)
  local frame = _G[name]
  return type(frame) == "table" and frame:IsShown() or false
end

-- Where the next square of the footer starts; nil when the money leaves no room for it.
local function footerX()
  local n = 0
  for _, name in ipairs(ACTIONS) do if shown(name) then n = n + 1 end end
  local x = n * (SQUARE + GAP)
  if shown("MerchantBuyBackItem") then
    if n == #ACTIONS then return nil end
    x = x + (n > 0 and GAP + 1 or 0) + SQUARE + GAP -- a divider stands before it
  end
  return x
end

-- In EllesmereUI's footer: a square like its own, the logo with the count in the corner.
-- Else the long button with the logo and the words.
local function shape(square)
  local icon, border = button.icon, Style.COLOR.accent
  if square then border = Style.COLOR.line end
  button:SetSize(square and SQUARE or 150, square and SQUARE or 15)
  button.paintBorder(border[1], border[2], border[3], border[4])
  icon:ClearAllPoints()
  icon:SetSize(square and 20 or 12, square and 20 or 12)
  if square then icon:SetPoint("CENTER") else icon:SetPoint("LEFT", 4, 0) end
  local idle = square and #items == 0
  icon:SetDesaturated(idle)
  icon:SetAlpha(idle and 0.45 or 1)
  button.label:SetShown(not square)
  button.count:SetShown(square and #items > 0)
  button.square = square
end

-- A vendor who takes other currencies shows them in the strip: then the button hangs
-- below the window, one row under the tabs and other AddOns' buttons.
-- The window's metal border and its shadow cover the lowest 7 units (screenshot and probe).
-- Asked of the vendor at every look, not of the frame that shows them: that one
-- starts out shown, and is put away before it was ever visible, without an OnHide.
local function place()
  local footer = ellesmereFooter()
  local x = footer and footerX()
  shape(x ~= nil and footer ~= nil)
  button:ClearAllPoints()
  if button.square then button:SetPoint("LEFT", footer, "LEFT", x, -3)
  elseif footer or ns.Game.OtherCurrencies() then button:SetPoint("TOPRIGHT", MerchantFrame, "BOTTOMRIGHT", -4, -34)
  else button:SetPoint("BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", 9, 8) end
end

local function build()
  if button or type(MerchantFrame) ~= "table" then return end
  button = Style.Button(MerchantFrame, "", 150, 15, function(_, mouse)
    if mouse == "RightButton" then OmnyForever.OpenHub("YardSale") else ns.App.Sell() end
  end)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:SetFrameLevel((ns.Game.Number(MerchantFrame:GetFrameLevel()) or 1) + 10) -- above the window's border
  -- The logo and a coloured border, as on SnackBar's button at the auction house.
  button.paintBorder = Style.Border(button, Style.COLOR.accent, "ARTWORK")
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(OmnyForever.ICON)
  button.icon = icon
  button.label:ClearAllPoints()
  button.label:SetPoint("LEFT", icon, "RIGHT", 5, 0)
  button.count = Style.Text(button, "NumberFontNormalSmall", Style.COLOR.accent)
  button.count:SetPoint("BOTTOMRIGHT", -2, 2)
  -- The Buyback tab and the repair buttons change what stands in EllesmereUI's footer.
  for _, update in ipairs({ "MerchantFrame_Update", "MerchantFrame_UpdateRepairButtons" }) do
    if type(_G[update]) == "function" then hooksecurefunc(update, place) end
  end
  button:SetScript("OnEnter", function(self) self.hovered = true; showTooltip() end)
  button:SetScript("OnLeave", function(self) self.hovered = false; hideTooltip() end)
end

-- Shows `list` (Pick.List) as what is for sale. again: see Text.Button.
function Button.Show(list, selling, again)
  build()
  if not button then return end
  items, continues = list, again or false
  button.count:SetText(selling and "..." or #list)
  place()
  C_Timer.After(0, place) -- EllesmereUI builds its footer when the window first opens, maybe after this
  button.label:SetText(Text.Button(#list, selling, again))
  local c = (#list > 0 and not selling) and Style.COLOR.accent or Style.COLOR.dim
  button.label:SetTextColor(c[1], c[2], c[3])
  button:Show()
  if button.hovered then showTooltip() end
end
