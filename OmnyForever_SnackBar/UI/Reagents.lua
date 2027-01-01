-- SnackBar: the Reagents of the character's class (Core/Reagents.lua), one row
-- each, on the Reagents side of Shopping (UI/Shop.lua shows it): Bags, Bank & alts, Want and Buy as of
-- the Snacks, what vendors fill up (Auto-buy) and from which count on each is low (Low at),
-- the same in every Setup. Which of them show on screen is each Setup's own
-- (UI/ReagentBar.lua).
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Page = {}
ns.ReagentTab = Page

local PAD = 16
local HEAD_Y, ROWS_Y, ROW_H = 40, 58, 34
local MAX_W = 760
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"
-- The columns: how far their right edge is from the row's.
local COLUMNS = {
  { key = "bags", label = "Bags", right = 406, width = 40, note = "In your bags." },
  { key = "rest", label = "Bank & alts", right = 326, width = 72, note = ns.Shop.REST_NOTE },
  { key = "want", label = "Want", right = 272, width = 48, note = "How many you like to carry." },
  { key = "missing", label = "Buy", right = 220, width = 46, note = "What is missing to the Want. From a vendor: what your bags lack, the bank does not count."
    .. " From the auction house: what bags and bank lack. Your other characters never count." },
  { key = "cost", label = "About", right = 126, width = 86, note = "About what Buy costs where it comes from: at a vendor, or at the auction house by Auctionator's last scan."
    .. " With nothing to buy, the price of one (ammunition: of 200)." },
  { key = "buy", label = "Auto-buy", right = 64, width = 54, note = "A vendor who sells it fills your bags up to the Want." },
  { key = "showAt", label = "Low at", right = 10, width = 46, note = "It shows on screen once your bags hold this many or fewer. The bank does not count." },
}
local NAME_RIGHT = 454
local FOOT_H = 74 -- below the rows: the switches for ammunition

local BUY_INTRO = "With Auto-buy ticked, a vendor who sells it fills you up to its Want."

local page -- once built

local function setColor(text, color) text:SetTextColor(color[1], color[2], color[3]) end

