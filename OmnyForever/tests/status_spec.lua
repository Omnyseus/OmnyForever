local H = require("harness")

print("Overview status")

-- An installed AddOn as the adapter reports it; `fields` override the
-- defaults (a Loaded Module of the group with no requirements).
local function addOn(name, fields)
  local a = {
    name = name, title = name, notes = "", group = "OmnyForever",
    loaded = true, enabled = true, loadable = true, reason = nil, deps = { "OmnyForever" },
  }
  for k, v in pairs(fields or {}) do a[k] = v end
  return a
end

local function core() return addOn("OmnyForever", { deps = {} }) end

-- An installed AddOn outside the group (a requirement such as Auctionator).
local function other(name, fields)
  local a = addOn(name, fields)
  a.group = nil
  if not (fields and fields.deps) then a.deps = {} end
  return a
end

local function names(rows)
  local list = {}
  for i, row in ipairs(rows) do list[i] = row.name end
  return list
end

local function overview(installed, registered)
  local _, ns = H.loadCore()
  return ns.Status.Overview(installed, registered or {})
end

H.test("the Overview lists the Modules of the group, not the Core and not other AddOns", function()
  local rows = overview({
    core(),
    addOn("OmnyForever_BetaCarrot"),
    other("Auctionator"),
    addOn("OmnyForever_UwUnravelator"),
  })
  H.eq(names(rows), { "OmnyForever_BetaCarrot", "OmnyForever_UwUnravelator" })
end)

H.test("a Module whose Group the client does not report is found by its OmnyForever_ folder name", function()
  local beta = addOn("OmnyForever_BetaCarrot")
  beta.group = nil
  H.eq(names(overview({ core(), beta, other("OmnyForeverish") })), { "OmnyForever_BetaCarrot" })
end)

