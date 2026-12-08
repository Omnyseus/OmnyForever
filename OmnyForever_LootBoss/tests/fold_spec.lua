-- The Fold: which dungeons of the Bosses view are expanded (the dungeon the
-- player is in, the player's own choice kept per account, collapsed when
-- first seen unless it is the only one) and the lines shown from that.
local H = require("harness")
local ns = H.loadCore()
local Fold = ns.Fold

print("Fold")

-- A dungeon as the Boss Book's Dungeons gives it, with Bosses named.
local function dungeon(name, ...)
  local bosses = {}
  for i, boss in ipairs({ ... }) do bosses[i] = { id = i, name = boss, status = "yes" } end
  return { name = name, paid = 0, reals = #bosses, bosses = bosses }
end
local BRD = dungeon("Blackrock Depths", "Fineous Darkvire", "Magmus")
local STRAT = dungeon("Stratholme", "Ezra Grimm", "Balnazzar")

-- The lines as text: "▾ Dungeon" / "▸ Dungeon" for a header, the name for a Boss.
local function shown(lines)
  local out = {}
  for _, line in ipairs(lines) do
    if line.header then out[#out + 1] = (line.expanded and "▾ " or "▸ ") .. line.header.name
    else out[#out + 1] = line.boss.name end
  end
  return out
end

H.test("a dungeon seen for the first time starts collapsed: only its header shows", function()
  local fold = Fold.Open({})
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▸ Stratholme" })
end)

H.test("the only dungeon starts expanded", function()
  local fold = Fold.Open({})
  H.eq(shown(fold:Lines({ BRD })), { "▾ Blackrock Depths", "Fineous Darkvire", "Magmus" })
end)

H.test("the first look is kept: the only dungeon stays expanded when a second one comes, the newcomer starts collapsed", function()
  local db = {}
  Fold.Open(db):Lines({ BRD })
  H.eq(shown(Fold.Open(db):Lines({ BRD, STRAT })), { "▾ Blackrock Depths", "Fineous Darkvire", "Magmus", "▸ Stratholme" })
end)

H.test("a click on a header toggles it; the choice is kept per account (in db)", function()
  local db = {}
  local fold = Fold.Open(db)
  fold:Lines({ BRD, STRAT })
  fold:Toggle("Stratholme")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▾ Stratholme", "Ezra Grimm", "Balnazzar" })
  fold:Toggle("Stratholme")
  fold:Toggle("Blackrock Depths")
  H.eq(shown(Fold.Open(db):Lines({ BRD, STRAT })), { "▾ Blackrock Depths", "Fineous Darkvire", "Magmus", "▸ Stratholme" },
    "after a reload")
end)

H.test("inside a dungeon the Hub opens with it expanded; the others keep their state", function()
  local fold = Fold.Open({})
  fold:Lines({ BRD, STRAT })
  fold:Toggle("Blackrock Depths")
  fold:Opened("Stratholme")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▾ Blackrock Depths", "Fineous Darkvire", "Magmus",
    "▾ Stratholme", "Ezra Grimm", "Balnazzar" })
end)

H.test("outside a dungeon the player's own state applies again: being inside did not change it", function()
  local db = {}
  local fold = Fold.Open(db)
  fold:Lines({ BRD, STRAT })
  fold:Opened("Stratholme")
  fold:Opened(nil)
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▸ Stratholme" })
  H.eq(db.expanded.Stratholme, false, "kept collapsed in db")
end)

H.test("the dungeon the player is in can be collapsed by a click; it stays so until the Hub opens again", function()
  local fold = Fold.Open({})
  fold:Lines({ BRD, STRAT })
  fold:Opened("Stratholme")
  fold:Toggle("Stratholme")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▸ Stratholme" })
  fold:Opened("Stratholme")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▾ Stratholme", "Ezra Grimm", "Balnazzar" })
end)

H.test("a dungeon the player is in for the first time is expanded although it is new", function()
  local fold = Fold.Open({})
  fold:Lines({ BRD, STRAT })
  fold:Opened("Scholomance")
  local SCHOLO = dungeon("Scholomance", "Kirtonos the Herald")
  H.eq(shown(fold:Lines({ BRD, STRAT, SCHOLO })), { "▸ Blackrock Depths", "▸ Stratholme", "▾ Scholomance",
    "Kirtonos the Herald" })
end)

H.test("entering a dungeon expands it; the same dungeon told again keeps a collapse made inside", function()
  local fold = Fold.Open({})
  fold:Lines({ BRD, STRAT })
  fold:Entered("Stratholme")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▾ Stratholme", "Ezra Grimm", "Balnazzar" })
  fold:Toggle("Stratholme")
  fold:Entered("Stratholme")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▸ Stratholme" }, "a new zone inside the same dungeon")
  fold:Entered(nil)
  fold:Entered("Stratholme")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▸ Blackrock Depths", "▾ Stratholme", "Ezra Grimm", "Balnazzar" },
    "out and back in")
  fold:Entered("Blackrock Depths")
  H.eq(shown(fold:Lines({ BRD, STRAT })), { "▾ Blackrock Depths", "Fineous Darkvire", "Magmus", "▸ Stratholme" },
    "another dungeon: the one left goes back to the player's own state")
end)
