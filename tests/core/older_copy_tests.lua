-- Decision 120: from the first entry with 0.1.0-beta8's mark in the Log, a Take off or a Reset of the guild's
-- settings recorded alone (as 0.1.0-beta6 and older did) is set aside on every copy, and so is taking off as an away
-- Guest someone who isn't one. Before the mark they count, as they always did. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local T0 = 1000000
local ADA, BRAM, CORA = "Ada Brightwater", "Bram Oakhart", "Cora Vale"
local function ctx(me, t, v) return { me = me, now = t or T0, rank = 1, v = v } end
local function people(n)
	local t = {}
	for i = 1, n do t[i] = { name = "Raider" .. string.char(64 + i), class = "WARRIOR" } end
	return t
end
local function guild()
	local G = E.NewGuild()
	E.Rebuild(G, T0)
	G.anchor = 0
	return G
end
local function copyOf(e)
	local c = {}
	for k, v in pairs(e) do c[k] = v end
	return c
end
local function onAnyList(G, sid, pid)
	for _, lid in ipairs(G.listSets[sid].lists) do
		for _, p in ipairs(G.lists[lid].order) do if p == pid then return true end end
	end
	return false
end
local function orders(G, sid)
	local r = {}
	for _, lid in ipairs(G.listSets[sid].lists) do r[#r + 1] = table.concat(G.lists[lid].order, ",") end
	return table.concat(r, "|")
end
local function pidOf(G, name) return G.charIndex[E.Key(name)] end

-- ---------------------------------------------------------------- the mark
do
	local G = guild()
	local first = assert(E.CreateSet(G, ctx(ADA, T0), "Deadmines", { id = 36 }, nil, people(6), "paste"))
	check(first.v == E.ENTRY_V and E.ENTRY_V == 2, "the first entry this CrownFall records carries its mark")
	check(G.v2 == first.id, "and the Log knows where it is")
	local later = assert(E.ChangeSetting(G, ctx(ADA, T0 + 1), "guestWeeks", 6))
	check(later.v == nil, "later entries don't: one is all it takes, and the saved file stays smaller")
	check(E.ValidEntry(first, T0 + 5), "a marked entry is well formed")
	local bad = copyOf(later); bad.v = "two"
	check(not E.ValidEntry(bad, T0 + 5), "a mark that isn't a number isn't")
	-- a Start over drops what came before it, so it carries the mark whatever the Log holds
	local so = assert(E.AskStartOver(G, { me = ADA, now = T0 + 2, rank = 0 }, "Ironforge Knights"))
	check(so and G.asks[so.id] and so.v == nil, "the ask doesn't need it")
	local c = 0
	for i, me in ipairs({ BRAM, CORA }) do
		local s = E.SignAsk(G, ctx(me, T0 + 2 + i), so.id)
		if s and s.k == "start-over" then c = c + 1; check(s.v == E.ENTRY_V, "the Start over does"); check(G.v2 == s.id, "and is the mark after it") end
	end
	check(c == 1, "the guild started over")
end

-- ---------------------------------------------------------------- an older copy's Take off and Reset, after the mark
do
	local G = guild()
	local sid = assert(E.CreateSet(G, ctx(ADA, T0), "Deadmines", { id = 36 }, nil, people(6), "paste")).set.id
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 1), "guestWeeks", 6))
	local pid = pidOf(G, "RaiderC")
	local before = orders(G, sid)
	local off = assert(core.oldRemove(ns, G, ctx(BRAM, T0 + 2), sid, pid, "left"))
	check(G.notApplied[off.id] and G.notApplied[off.id].why == "needs-signoffs", "a Take off alone, after the mark, is set aside")
	check(G.listSets[sid].members[pid] and onAnyList(G, sid, pid) and orders(G, sid) == before, "they stay where they were")
	check(C.Describe(G, off):find("Not applied: it was made on an older CrownFall without sign-offs.", 1, true), "the Log says why: " .. C.Describe(G, off))
	local rs = assert(core.oldReset(ns, G, ctx(BRAM, T0 + 3)))
	check(G.notApplied[rs.id] and G.notApplied[rs.id].why == "needs-signoffs" and G.settings.guestWeeks == 6, "a Reset alone is set aside too")
	-- the same on a copy that takes them in another order, and on a rebuild
	local H = guild()
	for i = #G.log, 1, -1 do E.Add(H, copyOf(G.log[i]), T0 + 10) end
	check(orders(H, sid) == before and H.notApplied[off.id] and H.notApplied[rs.id] and H.settings.guestWeeks == 6, "another copy agrees")
	E.Rebuild(G, T0 + 10)
	check(orders(G, sid) == before and G.notApplied[off.id] and G.settings.guestWeeks == 6, "and so does a rebuild")
	-- asked and signed off, it happens as decision 118 has it
	assert(core.takeOff(ns, G, ctx(ADA, T0 + 20), sid, pid, "left"))
	check(not G.listSets[sid].members[pid] and not onAnyList(G, sid, pid), "signed off, they're off")
	assert(core.reset(ns, G, ctx(ADA, T0 + 30)))
	check(G.settings.guestWeeks == E.DEFAULTS.guestWeeks, "signed off, the settings reset")
	-- undoing the marked entry doesn't take the mark away
	local G2 = guild()
	local sid2 = assert(E.CreateSet(G2, ctx(ADA, T0, 1), "Deadmines", { id = 36 }, nil, people(6), "paste")).set.id
	check(G2.log[1].v == nil and not G2.v2, "a stand-in older copy's entry has no mark")
	local marked = assert(E.RollIn(G2, ctx(ADA, T0 + 2), sid2, { name = "Nora Vale", class = "MAGE" }, "n1"))
	check(marked.v == E.ENTRY_V and G2.v2 == marked.id, "the first entry with the mark is the mark")
	assert(E.Undo(G2, ctx(ADA, T0 + 3), marked.id))
	check(G2.undone[marked.id], "undone")
	local off2 = assert(core.oldRemove(ns, G2, ctx(BRAM, T0 + 4), sid2, pidOf(G2, "RaiderA"), "left"))
	check(G2.notApplied[off2.id] and G2.notApplied[off2.id].why == "needs-signoffs", "an undone entry is still the mark")
