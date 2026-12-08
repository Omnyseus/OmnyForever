-- Minimal test harness (Lua 5.1 / LuaJIT). Loads the pure core the same way
-- the WoW client does: each file receives (addonName, ns).
local H = { passed = 0, failed = 0 }

function H.loadCore()
  local ns = {}
  for _, f in ipairs({ "Core/Rules.lua", "Core/Bot.lua", "Core/Hash.lua", "Core/Protocol.lua", "Core/Session.lua",
    "Core/Practice.lua", "Core/Stats.lua", "Core/Lobby.lua", "Core/Narrate.lua" }) do
    local chunk = assert(loadfile(f))
    chunk("OmnyForever_Arcade", ns)
  end
  return ns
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

function H.ok(cond, msg)
  if not cond then error(msg or "expected true", 2) end
end

-- A seeded random function ([0, 1)), the same sequence every run.
function H.rng(seed)
  seed = seed or 1
  return function()
    seed = (seed * 1103515245 + 12345) % 2147483648
    return seed / 2147483648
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