local function tooltip(owner, line, note)
  owner:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine(type(line) == "function" and line(self) or line, 1, 1, 1)
    GameTooltip:AddLine(type(note) == "function" and note(self) or note, 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Keeps what was typed into a number box, for the Reagent it was typed for.
-- False when nothing was being typed.
local function keep(box)
  local id = box.editing
  if not id then return false end
  box.editing = nil
  if box:GetText() ~= box.before then ns.App.SetReagent(id, box.field, box:GetText()) end
  return true
end

-- Keeps every number still being typed (before the page goes).
function Page.Commit()
  for _, row in ipairs(page and page.rows or {}) do
    for _, box in ipairs(row.boxes) do
      if keep(box) then box:ClearFocus() end
    end
  end
end

local function createBox(row, column, field)
  local box = CreateFrame("EditBox", nil, row)
  box.reagentBox, box.field = field, field
  box:SetSize(column.width, 19)
  box:SetPoint("RIGHT", -column.right, 0)
  Style.Fill(box, C.bg)
  Style.Border(box, C.line)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetJustifyH("CENTER")
  box:SetAutoFocus(false)
  box:SetNumeric(true)
  box:SetMaxLetters(4)
  box:SetScript("OnEditFocusGained", function(self)
    self.editing, self.before = row.itemID, self:GetText()
    self:HighlightText()
  end)
  box:SetScript("OnEditFocusLost", function(self)
    self:HighlightText(0, 0)
    if keep(self) then ns.Tab.Refresh() end
  end)
  box:SetScript("OnEnterPressed", function(self)
    if keep(self) then ns.Tab.Refresh() end
    self:ClearFocus()
  end)
  box:SetScript("OnEscapePressed", function(self)
    self.editing = nil
    self:ClearFocus()
    ns.Tab.Refresh()
  end)
  row[field] = box
  row.boxes[#row.boxes + 1] = box
  return box
end

-- What a column holds in a row.
local CREATE = {}

function CREATE.bags(row, column)
  local text = Style.Text(row, "GameFontHighlightSmall", C.dim)
  text:SetPoint("RIGHT", -column.right, 0)
  text:SetWidth(column.width)
  text:SetJustifyH("CENTER")
  row[column.key] = text
end
CREATE.rest, CREATE.missing = CREATE.bags, CREATE.bags

function CREATE.cost(row, column)
  CREATE.bags(row, column)
  row.cost:SetJustifyH("RIGHT")
end

local function createTick(row, column, field, note)
  local box = Style.Check(row, function(on)
    if not row.itemID then return end
    Page.Commit()
    ns.App.SetReagent(row.itemID, field, on)
    ns.Tab.Refresh()
    if field == "buy" and on then
      for _, c in ipairs(ns.App.BuyClashes()) do if c.itemID == row.itemID then return ns.Clash.Open() end end
    end
  end)
  box:SetPoint("RIGHT", -(column.right + (column.width - 16) / 2), 0)
  tooltip(box, column.label, note)
  row[field] = box
  return box
end

function CREATE.buy(row, column)
  createTick(row, column, "buy", "When you open a vendor who sells it, your bags are filled up to its Want, with your money. What is in the"
    .. " bank does not count. The chat says what was bought.").buySwitch = true
end

function CREATE.showAt(row, column)
  tooltip(createBox(row, column, "showAt"), "Low at", function()
    return "It counts as low once your bags hold this many or fewer, whatever is in the bank. 0: only once you have none. Every Setup that has it on its Reagents shows it then."
      .. (row.shipped and (" Empty: back to " .. row.shipped .. ".") or "")
  end)
end

function CREATE.want(row, column)
  tooltip(createBox(row, column, "want"), "Want", function()
    if row.unsold then return "How many you like to carry. Empty: none set. "
      .. (ns.Reagents.BOUND_AMMO[row.itemID] and "Neither vendors nor the auction house sell it."
        or "Vendors don't sell it. What your bags and bank lack is among the Snacks on this page, for the Auctionator list.") end
    return "How many you like to carry. Empty: none set."
      .. " With Auto-buy ticked a vendor who sells it fills your bags up to this."
  end)
  row.noWant = Style.Text(row, "GameFontDisableSmall", C.faint)
  row.noWant:SetPoint("RIGHT", -column.right, 0)
  row.noWant:SetWidth(column.width)
  row.noWant:SetJustifyH("CENTER")
end

-- The i-th row of page p on screen (created on first use: a bigger page has more).
local function rowAt(p, i)
  local row = p.rows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, p.body)
  row.boxes = {}
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  row:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
  row:SetHeight(ROW_H)
  Style.Fill(row, { 1, 1, 1, 0.025 }):SetShown(i % 2 == 1)
  row.icon = Style.Icon(row, 24)
  row.icon:SetPoint("LEFT", 4, 0)
  row.name = Style.Text(row, "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", 36, 7)
  row.name:SetPoint("RIGHT", -NAME_RIGHT, 7)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.spells = Style.Text(row, "GameFontDisableSmall", C.faint)
  row.spells:SetPoint("LEFT", 36, -7)
  row.spells:SetPoint("RIGHT", -NAME_RIGHT, -7)
  row.spells:SetJustifyH("LEFT")
  row.spells:SetWordWrap(false)
  for _, column in ipairs(COLUMNS) do CREATE[column.key](row, column) end
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not (GameTooltip.SetItemByID and self.tipID and pcall(GameTooltip.SetItemByID, GameTooltip, self.tipID)) then
      GameTooltip:AddLine(self.name:GetText(), 1, 1, 1)
    end
    if self.priceNote then GameTooltip:AddLine(self.priceNote, 0.7, 0.7, 0.7, true) end
    if self.places then ns.Shop.AddPlaces(unpack(self.places)) end
    if self.ammo then
      GameTooltip:AddLine(self.slotted and "Right-click: swap to other ammunition you carry." or "Right-click: put it in your ammo slot.", 0.7, 0.7, 0.7, true)
    end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and self.ammo then ns.App.SwapAmmo(self.itemID) end
  end)
  p.rows[i] = row
  return row
end

