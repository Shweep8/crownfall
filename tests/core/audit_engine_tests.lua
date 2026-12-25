-- The self-audit's Engine findings (SELF-AUDIT.md, A2, A3, A5, A7, A8, A9, A10 and the Engine side of C4), each with
-- the case that showed it. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec
local W = E.WEEK

local function names(G, lid) return core.names(G, E, lid) end
local function pid(G, n) return core.pid(G, E, n) end
local function weapon(G, sid) return E.ListByName(G, sid, "Weapon") end
local function present(G, ctx, rid, list)
	local m = {}
	for _, n in ipairs(list) do m[pid(G, n)] = "P" end
	return assert(E.SetStatus(G, ctx, rid, m))
end
local function startRaid(G, ctx, sid, list)
	local rid = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid
	if list then present(G, ctx, rid, list) end
	return rid
end
local function awardUp(G, ctx, rid, lid, winner)
	local up = E.UpNow(G, rid)
	return E.Award(G, ctx, rid, up.key, lid, pid(G, winner), { pid(G, winner) }, nil)
end
-- a second copy holding the same entries
local function copyOf(G, now, anchor)
	local O = E.NewGuild()
	O.anchor = anchor or G.anchor
	for _, e in ipairs(G.log) do E.Add(O, E.Copy(e), now) end
	return O
end
local function send(from, to, now)
	for _, e in ipairs(from.log) do if not to.byId[e.id] then E.Add(to, E.Copy(e), now) end end
end
-- a name whose roll on Weapon (n Players, top 5) gives this spot
local function nameFor(spot, n, night)
	for i = 1, 5000 do
		local nm = "Guest Name" .. i
		if E.RollSpot(E.Key(nm) .. "|" .. night .. "|Weapon", n, 5) == spot then return nm end
	end
end
local function tenNames()
	local list = {}
	for i = 1, 10 do list[i] = "P" .. i end
	return list
end

-- A2, decision 99: a newcomer keeps the spot they rolled, counted from the top
do
	-- an undone Award no longer carries the newcomer into the top 5 (the self-audit's t2)
	local list = tenNames()
	local who = nameFor(11, 10, "night1")
	local G, ctx, sid = core.guild(ns, list)
	local lid = weapon(G, sid)
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid, list)
	E.AddLoot(G, ctx, rid, { name = "Boss" }, { { id = 1 } })
	ctx.now = ctx.now + 1
	local aw = assert(awardUp(G, ctx, rid, lid, "P1"))
	ctx.now = ctx.now + 1
	local ri = assert(E.RollIn(G, ctx, sid, { name = who, guest = true }, "night1", rid, "P"))
	check(E.IndexOf(G.lists[lid].order, pid(G, who)) == 11, "A2: rolled in at 11th")
	check(ri.ch[lid].at[pid(G, who)] == 11 and ri.ch[lid].after == nil, "A2: a new roll-in keeps its spot number only")
	ctx.now = ctx.now + 1
	check(E.Undo(G, ctx, aw.id), "A2: the Award before it can still be undone")
	check(E.IndexOf(G.lists[lid].order, pid(G, who)) == 11, "A2: after the Undo the newcomer is still 11th (got " .. tostring(E.IndexOf(G.lists[lid].order, pid(G, who))) .. ")")
	check(names(G, lid) == "P1 P2 P3 P4 P5 P6 P7 P8 P9 P10 " .. who, "A2: everyone else back exactly")
end
do
	-- the other group's earlier Award arriving late (the self-audit's t13)
	local list = tenNames()
	local who = nameFor(6, 10, "night1")
	local A, ctx, sid = core.guild(ns, list)
	local lid = weapon(A, sid)
	local B = copyOf(A, ctx.now)
	local c1 = { me = "Thalos Brightward", now = ctx.now + 10 }
	local c2 = { me = "Brannoc Ironvale", now = ctx.now + 10 }
	local r1 = startRaid(A, c1, sid)
	local r2 = startRaid(B, c2, sid, { "P1", "P5" })
	E.AddLoot(B, c2, r2, { name = "X" }, { { id = 1 } })
	c2.now = c2.now + 5
	assert(awardUp(B, c2, r2, lid, "P1"))
	c1.now = c1.now + 20
	assert(E.RollIn(A, c1, sid, { name = who, guest = true }, "night1", r1, "P"))
	check(E.IndexOf(A.lists[lid].order, pid(A, who)) == 6, "A2: two groups, rolled in at 6th")
	send(B, A, c1.now); send(A, B, c1.now)
	check(E.IndexOf(A.lists[lid].order, pid(A, who)) == 6, "A2: still 6th after the other group's earlier Award arrives (got " .. tostring(E.IndexOf(A.lists[lid].order, pid(A, who))) .. ")")
	check(names(A, lid) == names(B, lid), "A2: both copies agree")
	check(names(A, lid) == "P5 P2 P3 P4 P1 " .. who .. " P6 P7 P8 P9 P10", "A2: the Award moved only its own Players")
