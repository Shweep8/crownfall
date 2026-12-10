-- Decisions 187 and 190 (Shweep, 9 Dec, with a screenshot of the Award confirm: "when a situation happens where Loot
-- Master is awarding someone other than who was highest and is supposed to, ask here for a reason to be written for the
-- override - it is required to be entered"; then, with a screenshot of Award Without Suicide: "this 'given to' should
-- auto-fill from those present in the raid as you type"). Ada, the guild master, runs the Raid. Mock results.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G, r = R.Start(10)
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local call = R.Call(ns)
local l = G.lists[call.lid]
local pos = {}
for i, pid in ipairs(l.order) do pos[pid] = i end
local needers = {}
for _, name in ipairs(R.raiders) do needers[#needers + 1] = { name = name, pid = E.PlayerOfChar(G, name) } end
table.sort(needers, function(a, b) return pos[a.pid] < pos[b.pid] end)
local high, low = needers[1], needers[3]
for _, n in ipairs(R.raiders) do R.Say(ns, n, (n == high.name or n == low.name) and "N" or "P") end
M.Advance(0.2)
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.5)
check(not call.open, "everyone answered, so the call closed")
check(E.TopBidder(G, call.e) == high.pid, "the higher of the two Needs is the top bidder")

-- the Engine: an Award past the top bidder needs a reason
local e0, why0 = E.Award(G, ns.Ctx(), r.id, call.key, call.lid, low.pid, E.Bidders(G, call.e), nil)
check(not e0 and why0 == "needs-why", "an Award past the top bidder with no reason is refused (" .. tostring(why0) .. ")")
local e1, why1 = E.Award(G, ns.Ctx(), r.id, call.key, call.lid, low.pid, E.Bidders(G, call.e), nil, "   ")
check(not e1 and why1 == "needs-why", "and spaces aren't a reason")
check(Main.Why("needs-why") == "Say why first. They aren't the top bidder.", "the reason in plain words")

-- the bid panel: Award beside the lower bidder asks why, and waits for it
Main.Render()
M.Advance(0.1)
local award = M.Find(CrownFallMain, "^Award$", "Button")[1]
check(award ~= nil, "the lower bidder has an Award button")
award:Click()
M.Advance(0.1)
local dlg = CrownFallDialog
check(dlg:IsShown() and M.Texts(dlg):find("is the top bidder", 1, true), "it says who the top bidder is")
local ask = string.format("Why %s and not %s? Raiders can see it in the Log.", E.First(E.PlayerName(G, low.pid)), E.First(E.PlayerName(G, high.pid)))
check(M.Texts(dlg):find(ask, 1, true) ~= nil, "and asks why: " .. ask)
local go = M.Find(dlg, "^Award$", "Button")[1]
check(go and go.enabled == false and go.tipText == "Say why first. They aren't the top bidder.", "Award waits for a reason, and its tooltip says so")
go:Click()
M.Advance(0.1)
check(dlg:IsShown() and not G.settled[call.key], "pressing it anyway does nothing")
dlg.fields[1]:Type("Their main already has one")
check(go.enabled ~= false, "with a reason, Award can go")
go:Click()
M.Advance(0.5)
local e = Main.LastAward(G, r.id)
check(e and e.k == "award" and e.to == low.pid, "the lower bidder got it")
check(e and e.note == "Their main already has one", "the reason is kept with the Award (" .. tostring(e and e.note) .. ")")
local line = C.Describe(G, e)
check(line:find("Reason: Their main already has one", 1, true) ~= nil, "the Log line says the reason: " .. line)
local marks = C.MarkWords(G, E.Marks(G, e.id))
check(marks[1] and marks[1]:find("Reason: Their main already has one", 1, true) ~= nil, "and so does its Worth a look mark: " .. tostring(marks[1]))

ns.Raid.AddByHand(M.Item(19019, "Thunderfury", 5, 2, 7, "INVTYPE_WEAPON"))
M.Advance(0.5)

-- Given to fills in names from the raid as you type (decision 190)
local up = E.UpNow(G, r.id)
check(up ~= nil, "another item is up")
Main.NoSuicide(G, r, up)
M.Advance(0.1)
local given = dlg.fields[2]
check(given.hintText == "Start typing a name", "Given to says names fill in")
given:Type("raa")
check(given:GetText() == "Raaa Moss", "typing raa fills in a Present Player's name (" .. tostring(given:GetText()) .. ")")
given:Type("raa")
check(given:GetText() == "raa", "Backspace over the filled part leaves what was typed")
given:Type("raab")
check(given:GetText() == "Raab Moss", "typing on picks the next name that fits (" .. tostring(given:GetText()) .. ")")
given:Type("zz")
check(given:GetText() == "zz", "a name nobody in the raid has stays as typed")
dlg.choices[1]:Click()
dlg.fields[1]:Type("Nobody needed it")
given:Type("raab")
M.Click(dlg, "^Award Without Suicide$")
M.Advance(0.3)
local nos = Main.LastAward(G, r.id)
check(nos and nos.k == "award-no-suicide" and nos.to == "Raab Moss" and nos.note == "Passed. Nobody needed it", "Award Without Suicide keeps the filled name and the note")
