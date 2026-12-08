-- Arcade: the Duel window (640x468, movable, position per account in
-- OmnyArcadeDB.duelWindow). Top to bottom: title bar (Round, Surrender, X), the
-- opponent's panel (red stripe: health, resource, chips, their six cards for
-- reference with the last one played framed), the stage (my Pick left, theirs
-- right, and in the middle what to do now with the timer, or what just
-- happened) beside the log (grouped by Round, in plain words), my panel
-- (green stripe: health, resource, chips, and the Last Round in plain words)
-- and my hand (each card says what it beats; against an open card, whether
-- it beats that one). Before the first Round four class tiles replace stage
-- and log. Shows the player's Session (ns.App.session); actions go to it.
local _, ns = ...

local Style = ns.Style
local C = Style.COLOR
local Rules, Card, Narrate = ns.Rules, ns.Card, ns.Narrate

local Duel = {}
ns.Duel = Duel

local W, H, TITLE_H = 640, 468, 24
local PAD = 10
local PANEL_W, OPP_H, MY_H = 620, 58, 88
local STAGE_Y, STAGE_W, STAGE_H = -96, 400, 146
local MY_Y, HAND_Y = -248, -342
local LOG_W = 214
local CONFIRM_FOR = 6 -- seconds the Surrender question stays
local ME, THEM = { 0.345, 0.761, 0.490 }, { 0.898, 0.392, 0.353 } -- my side green, theirs red

local frame, roundText, surrenderBtn
local panels = {} -- [1] = mine, [2] = theirs
local stage, slots, slotLabels, banner, bannerSub, seconds, timerBar, stageBtns, confirmBtns
local logFrame, logBox, logCount
local lastTitle, lastText, classState, classSub, readyBtn
local classTiles = {}
local hand = {}
local oppCards = {}
local confirmUntil

local function S() return ns.App.session end

local function paint(fs, color) fs:SetTextColor(color[1], color[2], color[3]) end
local function hex(color) return Style.Hex(color) end

-- Position -----------------------------------------------------------------------------

local function savePosition(point, relPoint, x, y)
  if type(OmnyArcadeDB) == "table" then OmnyArcadeDB.duelWindow = { point = point, relPoint = relPoint, x = x, y = y } end
end

local function restorePosition()
  frame:ClearAllPoints()
  local p = type(OmnyArcadeDB) == "table" and OmnyArcadeDB.duelWindow
  if type(p) == "table" and p.point then
    frame:SetPoint(p.point, UIParent, p.relPoint or p.point, p.x or 0, p.y or 0)
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  end
end

-- Building ---------------------------------------------------------------------------------

-- A player's info block (306x58): class icon, name, health and resource bars, combo pips, chips.
local function newInfo(parent)
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(306, 58)
  local iconHolder = CreateFrame("Frame", nil, p)
  iconHolder:SetSize(40, 40)
  iconHolder:SetPoint("TOPLEFT", 10, -9)
  p.icon = iconHolder:CreateTexture(nil, "ARTWORK")
  p.icon:SetAllPoints()
  p.name = Style.Text(p, "GameFontHighlight", C.text)
  p.name:SetPoint("TOPLEFT", 58, -7)
  p.hp = Style.Bar(p, 150, 14)
  p.hp:SetPoint("TOPLEFT", 58, -24)
  p.hpDelta = Style.Text(p, "GameFontNormal", C.low)
  p.hpDelta:SetPoint("LEFT", p.hp, "RIGHT", 4, 0)
  p.res = Style.Bar(p, 70, 14)
  p.res:SetPoint("TOPLEFT", 232, -24)
  p.pips = {}
  for i = 1, Rules.MAX_COMBO do
    local pip = Style.Rect(p, C.track, "ARTWORK")
    pip:SetSize(10, 10)
    pip:SetPoint("TOPLEFT", 232 + (i - 1) * 13, -9)
    p.pips[i] = pip
  end
  p.chips = {}
  for i = 1, 3 do
    p.chips[i] = Style.Chip(p)
    if i == 1 then p.chips[i]:SetPoint("TOPLEFT", 58, -42)
    else p.chips[i]:SetPoint("LEFT", p.chips[i - 1], "RIGHT", 4, 0) end
  end
  return p