local function fill(row, r, clash)
  row.itemID, row.tipID, row.shipped, row.ammo, row.slotted, row.unsold = r.id, r.itemID, r.shipped, r.ammo, r.slotted, r.unsold
  local used = r.on and not r.unlearned or r.buy or r.unsold and r.want ~= nil
  row.icon.icon:SetTexture(r.icon or QUESTION_MARK)
  row.icon:SetAlpha(used and 1 or 0.45)
  row.name:SetText(r.name or ("item " .. r.itemID))
  setColor(row.name, used and (Style.QUALITY[r.quality or 1] or C.text) or C.dim)
  row.spells:SetText(ns.Reagents.UseText(r))
  setColor(row.spells, r.unlearned and C.dim or r.loose and C.warn or r.slotted and C.accent or C.faint)
  if clash then
    row.spells:SetText("EllesmereUI buys this too: waits for your choice")
    setColor(row.spells, C.warn)
  end
  local alts, altList = ns.App.OnAlts({ r.itemID })
  row.places = { r.count, r.bank, altList }
  row.bags:SetText(tostring(r.count))
  setColor(row.bags, r.count > 0 and C.text or C.dim)
  row.rest:SetText(tostring(r.bank + alts))
  setColor(row.rest, r.bank + alts > 0 and C.text or C.dim)
  if not row.showAt.editing then row.showAt:SetText(tostring(r.showAt)) end
  setColor(row.showAt, r.on and not r.unlearned and (r.low and C.warn or C.text) or C.dim)
  local full = r.fill and r.buy
  local missing = ns.Reagents.ToBuy(r)
  row.missing:SetText(not missing and "-" or missing > 0 and ns.Reagents.BOUND_AMMO[r.itemID] and "not sold" or tostring(missing))
  setColor(row.missing, (missing or 0) > 0 and not ns.Reagents.BOUND_AMMO[r.itemID] and C.warn or C.dim)
  local price, seen = ns.App.ReagentPrice(r)
  local cost, due = ns.Reagents.CostText(r, price, function(copper) return Style.Coins(ns.Shopping.Money(copper)) end)
  row.cost:SetText(cost)
  setColor(row.cost, due and C.text or C.dim)
  local source = ns.Reagents.Source(r)
  row.priceNote = source == "auction" and (price and "The price is from Auctionator's last scan."
      or "No price yet: scan the auction house with Auctionator.")
    or source == "vendor" and (seen and "The price is what a vendor last asked." or price and "The usual price at a vendor, without a discount."
      or "No price yet: open a vendor who sells it.") or nil
  row.buy:SetShown(r.canBuy)
  row.buy:SetTicked(r.buy)
  local typed = r.canWant and not full
  row.want:SetShown(typed)
  row.noWant:SetShown(not typed)
  row.noWant:SetText(full and "full bag" or "-")
  if not row.want.editing then row.want:SetText(r.want and tostring(r.want) or "") end
  setColor(row.want, (r.buy or r.unsold) and C.text or C.dim)
end