end
do
	-- entries from before decision 99 carry the Player above too; replay uses the spot number for them as well
	local list = tenNames()
	local G, ctx, sid = core.guild(ns, list)
	local lid = weapon(G, sid)
	ctx.now = ctx.now + 10
	local ri = assert(E.RollIn(G, ctx, sid, { name = "Old Style" }, "n"))
	local np = pid(G, "Old Style")
	local at = ri.ch[lid].at[np]
	ri.ch[lid].after = { [np] = pid(G, "P1") } -- an old entry naming someone else as the Player above
	E.Rebuild(G, ctx.now)
	check(E.IndexOf(G.lists[lid].order, np) == at, "A2: an old roll-in is replayed at its spot number")
	-- a List shorter by then: the bottom
	ri.ch[lid].at[np] = 50
	E.Rebuild(G, ctx.now)
	check(E.IndexOf(G.lists[lid].order, np) == 11, "A2: a spot past the end puts them at the bottom")
	-- an entry with no spot number at all still lands somewhere, once
	ri.ch[lid].at = nil
	E.Rebuild(G, ctx.now)
	check(E.IndexOf(G.lists[lid].order, np) == 2 and #G.lists[lid].order == 11, "A2: with only the Player above, after them")
end

-- A3: Copy List Set and New List Set keep their own Players and orders
do
	-- the self-audit's t1: an old Award undone after a Copy List Set
	local function build()
		local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D", "E" })
		local lid = weapon(G, sid)
		ctx.now = ctx.now + 10
		local rid = startRaid(G, ctx, sid, { "A", "B", "C", "D", "E" })
		E.AddLoot(G, ctx, rid, { name = "Boss" }, { { id = 1 } })
		ctx.now = ctx.now + 1
		local aw = assert(awardUp(G, ctx, rid, lid, "A"))
		ctx.now = ctx.now + 1
		E.EndRaid(G, ctx, rid)
		ctx.now = ctx.now + 100
		local cp = assert(E.CopySet(G, ctx, sid, "Sunken Vault", { id = 2 }))
		local sw = E.ListByName(G, cp.set.id, "Weapon")
		ctx.now = ctx.now + 100
		local r2 = startRaid(G, ctx, cp.set.id, { "D", "E" })
		E.AddLoot(G, ctx, r2, { name = "Boss2" }, { { id = 2 } })
		ctx.now = ctx.now + 1
		assert(awardUp(G, ctx, r2, sw, "D"))
		ctx.now = ctx.now + 1
		E.EndRaid(G, ctx, r2)
		ctx.now = ctx.now + 100
		return G, ctx, sid, lid, sw, aw, cp
	end
	local G, ctx, sid, lid, sw, aw, cp = build()
	check(names(G, sw) == "B C E D A", "A3: the copy after its own Award")
	check(type(cp.members) == "table" and cp.lists[1].order, "A3: a new copy carries its Players and orders")
	check(E.CanUndo(G, aw.id, ctx), "A3: the old Award can be undone")
	assert(E.Undo(G, ctx, aw.id))
	check(names(G, lid) == "A B C D E", "A3: the Award's own List back exactly")
	check(names(G, sw) == "B C E D A", "A3: the copy doesn't change (got " .. names(G, sw) .. ")")
	-- the same Log with the copy as entries before beta4 made it (no Players or orders): it replays as it always did,
	-- and the Undo is refused, naming the copy
	local G2, ctx2, sid2, lid2, sw2, aw2, cp2 = build()
	cp2.members, cp2.players = nil, nil
	for _, l in ipairs(cp2.lists) do l.order = nil end
	E.Rebuild(G2, ctx2.now)
	check(names(G2, sw2) == "B C E D A", "A3: an old copy replays as before")
	local ok, why, by = E.CanUndo(G2, aw2.id, ctx2)
	check(not ok and why == "copied" and by == cp2.id, "A3: Undo refused when an old copy was made from it (" .. tostring(why) .. ")")
end
do
	-- the self-audit's t9: a Player rolled in on one set and reused by a later New List Set
	local function build()
		local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D", "E", "F" })
		ctx.now = ctx.now + 10
		local ri = assert(E.RollIn(G, ctx, sid, { name = "Nora Vale", class = "MAGE" }, "n1"))
		ctx.now = ctx.now + 100
		local s2 = assert(E.CreateSet(G, ctx, "Sunken Vault", { id = 2 }, nil,
			{ { name = "A" }, { name = "Nora Vale" }, { name = "B" }, { name = "C" } }, "paste"))
		ctx.now = ctx.now + 100
		return G, ctx, sid, ri, s2
	end
	local G, ctx, sid, ri, s2 = build()
	local w2 = weapon(G, s2.set.id)
	check(names(G, w2) == "A Nora Vale B C", "A3: the new set has her")
	check(E.CanUndo(G, ri.id, ctx), "A3: the roll-in can be undone")
	assert(E.Undo(G, ctx, ri.id))
	check(names(G, w2) == "A Nora Vale B C", "A3: the new set keeps her (got " .. names(G, w2) .. ")")
	check(E.PlayerClass(G, pid(G, "Nora Vale")) == "MAGE", "A3: with her class")
	check(not G.listSets[sid].members[pid(G, "Nora Vale")] and not E.IndexOf(G.lists[weapon(G, sid)].order, pid(G, "Nora Vale")), "A3: and she is off the first set")
	-- before beta4 the new set didn't carry the Players it reused: the Undo is refused instead
	local G2, ctx2, sid2, ri2, s22 = build()
	s22.known = nil
	E.Rebuild(G2, ctx2.now)
	local ok, why, by = E.CanUndo(G2, ri2.id, ctx2)
	check(not ok and why == "used-later" and by == s22.id, "A3: Undo refused when an old New List Set uses the Player it made (" .. tostring(why) .. ")")
	-- a roll-in of someone already known (taken off and rolled in again) made nobody: that Undo stays allowed
	local G3, ctx3, sid3 = core.guild(ns, { "A", "B", "C" })
	local b = pid(G3, "B")
	ctx3.now = ctx3.now + 10
	assert(core.takeOff(ns, G3, ctx3, sid3, b, "left"))
	ctx3.now = ctx3.now + 10
	local again = assert(E.RollIn(G3, ctx3, sid3, { id = b }, "n2"))
	ctx3.now = ctx3.now + 10
	local s3 = assert(E.CreateSet(G3, ctx3, "Old Hall", {}, nil, { { name = "B" }, { name = "C" } }, "paste"))
	s3.known = nil
	E.Rebuild(G3, ctx3.now)
	check(E.CanUndo(G3, again.id, ctx3), "A3: undoing a roll-in of a known Player isn't blocked by an old New List Set")
	-- a new copy of a set with a rolled-in Player keeps them when that roll-in is undone
	local G4, ctx4, sid4 = core.guild(ns, { "A", "B", "C" })
	ctx4.now = ctx4.now + 10
	local ri4 = assert(E.RollIn(G4, ctx4, sid4, { name = "Nora Vale", class = "MAGE" }, "n1"))
	ctx4.now = ctx4.now + 10
	local cp4 = assert(E.CopySet(G4, ctx4, sid4, "Sunken Vault", { id = 2 }))
	local before4 = names(G4, weapon(G4, cp4.set.id))
	ctx4.now = ctx4.now + 10
	assert(E.Undo(G4, ctx4, ri4.id))
	check(names(G4, weapon(G4, cp4.set.id)) == before4 and #G4.lists[weapon(G4, cp4.set.id)].order == 4, "A3: the copy keeps a Player whose roll-in was undone on the first set")
	-- a roll-in of a known Player whose record only the undone roll-in made carries the record itself
	local G5, ctx5, sid5 = core.guild(ns, { "A", "B", "C" })
	ctx5.now = ctx5.now + 10
	local ri5 = assert(E.RollIn(G5, ctx5, sid5, { name = "Nora Vale", class = "MAGE", guest = true }, "n1"))
	ctx5.now = ctx5.now + 10
	local s5 = assert(E.CreateSet(G5, ctx5, "Sunken Vault", { id = 2 }, nil, { { name = "A" } }, "paste"))
	ctx5.now = ctx5.now + 10
	local ri5b = assert(E.RollIn(G5, ctx5, s5.set.id, { name = "Nora Vale" }, "n2"))
	check(ri5b.p.class == "MAGE" and ri5b.p.guest, "A3: a roll-in of a known Player carries their class and Guest mark")
	ctx5.now = ctx5.now + 10
	assert(E.Undo(G5, ctx5, ri5.id))
	local np = pid(G5, "Nora Vale")
	check(np and G5.listSets[s5.set.id].members[np] and E.PlayerClass(G5, np) == "MAGE" and G5.players[np].guest, "A3: still on the second set, as she was")
end

-- A5: a Raid runs, and ends at the weekly reset, by its own week; a copy whose reset reads a second off agrees
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	G.anchor = 1000
	E.Rebuild(G, ctx.now)
	ctx.now = ctx.now + 10
	ctx.anchor = 1000
	local rid = startRaid(G, ctx, sid, { "A" })
	local O = copyOf(G, ctx.now + 60, 1001)
	check(E.IsRunning(O, rid, ctx.now + 60) and not O.raids[rid].ended, "A5: running on a copy whose reset is a second off")
	local oc = { me = "Brannoc Ironvale", now = ctx.now + 70, anchor = 1001, rank = 1 }
	local e, why = E.ChangeSetting(O, oc, "topN", 3)
	check(not e and why == "locked", "A5: and locked there too")
	-- a change from a copy that hadn't heard of the Raid is held on both
	local late = { k = "setting", key = "topN", val = 3, was = 5, t = ctx.now + 80, rec = "Mirelle Dawnmere", s = 1, id = "Mirelle Dawnmere@a5.1" }
	E.Add(G, E.Copy(late), ctx.now + 80); E.Add(O, E.Copy(late), ctx.now + 80)
	check(G.settings.topN == 5 and O.settings.topN == 5, "A5: held on both copies")
	-- the weekly reset still ends it, at its last entry, on both copies
	local late2 = { me = "Thalos Brightward", now = G.raids[rid].week + W - 1800, anchor = 1000 }
	local r2 = startRaid(G, late2, sid, { "B" })
	send(G, O, late2.now)
	local endT = G.raids[r2].week + W
	check(E.IsRunning(G, r2, endT - 1) and E.IsRunning(O, r2, endT - 1), "A5: a Raid half an hour before the reset runs on both")
	check(not E.IsRunning(G, r2, endT) and not E.IsRunning(O, r2, endT), "A5: and ends at its own weekly reset on both")
	E.Rebuild(O, endT + 5)
	check(O.raids[r2].ended == O.raids[r2].last and O.raids[r2].how == "auto", "A5: ended by itself at its last entry")
	-- a start the Log's order puts just past the reset its entry names (another officer's clock a little ahead): the
	-- Raid is in the week that holds its start, on every copy
	local J, jctx, jsid = core.guild(ns, { "A", "B" })
	J.anchor = 1000
	E.Rebuild(J, jctx.now)
	local R = 1000 + 2 * W
	assert(E.ChangeSetting(J, { me = "Mirelle Dawnmere", now = R + 5 }, "flagAt", 4))
	local jr = startRaid(J, { me = "Thalos Brightward", now = R - 1, anchor = 1000 }, jsid)
	local JO = copyOf(J, R + 10, 1001)
	check(J.raids[jr].start >= R and J.raids[jr].week == R and JO.raids[jr].week == R, "A5: a start past its named reset is in the next week")
	check(E.IsRunning(J, jr, R + 10) and E.IsRunning(JO, jr, R + 10), "A5: and it runs")
	-- missed weeks agree too: two Raids of one week, recorded on copies a second apart, are one week
	local H, hctx, hsid = core.guild(ns, { "A", "B", "C" }, nil, 100)
	H.anchor = 1000
	E.Rebuild(H, 100)
	local hour = 0
	local function night(week, list, lm, anchor)
		hour = hour + 1
		local c = { me = lm, now = 1000 + week * W + 3 * 86400 + hour * 3600, anchor = anchor }
		local saved = H.anchor
		H.anchor = anchor
		local rr = startRaid(H, c, hsid, list)
		c.now = c.now + 60
		E.EndRaid(H, c, rr)
		H.anchor = saved
	end
	night(1, { "A" }, "Thalos Brightward", 1000)
	night(1, { "B" }, "Brannoc Ironvale", 1001)
	night(2, { "A" }, "Thalos Brightward", 1000)
	night(3, { "A" }, "Brannoc Ironvale", 1001)
	local cur = 1000 + 4 * W
	check(#E.RaidWeeks(H, hsid, cur) == 3, "A5: three Raid weeks, not four (got " .. #E.RaidWeeks(H, hsid, cur) .. ")")
	check(E.Missed(H, hsid, pid(H, "B"), cur) == 2 and E.Missed(H, hsid, pid(H, "C"), cur) == 3, "A5: missed weeks counted once per week")
	check(E.Missed(H, hsid, pid(H, "B"), cur + 1) == 2, "A5: and the same with this copy's reset a second later")
	check(E.Missed(H, hsid, pid(H, "C"), 1001 + 3 * W) == 2, "A5: the current week isn't settled, whichever copy's reset")
	check(#E.MissedThatWeek(H, hsid, 1001 + W) == 1, "A5: the weekly line finds the week from either reset")
end

-- A7: once the officer ranks are picked, only the guild master changes them, on every copy (the self-audit's t11)
do
	local G, ctx = core.guild(ns, { "A", "B" })
	local O = copyOf(G, ctx.now)
	local gm = { me = "Guild Master", now = ctx.now + 10, rank = 0 }
	local gmE = assert(E.ChangeSetting(G, gm, "officerRanks", { 0, 1 }))
	check(gmE.rank == 0, "A7: the entry says who changed it was the guild master")
	local off = { me = "Some Officer", now = ctx.now + 20, rank = 1 }
	local oE = assert(E.ChangeSetting(O, off, "officerRanks", { 0, 1, 2, 3, 4 }))
	E.Add(G, E.Copy(oE), off.now); E.Add(O, E.Copy(gmE), off.now)
	check(table.concat(G.settings.officerRanks, ",") == "0,1" and table.concat(O.settings.officerRanks, ",") == "0,1", "A7: the guild master's pick stays on both copies")
	check(G.settingBy.officerRanks.rec == "Guild Master" and G.notApplied[oE.id] and G.notApplied[oE.id].why == "gm-only", "A7: the officer's change is kept in the Log, set aside")
	check(C.Describe(G, G.byId[oE.id]):find("Not applied", 1, true), "A7: and the Log says so")
	-- the guild master changes them after an officer's first pick
	local H, hctx = core.guild(ns, { "A" })
	assert(E.ChangeSetting(H, { me = "First Officer", now = hctx.now + 10, rank = 1 }, "officerRanks", { 0, 1, 2 }))
	assert(E.ChangeSetting(H, { me = "Guild Master", now = hctx.now + 20, rank = 0 }, "officerRanks", { 0, 1 }))
	check(table.concat(H.settings.officerRanks, ",") == "0,1", "A7: the guild master's change applies")
	-- someone whose rank couldn't be read is not the guild master
	local u = E.ChangeSetting(H, { me = "Unknown Rank", now = hctx.now + 30 }, "officerRanks", { 0 })
	check(not u, "A7: refused when the rank can't be read")
	-- entries from before beta4 don't say the rank: they apply as they always did
	local old = { k = "setting", key = "officerRanks", val = { 0, 1, 5 }, t = hctx.now + 40, rec = "Old Copy", s = 1, id = "Old Copy@a7.1" }
	local ranks = table.concat(H.settings.officerRanks, ",")
	E.Add(H, old, hctx.now + 40)
	check(table.concat(H.settings.officerRanks, ",") == ranks and H.notApplied[old.id] and H.notApplied[old.id].why == "gm-only",
		"A7: one that doesn't say who changed them, in a Log of today's entries, is set aside (decision 196)")
	-- a Log from back then: none of its entries say it
	local O = E.NewGuild()
	O.anchor = H.anchor
	for i, val in ipairs({ { 0, 1 }, { 0, 1, 5 } }) do
		E.Add(O, { k = "setting", key = "officerRanks", val = val, t = hctx.now + i, rec = "Old Copy", s = i, id = "Old Copy@a7." .. i }, hctx.now + 40)
	end
	check(table.concat(O.settings.officerRanks, ",") == "0,1,5", "A7: in a Log from before beta4 an old entry applies as before")
	-- a Reset never touches them, even if its entry names them
	local rs = { k = "setting", reset = true, vals = { officerRanks = { 0 }, flagAt = 3 }, was = {}, t = hctx.now + 50, rec = "Zed", s = 1, id = "Zed@a7.2" }
	E.Add(H, rs, hctx.now + 50)
	check(table.concat(H.settings.officerRanks, ",") == ranks, "A7: Reset leaves the officer ranks alone")
end

-- A8: an Undo merged with an entry its officer hadn't seen (the self-audit's t8)
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D", "E", "F" })
	local lid = weapon(G, sid)
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid, { "A", "B", "C", "D", "E", "F" })
	E.AddLoot(G, ctx, rid, { name = "Boss" }, { { id = 1 } })
	ctx.now = ctx.now + 1
	local aw = assert(awardUp(G, ctx, rid, lid, "A"))
	local O = copyOf(G, ctx.now)
	local oc = { me = "Other Officer", now = ctx.now + 5 }
	local mv = assert(E.Move(O, oc, lid, pid(O, "A"), -4, "should be higher"))
	check(names(O, lid) == "B A C D E F", "A8: the other officer's Move")
	ctx.now = ctx.now + 10
	local un = assert(E.Undo(G, ctx, aw.id))
	send(O, G, ctx.now); send(G, O, ctx.now)
	check(names(G, lid) == "B A C D E F" and names(O, lid) == "B A C D E F", "A8: the Move is kept on both copies (got " .. names(G, lid) .. ")")
	check(not G.undone[aw.id] and G.notApplied[un.id] and G.notApplied[un.id].why == "later" and G.notApplied[un.id].by == mv.id, "A8: the Undo is set aside, naming the Move")
	check(O.notApplied[un.id] and O.notApplied[un.id].by == mv.id, "A8: the same on the other copy")
	check(C.Describe(G, un):find("Not applied", 1, true), "A8: the Log says why")
	local ok, why, by = E.CanUndo(G, aw.id, ctx)
	check(not ok and why == "later" and by == mv.id, "A8: undoing the Award now names the Move to undo first")
	-- an Undo of an entry already undone is set aside too
	local H, hctx, hsid = core.guild(ns, { "A", "B", "C" })
	hctx.now = hctx.now + 10
	local ri = assert(E.RollIn(H, hctx, hsid, { name = "Nora Vale" }, "n"))
	local H2 = copyOf(H, hctx.now)
	hctx.now = hctx.now + 5
	local u1 = assert(E.Undo(H, hctx, ri.id))
	local u2 = assert(E.Undo(H2, { me = "Brannoc Ironvale", now = hctx.now + 1 }, ri.id))
	send(H2, H, hctx.now + 2)
	check(H.undone[ri.id] == u1.id and H.notApplied[u2.id] and H.notApplied[u2.id].why == "undone", "A8: a second Undo of the same entry is set aside")
	check(#H.lists[weapon(H, hsid)].order == 3, "A8: and nothing else changes")
end

-- A9: a copy catching up more than 6 hours after a Raid started (the self-audit's t4)
do
	local function same(G, O, rid, label)
		local a, b = G.raids[rid], O.raids[rid]
		check(tostring(a.ended) == tostring(b.ended) and tostring(a.how) == tostring(b.how) and a.last == b.last, label .. ": the Raid the same as a full rebuild (ended " .. tostring(b.ended) .. ", last " .. tostring(b.last) .. ")")
	end
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid)
	local T = ctx.now
	for h = 1, 5 do
		ctx.now = T + h * 3600
		E.SetStatus(G, ctx, rid, { [pid(G, "A")] = (h % 2 == 1) and "P" or "W" })
	end
	local now = T + 7 * 3600
	local O = copyOf(G, now)
	check(E.IsRunning(O, rid, now), "A9: still running on the copy that caught up")
	local R = copyOf(G, now); E.Rebuild(R, now)
	same(R, O, rid, "A9")
	-- the same after it ends, and with a held setting applied when it ended
	local H, hctx, hsid = core.guild(ns, { "A", "B", "C" })
	hctx.now = hctx.now + 10
	local hr = startRaid(H, hctx, hsid)
	local T2 = hctx.now
	local late = { k = "setting", key = "topN", val = 3, was = 5, t = T2 + 3600, rec = "Mirelle Dawnmere", s = 1, id = "Mirelle Dawnmere@a9.1" }
	E.Add(H, late, T2 + 3600)
	for h = 2, 5 do
		hctx.now = T2 + h * 3600
		E.SetStatus(H, hctx, hr, { [pid(H, "B")] = (h % 2 == 1) and "P" or "W" })
	end
	hctx.now = T2 + 5.5 * 3600
	E.EndRaid(H, hctx, hr)
	local now2 = T2 + 20 * 3600
	local HO = copyOf(H, now2)
	local HR = copyOf(H, now2); E.Rebuild(HR, now2)
	same(HR, HO, hr, "A9 with a held setting")
	check(HO.settings.topN == 3 and HO.heldApplied[late.id] == HR.heldApplied[late.id] and HO.heldApplied[late.id] == hctx.now, "A9: the held setting applied when the Raid ended, as a full rebuild has it")
	check(#HO.pending == 0 and #HO.conflicts == #HR.conflicts, "A9: nothing left waiting")
	-- Raids that really did end by themselves still do
	local GO = copyOf(G, T + 12 * 3600)
	check(GO.raids[rid].ended == T + 5 * 3600 and GO.raids[rid].how == "auto", "A9: a Raid 7 hours quiet ended by itself at its last entry")
end

-- A10: the lows
do
	-- Guests to take off count only weeks settled by the weekly reset
	local G, ctx, sid = core.guild(ns, { "A", "B" }, nil, 100)
	local function night(week, list)
		local c = { me = "Thalos Brightward", now = week * W + 3600 }
		local rid = startRaid(G, c, sid, list)
		c.now = c.now + 60
		E.EndRaid(G, c, rid)
		return c
	end
	night(1, { "A" })
	-- rolled in at the start of week 2, before its Raid
	assert(E.RollIn(G, { me = "Thalos Brightward", now = 2 * W + 60 }, sid, { name = "Guesty McGuest", guest = true }, "n1"))
	local g = pid(G, "Guesty McGuest")
	night(2, { "A" }); night(3, { "A" }); night(4, { "A" })
	night(5, { "A" })
	local away = E.GuestsToRemove(G, sid, 5 * W)
	check(#away == 0, "A10: three settled weeks away and tonight's Raid: not taken off yet (got " .. #away .. ")")
	check(E.GuestsToRemove(G, sid, 6 * W)[1] == g, "A10: after the reset, four weeks away: taken off")
	-- no bar character in a List or List Set name, so a call never changes a List's name
	local H, hctx = core.guild(ns, { "A" })
	hctx.now = hctx.now + 10
	local s = assert(E.CreateSet(H, hctx, "Raid |cffff0000Red", {}, { "Off|Spec", "Main" }, { { name = "A" } }, "paste"))
	check(H.listSets[s.set.id].name == "Raid /cffff0000Red" and E.ListByName(H, s.set.id, "Off/Spec"), "A10: bars cleaned from new names")
	hctx.now = hctx.now + 1
	local cl = assert(E.CreateList(H, hctx, s.set.id, "Loot|Council"))
	check(H.lists[cl.list.id].name == "Loot/Council", "A10: and from a new List")
	hctx.now = hctx.now + 1
	assert(E.RenameSet(H, hctx, s.set.id, "Sunken|Vault"))
	check(H.listSets[s.set.id].name == "Sunken/Vault", "A10: and from a rename")
	local k, p = C.Unpack(C.Call("c1", "r1", 5, H.lists[cl.list.id].name, 60))
	check(C.ParseCall(p).list == H.lists[cl.list.id].name, "A10: a call carries the List's name unchanged")
	-- an entry from before beta4 with a bar in a name is read without it, the same on every copy
	local old = E.Copy(s); old.id = "Old@a10.1"; old.set = { id = "sOld", name = "Old|Set" }
	old.lists = { { id = "lOld", name = "Old|List", order = {} } }
	E.Add(H, old, hctx.now)
	check(H.listSets.sOld.name == "Old/Set" and H.lists.lOld.name == "Old/List", "A10: old names read without the bar")
	-- Reset puts back every setting, not only those its officer saw changed
	local R, rctx = core.guild(ns, { "A" })
	local O = copyOf(R, rctx.now)
	assert(E.ChangeSetting(O, { me = "Other Officer", now = rctx.now + 10 }, "flagAt", 5))
	assert(E.ChangeSetting(R, { me = "Thalos Brightward", now = rctx.now + 11 }, "guestWeeks", 6))
	local rs = assert(E.AskResetSettings(R, { me = "Thalos Brightward", now = rctx.now + 20 }))
	assert(core.signAll(ns, R, rs, rctx.now + 20))
	send(O, R, rctx.now + 30); send(R, O, rctx.now + 30)
	check(R.settings.flagAt == 3 and O.settings.flagAt == 3 and R.settings.guestWeeks == 4 and O.settings.guestWeeks == 4, "A10: Reset puts back a change its officer hadn't seen")
	check(C.Describe(R, rs):find("raid weeks", 1, true) and not C.Describe(R, rs):find("in a row", 1, true), "A10: its Log line names what changed on its officer's copy")
	local none, why = E.AskResetSettings(R, { me = "Thalos Brightward", now = rctx.now + 40 })
	check(not none and why == "no-change", "A10: nothing to reset: refused")
end

-- The new fields (records, orders, spot numbers, the rank, an Undo's rules) travel: sent through the guild channel's
-- packing, every entry keeps its fingerprint and the copy that takes them gets the same Lists
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	ctx.now = ctx.now + 10
	local ri = assert(E.RollIn(G, ctx, sid, { name = "Nora Vale", class = "MAGE", guest = true }, "n1"))
	ctx.now = ctx.now + 10
	assert(E.Link(G, ctx, pid(G, "Nora Vale"), "Nora Alt", "PRIEST"))
	ctx.now = ctx.now + 10
	local cp = assert(E.CopySet(G, ctx, sid, "Sunken Vault", { id = 2 }))
	ctx.now = ctx.now + 10
	assert(E.CreateSet(G, ctx, "Old Hall", {}, nil, { { name = "Nora Vale" }, { name = "A" } }, "paste"))
	ctx.now = ctx.now + 10
	assert(E.ChangeSetting(G, { me = "Thalos Brightward", now = ctx.now, rank = 1 }, "officerRanks", { 0, 1, 2 }))
	ctx.now = ctx.now + 10
	assert(E.Undo(G, ctx, ri.id))
	local back = C.UnpackEntries(C.PackEntries(G.log))
	local O = E.NewGuild()
	E.Rebuild(O, ctx.now)
	O.anchor = 0
	local same = #back == #G.log
	for _, e in ipairs(back) do
		if C.Fingerprint(e) ~= e.h then same = false end
		E.Add(O, e, ctx.now)
	end
	check(same, "the entries keep their fingerprints through the guild channel's packing")
	local sw = weapon(G, cp.set.id)
	check(names(O, sw) == names(G, sw) and names(O, weapon(O, E.SetByName(O, "Old Hall"))) == names(G, weapon(G, E.SetByName(G, "Old Hall"))), "and the copy that takes them gets the same Lists")
	local np = pid(O, "Nora Vale")
	check(np and pid(O, "Nora Alt") == np and E.PlayerClass(O, np) == "MAGE" and O.players[np].guest, "her record, alt and Guest mark stand in on both new sets")
	check(not O.listSets[sid].members[np], "and she is off the first set, whose roll-in was undone")
end

-- C4, decision 77: an item's LC stays as it is once its call has opened (a bids reset says so), until it's settled
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	local lid = weapon(G, sid)
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid, { "A", "B", "C" })
	E.AddLoot(G, ctx, rid, { name = "Boss" }, { { id = 77, name = "Heart" }, { id = 78, name = "Fang" } })
	local up = E.UpNow(G, rid)
	check(E.MarkLC(G, ctx, { id = 78, name = "Fang" }, true, false), "C4: an item with no call yet can be made LC")
	ctx.now = ctx.now + 1
	assert(E.ResetBids(G, ctx, rid, up.key, {}))
	local e, why = E.MarkLC(G, ctx, { id = 77, name = "Heart" }, true, false)
	check(not e and why == "bids-reset", "C4: refused after its bids were reset, before its Award (" .. tostring(why) .. ")")
	check(E.ResetHeld(G, rid, up.key) and not E.ResetHeld(G, rid, up.key .. "x"), "C4: the window's rule, from the Engine")
	ctx.now = ctx.now + 1
	local aw = assert(awardUp(G, ctx, rid, lid, "A"))
	check(E.MarkLC(G, ctx, { id = 77, name = "Heart" }, true, false), "C4: allowed once it's settled")
	ctx.now = ctx.now + 1
	assert(E.MarkLC(G, ctx, { id = 77, name = "Heart" }, false, false))
	assert(E.Undo(G, ctx, aw.id))
	check(E.UpNow(G, rid).key == up.key and E.MarkLC(G, ctx, { id = 77, name = "Heart" }, true, false), "C4: an undone Award with no reset since: allowed")
	ctx.now = ctx.now + 1
	assert(E.ResetBids(G, ctx, rid, up.key, {}))
	check(select(2, E.MarkLC(G, ctx, { id = 77, name = "Heart" }, false, false)) == "bids-reset", "C4: reset again: refused again")
	check(select(2, E.MarkLC(G, ctx, { id = 77, name = "Heart" }, false, true)) == "call-open", "C4: a call in view says so first")
	ctx.now = ctx.now + 1
	E.EndRaid(G, ctx, rid)
	check(E.MarkLC(G, ctx, { id = 77, name = "Heart" }, false, false), "C4: once its Raid has ended, it can change")
end
do
	-- an item whose bids were reset, put back behind another by an undone Award, keeps its hold until its own Award
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	local lid = weapon(G, sid)
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid, { "A", "B", "C" })
	E.AddLoot(G, ctx, rid, { name = "Boss" }, { { id = 77, name = "Heart" }, { id = 78, name = "Fang" } })
	ctx.now = ctx.now + 1
	local aw = assert(awardUp(G, ctx, rid, lid, "A"))
	local fang = E.UpNow(G, rid)
	ctx.now = ctx.now + 1
	assert(E.ResetBids(G, ctx, rid, fang.key, {}))
	ctx.now = ctx.now + 1
	assert(E.Undo(G, ctx, aw.id))
	check(E.UpNow(G, rid).key ~= fang.key, "C4: the Heart is up again")
	check(select(2, E.MarkLC(G, ctx, { id = 78, name = "Fang" }, true, false)) == "bids-reset", "C4: the Fang's reset still holds it")
	check(E.MarkLC(G, ctx, { id = 77, name = "Heart" }, true, false), "C4: the Heart, never reset, can change")
	ctx.now = ctx.now + 1
	assert(awardUp(G, ctx, rid, lid, "B"))
	ctx.now = ctx.now + 1
	assert(awardUp(G, ctx, rid, lid, "C"))
	check(E.MarkLC(G, ctx, { id = 78, name = "Fang" }, true, false), "C4: after its own Award it can change")
end