end

-- A panel with a side stripe (green: mine, red: theirs).
local function newPanel(y, height, side)
  local panel = CreateFrame("Frame", nil, frame)
  panel:SetSize(PANEL_W, height)
  panel:SetPoint("TOPLEFT", PAD, y)
  Style.Fill(panel, C.panel)
  Style.Border(panel, C.line)
  local stripe = Style.Rect(panel, side, "ARTWORK")
  stripe:SetPoint("TOPLEFT")
  stripe:SetPoint("BOTTOMLEFT")
  stripe:SetWidth(3)
  panel.info = newInfo(panel)
  panel.info:SetPoint("TOPLEFT")
  return panel
end

-- The opponent's six cards as small chips (100x25) for reference.
local function newOppCard(parent, i)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(100, 25)
  Style.Fill(b, C.bg)
  b.border = Style.Border(b, C.line)
  b.stripe = Style.Rect(b, C.line, "ARTWORK")
  b.stripe:SetPoint("TOPLEFT")
  b.stripe:SetPoint("BOTTOMLEFT")
  b.stripe:SetWidth(3)
  b.name = Style.Text(b, "GameFontHighlightSmall", C.text)
  b.name:SetPoint("LEFT", 7, 0)
  b.name:SetWidth(64)
  b.name:SetJustifyH("LEFT")
  b.cost = Style.Text(b, "GameFontHighlightSmall", C.dim)
  b.cost:SetPoint("RIGHT", -4, 0)
  local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", 310 + col * 103, -3 - row * 28)
  Card.WithTooltip(b, "ANCHOR_BOTTOM")
  return b
end

local function buildStage()
  stage = CreateFrame("Frame", nil, frame)
  stage:SetSize(STAGE_W, STAGE_H)
  stage:SetPoint("TOPLEFT", PAD, STAGE_Y)
  Style.Fill(stage, C.panel)
  Style.Border(stage, C.line)
  slots, slotLabels = {}, {}
  for i, x in ipairs({ 14, 286 }) do
    slots[i] = Card.New(stage)
    slots[i]:SetPoint("TOPLEFT", x, -22)
    slotLabels[i] = Style.Text(stage, "GameFontHighlightSmall", i == 1 and ME or THEM)
    slotLabels[i]:SetPoint("BOTTOM", slots[i], "TOP", 0, 4)
    slotLabels[i]:SetWidth(112) -- a long name is cut, not run into the log
    slotLabels[i]:SetWordWrap(false)
  end
  -- The middle (x 114-286): what to do now, or what just happened.
  banner = Style.Text(stage, "GameFontNormalLarge", C.text)
  banner:SetPoint("TOP", stage, "TOP", 0, -24)
  banner:SetWidth(166)
  bannerSub = Style.Text(stage, "GameFontHighlight", C.text)
  bannerSub:SetPoint("TOP", banner, "BOTTOM", 0, -6)
  bannerSub:SetWidth(166)
  bannerSub:SetJustifyV("TOP")
  seconds = Style.Text(stage, "GameFontNormalLarge", C.text)
  seconds:SetPoint("BOTTOM", stage, "BOTTOM", 0, 26)
  timerBar = Style.Bar(stage, 140, 4)
  timerBar:SetPoint("BOTTOM", stage, "BOTTOM", 0, 16)
  stageBtns = {
    Style.Button(stage, "Rematch", 110, 22, function() ns.App.Rematch() end),
    Style.Button(stage, "Close", 110, 22, function() Duel.AskClose() end),
  }
  stageBtns[1]:SetPoint("BOTTOM", stage, "BOTTOM", 0, 30)
  stageBtns[2]:SetPoint("TOP", stageBtns[1], "BOTTOM", 0, -4)
  confirmBtns = {
    Style.Button(stage, "Yes, surrender", 110, 22, function()
      confirmUntil = nil
      S():Surrender("surrender")
      Duel.Refresh()
    end),
    Style.Button(stage, "No", 110, 22, function() confirmUntil = nil; Duel.Refresh() end),
  }
  confirmBtns[1]:SetPoint("BOTTOM", stage, "BOTTOM", 0, 30)
  confirmBtns[2]:SetPoint("TOP", confirmBtns[1], "BOTTOM", 0, -4)
