local H = require("harness")
local ns = H.loadCore()
local R, Bot = ns.Rules, ns.Bot

print("Bot")

H.test("the Bot only picks playable cards", function()
  local rnd = H.rng(7)
  for _ = 1, 200 do
    for _, a in ipairs(R.CLASS_ORDER) do
      local d = R.NewDuel(a, "MAGE")
      d.players[1].res = math.floor(rnd() * 4)
      local id = Bot.Pick(d, 1, nil, rnd)
      H.eq(R.CanPlay(d, 1, id), true, a .. " " .. id)
    end
  end
end)

H.test("the Bot counters a card it can see", function()
  local d = R.NewDuel("PALADIN", "MAGE")
  H.eq(R.Card("PALADIN", Bot.Pick(d, 1, "frostbolt", H.rng(1))).type, "BLOCK")
  H.eq(R.Card("PALADIN", Bot.Pick(d, 1, "manashield", H.rng(1))).type, "CONTROL")
  H.eq(R.Card("PALADIN", Bot.Pick(d, 1, "nova", H.rng(1))).type, "ATTACK")
end)

-- Bot against Bot over every pairing of classes.
local function simulate(games, seed)
  local rnd = H.rng(seed)
  local wins, played, rounds, draws, total = {}, {}, 0, 0, 0
  for _, a in ipairs(R.CLASS_ORDER) do
    for _, b in ipairs(R.CLASS_ORDER) do
      if a ~= b then
        for _ = 1, games do
          local d = R.NewDuel(a, b)
          while not d.winner do
            local open, picks = R.OpenSeats(d), {}
            if #open == 1 then
              local o = open[1]
              picks[o] = Bot.Pick(d, o, nil, rnd)
              picks[3 - o] = Bot.Pick(d, 3 - o, picks[o], rnd)
            else
              picks[1], picks[2] = Bot.Pick(d, 1, nil, rnd), Bot.Pick(d, 2, nil, rnd)
            end
            d = R.Resolve(d, picks)
          end
          total, rounds = total + 1, rounds + d.round - 1
          played[a], played[b] = (played[a] or 0) + 1, (played[b] or 0) + 1
          if d.winner == "draw" then draws = draws + 1
          else
            local w = d.winner == 1 and a or b
            wins[w] = (wins[w] or 0) + 1
          end
        end
      end
    end
  end
  return wins, played, rounds / total, draws / total
end

H.test("balance: Bot against Bot, every class wins 40 to 60 %, Duels last 8 to 12 Rounds, few draws", function()
  local wins, played, avgRounds, drawRate = simulate(400, 2024)
  for _, class in ipairs(R.CLASS_ORDER) do
    local rate = (wins[class] or 0) / played[class]
    H.ok(rate >= 0.40 and rate <= 0.60, string.format("%s wins %.1f %%", class, rate * 100))
  end
  H.ok(avgRounds >= 8 and avgRounds <= 12, string.format("average %.1f Rounds", avgRounds))
  H.ok(drawRate < 0.08, string.format("%.1f %% draws", drawRate * 100))
end)
