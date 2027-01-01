-- SnackBar: where each Snack sits on the Bar (pure). Offsets in px from the
-- Bar's top left corner, x to the right, y down.
--
-- One Bar: one icon per Snack, its count and its time on the icon.
--   horizontal: [A][B][C]      vertical: [A]
--                                        [B]
-- Stacked: the Count Bar (icons with their counts) with the Timer Bar on top
-- of it: one timer per Snack, lined up with its icon.
--   horizontal: [ta][tb][tc]   vertical: [ta  ][A]
--               [A ][B ][C ]             [tb  ][B]
-- (vertical: the Timer Bar sits on the outer side, left of the icons).
-- After PER_LINE Snacks they go on in the next
-- row below, or the next column to the right (settings.grow "before": above,
-- or to the left), each with its own Timer Bar.
local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.PAD = 4 -- around the icons, inside the Bar's background
Layout.PER_LINE = 12 -- Snacks in a row (horizontal) or column (vertical); a full Setup takes two

-- The Timer Bar's thickness for icon size s: its height (horizontal) or its
-- width (vertical: room for "1h59").
function Layout.TimerSize(s, orientation)
  if orientation == "vertical" then return math.max(40, math.floor(s * 1.4 + 0.5)) end
  return math.max(12, math.floor(s * 0.45 + 0.5))
end

-- The Bar for n Snacks with settings { layout, orientation, grow, size, gap }:
-- { width, height, cells = { { x, y } (the icon), timer = { x, y, w, h }
-- (Stacked only) } }.
function Layout.Compute(settings, n)
  local s, gap, pad = settings.size, settings.gap, Layout.PAD
  local vertical = settings.orientation == "vertical"
  local stacked = settings.layout == "stacked"
  local t = stacked and Layout.TimerSize(s, settings.orientation) or 0
  local tgap = stacked and math.max(2, gap) or 0 -- between the Timer Bar and the Count Bar
  local thick = s + t + tgap -- one line across its direction
  local lineGap = stacked and gap + 4 or gap -- a Timer Bar stands apart from the icons of the line before
  local lines = math.max(1, math.ceil(n / Layout.PER_LINE))
  local cells = {}
  for i = 1, n do
    local step = ((i - 1) % Layout.PER_LINE) * (s + gap)
    local nth = math.floor((i - 1) / Layout.PER_LINE)
    if settings.grow == "before" then nth = lines - 1 - nth end -- the first line at the bottom (right)
    local line = pad + nth * (thick + lineGap)
    local cell
    if vertical then
      cell = { x = line + t + tgap, y = pad + step }
      if stacked then cell.timer = { x = line, y = cell.y, w = t, h = s } end
    else
      cell = { x = pad + step, y = line + t + tgap }
      if stacked then cell.timer = { x = cell.x, y = line, w = s, h = t } end
    end
    cells[i] = cell
  end
  local most = math.max(1, math.min(n, Layout.PER_LINE)) -- Snacks in the longest line
  local long = most * s + (most - 1) * gap
  local short = lines * thick + (lines - 1) * lineGap
  if vertical then return { width = short + 2 * pad, height = long + 2 * pad, cells = cells } end
  return { width = long + 2 * pad, height = short + 2 * pad, cells = cells }
end

-- The Bar's anchor point for a direction, an Anchor setting (the end that stays
-- put when Snacks come and go) and where further lines go: their first line
-- stays put too ("TOPLEFT", "TOP", "BOTTOMRIGHT"...).
local ALONG = {
  horizontal = { start = "LEFT", ["end"] = "RIGHT" },
  vertical = { start = "TOP", ["end"] = "BOTTOM" },
}
local ACROSS = {
  horizontal = { after = "TOP", before = "BOTTOM" },
  vertical = { after = "LEFT", before = "RIGHT" },
}
function Layout.AnchorPoint(orientation, anchor, grow)
  if orientation ~= "vertical" then orientation = "horizontal" end
  local along = ALONG[orientation][anchor] or ""
  local across = ACROSS[orientation][grow] or ACROSS[orientation].after
  return orientation == "vertical" and along .. across or across .. along
