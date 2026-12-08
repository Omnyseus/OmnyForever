-- LootBoss: the Log, the Log Lines collected so far (per account, in
-- LootBossDB.log), oldest first. It keeps the newest MAX Lines; older ones
-- are dropped and counted. Lines are added only while Collecting
-- (LootBossDB.collect, off by default); switching it off keeps the Log.
local _, ns = ...

local Log = {}
ns.Log = Log

Log.MAX = 1500

local Store = {}
Store.__index = Store

-- Drops the oldest Lines beyond MAX, counting them.
local function trim(db)
  while #db.log > Log.MAX do
    table.remove(db.log, 1)
    db.dropped = db.dropped + 1
  end
end

-- The Log kept in db (LootBossDB), created there when missing; a Log longer
-- than MAX (kept under an older, bigger cap) is cut at once.
function Log.Open(db)
  if type(db.log) ~= "table" then db.log = {} end
  if type(db.dropped) ~= "number" then db.dropped = 0 end
  trim(db)
  return setmetatable({ db = db }, Store)
end

-- Whether Lines are collected (db.collect, off on a fresh install).
function Store:Collecting() return self.db.collect == true end

-- Switches collecting on or off; the Lines collected so far stay (until Clear).
function Store:SetCollecting(on) self.db.collect = on == true end

-- Adds a Line to the Log; nothing while not collecting.
function Store:Add(line)
  if not self:Collecting() then return end
  local lines = self.db.log
  lines[#lines + 1] = line
  trim(self.db)
end

function Store:Count() return #self.db.log end

-- How many old Lines were dropped to stay within MAX.
function Store:Dropped() return self.db.dropped end

function Store:First() return self.db.log[1] end

function Store:Clear()
  self.db.log, self.db.dropped = {}, 0
end

-- The Export: the header Lines, then every Log Line, one per line.
function Store:Export(header)
  local all = {}
  for _, line in ipairs(header or {}) do all[#all + 1] = line end
  if self.db.dropped > 0 then all[#all + 1] = "(" .. self.db.dropped .. " older lines dropped)" end
  for _, line in ipairs(self.db.log) do all[#all + 1] = line end
  return table.concat(all, "\n")
end
