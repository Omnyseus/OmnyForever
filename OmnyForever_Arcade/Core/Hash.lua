-- Arcade: a small text hash for the Lock (commit) of a hidden Pick and the
-- Duel checksum. Not cryptographic: it only has to keep an honest client from
-- reading a hidden Pick and to make a changed Pick show. Pure arithmetic (no
-- bit library), exact in Lua 5.1 doubles.
local _, ns = ...

local Hash = {}
ns.Hash = Hash

local M = 4294967296 -- 2^32

-- 16 hex digits (two independent 32-bit hashes: djb2 and sdbm) of text.
function Hash.Of(text)
  text = tostring(text)
  local a, b = 5381, 0
  for i = 1, #text do
    local c = text:byte(i)
    a = (a * 33 + c) % M
    b = (c + b * 65599) % M
  end
  return string.format("%08x%08x", a, b)
end

-- The Lock of a Pick: the hash of the choice and a secret salt.
function Hash.Commit(choice, salt)
  return Hash.Of(tostring(choice) .. ":" .. tostring(salt))
end
