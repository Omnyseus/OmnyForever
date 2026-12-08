-- LootBoss: the Fold, which dungeons of the Bosses view are expanded (header
-- and Bosses) and which collapsed (only the header). The player's own
-- choice is kept per account; the dungeon the player is in shows expanded
-- by itself when the tab opens or the player enters it. Pure.
local _, ns = ...

local Fold = {}
ns.Fold = Fold

local Folds = {}
Folds.__index = Folds

-- The Fold kept in db (LootBossDB.expanded: dungeon name -> true | false).
function Fold.Open(db)
  if type(db.expanded) ~= "table" then db.expanded = {} end
  -- inDungeon: the dungeon the player was last told to be in (nil outside one).
  -- shownOpen: that dungeon while it shows expanded by itself (until collapsed
  -- by a click); never written to db, so outside the player's own choice applies.
  return setmetatable({ db = db }, Folds)
end

-- Whether dungeon name is expanded: the dungeon the player is in (see
-- Opened), else as the player left it.
function Folds:IsExpanded(name)
  return name == self.shownOpen or self.db.expanded[name] == true
end

-- The tab opened while the player is in dungeon (nil outside one): that
-- dungeon shows expanded, without changing the player's own choice for it.
function Folds:Opened(dungeon)
  self.inDungeon, self.shownOpen = dungeon, dungeon
end

-- The player is in dungeon now (nil outside one; told at every loading
-- screen and zone change): a dungeon other than the last one told shows
-- expanded, as in Opened; the same one again changes nothing.
function Folds:Entered(dungeon)
  if dungeon ~= self.inDungeon then self:Opened(dungeon) end
end

-- A click on dungeon name's header: expanded -> collapsed and back, kept as
-- the player's choice (collapsing the dungeon the player is in holds until
-- the tab opens again or the player enters another dungeon).
function Folds:Toggle(name)
  local expanded = not self:IsExpanded(name)
  self.db.expanded[name] = expanded
  if not expanded and name == self.shownOpen then self.shownOpen = nil end
end

-- The lines of the Bosses view for dungeons (the Boss Book's Dungeons), top
-- first: { header = dungeon, expanded } and, under an expanded header,
-- { boss = boss } per Boss. Records a choice for each dungeon seen here for
-- the first time: collapsed, unless it is the only one.
function Folds:Lines(dungeons)
  for _, dungeon in ipairs(dungeons) do
    if self.db.expanded[dungeon.name] == nil then self.db.expanded[dungeon.name] = #dungeons == 1 end
  end
  local lines = {}
  for _, dungeon in ipairs(dungeons) do
    local expanded = self:IsExpanded(dungeon.name)
    lines[#lines + 1] = { header = dungeon, expanded = expanded }
    if expanded then
      for _, boss in ipairs(dungeon.bosses) do lines[#lines + 1] = { boss = boss } end
    end
  end
  return lines
end
