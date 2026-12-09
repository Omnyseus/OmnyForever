-- LockedOut: the Module Tab. A placeholder page for now: the count against
-- the Limit and where to look meanwhile (the list of Entries comes later).
local _, ns = ...

local Tab = {}
ns.Tab = Tab

local status

-- Writes the current count into the page (nothing before the tab was built).
function Tab.Refresh()
  if status then status:SetText(ns.App.StatusText()) end
end

-- Builds the Module Tab into `page` (the Core calls it once, the first time the tab is shown).
function Tab.Build(page)
  local S, C = ns.Style, ns.Style.COLOR
  local title = S.Text(page, "GameFontNormalLarge", C.accent)
  title:SetPoint("TOPLEFT", 20, -20)
  title:SetText("LockedOut")
  status = S.Text(page, "GameFontHighlight")
  status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
  local note = S.Text(page, "GameFontHighlightSmall", C.dim)
  note:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -12)
  note:SetText("The list of your Entries comes with a later version. Until then: /lo debug prints them in chat.")
  page:SetScript("OnShow", Tab.Refresh)
  Tab.Refresh()
end
