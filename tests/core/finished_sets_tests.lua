-- Decision 121: a List Set looks finished only from what the Log shows: another List Set for the same instance has had
-- Raids in E.MOVED_ON_WEEKS raid weeks since this one's last Raid (or since it was made), or one made after it has
-- everyone on it and a Raid since. Real files, no mock client.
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
	check(f["Deadmines"] and f["Deadmines"].why == "moved-on" and f["Deadmines"].by == new and f["Deadmines"].n == E.MOVED_ON_WEEKS, "three raid weeks on another List Set for the same instance: it looks finished")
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
	check(f["Deadmines Alts"] and f["Deadmines Alts"].why == "moved-on" and f["Deadmines Alts"].by == main, "made, never used, and the guild raided three weeks on another: finished")
	check(not f["Deadmines"], "the one raided isn't")
	-- archived, it isn't offered again; a List Set with no instance never is
	assert(E.DeleteSet(G, ctx(T0 + 3 * WEEK + 9100), spare))
	check(#E.FinishedSets(G, T0 + 3 * WEEK + 9200) == 0, "archived, it's off the list")
	local loose = assert(E.CreateSet(G, ctx(T0 + 3 * WEEK + 9300), "Odds and Ends", nil, nil, people(2), "paste")).set.id
	check(G.listSets[loose].inst == nil and #E.FinishedSets(G, T0 + 3 * WEEK + 9400) == 0, "one with no instance isn't judged")
end

-- ---------------------------------------------------------------- everyone moved over to a newer copy
do
	local G = guild()
	local old = newSet(G, "Deadmines", T0)
	raidOn(G, old, T0 + 100)
	local cp = assert(E.CopySet(G, ctx(T0 + 200), old, "Deadmines Fresh", DM)).set.id
	check(#E.FinishedSets(G, T0 + 300) == 0, "copied, but no Raid on the copy yet: not finished")
	local r = assert(E.StartRaid(G, ctx(T0 + 400), cp, DM)).raid
	check(#E.FinishedSets(G, T0 + 500) == 0, "while either is in use, no")
	assert(E.EndRaid(G, ctx(T0 + 3000), r))
	local f = finished(G, T0 + 4000)
	check(f["Deadmines"] and f["Deadmines"].why == "everyone" and f["Deadmines"].by == cp and f["Deadmines"].n == 1, "everyone on it is on a newer one with a Raid since: finished")
	check(not f["Deadmines Fresh"], "not the other way round: the older one wasn't made after it")
	-- someone on the old one who isn't on the new one: not everyone moved
	local H = guild()
	local o2 = newSet(H, "Deadmines", T0, nil, people(5))
	local n2 = newSet(H, "Deadmines New", T0 + 200, nil, people(4))
	raidOn(H, n2, T0 + 300)
	check(#E.FinishedSets(H, T0 + 9000) == 0, "RaiderE is only on the old one: not finished yet")
	assert(core.takeOff(ns, H, ctx(T0 + 9100), o2, H.charIndex[E.Key("RaiderE")], "moved"))
	check(#E.FinishedSets(H, T0 + 9200) == 1, "taken off, everyone left is on the new one")
	-- a rebuild gives the same answer
	E.Rebuild(H, T0 + 9300)
	local a = E.FinishedSets(H, T0 + 9300)
	check(#a == 1 and a[1].sid == o2 and a[1].by == n2, "the same after a rebuild")
end
