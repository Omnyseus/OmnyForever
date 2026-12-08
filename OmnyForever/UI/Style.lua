-- Omny Forever: shared flat dark UI building blocks (no templates, no
-- libraries). Winter look: a cool, bluish dark base, snow-white text; each
-- Module brings its own accent (OmnyForever.NewStyle).
local Core = OmnyForever

local WHITE = "Interface\\Buttons\\WHITE8X8"

-- Shared base colours; `accent` is the Omny Forever ice blue (#8CD3F5).
local BASE = {
  bg = { 0.063, 0.075, 0.094, 0.97 },
  panel = { 0.090, 0.106, 0.133, 1 },
  button = { 0.090, 0.106, 0.133, 1 },
  title = { 0.106, 0.125, 0.157, 1 },
  line = { 0.153, 0.180, 0.220, 1 },
  track = { 0.208, 0.235, 0.275, 1 }, -- a switch that is off
  text = { 0.937, 0.957, 0.980 },
  dim = { 0.541, 0.580, 0.631 },
  faint = { 0.361, 0.392, 0.443 },
  accent = { 0.549, 0.827, 0.961 },
}

-- Item quality colours (0 = poor … 5 = legendary), independent of client APIs.
local QUALITY = {
  [0] = { 0.616, 0.616, 0.616 }, [1] = { 1, 1, 1 }, [2] = { 0.118, 1, 0 },
  [3] = { 0, 0.439, 0.867 }, [4] = { 0.639, 0.208, 0.933 }, [5] = { 1, 0.502, 0 },
}

local COIN = { g = "|cffffd100", s = "|cffc7c7cf", c = "|cffeda55f" }

-- A Style: COLOR = BASE with `overrides` (a Module's accent, extra colours)
-- on top, and the building blocks drawn in those colours.
function Core.NewStyle(overrides)
  local C = {}
  for k, v in pairs(BASE) do C[k] = v end
  for k, v in pairs(overrides or {}) do C[k] = v end

  local Style = { COLOR = C, QUALITY = QUALITY }

  function Style.Rect(frame, color, layer)
    local t = frame:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(WHITE)
    t:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    return t
  end

  function Style.Fill(frame, color, layer)
    local t = Style.Rect(frame, color, layer or "BACKGROUND")
    t:SetAllPoints()
    return t
  end

  -- 1px border; returns a setter to recolour it.
  function Style.Border(frame, color, layer)
    local lines = {}
    for i = 1, 4 do lines[i] = Style.Rect(frame, color, layer or "BORDER") end
    local top, bottom, left, right = lines[1], lines[2], lines[3], lines[4]
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT"); bottom:SetHeight(1)
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(1)
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(1)
    return function(r, g, b, a)
      for _, l in ipairs(lines) do l:SetVertexColor(r, g, b, a or 1) end
    end
  end

  function Style.Text(frame, template, color, layer)
    local fs = frame:CreateFontString(nil, layer or "OVERLAY", template or "GameFontHighlight")
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    return fs
  end

  -- Faint accent wash while the mouse is over a button.
  function Style.Highlight(button, alpha)
    local hl = Style.Rect(button, { C.accent[1], C.accent[2], C.accent[3], alpha or 0.15 }, "HIGHLIGHT")
    hl:SetAllPoints()
  end

  -- Flat button with a centred label; onClick(button) on click.
  function Style.Button(parent, label, width, height, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    Style.Fill(b, C.button)
    Style.Border(b, C.line)
    Style.Highlight(b)
    b.label = Style.Text(b, "GameFontHighlightSmall", C.text)
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
  end

  -- Pill switch with a label to its right. onChange(isOn) is called on click.
  function Style.Switch(parent, label, onChange)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(30, 16)
    local track = Style.Fill(b, C.track, "ARTWORK")
    local knob = Style.Rect(b, { 0.7, 0.7, 0.7, 1 }, "OVERLAY")
    knob:SetSize(12, 12)
    local text = Style.Text(b, "GameFontHighlightSmall", C.dim)
    text:SetPoint("LEFT", b, "RIGHT", 7, 0)
    text:SetText(label)
    b.label = text
    function b:SetOn(on)
      self.on = on
      knob:ClearAllPoints()
      if on then
        track:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
        knob:SetVertexColor(1, 1, 1, 1)
        knob:SetPoint("RIGHT", -2, 0)
        text:SetTextColor(C.text[1], C.text[2], C.text[3])
      else
        track:SetVertexColor(C.track[1], C.track[2], C.track[3], 1)
        knob:SetVertexColor(0.67, 0.67, 0.67, 1)
        knob:SetPoint("LEFT", 2, 0)
        text:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
      end
    end
    b:SetScript("OnClick", function(self)
      self:SetOn(not self.on)
      onChange(self.on)
    end)
    b:SetHitRectInsets(0, -180, -3, -3) -- the label is clickable too
    b:SetOn(false)
    return b
  end

  -- Flat tick box (a filled accent square when ticked). onChange(isTicked)
  -- is called on click; box:SetTicked(on) sets it without calling it.
  function Style.Check(parent, onChange)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    Style.Fill(b, C.panel)
    Style.Border(b, C.track)
    Style.Highlight(b, 0.25)
    local mark = Style.Rect(b, C.accent, "OVERLAY")
    mark:SetPoint("TOPLEFT", 4, -4)
    mark:SetPoint("BOTTOMRIGHT", -4, 4)
    function b:SetTicked(on)
      self.ticked = on
      mark:SetShown(on)
    end
    b:SetScript("OnClick", function(self)
      self:SetTicked(not self.ticked)
      onChange(self.ticked)
    end)
    b:SetTicked(false)
    return b
  end

  -- Square item icon with the default border cropped, on a 1px frame.
  function Style.Icon(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)
    Style.Fill(holder, C.line)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    holder.icon = icon
    return holder
  end

  -- Money text with the g / s / c letters in coin colours ("1g 20s" ->
  -- "1|cffffd100g|r 20|cffc7c7cfs|r"). Only for plain money text: a coloured
  -- text would lose its colour after the first letter.
  function Style.Coins(text)
    return (text:gsub("(%d)([gsc])%f[%A]", function(digit, letter) return digit .. COIN[letter] .. letter .. "|r" end))
  end

  return Style
end

-- The Core's own Style (ice-blue accent).
Core.Style = Core.NewStyle()
