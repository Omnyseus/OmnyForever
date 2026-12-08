-- Omny Forever: the Overview, the Hub's first tab. One row per installed
-- Module of the group, as it is since the last reload (Logic/Status.lua):
-- tick, name in its accent, TOC Notes, status. A click on a tick asks first
-- ("Disable BetaCarrot and reload?"), then switches the Module for all
-- characters and reloads at once (WoW Forever keeps no per-character state
-- and shows no change before the reload).
local _, ns = ...

local Core = OmnyForever
local Style = Core.Style
local C = Style.COLOR

local Overview = {}
ns.Overview = Overview

local ROW_H, TOP = 58, 44

local LABEL = { loaded = "Loaded", disabled = "Disabled", unavailable = "Unavailable" }
local COLOR = { loaded = { 0.45, 0.85, 0.45 }, disabled = C.dim, unavailable = { 1, 0.42, 0.42 } }

local page, empty, confirmPopup
local rowWidgets = {}

-- The confirmPopup popup over the Overview: a dim layer that swallows clicks and
-- a small box with the question and two buttons.
local function createConfirmPopup()
  confirmPopup = CreateFrame("Frame", nil, page)
  confirmPopup:SetAllPoints()
  confirmPopup:SetFrameLevel((page:GetFrameLevel() or 0) + 20) -- above the rows and their ticks
  confirmPopup:EnableMouse(true)
  Style.Fill(confirmPopup, { 0, 0, 0, 0.55 })
  local box = CreateFrame("Frame", nil, confirmPopup)
  box:SetSize(340, 118)
  box:SetPoint("CENTER", 0, 10)
  Style.Fill(box, C.panel)
  Style.Border(box, C.accent)
  confirmPopup.question = Style.Text(box, "GameFontNormal", C.text)
  confirmPopup.question:SetPoint("TOP", 0, -20)
  confirmPopup.question:SetWidth(310)
  local note = Style.Text(box, "GameFontDisableSmall", C.dim)
  note:SetPoint("TOP", confirmPopup.question, "BOTTOM", 0, -8)
  note:SetText("For all characters. The interface reloads at once.")
  confirmPopup.accept = Style.Button(box, "", 130, 24, function()
    -- The reload must be asked for first in the click (see SwitchAndReload).
    ns.AddOns.SwitchAndReload(confirmPopup.name, confirmPopup.enable)
    confirmPopup:Hide()
  end)
  confirmPopup.accept:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -4, 16)
  local cancel = Style.Button(box, "Cancel", 130, 24, function() Overview.Refresh() end)
  cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", 4, 16)
  confirmPopup:Hide()
end

-- Asks before switching the Module of a row on (enable) or off.
local function ask(row, enable)
  confirmPopup.name, confirmPopup.enable = row.name, enable
  confirmPopup.question:SetText((enable and "Enable " or "Disable ") .. row.labelText .. " and reload?")
  confirmPopup.accept.label:SetText(enable and "Enable & Reload" or "Disable & Reload")
  confirmPopup:Show()
end

local function rowWidget(i)
  if rowWidgets[i] then return rowWidgets[i] end
  local r = CreateFrame("Frame", nil, page)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", 16, -TOP - (i - 1) * ROW_H)
  r:SetPoint("TOPRIGHT", -16, -TOP - (i - 1) * ROW_H)
  r.tick = Style.Check(r, function(on) ask(r, on) end)
  r.tick:SetPoint("TOPLEFT", 4, -10)
  r.label = Style.Text(r, "GameFontNormal", C.text)
  r.label:SetPoint("TOPLEFT", r.tick, "TOPRIGHT", 12, 1)
  r.status = Style.Text(r, "GameFontHighlightSmall")
  r.status:SetPoint("TOPRIGHT", -4, -11)
  r.status:SetJustifyH("RIGHT")
  r.detail = Style.Text(r, "GameFontDisableSmall", C.dim)
  r.detail:SetPoint("TOPRIGHT", r.status, "BOTTOMRIGHT", 0, -4)
  r.detail:SetWidth(170)
  r.detail:SetJustifyH("RIGHT")
  r.notes = Style.Text(r, "GameFontDisableSmall", C.dim)
  r.notes:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -5)
  r.notes:SetPoint("RIGHT", -190, 0)
  r.notes:SetJustifyH("LEFT")
  r.notes:SetJustifyV("TOP")
  r.notes:SetHeight(24) -- two lines
  local line = Style.Rect(r, C.line, "BORDER")
  line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
  rowWidgets[i] = r
  return r
end

function Overview.Build(parent)
  page = parent
  local heading = Style.Text(page, "GameFontNormalSmall", C.dim)
  heading:SetPoint("TOPLEFT", 20, -16)
  heading:SetText("MODULES")
  local hint = Style.Text(page, "GameFontDisableSmall", C.faint)
  hint:SetPoint("TOPRIGHT", -20, -17)
  hint:SetText("A tick switches a Module for all characters and reloads.")
  local rule = Style.Rect(page, C.line, "BORDER")
  rule:SetPoint("TOPLEFT", 16, -TOP + 1)
  rule:SetPoint("TOPRIGHT", -16, -TOP + 1)
  rule:SetHeight(1)

  empty = Style.Text(page, "GameFontHighlightSmall", C.dim)
  empty:SetPoint("TOP", 0, -TOP - 24)
  empty:SetText("No Omny Forever Modules installed.")
  createConfirmPopup()
end

-- Shows every Module as it is since the last reload (also closes an open
-- confirmPopup popup and puts back a tick it left changed).
function Overview.Refresh()
  if not page then return end
  confirmPopup:Hide()
  local rows = ns.Status.Overview(ns.AddOns.Installed(), Core.Modules())
  for i, row in ipairs(rows) do
    local r = rowWidget(i)
    r.name, r.labelText = row.name, row.label
    r.tick:SetTicked(row.ticked)
    local accent = row.accent or C.text
    r.label:SetText(row.label)
    r.label:SetTextColor(accent[1], accent[2], accent[3])
    r.notes:SetText(row.notes or "")
    local color = COLOR[row.status]
    r.status:SetText(LABEL[row.status])
    r.status:SetTextColor(color[1], color[2], color[3])
    r.detail:SetText(row.detail or "")
    r:Show()
  end
  for i = #rows + 1, #rowWidgets do rowWidgets[i]:Hide() end
  empty:SetShown(#rows == 0)
end
