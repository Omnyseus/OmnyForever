-- Run in a module directory. Reuse its client stubs and populated state.
dofile("tests/smoke.lua")

local Core = assert(OmnyForever)
local module = assert(Core.Modules()[1])
local page = Core.OpenHub(module.key)
local resize = assert(rawget(page, "OmnyResize"), module.key .. " needs a resize handler")
local width, height
page.OmnyResize = function(w, h)
  width, height = w, h
  resize(w, h)
end
local hub, grip = OmnyForeverHub, OmnyForeverHubResize
assert(hub and grip and hub.scripts.OnSizeChanged, "missing Hub resize controls")
local original = Core.GetAnchors()
grip.scripts.OnMouseDown(grip, "LeftButton")
for _, size in ipairs({
  { 1216, 760 }, { 840, 560 }, { 1015, 720 }, { 1016, 720 },
  { 1550, 980 }, { 1016, 560 }, { 1216, 760 }, { 1016, 560 },
}) do
  hub:SetSize(size[1], size[2])
  hub.scripts.OnSizeChanged(hub, size[1], size[2])
  assert(width == size[1] - (size[1] < 1016 and 2 or 178) and height == size[2] - 71,
    module.key .. " did not receive the current page dimensions")
end
grip.scripts.OnMouseUp(grip)
page.OmnyResize = resize
assert(#original == #Core.GetAnchors(), "resizing registered extra anchors")
assert(not Core.IsEditing(), "resizing opened the layout editor")
io.write("  ok   ", module.key, " survived resizing across the compact breakpoint\n")

-- The Core locks the Hub in combat over any page: the page goes and comes back once.
local before = InCombatLockdown
InCombatLockdown = function() return true end
Core.OpenHub(module.key)
Core.OpenHub(module.key)
assert(hub:IsShown() and not hub.title.edit:IsShown(), module.key .. "'s page is not locked in combat")
InCombatLockdown = before or function() return false end
Core.OpenHub(module.key)
io.write("  ok   ", module.key, "'s page locks in combat and opens again\n")

-- What's New: a click on a link swallows an error of its target, so call each one here.
local news = Core.News(module.key)
if news then
  for name, target in pairs(news.targets) do
    Core.OpenHub(module.key)
    local ok, frame = pcall(target)
    assert(ok, module.key .. "'s news target '" .. name .. "' fails: " .. tostring(frame))
    assert(frame == nil or type(frame) == "table", module.key .. "'s news target '" .. name .. "' returns no frame")
  end
  io.write("  ok   ", module.key, "'s news targets open\n")
end
