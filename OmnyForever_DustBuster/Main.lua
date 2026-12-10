-- DustBuster: wiring. DustBusterDB, the character's enchanting skill and the
-- account's Enchanters, the Verdict of an item for the tooltip, /dust.
local _, ns = ...

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("DustBuster", "a335ee")

local Game, Auction = ns.Game, ns.Auction

-- A Loaded Module of Omny Forever with its Module Tab.
OmnyForever.RegisterModule({ key = "DustBuster", name = "DustBuster", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build })

-- The character's enchanting skill (nil = none), read at login and when the
-- skills change.
App.skill = nil

-- The store, from login on.
local db

-- Reads the character's skill and remembers it among the account's
-- Enchanters. A skill the client could not read changes nothing stored: a
-- remembered Enchanter is forgotten only when the client says it has no
-- enchanting.
local function readSkill()
  local skill, _, answered = Game.EnchantingSkill()
  App.skill = skill
  local character = Game.Character()
  if db and character and answered then ns.Enchanters.Note(db.enchanters, character, skill, Game.Now()) end
  ns.Tab.Refresh()
  ns.Badges.Repaint()
end

-- The account's Enchanters, highest skill first (Core/Enchanters.lua).
function App.Enchanters()
  return ns.Enchanters.List(db and db.enchanters)
end

-- What Core/Appraise.lua makes of item `id` (bound: true/false from the
-- tooltip or the bag slot, nil = not known); nil when it gets no Verdict or
-- the client does not know the item yet.
function App.Appraise(id, bound)
  local item = Game.Item(id)
  if not item then return nil end
  item.id = item.id or id
  local others = ns.Enchanters.Others(db and db.enchanters, Game.Character())
  return ns.Appraise.Of(item, { bound = bound, skill = App.skill, enchanters = others, price = Auction.Price, age = Auction.Age,
    noPrices = not Auction.Available() })
end

-- The tooltip lines of item `id` (Core/Lines.lua); nil when it has no Verdict.
function App.TooltipLines(id, bound)
  local a = App.Appraise(id, bound)
  if a then return ns.Lines.For(a.result, a.context) end
end

-- Events ---------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
Game.Register(frame, "PLAYER_LOGIN")
Game.Register(frame, "SKILL_LINES_CHANGED")
Game.Register(frame, "GET_ITEM_INFO_RECEIVED")
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "GET_ITEM_INFO_RECEIVED" then
    local id = ...
    if type(id) == "number" and not Game.IsSecret(id) then ns.Badges.Repaint(id) end
    return
  end
  if event == "PLAYER_LOGIN" then
    -- Every AddOn is loaded now: the bags to put Badges on, Auctionator's scans.
    ns.Badges.Hook()
    Auction.OnUpdate(function() ns.Badges.Repaint() end)
    DustBusterDB = type(DustBusterDB) == "table" and DustBusterDB or {}
    db = DustBusterDB
    db.version = 1
    if type(db.enchanters) ~= "table" then db.enchanters = {} end
  end
  readSkill()
end)

-- /dust ---------------------------------------------------------------------------------

local function debugDump(link)
  local skill, how = Game.EnchantingSkill()
  App.Print("debug")
  print("  character = " .. tostring(Game.Character()))
  print("  enchanting skill = " .. tostring(skill) .. " (" .. how .. ")")
  local list = {}
  for _, e in ipairs(App.Enchanters()) do list[#list + 1] = e.name .. " " .. e.skill end
  print("  Enchanters = " .. (#list > 0 and table.concat(list, ", ") or "none"))
  local hooked = ns.Badges.hooked or {}
  print("  Badges on: EllesmereUIBags = " .. tostring(hooked.ellesmere) .. ", Blizzard bags = " .. tostring(hooked.blizzard))
  print("  Auctionator.API.v1 = " .. (Auction.Available() and "present" or "MISSING"))
  local price, why = Auction.Price(11137)
  print("  Vision Dust (11137) price = " .. (price and ns.Money.Text(price) or why) .. ", age = " .. tostring(Auction.Age(11137)) .. " days")
  if link then
    local id = tonumber(link:match("item:(%d+)"))
    if not id then print("  item = no item link"); return end
    local item, whyItem = Game.Item(id)
    if not item then print("  item = " .. tostring(whyItem)); return end
    print(string.format("  item %d: class %s, quality %s, item level %s, vendor %s, bind type %s", id, tostring(item.class),
      tostring(item.quality), tostring(item.level), tostring(item.vendor), tostring(item.bind)))
    local lines = App.TooltipLines(id)
    if not lines then print("  no Verdict (cannot be disenchanted, or bound and no skill)"); return end
    for _, l in ipairs(lines) do print("  " .. l.left .. (l.right and ("  " .. l.right) or "")) end
  end
end

SLASH_DUSTBUSTER1 = "/dust"
SlashCmdList.DUSTBUSTER = function(msg)
  msg = msg or ""
  local cmd = msg:lower():match("^%s*(%S*)")
  if cmd == "" then OmnyForever.OpenHub("DustBuster")
  elseif cmd == "debug" then debugDump()
  elseif msg:find("|Hitem:", 1, true) or msg:find("item:", 1, true) then debugDump(msg)
  else App.Print("/dust - open the DustBuster tab, /dust debug - what the client gives, /dust <item link> - one item's Verdict") end
end