end

-- ---------------------------------------------------------------- before the mark, they count as they always did
do
	local G = guild()
	local sid = assert(E.CreateSet(G, ctx(ADA, T0, 1), "Deadmines", { id = 36 }, nil, people(6), "paste")).set.id
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 1, 1), "guestWeeks", 6))
	check(not G.v2, "a Log from 0.1.0-beta7 or older has no mark")
	local pid = pidOf(G, "RaiderC")
	local off = assert(core.oldRemove(ns, G, ctx(BRAM, T0 + 2), sid, pid, "left"))
	local rs = assert(core.oldReset(ns, G, ctx(BRAM, T0 + 3)))
	check(not G.notApplied[off.id] and not G.listSets[sid].members[pid] and not onAnyList(G, sid, pid), "a Take off alone counts")
	check(not G.notApplied[rs.id] and G.settings.guestWeeks == E.DEFAULTS.guestWeeks, "a Reset alone counts")
	-- beta8 arrives: what came before keeps its history, and what an older copy does after is set aside
	local mark = assert(E.ChangeSetting(G, ctx(ADA, T0 + 4), "guestWeeks", 5))
	check(mark.v == E.ENTRY_V and G.v2 == mark.id, "the first beta8 entry is the mark")
	check(not G.notApplied[off.id] and not G.listSets[sid].members[pid], "the Take off from before still counts")
	local pid2 = pidOf(G, "RaiderD")
	local off2 = assert(core.oldRemove(ns, G, ctx(BRAM, T0 + 5), sid, pid2, "left"))
	check(G.notApplied[off2.id] and G.listSets[sid].members[pid2], "one after it doesn't")
	-- an older copy out of touch recorded its Take off before the mark: merged later, it still counts, on every copy
	local late = { k = "remove", t = T0 + 3, rec = CORA, s = 9, id = CORA .. "@" .. (T0 + 3) .. ".9", set = sid, pid = pidOf(G, "RaiderE"), name = "RaiderE" }
	local H = guild()
	for _, e in ipairs(G.log) do E.Add(H, copyOf(e), T0 + 10) end
	E.Add(G, copyOf(late), T0 + 10)
	E.Add(H, copyOf(late), T0 + 10)
	check(not G.notApplied[late.id] and not G.listSets[sid].members[late.pid], "recorded before the mark, it counts")
	check(orders(G, sid) == orders(H, sid) and not H.listSets[sid].members[late.pid], "on every copy")
	-- an entry that carries the mark and is a Take off alone: no beta8 copy makes one
	local K = guild()
	local ksid = assert(E.CreateSet(K, ctx(ADA, T0, 1), "Deadmines", { id = 36 }, nil, people(6), "paste")).set.id
	local forged = { k = "remove", t = T0 + 1, rec = BRAM, s = 3, id = BRAM .. "@" .. (T0 + 1) .. ".3", set = ksid, pid = pidOf(K, "RaiderB"), name = "RaiderB", v = 2 }
	E.Add(K, forged, T0 + 2)
	check(K.notApplied[forged.id] and K.notApplied[forged.id].why == "needs-signoffs" and K.listSets[ksid].members[forged.pid], "a marked Take off alone is set aside")
