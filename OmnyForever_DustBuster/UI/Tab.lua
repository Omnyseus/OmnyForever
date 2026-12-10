-- DustBuster: its Module Tab in the Omny Forever Hub. Top: what the Module
-- does, the character's enchanting skill and whether Auctionator's prices
-- are there. Right: the account's Enchanters with their skill.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAD = 16
local RIGHT_W = 260 -- the Enchanters column
local ENCHANTER_ROWS = 12
local page, status, enchantersEmpty, enchantersMore
local enchanterRows = {}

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

-- Shows the skill, the prices and the Enchanters as they are now.
function Tab.Refresh()
  if not status then return end
  local skill = ns.App.skill
  status:SetText((skill and ("Enchanting " .. skill) or "This character cannot disenchant")
    .. "  ·  " .. (ns.Auction.Available() and "Auctionator prices" or "Auctionator missing: no prices"))
  refreshEnchanters()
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
  local help = Style.Text(page, "GameFontHighlight")
  help:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -16)
  help:SetWidth(width)
  help:SetJustifyH("LEFT")
  help:SetText("Every green, blue and epic armor and weapon gets a Verdict in its tooltip: what disenchanting it, "
    .. "selling it to a vendor and selling it at the auction house earn, priced from Auctionator's last scan "
    .. "minus the 5% cut.\n\nA character who cannot disenchant an item sees Verdicts only on items that are not "
    .. "bound, and the tooltip names the Enchanter to send them to.\n\n/dust opens this tab, /dust debug prints "
    .. "what the client gives, /dust <item link> prints one item's Verdict.")
  buildEnchanters()
  Tab.Refresh()
end
