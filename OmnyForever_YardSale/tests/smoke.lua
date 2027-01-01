-- Smoke test: loads the Core and YardSale in TOC order against a stubbed WoW API
-- with bags, a vendor and its Buyback. Run from the Module folder: luajit tests/smoke.lua
local chat = {}
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
_G.print = function(...) chat[#chat + 1] = table.concat({ ... }, " ") end
_G.SlashCmdList = {}
local SECRET = {}
_G.issecretvalue = function(v) return rawequal(v, SECRET) end

-- Widgets ---------------------------------------------------------------------------

local widgets, Widget = {}, {}
local function newWidget(kind, parent, name)
  local w = { kind = kind, parent = parent, name = name, shown = true, scripts = {}, events = {} }
  widgets[#widgets + 1] = w
  return setmetatable(w, { __index = function(_, k)
    if Widget[k] then return Widget[k] end
    if type(k) == "string" and k:match("^%u") and k ~= "BuyoutModeCheckButton" then return function() end end
  end })
end
function Widget:RegisterEvent(event) self.events[event] = true end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:HookScript(name, fn)
  local old = self.scripts[name]
  self.scripts[name] = function(...) if old then old(...) end; fn(...) end
end
local function inside(w, root)
  repeat w = w.parent until w == nil or w == root
  return w == root
end
function Widget:Show()
  if self.shown then return end
  self.shown = true
  if not self:IsVisible() then return end
  for _, w in ipairs(widgets) do
    if w.scripts.OnShow and (w == self or inside(w, self)) and w:IsVisible() then w.scripts.OnShow(w) end
  end
end
function Widget:Hide()
  if not self.shown then return end
  self.shown = false
  if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Widget:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Widget:GetParent() return self.parent end
function Widget:IsShown() return self.shown end
function Widget:IsVisible() return self.shown and (self.parent == nil or self.parent:IsVisible()) end
function Widget:SetSize(w, h) self.sizeW, self.sizeH = w, h end
function Widget:SetHeight(h) self.sizeH = h end
function Widget:SetFrameLevel(n) self.level = n end
function Widget:SetText(text) self.text = text end
function Widget:GetText() return self.text end
function Widget:SetAlpha(a) self.alpha = a end
function Widget:SetTextColor(r) self.red = r end
function Widget:SetTexture(t) self.texture = t end
function Widget:SetPoint(...) self.point = { ... } end
function Widget:SetWidth(w) self.sizeW = w end
function Widget:GetPoint() if self.point then return unpack(self.point) end end
function Widget:GetBottom() return self.bottom end
function Widget:GetTop() return self.top end
function Widget:CreateTexture() return newWidget("Texture", self) end
function Widget:CreateFontString() return newWidget("FontString", self) end
_G.UIParent = newWidget("Frame")
_G.Minimap = newWidget("Frame")
_G.CreateFrame = function(kind, name, parent)
  local w = newWidget(kind, parent, name)
  if name then _G[name] = w end
  return w
end
_G.hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local old = t[name]
  t[name] = function(...) old(...); fn(...) end
end
_G.UISpecialFrames, _G.tinsert = {}, table.insert
local tooltip = {}
local tipHooks = {}
_G.GameTooltip = {
  CreateTexture = function() local t = newWidget("Texture"); t.ofTooltip = true; return t end,
  HookScript = function(_, name, f) tipHooks[name] = f end,
  SetOwner = function() tooltip = {} end, AddLine = function(_, text) tooltip[#tooltip + 1] = text end,
  SetBagItem = function(_, bag, slot) tooltip[#tooltip + 1] = "bag " .. bag .. "/" .. slot end,
  SetHyperlink = function(_, l) tooltip[#tooltip + 1] = l end,
  AddDoubleLine = function(_, a, b) tooltip[#tooltip + 1] = a .. " | " .. b end,
  Show = function() end, Hide = function() tooltip = {} end,
  NumLines = function() return #tooltip end, GetWidth = function() return 240 end,
}
local timers = {}
_G.C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
local function runTimers()
  local due = timers
  timers = {}
  for _, f in ipairs(due) do f() end
end
_G.C_AddOns = {
  GetNumAddOns = function() return 0 end,
  GetAddOnInfo = function() end, IsAddOnLoaded = function() end, GetAddOnDependencies = function() end,
}
local function fireEvent(event)
  for _, f in ipairs(widgets) do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event) end end
end

-- The game: bags, a vendor with its Buyback, what is worn -------------------------------------

-- [id] = { name, quality, vendor copper, class, bind type }
local ITEMS = {
  [1] = { "Wolf Fang", 1, 50, 15, 0 }, [2] = { "Green Belt", 2, 900, 4, 2 }, [3] = { "Bound Helm", 2, 700, 4, 1 },
  [4] = { "Blue Sword", 3, 5000, 2, 1 }, [5] = { "Dear Cloak", 2, 400, 4, 2 }, [6] = { "Old Shield", 2, 600, 4, 1 },
  [7] = { "Bank Boots", 2, 300, 4, 1 }, [8] = { "Quest Rock", 1, 0, 12, 4 }, [9] = { "Set Ring", 2, 250, 4, 1 },
  [10] = { "Torn Scrap", 0, 7, 15, 0 }, [11] = { "Mining Pick", 1, 2, 2, 0, "INVTYPE_WEAPONMAINHAND", 14 },
  [14] = { "Sphere Shard", 3, 1000, 12, 0 }, [15] = { "Torn Letter", 0, 9, 15, 0 }, [16] = { "Odd Rock", 0, 9, 15, 0 },
  [12] = { "Plain Boots", 1, 80, 4, 2 }, [13] = { "White Shirt", 1, 5, 4, 0, "INVTYPE_BODY", 0 },
}
local function link(id) return "|Hitem:" .. id .. "::::|h[" .. ITEMS[id][1] .. "]|h" end
local bags, buyback, worn, used = {}, {}, {}, {}
for bag = 0, 4 do bags[bag] = {} end
local open, drop, combat, cursor = false, 0, false, false
local slow -- the server's answers that are still on their way, nil: it answers at once
local function put(bag, slot, id, more)
  local info = { itemID = id, hyperlink = link(id), stackCount = 1, isBound = ITEMS[id][5] == 1, isLocked = false,
    quality = ITEMS[id][2], hasNoValue = ITEMS[id][3] == 0 }
  for k, v in pairs(more or {}) do info[k] = v end
  bags[bag][slot] = info
end
local function count()
  local n = 0
  for _, b in pairs(bags) do for _ in pairs(b) do n = n + 1 end end
  return n
end
_G.Enum = { PlayerInteractionType = { Merchant = 5 } }
_G.C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function(t) return t == 5 and open end }
_G.C_Container = {
  GetContainerNumSlots = function(bag) return bags[bag] and 16 or 0 end,
  GetContainerItemInfo = function(bag, slot) return bags[bag] and bags[bag][slot] end,
  GetContainerItemEquipmentSetInfo = function(bag, slot) return bags[bag][slot].inSet or false end,
  GetContainerItemQuestInfo = function(bag, slot) return bags[bag][slot].quest or { isQuestItem = false, isActive = false } end,
  GetContainerItemPurchaseInfo = function(bag, slot) return bags[bag][slot].bought end,
  UseContainerItem = function(bag, slot)
    local info = bags[bag][slot]
    if not open then used[#used + 1] = info.itemID return end
    if drop > 0 then drop = drop - 1 return end -- the server drops the sale
    local function taken()
      table.insert(buyback, info)
      if #buyback > 12 then table.remove(buyback, 1) end
      bags[bag][slot] = nil
    end
    if slow then info.isLocked = true; slow[#slow + 1] = taken else taken() end
  end,
}
_G.C_Item = {
  GetItemInfo = function(item)
    local id = tonumber(item) or tonumber(item:match("item:(%d+)"))
    local d = ITEMS[id]
    if d then return d[1], link(id), d[2], 1, 1, "", "", 1, "", 1, d[3], d[4], 0, d[5] end
  end,
  GetItemInfoInstant = function(id) return id, "", "", ITEMS[id][6] or "INVTYPE_WAIST", 1, ITEMS[id][4], ITEMS[id][7] or 1 end,
  GetItemIconByID = function(id) return id end,
}
_G.GetInventoryItemID = function(_, slot) return worn[slot] end
_G.UnitName = function() return "Barric", "Copperbeard" end
_G.InCombatLockdown = function() return combat end
_G.CursorHasItem = function() return cursor end
local targeting, repairing = false, false
_G.SpellIsTargeting = function() return targeting end
_G.InRepairMode = function() return repairing end
_G.GetBuybackItemLink = function(i) return buyback[i] and buyback[i].hyperlink end
_G.BuybackItem = function() end
local best = {}
_G.OmnyForever_DustBuster = { VendorIsBest = function(id) return best[id] == true end }
local overlay
_G.EUI_Bags = {
  RegisterItemOverlayIcon = function(_, fn) overlay = fn end,
  IsItemProtected = function(id) return id == EUI_Bags.locked end,
  PinnedItems = function() end, IsItemPinned = function() end,
}

local widget, refreshed = {}, 0
_G.Baganator = { API = {
  RegisterCornerWidget = function(_, _, update, init) widget.update, widget.init = update, init end,
  RequestItemButtonsRefresh = function() refreshed = refreshed + 1 end,
} }

local function loadAddOn(dir, addonName)
  local ns = {}
  for line in io.lines(dir .. addonName .. ".toc") do
    if line:match("%.lua%s*$") then
      assert(loadfile(dir .. (line:gsub("\\", "/"):gsub("%s+$", ""))))(addonName, ns)
    end
  end
  return ns
end
local function check(cond, msg) if not cond then error(msg, 2) end; io.write("  ok   ", msg, "\n") end
local function visibleText(text)
  for _, w in ipairs(widgets) do
    if w.kind == "FontString" and w:IsVisible() and type(w.text) == "string" and w.text:find(text, 1, true) then return w end
  end
end
local function chatHas(text)
  for _, l in ipairs(chat) do if l:find(text, 1, true) then return true end end
end


local function settle(n) for _ = 1, n or 80 do runTimers() end end
local function button()
  for _, w in ipairs(widgets) do if w.kind == "Button" and w.parent == MerchantFrame then return w end end
end
local clock = 0
_G.GetTime = function() return clock end
-- soon: right after the last one; else long enough for Buyback to be forgotten.
local function visit(soon) if not soon then clock = clock + 3600 end; open = true; fireEvent("MERCHANT_SHOW") end
local function leave() open = false; fireEvent("MERCHANT_CLOSED"); settle(3) end
local function press() button().scripts.OnClick(button(), "LeftButton"); settle() end

put(0, 1, 6) -- bound gear from before YardSale: may be a second set
put(0, 2, 1, { stackCount = 5 })
put(0, 3, 8)
worn[1] = 5
loadAddOn("../OmnyForever/", "OmnyForever")
OmnyForever.ShowDebugWindow = function(_, text) for l in text:gmatch("[^\n]+") do _G.print(l) end end
local ns = loadAddOn("", "OmnyForever_YardSale")
fireEvent("BAG_UPDATE_DELAYED")
fireEvent("PLAYER_LOGIN")
bags, _G.emptyBags = { [0] = {} }, bags
fireEvent("PLAYER_EQUIPMENT_CHANGED")
check(YardSaleDB.worn["Barric Copperbeard"] == nil, "the bags are not loaded yet: what is worn is not decided")
bags = _G.emptyBags
fireEvent("PLAYER_ENTERING_WORLD")
settle(3)
local db = YardSaleDB
check(not db.auto and next(db.rarity) == nil, "a new account: nothing sells by itself, every rarity is off")
check(db.worn["Barric Copperbeard"][6] and db.worn["Barric Copperbeard"][5], "bound gear in the bags and what is worn count as worn")
visit()
check(#chat == 0, "no vendor window yet: no error")
leave()
_G.MerchantFrame = newWidget("Frame")
local currencies = {}
_G.C_MerchantFrame = _G.C_MerchantFrame or {}
C_MerchantFrame.GetMerchantCurrencies = function() return currencies end

-- Marks in the bags ----------------------------------------------------------------------------

local slotButton = newWidget("Button")
overlay(slotButton, { bag = 0, slot = 2 })
check(slotButton.scripts.OnMouseUp == nil, "the bags' buttons are not listened to")
ns.App.CycleMark(1)
check(db.marks[1] == "sell" and visibleText("SELL"), "marked Sell: shown in the bags")
local corner = widget.init(newWidget("Button"))
check(widget.update(corner, { itemID = 1 }) == true and corner.text == "SELL" and refreshed > 0, "and in Baganator, which is told to repaint")
check(widget.update(corner, { itemID = 2 }) == false, "an item without a Mark shows nothing there")
ns.App.CycleMark(1)
check(db.marks[1] == "keep" and visibleText("KEEP"), "again: Keep")
ns.App.CycleMark(1)
check(db.marks[1] == nil and not visibleText("KEEP"), "again: no Mark")
ns.App.CycleMark(1)

-- The button -------------------------------------------------------------------------------------

visit()
settle()
check(count() == 3 and visibleText("Sell 1 item"), "a vendor opens: nothing sold, the button says 1 item")
check(button().point[1] == "BOTTOMLEFT" and button().point[3] == "BOTTOMLEFT" and button().point[5] >= 7 and button().point[5] + button().sizeH <= 24, "it stands in the window, left of the money, clear of the borders")
currencies = { 1 }; ns.App.Refresh()
check(button().point[3] == "BOTTOMRIGHT" and button().point[5] == -34, "a vendor with other currencies: below the window")
currencies = {}; ns.App.Refresh()
check(button().point[3] == "BOTTOMLEFT", "and back")
settle()
ns.App.Refresh()
local footer = newWidget("Frame", MerchantFrame)
_G.EUI_MerchantListFunds = newWidget("Frame", footer)
for _, name in ipairs({ "MerchantRepairItemButton", "MerchantRepairAllButton", "MerchantSellAllJunkButton", "MerchantBuyBackItem" }) do
  _G[name] = newWidget("Frame", footer)
end
settle()
local function squareAt(x) local b = button(); return b.point[2] == footer and b.point[4] == x and b.sizeW == 30 and b.sizeH == 30 end
check(squareAt(146) and not visibleText("Sell 1 item") and button().count:IsVisible() and button().count.text == 1,
  "EllesmereUI's footer, built after the button: a square with the count, after Buyback")
button().scripts.OnEnter(button())
check(table.concat(tooltip, "\n"):find("Sell 1 item", 1, true) ~= nil, "its tooltip says what a press does")
button().scripts.OnLeave(button())
currencies = { 1 }; ns.App.Refresh()
check(squareAt(146), "also at a vendor with other currencies")
currencies = {}
MerchantBuyBackItem:Hide(); ns.App.Refresh()
check(squareAt(105), "no Buyback square: it moves up")
MerchantBuyBackItem:Show(); _G.MerchantGuildBankRepairButton = newWidget("Frame", footer); ns.App.Refresh()
check(button().point[3] == "BOTTOMRIGHT" and button().sizeW == 150 and visibleText("Sell 1 item"), "no room left in the footer: below the window")
footer:Hide(); ns.App.Refresh()
check(button().point[3] == "BOTTOMLEFT" and button().sizeH == 15 and visibleText("Sell 1 item") and not button().count:IsVisible(), "EllesmereUI's footer hidden: back in the strip")
_G.EUI_MerchantListFunds = nil
button().scripts.OnEnter(button())
check(table.concat(tooltip, "\n"):find("Wolf Fang x5  |cff999999marked|r | 2s 50c\n \nTotal | 2s 50c\nThe vendor", 1, true) ~= nil,
  "its tooltip names it, why, and the price of the stack, with the total below")
local function sumLine() for _, w in ipairs(widgets) do if w.sizeW == 220 and w.sizeH == 1 and w:IsVisible() then return w end end end
check(sumLine() == nil, "no text of the tooltip to hang it on: no line, no error")
_G.GameTooltipTextLeft3 = newWidget("FontString")
button().scripts.OnEnter(button())
check(sumLine() and sumLine().point[2] == GameTooltipTextLeft3 and tooltip[3] == " " and tooltip[4]:find("Total") and sumLine().ofTooltip,
  "a line in the empty row above the total, part of the tooltip")
tipHooks.OnTooltipCleared()
check(not sumLine(), "another AddOn fills the tooltip: the line goes")
button().scripts.OnEnter(button())
button().scripts.OnLeave(button())
check(not sumLine(), "the mouse leaves: the line goes")
drop = 1
press()
check(not bags[0][2] and count() == 2 and chatHas("sold 1 item for 2s 50c."), "a press sells it, though the server dropped the first try")
fireEvent("BAG_UPDATE_DELAYED")
settle(2)
check(visibleText("Nothing to sell"), "then nothing is left")
press()
check(count() == 2, "a press with nothing to sell: nothing")
leave()

-- Bought back
put(0, 2, 1)
_G.BuybackItem(1)
check(db.marks[1] == "keep" and chatHas("because you bought it back"), "bought back: marked Keep")

-- DustBuster's Verdict -------------------------------------------------------------------------------

best = { [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [9] = true }
put(1, 1, 2)                       -- for sale
put(1, 2, 3)                       -- for sale
put(1, 3, 4)                       -- blue
put(1, 4, 5)                       -- worn before
put(1, 5, 2, { isBound = true })   -- binds when equipped and is bound: worn
put(1, 6, 9, { inSet = true })
put(1, 7, 3, { bought = { refundSeconds = 100 } })
put(1, 8, 3, { isBound = SECRET })
visit()
settle()
check(visibleText("Nothing to sell"), "every rarity off: none of it")
ns.App.SetRarity(2, true)
check(visibleText("Sell 1 item"), "on: the bound helm, the green belt is not bound yet")
ns.App.SetBoe(true)
check(visibleText("Sell 2 items"), "unbound gear on: the green belt and the bound helm, not blue, worn, set, refundable or unknown")
EUI_Bags.locked = 3
ns.App.Refresh()
check(visibleText("Sell 1 item"), "not what EllesmereUI protects")
EUI_Bags.locked = nil
_G.OmnyForever_BetaCarrot = { SituationsOf = function(id) if id == 3 then return { "Mounted" }, false end end }
ns.App.Mark(3, "sell")
check(visibleText("Sell 1 item"), "nor what BetaCarrot needs, also marked Sell")
OmnyForever_BetaCarrot.SituationsOf = function() error("broken") end
ns.App.Refresh()
check(visibleText("Nothing to sell"), "BetaCarrot cannot say: everything stays")
_G.OmnyForever_BetaCarrot = nil
ns.App.Mark(3, nil)
ns.App.SetRarity(3, true)
check(visibleText("Sell 3 items"), "blue on: the sword too")
ns.App.SetRarity(2, false)
check(visibleText("Sell 1 item"), "green off: only the sword")
ns.App.SetRarity(3, false)
best[11], best[12], best[13] = true, true, true
for i, id in ipairs({ 10, 11, 12, 13 }) do put(3, i, id) end
ns.App.SetRarity(0, true)
check(visibleText("Sell 1 item") and ns.App.ForSale()[1].id == 10, "grey on: the scrap")
ns.App.SetRarity(0, false)
ns.App.SetRarity(1, true)
check(visibleText("Sell 1 item") and ns.App.ForSale()[1].id == 12, "white on: the boots, no tool, no shirt")
ns.App.SetRarity(1, false)
bags[3] = {}
ns.App.SetRarity(2, true)
leave()

-- Bound gear taken out of the bank
fireEvent("BANKFRAME_OPENED")
put(1, 9, 7)
best[7] = true
fireEvent("BANKFRAME_CLOSED")
check(db.worn["Barric Copperbeard"][7], "bound gear out of the bank is not loot")

-- By itself, ten at a time -----------------------------------------------------------------------------

for slot = 1, 16 do put(2, slot, 2) end -- 16 more belts: 18 for sale
ns.App.Set("auto", true)
buyback = {}
local before = count()
visit()
for _ = 1, 5 do fireEvent("BAG_UPDATE_DELAYED") end
check(count() == before, "it waits for the bags to rest: others sell first")
settle()
check(before - count() == 10 and #buyback == 10, "a vendor opens: ten sold, all in Buyback")
check(chatHas("8 more to sell"), "chat says how many are left")
settle()
check(before - count() == 10, "and it stops there")
check(visibleText("Continue: 8 items"), "the button continues at the same visit")
press()
check(before - count() == 18, "the next press sells the rest")
leave()
for slot = 1, 16 do put(2, slot, 2) end
before, chat = count(), {}
visit()
settle()
check(before - count() == 10, "another time: ten again")
leave()
visit(true)
settle()
check(before - count() == 10 and visibleText("Continue: 6 items") and chatHas("would push the last ones out of Buyback"),
  "closed and opened again: nothing by itself, they could not all be bought back")
press()
check(before - count() == 16, "but a press does")
leave()
put(2, 1, 2)
before = count()
visit()
runTimers(); runTimers()
_G.BuybackItem(1)
check(db.marks[2] == "keep", "bought back while the Batch still runs: marked Keep")
db.marks[2] = nil
settle()
leave()
ns.App.Set("auto", false)
put(2, 1, 2)
visit()
check(visibleText("Sell 1 item"), "a new visit starts again with Sell")
bags[2][1] = nil
leave()
ns.App.Set("auto", true)

-- It stops
for slot = 1, 5 do put(2, slot, 2) end
before = count()
visit()
runTimers() -- the wait is over: the first is sold
open = false
fireEvent("MERCHANT_CLOSED")
settle()
check(before - count() < 5 and #used == 0, "the vendor closes: it stops, nothing is used or worn by mistake")
local kept = {}
for b = 0, 4 do kept[b], bags[b] = bags[b], {} end
for slot = 1, 8 do put(2, slot, 2) end
slow, chat = {}, {}
visit()
runTimers(); runTimers() -- two are on their way
check(#slow == 2, "the server takes its time: two sales are under way")
open = false
fireEvent("MERCHANT_CLOSED")
runTimers()
check(#chat == 0, "the vendor closes: no word before the server has answered")
for _, taken in ipairs(slow) do taken() end
slow = nil
settle()
check(#chat == 1 and chatHas("sold 2 items for 18s. Stopped: the vendor was closed. 6 items still to sell."), "what arrives late counts as sold")
slow, chat = {}, {}
visit()
runTimers()
leave()
for _, info in pairs(bags[2]) do info.isLocked = false end -- the server refused it
slow = nil
settle()
check(#chat == 1 and chatHas("Stopped: the vendor was closed. 6 items still to sell.") and not chatHas("sold"), "no answer: after a while it says nothing was sold")
for b = 0, 4 do bags[b] = kept[b] end
visit()
runTimers()
open = false -- gone, and the game has not said so yet
settle()
check(#used == 0, "the vendor gone without an event: nothing used either")
fireEvent("MERCHANT_CLOSED")
visit()
runTimers()
combat = true
settle()
check(chatHas("you are in combat"), "combat stops it")
combat = false
leave()
for slot = 1, 5 do put(2, slot, 2) end
cursor = true
before = count()
visit()
settle()
check(count() == before, "an item on the cursor: nothing is sold")
cursor = false
leave()
targeting = true
visit()
settle()
check(count() == before, "a spell waits for its target: nothing is sold")
targeting, repairing = false, true
press()
check(count() == before, "nor with the repair hammer")
repairing = false
leave()
visit()
runTimers() -- the first is sold
targeting, chat = true, {}
before = count()
settle()
check(count() == before and chatHas("your cursor holds"), "a spell started in the middle of a Batch stops it, and chat says so")
targeting = false
leave()
drop = 1000
before = count()
chat = {}
visit()
settle(200)
check(count() == before and chatHas("could not be sold"), "the vendor takes nothing: it gives up and says so")
drop = 0
leave()
MerchantFrame.selectedTab = 2
visit()
settle()
check(count() == before, "the Buyback page is open: it does not start by itself")
MerchantFrame.selectedTab = 1
fireEvent("BAG_UPDATE_DELAYED")
settle()
check(count() == before, "nor later in this visit, with the next change in the bags")
leave()

-- Worn gear marked Sell, as by another character: only the button sells it.
put(4, 1, 6)
db.marks[6] = "sell"
bags[2] = {}
visit()
settle()
check(bags[4][1] and visibleText("Sell 2 items") , "worn here and marked Sell: it does not go by itself")
press()
check(not bags[4][1] and not bags[0][1], "but with a press")
put(0, 1, 6)
db.marks[6] = nil
leave()

-- The tab and commands --------------------------------------------------------------------------------------

chat = {}
SlashCmdList.OMNYYARDSALE("sell " .. link(4))
check(db.marks[4] == "sell" and chatHas("Blue Sword: sell"), "/yard sell with a link")
SlashCmdList.OMNYYARDSALE("keep 2")
SlashCmdList.OMNYYARDSALE("clear 1")
check(db.marks[2] == "keep" and db.marks[1] == nil, "/yard keep and clear with an ID")
SlashCmdList.OMNYYARDSALE("sell")
check(chatHas("/yard debug"), "without an item: the help")
SlashCmdList.OMNYYARDSALE("debug")
check(chatHas("Blue Sword: SELL (mark)") and chatHas("Green Belt: stays (keep)") and chatHas("Bank Boots: stays (worn)"),
  "/yard debug: each item and why")
SlashCmdList.OMNYYARDSALE("")
check(OmnyForeverHub:IsShown() and visibleText("Without a mark: green armor and weapons") and visibleText("in your bags would go now"),
  "/yard opens the tab: the rule and what would go now")
local function cellOf(id)
  for _, w in ipairs(widgets) do if w.item and w.item.id == id and w:IsVisible() then return w end end
end
check(cellOf(4) and cellOf(2), "the bags are in it")
cellOf(4).scripts.OnEnter(cellOf(4))
check(visibleText("Blue Sword: goes to the vendor. You marked it Sell."), "an item says why it goes")
check(tooltip[1] == "bag 1/3" and tooltip[2] == "YardSale: goes to the vendor. You marked it Sell.", "the game's tooltip of that very item, with the reason below")
cellOf(4).scripts.OnLeave(cellOf(4))
check(#tooltip == 0 and visibleText("Point at an item"), "the mouse leaves: both gone")
cellOf(4).scripts.OnEnter(cellOf(4))
cellOf(4).scripts.OnClick(cellOf(4))
check(db.marks[4] == "keep" and visibleText("Blue Sword: stays. You marked it Keep."), "a click marks it, and the line follows")
ns.App.Mark(4, "sell")
put(3, 1, 12, { stackCount = 3 })
put(3, 2, 12, { stackCount = 2 })
ns.App.Refresh()
local stacks = 0
for _, w in ipairs(widgets) do if w.item and w.item.id == 12 and w:IsVisible() then stacks = stacks + 1 end end
check(stacks == 1 and cellOf(12).count.text == 5, "a split stack is one item with the sum")
bags[3] = {}
ns.App.Refresh()
check(cellOf(7).mark.text == "WORN" and cellOf(9).mark.text == "SET", "what it keeps by itself says so on the icon")
check(cellOf(4).icon.alpha == 1 and cellOf(7).icon.alpha < 1 and cellOf(2).icon.alpha < 1, "what stays is greyed, what goes is not")

do -- The menu of an item, and a click, where the game keeps the item anyway
  local root
  _G.MenuUtil = { CreateContextMenu = function(owner, build)
    root = { entries = {} }
    function root:CreateTitle(text) self.title = text end
    function root:CreateRadio(text, isOn, set)
      local e = { text = text, isOn = isOn, set = set, on = true }
      function e:SetEnabled(on) self.on = on end
      self.entries[#self.entries + 1] = e
      return e
    end
    build(owner, root)
  end }
  local function ticked() for i, e in ipairs(root.entries) do if e.isOn() then return i end end end
  cellOf(4).scripts.OnClick(cellOf(4), "RightButton")
  check(root.title == "Blue Sword" and root.entries[1].text == "Sell" and root.entries[1].on and ticked() == 1, "a right-click opens the menu, its mark ticked")
  check(db.marks[4] == "sell", "and marks nothing")
  root.entries[3].set()
  check(db.marks[4] == nil and ticked() == 3, "No mark takes it away")
  root.entries[1].set()
  db.marks[9] = "sell"
  ns.App.Refresh()
  cellOf(9).scripts.OnClick(cellOf(9), "RightButton")
  check(root.entries[1].text == "Sell (in an equipment set)" and root.entries[1].on == false and ticked() == 1, "in a set: Sell is greyed out and says why")
  root.entries[3].set()
  cellOf(9).scripts.OnClick(cellOf(9), "LeftButton")
  check(db.marks[9] == "keep", "a click there leaves Sell out")
  cellOf(9).scripts.OnClick(cellOf(9), "LeftButton")
  check(db.marks[9] == nil and cellOf(9).mark.text == "SET", "and the next one takes Keep away")
  _G.MenuUtil = nil
  cellOf(4).scripts.OnClick(cellOf(4), "RightButton")
  check(db.marks[4] == "sell", "without the game's menu a right-click does nothing")
end

-- Quest items
ns.App.SetRarity(0, true)
put(3, 1, 14)
put(3, 2, 15, { quest = { isQuestItem = false, questID = 77, isActive = false } }) -- starts a quest
put(3, 3, 16, { quest = { isQuestItem = SECRET } })
put(3, 4, 10)
ns.App.Refresh()
check(cellOf(14).mark.text == "QUEST" and cellOf(15).mark.text == "QUEST" and cellOf(16).mark.text == "QUEST" and cellOf(10).mark.text == "AUTO",
  "quest items stay and say so: by class, starting a quest, or when the client hides it")
ns.App.Mark(14, "sell")
check(cellOf(14).mark.text == "SELL" and cellOf(14).icon.alpha == 1, "marked Sell it goes")
ns.App.Mark(14, nil)
ns.App.SetRarity(0, false)
bags[3] = {}
ns.App.Refresh()
visibleText("Marked Sell (1)").parent.scripts.OnClick()
check(cellOf(4) and not cellOf(2) and not cellOf(7), "Marked Sell: only what is marked Sell")
visibleText("Marked Keep (").parent.scripts.OnClick()
check(cellOf(2) and not cellOf(4), "Marked Keep: only what is marked Keep")
cellOf(2).scripts.OnEnter(cellOf(2))
check(tooltip[1] == "item:2", "a marked item has its tooltip too, in the bags or not")
cellOf(2).scripts.OnLeave(cellOf(2))
do -- A double click changes one item, not the one that would move up.
  db.marks[4] = "keep"
  ns.App.Refresh()
  local at = cellOf(4)
  at.scripts.OnClick(at)
  check(db.marks[4] == nil and cellOf(4) == at and not at.mark.shown and visibleText("Marked Keep (1)"), "its Keep taken away: it stays in the list, without the sign")
  at.scripts.OnClick(at)
  check(db.marks[4] == "sell" and db.marks[2] == "keep", "the second click is for the same item")
  visibleText("Marked Keep (").parent.scripts.OnClick()
  check(not cellOf(4) and cellOf(2), "the tab chosen anew: it is gone")
end
visibleText("In your bags").parent.scripts.OnClick()
local function across(id) return cellOf(id).point[2] end
check(visibleText("No selling price (1)") and cellOf(8), "no selling price: a section of its own below the rest")
check(visibleText("Armor, weapons and grey (") and visibleText("Everything else ("), "two columns, each with its heading")
check(across(4) < 480 and across(7) < 480 and across(8) > 480, "gear on the left, also worn; the rest on the right")
cellOf(8).scripts.OnEnter(cellOf(8))
check(visibleText("Quest Rock: stays. It has no selling price."), "it says why")
cellOf(8).scripts.OnLeave(cellOf(8))
cellOf(8).scripts.OnClick(cellOf(8))
check(db.marks[8] == nil, "a click marks nothing there")
local rock
for slot, info in pairs(bags[0]) do if info.itemID == 8 then rock = slot end end
bags[0][rock] = nil
ns.App.Refresh()
check(not visibleText("No selling price") and cellOf(4), "none left: the section goes")
visibleText("Marked Keep (").parent.scripts.OnClick()
-- At the smallest page nothing in the rarities' row may run into the switches
-- (6 units a letter is more than the game's small font needs on average).
local hint = visibleText("Grey: all.")
check(16 + #hint.text * 6 < OmnyForever.PAGE_W - 16 - 4 - 5 * 65 - 60, "the rarities' hint ends before the switches")
visibleText("Legendary").parent.scripts.OnClick()
check(db.rarity[5] and visibleText("green and legendary"), "a click on a rarity switches it")
visibleText("Legendary").parent.scripts.OnClick()
check(not db.rarity[5], "and off again")
check(OmnyForever.Modules()[1].status() == "Sells when a vendor opens", "the Hub's status")
for id = 100, 260 do ITEMS[id] = { "Thing " .. id, 1, 1, 15, 0 }; db.marks[id] = "keep" end
ns.App.Refresh()
check(visibleText("KEEP") and cellOf(2) and not cellOf(260), "more marks than fit: the first ones")
OmnyForever.Modules()[1].wheel = visibleText("What goes to the vendor?").parent.parent
for _ = 1, 20 do OmnyForever.Modules()[1].wheel.scripts.OnMouseWheel(nil, -1) end
check(cellOf(260) and not cellOf(2), "the wheel scrolls to the last")
visibleText("In your bags").parent.scripts.OnClick()

-- Another AddOn that sells by itself ------------------------------------------------------------------

local function pick(label)
  for _, w in ipairs(widgets) do if w.kind == "FontString" and w.text == label and w:IsVisible() then return w.parent.scripts.OnClick() end end
  error("no button " .. label)
end
local WARN = "Which one should sell when a vendor opens?"
check(not visibleText("Choose..."), "nobody else sells: no warning")
_G.EUI_MerchantHandler, _G.EllesmereUIDB = {}, {}
ns.App.SetRarity(0, true)
put(3, 1, 10)
best[2], db.marks[2] = true, nil
before = count()
visit()
settle()
check(count() == before and visibleText(WARN) and visibleText("EllesmereUI sells"), "EllesmereUI sells too: YardSale waits and asks")
check(visibleText("Choose...") and visibleText("EllesmereUI sells by itself too."), "the tab says so as well")
press()
check(count() < before, "the button sells all the same")
put(3, 1, 10)
pick("YardSale sells")
settle()
check(EllesmereUIDB.autoSellJunk == false and not visibleText(WARN) and not bags[3][1], "YardSale chosen: EllesmereUI's is off, and it sells at once")
leave()
put(3, 1, 10)
visit()
settle()
check(not visibleText(WARN) and not bags[3][1], "the next vendor: no question, it sells")
leave()
EllesmereUIDB.autoSellJunk = nil
put(3, 1, 10)
visit()
pick("EllesmereUI sells")
settle()
check(not db.auto and EllesmereUIDB.autoSellJunk == nil and bags[3][1], "EllesmereUI chosen: YardSale sells only on the button")
leave()
db.marks[10] = "keep"
ns.App.Refresh()
cellOf(10).scripts.OnEnter(cellOf(10))
check(visibleText("You marked it Keep. But EllesmereUI's Auto Sell Junk may sell it."), "a grey item marked Keep: a word about EllesmereUI")
cellOf(10).scripts.OnLeave(cellOf(10))
db.marks[10] = nil
EllesmereUIDB.autoSellJunk = false
_G.DejunkApi = {}
ns.App.SetAuto(true)
check(visibleText(WARN) and visibleText("Dejunk sells"), "switching it on beside Dejunk asks at once")
chat = {}
pick("YardSale sells")
check(db.agreed.dejunk and chatHas("switch off selling by itself in Dejunk") and bags[3][1], "what it cannot switch off it says, and it sells nothing without a vendor")
visit()
settle()
check(not visibleText(WARN) and not bags[3][1], "and does not ask again")
leave()
_G.DejunkApi, _G.EUI_MerchantHandler, _G.EllesmereUIDB = nil, nil, nil
ns.App.SetRarity(0, false)
bags[3] = {}
put(1, 3, 4) -- the marked sword again
-- The legend fits under the smallest page (6 units a letter, as above).
local legend = visibleText("marked   "):GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
check(#legend * 6 < OmnyForever.PAGE_W - 32, "the legend fits")
-- What shows in the bags
bags[3] = {}
put(3, 1, 2)
db.marks[2], db.marks[14] = nil, nil
ns.App.SetRarity(2, true)
local onBelt = { itemID = 2, itemLocation = { bagID = 3, slotIndex = 1 } }
local shelf = newWidget("Button")
overlay(shelf, { bag = 3, slot = 1 })
local function onShelf() for _, w in ipairs(widgets) do if w.parent == shelf and w.kind == "FontString" and w.shown then return w.text end end end
check(widget.update(corner, onBelt) == false and not onShelf(), "the bags show only Marks at first")
do -- the switch for unbound gear, its label at its left
  local boe
  for _, w in ipairs(widgets) do if w.kind == "Button" and w.sizeW == 30 and w.point and w.point[1] == "TOPRIGHT" then boe = w end end
  local before = db.boe
  boe.scripts.OnClick(boe)
  check(visibleText("isn't bound yet (BoE)") and db.boe == not before, "a click on the switch for unbound gear changes it")
  boe.scripts.OnEnter(boe)
  check(tooltip[2]:find("soulbound"), "pointing at it says what it is for")
  boe.scripts.OnLeave(boe)
  boe.scripts.OnClick(boe)
end
pick("All signs")
check(widget.update(corner, onBelt) and corner.text == "AUTO" and onShelf() == "AUTO", "All signs: AUTO as well")
ns.App.SetRarity(2, false)
check(widget.update(corner, onBelt) == false and not onShelf(), "its rarity off: gone at once")
db.marks[2] = "keep"
pick("Off")
check(widget.update(corner, onBelt) == false and not onShelf(), "Off: nothing, a Mark neither")
pick("Marks")
check(widget.update(corner, onBelt) and corner.text == "KEEP" and onShelf() == "KEEP", "Marks: back again")
check(widget.update(corner, { itemID = 2 }) and corner.text == "KEEP", "a Mark also where the item is not in the bags")

-- Sorting
bags[3] = {}
put(3, 1, 2); put(3, 2, 12); put(3, 3, 4)
db.marks[2], db.marks[4], db.marks[12] = nil, "keep", nil
ns.App.SetRarity(2, true)
visibleText("In your bags").parent.scripts.OnClick()
local function before2(a, b)
  a, b = cellOf(a).point, cellOf(b).point
  return -a[3] < -b[3] or a[3] == b[3] and a[2] < b[2]
end
check(before2(4, 2) and before2(2, 12), "sorted by rarity at first")
pick("Mark")
check(db.sort == "mark" and before2(2, 4) and before2(4, 12), "by mark: what goes, Keep, the rest")
cellOf(12).scripts.OnClick(cellOf(12))
check(db.marks[12] == "sell" and before2(4, 12), "a click on an item does not move it away from the mouse")
pick("Mark")
check(before2(12, 2), "the next click on Mark does")
pick("Name")
check(before2(4, 2) and before2(2, 12), "by name")
pick("Worth")
check(before2(4, 2) and before2(2, 12), "by worth")
pick("Rarity")
db.marks[12], db.marks[4] = nil, "sell"
bags[3] = {}

-- Full bags at the smallest page and at a large one: scrolling reaches every item,
-- none lies outside the grid or over another.
for slot = 1, 16 do for bag = 2, 4 do
  local id = 300 + bag * 20 + slot
  ITEMS[id] = { "Full " .. id, 2, bag == 4 and 0 or 9, bag == 2 and 4 or 15, 0 }
  put(bag, slot, id)
end end
local page = visibleText("What goes to the vendor?").parent.parent
ns.App.Refresh()
for _, size in ipairs({ { 838, 489 }, { 1500, 700 }, { 620, 420 } }) do
  page.OmnyResize(size[1], size[2])
  for _ = 1, 40 do page.scripts.OnMouseWheel(nil, 1) end
  local seen, clean, right = {}, true, 0
  for _ = 1, 40 do
    local at = {}
    for _, w in ipairs(widgets) do if w.item and w:IsVisible() then
      seen[w.item.id] = true
      local x, y = w.point[2], -w.point[3]
      right = math.max(right, x + 40)
      if y < 254 or y + 40 > size[2] - 58 or at[x .. "/" .. y] then clean = false end
      at[x .. "/" .. y] = true
    end end
    page.scripts.OnMouseWheel(nil, -1)
  end
  local all = true
  for bag = 0, 4 do for _, info in pairs(bags[bag]) do all = all and seen[info.itemID] end end
  check(all and clean and right <= size[1] - 16, "full bags on a page of " .. size[1] .. " x " .. size[2] .. ": every item can be reached, inside the grid")
end
-- A drag of the corner: a step for every frame. Nothing is read from the game, and
-- a step that changes no line moves no item.
page.OmnyResize(900, 500)
local reads, placed, painted = 0, 0, 0
local slots, setPoint, setTexture = C_Container.GetContainerItemInfo, Widget.SetPoint, Widget.SetTexture
C_Container.GetContainerItemInfo = function(...) reads = reads + 1; return slots(...) end
function Widget:SetPoint(...) placed = placed + 1; return setPoint(self, ...) end
function Widget:SetTexture(...) painted = painted + 1; return setTexture(self, ...) end
page.OmnyResize(901, 501)
check(reads == 0 and placed == 0 and painted == 0, "a small step of a resize: nothing read, nothing moved")
for w = 902, 1300 do page.OmnyResize(w, 501) end
check(reads == 0 and placed < 1500, "a long drag reads nothing either (" .. placed .. " places set in 399 steps)")
for _ = 1, 5 do page.scripts.OnMouseWheel(nil, -1) end
check(reads == 0, "nor does scrolling")
C_Container.GetContainerItemInfo, Widget.SetPoint, Widget.SetTexture = slots, setPoint, setTexture
page.OmnyResize(838, 489)
for bag = 2, 4 do bags[bag] = {} end
_G.OmnyForever_DustBuster = nil
ns.App.Refresh()
check(visibleText("The others need the Module DustBuster"), "without DustBuster the setting says what it needs")
check(ns.App.ForSale()[1].id == 4 and #ns.App.ForSale() == 1, "and only Marks sell")

io.write("\nsmoke passed\n")
