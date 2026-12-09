-- Scale (the profiling of 1, 2 and 4 years of data): the readable copy replays the Log once however many Undos it
-- holds; a rebuild walks only the Raids still running; missed weeks are worked out once per state and fresh after each
-- entry; a roll-in's status written as text doesn't break describing or finding entries. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec
local W = E.WEEK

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
local LIST = { "P1", "P2", "P3", "P4", "P5", "P6", "P7", "P8" }

-- ---------------------------------------------------------------- the readable copy: one replay
do
	local G, ctx, sid = core.guild(ns, LIST)
	local lid = weapon(G, sid)
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid, LIST)
	local undone, kept
	for i = 1, 12 do
		ctx.now = ctx.now + 5
		E.AddLoot(G, ctx, rid, { name = "Boss" }, { { id = 100 + i } })
		ctx.now = ctx.now + 1
		local aw = assert(awardUp(G, ctx, rid, lid, LIST[1 + (i % 8)]))
		if i % 3 == 0 then
			ctx.now = ctx.now + 1
			assert(E.Undo(G, ctx, aw.id))
			undone = aw
		else
			kept = aw
		end
	end
	local real, n = E.Rebuild, 0
	E.Rebuild = function(...) n = n + 1; return real(...) end
	local text = C.Readable(G, { what = "log", offset = 0 })
	E.Rebuild = real
	check(n == 1, "the readable Log replays the Log once, Undos and all (" .. n .. " replays)")
	local rows = {}
	for line in (text .. "\n"):gmatch("(.-)\n") do rows[#rows + 1] = line end
	check(#rows == #G.log + 1, "a row for every entry, and the heading")
	local keptRow, undoneRow
	for i, e in ipairs(G.log) do
		if e.id == kept.id then keptRow = rows[i + 1] end
		if e.id == undone.id then undoneRow = rows[i + 1] end
	end
	check(keptRow and keptRow:find("to 8th", 1, true), "an Award says where its winner went")
	check(undoneRow and not undoneRow:find(" to ", 1, true) and undoneRow:find("\tyes$"), "an undone Award moved nobody, and says it's undone")
end

-- ---------------------------------------------------------------- only running Raids are walked
do
	local G, ctx, sid = core.guild(ns, LIST)
	ctx.now = ctx.now + 10
	local r1 = startRaid(G, ctx, sid, LIST)
	check(G.open[r1] ~= nil, "a running Raid is open")
	ctx.now = ctx.now + 60
	assert(E.EndRaid(G, ctx, r1, "end"))
	check(G.open[r1] == nil, "an ended one isn't")
	ctx.now = ctx.now + W
	local r2 = startRaid(G, ctx, sid, LIST)
	-- the clock ends it, and an earlier entry arriving takes that back
	E.Rebuild(G, ctx.now + 7 * 3600)
	check(G.raids[r2].ended and G.open[r2] == nil, "the clock ending a Raid closes it")
	local O = E.NewGuild()
	O.anchor = G.anchor
	for _, e in ipairs(G.log) do E.Add(O, E.Copy(e), ctx.now + 7 * 3600) end
	check(O.raids[r2].ended and O.open[r2] == nil, "the same, entry by entry")
	E.Rebuild(G, ctx.now)
	check(not G.raids[r2].ended and G.open[r2] ~= nil, "before the six hours it runs again")
end

-- ---------------------------------------------------------------- missed weeks: worked out once, fresh after each entry
do
	local G, ctx, sid = core.guild(ns, LIST)
	G.settings.missedOn = true
	ctx.now = ctx.now + 10
	local r1 = startRaid(G, ctx, sid, { "P1", "P2" })
	ctx.now = ctx.now + 60
	assert(E.EndRaid(G, ctx, r1, "end"))
	local cur = E.Week(ctx.now, G.anchor) + W
	local p3 = pid(G, "P3")
	local a = E.Missed(G, sid, p3, cur)
	local weeks = E.RaidWeeks(G, sid, cur)
	check(E.RaidWeeks(G, sid, cur) == weeks, "asked again, the raid weeks aren't worked out again")
	-- another Raid that week, P3 there: the next entry clears what was worked out
	ctx.now = ctx.now + 120
	local r2 = startRaid(G, ctx, sid, { "P3" })
	ctx.now = ctx.now + 60
	assert(E.EndRaid(G, ctx, r2, "end"))
	local b = E.Missed(G, sid, p3, cur)
	check(a == 1 and b == 0, "missed weeks follow the newest entry (" .. tostring(a) .. ", " .. tostring(b) .. ")")
end

-- ---------------------------------------------------------------- a status written as text
do
	local G, ctx, sid = core.guild(ns, LIST)
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid, LIST)
	ctx.now = ctx.now + 1
	local ri = assert(E.RollIn(G, ctx, sid, { name = "Zed Quark", guest = true }, "night1", rid, "P"))
	check(type(ri.st) ~= "table", "a roll-in in a Raid writes its status as text")
	local ok, words = pcall(C.Describe, G, ri)
	check(ok and type(words) == "string", "and it's described all the same")
	local fake = E.Copy(ri)
	fake.k = "attendance"
	ok = pcall(C.Describe, G, fake)
	check(ok, "an attendance entry with a status as text doesn't break describing it")
end

-- ---------------------------------------------------------------- a batch of arrivals: one rebuild
do
	local G, ctx, sid = core.guild(ns, LIST)
	local lid = weapon(G, sid)
	ctx.now = ctx.now + 10
	local rid = startRaid(G, ctx, sid, LIST)
	for i = 1, 6 do
		ctx.now = ctx.now + 5
		E.AddLoot(G, ctx, rid, { name = "Boss" }, { { id = 200 + i } })
		ctx.now = ctx.now + 1
		local aw = assert(awardUp(G, ctx, rid, lid, LIST[i]))
		if i == 3 then ctx.now = ctx.now + 1; assert(E.Undo(G, ctx, aw.id)) end
	end
	-- a copy that has the first entry, then gets the rest newest first, as a catch-up can
	local O = E.NewGuild()
	O.anchor = G.anchor
	E.Add(O, E.Copy(G.log[1]), ctx.now)
	local real, n = E.Rebuild, 0
	E.Rebuild = function(...) n = n + 1; return real(...) end
	E.Batch(O, ctx.now, function()
		for i = #G.log, 2, -1 do E.Add(O, E.Copy(G.log[i]), ctx.now) end
	end)
	E.Rebuild = real
	check(n == 1, "entries out of order in one batch work the Log out once (" .. n .. " times)")
	check(core.names(O, E, lid) == core.names(G, E, lid), "and give the same Lists")
	check(#O.log == #G.log and O.undone[G.log[#G.log - 0].id] == G.undone[G.log[#G.log].id], "the same Log")
	-- a failure inside the batch still leaves the Log worked out, and no batch open
	local P = E.NewGuild()
	P.anchor = G.anchor
	E.Add(P, E.Copy(G.log[1]), ctx.now)
	local ok = pcall(E.Batch, P, ctx.now, function()
		E.Add(P, E.Copy(G.log[#G.log]), ctx.now)
		E.Add(P, E.Copy(G.log[2]), ctx.now)
		error("boom")
	end)
	check(not ok and P.batch == nil, "an error in a batch closes it")
	check(P.index[G.log[2].id] == 2, "and the Log is worked out all the same")
end
