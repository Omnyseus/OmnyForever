-- DustBuster: wiring. DustBusterDB, the character's enchanting skill and the
-- account's Enchanters, the Verdict of an item for the tooltip and the
-- Badges, the Disenchants seen and their Gain, /dust.
local _, ns = ...

local App = {}
ns.App = App

App.Print = OmnyForever.Printer("DustBuster", "a335ee")

local Game, Auction = ns.Game, ns.Auction

-- A Loaded Module of Omny Forever with its Module Tab.
OmnyForever.RegisterModule({
  key = "DustBuster", name = "DustBuster", accent = ns.Style.COLOR.accent, tab = ns.Tab.Build, tooltip = ns.Tab.Tooltip,
})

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

-- Own Rates ------------------------------------------------------------------------------

-- The Own Rates of every Bucket (Core/Rates.lua), worked out from the
-- Disenchants when first needed and again after each new one.
local rateIndex

function App.RateIndex()
  rateIndex = rateIndex or ns.Rates.Index(db and db.disenchants)
  return rateIndex
end

-- The settings { useOwn, sampleSize }.
function App.Settings()
  return db and db.settings or ns.Rates.Settings(nil)
end

local function settingsChanged()
  ns.Tab.Refresh()
  ns.Badges.Repaint()
end

-- Switches "Use own rates" on or off.
function App.SetUseOwn(on)
  if not db then return end
  db.settings.useOwn = on and true or false
  settingsChanged()
end

-- Sets the Sample Size, kept within its limits.
function App.SetSampleSize(n)
  if not db then return end
  db.settings.sampleSize = ns.Rates.SampleSize(n)
  settingsChanged()
end

local function pick(bucket)
  return ns.Rates.Pick(App.RateIndex(), bucket, App.Settings())
end

-- What Core/Appraise.lua makes of item `id` (bound: true/false from the
-- tooltip or the bag slot, nil = not known); nil when it gets no Verdict or
-- the client does not know the item yet.
function App.Appraise(id, bound)
  local item = Game.Item(id)
  if not item then return nil end
  item.id = item.id or id
  local others = ns.Enchanters.Others(db and db.enchanters, Game.Character())
  return ns.Appraise.Of(item, { bound = bound, skill = App.skill, enchanters = others, pick = pick, price = Auction.Price, age = Auction.Age,
    noPrices = not Auction.Available() })
end

-- The tooltip lines of item `id` (Core/Lines.lua); nil when it has no Verdict.
function App.TooltipLines(id, bound)
  local a = App.Appraise(id, bound)
  if a then return ns.Lines.For(a.result, a.context) end
end

-- Disenchants ---------------------------------------------------------------------------

local watch = ns.Watch.New()
-- What /dust debug shows of the detection: the last Disenchant cast seen
-- (spell, item found, outcome) and the last loot window read.
local seen = {}

-- The Gain totals { session, today, total } of the player's character (Core/Log.lua).
function App.Totals()
  local character = Game.Character()
  local since = db and character and db.sessions[character] or 0
  return ns.Log.Totals(db and db.disenchants, { character = character, since = since, today = Game.Today() })
end

-- The newest `n` Disenchants, newest first.
function App.Newest(n)
  return ns.Log.Newest(db and db.disenchants, n)
end

local function outcome(text)
  if seen.cast then seen.cast.outcome = text end
end

-- The cast started: the item it is on is the one the client locked. Its
-- info is read when the Disenchant is logged (it may not be loaded yet now).
local function castStarted()
  local id = Game.LockedItem()
  seen.cast = { item = id, outcome = "started" }
  watch:Start(Game.Clock(), id and { id = id } or nil)
end

