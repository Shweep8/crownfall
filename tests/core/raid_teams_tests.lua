-- Decision 220 (0.7.0, asked for on CurseForge): raid teams. A team is a name and the characters on it, and a List Set
-- can have one. Nobody's spot changes by it; missed weeks and new people's spots go by the team. Real files, no mock.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec
local WEEK = 604800
local T0 = 10 * WEEK + 3600
local BD = { id = 1, name = "Barrow Deeps" }

local function pid(G, n) return E.PlayerOfChar(G, n) end
local function tick(ctx, n) ctx.now = ctx.now + (n or 10) end
local function N(...) local r = {}; for i, n in ipairs({ ... }) do r[i] = { name = n, class = "WARRIOR" } end; return r end
local SIX = { "Ada", "Bram", "Cora", "Dell", "Esme", "Finn" }
local function guild(list) local G, ctx, sid = core.guild(ns, list or SIX, "Thalos Brightward", T0); tick(ctx); return G, ctx, sid end
local function team(G, ctx, name, ...) local e, why = E.SaveTeam(G, ctx, nil, name, N(...)); tick(ctx); return e and e.team, why, e end
local function change(G, ctx, tid, add, del, name)
	local e, why = E.SaveTeam(G, ctx, tid, name or G.teams[tid].name, add and N(unpack(add)), del); tick(ctx); return e, why
