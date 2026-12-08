-- Minimal test harness (Lua 5.1 / LuaJIT). Loads the Core the way the WoW
-- client does (each file receives (addonName, ns)) into a fresh global
-- OmnyForever table.
local H = { passed = 0, failed = 0 }

-- The Core's files that run without a client: the global table, the pure
-- logic and the Style (which builds nothing at load).
local PURE = { "Core.lua", "Logic/Status.lua", "Logic/Position.lua", "UI/Style.lua" }

local function load(files)
  _G.OmnyForever = nil
  local ns = {}
  for _, file in ipairs(files) do assert(loadfile(file))("OmnyForever", ns) end
  return _G.OmnyForever, ns
end

-- Loads the pure part of the Core; returns OmnyForever and the addon namespace.
function H.loadCore()
  return load(PURE)
end

-- Loads the whole Core in TOC order (needs a stubbed client, see smoke.lua).
function H.loadAddOn()
  local files = {}
  for line in io.lines("OmnyForever.toc") do
    if line:match("%.lua%s*$") then files[#files + 1] = (line:gsub("\\", "/"):gsub("%s+$", "")) end
  end
  return load(files)
end

local function show(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. show(v[k]) end
  return "{" .. table.concat(parts, ",") .. "}"
end
H.show = show

function H.eq(actual, expected, msg)
  if show(actual) ~= show(expected) then
    error((msg or "not equal") .. "\n    expected: " .. show(expected) .. "\n    actual:   " .. show(actual), 2)
  end
end

function H.test(name, fn)
  local ok, err = pcall(fn)
  if ok then H.passed = H.passed + 1; print("  ok   " .. name)
  else H.failed = H.failed + 1; print("  FAIL " .. name .. "\n    " .. tostring(err)) end
end

function H.finish()
  print(string.format("\n%d passed, %d failed", H.passed, H.failed))
  os.exit(H.failed == 0 and 0 or 1)
end

return H