end

-- The box of the first line of a Bar that fills the box (left, right, top,
-- bottom), laid out with `settings`: what stays put when the Bar changes.
function Layout.FirstLine(settings, left, right, top, bottom)
  local one = Layout.Compute(settings, 1)
  local before = settings.grow == "before"
  if settings.orientation == "vertical" then
    local thick = math.min(one.width, right - left)
    if before then return right - thick, right, top, bottom end
    return left, left + thick, top, bottom
  end
  local thick = math.min(one.height, top - bottom)
  if before then return left, right, bottom + thick, bottom end
  return left, right, top, top - thick
end

-- The first line's box when the Bar turns from settings `old` to `new` (across,
-- down): of the line in the box only the icon at its Anchor end (its middle for
-- Center) counts. That one stays, so turning back ends where it began.
function Layout.Turn(old, new, left, right, top, bottom)
  local x, y = (left + right) / 2, (top + bottom) / 2
  local half = old.size / 2 + Layout.PAD
  if old.orientation == "vertical" then
    if new.anchor == "start" then y = top - half elseif new.anchor == "end" then y = bottom + half end
  elseif new.anchor == "start" then x = left + half
  elseif new.anchor == "end" then x = right - half end
  local one = Layout.Compute(new, 1)
  return x - one.width / 2, x + one.width / 2, y + one.height / 2, y - one.height / 2
end

-- A place { point, relPoint, x, y } held by the middle of the Bar's thickness
-- (the default place, one saved by an older SnackBar or by the layout editor)
-- held by the side of its first line instead, so further lines leave that one
-- where it is. `thick`: the Bar's thickness there (default: one line).
function Layout.Pin(p, settings, thick)
  local vertical = settings.orientation == "vertical"
  local low, high = vertical and "LEFT" or "BOTTOM", vertical and "RIGHT" or "TOP"
  if p.point:find(low) or p.point:find(high) then return p end
  if not thick then
    local one = Layout.Compute(settings, 1)
    thick = vertical and one.width or one.height
  end
  local across = ACROSS[vertical and "vertical" or "horizontal"][settings.grow] or (vertical and "LEFT" or "TOP")
  local along = p.point == "CENTER" and "" or p.point
  local d = (across == low and -1 or 1) * thick / 2
  return { point = vertical and along .. across or across .. along, relPoint = p.relPoint,
    x = p.x + (vertical and d or 0), y = p.y + (vertical and 0 or d) }
end

-- Where Bar n stands until the player moves it: the first below the middle
-- of the screen (as ever), each further one a row above the one before.
Layout.DEFAULT_Y, Layout.DEFAULT_STEP = -180, 52
function Layout.DefaultPlace(n)
  return { point = "CENTER", relPoint = "CENTER", x = 0, y = Layout.DEFAULT_Y + ((n or 1) - 1) * Layout.DEFAULT_STEP }
end

-- The box of a Bar of that size (its own units) held at place p, on a screen of w x h:
-- { left, right, top, bottom } in the screen's units.
function Layout.Box(p, width, height, scale, w, h)
  local x, y = Layout.PointOf(p.relPoint or p.point, 0, w, h, 0)
  x, y = x + p.x * scale, y + p.y * scale
  width, height = width * scale, height * scale
  local dx, dy = Layout.PointOf(p.point, 0, width, height, 0)
  return { left = x - dx, right = x - dx + width, top = y - dy + height, bottom = y - dy }
end

