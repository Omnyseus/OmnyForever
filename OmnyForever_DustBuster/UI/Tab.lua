-- DustBuster: its Module Tab in the Omny Forever Hub. Left: the character's
-- skill and whether Auctionator's prices are there, the Gain of the
-- Session, today and in total, and below either the newest Disenchants or
-- the Buckets with Own Rates. Right: the account's Enchanters and the Own
-- Rates settings. Also its section in the Minimap Button tooltip.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Money = ns.Money

local Tab = {}
ns.Tab = Tab

local PAD = 16
local RIGHT_W = 260 -- the Enchanters column
local ENCHANTER_ROWS = 12
local CARD_W, CARD_H, CARD_GAP = 150, 58, 10
local LIST_TOP, ROW_H, ROWS = 170, 22, 12
local SETTINGS_TOP = PAD + 44 + ENCHANTER_ROWS * 20 + 28
local page, status, enchantersEmpty, enchantersMore, listEmpty, listMore, listHead, listHint, viewButton
local useOwnSwitch, sampleText
local enchanterRows, cards, rows = {}, {}, {}
-- What the list shows: "newest" (the newest Disenchants) or "rates" (the Buckets with Own Rates).
local view = "newest"

local function gainColor(gain)
  if gain > 0 then return 0.45, 0.9, 0.45 end
  if gain < 0 then return 1, 0.45, 0.4 end
  return 0.8, 0.8, 0.8
end

-- "14 disenchants".
local function countText(n)
  return n .. (n == 1 and " disenchant" or " disenchants")
end

-- "+1g 20s (14 disenchants)".
local function gainText(t)
  return Money.Signed(t.gain) .. " (" .. countText(t.count) .. ")"
end

-- The Minimap Button tooltip section: today's Gain.
function Tab.Tooltip(tooltip)
  local today = ns.App.Totals().today
  local r, g, b = gainColor(today.gain)
  tooltip:AddLine("Today " .. gainText(today), r, g, b)
end

