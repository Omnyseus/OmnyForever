-- LockedOut: its Module Tab in the Omny Forever Hub. Top: the count against
-- the Limit with the time until the next Free Slot, and Add Entry (an Entry
-- the Module missed). Below: the character's Entries, the one that frees
-- first on top, each with the time entered, a countdown until it frees and a
-- Remove button. At the bottom: the account's other characters that have an
-- Entry. While the tab is shown the countdowns run and freed Entries go.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local Tab = {}
ns.Tab = Tab

local PAGE_W = OmnyForever.PAGE_W -- the width of the Hub's page area, published by the Core
local PAD = 16
local LIST_W = PAGE_W - 2 * PAD
local LIST_TOP, ROW_H = 76, 26
local ROWS = 8 -- the Limit's 5 and room for Entries counted in doubt
local OTHERS_TOP = LIST_TOP + ROWS * ROW_H + 30
local OTHER_ROW_H, OTHER_ROWS = 20, 6
local TICK = 0.5 -- seconds between two refreshes of the countdowns
-- Columns of an Entry row and of an other character's row, from the left.
local ENTERED_X, FREE_X = 300, 450
local COUNT_X, NEXT_X = 300, 360

local LIMIT, MINUTES = ns.Entries.LIMIT, ns.Entries.WINDOW / 60 -- the Limit as the texts name it

local page, status, emptyText, moreText, othersEmpty, othersMore
local rows, otherRows = {}, {}

local function tooltip(owner, line, note)
  owner:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine(line, 1, 1, 1)
    if note then GameTooltip:AddLine(note, 0.7, 0.7, 0.7) end
    GameTooltip:Show()
  end)
  owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Count and Add Entry ------------------------------------------------------------------

