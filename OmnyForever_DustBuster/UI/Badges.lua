-- DustBuster: the Badge of each item in the bags (bags 0-4, not the bank):
-- "DE", "V", "AH" or "?" in the bottom right corner of the item's icon:
-- where the stack count goes, which armor and weapons never have. (The top
-- holds EllesmereUI's item level, which reaches into the top right corner
-- (seen in game 2026-12-10), the bottom left its bind text and protect lock.)
--
-- EllesmereUIBags paints its slots through its public overlay API
-- (EUI_Bags.RegisterItemOverlayIcon); Blizzard's bags are hooked where they
-- update their items, best effort. As those buttons are secure, nothing is
-- kept on them: what each button shows is kept here, so a Badge can be
-- painted again when prices, skills or item data change.
local _, ns = ...

local Badges = {}
ns.Badges = Badges

local COLORS = ns.Style.VERDICT
local FIRST_BAG, LAST_BAG = 0, 4

-- [button] = { host, bag, slot, id, bound } of the item it shows (id nil:
-- none), and [button] = its Badge's text, made when first needed.
local shown = setmetatable({}, { __mode = "k" })
local texts = setmetatable({}, { __mode = "k" })

local function badgeText(host)
  local t = host:CreateFontString(nil, "OVERLAY")
  local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
  if not pcall(t.SetFont, t, font, 10, "OUTLINE") and t.SetFontObject then t:SetFontObject("NumberFontNormalSmall") end
  t:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -1, 2)
  return t
end

-- Shows or hides button `btn`'s Badge for the item it shows.
local function update(btn)
  local s = shown[btn]
  local badge
  if s and s.id then
    -- Guarded: this runs inside the bags' own updates, which an error must not break.
    local ok, a = pcall(ns.App.Appraise, s.id, s.bound)
    badge = ok and a and ns.Badge.For(a.result.verdict) or nil
  end
  local t = texts[btn]
  if badge and not t then
    t = badgeText(s.host)
    texts[btn] = t
  end
  if not t then return end
  if badge then
    local c = COLORS[badge.color]
    t:SetText(badge.text)
    t:SetTextColor(c[1], c[2], c[3])
    t:Show()
  else
    t:Hide()
  end
end

-- Button `btn` (its Badge goes on `host`) now shows bag slot (bag, slot)
-- with item `id` (nil: none or not a bag).
local function paint(btn, host, bag, slot, id, bound)
  local s = shown[btn] or {}
  local inBags = type(bag) == "number" and bag >= FIRST_BAG and bag <= LAST_BAG
  s.host, s.bag, s.slot = host, bag, slot
  s.id = inBags and type(id) == "number" and id or nil
  s.bound = bound
  shown[btn] = s
  update(btn)
end

-- Every Badge again (prices, skills or settings changed); with `id`, only
-- the buttons showing that item (its data arrived).
function Badges.Repaint(id)
  for btn, s in pairs(shown) do
    -- A hidden button is painted again by its bag when it shows.
    local okVisible, visible = pcall(btn.IsVisible, btn)
    if (not id or s.id == id) and (not okVisible or visible) then update(btn) end
  end
end

-- Blizzard's bags: a container frame's items, after the game updates them.
local function paintFrame(frame)
  local function one(btn)
    local okBag, bag = pcall(function() return btn.GetBagID and btn:GetBagID() or btn:GetParent():GetID() end)
    local slot = btn:GetID()
    if okBag then paint(btn, btn, bag, slot, ns.Game.Slot(bag, slot)) else paint(btn, btn) end
  end
  if frame.EnumerateValidItems then
    for _, btn in frame:EnumerateValidItems() do one(btn) end
  else
    for _, btn in ipairs(frame.Items or {}) do
      if btn:IsShown() then one(btn) end
    end
  end
end

local function hookBlizzard()
  if type(hooksecurefunc) ~= "function" then return false end
  local frames = { ContainerFrameCombinedBags }
  local i = 1
  while _G["ContainerFrame" .. i] do
    frames[#frames + 1] = _G["ContainerFrame" .. i]
    i = i + 1
  end
  local hooked = false
  for _, frame in ipairs(frames) do
    if frame.UpdateItems then
      hooksecurefunc(frame, "UpdateItems", paintFrame)
      hooked = true
    end
  end
  -- Older bags: one frame per bag, its buttons named after it.
  if not hooked and type(ContainerFrame_Update) == "function" then
    hooksecurefunc("ContainerFrame_Update", function(frame)
      local name, bag = frame:GetName(), frame:GetID()
      for n = 1, frame.size or 0 do
        local btn = name and _G[name .. "Item" .. n]
        if btn then paint(btn, btn, bag, btn:GetID(), ns.Game.Slot(bag, btn:GetID())) end
      end
    end)
    hooked = true
  end
  return hooked
end

-- EllesmereUIBags calls this for every slot it paints (data = { bag, slot,
-- info, itemLink }, valid during the call only); the Badge goes on the
-- overlay over the item's icon, as EllesmereUI asks.
local function hookEllesmere()
  if not (type(EUI_Bags) == "table" and type(EUI_Bags.RegisterItemOverlayIcon) == "function") then return false end
  EUI_Bags.RegisterItemOverlayIcon("DustBuster", function(btn, data)
    if type(data) ~= "table" then return end
    local id, bound = ns.Game.SlotInfo(data.info)
    paint(btn, btn._textOverlay or btn, data.bag, data.slot, id, bound)
  end)
  return true
end

-- Hooks the bags (at login, when every AddOn is loaded); which ones, for /dust debug.
function Badges.Hook()
  local ok1, blizzard = pcall(hookBlizzard)
  local ok2, ellesmere = pcall(hookEllesmere)
  Badges.hooked = { blizzard = ok1 and blizzard or false, ellesmere = ok2 and ellesmere or false }
  return Badges.hooked
end
