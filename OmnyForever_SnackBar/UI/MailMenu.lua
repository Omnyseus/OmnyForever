-- SnackBar: a tab next to Send Mail at the game's mail window. It opens a list
-- of the characters something is to be sent to; a click on one fills the mail
-- for it (App.FillMail), one on its Setup button only with the Snacks of one of
-- its Setups. A last line says how much is still in the bank or to be bought,
-- and opens the Missing window (UI/Missing.lua). The tab looks like the game's and lights up in place of Send Mail
-- while its list is open, but is none of the window's own: the page behind it
-- stays Send Mail. Nothing here hooks the game's mail code: the list is kept up
-- to date from events while the mailbox is open.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR

local MailMenu = {}
ns.MailMenu = MailMenu

local WIDTH, ROW_H, TITLE_H, MAX_ROWS, TIP_LINES = 280, 24, 24, 10, 15
local EVENTS = { "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_SEND_INFO_UPDATE", "BAG_UPDATE_DELAYED" }

local tab, list, title, note, missing
local open, any = false, false -- the list; whether there is something to send
local rows = {}
local atMailbox, queued = false, false

local function setColor(text, color) text:SetTextColor(color[1], color[2], color[3]) end

-- What a click puts in: each item with how many of it are in the bags.
local function showItems(row)
  local to = row.to
  if not to then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine("Fill the mail to " .. to.name, 1, 1, 1)
  for i, item in ipairs(to.items) do
    if i > TIP_LINES then
      GameTooltip:AddLine((#to.items - TIP_LINES) .. " more", 0.7, 0.7, 0.7)
      break
    end
    local color = item.inBags >= item.amount and C.text or C.warn
    GameTooltip:AddLine(item.amount .. "x " .. item.name
      .. (item.inBags < item.amount and (" (in your bags: " .. item.inBags .. ")") or ""), color[1], color[2], color[3])
  end
  GameTooltip:AddLine("It is not sent: check it, then click Send.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end

local function fill(name, setup)
  MailMenu.Close()
  GameTooltip:Hide()
  ns.App.FillMail({ all = true }, name, setup)
end

-- The Setups of the row's character, each with how many are in the bags and to send.
local function openSetups(row)
  local to = row.to
  if not (to and to.setups and MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(row.setup, function(_, root)
    root:CreateTitle("Only one Setup of " .. to.name)
    for _, setup in ipairs(to.setups) do
      root:CreateButton(setup.name .. (setup.amount > 0 and (" (" .. setup.inBags .. " / " .. setup.amount .. ")") or " (nothing to send)"),
        function() fill(to.name, setup.name) end)
    end
  end)
end

local function rowAt(i)
  local row = rows[i]
  if row then return row end
  row = CreateFrame("Button", nil, list)
  row.mailRow = true
  row:SetPoint("TOPLEFT", 1, -TITLE_H - (i - 1) * ROW_H)
  row:SetPoint("TOPRIGHT", -1, -TITLE_H - (i - 1) * ROW_H)
  row:SetHeight(ROW_H)
  Style.Highlight(row)
  row.amount = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.amount:SetPoint("RIGHT", -8, 0)
  row.amount:SetJustifyH("RIGHT")
  row.setup = Style.Button(row, "Setup", 44, 18, function() openSetups(row) end)
  row.setup:SetPoint("RIGHT", row.amount, "LEFT", -6, 0)
  row.setup:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Only one Setup", 1, 1, 1)
    GameTooltip:AddLine("Fills the mail only with what this character misses of one of its Setups. A click on the name takes all of them.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  row.setup:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row.name = Style.Text(row, "GameFontHighlightSmall", C.text)
  row.name:SetPoint("LEFT", 8, 0)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row:SetScript("OnClick", function(self)
    if self.to then fill(self.to.name) end
  end)
  row:SetScript("OnEnter", showItems)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = row
  return row
end

-- The tab's name in SnackBar's colour while there is something to send; white
-- when it is the one lit up, as the game's.
local function paint()
  tab:SetText(any and not open and "|cff2ec4b6SnackBar|r" or "SnackBar")
end

local function select(which) pcall(PanelTemplates_SelectTab, which) end
local function deselect(which) pcall(PanelTemplates_DeselectTab, which) end

-- Closes the list; Send Mail lights up again when its page is still there
-- (else the game has lit up another tab already).
function MailMenu.Close()
  if not open then return end
  open = false
  list:Hide()
  deselect(tab)
  paint()
  if ns.Mailbox.IsOpen() then select(MailFrameTab2) end
end

local function openList()
  if not ns.Mailbox.IsOpen() then MailFrameTab_OnClick(MailFrameTab2, 2) end -- from the Inbox, as the Send Mail tab does
  if open or not ns.Mailbox.IsOpen() then return end
  open = true
  deselect(MailFrameTab2)
  select(tab)
  MailMenu.Refresh()
end

-- Makes the tab and its list; false on a client whose mail window is another.
local function create()
  if type(MailFrame) ~= "table" or type(MailFrameTab1) ~= "table" or type(MailFrameTab2) ~= "table"
    or type(MailFrameTab_OnClick) ~= "function" then return false end
  -- The tab's parent is a frame of ours: the game's template adds a tab to its
  -- parent's list, and the mail window's own list is to stay as it is.
  local holder = CreateFrame("Frame", nil, MailFrame)
  holder:SetAllPoints(MailFrame)
  local ok, made = pcall(CreateFrame, "Button", "OmnyForeverSnackBarMailTab", holder, "PanelTabButtonTemplate")
  if not ok or not made then return false end
  tab = made
  paint()
  deselect(tab)
  -- The template fits itself to its text when shown, which was before it had one.
  if type(PanelTemplates_TabResize) == "function" then pcall(PanelTemplates_TabResize, tab) end
  local right, left = MailFrameTab1:GetRight(), MailFrameTab2:GetLeft() -- as far apart as the other two
  tab:SetPoint("LEFT", MailFrameTab2, "RIGHT", type(right) == "number" and type(left) == "number" and left - right or -8, 0)
  tab:SetScript("OnClick", openList)

  list = CreateFrame("Frame", nil, tab)
  list:SetPoint("TOPLEFT", tab, "BOTTOMLEFT", 0, -2)
  list:SetFrameStrata("DIALOG")
  list:SetWidth(WIDTH)
  list:SetClampedToScreen(true)
  list:EnableMouse(true)
  list:Hide()
  list:SetScript("OnUpdate", function() -- another tab was clicked: the game has lit it up
    if not ns.Mailbox.IsOpen() or not MailFrameTab2:IsEnabled() then MailMenu.Close() end
  end)
  Style.Fill(list, C.panel)
  Style.Border(list, C.line)
  title = Style.Text(list, "GameFontDisableSmall", C.faint)
  title:SetPoint("TOPLEFT", 8, -7)
  note = Style.Text(list, "GameFontDisableSmall", C.faint)
  note:SetPoint("TOPRIGHT", -8, -7)
  note:SetText("in bags / to send")
  missing = Style.Button(list, "", WIDTH - 12, ROW_H - 4, function()
    MailMenu.Close()
    ns.Missing.Open()
  end)
  missing:SetPoint("BOTTOMLEFT", 6, 5)
  missing:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Missing to send", 1, 1, 1)
    GameTooltip:AddLine("Opens a window that lists, for each character, the items still in your bank and those to buy at the auction house.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  missing:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return true
end

-- Reads anew what is to be sent to whom. Nothing is made before the mailbox
-- is open the first time, nor without another character to send to.
function MailMenu.Refresh()
  if not atMailbox or not ns.App.store then return end
  local has = ns.App.ShopTargets().all
  if not tab and not (has and create()) then return end
  tab:SetShown(has)
  if not has then return MailMenu.Close() end
  local receivers = ns.App.MailReceivers()
  local n = #receivers
  any = n > 0
  paint()
  title:SetText(any and "Fill the mail for" or "Nothing to send.")
  note:SetShown(any)
  list:SetShown(open)
  local shown = math.min(n, MAX_ROWS)
  local bank, buy = ns.Mail.MissingTotal(ns.App.MailMissing())
  local parts = {}
  if bank > 0 then parts[#parts + 1] = bank .. " in the bank" end
  if buy > 0 then parts[#parts + 1] = buy .. " to buy" end
  missing:SetShown(#parts > 0)
  missing.label:SetText("Missing: " .. table.concat(parts, ", "))
  list:SetHeight(TITLE_H + shown * ROW_H + 4 + (#parts > 0 and ROW_H + 2 or 0))
  for i = 1, math.max(#rows, shown) do
    local row, to = rowAt(i), i <= shown and receivers[i] or nil
    row.to = to
    row:SetShown(to ~= nil)
    if to then
      row.name:SetText(to.name)
      row.amount:SetText(to.inBags .. " / " .. to.amount)
      row.setup:SetShown(to.setups ~= nil)
      row.name:SetPoint("RIGHT", to.setups and row.setup or row.amount, "LEFT", -6, 0)
      setColor(row.name, to.inBags > 0 and C.text or C.dim)
      setColor(row.amount, to.inBags > 0 and C.accent or C.dim)
    end
  end
end

-- Refreshes once shortly after: filling a mail changes bags and mail many
-- times in a row.
function MailMenu.Queue()
  if queued or not atMailbox then return end
  queued = true
  ns.Game.After(0.1, function()
    queued = false
    MailMenu.Refresh()
  end)
end

function MailMenu.Create()
  local watcher = CreateFrame("Frame")
  for _, event in ipairs(EVENTS) do pcall(watcher.RegisterEvent, watcher, event) end
  watcher:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then atMailbox = true elseif event == "MAIL_CLOSED" then atMailbox = false; MailMenu.Close() end
    MailMenu.Queue()
  end)
end