-- status, tick and detail of the one Module row.
local function statusOf(module, others)
  local installed = { core(), module }
  for _, a in ipairs(others or {}) do installed[#installed + 1] = a end
  local row = overview(installed)[1]
  return { status = row.status, ticked = row.ticked, detail = row.detail or "" }
end

H.test("a ticked Module that is running is Loaded", function()
  H.eq(statusOf(addOn("OmnyForever_BetaCarrot")), { status = "loaded", ticked = true, detail = "" })
end)

H.test("an unticked Module that is not running is Disabled", function()
  local beta = addOn("OmnyForever_BetaCarrot", { loaded = false, enabled = false, loadable = false, reason = "DISABLED" })
  H.eq(statusOf(beta), { status = "disabled", ticked = false, detail = "" })
end)

H.test("a running Module is Loaded and ticked even if the client already reports it unticked", function()
  -- The Overview shows each Module as it is since the last reload.
  local beta = addOn("OmnyForever_BetaCarrot", { enabled = false, loadable = false, reason = "DISABLED" })
  H.eq(statusOf(beta), { status = "loaded", ticked = true, detail = "" })
end)

H.test("a Module that is not running and that nothing blocks is Disabled, even if the client reports it ticked", function()
  local beta = addOn("OmnyForever_BetaCarrot", { loaded = false, loadable = false, reason = "DISABLED" })
  H.eq(statusOf(beta), { status = "disabled", ticked = false, detail = "" })
end)

-- UwUnravelator ticked but not running because of its requirements.
local function uwu()
  return addOn("OmnyForever_UwUnravelator", {
    loaded = false, loadable = false, reason = "DEP_MISSING",
    deps = { "OmnyForever", "AtlasLootClassic", "Auctionator" },
  })
end

H.test("a ticked Module whose required AddOn is not installed is Unavailable, naming it", function()
  H.eq(statusOf(uwu(), { other("AtlasLootClassic") }),
    { status = "unavailable", ticked = true, detail = "missing: Auctionator" })
end)

H.test("a ticked Module whose required AddOn is installed but unticked is Unavailable, naming it", function()
  local auctionator = other("Auctionator", { loaded = false, enabled = false, loadable = false, reason = "DISABLED" })
  H.eq(statusOf(uwu(), { other("AtlasLootClassic"), auctionator }),
    { status = "unavailable", ticked = true, detail = "unticked: Auctionator" })
end)

H.test("missing and unticked requirements are both named", function()
  local atlas = other("AtlasLootClassic", { loaded = false, enabled = false })
  H.eq(statusOf(uwu(), { atlas }).detail, "missing: Auctionator; unticked: AtlasLootClassic")
end)

H.test("a requirement that is not running counts as unticked, even if the client reports it ticked", function()
  local auctionator = other("Auctionator", { loaded = false })
  H.eq(statusOf(uwu(), { other("AtlasLootClassic"), auctionator }),
    { status = "unavailable", ticked = true, detail = "unticked: Auctionator" })
end)

H.test("requirement names are matched without regard to case", function()
  H.eq(statusOf(uwu(), { other("atlaslootclassic"), other("AUCTIONATOR") }),
    { status = "disabled", ticked = false, detail = "" }, "nothing named, so nothing blocks it")
end)

H.test("a ticked Module the client will not load for its own reason is Unavailable with that reason", function()
  local outdated = addOn("OmnyForever_BetaCarrot", { loaded = false, loadable = false, reason = "INTERFACE_VERSION" })
  H.eq(statusOf(outdated), { status = "unavailable", ticked = true, detail = "out of date" })
  local corrupt = addOn("OmnyForever_BetaCarrot", { loaded = false, loadable = false, reason = "CORRUPT" })
  H.eq(statusOf(corrupt).detail, "corrupt")
end)

H.test("a requirement reason from the client does not make a Module Unavailable while its requirements run", function()
  local beta = addOn("OmnyForever_BetaCarrot", { loaded = false, loadable = false, reason = "DEP_DISABLED" })
  H.eq(statusOf(beta).status, "disabled")
end)

print("Overview rows")

local BETA_TITLE = "Omny Forever |cffff8a2a[BetaCarrot]|r"

H.test("a row shows the Module's name and accent from the bracket of its TOC Title, and its Notes", function()
  local beta = addOn("OmnyForever_BetaCarrot", { title = BETA_TITLE, notes = "Equips the right gear." })
  local row = overview({ core(), beta })[1]
  H.eq({ row.label, row.notes, row.accent }, { "BetaCarrot", "Equips the right gear.", { 1, 138 / 255, 42 / 255 } })
end)

H.test("a registered Module's own name and accent win over its TOC Title", function()
  local beta = addOn("OmnyForever_BetaCarrot", { title = BETA_TITLE })
  local row = overview({ core(), beta }, { { key = "BetaCarrot", name = "Beta Carrot", accent = { 1, 0.5, 0 } } })[1]
  H.eq({ row.label, row.accent }, { "Beta Carrot", { 1, 0.5, 0 } })
end)

H.test("a Title without a coloured bracket shows the folder name without OmnyForever_ and no accent", function()
  local row = overview({ core(), addOn("OmnyForever_Snow", { title = "Snow" }) })[1]
  H.eq({ row.label, row.accent }, { "Snow", nil })
end)

H.test("rows are sorted by name", function()
  local rows = overview({ core(), addOn("OmnyForever_uwu"), addOn("OmnyForever_Beta"), addOn("OmnyForever_Carrot") })
  H.eq(names(rows), { "OmnyForever_Beta", "OmnyForever_Carrot", "OmnyForever_uwu" })
end)

print("Requirements that cannot load")

H.test("a ticked requirement that cannot load for its own reason makes the Module Unavailable, naming both", function()
  local auctionator = other("Auctionator", { loaded = false, loadable = false, reason = "INTERFACE_VERSION" })
  H.eq(statusOf(uwu(), { other("AtlasLootClassic"), auctionator }),
    { status = "unavailable", ticked = true, detail = "cannot load: Auctionator (out of date)" })
end)

H.test("a ticked requirement whose own requirement is missing makes the Module Unavailable", function()
  local auctionator = other("Auctionator", { loaded = false, loadable = false, reason = "DEP_MISSING", deps = { "LibStub" } })
  H.eq(statusOf(uwu(), { other("AtlasLootClassic"), auctionator }).detail,
    "cannot load: Auctionator (missing: LibStub)")
end)

H.test("a Module the client reports DISABLED is Disabled, even with a stale enable state and a requirement not running", function()
  local beta = addOn("OmnyForever_UwUnravelator", {
    loaded = false, loadable = false, reason = "DISABLED", deps = { "OmnyForever", "Auctionator" },
  })
  H.eq(statusOf(beta, { other("Auctionator", { loaded = false, enabled = false }) }),
    { status = "disabled", ticked = false, detail = "" })
end)

H.test("a ticked requirement beyond the depth limit is named as cannot load, not as unticked", function()
  local chain, others = { "A", "B", "C", "D", "E", "F" }, {}
  for i = 1, 5 do
    others[#others + 1] = other(chain[i], { loaded = false, deps = { chain[i + 1] } }) -- F is missing
  end
  local module = addOn("OmnyForever_Deep", { loaded = false, deps = { "A" } })
  local detail = statusOf(module, others).detail
  H.eq(detail:find("unticked", 1, true), nil, detail)
  H.eq(detail:find("cannot load: E", 1, true) ~= nil, true, detail)
end)
