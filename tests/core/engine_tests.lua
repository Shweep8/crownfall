-- The Engine against the spec's required cases (DESIGN, Files, tests and phases). Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local function names(G, lid) return core.names(G, E, lid) end
local function pid(G, n) return core.pid(G, E, n) end
local function weapon(G, sid) return E.ListByName(G, sid, "Weapon") end

-- A Raid with the given Present names (others Absent); returns rid
local function raid(G, ctx, sid, present, st)
	local e = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" }))
	local m = {}
	for _, n in ipairs(present) do m[pid(G, n)] = st or "P" end
	assert(E.SetStatus(G, ctx, e.raid, m))
	return e.raid
end
local function loot(G, ctx, rid, ...)
	local items = {}
	for i, id in ipairs({ ... }) do items[i] = { id = id, name = "Item" .. id, class = 2, sub = 7 } end
	return assert(E.AddLoot(G, ctx, rid, { name = "Wightlord Vexx" }, items))
end
local function award(G, ctx, rid, sid, winner)
	local up = E.UpNow(G, rid)
	return E.Award(G, ctx, rid, up.key, weapon(G, sid), pid(G, winner), { pid(G, winner) }, nil)
end

-- R2's three cases, exactly as the DESIGN table has them
do
	local cases = {
		{ absent = "C", winner = "A", after = "B D C E A" },
		{ absent = "A", winner = "B", after = "A C D E B" },
		{ absent = "E", winner = "A", after = "B C D A E" },
	}
	for _, c in ipairs(cases) do
		local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D", "E" })
		check(names(G, weapon(G, sid)) == "A B C D E", "paste keeps the order on Weapon")
		local present = {}
		for _, n in ipairs({ "A", "B", "C", "D", "E" }) do if n ~= c.absent then present[#present + 1] = n end end
		ctx.now = ctx.now + 10
		local rid = raid(G, ctx, sid, present)
		loot(G, ctx, rid, 101)
		local e = award(G, ctx, rid, sid, c.winner)
		check(e, "award recorded")
		check(names(G, weapon(G, sid)) == c.after, "R2: absent " .. c.absent .. ", winner " .. c.winner .. " gives " .. c.after .. " (got " .. names(G, weapon(G, sid)) .. ")")
	end
end

-- Armor starts as Weapon reversed; every List holds every Player
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	check(names(G, E.ListByName(G, sid, "Armor")) == "C B A", "Armor is Weapon reversed")
	check(#G.lists[E.ListByName(G, sid, "Tier")].order == 3, "Tier holds every Player")
end

-- Undo in reverse order restores exactly; out of order refused and names the later entry
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D", "E", "F" })
	local start = names(G, weapon(G, sid))
	ctx.now = ctx.now + 10
	local rid = raid(G, ctx, sid, { "A", "B", "C", "D", "E", "F" })
	loot(G, ctx, rid, 1, 2, 3)
	ctx.now = ctx.now + 1; local a1 = award(G, ctx, rid, sid, "A")
	local after1 = names(G, weapon(G, sid))
	ctx.now = ctx.now + 1; local a2 = award(G, ctx, rid, sid, "B")
	ctx.now = ctx.now + 1; local a3 = award(G, ctx, rid, sid, "A")
	check(E.UpNow(G, rid) == nil, "three items settled")
	local ok, why, blocker = E.CanUndo(G, a1.id, ctx)
	check(not ok and why == "later" and blocker, "undo of the first Award refused while later Awards moved the same Players")
	ctx.now = ctx.now + 1; check(E.Undo(G, ctx, a3.id), "undo the last")
	ctx.now = ctx.now + 1; check(E.Undo(G, ctx, a2.id), "then the one before")
	check(names(G, weapon(G, sid)) == after1, "two undos restore the order after the first Award")
	ctx.now = ctx.now + 1; check(E.Undo(G, ctx, a1.id), "then the first")
	check(names(G, weapon(G, sid)) == start, "every Position back exactly")
	local up = E.UpNow(G, rid)
	check(up and up.item.id == 1, "an undone Award puts its item first in line again")
	check(not E.CanUndo(G, a1.id, ctx), "an undone entry can't be undone again")
end

-- Loot order: a later item refused while an earlier one waits
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	ctx.now = ctx.now + 10
	local rid = raid(G, ctx, sid, { "A", "B", "C" })
	loot(G, ctx, rid, 1, 2)
	local q = E.Queue(G, rid)
	local e, why = E.Award(G, ctx, rid, q[2].key, weapon(G, sid), pid(G, "A"), {}, nil)
	check(not e and why == "not-up", "a later item can't be awarded first")
	local n, why2 = E.AwardNoSuicide(G, ctx, rid, q[1].key, "", nil)
	check(not n and why2 == "no-note", "Award Without Suicide needs a note")
	local n3, why3 = E.AwardNoSuicide(G, ctx, rid, q[1].key, "Other: ", nil)
	check(not n3 and why3 == "other-empty", "Other needs a few words")
	-- decision 186: a pick alone isn't a note
	local n4, why4 = E.AwardNoSuicide(G, ctx, rid, q[1].key, "Passed", nil)
	check(not n4 and why4 == "note-words", "Passed alone isn't a note (" .. tostring(why4) .. ")")
	local n5, why5 = E.AwardNoSuicide(G, ctx, rid, q[1].key, "Sharded.", nil)
	check(not n5 and why5 == "note-words", "nor is Sharded alone (" .. tostring(why5) .. ")")
	local before = names(G, weapon(G, sid))
	check(E.AwardNoSuicide(G, ctx, rid, q[1].key, "Sharded. Nobody here could use it", pid(G, "C")), "Award Without Suicide recorded")
	check(names(G, weapon(G, sid)) == before, "nobody moved")
	check(E.UpNow(G, rid).key == q[2].key, "the next item is up now")
	local ab, why4 = E.Award(G, ctx, rid, q[2].key, weapon(G, sid), pid(G, "B"), {}, nil)
	check(ab, "then the later item can be awarded")
	ctx.now = ctx.now + 1
	local s1 = E.StartRaid(G, { me = "Brannoc Ironvale", now = ctx.now }, sid, { id = 1 })
	check(s1, "a second group's Raid on the same set")
	check(#E.Queue(G, s1.raid) == 0, "two groups keep separate queues")
end

-- Roll-in below the top N, the same spot for the same name, night and List; moves nobody else; undoes cleanly
do
	local names10 = {}
	for i = 1, 20 do names10[i] = "P" .. i end
	local G, ctx, sid = core.guild(ns, names10)
	local lid = weapon(G, sid)
	local before = names(G, lid)
	local before_armor = names(G, E.ListByName(G, sid, "Armor"))
	ctx.now = ctx.now + 10
	local e = assert(E.RollIn(G, ctx, sid, { name = "Fenwick Hale", class = "MAGE" }, "2026-12-04"))
	local new = pid(G, "Fenwick Hale")
	for _, l in ipairs(E.SetLists(G, sid)) do
		local i = E.IndexOf(l.order, new)
		check(i and i > 5, "roll-in lands below the top 5 on " .. l.name)
	end
	local spot = E.RollSpot("fenwick hale|2026-12-04|Weapon", 20, 5)
	check(E.IndexOf(G.lists[lid].order, new) == spot, "same spot for the same name, night and List")
	check(spot == E.RollSpot("fenwick hale|2026-12-04|Weapon", 20, 5), "the roll is seeded")
	local without = {}
	for _, p in ipairs(G.lists[lid].order) do if p ~= new then without[#without + 1] = E.PlayerName(G, p) end end
	check(table.concat(without, " ") == before, "rolling in moves nobody else")
	check(E.CanUndo(G, e.id, ctx), "a roll-in can be undone")
	ctx.now = ctx.now + 1
	check(E.Undo(G, ctx, e.id), "undo the roll-in")
	check(names(G, lid) == before and names(G, E.ListByName(G, sid, "Armor")) == before_armor, "undo takes them off every List, one entry")
	check(not G.listSets[sid].members[new], "and out of the set")
	-- several roll-ins never land in the top N
	for i = 1, 30 do
		local r = E.RollSpot("x" .. i, 40, 5)
		check(r >= 6 and r <= 41, "spot " .. r .. " below the top 5")
	end
	check(E.RollSpot("y", 3, 5) == 4, "a short List: the bottom")
end

-- A 40-player random-award fuzz: absent Players never move, nobody lost or duplicated
do
	local list = {}
	for i = 1, 40 do list[i] = "R" .. i end
	local G, ctx, sid = core.guild(ns, list)
	local lid = weapon(G, sid)
	local rnd = E.Rand("fuzz")
	ctx.now = ctx.now + 10
	local present, presentNames = {}, {}
	for i = 1, 40 do if rnd(3) ~= 1 then present[#present + 1] = "R" .. i end end
	local rid = raid(G, ctx, sid, present)
	local absent = {}
	for i, p in ipairs(G.lists[lid].order) do if G.raids[rid].status[p] ~= "P" then absent[p] = i end end
	local items = {}
	for i = 1, 60 do items[i] = 1000 + i end
	loot(G, ctx, rid, unpack(items))
	for i = 1, 60 do
		ctx.now = ctx.now + 1
		local w = present[rnd(#present)]
		check(award(G, ctx, rid, sid, w), "award " .. i)
	end
	local seen, ok = {}, true
	for i, p in ipairs(G.lists[lid].order) do
		if seen[p] then ok = false end
		seen[p] = true
		if absent[p] and absent[p] ~= i then ok = false end
	end
	check(ok and #G.lists[lid].order == 40, "fuzz: absent Players stayed, nobody lost or duplicated")
	-- the same Log applied again from scratch gives the same List
	local again = names(G, lid)
	E.Rebuild(G, ctx.now)
	check(names(G, lid) == again, "applying the Log again gives the same List")
end

-- Two groups on one List Set: Awards interleaved in either order give the same Lists; each still undoable
do
	local list = {}
	for i = 1, 12 do list[i] = "N" .. i end
	local function run(order)
		local G, ctx, sid = core.guild(ns, list)
		local lid = weapon(G, sid)
		local c1 = { me = "Thalos Brightward", now = ctx.now + 10 }
		local c2 = { me = "Brannoc Ironvale", now = ctx.now + 10 }
		local r1 = raid(G, c1, sid, { "N1", "N3", "N5", "N7", "N9", "N11" })
		local r2 = raid(G, c2, sid, { "N2", "N4", "N6", "N8", "N10", "N12" })
		loot(G, c1, r1, 1, 2)
		loot(G, c2, r2, 3, 4)
		local log = {}
		for _, step in ipairs(order) do
			local c = step[1] == 1 and c1 or c2
			c.now = c.now + 1
			log[#log + 1] = award(G, c, step[1] == 1 and r1 or r2, sid, step[2])
		end
		return G, names(G, lid), log, c1, c2
	end
	local _, a = run({ { 1, "N1" }, { 2, "N2" }, { 1, "N3" }, { 2, "N4" } })
	local G, b, log, c1, c2 = run({ { 2, "N2" }, { 2, "N4" }, { 1, "N1" }, { 1, "N3" } })
	check(a == b, "two groups' Awards in either order give the same List")
	-- an entry of one group stays undoable after the other group's Award
	local g1last
	for _, e in ipairs(log) do if e.rec == "Thalos Brightward" then g1last = e end end
	check(E.CanUndo(G, g1last.id, c1), "a group's Award undoable after the other group's")
	local ok, why = E.CanUndo(G, g1last.id, c2)
	check(not ok and why == "other-group", "only that group's Loot Master undoes it during the Raid")
	-- the same entries arriving in another order on another copy give the same Lists
	local copy = E.NewGuild()
	copy.anchor = 0
	for i = #G.log, 1, -1 do E.Add(copy, E.Copy(G.log[i]), c1.now) end
	check(names(copy, E.ListByName(copy, next(copy.listSets), "Weapon")) == b, "another copy, entries in reverse arrival order: same List")
end

-- Missed weeks: by week, either group counts, settled at the weekly reset, flag number, off switch; Guests never
do
	local W = E.WEEK
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" }, nil, 100)
	local hour = 0
	local function night(week, present, lm)
		hour = hour + 1
		local c = { me = lm or "Thalos Brightward", now = week * W + 3600 * hour }
		local rid = raid(G, c, sid, present)
		c.now = c.now + 60
		E.EndRaid(G, c, rid)
	end
	night(1, { "A", "B" })
	night(1, { "C" }, "Brannoc Ironvale")
	night(2, { "A" })
	night(3, { "A" })
	night(4, { "A" })
	local cur = 5 * W
	check(E.Missed(G, sid, pid(G, "A"), cur) == 0, "attended every week")
	check(E.Missed(G, sid, pid(G, "C"), cur) == 3, "C was in the other group in week 1, then missed 3")
	local n, flagged = E.Missed(G, sid, pid(G, "B"), cur)
	check(n == 3 and flagged, "B: 3 in a row, flagged at 3")
	check(E.Missed(G, sid, pid(G, "B"), 4 * W) == 2, "the current week isn't settled until the reset passes")
	local octx = { me = "Thalos Brightward", now = cur + 100 }
	assert(E.ChangeSetting(G, octx, "flagAt", 4))
	local _, f4 = E.Missed(G, sid, pid(G, "B"), cur)
	check(not f4, "the flag follows the number")
	octx.now = octx.now + 1
	assert(E.ChangeSetting(G, octx, "missedOn", false))
	check(E.Missed(G, sid, pid(G, "B"), cur) == 0, "missed weeks off: no counts")
	check(#E.MissedThatWeek(G, sid, 2 * W) == 2, "the weekly line: two missed week 2")
end

-- A Raid ends itself at its last entry 6 hours on, or when the weekly reset passes
do
	local G, ctx, sid = core.guild(ns, { "A", "B" })
	ctx.now = ctx.now + 10
	local rid = raid(G, ctx, sid, { "A" })
	check(E.IsRunning(G, rid, ctx.now + 3600), "running an hour later")
	check(not E.IsRunning(G, rid, ctx.now + E.AUTO_END + 1), "not 6 hours after its last entry")
	E.Rebuild(G, ctx.now + E.AUTO_END + 5)
	check(G.raids[rid].ended == G.raids[rid].last and G.raids[rid].how == "auto", "ended by itself at its last entry")
end

-- Settings fixed while any Raid runs (decision 57)
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	ctx.now = ctx.now + 10
	local c2 = { me = "Brannoc Ironvale", now = ctx.now }
	local r1 = raid(G, ctx, sid, { "A" })
	local r2 = raid(G, c2, sid, { "B" })
	check(G.raids[r1].fixed.topN == 5 and G.raids[r1].fixed.answerTime == 60, "the start entry records the settings it runs on")
	for key in pairs(E.LOCKED) do
		local e, why = E.ChangeSetting(G, ctx, key, key == "officerRanks" and { 0 } or (key == "topN" and 3 or (key == "answerTime" and 90 or false)))
		check(not e and why == "locked", key .. " refused while a Raid runs")
	end
	check(E.ChangeSetting(G, ctx, "guestWeeks", 6), "guest weeks can change any time")
	local rr, rwhy = E.AskResetSettings(G, ctx)
	check(not rr and rwhy == "locked", "Reset refused during a Raid")
	ctx.now = ctx.now + 5
	E.EndRaid(G, ctx, r1)
	local e2, why2 = E.ChangeSetting(G, ctx, "topN", 3)
	check(not e2 and why2 == "locked", "still locked while the other group's Raid runs")
	c2.now = ctx.now + 1
	E.EndRaid(G, c2, r2)
	ctx.now = ctx.now + 5
	check(E.ChangeSetting(G, ctx, "topN", 3), "accepted once both end")
	check(G.settings.topN == 3 and G.settingBy.topN.rec == "Thalos Brightward", "in force, with who changed it")
	-- a change recorded by a copy that hadn't heard of the Raid is held until it ends
	local r3c = { me = "Brannoc Ironvale", now = ctx.now + 100 }
	local r3 = raid(G, r3c, sid, { "B" })
	local late = { k = "setting", key = "answerTime", val = 120, was = 60, t = r3c.now + 10, rec = "Mirelle Dawnmere", s = 1, id = "Mirelle Dawnmere@x.1" }
	E.Add(G, late, r3c.now + 10)
	check(G.settings.answerTime == 60, "held while the Raid runs")
	r3c.now = r3c.now + 20
	E.EndRaid(G, r3c, r3)
	check(G.settings.answerTime == 120 and G.heldApplied[late.id], "applied once the Raid ends, and the Log can say so")
	-- the Raid's roll-ins use the settings it runs on
	local r4c = { me = "Thalos Brightward", now = r3c.now + 100 }
	local r4 = raid(G, r4c, sid, { "A" })
	check(G.raids[r4].fixed.topN == 3, "a new Raid runs on top 3")
	-- two officers' changes while out of touch: the later by server time wins, both kept
	E.EndRaid(G, r4c, r4)
	local x = { k = "setting", key = "flagAt", val = 5, was = 3, t = r4c.now + 50, rec = "Zed Officer", s = 1, id = "Zed Officer@1.1" }
	local y = { k = "setting", key = "flagAt", val = 4, was = 3, t = r4c.now + 40, rec = "Amy Officer", s = 1, id = "Amy Officer@1.1" }
	E.Add(G, x, r4c.now + 60)
	E.Add(G, y, r4c.now + 60)
	check(G.settings.flagAt == 5 and G.byId[x.id] and G.byId[y.id], "the later change is in force; both kept")
	local rs = core.reset(ns, G, { me = "Thalos Brightward", now = r4c.now + 100 })
	check(rs and G.settings.flagAt == 3 and G.settings.topN == 5, "Reset, signed off, puts back the defaults")
	-- LC refused for an item whose call has opened, until its Award
	local lc, lwhy = E.MarkLC(G, ctx, { id = 77 }, true, true)
	check(not lc and lwhy == "call-open", "LC refused while that item's call is open")
	check(E.MarkLC(G, ctx, { id = 77, name = "Heart" }, true, false), "LC any other time")
	check(E.IsLC(G, { id = 77 }) and E.IsLC(G, { id = 5, q = 5 }), "LC by the list and legendary by default")
end

-- Who can use it (decision 38)
do
	local sword, bow, plate, mail, leather, cloak, shield, wand = { class = 2, sub = 7 }, { class = 2, sub = 2 },
		{ class = 4, sub = 4 }, { class = 4, sub = 3 }, { class = 4, sub = 2 }, { class = 4, sub = 1, loc = "INVTYPE_CLOAK" },
		{ class = 4, sub = 6 }, { class = 2, sub = 19 }
	check(E.CanUse("MAGE", sword) == "yes" and E.CanUse("PRIEST", sword) == "cant", "one-handed swords")
	check(E.CanUse("HUNTER", bow) == "yes" and E.CanUse("PALADIN", bow) == "cant", "bows")
	check(E.CanUse("PALADIN", mail) == "armor" and E.CanUse("WARRIOR", leather) == "armor", "Not their armor type")
	check(E.CanUse("ROGUE", mail) == "cant" and E.CanUse("PRIEST", plate) == "cant", "Can't use heavier armor")
	check(E.CanUse("PRIEST", cloak) == "yes" and E.CanUse("WARRIOR", cloak) == "yes", "cloaks are for everyone")
	check(E.CanUse("SHAMAN", shield) == "yes" and E.CanUse("DRUID", shield) == "cant", "shields")
	check(E.CanUse("WARLOCK", wand) == "yes" and E.CanUse("ROGUE", wand) == "cant", "wands")
	local token = { class = 15, sub = 0, classes = { PALADIN = true, PRIEST = true, WARLOCK = true } }
	check(E.CanUse("PRIEST", token) == "yes" and E.CanUse("MAGE", token) == "cant", "a token's Classes line")
	check(E.CanUse("DEATHKNIGHT", plate) == "yes" and E.CanUse(nil, plate) == "yes", "unknown classes are never blocked")
	for _, cls in ipairs(E.CLASSES) do
		check(E.ARMOR_OWN[cls], cls .. " has an armor type")
		for sub, t in pairs(E.WEAPON) do check(type(t) == "table", "weapon table " .. sub) end
	end
	local G = core.guild(ns, { "A" })
	check(E.UsualListName(G, sword) == "Weapon" and E.UsualListName(G, plate) == "Armor" and E.UsualListName(G, token) == "Tier", "the usual List")
end

-- Finding a Player by name (decision 39)
do
	local G, ctx, sid = core.guild(ns, { "Kaelith Ashveil", "Mirelle Dawnmere", "Mirelle Stone", "Pell Harrow" })
	local k = pid(G, "Kaelith Ashveil")
	check(E.FindPlayer(G, "Kaelith Ashveil") == k and E.FindPlayer(G, "Kaelith-Ashveil") == k and E.FindPlayer(G, "kaelith ashveil") == k, "either spelling of a full name")
	check(E.FindPlayer(G, "Kaelith") == k, "a first name only one Player has")
	local none, why = E.FindPlayer(G, "Mirelle")
	check(not none and why == "ambiguous", "a first name two Players share is refused")
	check(E.FindPlayer(G, "Mirelle", nil, { "Mirelle Stone" }) == pid(G, "Mirelle Stone"), "the raid group is checked first")
	ctx.now = ctx.now + 1
	assert(E.Link(G, ctx, k, "Varrin Quill", "MAGE"))
	check(E.FindPlayer(G, "Varrin Quill") == k, "an alt finds its Player")
	local before = names(G, weapon(G, sid))
	check(before == "Kaelith Ashveil Mirelle Dawnmere Mirelle Stone Pell Harrow", "a link moves nobody")
	ctx.now = ctx.now + 1
	assert(E.MakeMain(G, ctx, k, "Varrin Quill"))
	check(E.PlayerName(G, k) == "Varrin Quill" and E.IndexOf(G.lists[weapon(G, sid)].order, k) == 1, "Make main keeps the spots")
	ctx.now = ctx.now + 1
	assert(E.MakeMain(G, ctx, k, "Kaelith Ashveil"))
	ctx.now = ctx.now + 1
	assert(E.Unlink(G, ctx, k, "Varrin Quill"))
	check(not E.FindPlayer(G, "Varrin Quill"), "unlinked")
	assert(E.Link(G, ctx, k, "Varrin Quill", "MAGE"))
	check(select(2, E.Link(G, ctx, pid(G, "Pell Harrow"), "Varrin Quill")) == "linked-elsewhere", "a character belongs to one Player")
	check(select(2, E.Link(G, ctx, pid(G, "Pell Harrow"), "Kaelith Ashveil")) == "own-spots", "someone with their own spots isn't linked unasked (219)")
end

-- Calls for bids (decisions 52, 62, 73, 83, 86)
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D", "E" })
	ctx.now = ctx.now + 10
	local rid = raid(G, ctx, sid, { "A", "B", "C" })
	assert(E.SetStatus(G, ctx, rid, { [pid(G, "D")] = "W" }))
	loot(G, ctx, rid, 5)
	local up = E.UpNow(G, rid)
	local lid = weapon(G, sid)
	local call = E.NewCall("c1", rid, up.key, lid, up.item, 60)
	local before = names(G, lid)
	check(E.Answer(G, call, "B", "N", 1234), "B says Need")
	check(select(2, E.Answer(G, call, "B", "N", 1234)) == "duplicate", "a duplicate answer is ignored")
	check(select(2, E.Answer(G, call, "D", "N")) == "not-asked", "the Waitlist isn't asked")
	check(select(2, E.Answer(G, call, "E", "N")) == "not-asked", "an Absent Player isn't asked")
	check(E.Answer(G, call, "C", "P", nil, "cant"), "C passes automatically")
	check(names(G, lid) == before, "an answer never moves anyone")
	local ok, why = E.Answer(G, call, "Wrenna Pike", "N")
	check(ok and why == "unknown", "a Need from a name with no Player is kept apart")
	local bid = E.Bidders(G, call)
	check(#bid == 1 and bid[1] == pid(G, "B"), "only B is a bidder")
	ctx.now = ctx.now + 1
	assert(E.Link(G, ctx, pid(G, "A"), "Wrenna Pike", "PRIEST"))
	bid = E.Bidders(G, call)
	check(#bid == 2 and bid[1] == pid(G, "A"), "once linked in the same call, the Need counts for the main")
	check(E.Answer(G, call, "B", "P"), "B changes to Pass while the call is open")
	check(call.changed[pid(G, "B")], "and that shows as changed from Need")
	E.PressNeed(call, pid(G, "C"))
	check(E.TopBidder(G, call) == pid(G, "A"), "the top Present bidder")
	E.Close(call)
	check(select(2, E.Answer(G, call, "B", "N")) == "closed", "answers are final once the call closes")
	local other = E.NewCall("c2", rid, up.key, lid, up.item, 60)
	check(next(other.answers) == nil, "an answer to another call doesn't count here")
	local summary = E.AnswerSummary(G, call, { pid(G, "A"), pid(G, "B"), pid(G, "C") }, {})
	local e = E.Award(G, ctx, rid, up.key, lid, pid(G, "A"), E.Bidders(G, call), summary)
	check(e and #e.answers >= 3, "the Award keeps the call's answers")
	check(C.AnswersLine(G, e.answers):find("Need"), "the answers in one line")
	-- the answers survive a CF1 round trip
	local s = assert(C.Export(G, "Example Guild-Forever", "Thalos Brightward", ctx.now))
	local data = assert(C.Import(s))
	local back
	for _, x in ipairs(data.log) do if x.id == e.id then back = x end end
	check(back and #back.answers == #e.answers and back.bidders[1] == e.bidders[1] and back.to == e.to, "answers, bidders and given to kept through CF1")
end

-- Take over (decision 70)
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	ctx.now = ctx.now + 10
	local rid = raid(G, ctx, sid, { "A", "B", "C" })
	loot(G, ctx, rid, 1)
	ctx.now = ctx.now + 1
	local a = award(G, ctx, rid, sid, "A")
	local m = { me = "Mirelle Dawnmere", now = ctx.now + 5 }
	check(E.TakeOver(G, m, rid), "another officer takes over")
	check(G.raids[rid].lm == "Mirelle Dawnmere" and E.RaidOfLM(G, "Mirelle Dawnmere", m.now), "the new Loot Master")
	check(E.CanUndo(G, a.id, m), "the new Loot Master can undo the Raid's earlier entries")
	check(select(2, E.CanUndo(G, a.id, { me = "Thalos Brightward", now = m.now })) == "other-group", "the old one can't while it runs")
end

-- List Sets: soft delete, restore, names (decision 69)
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	local snapshot = names(G, weapon(G, sid))
	ctx.now = ctx.now + 10
	local rid = raid(G, ctx, sid, { "A" })
	check(select(2, E.DeleteSet(G, ctx, sid)) == "set-in-use", "delete refused while a Raid uses the set")
	ctx.now = ctx.now + 1
	E.EndRaid(G, ctx, rid)
	ctx.now = ctx.now + 1
	check(E.DeleteSet(G, ctx, sid), "deleted")
	check(G.listSets[sid].deleted and names(G, weapon(G, sid)) == snapshot, "kept whole")
	check(select(2, E.StartRaid(G, ctx, sid, {})) == "set-deleted", "no Raid on a deleted set")
	check(select(2, E.CreateSet(G, ctx, "barrow DEEPS", {}, nil, {}, "paste")) == "name-deleted", "a deleted set's name is taken, case ignored")
	ctx.now = ctx.now + 1
	check(E.RestoreSet(G, ctx, sid), "restored")
	check(not G.listSets[sid].deleted and names(G, weapon(G, sid)) == snapshot, "exactly as it was")
	ctx.now = ctx.now + 1
	local cp = E.CopySet(G, ctx, sid, "Sunken Vault", { id = 2, name = "Sunken Vault" })
	check(cp and names(G, E.ListByName(G, cp.set.id, "Weapon")) == snapshot, "Copy List Set: same Players, same order")
	check(select(2, E.RenameSet(G, ctx, cp.set.id, "Barrow Deeps")) == "name-taken", "rename refused onto another set's name")
	-- pasted names: alts counted as their Player, twice counted once
	assert(E.Link(G, ctx, pid(G, "A"), "Alt Of A"))
	ctx.now = ctx.now + 1
	local ps = E.CreateSet(G, ctx, "Pasted Hall", {}, nil, { { name = "Alt Of A" }, { name = "New Guy" }, { name = "new-guy" }, { name = "B" } }, "paste")
	check(ps and #G.lists[E.ListByName(G, ps.set.id, "Weapon")].order == 3, "pasted names: one Player per person")
	check(G.lists[E.ListByName(G, ps.set.id, "Weapon")].order[1] == pid(G, "A"), "an alt counts as its Player")
	-- from the guild ranks: the same shuffle for the same name
	local g1 = E.Shuffled({ "a", "b", "c", "d", "e", "f" }, "Guild Set|Weapon|guild")
	local g2 = E.Shuffled({ "a", "b", "c", "d", "e", "f" }, "Guild Set|Weapon|guild")
	check(table.concat(g1) == table.concat(g2), "a set from the guild ranks shuffles the same way for the same name")
end

-- Hidden Guests never move: a Guest not in the Raid is Absent
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D" })
	ctx.now = ctx.now + 10
	local rid = raid(G, ctx, sid, { "A", "B", "C", "D" })
	assert(E.RollIn(G, ctx, sid, { name = "Guesty McGuest", guest = true }, "n1", rid, "P"))
	local g = pid(G, "Guesty McGuest")
	check(G.players[g].guest and G.raids[rid].guests[g], "a Guest in the Raid")
	ctx.now = ctx.now + 1
	E.EndRaid(G, ctx, rid)
	ctx.now = ctx.now + 100
	local r2 = raid(G, ctx, sid, { "A", "B", "C", "D" })
	local lid = weapon(G, sid)
	local gi = E.IndexOf(G.lists[lid].order, g)
	loot(G, ctx, r2, 1)
	award(G, ctx, r2, sid, "A")
	check(E.IndexOf(G.lists[lid].order, g) == gi, "the hidden Guest kept their Position")
	ctx.now = ctx.now + 1
	check(E.GuestJoined(G, ctx, g) and not G.players[g].guest, "a Guest who joins the guild keeps their Positions")
end

-- Sync judging (decision 48)
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	local officers = { ["Thalos Brightward"] = true, ["Brannoc Ironvale"] = true }
	local function isOfficer(n) if officers[n] then return true end if n == "Unknown Person" then return nil end return false end
	-- another copy records entries; this copy receives them out of order
	local other = E.NewGuild(); other.anchor = 0
	for _, e in ipairs(G.log) do E.Add(other, E.Copy(e), ctx.now) end
	local oc = { me = "Brannoc Ironvale", now = ctx.now + 10 }
	local rid = raid(other, oc, sid, { "A", "B" })
	loot(other, oc, rid, 9)
	oc.now = oc.now + 1
	local up = E.UpNow(other, rid)
	local aw = assert(E.Award(other, oc, rid, up.key, weapon(other, sid), pid(other, "A"), {}, nil))
	oc.now = oc.now + 1
	local mv = assert(E.Move(other, oc, weapon(other, sid), pid(other, "B"), 1, "test"))
	local mvc = E.Copy(mv)
	check(E.Judge(G, mvc, "Brannoc Ironvale", isOfficer) == "hold", "an entry whose previous entry hasn't arrived is held")
	for i = 2, #other.log do
		local e = E.Copy(other.log[i])
		local verdict = E.Judge(G, e, "Brannoc Ironvale", isOfficer)
		if verdict == "apply" or verdict == "hold" then E.Add(G, e, oc.now) end
	end
	check(names(G, weapon(G, sid)) == names(other, weapon(other, sid)), "held entries applied once the earlier ones arrive")
	check(E.Judge(G, E.Copy(aw), "Brannoc Ironvale", isOfficer) == "duplicate", "a duplicate")
	local forged = E.Copy(aw); forged.id = "Pell Harrow@1.1"; forged.rec = "Pell Harrow"; forged.h = nil
	check(E.Judge(G, forged, "Pell Harrow", isOfficer) == "wait", "a recorder below the rank waits for a vouch (decision 98), never applied on its own")
	local carriedBad = E.Copy(aw); carriedBad.id = "Pell Harrow@2.2"; carriedBad.rec = "Pell Harrow"
	check(E.Judge(G, carriedBad, "Brannoc Ironvale", isOfficer) == "refuse", "a changed entry is refused whoever passes it on")
	-- a carried entry: taken when an officer's fingerprint vouches for it
	local G2 = E.NewGuild(); G2.anchor = 0
	for _, e in ipairs(G.log) do if e.id ~= mv.id then E.Add(G2, E.Copy(e), oc.now) end end
	local carried = E.Copy(mv)
	check(E.Judge(G2, carried, "Pell Harrow", isOfficer) == "check", "carried by a raider, not vouched for yet: shown to an officer")
	G2.heard = { [mv.h:sub(1, 12)] = true }
	check(E.Judge(G2, E.Copy(mv), "Pell Harrow", isOfficer) == "apply", "taken once it leads to a fingerprint heard from an officer")
	local tampered = E.Copy(mv); tampered.note = "changed on the way"
	check(select(2, E.Judge(G2, tampered, "Brannoc Ironvale", isOfficer)) == "fingerprint", "a changed entry doesn't match its fingerprint")
	local madeUp = E.Copy(mv); madeUp.note = "made up"; madeUp.h = nil
	check(E.Judge(G2, madeUp, "Pell Harrow", isOfficer) == "check", "a made-up entry doesn't match any officer's fingerprint")
	check(E.Judge(G2, E.Copy(mv), "Thalos Brightward", isOfficer) == "apply", "an entry passed on by another officer is taken")
	-- a fork: two entries after the same one moving the same Players
	local G3 = E.NewGuild(); G3.anchor = 0
	for _, e in ipairs(G.log) do E.Add(G3, E.Copy(e), oc.now) end
	local l3 = weapon(G3, sid)
	local x = E.Move(G3, { me = "Thalos Brightward", now = oc.now + 50 }, l3, pid(G3, "C"), -1, "x")
	local y = E.Copy(x)
	y.id, y.rec, y.s, y.note = "Brannoc Ironvale@9.9", "Brannoc Ironvale", 9, "y"
	E.Add(G3, y, oc.now + 60)
	local fork = false
	for _, c in ipairs(G3.conflicts) do if c.kind == "fork" then fork = true end end
	check(fork, "a fork is flagged")
	-- two groups' entries combine without a prompt
	local twoG = false
	for _, c in ipairs(G.conflicts) do if c.kind == "fork" then twoG = true end end
	check(not twoG, "no fork on the plain case")
	-- a Player marked in both groups' Raids is flagged
	local G4, c4, s4 = core.guild(ns, { "A", "B" })
	c4.now = c4.now + 10
	raid(G4, c4, s4, { "A" })
	raid(G4, { me = "Brannoc Ironvale", now = c4.now + 1 }, s4, { "A" })
	local both = false
	for _, c in ipairs(G4.conflicts) do if c.kind == "both" then both = true end end
	check(both, "a Player marked in both groups' Raids is flagged")
end

-- Decision 79: only the guild master changes who counts as an officer, once the first officer has picked them;
-- decision 52: the time to answer takes 15 to 180 in steps of 15
do
	local G, ctx = core.guild(ns, { "A", "B" })
	local off = { me = "Thalos Brightward", now = ctx.now + 10, rank = 1 }
	check(E.ChangeSetting(G, off, "officerRanks", { 0, 1, 2 }), "the first officer picks the ranks")
	off.now = off.now + 1
	local e, why = E.ChangeSetting(G, off, "officerRanks", { 0, 1 })
	check(not e and why == "gm-only", "then only the guild master changes them")
	check(E.ChangeSetting(G, { me = "Brannoc Ironvale", now = off.now + 1, rank = 0 }, "officerRanks", { 0, 1 }), "the guild master can")
	off.now = off.now + 5
	check(E.ChangeSetting(G, off, "answerTime", 45), "45 seconds fits")
	local e2, why2 = E.ChangeSetting(G, off, "answerTime", 50)
	check(not e2 and why2 == "range", "50 isn't a step of 15")
	check(not E.ChangeSetting(G, off, "answerTime", 195), "nor is more than 180")
	check(not E.ChangeSetting(G, off, "answerTime", 0), "nor 0")
end