-- How far a box has to move to cover none of the others: x, y. Up or down (`down`, for a
-- Bar that runs down the screen: to a side), the shortest way that stays on the
-- screen, else the other way round; 0, 0 when there is no such place.
function Layout.Clear(box, others, w, h, down)
  local ROOM = 4
  local function free(dx, dy)
    for _, o in ipairs(others) do
      if box.left + dx < o.right + ROOM and box.right + dx > o.left - ROOM
        and box.bottom + dy < o.top + ROOM and box.top + dy > o.bottom - ROOM then return false end
    end
    return true
  end
  if free(0, 0) then return 0, 0 end
  local function try(across)
    local best
    for _, o in ipairs(others) do -- right beside one of them
      for _, d in ipairs(across and { o.right + ROOM - box.left, o.left - ROOM - box.right } or { o.top + ROOM - box.bottom, o.bottom - ROOM - box.top }) do
        local dx, dy = across and d or 0, across and 0 or d
        if box.left + dx >= 0 and box.right + dx <= w and box.bottom + dy >= 0 and box.top + dy <= h
          and (not best or math.abs(d) < math.abs(best)) and free(dx, dy) then best = d end
      end
    end
    return best
  end
  for _, across in ipairs({ down == true, down ~= true }) do
    local d = try(across)
    if d then return across and d or 0, across and 0 or d end
  end
  return 0, 0
end

-- A frame's offsets are in its own scale: for its place on screen to stay
-- when the scale goes from old to new, they become these.
function Layout.Rescale(x, y, old, new)
  return x * old / new, y * old / new
end

-- Where `point` of a box (left, right, top, bottom) is: x, y.
function Layout.PointOf(point, left, right, top, bottom)
  local x = (left + right) / 2
  if point:find("LEFT") then x = left elseif point:find("RIGHT") then x = right end
  local y = (top + bottom) / 2
  if point:find("TOP") then y = top elseif point:find("BOTTOM") then y = bottom end
  return x, y
end

-- The Reagent Strip ---------------------------------------------------------------------

Layout.STRIP_Y = Layout.DEFAULT_Y - Layout.DEFAULT_STEP -- its place on its own: a row below the first Bar

-- Where the Strip docks to the Bar: { point (of the Strip), relPoint (of the
-- Bar), x, y }. It stands at the end the Bar grows to (Anchor right or
-- bottom: at the other end, the one that moves), its icons in line with those
-- of the Bar's first line (Stacked: beside the Count Bar, not the Timer Bar).
-- With `empty` (the Bar shows nothing) it stands where the Bar would: at the side that
-- stays put, so in its middle for Anchor center.
function Layout.Dock(settings, empty)
  local vertical = settings.orientation == "vertical"
  local low = settings.anchor == "end" -- at the Bar's left (top) end
  local before = settings.grow == "before"
  local gap = settings.gap
  -- The timers stand above (left of) the icons: past them when the first line is the Bar's top (left) one.
  local past = settings.layout == "stacked" and not before
    and Layout.TimerSize(settings.size, settings.orientation) + math.max(2, gap) or 0
  if empty then
    local point = Layout.AnchorPoint(settings.orientation, settings.anchor, settings.grow)
    return { point = point, relPoint = point, x = vertical and past or 0, y = not vertical and past > 0 and -past or 0 }
  end
  if vertical then
    local side = before and "RIGHT" or "LEFT"
    return { point = (low and "BOTTOM" or "TOP") .. side, relPoint = (low and "TOP" or "BOTTOM") .. side,
      x = past, y = low and gap or -gap }
  end
  local side = before and "BOTTOM" or "TOP"
  return { point = side .. (low and "RIGHT" or "LEFT"), relPoint = side .. (low and "LEFT" or "RIGHT"),
    x = low and -gap or gap, y = past > 0 and -past or 0 }
end

-- Place p { point, relPoint, x, y } of a box of w x h, held by `point`
-- instead: the box stays where it is.
function Layout.Hold(p, point, w, h)
  local x0, y0 = Layout.PointOf(p.point, 0, w, h, 0)
  local x1, y1 = Layout.PointOf(point, 0, w, h, 0)
  return { point = point, relPoint = p.relPoint or p.point, x = (p.x or 0) + x1 - x0, y = (p.y or 0) + y1 - y0 }
end
