-- GoldDigger: the split bar's arithmetic (pure). The bar shows the parts of
-- a Haul (Session.Split: money, vendor-valued items, auction-valued items)
-- side by side, each as wide as its share of the Haul.
local _, ns = ...

local Split = {}
ns.Split = Split

-- The parts in the order they are drawn, left to right.
Split.PARTS = { "money", "vendor", "auction" }

-- How wide each part of `split` ({ money, vendor, auction } in copper) is
-- drawn in a bar `width` px wide with `gap` px between two parts, as whole
-- pixels: { money, vendor, auction }. A part of 0 copper is 0 wide (not
-- drawn, and no gap for it); the parts drawn and the gaps between them add
-- up to the width exactly. Each part drawn is at least 1 px wide, however
-- small, so that it is seen: it gets that pixel first, the rest of the
-- width is shared by the copper, and the pixels left over by rounding down
-- go to the parts that lost the most by it (of equal losses, the one more
-- to the left). An empty Haul gives every part 0 (the bar shows its track).
function Split.Widths(split, width, gap)
  local widths, shown, total = {}, {}, 0
  for _, part in ipairs(Split.PARTS) do
    widths[part] = 0
    local copper = split[part] or 0
    if copper > 0 then
      shown[#shown + 1] = part
      total = total + copper
    end
  end
  if #shown == 0 then return widths end
  local rest = math.max(0, width - (#shown - 1) * gap - #shown) -- after the gaps and the first pixel of each part
  local left, losses = rest, {}
  for i, part in ipairs(shown) do
    local exact = rest * split[part] / total
    widths[part] = 1 + math.floor(exact)
    left = left - math.floor(exact)
    losses[i] = { part = part, loss = exact - math.floor(exact), order = i }
  end
  table.sort(losses, function(a, b)
    if a.loss ~= b.loss then return a.loss > b.loss end
    return a.order < b.order
  end)
  for i = 1, left do widths[losses[i].part] = widths[losses[i].part] + 1 end
  return widths
end
