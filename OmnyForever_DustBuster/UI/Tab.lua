-- DustBuster: its Module Tab in the Omny Forever Hub. For now (ticket 01) what
-- the Module does and where to see it, with the character's enchanting skill
-- and whether Auctionator's prices are there.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAD = 16
local page, status

-- The status line: skill and prices, as they are now.
function Tab.Refresh()
  if not status then return end
  local skill = ns.App.skill
  status:SetText((skill and ("Enchanting " .. skill) or "This character cannot disenchant")
    .. "  ·  " .. (ns.Auction.Available() and "Auctionator prices" or "Auctionator missing: no prices"))
end

function Tab.Build(parent)
  page = parent
  local title = Style.Text(page, "GameFontHighlightLarge")
  title:SetPoint("TOPLEFT", PAD + 4, -PAD)
  title:SetText("Disenchant, vendor or auction house?")
  status = Style.Text(page, "GameFontHighlight", C.dim)
  status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  local help = Style.Text(page, "GameFontHighlight")
  help:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -16)
  help:SetWidth(OmnyForever.PAGE_W - 2 * PAD - 8)
  help:SetJustifyH("LEFT")
  help:SetText("Every green, blue and epic armor and weapon gets a Verdict in its tooltip: what disenchanting it, "
    .. "selling it to a vendor and selling it at the auction house earn, priced from Auctionator's last scan "
    .. "minus the 5% cut.\n\nA character who cannot disenchant an item sees Verdicts only on items that are not "
    .. "bound, which an Enchanter can disenchant.\n\n/dust opens this tab, /dust debug prints what the client gives, "
    .. "/dust <item link> prints one item's Verdict.")
  Tab.Refresh()
end