end

local function buildLog()
  logFrame = CreateFrame("Frame", nil, frame)
  logFrame:SetSize(LOG_W, STAGE_H)
  logFrame:SetPoint("TOPLEFT", PAD + STAGE_W + 6, STAGE_Y)
  Style.Fill(logFrame, C.panel)
  Style.Border(logFrame, C.line)
  local logTitle = Style.Text(logFrame, "GameFontHighlightSmall", C.dim)
  logTitle:SetPoint("TOPLEFT", 6, -5)
  logTitle:SetText("LOG  (mouse wheel)")
  logBox = CreateFrame("ScrollingMessageFrame", nil, logFrame)
  logBox:SetPoint("TOPLEFT", 6, -20)
  logBox:SetPoint("BOTTOMRIGHT", -6, 6)
  logBox:SetFontObject(GameFontHighlightSmall)
  logBox:SetJustifyH("LEFT")
  logBox:SetFading(false)
  logBox:SetMaxLines(300)
  logBox:EnableMouseWheel(true)
  logBox:SetScript("OnMouseWheel", function(self, delta)
    if delta > 0 then self:ScrollUp() else self:ScrollDown() end
  end)
end

local function buildClassTiles()
  for i, class in ipairs(Rules.CLASS_ORDER) do
    local t = CreateFrame("Button", nil, frame)
    t:SetSize(149, STAGE_H)
    t:SetPoint("TOPLEFT", PAD + (i - 1) * 157, STAGE_Y)
    Style.Fill(t, C.panel)
    t.border = Style.Border(t, C.line)
    Style.Highlight(t)
    local iconHolder = CreateFrame("Frame", nil, t)
    iconHolder:SetSize(36, 36)
    iconHolder:SetPoint("TOP", 0, -12)
    local icon = iconHolder:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    Style.SetClassIcon(icon, class)
    local name = Style.Text(t, "GameFontHighlight", C.text)
    name:SetPoint("TOP", iconHolder, "BOTTOM", 0, -6)
    name:SetText(Style.PlayerName(Rules.Class(class).name, class))
    local res = Style.Text(t, "GameFontHighlightSmall", Style.RESOURCE[Rules.Class(class).resource])
    res:SetPoint("TOP", name, "BOTTOM", 0, -2)
    res:SetText(Rules.Class(class).resource)
    local blurb = Style.Text(t, "GameFontDisableSmall", C.dim)
    blurb:SetPoint("TOP", res, "BOTTOM", 0, -6)
    blurb:SetWidth(133)
    blurb:SetText(Rules.Class(class).style)
    t.class = class
    t:SetScript("OnClick", function() S():SelectClass(class) end)
    classTiles[i] = t
  end
end