end
local function assign(G, ctx, sid, tid) local e, why = E.AssignTeam(G, ctx, sid, tid); tick(ctx); return e, why end
local function on(G, tid)
	local r = {}
	for _, m in ipairs(E.TeamList(G, tid)) do r[#r + 1] = m.name .. (m.pid and "" or "?") end
	return table.concat(r, " ")
end
local function redo(G, now, log)
	local R = E.NewGuild()
	R.anchor = G.anchor
	for i, e in ipairs(log or G.log) do R.log[i] = E.Copy(e) end
	E.Rebuild(R, now)
	return R
end
local function orders(G)
	local r = {}
	for lid, l in pairs(G.lists) do r[#r + 1] = lid .. "=" .. table.concat(l.order, ",") end
	table.sort(r)
	return table.concat(r, " ")
end
-- a Raid with these people Present
local function raid(G, ctx, sid, ...)
	local r = assert(E.StartRaid(G, ctx, sid, BD)).raid; tick(ctx)
	local st = {}
	for _, n in ipairs({ ... }) do st[pid(G, n)] = "P" end
	assert(E.SetStatus(G, ctx, r, st)); tick(ctx)
	assert(E.EndRaid(G, ctx, r)); tick(ctx)
	return r
end
local function missed(G, sid, n, now) return (E.Missed(G, sid, pid(G, n), E.Week(now, 0))) end

-- ---------------------------------------------------------------- made, changed, assigned, deleted
do
	local G, ctx, sid = guild()
	local before = orders(G)
	local t, why, e = team(G, ctx, "Raid team 1", "Ada", "Bram", "Gale")
	check(t and on(G, t) == "Ada Bram Gale?" and E.TeamSize(G, t) == 3, "made, with a name who isn't a Player yet: " .. on(G, t))
	check(not pid(G, "Gale"), "a name on a team makes no Player, so older copies keep the same Players")
	check(C.KindOf(e) == "Raid team" and C.Describe(G, e) == "New raid team: Raid team 1, with Ada, Bram and Gale.", "the Log: " .. C.Describe(G, e))
	check(select(2, team(G, ctx, "raid TEAM 1")) == "name-taken" and select(2, team(G, ctx, "  ")) == "no-name", "one name, one team")
	e = assert(change(G, ctx, t, { "Cora", "Ada" }, { "Gale", "Finn" }))
	check(#e.add == 1 and e.add[1].name == "Cora" and #e.del == 1 and e.del[1] == "Gale" and not e.was, "the entry holds only what changed")
	check(C.Describe(G, e) == "Added to Raid team 1: Cora. Taken off Raid team 1: Gale.", "the Log: " .. C.Describe(G, e))
	check(on(G, t) == "Ada Bram Cora", "who's on it now: " .. on(G, t))
	check(select(2, change(G, ctx, t, { "Ada" })) == "no-change", "nothing changed: no entry")
	e = assert(change(G, ctx, t, nil, nil, "Alpha"))
	check(C.Describe(G, e) == "Raid team Raid team 1 renamed to Alpha." and G.teams[t].name == "Alpha", "renamed: " .. C.Describe(G, e))
	-- on a List Set
	check(not E.TeamOf(G, sid) and not E.OffTeam(G, sid, pid(G, "Finn")), "no team: nobody's outside it")
	e = assert(assign(G, ctx, sid, t))
	check(E.TeamOf(G, sid).id == t and E.OffTeam(G, sid, pid(G, "Finn")) and not E.OffTeam(G, sid, pid(G, "Ada")), "assigned")
	check(C.Describe(G, e) == "Barrow Deeps shows only Alpha now.", "the Log: " .. C.Describe(G, e))
	check(select(2, assign(G, ctx, sid, t)) == "no-change" and select(2, assign(G, ctx, sid, "tnope")) == "team-deleted", "the same again, or one that isn't there")
	check(#E.TeamSets(G, t) == 1 and E.TeamSets(G, t)[1].id == sid, "used by one List Set")
	e = assert(assign(G, ctx, sid, nil))
	check(C.Describe(G, e) == "Barrow Deeps shows everyone again." and not E.TeamOf(G, sid), "no team again: " .. C.Describe(G, e))
	assert(assign(G, ctx, sid, t))
	e = assert(E.DeleteTeam(G, ctx, t)); tick(ctx)
	check(not E.TeamOf(G, sid) and not G.listSets[sid].team and #E.TeamsInOrder(G) == 0, "deleted: its List Set shows everyone")
	check(C.Describe(G, e) == "Raid team Alpha deleted. Everyone on it keeps their spots.", "the Log: " .. C.Describe(G, e))
	check(orders(G) == before, "and through it all nobody moved")
	check(select(2, E.SaveTeam(G, ctx, t, "Alpha", N("Ada"))) == "team-deleted" and select(2, E.DeleteTeam(G, ctx, t)) == "team-deleted", "gone is gone")
	local R = redo(G, ctx.now)
	check(orders(R) == before and #E.TeamsInOrder(R) == 0, "worked out from nothing: the same")
	local ok = true
	for _, x in ipairs(G.log) do if not E.ValidEntry(x, ctx.now) then ok = false end end
	check(ok, "every entry passes the checks an entry from the guild gets")
	check(not E.CanBeUndone(e), "no Undo: it's changed back on the page")
end

-- ---------------------------------------------------------------- two officers at once
do
	local G, ctx = guild()
	local t = team(G, ctx, "Alpha", "Ada")
	local H = redo(G, ctx.now)
	local other = { me = "Mirelle Dawnmere", now = ctx.now + 1 }
	local a = assert(E.SaveTeam(G, ctx, t, "Alpha", N("Bram")))
	local b = assert(E.SaveTeam(H, other, t, "Alpha", N("Cora"), { "Ada" }))
	assert(E.Add(G, E.Copy(b), ctx.now + 5)); assert(E.Add(H, E.Copy(a), ctx.now + 5))
	check(on(G, t) == "Bram Cora" and on(H, t) == "Bram Cora", "both changes count, on both copies: " .. on(G, t) .. " / " .. on(H, t))
	-- one deletes it while the other adds to it
	ctx.now, other.now = ctx.now + 20, ctx.now + 21
	local d = assert(E.DeleteTeam(G, ctx, t))
	local c = assert(E.SaveTeam(H, other, t, "Alpha", N("Dell")))
	assert(E.Add(G, E.Copy(c), ctx.now + 5)); assert(E.Add(H, E.Copy(d), ctx.now + 5))
	check(not G.teams[t] and not H.teams[t], "deleted first: gone on both")
	check(C.Describe(G, c):find("Not applied: that raid team had been deleted by then.", 1, true) ~= nil, "and the later one says why: " .. C.Describe(G, c))
end

-- ---------------------------------------------------------------- alts: a team holds characters
do
	local G, ctx, sid = guild()
	assert(E.Link(G, ctx, pid(G, "Ada"), "Ada Alt", "MAGE", true)); tick(ctx)
	local one, two = team(G, ctx, "One", "Ada", "Bram"), team(G, ctx, "Two", "Ada Alt", "Cora")
	check(on(G, one) == "Ada Bram" and on(G, two) == "Ada Alt Cora", "on both teams, with a character each: " .. on(G, two))
	local who = E.TeamPlayers(G, two)
	check(who[pid(G, "Ada")] == "ada alt", "the Player is on it once, by the alt")
	assert(assign(G, ctx, sid, two))
	check(not E.OffTeam(G, sid, pid(G, "Ada")), "and counts on that team's Lists")
	-- both characters on one team: one Player, the one put on last
	assert(change(G, ctx, two, { "Ada" }))
	check(on(G, two) == "Ada Cora" and E.TeamSize(G, two) == 2, "two of their characters are still one Player")
	-- a separate Player is on a team, then is linked: the team knows them as their main at once
	local three = team(G, ctx, "Three", "Dell", "Esme")
	assert(E.Link(G, ctx, pid(G, "Dell"), "Esme", nil, true)); tick(ctx)
	check(on(G, three) == "Dell", "linked, they're on it once: " .. on(G, three))
	assert(change(G, ctx, three, nil, { "Dell" }))
	check(E.TeamPlayers(G, three)[pid(G, "Dell")] == "esme" and on(G, three) == "Esme", "taken off by their main, the alt still brings them")
	-- and unlinked again
	assert(E.Unlink(G, ctx, pid(G, "Dell"), "Esme")); tick(ctx)
	check(on(G, three) == "Esme?" and not E.TeamPlayers(G, three)[pid(G, "Dell")], "unlinked: a name again, not a Player")
	check(on(redo(G, ctx.now), three) == "Esme?", "worked out from nothing: the same")
end

-- ---------------------------------------------------------------- missed weeks go by the team
do
	local G, ctx, sid = guild()
	for w = 0, 3 do ctx.now = T0 + w * WEEK + 500; raid(G, ctx, sid, "Ada", "Bram") end
	ctx.now = T0 + 4 * WEEK
	check(missed(G, sid, "Finn", ctx.now) == 4 and missed(G, sid, "Cora", ctx.now) == 4, "four weeks missed with no team")
	-- the first team put on the List Set: those on it keep what they missed, the rest miss nothing
	local t = team(G, ctx, "Alpha", "Ada", "Bram", "Cora")
	assert(assign(G, ctx, sid, t))
	check(missed(G, sid, "Cora", ctx.now) == 4 and select(2, E.Missed(G, sid, pid(G, "Cora"), E.Week(ctx.now, 0))) == true, "on the team: their missed weeks stand")
	check(missed(G, sid, "Finn", ctx.now) == 0 and select(2, E.Missed(G, sid, pid(G, "Finn"), E.Week(ctx.now, 0))) == false, "not on it: none, and not flagged")
	local that = E.MissedThatWeek(G, sid, E.Week(T0 + 3 * WEEK, 0))
	check(#that == 1 and that[1] == pid(G, "Cora"), "the Log's weekly line names only the team")
	-- put on it later: counted from then
	assert(change(G, ctx, t, { "Finn" }))
	check(missed(G, sid, "Finn", ctx.now) == 0, "added today: nothing missed yet, not four weeks")
	for w = 4, 5 do ctx.now = T0 + w * WEEK + 500; raid(G, ctx, sid, "Ada") end
	ctx.now = T0 + 6 * WEEK
	check(missed(G, sid, "Finn", ctx.now) == 2 and missed(G, sid, "Cora", ctx.now) == 6 and missed(G, sid, "Dell", ctx.now) == 0,
		"two Raids later: two for them, six for one there all along, none for one not on it: " .. missed(G, sid, "Finn", ctx.now))
	-- taken off and put back: from then again
	assert(change(G, ctx, t, nil, { "Finn" })); assert(change(G, ctx, t, { "Finn" }))
	check(missed(G, sid, "Finn", ctx.now) == 0, "off and on again starts over")
	-- swapping the character they bring doesn't
	assert(E.Link(G, ctx, pid(G, "Cora"), "Cora Alt", "MAGE")); tick(ctx)
	assert(change(G, ctx, t, { "Cora Alt" }, { "Cora" }))
	check(on(G, t):find("Cora Alt") and missed(G, sid, "Cora", ctx.now) == 6, "bringing an alt instead keeps their count")
	-- no team any more: those who weren't on it count from now
	assert(assign(G, ctx, sid, nil))
	check(missed(G, sid, "Dell", ctx.now) == 0 and missed(G, sid, "Cora", ctx.now) == 6, "no team: nobody turns up with weeks they weren't on")
	local R = redo(G, ctx.now)
	local same = true
	for _, n in ipairs(SIX) do if missed(R, sid, n, ctx.now) ~= missed(G, sid, n, ctx.now) then same = false end end
	check(same, "worked out from nothing: the same counts")
end
-- someone on the team as their own Player joins their main (decision 219): their weeks go on
do
	local G, ctx, sid = guild()
	local t = team(G, ctx, "Alpha", "Ada", "Finn")
	assert(assign(G, ctx, sid, t))
	for w = 0, 1 do ctx.now = T0 + w * WEEK + 500; raid(G, ctx, sid, "Ada") end
	ctx.now = T0 + 2 * WEEK
	check(missed(G, sid, "Finn", ctx.now) == 2 and missed(G, sid, "Bram", ctx.now) == 0, "before the link")
	assert(E.Link(G, ctx, pid(G, "Bram"), "Finn", nil, true)); tick(ctx)
	check(on(G, t) == "Ada Finn" and pid(G, "Finn") == pid(G, "Bram") and missed(G, sid, "Bram", ctx.now) == 2, "linked: the main is on the team by them, with their two weeks")
end

-- ---------------------------------------------------------------- a new member's spot is below the team's top
do
	local names = {}
	for i = 1, 20 do names[i] = "Raider" .. string.char(64 + i) end
	local bad, worst, spots = 0, 99, {}
	for k = 1, 60 do
		local G, ctx, sid = guild(names)
		local mine = {}
		for i = 2, 20, 2 do mine[#mine + 1] = names[i] end
		local t = team(G, ctx, "Alpha", unpack(mine))
		assert(assign(G, ctx, sid, t))
		local who = "New" .. string.char(64 + k % 26) .. string.char(97 + k % 7) .. k
		assert(change(G, ctx, t, { who }))
		assert(E.RollIn(G, ctx, sid, { name = who, class = "MAGE" }, "2026-12-0" .. (k % 9 + 1))); tick(ctx)
		for _, lid in ipairs(G.listSets[sid].lists) do
			local n = 0
			for _, p in ipairs(G.lists[lid].order) do
				if not E.OffTeam(G, sid, p) then n = n + 1; if p == pid(G, who) then break end end
			end
			if n <= 5 then bad = bad + 1 end
			if n < worst then worst = n end
			spots[n] = true
		end
	end
	check(bad == 0, "never in the team's top 5, on 60 rolls of 3 Lists: best was " .. worst)
	check(spots[6] and spots[11], "from right below it to the bottom")
	-- a team smaller than the top N: at the bottom, as on a small List
	local G, ctx, sid = guild(names)
	local t = team(G, ctx, "Few", "RaiderA", "RaiderB")
	assert(assign(G, ctx, sid, t))
	local e = assert(E.RollIn(G, ctx, sid, { name = "Newcomer", class = "MAGE" }, "2026-12-01"))
	for _, c in pairs(e.ch) do check(c.at[pid(G, "Newcomer")] == 21, "two on the team: at the bottom") end
end

-- ---------------------------------------------------------------- who's on the team and not on its Lists
do
	local G, ctx, sid = guild()
	local t = team(G, ctx, "Alpha", "Ada", "Gale", "Hale")
	assert(assign(G, ctx, sid, t))
	local out = E.NotOnSet(G, sid, E.TeamList(G, t))
	check(#out == 2 and out[1].name == "Gale" and out[2].name == "Hale", "the two who have no spot there")
	for _, m in ipairs(out) do assert(E.RollIn(G, ctx, sid, m, "2026-12-01")); tick(ctx) end
	check(#E.NotOnSet(G, sid, E.TeamList(G, t)) == 0 and on(G, t) == "Ada Gale Hale" and E.TeamPlayers(G, t)[pid(G, "Gale")] == "gale",
		"each has one now, with no Raid running, and the team knows them as Players")
	-- a List Set made from the team
	local e = assert(E.CreateSet(G, ctx, "Barrow Deeps 2", BD, nil, E.TeamList(G, t), "guild")); tick(ctx)
	check(E.SetByName(G, "Barrow Deeps 2") and #E.NotOnSet(G, e.set.id, E.TeamList(G, t)) == 0 and #e.players == 0, "a List Set from a team has everyone on it")
end

-- ---------------------------------------------------------------- a fresh start that keeps today's Lists keeps the teams
do
	local G, ctx, sid = guild()
	for w = 0, 2 do ctx.now = T0 + w * WEEK + 500; raid(G, ctx, sid, "Ada") end
	ctx.now = T0 + 3 * WEEK
	local t = team(G, ctx, "Alpha", "Ada", "Bram", "Gale")
	assert(assign(G, ctx, sid, t))
	assert(change(G, ctx, t, { "Finn" }))
	local before = { on(G, t), missed(G, sid, "Finn", ctx.now), missed(G, sid, "Bram", ctx.now), missed(G, sid, "Cora", ctx.now) }
	check(before[2] == 0 and before[3] == 3 and before[4] == 0, "before it")
	local gm = { me = ctx.me, now = ctx.now, rank = 0 }
	local ask = assert(E.AskFreshStart(G, gm, "Test Guild")); core.signAll(ns, G, ask, ctx.now)
	check(E.StartOf(G) ~= nil and #G.log < 5, "the Log is short again: " .. #G.log)
	local after = { on(G, t), missed(G, sid, "Finn", ctx.now), missed(G, sid, "Bram", ctx.now), missed(G, sid, "Cora", ctx.now) }
	check(table.concat(before, "|") == table.concat(after, "|") and E.TeamOf(G, sid) and E.TeamOf(G, sid).id == t, "the team, its List Set and the counts are as they were: " .. table.concat(after, "|"))
	local R = redo(G, ctx.now + 100)
	check(on(R, t) == before[1] and E.TeamOf(R, sid).id == t and missed(R, sid, "Finn", ctx.now) == 0, "and from the short Log alone")
end

-- ---------------------------------------------------------------- damaged entries do no harm
do
	local G, ctx, sid = guild()
	local t = team(G, ctx, "Alpha", "Ada")
	assert(assign(G, ctx, sid, t))
	check(not E.ValidEntry({ id = "x@1.1", k = "raid-team", rec = "x", t = 1, team = 5 }), "a team that isn't text is refused")
	check(not E.ValidEntry({ id = "x@1.1", k = "raid-team", rec = "x", t = 1, team = "t", add = "Ada" }), "so is a list that isn't one")
	for i, f in ipairs({ { team = t, add = { 5, {}, { name = 7 }, { name = "" }, { name = "Bram", class = 9 } }, del = { 4, {}, "" } }, { add = {} }, { team = "tx", new = true },
		{ team = t, name = {} } }) do
		local e = { id = "Mirelle Dawnmere@" .. (ctx.now + i) .. "." .. i, k = "raid-team", rec = "Mirelle Dawnmere", t = ctx.now + i, s = i }
		for k, v in pairs(f) do e[k] = v end
		if E.ValidEntry(e, ctx.now + 50) then E.Add(G, e, ctx.now + 50) end
		check(type(C.Describe(G, e)) == "string", "its line in the Log still reads, " .. i)
	end
	check(not G.broken and on(G, t) == "Ada Bram" and E.TeamOf(G, sid).id == t, "nothing broke: " .. on(G, t))
	check(G.teams.tx and E.TeamSize(G, "tx") == 0, "one with no name is still a team")
end
