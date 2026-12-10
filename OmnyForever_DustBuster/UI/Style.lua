-- DustBuster: the Omny Forever Core's flat dark Style in DustBuster's violet
-- (#A335EE, the colour of its TOC Title bracket), and the colours of the
-- Verdicts.
local _, ns = ...

ns.Style = OmnyForever.NewStyle({ accent = { 0.639, 0.208, 0.933 } })

-- The colour of each Lines color key (Core/Lines.lua) and Badge.
ns.Style.VERDICT = {
  disenchant = { 0.75, 0.45, 1 },    -- violet, a little lighter than the accent to read on dark tooltips
  vendor = { 1, 0.82, 0 },           -- gold
  auction = { 0.45, 0.8, 1 },        -- light blue
  unknown = { 0.6, 0.6, 0.6 },       -- grey
  dim = { 0.6, 0.6, 0.6 },
  old = { 1, 0.5, 0.3 },
}