-- My panel's right side (x 316-612): the Last Round in plain words, or the class pick.
local function buildMyRight()
  local p = panels[1]
  lastTitle = Style.Text(p, "GameFontHighlightSmall", C.dim)
  lastTitle:SetPoint("TOPLEFT", 316, -6)
  lastText = Style.Text(p, "GameFontHighlightSmall", C.text)
  lastText:SetPoint("TOPLEFT", 316, -21)
  lastText:SetWidth(296)
  lastText:SetJustifyH("LEFT")
  lastText:SetJustifyV("TOP")
  lastText:SetHeight(62)
  classState = Style.Text(p, "GameFontNormalLarge", C.text)
  classState:SetPoint("TOPLEFT", 316, -10)
  classSub = Style.Text(p, "GameFontHighlightSmall", C.dim)
  classSub:SetPoint("TOPLEFT", 316, -34)
  classSub:SetWidth(180)
  classSub:SetJustifyH("LEFT")
  readyBtn = Style.Button(p, "Ready", 100, 26, function() S():LockClass() end)
  readyBtn:SetPoint("TOPRIGHT", -12, -30)
  classState.seconds = Style.Text(p, "GameFontNormalLarge", C.text)
  classState.seconds:SetPoint("TOPRIGHT", -12, -8)
end

local function build()
  frame = CreateFrame("Frame", "OmnyArcadeDuelWindow", UIParent)
  frame:SetSize(W, H)
  frame:SetFrameStrata("HIGH")
  frame:EnableMouse(true)
  Style.Fill(frame, C.bg)
  Style.Border(frame, C.line)
  frame:Hide()
  local bar = Style.TitleBar(frame, "Class Duel", TITLE_H)
  Style.Movable(frame, bar, savePosition)
  roundText = Style.Text(bar, "GameFontHighlightSmall", C.dim)
  roundText:SetPoint("CENTER")
  local close = Style.Button(bar, "X", 18, 18, function() Duel.AskClose() end)
  close:SetPoint("RIGHT", -4, 0)
  surrenderBtn = Style.Button(bar, "Surrender", 72, 18, function() Duel.AskSurrender() end)
  surrenderBtn:SetPoint("RIGHT", close, "LEFT", -6, 0)

  panels[2] = newPanel(-(TITLE_H + 8), OPP_H, THEM)
  for i = 1, 6 do oppCards[i] = newOppCard(panels[2], i) end
  buildStage()
  buildLog()
  buildClassTiles()
  panels[1] = newPanel(MY_Y, MY_H, ME)
  buildMyRight()
  for i = 1, 6 do
    hand[i] = Card.New(frame, function(cardId)
      if S():PickCard(cardId) then ns.App.Sound("pick") end
    end)
    hand[i]:SetPoint("TOPLEFT", PAD + (i - 1) * 104, HAND_Y)
  end

  local elapsed = 0
  frame:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.1 then return end
    elapsed = 0
    Duel.UpdateTimer()
  end)
  restorePosition()
end

-- Filling ------------------------------------------------------------------------------------

local shortName = Style.Short

