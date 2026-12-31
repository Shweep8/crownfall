-- Decision 121: a List Set looks finished only from what the Log shows: another List Set for the same instance has had
-- Raids in E.MOVED_ON_WEEKS raid weeks since this one's last Raid (or since it was made). Decision 220: until 0.7.0 one
-- made after it with everyone on it said so after a single Raid, which a second raid team's copy always did, and two
-- teams' List Sets never say it of each other. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E = ns.Engine

local WEEK = 604800
local T0 = 10 * WEEK + 3600
local ADA = "Ada Brightwater"
local DM = { id = 36, name = "The Deadmines" }
local function ctx(t) return { me = ADA, now = t, rank = 1 } end
local function people(n, from)
	local t = {}
	for i = 1, n do t[i] = { name = "Raider" .. string.char(64 + (from or 0) + i), class = "WARRIOR" } end
	return t
end
local function guild()
	local G = E.NewGuild()
	E.Rebuild(G, T0)
	G.anchor = 0
	return G
end
local function newSet(G, name, t, inst, list)
	return assert(E.CreateSet(G, ctx(t), name, inst or DM, nil, list or people(4), "paste")).set.id
end
local function raidOn(G, sid, t)
	local r = assert(E.StartRaid(G, ctx(t), sid, DM)).raid
	assert(E.EndRaid(G, ctx(t + 3600), r))
	return r
end
local function finished(G, now)
	local r = {}
	for _, f in ipairs(E.FinishedSets(G, now)) do r[G.listSets[f.sid].name] = f end
	return r
end

-- ---------------------------------------------------------------- moved on: raid weeks since its last Raid
do
	local G = guild()
	local old = newSet(G, "Deadmines", T0)
	raidOn(G, old, T0 + 100)
	local new = newSet(G, "Deadmines 2", T0 + WEEK, nil, people(4, 10))
	raidOn(G, new, T0 + WEEK + 100)
	raidOn(G, new, T0 + WEEK + 200)
	check(next(finished(G, T0 + WEEK + 9000)) == nil, "one raid week on the new one isn't enough, however many Raids")
	raidOn(G, new, T0 + 2 * WEEK + 100)
	check(next(finished(G, T0 + 2 * WEEK + 9000)) == nil, "two raid weeks aren't either")
	raidOn(G, new, T0 + 3 * WEEK + 100)
	local f = finished(G, T0 + 3 * WEEK + 9000)
	check(f["Deadmines"] and f["Deadmines"].by == new and f["Deadmines"].n == E.MOVED_ON_WEEKS, "three raid weeks on another List Set for the same instance: it looks finished")
	check(not f["Deadmines 2"], "the one in use doesn't")
	-- no time passing makes it so: years later with no new Raids, the same answer
	check(#E.FinishedSets(G, T0 + 200 * WEEK) == 1, "time alone changes nothing")
	-- a Raid on the old one again: not finished any more
	raidOn(G, old, T0 + 4 * WEEK + 100)
	check(next(finished(G, T0 + 4 * WEEK + 9000)) == nil, "a Raid on it again and it's in use once more")
	-- two groups taking turns on two List Sets for the same instance, every week: neither looks finished
	local H = guild()
	local a = newSet(H, "Deadmines A", T0)
	local b = newSet(H, "Deadmines B", T0, nil, people(4, 10))
	for w = 0, 5 do raidOn(H, a, T0 + w * WEEK + 100); raidOn(H, b, T0 + w * WEEK + 200) end
	check(#E.FinishedSets(H, T0 + 6 * WEEK) == 0, "two groups raiding each week: neither")
end

-- ---------------------------------------------------------------- never raided
do
	local G = guild()
	local main = newSet(G, "Deadmines", T0)
	raidOn(G, main, T0 + 100)
	-- made for next week, not used yet: not finished, though the other has had Raids before it
	local spare = newSet(G, "Deadmines Alts", T0 + 500)
	check(#E.FinishedSets(G, T0 + 600) == 0, "a new List Set with no Raids yet isn't finished")
	for w = 1, 3 do raidOn(G, main, T0 + w * WEEK + 100) end
	local f = finished(G, T0 + 3 * WEEK + 9000)
	check(f["Deadmines Alts"] and f["Deadmines Alts"].by == main, "made, never used, and the guild raided three weeks on another: finished")
	check(not f["Deadmines"], "the one raided isn't")
	-- archived, it isn't offered again; a List Set with no instance never is
	assert(E.DeleteSet(G, ctx(T0 + 3 * WEEK + 9100), spare))
	check(#E.FinishedSets(G, T0 + 3 * WEEK + 9200) == 0, "archived, it's off the list")
	local loose = assert(E.CreateSet(G, ctx(T0 + 3 * WEEK + 9300), "Odds and Ends", nil, nil, people(2), "paste")).set.id
	check(G.listSets[loose].inst == nil and #E.FinishedSets(G, T0 + 3 * WEEK + 9400) == 0, "one with no instance isn't judged")
end

-- ---------------------------------------------------------------- everyone's on a newer copy too: a second raid team's
do
	local G = guild()
	local old = newSet(G, "Deadmines", T0)
	raidOn(G, old, T0 + 100)
	local cp = assert(E.CopySet(G, ctx(T0 + 200), old, "Deadmines Fresh", DM)).set.id
	check(#E.FinishedSets(G, T0 + 300) == 0, "copied, but no Raid on the copy yet: not finished")
	raidOn(G, cp, T0 + 400)
	check(#E.FinishedSets(G, T0 + 9000) == 0, "one Raid on the copy with everyone on it: still not finished")
	raidOn(G, cp, T0 + WEEK + 400)
	-- each week the first team skips says nothing either
	check(#E.FinishedSets(G, T0 + WEEK + 9000) == 0, "nor after a week without the first one")
	raidOn(G, cp, T0 + 2 * WEEK + 400)
	check(#E.FinishedSets(G, T0 + 2 * WEEK + 9000) == 1, "a third raid week without it (the copy's first was that same week): finished")
	local f = finished(G, T0 + 2 * WEEK + 9000)
	check(f["Deadmines"] and f["Deadmines"].by == cp and not f["Deadmines Fresh"], "and not the other way round")
	-- a rebuild gives the same answer
	E.Rebuild(G, T0 + 2 * WEEK + 9300)
	local a = E.FinishedSets(G, T0 + 2 * WEEK + 9300)
	check(#a == 1 and a[1].sid == old and a[1].by == cp, "the same after a rebuild")
	-- each has a raid team of its own: never, however long one team is away
	local one = assert(E.SaveTeam(G, ctx(T0 + 2 * WEEK + 9400), nil, "Raid team 1", { { name = "RaiderA" } })).team
	assert(E.AssignTeam(G, ctx(T0 + 2 * WEEK + 9410), old, one))
	check(#E.FinishedSets(G, T0 + 2 * WEEK + 9420) == 1, "a team on one of them changes nothing")
	local two = assert(E.SaveTeam(G, ctx(T0 + 2 * WEEK + 9430), nil, "Raid team 2", { { name = "RaiderB" } })).team
	assert(E.AssignTeam(G, ctx(T0 + 2 * WEEK + 9440), cp, two))
	check(#E.FinishedSets(G, T0 + 2 * WEEK + 9450) == 0, "two teams, two List Sets: neither is finished")
	assert(E.AssignTeam(G, ctx(T0 + 2 * WEEK + 9460), cp, one))
	check(#E.FinishedSets(G, T0 + 2 * WEEK + 9470) == 1, "the same team on both: the old one is")
end
