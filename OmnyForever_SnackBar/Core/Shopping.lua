-- SnackBar: the Shopping List (pure): what is missing of each Snack up to the
-- amount the player wants of it (its Want), for Auctionator to look up.
local _, ns = ...

local Shopping = {}
ns.Shopping = Shopping

-- The name of the list in Auctionator. Written anew each time.
Shopping.LIST = "SnackBar"

-- Bind types (Enum.ItemBind) that never are at the auction house: bound on
-- pickup, quest items, bound to the account.
local NOT_SOLD = { [1] = true, [4] = true, [7] = true, [8] = true }

function Shopping.NotSold(bindType) return NOT_SOLD[bindType] == true end

-- What to do about row.missing: mail what is spare (at most `reach` of it, when
-- given: what is missing where mail goes), buy the rest.
local function finish(row, reach)
  row.notSold = Shopping.NotSold(row.bindType) -- bound: neither sold nor mailed
  row.send = row.notSold and 0 or math.min(reach or row.missing, row.spare or 0)
  row.buy = row.notSold and 0 or row.missing - row.send
  row.cost = row.buy > 0 and row.price and row.price * row.buy or nil
  return row
end

-- Works out a row { itemID, name, bindType, want, bags, bank (with the mail of
-- another character), spare = what the character you play can mail to the one
-- shopped for (0 for itself), price = of one, nil unknown, reagentWant = its
-- Want as a Reagent too, for ammunition that is a Snack }. Adds: missing =
-- the (higher) Want less what is owned, send = how many of those to mail, buy = the
-- rest, cost of the rest (nil: none, or no price known), notSold.
function Shopping.Work(row)
  row.missing = math.max(0, math.max(row.want, row.reagentWant or 0) - row.bags - row.bank)
  return finish(row)
end

-- Works out a row for several characters at once: { itemID, name, bindType,
-- price } with parts = { { name, want, owned, me = true for the character you
-- play, far = true for one your mail does not reach } }. What you own beyond your own Want is shared out in the order of
-- the parts, each item once. Adds to every part missing and send (to mail to
-- it), to yours spare; to the row the sums want and missing, and send, buy,
-- cost and notSold as Work does.
function Shopping.WorkAll(row)
  row.want, row.missing, row.spare = 0, 0, 0
  local reach = 0
  for _, part in ipairs(row.parts) do
    part.missing = math.max(0, part.want - part.owned)
    row.want, row.missing = row.want + part.want, row.missing + part.missing
    if part.me then
      part.spare = math.max(0, part.owned - part.want)
      row.spare = part.spare
    elseif not part.far then reach = reach + part.missing end
  end
  finish(row, reach)
  local left = row.send
  for _, part in ipairs(row.parts) do
    part.send = (part.me or part.far) and 0 or math.min(part.missing, left)
    left = left - part.send
  end
  return row
end

-- The Twin to buy in place of a Snack that costs `price` each (nil: no price
-- known), of twins = { { itemID, name, price, notSold } }: the cheapest one
-- that costs less, as { itemID, name, price, percent = how much less, whole
-- and at least 1 }; for a Snack without a price the cheapest Twin that has
-- one (no percent: it is at least on sale). nil when there is none.
function Shopping.Cheaper(price, twins)
  local best
  for _, t in ipairs(twins or {}) do
    if t.price and not t.notSold and (not price or t.price < price) and (not best or t.price < best.price) then best = t end
  end
  if not best then return nil end
  local percent = price and math.floor((1 - best.price / price) * 100 + 0.5) or nil
  if percent and percent < 1 then return nil end
  return { itemID = best.itemID, name = best.name, price = best.price, percent = percent }
end

-- Which food to buy for a Snack that stands for its Twins (Twins count as
-- one): of members = { { itemID, name, price, notSold } } (the Snack picked
-- among them) the cheapest one that is sold and has a price; of two alike the
-- Snack picked (`picked`, its item ID), else the lower item ID. nil when none
-- has a price: the Snack picked is then looked up itself.
function Shopping.Cheapest(picked, members)
  local best
  for _, m in ipairs(members or {}) do
    if m.price and not m.notSold then
      local better = best == nil
      if best then
        if m.price ~= best.price then better = m.price < best.price
        elseif best.itemID == picked then better = false
        else better = m.itemID == picked or m.itemID < best.itemID end
      end
      if better then best = m end
    end
  end
  return best
end

-- What to look up at the auction house of worked rows: { buy = list of { itemID,
-- name, amount } in the order of the rows, notSold = how many are missing but
-- never sold there, unnamed = how many have no name loaded yet (Auctionator
-- searches by name) }. A row with buys = { itemID, name } looks that item up.
function Shopping.Plan(rows)
  local plan = { buy = {}, notSold = 0, unnamed = 0 }
  for _, r in ipairs(rows) do
    if r.missing > 0 and r.notSold then plan.notSold = plan.notSold + 1
    else
      -- A Snack that stands for its Twins buys the cheapest of them (r.buys).
      local id, name = r.itemID, r.name
      if r.buys then id, name = r.buys.itemID, r.buys.name end
      if r.buy > 0 and not name then plan.unnamed = plan.unnamed + 1
      elseif r.buy > 0 then plan.buy[#plan.buy + 1] = { itemID = id, name = name, amount = r.buy } end
    end
  end
  return plan
end

-- Copper as text, exact so that the rows add up to the total: "2g 30s 50c",
-- "45s", "80c".
function Shopping.Money(copper)
  copper = math.floor(copper + 0.5)
  local parts = {}
  for _, coin in ipairs({ { math.floor(copper / 10000), "g" }, { math.floor(copper % 10000 / 100), "s" }, { copper % 100, "c" } }) do
    if coin[1] > 0 then parts[#parts + 1] = coin[1] .. coin[2] end
  end
  return #parts > 0 and table.concat(parts, " ") or "0c"
end

-- What to call n of the things to buy: with ammunition among them "items".
function Shopping.Noun(rows, n)
  local noun = "Snack"
  for _, r in ipairs(rows) do if r.ammo and r.buy > 0 then noun = "item" end end
  return noun .. (n == 1 and "" or "s")
end

-- Sums up worked rows: { wanted, buy = Snacks to buy, items = how many items
-- that is, send = items to mail, cost, unpriced = Snacks to buy without a price }.
function Shopping.Total(rows)
  local total = { wanted = 0, buy = 0, items = 0, send = 0, cost = 0, unpriced = 0 }
  for _, r in ipairs(rows) do
    if r.want > 0 or (r.reagentWant or 0) > 0 then total.wanted = total.wanted + 1 end
    total.send = total.send + r.send
    if r.buy > 0 then
      total.buy = total.buy + 1
      total.items = total.items + r.buy
      if r.cost then total.cost = total.cost + r.cost else total.unpriced = total.unpriced + 1 end
    end
  end
  return total
end