local function createTop()
  status = Style.Text(page, "GameFontHighlightLarge")
  status:SetPoint("TOPLEFT", PAD + 4, -PAD)
  local hint = Style.Text(page, "GameFontDisableSmall", C.dim)
  hint:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
  hint:SetText("The new dungeons and raids this character entered in the last " .. MINUTES
    .. " minutes. The game allows " .. LIMIT .. ".")
  local add = Style.Button(page, "Add Entry", 84, 20, function() ns.App.AddEntry() end)
  add:SetPoint("TOPRIGHT", -PAD, -PAD + 2)
  tooltip(add, "Adds an Entry the Module missed.", "It counts as entered now.")
  local rule = Style.Rect(page, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", PAD, -LIST_TOP + 6)
  rule:SetPoint("TOPRIGHT", -PAD, -LIST_TOP + 6)
  rule:SetHeight(1)
end

-- Entries -------------------------------------------------------------------------------

local function createRow(i)
  local row = CreateFrame("Frame", nil, page)
  row:SetSize(LIST_W, ROW_H)
  row:SetPoint("TOPLEFT", PAD, -LIST_TOP - (i - 1) * ROW_H)
  row.zebra = Style.Fill(row, { 1, 1, 1, 0.025 })
  row.zebra:SetShown(i % 2 == 1)
  row.name = Style.Text(row, "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", 8, 0)
  row.name:SetWidth(ENTERED_X - 16)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.entered = Style.Text(row, "GameFontHighlightSmall", C.dim)
  row.entered:SetPoint("LEFT", ENTERED_X, 0)
  row.free = Style.Text(row, "GameFontHighlightSmall", C.accent)
  row.free:SetPoint("LEFT", FREE_X, 0)
  row.remove = Style.Button(row, "Remove", 58, 18, function() ns.App.RemoveEntry(row.entry) end)
  row.remove:SetPoint("RIGHT", -6, 0)
  row.remove.label:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
  tooltip(row.remove, "This Entry does not count: its slot is free at once.")
  rows[i] = row
end

local function createList()
  for i = 1, ROWS do createRow(i) end
  emptyText = Style.Text(page, "GameFontHighlightSmall", C.dim)
  emptyText:SetPoint("TOPLEFT", PAD + 4, -LIST_TOP - 6)
  emptyText:SetWidth(LIST_W - 8)
  emptyText:SetJustifyH("LEFT")
  emptyText:SetSpacing(2)
  moreText = Style.Text(page, "GameFontDisableSmall", C.faint)
  moreText:SetPoint("TOPLEFT", PAD + 8, -LIST_TOP - ROWS * ROW_H - 2)
end

local ALL_FREE = "all " .. LIMIT .. " Free Slots"
local EMPTY = "No Entries: this character has " .. ALL_FREE .. ".\n\n"
  .. "LockedOut counts every new dungeon or raid instance this character enters as an Entry. The game allows "
  .. LIMIT .. " within " .. MINUTES .. " minutes and refuses the next one at the portal. Walking back into the same "
  .. "instance is the same Entry, entering after a reset is a new one, battlegrounds do not count."
local UNREADABLE = "The client does not give this character's name right now, so nothing is counted."

-- "and 2 more", "" for none.
local function more(count)
  return count > 0 and ("and " .. count .. " more") or ""
end

local function showEntries(view)
  local entries = view and view.entries or {}
  for i, row in ipairs(rows) do
    local entry = entries[i]
    row:SetShown(entry ~= nil)
    if entry then
      row.entry = entry
      row.name:SetText(entry.name)
      local color = entry.manual and C.dim or C.text
      row.name:SetTextColor(color[1], color[2], color[3])
      row.entered:SetText("entered " .. ns.Game.Clock(entry.entered))
      row.free:SetText("free in " .. ns.Entries.Duration(entry.freesAt - view.now))
    end
  end
  emptyText:SetText(view and EMPTY or UNREADABLE)
  emptyText:SetShown(#entries == 0)
  moreText:SetText(more(#entries - ROWS))
end

-- Other characters ----------------------------------------------------------------------

local function createOthers()
  local heading = Style.Text(page, "GameFontDisableSmall", C.accent)
  heading:SetPoint("TOPLEFT", PAD + 4, -OTHERS_TOP + 20)
  heading:SetText("OTHER CHARACTERS")
  local rule = Style.Rect(page, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", PAD, -OTHERS_TOP + 4)
  rule:SetPoint("TOPRIGHT", -PAD, -OTHERS_TOP + 4)
  rule:SetHeight(1)
  for i = 1, OTHER_ROWS do
    local row = CreateFrame("Frame", nil, page)
    row:SetSize(LIST_W, OTHER_ROW_H)
    row:SetPoint("TOPLEFT", PAD, -OTHERS_TOP - (i - 1) * OTHER_ROW_H)
    row.name = Style.Text(row, "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 8, 0)
    row.name:SetWidth(COUNT_X - 16)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.count = Style.Text(row, "GameFontHighlightSmall", C.accent)
    row.count:SetPoint("LEFT", COUNT_X, 0)
    row.next = Style.Text(row, "GameFontHighlightSmall", C.dim)
    row.next:SetPoint("LEFT", NEXT_X, 0)
    otherRows[i] = row
  end
  othersEmpty = Style.Text(page, "GameFontHighlightSmall", C.dim)
  othersEmpty:SetPoint("TOPLEFT", PAD + 4, -OTHERS_TOP - 4)
  othersEmpty:SetText("None of your other characters has an Entry: each of them has " .. ALL_FREE .. ".")
  othersMore = Style.Text(page, "GameFontDisableSmall", C.faint)
  othersMore:SetPoint("TOPLEFT", PAD + 8, -OTHERS_TOP - OTHER_ROWS * OTHER_ROW_H - 2)
end

local function showOthers(view)
  local others = view and view.others or {}
  for i, row in ipairs(otherRows) do
    local other = others[i]
    row:SetShown(other ~= nil)
    if other then
      row.name:SetText(other.character)
      row.count:SetText(other.count .. "/" .. LIMIT)
      row.next:SetText("next free in " .. ns.Entries.Duration(other.nextFreeIn))
    end
  end
  othersEmpty:SetShown(#others == 0)
  local hidden = #others - OTHER_ROWS
  othersMore:SetText(#others == 0 and "" or (more(hidden) .. (hidden > 0 and ". " or "")
    .. "A character not listed has " .. ALL_FREE .. "."))
end

-- Shows the count, the Entries and the other characters as they are now,
-- while the tab is shown (the page's OnShow catches up on changes made meanwhile).
function Tab.Refresh()
  if not (page and page:IsVisible()) then return end
  local view = ns.App.View()
  status:SetText(ns.App.StatusText())
  showEntries(view)
  showOthers(view)
end

-- Builds the Module Tab into `p`, the empty page below the Hub's tab row
-- (OmnyForever.RegisterModule's `tab`; called once, the first time it shows).
function Tab.Build(p)
  page = p
  Style.Fill(page, C.panel)
  createTop()
  createList()
  createOthers()
  page:SetScript("OnShow", Tab.Refresh) -- the Hub shows the page right after building it
  -- The countdowns: runs only while the page is shown.
  local waited = 0
  page:SetScript("OnUpdate", function(_, elapsed)
    waited = waited + elapsed
    if waited < TICK then return end
    waited = 0
    Tab.Refresh()
  end)
end

-- The Minimap Button tooltip section (OmnyForever.RegisterModule's
-- `tooltip`): the count and the time until the next Free Slot, read when the
-- tooltip opens.
function Tab.Tooltip(tooltip)
  local lines = ns.App.StatusLines()
  tooltip:AddLine(lines[1], C.text[1], C.text[2], C.text[3])
  if lines[2] then tooltip:AddLine(lines[2], C.dim[1], C.dim[2], C.dim[3]) end
end
