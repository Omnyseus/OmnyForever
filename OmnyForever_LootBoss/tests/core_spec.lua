-- The pure Core: Log Lines as plain text, the Log and the Quest Flags.
local H = require("harness")
local ns = H.loadCore()
local Text, Log, Flags = ns.Text, ns.Log, ns.Flags

print("Text")

H.test("a link becomes its name and its kind and number, colours go", function()
  local link = "|cff0070dd|Hitem:213168::::::::60:::::|h[Tarnished Undermine Real]|h|r"
  H.eq(Text.Plain("You receive loot: " .. link .. "x2."), "You receive loot: [Tarnished Undermine Real]{item:213168}x2.")
end)

H.test("currency links, textures, stray pipes and line breaks become plain", function()
  H.eq(Text.Plain("|Hcurrency:3008:0|h[Real]|h |TInterface\\Icons\\X:0|t a|b\nc"), "[Real]{currency:3008}  a/b c")
end)

H.test("values: secret, nil, numbers, booleans, tables", function()
  local SECRET = {}
  local isSecret = function(v) return v == SECRET end
  H.eq(Text.Value(SECRET, isSecret), "<secret>")
  H.eq(Text.Value(nil, isSecret), "nil")
  H.eq(Text.Value(52, isSecret), "52")
  H.eq(Text.Value(false, isSecret), "false")
  H.eq(Text.Value({}, isSecret), "<table>")
end)

H.test("a Line: stamp, tag, key=value pairs, values with spaces quoted, nil written", function()
  H.eq(Text.Line("12-07 21:14:05", "ENCOUNTER_END", { { "id", 1443 }, { "name", "Mor Grayhoof" }, { "x", nil } }),
    '12-07 21:14:05 ENCOUNTER_END id=1443 name="Mor Grayhoof" x=nil')
end)

H.test("number lists are cut after max with the rest counted", function()
  H.eq(Text.Numbers({ 1, 2, 3, 4 }, 2), "1,2,...(+2)")
  H.eq(Text.Numbers({ 5, 6 }, 10), "5,6")
  H.eq(Text.Numbers({}, 10), "")
end)

print("Log")

H.test("a fresh Log does not collect: lines added are not kept", function()
  local db = {}
  local log = Log.Open(db)
  log:Add("a")
  H.eq(log:Collecting(), false)
  H.eq(log:Count(), 0)
  H.eq(log:Export({ "HEAD" }), "HEAD")
end)

H.test("switched on, the Log collects, and a Log opened again on the same db still collects", function()
  local db = {}
  Log.Open(db):SetCollecting(true)
  local log = Log.Open(db)
  log:Add("a")
  H.eq(log:Collecting(), true)
  H.eq(log:Count(), 1)
end)

H.test("switched off, the Log keeps its lines but adds no more", function()
  local db = {}
  local log = Log.Open(db)
  log:SetCollecting(true)
  log:Add("a")
  log:SetCollecting(false)
  log:Add("b")
  H.eq(log:Collecting(), false)
  H.eq(log:Export({ "HEAD" }), "HEAD\na")
end)

H.test("lines are kept in the db in order and exported after the header", function()
  local db = { collect = true }
  local log = Log.Open(db)
  log:Add("a")
  log:Add("b")
  H.eq(db.log, { "a", "b" })
  H.eq(log:Count(), 2)
  H.eq(log:First(), "a")
  H.eq(log:Export({ "HEAD" }), "HEAD\na\nb")
end)

H.test("an existing Log is opened again (after a reload)", function()
  local db = { log = { "old" }, dropped = 0, collect = true }
  Log.Open(db):Add("new")
  H.eq(db.log, { "old", "new" })
end)

H.test("only the newest MAX lines stay; the dropped ones are counted and named in the Export", function()
  local max = Log.MAX
  Log.MAX = 2
  local db = { collect = true }
  local log = Log.Open(db)
  for _, l in ipairs({ "a", "b", "c" }) do log:Add(l) end
  Log.MAX = max
  H.eq(db.log, { "b", "c" })
  H.eq(log:Dropped(), 1)
  H.eq(log:Export({ "HEAD" }), "HEAD\n(1 older lines dropped)\nb\nc")
end)

H.test("the Log keeps at most 1500 lines", function()
  local db = { collect = true }
  local log = Log.Open(db)
  for i = 1, 1501 do log:Add("line " .. i) end
  H.eq(log:Count(), 1500)
  H.eq(log:Dropped(), 1)
  H.eq(log:First(), "line 2")
end)

H.test("a Log longer than MAX (an older, bigger cap) is cut when opened, even while not collecting", function()
  local db = { log = { "a", "b", "c" }, dropped = 0 }
  local max = Log.MAX
  Log.MAX = 2
  local log = Log.Open(db)
  Log.MAX = max
  H.eq(db.log, { "b", "c" })
  H.eq(log:Dropped(), 1)
end)

H.test("Clear empties the Log", function()
  local db = { collect = true }
  local log = Log.Open(db)
  log:Add("a")
  log:Clear()
  H.eq(log:Count(), 0)
  H.eq(log:Dropped(), 0)
end)

print("Flags")

H.test("Diff names the added and removed ids, sorted", function()
  local added, removed = Flags.Diff(Flags.Set({ 1, 5, 9 }), Flags.Set({ 9, 7, 1, 3 }))
  H.eq(added, { 3, 7 })
  H.eq(removed, { 5 })
end)

H.test("Set skips what is no number; List sorts", function()
  H.eq(Flags.List(Flags.Set({ 4, "x", 2 })), { 2, 4 })
end)
