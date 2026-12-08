-- BetaCarrot: its section in the Omny Forever Minimap Button tooltip
-- (OmnyForever.RegisterModule's `tooltip`; the Core writes the heading).
-- The lines come from Core/TooltipSection.lua.
local _, ns = ...

local UI = ns.UI or {}
ns.UI = UI

local C = UI.Style.COLOR

local COLOR = {
  running = { 0.4, 0.9, 0.4 },
  paused = C.paused,
  active = { 1, 1, 1 },
  pending = { 1, 0.6, 0.2 },
  handOverride = { 1, 0.82, 0 },
}

function UI.TooltipSection(tooltip)
  local app = ns.App
  if not app.db then return end -- before BetaCarrot's PLAYER_LOGIN
  for _, line in ipairs(ns.TooltipSection.Lines(app.db.paused, app.result, ns.WoW.ItemName, app.db)) do
    if line.kind == "slot" then
      tooltip:AddDoubleLine(line.left, line.right, C.dim[1], C.dim[2], C.dim[3], 1, 1, 1)
    else
      local c = COLOR[line.kind]
      tooltip:AddLine(line.text, c[1], c[2], c[3], true)
    end
  end
end
