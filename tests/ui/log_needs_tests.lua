-- Decision 182 (Shweep, 9 Dec: "log should have a record of all needs and what position they were when they needed so
-- people can look back at an award and see what happened there"; then "link is fine"). Ada Brightwater, the guild
-- master, runs a Raid of 10. Mock results.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G, r = R.Start(10)
local E, C, Main = ns.Engine, ns.Codec, ns.Main

-- a call: three say Need; the lowest of them is marked Absent before the Award
local call = R.Call(ns)
local l = G.lists[call.lid]
local pos = {}
for i, pid in ipairs(l.order) do pos[pid] = i end
local byPos = {}
for _, name in ipairs(R.raiders) do byPos[#byPos + 1] = { name = name, pid = E.PlayerOfChar(G, name) } end
table.sort(byPos, function(a, b) return pos[a.pid] < pos[b.pid] end)
local top, second, gone = byPos[1], byPos[2], byPos[4]
local needs = { [top.name] = true, [second.name] = true, [gone.name] = true }
for _, n in ipairs(R.raiders) do R.Say(ns, n, needs[n] and "N" or "P") end
M.Advance(0.2)
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.5)
check(not call.open, "everyone answered")
assert(ns.Record("SetStatus", r.id, { [gone.pid] = "A" }))
M.Advance(0.2)

-- Ada gives it to the second, with a reason
Main.Render()
M.Advance(0.1)
M.Find(CrownFallMain, "^Award$", "Button")[1]:Click()
M.Advance(0.1)
CrownFallDialog.fields[1]:Type("Their main already has one")
M.Find(CrownFallDialog, "^Award$", "Button")[1]:Click()
M.Advance(0.5)
local award = Main.LastAward(G, r.id)
check(award and award.to == second.pid, "the second got it")

-- the Engine keeps who said Need with where they stood just before the Award, nothing new saved
local nd = E.Needs(G, award.id)
check(nd and nd.list == call.lid and #nd.rows == 3, "three Needs, on the item's List")
check(nd and nd.rows[1].pid == top.pid and nd.rows[1].pos == pos[top.pid] and nd.rows[1].st == "P", "the top first, at their Position then, Present")
check(nd and nd.rows[2].pid == second.pid and nd.rows[2].pos == pos[second.pid], "then the second, at theirs")
check(nd and nd.rows[3].pid == gone.pid and nd.rows[3].st ~= "P" and nd.rows[3].st ~= "W", "then the one marked Absent")
check(award.needs == nil and award.positions == nil, "the Award entry itself holds nothing new")

-- the Log: the Award is marked Worth a look, so its answers start open
Main.Open("log")
M.Advance(0.2)
local t = M.Texts(CrownFallMain)
check(t:find("Hide the answers", 1, true), "a marked Award's answers start open")
check(t:find(C.Ordinal(pos[top.pid]), 1, true) and t:find(C.Ordinal(pos[second.pid]), 1, true), "each Need with their Position")
check(t:find("Higher, passed over", 1, true), "the higher Need passed over says so")
check(t:find("Won", 1, true), "the winner says Won")
check(t:find("Absent, so they couldn't win", 1, true), "the Absent one says they couldn't win")
check(t:find("Passed:", 1, true) and t:find(byPos[3].name, 1, true), "then who passed")
M.Click(CrownFallMain, "^Hide the answers$")
M.Advance(0.1)
t = M.Texts(CrownFallMain)
check(t:find("3 said Need", 1, true) and not t:find("Higher, passed over", 1, true), "Hide folds it to its link: 3 said Need")
M.Click(CrownFallMain, "^3 said Need$")
M.Advance(0.1)
check(M.Texts(CrownFallMain):find("Higher, passed over", 1, true), "the link opens it again")

-- the next Award goes to the top Need, so it isn't marked: its link starts closed
ns.Raid.AddByHand(M.Item(19019, "Thunderfury", 5, 2, 7, "INVTYPE_WEAPON"))
M.Advance(0.5)
local call2 = R.Call(ns)
for _, n in ipairs(R.raiders) do R.Say(ns, n, n == byPos[5].name and "N" or "P") end
M.Advance(0.2)
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.5)
check(not call2.open, "the second call closed")
Main.Render()
M.Advance(0.1)
M.Click(CrownFallMain, "^Award to " .. byPos[5].name:match("^(%S+)") .. "$")
M.Advance(0.5)
Main.Open("log")
M.Advance(0.2)
t = M.Texts(CrownFallMain)
check(t:find("1 said Need", 1, true), "an unmarked Award shows its link, closed")

-- Find finds an Award by the name of someone who said Need
Main.log.find = gone.name:lower()
Main.Render()
M.Advance(0.2)
t = M.Texts(CrownFallMain)
check(t:find("Vis'kag", 1, true) and not t:find("Thunderfury", 1, true), "Find matches a Need's name")
Main.log.find = ""

-- the export's answers line gives each Need's Position
local line = C.AnswersLine(G, award.answers, E.Needs(G, award.id))
check(line and line:find(top.name .. " (" .. C.Ordinal(pos[top.pid]) .. ")", 1, true), "the export line has Positions: " .. tostring(line))
