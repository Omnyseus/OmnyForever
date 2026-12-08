-- Pinned Players: kept per account in NeedyGreedyDB.pins; the account's own
-- characters pinned once by themselves, friends by hand.
local H = require("harness")
local ns = H.loadCore()
local Pins = ns.Pins

io.write("Pins\n")

H.test("a player is pinned and unpinned by hand, kept in the account's saved variables", function()
  local db = {}
  local pins = Pins.Open(db)
  H.eq(pins:IsPinned("Ann"), false)
  pins:Toggle("Ann")
  H.eq({ pins:IsPinned("Ann"), Pins.Open(db):IsPinned("Ann") }, { true, true }, "kept across a reload")
  pins:Toggle("Ann")
  H.eq(pins:IsPinned("Ann"), false)
end)

H.test("a Pinned Player is the same player with or without a realm in the name", function()
  local pins = Pins.Open({})
  pins:Toggle("Omny-DieAldor")
  H.eq({ pins:IsPinned("Omny"), pins:IsPinned("Omny-DieAldor"), pins:IsPinned("Omny Bonk") }, { true, true, false })
end)

H.test("the account's own characters are pinned by themselves the first time they show up", function()
  local pins = Pins.Open({})
  pins:AutoPin({ "Omny-DieAldor", "Omny Bonk-DieAldor" })
  H.eq({ pins:IsPinned("Omny"), pins:IsPinned("Omny Bonk"), pins:IsPinned("Ann") }, { true, true, false })
end)

H.test("an own character the player unpinned stays unpinned, also after a reload", function()
  local db = {}
  local pins = Pins.Open(db)
  pins:AutoPin({ "Omny-DieAldor" })
  pins:Toggle("Omny")
  pins:AutoPin({ "Omny-DieAldor", "Bonk-DieAldor" })
  H.eq({ pins:IsPinned("Omny"), pins:IsPinned("Bonk") }, { false, true })
  pins = Pins.Open(db)
  pins:AutoPin({ "Omny-DieAldor" })
  H.eq(pins:IsPinned("Omny"), false)
end)

H.test("the own characters: every character that saw a stored Drop, and the logged-in one", function()
  local drops = { { character = "Omny-DieAldor" }, { character = "Bonk-DieAldor" }, { character = "Omny-DieAldor" }, {} }
  H.eq(Pins.OwnCharacters(drops, "Cid-DieAldor"), { "Omny-DieAldor", "Bonk-DieAldor", "Cid-DieAldor" })
  H.eq(Pins.OwnCharacters(drops, nil), { "Omny-DieAldor", "Bonk-DieAldor" })
end)

H.test("\"Pinned only\" is off until switched on, and kept for the account", function()
  local db = {}
  local pins = Pins.Open(db)
  H.eq(pins:PinnedOnly(), false)
  pins:SetPinnedOnly(true)
  H.eq(Pins.Open(db):PinnedOnly(), true)
  pins:SetPinnedOnly(false)
  H.eq(Pins.Open(db):PinnedOnly(), false)
end)
