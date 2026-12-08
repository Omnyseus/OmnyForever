-- Omny Forever: keeps a saved window position on screen. Pure Lua, no client
-- calls. A position is { point, relPoint, x, y } as SetPoint takes it with
-- UIParent as the anchor frame.
local _, ns = ...

local Position = {}
ns.Position = Position

-- Where an anchor point sits on a box, as fractions of its width and height
-- from the bottom left.
local function fractions(point)
  point = point or "CENTER"
  local fx = point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5
  local fy = point:find("BOTTOM") and 0 or point:find("TOP") and 1 or 0.5
  return fx, fy
end

-- The same position, moved just enough that a w x h window placed by it lies
-- on a screenW x screenH screen (a window larger than the screen keeps its
-- left and top edge on screen).
function Position.Clamp(pos, screenW, screenH, w, h)
  local fx, fy = fractions(pos.point)
  local rx, ry = fractions(pos.relPoint or pos.point)
  local x, y = pos.x or 0, pos.y or 0
  local left = rx * screenW + x - fx * w
  local top = ry * screenH + y + (1 - fy) * h
  -- Right edge first, then the left edge wins; bottom edge first, then the top wins.
  local newLeft = math.max(0, math.min(left, screenW - w))
  local newTop = math.min(screenH, math.max(top, h))
  return {
    point = pos.point,
    relPoint = pos.relPoint or pos.point,
    x = x + newLeft - left,
    y = y + newTop - top,
  }
end