-- Logs a finished Disenchant ({ item = { id }, materials }) with its
-- Materials priced now.
local function logDisenchant(done)
  if not db then return end
  local item = Game.Item(done.item.id) or {}
  item.id = done.item.id
  local materials = {}
  for i, m in ipairs(done.materials) do materials[i] = { id = m.id, count = m.count, price = Auction.Price(m.id) } end
  local d = ns.Log.Disenchant({ at = Game.Now(), day = Game.Today(), character = Game.Character(), item = item,
    materials = materials })
  ns.Log.Add(db.disenchants, d)
  rateIndex = nil
  -- A Material the Default Table does not list for the Bucket: said at once, as the table may be wrong.
  local surprising = ns.Rates.Surprising(d.bucket, d.materials)
  if #surprising > 0 then
    local names = {}
    for i, id in ipairs(surprising) do names[i] = ns.Table.MaterialName(id) or ("item " .. id) end
    App.Print(table.concat(names, ", ") .. " from " .. ns.Table.BucketName(d.bucket)
      .. " is not in the Default Table: the table may be wrong (see Own Rates in /dust).")
  end
  outcome("logged, Gain " .. ns.Money.Signed(d.gain))
  ns.Tab.Refresh()
  ns.Badges.Repaint()
end

-- A loot window opened: it may end a Disenchant.
local function lootOpened()
  local materials = Game.LootMaterials()
  seen.loot = materials
  local done, why = watch:Loot(Game.Clock(), materials)
  if done then logDisenchant(done) elseif why ~= "no cast" then outcome(why) end
end

local SPELL_EVENTS = {
  UNIT_SPELLCAST_START = castStarted,
  UNIT_SPELLCAST_SUCCEEDED = function()
    local done = watch:Succeeded(Game.Clock())
    if done then logDisenchant(done) else outcome("succeeded, waiting for loot") end
  end,
  UNIT_SPELLCAST_FAILED = function() watch:Failed(); outcome("failed") end,
  UNIT_SPELLCAST_INTERRUPTED = function() watch:Failed(); outcome("interrupted") end,
}

-- Events ---------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
Game.Register(frame, "PLAYER_LOGIN")
Game.Register(frame, "SKILL_LINES_CHANGED")
Game.Register(frame, "GET_ITEM_INFO_RECEIVED")
Game.Register(frame, "PLAYER_ENTERING_WORLD")
Game.Register(frame, "LOOT_READY")
Game.Register(frame, "LOOT_OPENED")
for event in pairs(SPELL_EVENTS) do Game.Register(frame, event) end
frame:SetScript("OnEvent", function(_, event, ...)
  if SPELL_EVENTS[event] then
    local unit, _, spellID = ...
    if Game.IsSecret(unit) or Game.IsSecret(spellID) then return end
    if unit == "player" and spellID == Game.DISENCHANT_SPELL then SPELL_EVENTS[event]() end
    return
  end
  if event == "LOOT_READY" or event == "LOOT_OPENED" then
    lootOpened()
    return
  end
  if event == "PLAYER_ENTERING_WORLD" then
    -- The Session starts at the character's login; a reload keeps it.
    local isInitialLogin = ...
    local character = Game.Character()
    if db and character then ns.Log.StartSession(db.sessions, character, Game.Now(), isInitialLogin) end
    ns.Tab.Refresh()
    return
  end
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
    for _, key in ipairs({ "enchanters", "disenchants", "sessions", "settings" }) do
      if type(db[key]) ~= "table" then db[key] = {} end
    end
    db.settings = ns.Rates.Settings(db.settings)
    rateIndex = nil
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
  local cast = seen.cast
  print("  Disenchant: " .. watch:State() .. "; last cast "
    .. (cast and ("on item " .. tostring(cast.item) .. ", " .. cast.outcome) or "none seen"))
  local loot = {}
  for _, m in ipairs(seen.loot or {}) do loot[#loot + 1] = m.count .. "x " .. m.id end
  print("  last loot window = " .. (seen.loot and (#loot > 0 and table.concat(loot, ", ") or "empty") or "none seen"))
  local settings = App.Settings()
  local buckets = ns.Rates.Buckets(App.RateIndex())
  print(string.format("  Own Rates: %s, Sample Size %d, %d Buckets with Disenchants", settings.useOwn and "on" or "off",
    settings.sampleSize, #buckets))
  local t = App.Totals()
  print(string.format("  Gain: Session %s (%d), today %s (%d), total %s (%d)", ns.Money.Signed(t.session.gain),
    t.session.count, ns.Money.Signed(t.today.gain), t.today.count, ns.Money.Signed(t.total.gain), t.total.count))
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
