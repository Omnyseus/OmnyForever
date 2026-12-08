-- UwUnravelator: built-in merchant buy prices (copper) of common vendor Reagents.
-- Fallback only: the injected vendor price (from a merchant the player has
-- opened) wins. Values are Classic prices from memory, not yet
-- checked on WoW Forever.
local _, ns = ...

ns.VendorPrices = {
  [3857] = 500,   -- Coal
  [2880] = 100,   -- Weak Flux
  [3466] = 2000,  -- Strong Flux
  [2320] = 10,    -- Coarse Thread
  [2321] = 100,   -- Fine Thread
  [4291] = 500,   -- Silken Thread
  [8343] = 2000,  -- Heavy Silken Thread
  [14341] = 5000, -- Rune Thread
  [3371] = 4,     -- Empty Vial
  [3372] = 40,    -- Leaded Vial
  [4289] = 50,    -- Salt
  [2324] = 25,    -- Bleach
  [2604] = 50,    -- Red Dye
  [6260] = 50,    -- Blue Dye
  [2678] = 10,    -- Mild Spices
  [2692] = 40,    -- Hot Spices
}
