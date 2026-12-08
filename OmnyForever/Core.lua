-- Omny Forever Core: the global OmnyForever table Modules use (Modules cannot
-- share the addon namespace, see docs/adr/0001).
local Core = {}
OmnyForever = Core

-- The logo (candle and infinity, Media/Icon.tga): Minimap Button, AddOn list (TOC IconTexture) and Hub title.
Core.ICON = "Interface\\AddOns\\OmnyForever\\Media\\Icon"

-- A Module's chat print: "<Name>: text" with the name in the Module's colour
-- (hex "rrggbb").
function Core.Printer(name, hex)
  local prefix = "|cff" .. hex .. name .. "|r: "
  return function(text)
    DEFAULT_CHAT_FRAME:AddMessage(prefix .. text)
  end
end

-- Modules ---------------------------------------------------------------------

local modules = {}

-- A Loaded Module registers itself once, at load:
--   key      unique id (the Module's name without "OmnyForever_")
--   name     display name
--   accent   { r, g, b } in 0..1
--   tab      optional builder of its Module Tab: tab(page), page is an empty
--            frame filling the Hub below the tab row; called once, the first
--            time the tab is shown. Without one the Module has no Module Tab.
--   tooltip  optional: tooltip(GameTooltip) adds the Module's lines to the
--            Minimap Button tooltip, below a heading with its name.
function Core.RegisterModule(def)
  assert(type(def) == "table" and type(def.key) == "string", "OmnyForever.RegisterModule: key missing")
  assert(type(def.name) == "string", "OmnyForever.RegisterModule: name missing (" .. def.key .. ")")
  assert(type(def.accent) == "table", "OmnyForever.RegisterModule: accent missing (" .. def.key .. ")")
  for _, m in ipairs(modules) do
    if m.key == def.key then error("OmnyForever.RegisterModule: " .. def.key .. " is already registered", 2) end
  end
  modules[#modules + 1] = def
end

-- The registered Modules in registration order (a copy of the list).
function Core.Modules()
  local list = {}
  for i, m in ipairs(modules) do list[i] = m end
  return list
end