local function refresh(p)
  local list = ns.App.ReagentRows()
  local visible = p.visible
  p.offset = math.max(0, math.min(p.offset, #list - visible))
  -- A number being typed for a Reagent that leaves its row is kept first.
  for i, row in ipairs(p.rows) do
    local r = i <= visible and list[p.offset + i]
    for _, box in ipairs(row.boxes) do
      if box.editing and box.editing ~= (r and r.id) then
        Page.Commit()
        return refresh(p)
      end
    end
  end
  local clashes, clash = ns.App.BuyClashes(list), {}
  for _, c in ipairs(clashes) do clash[c.itemID] = true end
  for i = 1, math.max(#p.rows, math.min(visible, #list)) do
    local row, r = rowAt(p, i), i <= visible and list[p.offset + i] or nil
    row:SetShown(r ~= nil)
    if r then fill(row, r, clash[r.itemID]) else row.itemID = nil end
  end
  p.bar:SetView(p.offset, visible, #list, visible * ROW_H)
  local below = #list - p.offset - visible
  p.more:SetText(below > 0 and (below .. " more: scroll with the mouse wheel") or "")
  p.head:SetShown(#list > 0)
  p.empty:SetShown(#list == 0)
  local ammo = list[1] and list[1].ammo ~= nil
  p.upgrade:SetShown(ammo or false)
  p.upgrade:SetOn(ns.App.Settings().ammoUpgrade)
  p.fillBag:SetShown(ammo and list[1].canFill and true or false)
  p.fillBag:SetOn(list[1] ~= nil and list[1].fill or false)
  p.choose:SetShown(#clashes > 0)
  p.intro:SetText(#clashes > 0 and "EllesmereUI's restock buys some of these too." or BUY_INTRO)
  setColor(p.intro, #clashes > 0 and C.warn or C.dim)
end

function Page.Refresh()
  if page and page.view:IsVisible() then refresh(page) end
end

-- Lays the page out for a table w wide in a view h high, its first line at introX. Whether another number of rows fits now.
function Page.Layout(w, h, introX)
  local p, width, before = page, math.min(MAX_W, w), page.visible
  p.visible = math.max(1, math.floor((h - ROWS_Y - FOOT_H) / ROW_H))
  p.body:SetSize(width, p.visible * ROW_H)
  p.head:SetWidth(width)
  p.intro:SetPoint("TOPLEFT", introX, -14) -- beside the two buttons, or its title
  return p.visible ~= before
end

-- A switch under the rows for what Auto-buy does about ammunition, with one line beside it.
local function ammoSwitch(p, label, y, note, tip, set)
  local s = Style.Switch(p.view, label, function(on)
    Page.Commit()
    set(on)
    ns.Tab.Refresh()
  end)
  s:SetPoint("TOPLEFT", p.body, "BOTTOMLEFT", 4, -y)
  s:SetHitRectInsets(0, -96, -3, -3)
  local text = Style.Text(s, "GameFontDisableSmall", C.dim)
  text:SetPoint("LEFT", s, "RIGHT", 118, 0)
  text:SetText(note)
  tooltip(s, label, tip)
  return s
end

-- Builds the page into `frame` (once).
function Page.Build(frame)
  local p = { view = frame, rows = {}, offset = 0, visible = 1 }
  page = p
  p.intro = Style.Text(frame, "GameFontHighlightSmall", C.dim)
  p.intro:SetText(BUY_INTRO)
  p.choose = Style.Button(frame, "Choose who buys", 112, 20, function()
    Page.Commit()
    ns.Clash.Open()
  end)
  p.choose:SetPoint("LEFT", p.intro, "RIGHT", 10, 0)
  p.choose:Hide()
  p.head = CreateFrame("Frame", nil, frame)
  p.head:SetPoint("TOPLEFT", PAD, 0)
  p.head:SetHeight(ROWS_Y)
  local name = Style.Text(p.head, "GameFontDisableSmall", C.faint)
  name:SetPoint("TOPLEFT", 36, -HEAD_Y)
  name:SetText("Reagent")
  for _, column in ipairs(COLUMNS) do
    local label = Style.Text(p.head, "GameFontDisableSmall", C.faint)
    label:SetPoint("TOPRIGHT", -column.right, -HEAD_Y)
    label:SetWidth(column.width)
    label:SetJustifyH(column.key == "cost" and "RIGHT" or "CENTER")
    label:SetText(column.label)
    ns.Shop.HeadTip(p.head, label, column.label, column.note)
  end

  p.body = CreateFrame("Frame", nil, frame)
  p.body:SetPoint("TOPLEFT", PAD, -ROWS_Y)
  p.body:EnableMouseWheel(true)
  p.body:SetScript("OnMouseWheel", function(_, delta)
    Page.Commit()
    p.offset = p.offset - delta * 2
    refresh(p)
  end)
  p.bar = Style.ScrollBar(frame, 3, 100, function(n)
    p.offset = n
    refresh(p)
  end)
  p.bar:SetPoint("TOPLEFT", p.body, "TOPRIGHT", 3, 0)
  p.more = Style.Text(frame, "GameFontDisableSmall", C.faint)
  p.more:SetPoint("TOPLEFT", p.body, "BOTTOMLEFT", 0, -3)
  p.upgrade = ammoSwitch(p, "Always upgrade", 24, "Buys stronger ammunition you can use when the vendor sells it.",
    "When a vendor sells stronger ammunition that you can use, Auto-buy buys that in place of the strongest one ticked, with the"
      .. " same numbers. You still put it in your ammo slot yourself.",
    function(on) ns.App.SetSetting("ammoUpgrade", on) end)
  p.fillBag = ammoSwitch(p, "Fill ammo bag", 48, "Buys until your quiver or ammo pouch is full, in place of the Want.",
    "Auto-buy buys as much of the strongest ammunition ticked under Auto-buy as your quiver or ammo pouch still takes, in place of"
      .. " a number under Want.",
    function(on) ns.App.SetReagent(ns.Reagents.AMMO, "fill", on) end)
  p.empty = Style.Text(frame, "GameFontHighlightSmall", C.dim)
  p.empty:SetPoint("TOPLEFT", PAD + 4, -(ROWS_Y + 8))
  p.empty:SetText("The spells of your class use up no items, and you wear no weapon that shoots.")
end