local function refreshEnchanters()
  local list = ns.App.Enchanters()
  for i, row in ipairs(enchanterRows) do
    local e = list[i]
    row.name:SetText(e and e.name or "")
    row.skill:SetText(e and tostring(e.skill) or "")
  end
  enchantersEmpty:SetShown(#list == 0)
  enchantersMore:SetText(#list > ENCHANTER_ROWS and ("+" .. (#list - ENCHANTER_ROWS) .. " more (/dust debug lists all)") or "")
end

-- "3x Vision Dust, Lesser Nether Essence" of a Disenchant's Materials.
local function materialsText(d)
  local parts = {}
  for _, m in ipairs(d.materials or {}) do
    local name = ns.Table.MaterialName(m.id) or ("item " .. tostring(m.id))
    parts[#parts + 1] = (m.count and m.count > 1 and (m.count .. "x ") or "") .. name
  end
  return table.concat(parts, ", ")
end

-- "Vision Dust 74% (avg 3.4), Lesser Nether Essence 21%" of a Bucket's Own Rates.
local function sharesText(own)
  local parts = {}
  for _, m in ipairs(own.materials) do
    local name = ns.Table.MaterialName(m.id) or ("item " .. tostring(m.id))
    local avg = m.avg and m.avg ~= 1 and string.format(" (avg %.1f)", m.avg) or ""
    parts[#parts + 1] = string.format("%s %d%%%s", name, math.floor(m.chance * 100 + 0.5), avg)
  end
  return table.concat(parts, ", ")
end

local function refreshNewest()
  local newest = ns.App.Newest(ROWS)
  for i, row in ipairs(rows) do
    local d = newest[i]
    row.item:SetText(d and (d.link or ("item " .. tostring(d.itemID))) or "")
    row.mats:SetText(d and (materialsText(d) .. (d.unpriced and "  (no price for some: counted as 0)" or "")) or "")
    row.gain:SetText(d and Money.Signed(d.gain) or "")
    if d then row.gain:SetTextColor(gainColor(d.gain)) end
  end
  listEmpty:SetText("No Disenchants yet. Hover an item to see its Verdict; /dust <item link> prints it.")
  listEmpty:SetShown(#newest == 0)
  listMore:SetText("")
end

local function refreshRates()
  local settings = ns.App.Settings()
  local buckets = ns.Rates.Buckets(ns.App.RateIndex())
  for i, row in ipairs(rows) do
    local b = buckets[i]
    row.item:SetText(b and ns.Table.BucketName(b.key) or "")
    local warning = ""
    if b and #b.surprising > 0 then
      local names = {}
      for j, id in ipairs(b.surprising) do names[j] = ns.Table.MaterialName(id) or ("item " .. id) end
      warning = "|cffff8040table may be wrong (" .. table.concat(names, ", ") .. ")|r  "
    end
    row.mats:SetText(b and (warning .. sharesText(b)) or "")
    local used = b and settings.useOwn and b.n >= settings.sampleSize
    row.gain:SetText(b and ("n=" .. b.n .. (used and ", used" or "")) or "")
    if b then
      local c = used and C.accent or C.dim
      row.gain:SetTextColor(c[1], c[2], c[3])
    end
  end
  listEmpty:SetText("No Disenchants yet: Own Rates come from your own Disenchants.")
  listEmpty:SetShown(#buckets == 0)
  listMore:SetText(#buckets > ROWS and ("+" .. (#buckets - ROWS) .. " more Buckets") or "")
end

local function refreshGain()
  local t = ns.App.Totals()
  for key, card in pairs(cards) do
    local v = t[key]
    card.value:SetText(Money.Signed(v.gain))
    card.value:SetTextColor(gainColor(v.gain))
    card.count:SetText(countText(v.count))
  end
  if view == "rates" then
    listHead:SetText("Own Rates")
    listHint:SetText("each Material's share of your Disenchants per Bucket; used from the Sample Size on")
    viewButton.label:SetText("Newest Disenchants")
    refreshRates()
  else
    listHead:SetText("Newest Disenchants")
    listHint:SetText("Gain: the Materials at auction house prices minus the 5% cut, minus the vendor price")
    viewButton.label:SetText("Own Rates")
    refreshNewest()
  end
end

local function refreshSettings()
  local s = ns.App.Settings()
  useOwnSwitch:SetOn(s.useOwn)
  sampleText:SetText(tostring(s.sampleSize))
end

-- Shows the skill, the prices, the Gain and the Enchanters as they are now.
function Tab.Refresh()
  if not status then return end
  local skill = ns.App.skill
  status:SetText((skill and ("Enchanting " .. skill) or "This character cannot disenchant")
    .. "  ·  " .. (ns.Auction.Available() and "Auctionator prices" or "Auctionator missing: no prices"))
  refreshEnchanters()
  refreshGain()
  refreshSettings()
end

local function buildSettings()
  local x = -PAD - RIGHT_W
  local head = Style.Text(page, "GameFontNormal", C.accent)
  head:SetPoint("TOPLEFT", page, "TOPRIGHT", x, -SETTINGS_TOP)
  head:SetText("Own Rates")
  useOwnSwitch = Style.Switch(page, "Use own rates", function(on) ns.App.SetUseOwn(on) end)
  useOwnSwitch:SetPoint("TOPLEFT", page, "TOPRIGHT", x, -SETTINGS_TOP - 24)
  local label = Style.Text(page, "GameFontHighlightSmall", C.dim)
  label:SetPoint("TOPLEFT", page, "TOPRIGHT", x, -SETTINGS_TOP - 54)
  label:SetText("Sample Size")
  -- Steps of 5, of 25 with Shift.
  local function step(sign)
    local size = (IsShiftKeyDown and IsShiftKeyDown()) and 25 or 5
    ns.App.SetSampleSize(ns.App.Settings().sampleSize + sign * size)
  end
  local minus = Style.Button(page, "-", 22, 18, function() step(-1) end)
  minus:SetPoint("TOPLEFT", page, "TOPRIGHT", x + 90, -SETTINGS_TOP - 51)
  sampleText = Style.Text(page, "GameFontHighlight")
  sampleText:SetPoint("LEFT", minus, "RIGHT", 10, 0)
  local plus = Style.Button(page, "+", 22, 18, function() step(1) end)
  plus:SetPoint("LEFT", minus, "RIGHT", 44, 0)
  local note = Style.Text(page, "GameFontDisableSmall", C.dim)
  note:SetPoint("TOPLEFT", page, "TOPRIGHT", x, -SETTINGS_TOP - 78)
  note:SetWidth(RIGHT_W)
  note:SetJustifyH("LEFT")
  note:SetText("A Bucket with at least this many of your Disenchants uses its Own Rates instead of the Default Table. "
    .. "Shift-click: steps of 25.")
end

local function buildEnchanters()
  local head = Style.Text(page, "GameFontNormal", C.accent)
  head:SetPoint("TOPLEFT", page, "TOPRIGHT", -PAD - RIGHT_W, -PAD - 2)
  head:SetText("Enchanters")
  local note = Style.Text(page, "GameFontDisableSmall", C.dim)
  note:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
  note:SetText("Seen at each character's login and skill-up.")
  for i = 1, ENCHANTER_ROWS do
    local y = -PAD - 44 - (i - 1) * 20
    local name = Style.Text(page, "GameFontHighlight")
    name:SetPoint("TOPLEFT", page, "TOPRIGHT", -PAD - RIGHT_W, y)
    name:SetWidth(RIGHT_W - 50)
    name:SetJustifyH("LEFT")
    local skill = Style.Text(page, "GameFontHighlight", C.dim)
    skill:SetPoint("TOPRIGHT", page, "TOPRIGHT", -PAD, y)
    enchanterRows[i] = { name = name, skill = skill }
  end
  enchantersEmpty = Style.Text(page, "GameFontDisable", C.dim)
  enchantersEmpty:SetPoint("TOPLEFT", page, "TOPRIGHT", -PAD - RIGHT_W, -PAD - 44)
  enchantersEmpty:SetText("None yet: log in your Enchanter once.")
  enchantersMore = Style.Text(page, "GameFontDisableSmall", C.dim)
  enchantersMore:SetPoint("TOPLEFT", page, "TOPRIGHT", -PAD - RIGHT_W, -PAD - 44 - ENCHANTER_ROWS * 20)
end

local function buildGain(width)
  for i, card in ipairs({ { "session", "Session" }, { "today", "Today" }, { "total", "Total" } }) do
    local f = CreateFrame("Frame", nil, page)
    f:SetSize(CARD_W, CARD_H)
    f:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + (i - 1) * (CARD_W + CARD_GAP), -PAD - 52)
    Style.Fill(f, C.panel or C.bg)
    Style.Border(f, C.line)
    local label = Style.Text(f, "GameFontDisableSmall", C.dim)
    label:SetPoint("TOPLEFT", 10, -8)
    label:SetText(card[2])
    local value = Style.Text(f, "GameFontHighlightLarge")
    value:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -4)
    local count = Style.Text(f, "GameFontDisableSmall", C.dim)
    count:SetPoint("TOPLEFT", value, "BOTTOMLEFT", 0, -2)
    cards[card[1]] = { value = value, count = count }
  end
  listHead = Style.Text(page, "GameFontNormal", C.accent)
  listHead:SetPoint("TOPLEFT", PAD + 4, -LIST_TOP + 22)
  listHint = Style.Text(page, "GameFontDisableSmall", C.dim)
  listHint:SetPoint("LEFT", listHead, "RIGHT", 10, 0)
  listHint:SetWidth(width - 280)
  listHint:SetJustifyH("LEFT")
  viewButton = Style.Button(page, "Own Rates", 130, 18, function()
    view = view == "rates" and "newest" or "rates"
    Tab.Refresh()
  end)
  viewButton:SetPoint("TOPRIGHT", page, "TOPLEFT", PAD + width, -LIST_TOP + 25)
  for i = 1, ROWS do
    local y = -LIST_TOP - (i - 1) * ROW_H
    local item = Style.Text(page, "GameFontHighlight")
    item:SetPoint("TOPLEFT", PAD + 4, y)
    item:SetWidth(200)
    item:SetJustifyH("LEFT")
    local mats = Style.Text(page, "GameFontHighlightSmall", C.dim)
    mats:SetPoint("TOPLEFT", PAD + 210, y - 1)
    mats:SetWidth(width - 300)
    mats:SetJustifyH("LEFT")
    local gain = Style.Text(page, "GameFontHighlight")
    gain:SetPoint("TOPRIGHT", page, "TOPLEFT", PAD + width, y)
    rows[i] = { item = item, mats = mats, gain = gain }
  end
  listEmpty = Style.Text(page, "GameFontDisable", C.dim)
  listEmpty:SetPoint("TOPLEFT", PAD + 4, -LIST_TOP)
  listMore = Style.Text(page, "GameFontDisableSmall", C.dim)
  listMore:SetPoint("TOPLEFT", PAD + 4, -LIST_TOP - ROWS * ROW_H)
end

function Tab.Build(parent)
  page = parent
  local width = OmnyForever.PAGE_W - 3 * PAD - RIGHT_W
  local title = Style.Text(page, "GameFontHighlightLarge")
  title:SetPoint("TOPLEFT", PAD + 4, -PAD)
  title:SetText("Disenchant, vendor or auction house?")
  status = Style.Text(page, "GameFontHighlight", C.dim)
  status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  status:SetWidth(width)
  status:SetJustifyH("LEFT")
  local usage = Style.Text(page, "GameFontDisableSmall", C.dim)
  usage:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
  usage:SetText("Verdicts in every item tooltip and as Badges in the bags. /dust debug, /dust <item link>")
  buildGain(width)
  buildEnchanters()
  buildSettings()
  Tab.Refresh()
end
