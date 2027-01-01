-- SnackBar: the Shopping sub-tab (UI/Tab.lua shows it). Two sides, next to each other
-- on a wide page, else a button each at the top picks one: Reagents, for vendors (UI/Reagents.lua), and Snacks, for
-- the auction house: a table of the Snacks of every Setup, or of the one picked,
-- yours, another character's or everyone's, each once: how many there are in the bags,
-- and in the bank and on the other characters, the Want (typed here), what is to buy and about what it costs
-- (Auctionator's last scan), closed by a Total row. What there is enough of is
-- folded away. Below, the button that writes the Shopping List.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Shopping = ns.Shopping

local Shop = {}
ns.Shop = Shop
Shop.REST_NOTE = "In the bank and on your other characters. Point at a row to see how many are where. The bank counts for Buy, your"
  .. " other characters don't. One shows up after you played it once with this version, or at once if the addon Syndicator knows it."

local PAD = 16
local HEAD_Y, ROWS_Y, FOOT_H, ROW_H = 40, 58, 46, 30
local MAX_W = 760 -- on a wide page the numbers stay near the names
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"
-- The columns: how far their right edge is from the row's, for your own
-- Snacks (own), another character's (other) and every character's (all); none:
-- not shown. For others there is Send, what to mail from here. For all, Want
-- is a sum and not typed (sumWant).
local COLUMNS = {
  { key = "bags", label = "Bags", own = 352, other = 420, width = 44, note = "In the bags." },
  { key = "rest", label = "Bank & alts", own = 260, other = 328, width = 76, note = Shop.REST_NOTE },
  { key = "want", label = "Want", own = 204, other = 272, width = 40, note = "How many to carry." },
  { key = "sumWant", label = "Want", all = 348, width = 48 },
  { key = "missing", label = "Missing", all = 272, width = 60 },
  { key = "send", label = "Send", other = 204, all = 204, width = 48 },
  { key = "buy", label = "Buy", own = 128, other = 128, all = 128, width = 60, note = "What bags and bank lack to the Want. For another character without what you can send." },
  { key = "cost", label = "About", own = 8, other = 8, all = 8, width = 104,
    note = "About what Buy costs at the auction house, by Auctionator's last scan. With nothing to buy, the price of one." },
}

-- How a column stands, heading and numbers alike, as on the Reagents side; only money at the right.
local function justify(column) return column.key == "cost" and "RIGHT" or "CENTER" end

local PARTS_X = { snacks = 0, reagents = 74 }
Shop.PARTS_W = 158 -- what the two buttons at the top take
-- Side by side: the least width of each table, the room between them, and what the
-- title of each takes, in place of the buttons.
local SNACKS_MIN, REAGENTS_MIN, GAP, TITLE_W = 640, 660, 48, 66
local beside, width, height = false, 0, 0 -- whether they are, and the view as last laid out
local titles, divider = {}, nil
local view, body, bar, totalRow, sum, empty, more, fold, send, fillMail, picker, intro
local parts, partButtons = {}, {} -- "snacks" and "reagents"
local part = "snacks"
local rows = {}
local offset, visible = 0, 1
local folded -- whether what there is enough of is folded away; nil: decided when the page shows next
local target = {} -- whose Snacks are shown (App.ShoppingRows); back to your own, all Setups, at every login
local headings = {}

local function mode() return target.all and "all" or target.who and "other" or "own" end

-- Puts the columns of a row (or of the headings) where they belong for the target.
local function place(holder, y)
  local now, first = mode(), nil
  for _, column in ipairs(COLUMNS) do
    local w, right = holder[column.key], column[now]
    local width = column.width
    if right and not first then first = right + width end
    if w then
      w:SetShown(right ~= nil)
      if w.tip then w.tip:SetShown(right ~= nil) end
      if right then
        w:ClearAllPoints()
        w:SetPoint(y and "TOPRIGHT" or "RIGHT", -right, y or 0)
        w:SetWidth(width)
      end
    end
  end
  holder.nameRight = first + 8
  if holder.name then holder.name:SetPoint("RIGHT", -holder.nameRight, holder.nameY or 0) end
end

-- Keeps what was typed into a Want box, for the Snack it was typed for (the
-- row may show another by now). False when nothing was being typed.
local function keep(box)
  local id = box.editing
  if not id then return false end
  box.editing = nil
  -- Only looked at: what it shows may come from the Want for all Setups, or be the highest of several.
  if not box.typed and box:GetText() == box.before then return true end
  local amount = tonumber(box:GetText())
  if not box.setup then amount = amount or 0 end -- empty in a Setup: none of its own
  ns.App.SetWant(id, amount, box.who, box.setup, box.reagent)
  return true
end

-- Keeps every number still being typed (before the page goes or is used).
function Shop.Commit()
  for _, row in ipairs(rows) do
    if keep(row.want) then row.want:ClearFocus() end
  end
end

local function setColor(text, color) text:SetTextColor(color[1], color[2], color[3]) end

-- One line for each character of an "All characters" row in its tooltip.
local function addParts(parts)
  GameTooltip:AddLine(" ")
  for _, part in ipairs(parts) do
    local spare = part.me and part.spare > 0
    if part.want > 0 or spare then
      local text = part.name .. ": want " .. part.want .. ", has " .. part.owned
      if part.missing > 0 then text = text .. ", missing " .. part.missing end
      if part.send > 0 then text = text .. " (" .. part.send .. " by mail)" end
      if part.far then text = text .. " (your mail does not reach it)" end
      if spare then text = text .. ", " .. part.spare .. " to spare" end
      local color = part.missing > part.send and C.warn or C.text
      GameTooltip:AddLine(text, color[1], color[2], color[3])
    end
  end
end

-- Where a row's items are, in its tooltip: the bags, the bank, each other character.
function Shop.AddPlaces(bags, bank, alts, bankName)
  local function line(name, n, color) GameTooltip:AddDoubleLine(name, tostring(n), color[1], color[2], color[3], color[1], color[2], color[3]) end
  if bank == 0 and #alts == 0 then return end
  GameTooltip:AddLine(" ")
  line("Bags", bags, C.text)
  line(bankName or "Bank", bank, C.text)
  for _, alt in ipairs(alts) do
    line(alt.name .. (alt.far and " (your mail does not reach it)" or ""), alt.n, alt.far and C.dim or C.accent)
  end
end

local function tooltip(owner, line, note)
  owner:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine(line, 1, 1, 1)
    GameTooltip:AddLine(note, 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- What a number typed here is for, and the numbers of the Setups when they differ.
local function wantTooltip(box, itemID, reagent, reagentWant)
  GameTooltip:SetOwner(box, "ANCHOR_BOTTOMRIGHT")
  GameTooltip:AddLine("How many you want to carry" .. (target.setup and (" with " .. target.setup) or ""), 1, 1, 1)
  if reagent then
    GameTooltip:AddLine("The number under Want on the Reagents side. Empty: off the shopping list.", 0.7, 0.7, 0.7, true)
    return GameTooltip:Show()
  end
  local wants, differ = ns.App.SetupWants(itemID, target.who), false
  for _, w in ipairs(wants) do differ = differ or w.own end
  if differ then
    for _, w in ipairs(wants) do
      local color = w.own and C.accent or C.text
      GameTooltip:AddLine(w.setup .. ": " .. w.want, color[1], color[2], color[3])
    end
  end
  if reagentWant then GameTooltip:AddLine("The Reagents side wants " .. reagentWant .. ". The higher number counts.", C.accent[1], C.accent[2], C.accent[3], true) end
  GameTooltip:AddLine(target.setup and "Only for this Setup. Empty: the number typed under All Setups."
    or differ and "The highest of them counts. A number typed here replaces them all."
    or "For every Setup. Pick one in the menu above to type another number for it. Empty: never on the shopping list.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end

local function createWant(row, column)
  local box = CreateFrame("EditBox", nil, row)
  box.wantBox = true
  box:SetSize(column.width, 19)
  Style.Fill(box, C.bg)
  Style.Border(box, C.line)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetJustifyH("CENTER")
  box:SetAutoFocus(false)
  box:SetNumeric(true)
  box:SetMaxLetters(3)
  box:SetScript("OnEditFocusGained", function(self)
    self.editing, self.who, self.setup, self.before = row.itemID, target.who, target.setup, self:GetText()
    self.reagent, self.typed = row.reagent, false
    self:HighlightText()
  end)
  box:SetScript("OnTextChanged", function(self, userInput)
    if userInput then self.typed = true end -- the same number typed again counts as well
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
  box:SetScript("OnEnter", function(self)
    if row.itemID then wantTooltip(self, row.itemID, row.reagent, row.reagentWant) end
  end)
  box:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row.want = box
end

local function money(copper) return Style.Coins(Shopping.Money(copper)) end

-- Where a click on the hint swaps: "in every Setup", "in <Setup>", with the character when it is another's.
local function swapWhere()
  return (target.setup and ("in " .. target.setup) or "in every Setup") .. (target.who and (" of " .. target.who) or "")
end

-- The hint under a Snack's name that a Twin is cheaper: its tooltip lists the
-- Twins, a click swaps the cheaper one in (not for all characters at once).
-- While Twins count as one it says instead which Twin is bought or counted,
-- and a click does nothing.
local function createHint(row)
  local hint = CreateFrame("Button", nil, row)
  hint:SetHeight(12)
  hint:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
  hint:SetPoint("TOPRIGHT", row.name, "BOTTOMRIGHT", 0, -1)
  hint.label = Style.Text(hint, "GameFontDisableSmall", C.accent)
  hint.label:SetAllPoints(hint)
  hint.label:SetJustifyH("LEFT")
  hint.label:SetWordWrap(false)
  hint:SetScript("OnClick", function()
    local cheaper = row.cheaper
    if not cheaper or target.all then return end -- (a Snack counted with its Twins has none: nothing to swap)
    Shop.Commit()
    local was = row.name:GetText() -- the swap shows the page anew
    if ns.App.SwapSnack(row.itemID, cheaper.itemID, target.who, target.setup) then
      ns.App.Print(cheaper.name .. " takes the place of " .. was .. " " .. swapWhere() .. ".")
    end
    GameTooltip:Hide()
    ns.Tab.Refresh()
  end)
  hint:SetScript("OnEnter", function(self)
    if not row.cheaper and not row.counted then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine("The same Buff" .. (row.gain ~= "" and (": " .. row.gain) or ""), 1, 1, 1)
    local function line(name, price, owned, color)
      GameTooltip:AddDoubleLine(name .. (owned > 0 and ("  (you have " .. owned .. ")") or ""),
        price and (money(price) .. " each") or "no price", color[1], color[2], color[3], color[1], color[2], color[3])
    end
    local named = row.cheaper and row.cheaper.itemID or row.buys and row.buys.itemID
    line(row.name:GetText(), row.counted and row.ownPrice or row.price, 0, C.dim)
    for _, twin in ipairs(row.twins) do line(twin.name, twin.price, target.all and 0 or twin.owned, twin.itemID == named and C.accent or C.text) end
    GameTooltip:AddLine(row.counted and "Twins count as one: they are counted together, and the cheapest is bought. The switch is under Settings, Using Snacks."
      or target.all and "Pick a character in the menu above to swap it."
      or ("Click: " .. row.cheaper.name .. " takes its place " .. swapWhere() .. ", with its Want."), 0.7, 0.7, 0.7, true)
    GameTooltip:AddLine("Prices are from Auctionator's last scan: see at the auction house how many are on sale.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  hint:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row.hint = hint
end

-- The i-th row on screen (created on first use: a bigger page has more).
local function rowAt(i)
  local row = rows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, body)
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  row:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
  row:SetHeight(ROW_H)
  Style.Fill(row, { 1, 1, 1, 0.025 }):SetShown(i % 2 == 1)
  row.icon = Style.Icon(row, 22)
  row.icon:SetPoint("LEFT", 4, 0)
  row.name = Style.Text(row, "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", 34, 0)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  for _, column in ipairs(COLUMNS) do
    if column.key == "want" then createWant(row, column)
    else
      local text = Style.Text(row, "GameFontHighlightSmall", C.dim)
      text:SetJustifyH(justify(column))
      text:SetWordWrap(false)
      row[column.key] = text
    end
  end
  place(row)
  createHint(row)
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID)) then
      GameTooltip:AddLine(self.name:GetText(), 1, 1, 1)
    end
    if self.parts then addParts(self.parts) end
    if self.places then Shop.AddPlaces(unpack(self.places)) end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = row
  return row
end

local function fill(row, r)
  row.itemID, row.parts, row.reagent, row.reagentWant = r.itemID, r.parts, r.ammo == true, r.reagentWant
  row.places = not r.parts and { r.bags, r.bank, r.altList, target.who and "Bank and mail" } or nil
  -- A cheaper Twin: the name moves up, the hint stands below it.
  local cheaper = r.cheaper
  row.cheaper, row.twins, row.price = cheaper, r.twins, r.price
  row.counted, row.buys, row.ownPrice = r.counted, r.buys, r.ownPrice
  -- Counted with its Twins (Twins count as one): which one is bought when it
  -- is not the Snack itself, else which of them the one shopped for has.
  local note = r.ammo and r.note or nil
  if cheaper then
    note = cheaper.percent and ("Cheaper: " .. cheaper.name .. ", " .. cheaper.percent .. "% less") or ("On sale: " .. cheaper.name)
  elseif r.counted and r.buy > 0 and r.buys then
    note = "Buys the cheapest: " .. (r.buys.name or ("item " .. r.buys.itemID))
  elseif r.counted then
    local names = {}
    for _, twin in ipairs(r.twins) do
      if twin.owned > 0 then names[#names + 1] = twin.owned .. " " .. twin.name end
    end
    if #names > 0 then note = "Counts " .. table.concat(names, ", ") end
  end
  row.gain = note and not r.ammo and ns.Gains.Text(ns.Gains.Of(r.itemID)) or ""
  row.nameY = note and 6 or 0
  row.name:SetPoint("LEFT", 34, row.nameY)
  row.name:SetPoint("RIGHT", -row.nameRight, row.nameY)
  row.hint:SetShown(note ~= nil)
  if note then row.hint.label:SetText(note) end
  row.icon.icon:SetTexture(r.icon or QUESTION_MARK)
  row.name:SetText(r.name or ("item " .. r.itemID))
  setColor(row.name, Style.QUALITY[r.quality or 1] or C.text)
  if r.parts then
    row.sumWant:SetText(tostring(r.want))
    setColor(row.sumWant, r.want > 0 and C.text or C.dim)
    row.missing:SetText(tostring(r.missing))
  else
    row.bags:SetText(tostring(r.bags))
    setColor(row.bags, r.bags > 0 and C.text or C.dim)
    row.rest:SetText(tostring(r.bank + r.alts))
    setColor(row.rest, r.bank + r.alts > 0 and C.text or C.dim)
    -- In one Setup: its own number coloured, that of all Setups grey.
    local own = false
    if target.setup then
      for _, w in ipairs(ns.App.SetupWants(r.itemID, target.who)) do own = own or w.setup == target.setup and w.own end
    end
    row.want:SetMaxLetters(r.ammo and 4 or 3)
    if not row.want.editing then row.want:SetText((r.want > 0 or own) and tostring(r.want) or "") end
    setColor(row.want, own and C.accent or target.setup and C.dim or C.text)
  end
  row.buy:SetText(r.missing > 0 and r.notSold and "not sold" or tostring(r.buy))
  setColor(row.buy, r.buy > 0 and C.warn or C.dim)
  row.send:SetText(tostring(r.send))
  setColor(row.send, r.send > 0 and C.accent or C.dim)
  local each = r.buy == 0 and not r.notSold and r.price and money(r.price) .. " each"
  row.cost:SetText(r.cost and money(r.cost) or (r.buy > 0 and "no price") or each or "-")
  setColor(row.cost, r.cost and C.text or C.dim)
end

-- Shows the Snacks of another target ({ who, setup } or { all }).
local function choose(who, setup, all)
  Shop.Commit()
  target, offset, folded = { who = who, setup = setup, all = all }, 0, nil
  for _, row in ipairs(rows) do place(row) end
  place(totalRow)
  place(headings, -HEAD_Y)
  ns.Tab.Refresh()
end
Shop.Choose = choose

-- The menu of whom to shop for: your Setups, then each other character with
-- its own, then all characters. Calls pick(who, setup, all); suffix (optional)
-- gives the text behind an entry from its target.
function Shop.OpenMenu(owner, pick, suffix)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local targets = ns.App.ShopTargets()
  MenuUtil.CreateContextMenu(owner, function(_, root)
    local function entry(menu, text, who, setup, all)
      menu:CreateButton(text .. (suffix and suffix({ who = who, setup = setup, all = all }) or ""), function() pick(who, setup, all) end)
    end
    root:CreateTitle("This character")
    entry(root, "All Setups")
    if #targets.setups > 1 then
      for _, name in ipairs(targets.setups) do entry(root, name, nil, name) end
    end
    if #targets.others == 0 then return end
    root:CreateTitle("Other characters")
    for _, other in ipairs(targets.others) do
      if not other.known then
        root:CreateButton(other.name .. " (no data)", function() ns.App.Print(ns.App.StockMissing(other.name)) end)
      else
        local menu = root:CreateButton(other.name)
        entry(menu, "All Setups", other.name)
        if #other.setups > 1 then
          for _, name in ipairs(other.setups) do entry(menu, name, other.name, name) end
        end
      end
    end
    root:CreateTitle("The whole account")
    if targets.all then entry(root, "All characters", nil, nil, true)
    else
      root:CreateButton("All characters (no data)", function() ns.App.Print(ns.App.StockMissing(targets.others[1].name)) end)
    end
  end)
end

-- Falls back to all Setups, or to your own, when the target is gone (a Setup
-- deleted or renamed, Syndicator's data dropped). Shows the picker while
-- there is something to pick.
local function checkTarget()
  local targets = ns.App.ShopTargets()
  local setups = targets.setups
  if target.all and not targets.all then return choose() end
  if target.who then
    setups = nil
    for _, other in ipairs(targets.others) do
      if other.name == target.who and other.known then setups = other.setups end
    end
    if not setups then return choose() end
  end
  if target.setup then
    local found = false
    for _, name in ipairs(setups) do if name == target.setup then found = true end end
    if not found then return choose(target.who) end
  end
  picker:SetShown(#targets.setups > 1 or #targets.others > 0)
  picker.label:SetText(target.all and "All characters" or (target.who and (target.who .. ": ") or "") .. (target.setup or "All Setups"))
  setColor(picker.label, (target.all or target.who or target.setup) and C.accent or C.text)
  intro:SetText(target.setup and not target.who and "Want: only for this Setup. Grey: as in all Setups."
    or target.all and "Hover a row to see who needs what." or target.who and "Send: mail it from here. Buy: the rest."
    or ns.App.BagMode() and "Goes by your Setups, also while they rest." or "What you want to carry.")
  return true
end

local function refresh()
  if not checkTarget() then return end -- shown anew for the target it fell back to
  local all, stock = ns.App.ShoppingRows(target)
  -- What is missing first; the rest is folded away as long as something is missing.
  local list, enough = {}, {}
  for _, r in ipairs(all) do
    local to = r.missing > 0 and list or enough
    to[#to + 1] = r
  end
  if folded == nil then folded = #list > 0 end
  fold:SetShown(#enough > 0 and (folded or #list > 0))
  fold.label:SetText(folded and ("+ " .. #enough .. " you have enough of") or "- Only what is missing")
  if not folded then list = all end
  offset = math.max(0, math.min(offset, #list - visible))
  -- A number being typed for a Snack that leaves its row is kept first; the
  -- rows are then read anew with it.
  for i, row in ipairs(rows) do
    local r = i <= visible and list[offset + i]
    if row.want.editing and row.want.editing ~= (r and r.itemID) then
      Shop.Commit()
      return refresh()
    end
  end
  for i = 1, math.max(#rows, math.min(visible, #list)) do
    local row, r = rowAt(i), i <= visible and list[offset + i] or nil
    row:SetShown(r ~= nil)
    if r then fill(row, r) else row.itemID = nil end
  end
  bar:SetView(offset, visible, #list, visible * ROW_H)
  local below = #list - offset - visible
  more:ClearAllPoints()
  more:SetPoint("TOPLEFT", body, "BOTTOMLEFT", fold:IsShown() and 190 or 0, -ROW_H - 6) -- below the Total row
  more:SetText(below > 0 and (below .. " more: scroll with the mouse wheel") or "")
  empty:SetText(#all == 0 and "No Snacks yet. Add them to a Setup first." or "Nothing is missing.")
  empty:SetShown(#list == 0)

  -- The Total row closes the table: right below its last row.
  local total = Shopping.Total(all)
  totalRow:SetShown(#list > 0 and total.wanted > 0)
  totalRow:ClearAllPoints()
  totalRow:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -math.min(visible, #list) * ROW_H)
  fold:ClearAllPoints()
  fold:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(math.min(visible, #list) + (totalRow:IsShown() and 1 or 0)) * ROW_H - (#list == 0 and 28 or 4))
  totalRow.buy:SetText(tostring(total.items))
  setColor(totalRow.buy, total.items > 0 and C.warn or C.text)
  totalRow.send:SetText(tostring(total.send))
  setColor(totalRow.send, total.send > 0 and C.accent or C.text)
  totalRow.cost:SetText(total.cost > 0 and money(total.cost) or (total.buy > 0 and "no price") or "-")
  local text = ""
  if total.wanted == 0 then text = target.all and "Pick a character to type how many to carry." or "Type how many you want to carry."
  elseif target.all and #stock.unseen > 0 then
    text = "Left out, not seen by Syndicator yet: " .. table.concat(stock.unseen, ", ")
  elseif target.all and #stock.noBank > 0 then
    text = "Bank not seen by Syndicator, not counted: " .. table.concat(stock.noBank, ", ")
  elseif target.who and not stock.reached then text = "Your mail does not reach this character: another faction or ruleset."
  elseif target.who and not stock.bankSeen then text = "Syndicator has not seen this character's bank yet: it is not counted."
  elseif total.buy == 0 and total.send == 0 then text = (target.who or target.all) and "Nothing is missing." or "You have everything you want."
  elseif total.cost > 0 and total.unpriced > 0 then
    text = "The total leaves out " .. total.unpriced .. " " .. Shopping.Noun(all, total.unpriced) .. " without a price."
  end
  sum:SetText(text)
  fillMail:SetShown(mode() ~= "own")
  sum:SetPoint("RIGHT", mode() ~= "own" and fillMail or send, "LEFT", -10, 0) -- a list of names ends before the buttons
  setColor(fillMail.label, total.send > 0 and C.accent or C.dim)
  setColor(send.label, total.buy > 0 and ns.Auction.Available() and C.accent or C.dim)
end

-- Shows the page: what there is enough of is folded away anew when it is opened.
function Shop.Open() folded = nil end

-- Shows one side: "snacks" or "reagents".
function Shop.Part(key)
  Shop.Commit()
  ns.ReagentTab.Commit()
  part = key
  ns.Tab.Refresh()
end

function Shop.Refresh()
  if Shop.Fits() ~= beside then Shop.Layout(width, height) end -- a weapon that shoots was put on or off
  for key, frame in pairs(parts) do
    frame:SetShown(beside or key == part)
    partButtons[key]:SetActive(key == part)
    partButtons[key]:SetShown(not beside)
    titles[key]:SetShown(beside)
  end
  divider:SetShown(beside)
  if parts.snacks:IsShown() then refresh() end
  if parts.reagents:IsShown() then ns.ReagentTab.Refresh() end
end

-- Whether both sides have room next to each other (and there are Reagents).
function Shop.Fits()
  return width - 2 * PAD - 8 >= SNACKS_MIN + GAP + REAGENTS_MIN and #ns.App.ReagentRows() > 0
end

-- Lays the page out for a view of w x h. Whether another number of rows fits now.
function Shop.Layout(w, h)
  width, height = w, h
  local before, was = visible, beside
  beside = Shop.Fits()
  local room = w - 2 * PAD - 8
  local right = beside and math.min(MAX_W, math.max(REAGENTS_MIN, math.floor((room - GAP) * 0.45))) or room
  local width = math.min(MAX_W, beside and room - GAP - right or room)
  visible = math.max(1, math.floor((h - ROWS_Y - FOOT_H - 24) / ROW_H) - 1) -- one is the Total row
  body:SetSize(width, visible * ROW_H)
  totalRow:SetWidth(width)
  view.head:SetWidth(width)
  view.foot:SetWidth(width)
  intro:SetPoint("TOPLEFT", beside and TITLE_W or Shop.PARTS_W + 14, -14)
  parts.reagents:SetPoint("TOPLEFT", beside and width + GAP or 0, 0)
  divider:SetPoint("TOPLEFT", PAD + width + GAP / 2 + 4, -12)
  divider:SetPoint("BOTTOMLEFT", PAD + width + GAP / 2 + 4, 12)
  local rows = ns.ReagentTab.Layout(right, h, PAD + (beside and TITLE_W or Shop.PARTS_W + 14))
  return rows or visible ~= before or beside ~= was
end

-- The menu that picks whose Snacks to show (What's New links to it).
function Shop.Picker()
  if part ~= "snacks" then Shop.Part("snacks") end
  return picker
end

-- A tooltip on the heading of a column (on `parent`): what it counts.
function Shop.HeadTip(parent, label, title, note)
  label.tip = CreateFrame("Frame", nil, parent)
  label.tip:SetPoint("TOPLEFT", label, "TOPLEFT", 0, 4)
  label.tip:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 0, -4)
  label.tip:EnableMouse(true)
  label.tip.headTip = title -- for tests/smoke.lua
  tooltip(label.tip, title, note)
end

-- Builds the page into `frame` (once).
function Shop.Build(frame)
  for _, p in ipairs({ { "snacks", "Snacks", 70 }, { "reagents", "Reagents", 84 } }) do
    parts[p[1]] = CreateFrame("Frame", nil, frame)
    parts[p[1]]:SetPoint("TOPLEFT")
    parts[p[1]]:SetPoint("BOTTOMRIGHT")
    titles[p[1]] = Style.Text(parts[p[1]], "GameFontHighlight", C.accent)
    titles[p[1]]:SetPoint("TOPLEFT", PAD + 4, -13)
    titles[p[1]]:SetText(p[2])
    local b = Style.ViewButton(frame, p[2], p[3], 22)
    b:SetPoint("TOPLEFT", PAD + PARTS_X[p[1]], -9)
    b:SetFrameLevel((frame:GetFrameLevel() or 0) + 6) -- above both sides
    b:SetScript("OnClick", function() Shop.Part(p[1]) end)
    partButtons[p[1]] = b
  end
  divider = Style.Rect(frame, C.line, "BORDER")
  divider:SetWidth(1)
  tooltip(partButtons.snacks, "Snacks", "What your Setups lack, for the auction house.")
  tooltip(partButtons.reagents, "Reagents", "What your spells and shots use up: when it is low, and what vendors fill up.")
  ns.ReagentTab.Build(parts.reagents)
  view = parts.snacks
  local head = CreateFrame("Frame", nil, view)
  view.head = head
  head:SetPoint("TOPLEFT", PAD, 0)
  head:SetHeight(ROWS_Y)
  intro = Style.Text(head, "GameFontHighlightSmall", C.dim)
  picker = Style.Button(head, "All Setups", 240, 22, function(self) Shop.OpenMenu(self, choose) end)
  picker:SetPoint("TOPRIGHT", 0, -9)
  intro:SetPoint("TOPLEFT", Shop.PARTS_W + 14, -14)
  intro:SetPoint("RIGHT", picker, "LEFT", -8, 0)
  intro:SetJustifyH("LEFT")
  intro:SetWordWrap(false)
  picker.label:SetWidth(224)
  picker.label:SetWordWrap(false)
  tooltip(picker, "Whose Snacks", "One of your Setups, another character of the account or all of them: what you can mail to it"
    .. " (what you own beyond your own Want) and what to buy. Other characters need the addon Syndicator.")
  local name = Style.Text(head, "GameFontDisableSmall", C.faint)
  name:SetPoint("TOPLEFT", 34, -HEAD_Y)
  name:SetText("Snack")
  for _, column in ipairs(COLUMNS) do
    local label = Style.Text(head, "GameFontDisableSmall", C.faint)
    label:SetJustifyH(justify(column))
    label:SetText(column.label)
    headings[column.key] = label
    if column.note then Shop.HeadTip(head, label, column.label, column.note) end
  end
  place(headings, -HEAD_Y)

  body = CreateFrame("Frame", nil, view)
  body:SetPoint("TOPLEFT", PAD, -ROWS_Y)
  body:EnableMouseWheel(true)
  body:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta * 2
    refresh()
  end)
  bar = Style.ScrollBar(view, 3, 100, function(n)
    offset = n
    refresh()
  end)
  bar:SetPoint("TOPLEFT", body, "TOPRIGHT", 3, 0)
  more = Style.Text(view, "GameFontDisableSmall", C.faint)
  fold = CreateFrame("Button", nil, view)
  fold:SetSize(180, 18)
  Style.Highlight(fold)
  fold.label = Style.Text(fold, "GameFontHighlightSmall", C.accent)
  fold.label:SetPoint("LEFT", 4, 0)
  fold:SetScript("OnClick", function()
    Shop.Commit()
    folded, offset = not folded, 0
    ns.Tab.Refresh()
  end)
  empty = Style.Text(view, "GameFontHighlightSmall", C.dim)
  empty:SetPoint("TOPLEFT", body, "TOPLEFT", 4, -8)

  totalRow = CreateFrame("Frame", nil, view)
  totalRow:SetHeight(ROW_H)
  local above = Style.Rect(totalRow, C.dim, "BORDER")
  above:SetPoint("TOPLEFT")
  above:SetPoint("TOPRIGHT")
  above:SetHeight(1)
  local label = Style.Text(totalRow, "GameFontHighlightSmall", C.text)
  label:SetPoint("LEFT", 34, 0)
  label:SetText("Total")
  for _, column in ipairs(COLUMNS) do
    if column.key == "send" or column.key == "buy" or column.key == "cost" then
      local text = Style.Text(totalRow, "GameFontHighlightSmall", C.text)
      text:SetJustifyH(justify(column))
      totalRow[column.key] = text
    end
  end
  place(totalRow)

  local foot = CreateFrame("Frame", nil, view)
  view.foot = foot
  foot:SetPoint("BOTTOMLEFT", PAD, 0)
  foot:SetHeight(FOOT_H)
  local line = Style.Rect(foot, C.line, "BORDER")
  line:SetPoint("TOPLEFT")
  line:SetPoint("TOPRIGHT")
  line:SetHeight(1)
  sum = Style.Text(foot, "GameFontHighlightSmall", C.text)
  sum:SetPoint("LEFT", 0, 0)
  sum:SetJustifyH("LEFT")
  sum:SetWordWrap(false)
  send = Style.Button(foot, "Send to Auctionator", 150, 24, function()
    Shop.Commit() -- a number still being typed counts
    ns.App.WriteShoppingList(target)
    ns.Tab.Refresh()
  end)
  send:SetPoint("RIGHT", 0, 0)
  fillMail = Style.Button(foot, "Fill mail", 90, 24, function()
    Shop.Commit()
    ns.App.FillMail(target)
    ns.Tab.Refresh()
  end)
  fillMail:SetPoint("RIGHT", send, "LEFT", -6, 0)
  tooltip(fillMail, "Fill mail", "Puts what is to send from your bags into the open mail, with the receiver; with one Setup picked above, only its Snacks. It does not send it:"
    .. " check the mail, then click Send there. For more than one mail, fill the next one after sending.")
  tooltip(send, "Send to Auctionator", "Puts what is missing on the Auctionator shopping list '" .. Shopping.LIST
    .. "', in place of the last one. Needs Auctionator. Also: /snack shop.")
end