end

-- ---------------------------------------------------------------- an away Guest, taken off
do
	local G = guild()
	local sid = assert(E.CreateSet(G, ctx(ADA, T0), "Deadmines", { id = 36 }, nil, people(4), "paste")).set.id
	assert(E.RollIn(G, ctx(ADA, T0 + 1), sid, { name = "Nora Vale", class = "MAGE", guest = true }, "n1"))
	local nora = pidOf(G, "Nora Vale")
	local member = pidOf(G, "RaiderB")
	check(G.players[nora].guest and not G.players[member].guest, "Nora is a Guest, RaiderB isn't")
	local g1 = assert(E.RemoveGuest(G, ctx(ADA, T0 + 2), sid, nora))
	check(not G.notApplied[g1.id] and not G.listSets[sid].members[nora], "an away Guest comes off without sign-offs")
	local g2 = assert(E.RemoveGuest(G, ctx(BRAM, T0 + 3), sid, member))
	check(G.notApplied[g2.id] and G.notApplied[g2.id].why == "not-guest" and G.listSets[sid].members[member], "someone who isn't a Guest doesn't")
	check(C.Describe(G, g2):find("Not applied: they weren't a Guest by then", 1, true), "the Log says why")
	-- a Guest who joined the guild before the away Guest's Take off keeps their spots, on every copy
	local H = guild()
	for _, e in ipairs(G.log) do E.Add(H, copyOf(e), T0 + 4) end
	assert(E.RollIn(G, ctx(ADA, T0 + 5), sid, { name = "Wren Hollow", class = "DRUID", guest = true }, "n2"))
	local wren = pidOf(G, "Wren Hollow")
	for _, e in ipairs(G.log) do if not H.byId[e.id] then E.Add(H, copyOf(e), T0 + 6) end end
	local joined = assert(E.Record(G, ctx(CORA, T0 + 7), "guest-joined-guild", { pid = wren, name = "Wren Hollow" }))
	local gone = assert(E.RemoveGuest(H, ctx(BRAM, T0 + 6), sid, wren))
	gone.t = T0 + 8
	E.Add(G, copyOf(gone), T0 + 9)
	E.Add(H, copyOf(joined), T0 + 9)
	check(G.notApplied[gone.id] and H.notApplied[gone.id] and G.listSets[sid].members[wren] and H.listSets[sid].members[wren], "joined first, they stay, on both")
	check(orders(G, sid) == orders(H, sid), "and the Lists agree")
end
