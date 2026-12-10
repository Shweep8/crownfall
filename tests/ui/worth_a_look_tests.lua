-- Worth a look (decision 168; Shweep, 9 Dec: "approve with all seven"). The Log marks entries that left the usual path:
-- A1 an Award past a higher bidder who could win, A2 an Award to someone who didn't say Need, A3 an Award Without
-- Suicide while someone said Need, A4 a move up of the recorder's own Player or an Undo of an Award they won, A5 any
-- other move up by hand, A6 an Undo after the Raid ended or after a later Award on the same List, A7 Reset bids after a
-- Need. Usual entries get none: a fair Award, an LC item's pick, a move down, an Undo straight after its Award. The tag
-- shows the reasons on hover, an undone entry's is dimmed, and the Filter's Worth a look shows only those, with a
-- chip. A raid of 10 from raid_night.lua; Ada Brightwater records. Mock results, not the real game.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G, r = R.Start(10)
local E, C, UI = ns.Engine, ns.Codec, ns.UI
local Main = ns.Main
local lid = E.SetLists(G, r.set)[1].id
local listName = G.lists[lid].name
local function pid(name) return E.PlayerOfChar(G, name) end
local function pname(p) return E.PlayerName(G, p) end
local ada = pid("Ada Brightwater")
local function kinds(e)
	local out = {}
	for _, m in ipairs(e and E.Marks(G, e.id) or {}) do out[#out + 1] = m.k end
	return table.concat(out, ",")
end
local function words(e) return table.concat(C.MarkWords(G, e and E.Marks(G, e.id) or {}), " | ") end
-- the Present raiders other than Ada, top of the List first
local function present()
	local out = {}
	for _, p in ipairs(G.lists[lid].order) do
		if r.status[p] == "P" and p ~= ada then out[#out + 1] = p end
	end
	return out
end
local n = 0
local function item()
	n = n + 1
	ns.Raid.AddByHand(M.Item(19000 + n, "Test Blade " .. n, 4, 2, 7, "INVTYPE_WEAPON"))
	M.Advance(0.3)
	return E.UpNow(G, r.id)
end
local function said(a, ...)
	local out = {}
	for _, p in ipairs({ ... }) do out[#out + 1] = { p = p, a = a } end
	return out
end
local function award(winner, answers, lc)
	local up = item()
	if lc then check(ns.Record("MarkLC", { id = up.item.id, link = up.item.link, name = up.item.name }, true) ~= nil, "the item is LC") end
	local e, why = ns.Record("Award", r.id, up.key, lid, winner, nil, answers)
	check(e ~= nil, "an Award is recorded (" .. tostring(why) .. ")")
	M.Advance(0.2)
	return e
end
local function undo(e)
	local u, why = ns.Record("Undo", e.id)
	check(u ~= nil, "an Undo is recorded (" .. tostring(why) .. ")")
	M.Advance(0.2)
	return u
end

-- ---------------------------------------------------------------- A1, A2 and the Awards left alone
local p = present()
local fair = award(p[1], said("N", p[1], p[2]))
check(E.Marks(G, fair.id) == nil, "a fair Award, to the higher of two Needs, gets no mark (" .. kinds(fair) .. ")")

p = present()
local a1 = award(p[3], said("N", p[1], p[3]))
check(kinds(a1) == "higher", "A1: an Award past a higher bidder is marked (" .. kinds(a1) .. ")")
check(words(a1) == string.format("Higher on the %s List, %s said Need.", listName, pname(p[1])), "A1 says who: " .. words(a1))

p = present()
local a1two = award(p[4], said("N", p[2], p[1], p[4]))
check(words(a1two) == string.format("Higher on the %s List, %s and %s said Need.", listName, pname(p[1]), pname(p[2])),
	"A1 with two names, top of the List first: " .. words(a1two))

p = present()
local a1many = award(p[6], said("N", p[1], p[2], p[3], p[4], p[5], p[6]))
check(words(a1many) == string.format("Higher on the %s List, %s, %s, %s and 2 more said Need.", listName, pname(p[1]), pname(p[2]), pname(p[3])),
	"A1 with five names shows three and how many more: " .. words(a1many))

-- an Absent Player can't win, so passing them over is the usual path
local abby = pid("Abby Moss")
local up1 = ns.Record("Move", lid, abby, -40, "Testing the top")
M.Advance(0.2)
check(E.IndexOf(G.lists[lid].order, abby) == 1, "Abby, who's Absent, is moved to the top")
check(kinds(up1) == "up", "A5: a move up by hand is marked (" .. kinds(up1) .. ")")
check(words(up1) == 'Moved up by hand, with the reason "Testing the top".', "A5 says the reason: " .. words(up1))
p = present()
local absent = award(p[1], said("N", abby, p[1]))
check(E.Marks(G, absent.id) == nil, "passing over an Absent bidder gets no mark (" .. kinds(absent) .. ")")

p = present()
local lc = award(p[3], said("N", p[1], p[3]), true)
check(E.Marks(G, lc.id) == nil, "an LC item given to a lower bidder is the loot council's pick: no mark (" .. kinds(lc) .. ")")

p = present()
local a2 = award(p[1], said("N", p[2]))
check(kinds(a2) == "not-bidder", "A2: an Award to someone who didn't say Need is marked (" .. kinds(a2) .. ")")
check(words(a2) == string.format("%s didn't say Need for this item.", pname(p[1])), "A2 says who: " .. words(a2))

-- an Award saved with its bidders only, as early betas did, is read the same way
p = present()
local upB = item()
local oldStyle = ns.Record("Award", r.id, upB.key, lid, p[2], { p[1], p[2] }, nil, "Testing an older entry")
M.Advance(0.2)
check(kinds(oldStyle) == "higher", "an Award with bidders and no answers is read from its bidders (" .. kinds(oldStyle) .. ")")
local upC = item()
local bare = ns.Record("Award", r.id, upC.key, lid, present()[1], nil, nil)
M.Advance(0.2)
check(E.Marks(G, bare.id) == nil, "an Award with neither gets no mark")

-- ---------------------------------------------------------------- A3 and A7
p = present()
local upA3 = item()
local a3 = ns.Record("AwardNoSuicide", r.id, upA3.key, "Sharded. Nobody here could use it", nil, said("N", p[2]))
M.Advance(0.2)
check(kinds(a3) == "no-list", "A3: an Award Without Suicide while someone said Need is marked (" .. kinds(a3) .. ")")
check(words(a3) == string.format("%s said Need, but this went out without the List.", pname(p[2])), "A3 says who: " .. words(a3))
local upPass = item()
local passed = ns.Record("AwardNoSuicide", r.id, upPass.key, "Passed. Nobody needed it", nil, said("P", p[1], p[2]))
M.Advance(0.2)
check(E.Marks(G, passed.id) == nil, "a passed item, nobody saying Need, gets no mark")
local upAbs = item()
local onlyAbsent = ns.Record("AwardNoSuicide", r.id, upAbs.key, "Sharded. Nobody here could use it", nil, said("N", abby))
M.Advance(0.2)
check(E.Marks(G, onlyAbsent.id) == nil, "only an Absent Player said Need: no mark")

local upR = item()
local a7 = ns.Record("ResetBids", r.id, upR.key, said("N", p[1], p[2]))
M.Advance(0.2)
check(kinds(a7) == "reset", "A7: Reset bids after a Need is marked (" .. kinds(a7) .. ")")
check(words(a7) == string.format("Reset after %s and %s said Need.", pname(p[1]), pname(p[2])), "A7 says who: " .. words(a7))
local resetPass = ns.Record("ResetBids", r.id, upR.key, said("P", p[1]))
M.Advance(0.2)
check(E.Marks(G, resetPass.id) == nil, "Reset bids with only Passes gets no mark")
ns.Record("AwardNoSuicide", r.id, upR.key, "Passed. Nobody needed it", nil, {})
M.Advance(0.2)

-- ---------------------------------------------------------------- A4, A5 and the moves left alone
local down = ns.Record("Move", lid, ada, 3, "Missed a week")
M.Advance(0.2)
check(down and E.Marks(G, down.id) == nil, "a move down gets no mark")
local own = ns.Record("Move", lid, ada, -2, "Back where I was")
M.Advance(0.2)
check(kinds(own) == "own-up", "A4: moving your own place up is marked (" .. kinds(own) .. ")")
check(words(own) == string.format("%s moved their own place up.", own.rec), "A4 says who: " .. words(own))

-- ---------------------------------------------------------------- A4 and A6: Awards taken back
local adaWin = award(ada, said("N", ada))
local tookOwn = undo(adaWin)
check(kinds(tookOwn) == "own-took-back", "A4: taking back an Award your own Player won is marked (" .. kinds(tookOwn) .. ")")
check(words(tookOwn) == string.format("%s took back an Award they won.", tookOwn.rec), "A4 says who: " .. words(tookOwn))

p = present()
local misclick = award(p[1], said("N", p[1]))
local fixed = undo(misclick)
check(E.Marks(G, fixed.id) == nil, "an Undo straight after its Award is a misclick fixed: no mark (" .. kinds(fixed) .. ")")

p = present()
local first = award(p[1], said("N", p[1]))
local second = award(present()[1], said("N", present()[1]))
local backSecond = undo(second)
check(E.Marks(G, backSecond.id) == nil, "taking back the last Award gets no mark")
local backFirst = undo(first)
check(kinds(backFirst) == "late-award", "A6: taking back an Award after a later one on the same List is marked (" .. kinds(backFirst) .. ")")
check(words(backFirst) == string.format("Taken back after a later Award on the %s List.", listName), "A6 says which List: " .. words(backFirst))

-- an undone Award keeps its mark
p = present()
local undoneA1 = award(p[2], said("N", p[1], p[2]))
undo(undoneA1)
check(G.undone[undoneA1.id] and kinds(undoneA1) == "higher", "an undone Award keeps its mark")

-- ---------------------------------------------------------------- the Log page
local function tagFrames()
	local out, seen = {}, {}
	local function walk(f)
		if not f.shown or seen[f] then return end
		seen[f] = true
		if f.tipTitle == "Worth a look" and f.text and f.text.text == "Worth a look" then out[#out + 1] = f end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(CrownFallMain)
	return out
end
local marked, undoneMarked = 0, 0
for _, e in ipairs(G.log) do
	if E.Marks(G, e.id) then
		marked = marked + 1
		if G.undone[e.id] then undoneMarked = undoneMarked + 1 end
	end
end
Main.Open("log")
M.Advance(0.3)
local tags = tagFrames()
check(#tags == marked and marked == 12, "each marked entry has its tag on the Log (" .. #tags .. " of " .. marked .. ")")
local amber, grey = UI.TAGKIND.amber.text, UI.TAGKIND.grey.text
local function same(c, want) return c and math.abs(c[1] - want[1]) < 0.01 and math.abs(c[2] - want[2]) < 0.01 and math.abs(c[3] - want[3]) < 0.01 end
local nAmber, nGrey = 0, 0
for _, f in ipairs(tags) do
	if same(f.text.textColor, amber) then nAmber = nAmber + 1 elseif same(f.text.textColor, grey) then nGrey = nGrey + 1 end
end
check(nGrey == undoneMarked and undoneMarked == 1 and nAmber == marked - undoneMarked, "amber, and dimmed on an undone entry (" .. nAmber .. " amber, " .. nGrey .. " dimmed)")
local tips = {}
for _, f in ipairs(tags) do tips[#tips + 1] = f.tipText end
tips = table.concat(tips, "\n")
check(tips:find(words(a1) .. "\n\nIt may be fine. CrownFall marks anything that left the usual path.", 1, true) ~= nil,
	"hovering the tag gives the reasons, then that it may be fine")
check(tips:find(words(a7) .. "\n\n", 1, true) ~= nil and tips:find(words(own) .. "\n\n", 1, true) ~= nil, "for each kind of mark")
check(select(2, tips:gsub("It may be fine%. CrownFall marks anything that left the usual path%.", "")) == marked, "every tag says it may be fine")

-- the Filter: Worth a look under Show, with its tip
Main.LogMenu(CrownFallMain)
M.Advance(0.1)
local opt = M.Find(CrownFallMenu, "^Worth a look$", "CheckButton")[1]
local hide = M.Find(CrownFallMenu, "^Hide undone entries$", "CheckButton")[1]
local function y(f) local pt = f and f.points[1]; return pt and pt[#pt] or 0 end
check(opt and hide and y(hide) > y(opt), "Worth a look is under Show, after Hide undone entries")
check(M.Tips(CrownFallMenu):find("Show only entries that left the usual path.", 1, true) ~= nil, "with the tip")
opt:Click()
M.Advance(0.2)
UI.HideMenu()
check(Main.log.marked == true, "picking it turns it on")
M.Advance(0.2)
local shownN, of = M.Texts(CrownFallMain):match("(%d+) of (%d+) shown")
check(tonumber(shownN) == marked, "only the marked entries show (" .. tostring(shownN) .. " of " .. tostring(of) .. ")")
check(#tagFrames() == marked, "each with its tag")
check(#M.Find(CrownFallMain, "^Worth a look", "Button") == 1, "a chip says Worth a look is on")
check(Main.LogFilterOn() == 1, "the Filter counts it")
-- with Every night too
Main.log.every = true
Main.Dirty()
M.Advance(0.2)
check(M.Texts(CrownFallMain):find(string.format("%d entries match, from every night.", marked), 1, true) ~= nil, "it works with Every night")
-- and Find: a name in one A1 reason
Main.log.every = false
Main.log.find = pname(abby)
Main.Dirty()
M.Advance(0.2)
check(#tagFrames() >= 1 and #tagFrames() < marked, "and with Find (" .. #tagFrames() .. ")")
Main.ClearLogFilters()
M.Advance(0.2)
check(Main.log.marked == false and Main.log.find == "", "Clear filters turns it off")

-- ---------------------------------------------------------------- A6 after the Raid ended
p = present()
local last = award(p[1], said("N", p[1]))
check(ns.Record("EndRaid", r.id) ~= nil, "the Raid ends")
M.Advance(0.2)
local late = undo(last)
check(kinds(late) == "late-ended", "A6: taking back an Award after its Raid ended is marked (" .. kinds(late) .. ")")
check(words(late) == "Taken back after the Raid ended.", "A6 says so: " .. words(late))

-- ---------------------------------------------------------------- worked out again from the Log alone
local before = {}
for _, e in ipairs(G.log) do before[e.id] = kinds(e) end
E.Rebuild(G, ns.Now())
local sameAfter = true
for _, e in ipairs(G.log) do if kinds(e) ~= before[e.id] then sameAfter = false end end
check(sameAfter, "a rebuild from the Log gives the same marks")
local derived = false
for _, k in ipairs(E.DERIVED) do if k == "marks" then derived = true end end
check(derived, "the marks aren't saved: they're worked out again at login")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught at the end")