local function fillInfo(info, player, name, seat, s)
  local class = player and player.class
  Style.SetClassIcon(info.icon, class)
  local classInfo = class and Rules.Class(class)
  info.name:SetText(Style.PlayerName(name, class) .. (classInfo and Style.Colored("  " .. classInfo.name, C.dim) or ""))
  local chips = {}
  if player then
    info.hp:Show(); info.res:Show()
    info.hp:SetValue(player.hp, Rules.MAX_HP, player.hp .. " / " .. Rules.MAX_HP)
    info.hp:SetColor(player.hp <= 5 and C.low or C.hp)
    info.res:SetColor(Style.RESOURCE[classInfo.resource] or C.accent)
    info.res:SetValue(player.res, classInfo.max, player.res .. " " .. classInfo.resource)
    for i, pip in ipairs(info.pips) do
      pip:SetShown(classInfo.combo == true)
      local c = i <= player.combo and C.amber or C.track
      pip:SetVertexColor(c[1], c[2], c[3], 1)
    end
    if player.openPick then chips[#chips + 1] = { player.stunImmune and "STUNNED" or "PICKS OPENLY", C.amber } end
    if (player.buff or 1) > 1 then chips[#chips + 1] = { "NEXT ATTACK x" .. player.buff, C.low } end
    local missed = seat == s.seat and s.missed or s.theirMissed
    if missed and missed > 0 then chips[#chips + 1] = { "AFK " .. missed .. "/3", C.low } end
    for _, card in ipairs(classInfo.cards) do
      if card.special and player.used[card.id] then chips[#chips + 1] = { card.name:upper() .. " USED", C.faint } end
    end
  else
    info.hp:Hide(); info.res:Hide()
    for _, pip in ipairs(info.pips) do pip:Hide() end
  end
  -- The health change of the Round just revealed, big beside the bar.
  info.hpDelta:SetText("")
  if player and s.phase == "reveal" and s.last then
    local d = player.hp - s.last.before.players[seat].hp
    if d ~= 0 then
      info.hpDelta:SetText((d > 0 and "+" or "") .. d)
      paint(info.hpDelta, d > 0 and C.hp or C.low)
    end
  end
  -- At most two chips: more would run into the cards and the Last Round.
  for i, chip in ipairs(info.chips) do
    if chips[i] and i <= 2 then chip:Set(chips[i][1], chips[i][2]); chip:Show() else chip:Hide() end
  end
end

local RESOURCE_SHORT = { Rage = "R", Mana = "M", Energy = "E" }

local function fillOppCards(s)
  local other = s.duel and s.duel.players[3 - s.seat]
  local lastPlayed = s.last and s.last.picks[3 - s.seat]
  for i, b in ipairs(oppCards) do
    local card = other and Rules.Class(other.class).cards[i]
    if card then
      local res = Rules.Class(other.class).resource
      b.class, b.cardId = other.class, card.id
      local color = Style.TYPE[card.type]
      b.stripe:SetVertexColor(color[1], color[2], color[3], 1)
      b.name:SetText(card.name)
      b.cost:SetText(card.cost == 0 and "Free" or (card.cost .. " " .. RESOURCE_SHORT[res]))
      paint(b.cost, card.cost == 0 and C.dim or Style.RESOURCE[res])
      local edge = card.id == lastPlayed and C.accent or C.line
      b.border(edge[1], edge[2], edge[3], 1)
      b:SetAlpha(Rules.CanPlay(s.duel, 3 - s.seat, card.id) and 1 or 0.35)
      b:Show()
    else
      b:Hide()
    end
  end
end

local RESULT = {
  win = { "VICTORY", "hp" }, loss = { "DEFEAT", "low" }, draw = { "DRAW", "dim" }, calledoff = { "CALLED OFF", "dim" },
}
-- Why a Duel ended early: after the loser's name (a win or loss), or after
-- "Called off: " (no result).
local REASON = {
  surrender = "surrendered", afk = "missed three Picks", closed = "left the Duel", left = "left the game",
}
local CALLED_OFF = {
  surrender = "given up before Round 1", closed = "given up before Round 1", left = "a player left the game",
  desync = "the Duels drifted apart", cheat = "a Pick did not match its Lock", noresponse = "no answer from the opponent",
}

local function setBanner(text, color, sub)
  banner:SetText(text or "")
  paint(banner, color or C.text)
  bannerSub:SetText(sub or "")
end

-- The middle of the stage while a Round runs: who has to do what.
local function roundBanner(s)
  local them = shortName(s.opponent)
  if s:CanPick() then
    if s:IAmOpen() then
      local why = s.duel.players[s.seat].stunImmune and "You are stunned: " or "You pick openly: "
      return "PICK OPENLY", C.amber, why .. them .. " sees your card first."
    end
    if s.theirs.choice then
      local card = Rules.Card(s.duel.players[3 - s.seat].class, s.theirs.choice)
      return "ANSWER", C.amber, them .. " plays " .. card.name .. ". Pick what beats it."
    end
    if s.theirs.lock then return "YOUR TURN", ME, them .. " has locked in. Your move." end
    return "YOUR TURN", ME, "Pick a card. " .. them .. " picks at the same time."
  end
  if not s.mine.lock then return "WAITING", C.dim, them .. " picks openly first, then you answer." end
  if s:TheyAreOpen() then return "WAITING", C.dim, "Your answer is locked in." end
  return "WAITING", C.dim, them .. " is still picking."
end

local function fillStage(s)
  local seat, other = s.seat, 3 - (s.seat or 1)
  local them = shortName(s.opponent)
  for _, b in ipairs(stageBtns) do b:Hide() end
  for _, b in ipairs(confirmBtns) do b:Hide() end
  slotLabels[1]:SetText("YOU")
  slotLabels[2]:SetText(them:upper())
  if confirmUntil then
    setBanner("SURRENDER?", C.low, "You lose this Duel.")
    for _, b in ipairs(confirmBtns) do b:Show() end
  end
  if (s.phase == "reveal" or s.phase == "over") and s.last then
    local last = s.last
    local beforeP = last.before.players
    local myCard = Rules.Card(beforeP[seat].class, last.picks[seat])
    local theirCard = Rules.Card(beforeP[other].class, last.picks[other])
    local beats = Rules.Beats(myCard, theirCard)
    Card.Fill(slots[1], beforeP[seat].class, last.picks[seat], { result = beats > 0 and "won" or beats < 0 and "lost" or nil })
    Card.Fill(slots[2], beforeP[other].class, last.picks[other], { result = beats < 0 and "won" or beats > 0 and "lost" or nil })
    slotLabels[1]:SetText("YOU" .. (last.auto[seat] and " (TIMEOUT)" or ""))

    if s.phase == "reveal" and not confirmUntil then
      local lines = {}
      for _, p in ipairs({ seat, other }) do
        local d = s.duel.players[p].hp - beforeP[p].hp
        local who = p == seat and "You" or them
        if d ~= 0 then lines[#lines + 1] = "|c" .. hex(d < 0 and C.low or C.hp) .. who .. " " .. (d > 0 and "+" or "") .. d .. "|r" end
        if s.duel.players[p].stunImmune and not beforeP[p].stunImmune then
          lines[#lines + 1] = "|c" .. hex(C.amber) .. (p == seat and "You are" or (them .. " is")) .. " stunned|r"
        end
      end
      setBanner(last.keyword, beats > 0 and ME or beats < 0 and THEM or C.text, table.concat(lines, "\n"))
    end
  elseif s.phase == "round" then
    if s.mine.lock then
      Card.Fill(slots[1], s.duel.players[seat].class, s.mine.choice, {})
      slotLabels[1]:SetText(s:IAmOpen() and "YOU - OPEN" or "YOU - LOCKED IN")
    else
      Card.Back(slots[1], false)
    end
    if s.theirs.choice then
      Card.Fill(slots[2], s.duel.players[other].class, s.theirs.choice, {})

    else
      Card.Back(slots[2], s.theirs.lock ~= nil)
    end
    if not confirmUntil then setBanner(roundBanner(s)) end
  else
    Card.Back(slots[1], false)
    Card.Back(slots[2], false)
    if s.phase == "challenging" then setBanner("WAITING", C.dim, "for " .. them .. " to accept.")
    else setBanner("") end
  end
  if s.phase == "over" then
    local r = RESULT[s.result] or RESULT.calledoff
    local lines = {}
    if s.duel then
      lines[#lines + 1] = (s.duel.round - 1) .. " Rounds, " .. math.max(0, s.duel.players[seat].hp) .. " health left"
    end
    if s.result == "calledoff" then
      lines[#lines + 1] = "Called off: " .. (CALLED_OFF[s.endReason] or tostring(s.endReason))
    elseif s.endReason and REASON[s.endReason] then
      lines[#lines + 1] = (s.result == "win" and them or "You") .. " " .. REASON[s.endReason]
    end
    setBanner(r[1], C[r[2]], table.concat(lines, "\n"))
    for _, b in ipairs(stageBtns) do b:Show() end
    local inv = s.incoming
    local rematchFromThem = inv and ns.Session.SameName(inv.from, s.opponent)
    stageBtns[1].label:SetText(s.opponent == ns.Practice.BOT and "Play again" or rematchFromThem and "Accept rematch" or "Rematch")
  end
end

local function fillHand(s)
  local class = (s.phase == "class") and s.myClass or (s.duel and s.duel.players[s.seat].class) or s.myClass
  local cards = Rules.Class(class).cards
  local canPick = s.phase == "round" and s:CanPick()
  local versus = canPick and s.theirs.choice and Rules.Card(s.duel.players[3 - s.seat].class, s.theirs.choice) or nil
  for i, f in ipairs(hand) do
    local card = cards[i]
    local state, why = "dim", nil
    if s.phase == "class" then state = "plain"
    elseif s.phase == "round" then
      if s.mine.lock then state = s.mine.choice == card.id and "picked" or "dim"
      else
        local ok, reason = Rules.CanPlay(s.duel, s.seat, card.id)
        if not ok then state, why = "disabled", reason
        elseif canPick then state = "playable"
        else state = "dim" end
      end
    end
    Card.Fill(f, class, card.id, { state = state, why = why, versus = versus })
  end
end

-- The narrated lines of a revealed Round, coloured by side (the log also
-- says who did not pick in time).
local function narrated(s, entry, withTimeouts)
  local them = shortName(s.opponent)
  local out = {}
  local other = 3 - s.seat
  -- (the Last Round panel leaves out my own timeout: my slot label says TIMEOUT)
  if withTimeouts and entry.auto[s.seat] then out[#out + 1] = "|c" .. hex(ME) .. "You did not pick in time: automatic Block.|r" end
  if entry.auto[other] then out[#out + 1] = "|c" .. hex(THEM) .. them .. " did not pick in time: automatic Block.|r" end
  for _, line in ipairs(Narrate.Lines(entry.events, s.seat, them)) do
    local color = line.side == "me" and ME or line.side == "them" and THEM or C.dim
    out[#out + 1] = "|c" .. hex(color) .. line.text .. "|r"
  end
  return out
end

local function fillLog(s)
  if logCount == #s.log then return end
  if not logCount or logCount > #s.log then
    logBox:Clear()
    logBox:AddMessage("|c" .. hex(C.dim) .. "Both pick in secret, then both cards are revealed. Attack beats Control, "
      .. "Control beats Block, Block beats Attack; a Focus is weak to Attacks.|r")
    logCount = 0
  end
  for i = logCount + 1, #s.log do
    local entry = s.log[i]
    logBox:AddMessage(" ")
    logBox:AddMessage("|c" .. hex(C.accent) .. "Round " .. entry.round .. " - " .. entry.keyword .. "|r")
    for _, line in ipairs(narrated(s, entry, true)) do logBox:AddMessage(line) end
  end
  logCount = #s.log
end

-- My panel's right side: the class pick before Round 1, else the Last Round.
local function fillMyRight(s)
  local classPick = s.phase == "class"
  for _, w in ipairs({ classState, classSub, classState.seconds }) do w:SetShown(classPick) end
  readyBtn:SetShown(classPick and not s.mine.lock)
  lastTitle:SetShown(not classPick)
  lastText:SetShown(not classPick)
  local them = shortName(s.opponent)
  if classPick then
    if s.mine.lock then classState:SetText("Waiting for " .. them .. "...")
    else classState:SetText("Choose your class") end
    classSub:SetText(s.theirs.lock and (them .. " is ready.") or ("Hidden from " .. them .. " until both are ready."))
    return
  end
  if s.last then
    lastTitle:SetText("LAST ROUND (" .. s.last.round .. "): " .. s.last.keyword)
    lastText:SetText(table.concat(narrated(s, s.last), "\n"))
  else
    lastTitle:SetText("LAST ROUND")
    lastText:SetText("|c" .. hex(C.dim) .. "Nothing yet. What happens each Round shows here.|r")
  end
end

-- Refresh ------------------------------------------------------------------------------------

function Duel.Refresh()
  if not frame or not frame:IsShown() then return end
  local s = S()
  if not s:InDuel() then confirmUntil = nil end
  local classPick = s.phase == "class"
  for _, t in ipairs(classTiles) do
    t:SetShown(classPick)
    local edge = t.class == s.myClass and C.accent or C.line
    t.border(edge[1], edge[2], edge[3], 1)
  end
  stage:SetShown(not classPick)
  logFrame:SetShown(not classPick)
  roundText:SetText(s:InDuel() and s.duel and ("Round " .. s.duel.round) or "")
  surrenderBtn:SetShown(s:InDuel() and not (s.duel and s.duel.winner))

  local mine = s.duel and s.duel.players[s.seat]
  local theirs = s.duel and s.duel.players[3 - s.seat]
  fillInfo(panels[1].info, mine, ns.Game.Me() or "You", s.seat, s)
  fillInfo(panels[2].info, theirs, shortName(s.opponent), 3 - (s.seat or 1), s)
  if classPick or not mine then
    -- Before Round 1 (and after a Duel called off then) the own class is the one picked.
    Style.SetClassIcon(panels[1].info.icon, s.myClass)
  end
  if classPick then
    panels[2].info.name:SetText(shortName(s.opponent) .. Style.Colored(s.theirs.lock and "  Ready" or "  Choosing...", C.dim))
  end
  fillOppCards(s)
  if not classPick then fillStage(s) end
  fillHand(s)
  fillLog(s)
  fillMyRight(s)
  Duel.UpdateTimer()
end

function Duel.UpdateTimer()
  if not frame or not frame:IsShown() then return end
  local s = S()
  if confirmUntil and ns.Game.Now() >= confirmUntil then
    confirmUntil = nil
    Duel.Refresh()
    return
  end
  local left = s.deadline and (s.phase == "class" or s.phase == "round") and not s.mine.lock and (s.deadline - ns.Game.Now())
  local text = left and tostring(math.ceil(math.max(0, left))) or ""
  local color = left and left < 10 and C.low or C.text
  seconds:SetText(s.phase == "round" and not confirmUntil and text or "")
  paint(seconds, color)
  classState.seconds:SetText(s.phase == "class" and text or "")
  paint(classState.seconds, color)
  if left and s.phase == "round" and not confirmUntil then
    timerBar:Show()
    timerBar:SetValue(math.max(0, left), ns.Session.PICK_TIME)
    timerBar:SetColor(left < 10 and C.low or C.accent)
  else
    timerBar:Hide()
  end
end

-- Leaving --------------------------------------------------------------------------------------

function Duel.AskSurrender()
  if not S():InDuel() then return end
  -- Before Round 1 there is nothing to lose: the Duel is just called off.
  if S().phase == "class" then
    S():Surrender("surrender")
    return Duel.Refresh()
  end
  confirmUntil = ns.Game.Now() + CONFIRM_FOR
  Duel.Refresh()
end

-- The X / Close: asks first while a Duel runs, else closes.
function Duel.AskClose()
  if S():InDuel() then return Duel.AskSurrender() end
  Duel.Leave()
end

-- Closes the window (a running Duel is given up: Session:Close).
function Duel.Leave()
  S():Close()
  frame:Hide()
  logCount = nil
  ns.App.AfterClose()
end

function Duel.Show()
  if not frame then build() end
  if not frame:IsShown() then logCount = nil end
  frame:Show()
  Duel.Refresh()
end

function Duel.Hide()
  if frame then frame:Hide() end
end

function Duel.IsShown() return frame ~= nil and frame:IsShown() end
