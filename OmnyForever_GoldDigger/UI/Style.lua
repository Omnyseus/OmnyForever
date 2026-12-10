-- GoldDigger: the Omny Forever Core's flat dark Style in GoldDigger's lime
-- (#B8E04A, the colour of its TOC Title bracket), with the colours of the
-- split bar's parts: money gold (#FFD100), vendor-valued items silver-grey
-- (#C7C7CF), auction-valued items Omny ice blue (#8CD3F5). No green, so they
-- do not clash with the coin letters or the Ledger's gain.
local _, ns = ...

local Style = OmnyForever.NewStyle({
  accent = { 0.722, 0.878, 0.29 },
  money = { 1, 0.82, 0 },
  vendor = { 0.78, 0.78, 0.812 },
  auction = { 0.549, 0.827, 0.961 },
  onAccent = { 0.067, 0.086, 0.039 }, -- dark text on an accent-filled button (#11160A)
})
ns.Style = Style
local C = Style.COLOR

-- The font template `preferred` when the client has it, else `fallback`: a
-- font string made from a template the client lacks has no font, and
-- setting its text errors.
function Style.Font(preferred, fallback)
  return _G[preferred] and preferred or fallback
end

-- A button filled with the accent, its label dark: the one thing to click
-- (the tab's Start Session). Otherwise as Style.Button.
function Style.PrimaryButton(parent, label, width, height, onClick)
  local b = Style.Button(parent, label, width, height, onClick)
  Style.Fill(b, C.accent, "ARTWORK") -- over the button's own fill and border
  local wash = Style.Rect(b, { 1, 1, 1, 0.18 }, "HIGHLIGHT") -- the accent wash would not show on accent
  wash:SetAllPoints()
  b.label:SetTextColor(C.onAccent[1], C.onAccent[2], C.onAccent[3])
  return b
end
