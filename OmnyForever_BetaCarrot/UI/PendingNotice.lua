-- BetaCarrot: on-screen toast that stays visible while a Pending Swap waits
-- for combat to end (e.g. "Pending Swap · Carrot on a Stick still equipped").
local _, ns = ...

local UI = ns.UI or {}
ns.UI = UI

local notice

local function names(ids)
  local list = {}
  for _, itemID in ipairs(ids) do list[#list + 1] = ns.WoW.ItemName(itemID) end
  return table.concat(list, ", ")
end

-- Text for a Pending Swap (shared with the chat notice).
function UI.PendingText(pending)
  if #pending.stillEquipped > 0 then
    return "Pending Swap: " .. names(pending.stillEquipped) .. " still equipped"
  elseif #pending.wanted > 0 then
    return "Pending Swap: " .. names(pending.wanted) .. " after combat"
  end
  return "Pending Swap: Equipment Slots are exchanged after combat"
end

-- Toast detail line (the title already says "Pending Swap").
local function detailText(pending)
  if #pending.stillEquipped > 0 then return names(pending.stillEquipped) .. " still equipped" end
  if #pending.wanted > 0 then return names(pending.wanted) .. " after combat" end
  return "Equipment Slots are exchanged after combat"
end

function UI.InitPendingNotice()
  local Style, C = UI.Style, UI.Style.COLOR
  notice = CreateFrame("Frame", "BetaCarrotPendingNotice", UIParent)
  notice:SetSize(380, 40)
  notice:SetPoint("TOP", UIParent, "TOP", 0, -170)
  notice:SetFrameStrata("HIGH")
  Style.Fill(notice, { C.bg[1], C.bg[2], C.bg[3], 0.92 })
  Style.Border(notice, { 0.353, 0.227, 0.110, 1 })

  notice.item = Style.ItemButton(notice, 26)
  notice.item:SetPoint("LEFT", 8, 0)
  notice.item:EnableMouse(false)
  notice.title = Style.Text(notice, "GameFontNormal", C.accentSoft)
  notice.title:SetPoint("TOPLEFT", notice.item, "TOPRIGHT", 10, 1)
  notice.title:SetText("Pending Swap")
  notice.detail = Style.Text(notice, "GameFontHighlightSmall", C.text)
  notice.detail:SetPoint("BOTTOMLEFT", notice.item, "BOTTOMRIGHT", 10, 0)
  notice.detail:SetPoint("RIGHT", -10, 0)
  notice.detail:SetJustifyH("LEFT")
  notice.detail:SetWordWrap(false)

  -- Indeterminate progress bar along the bottom edge: "waiting for combat to end".
  local track = Style.Rect(notice, C.line, "ARTWORK")
  track:SetPoint("BOTTOMLEFT", 1, 1); track:SetPoint("BOTTOMRIGHT", -1, 1); track:SetHeight(2)
  local bar = Style.Rect(notice, C.accent, "OVERLAY")
  bar:SetSize(70, 2)
  local elapsed = 0
  notice:SetScript("OnUpdate", function(self, dt)
    elapsed = (elapsed + dt) % 1.6
    local span = self:GetWidth() - 2 - 70
    local t = elapsed / 1.6
    local x = (t < 0.5 and t * 2 or (1 - t) * 2) * span
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", 1 + x, 1)
  end)
  notice:Hide()
end

function UI.RefreshPendingNotice()
  if not notice then return end
  local result = ns.App.result
  local pending = result and result.pending
  if pending then
    notice.detail:SetText(detailText(pending))
    notice.item:SetItem(pending.stillEquipped[1] or pending.wanted[1], "Interface\\Icons\\INV_Misc_QuestionMark")
    notice:Show()
  else
    notice:Hide()
  end
end
