-- Decision 118: resetting the guild's settings and taking a Player off a List Set take the guild's Sign-offs needed (3 to
-- start, decision 119), the asker included, as deleting for good and Starting over do (decision 114). Real files.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local T0 = 1000000
local ADA, BRAM, CORA, DREN = "Ada Brightwater", "Bram Oakhart", "Cora Vale", "Dren Ashfall"
local function ctx(me, t, rank) return { me = me, now = t or T0, rank = rank or 1 } end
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
local function newSet(G, name, t)
	local e = assert(E.CreateSet(G, ctx(ADA, t or T0), name, { id = 36 }, nil, people(6), "paste"))
	return e.set.id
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

-- ---------------------------------------------------------------- Reset the guild's settings
do
	local G = guild()
	local sid = newSet(G, "Deadmines")
	local _, why = E.AskResetSettings(G, ctx(ADA, T0 + 1))
	check(why == "no-change", "nothing to reset: no ask")
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 2), "topN", 7))
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 3), "flagAt", 5))
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 4), "officerRanks", { 0, 1, 2 }))
	local ask = assert(E.AskResetSettings(G, ctx(ADA, T0 + 10)))
	check(ask.k == "ask" and ask.what == "reset-settings", "asking is an ask, not a reset")
	check(G.settings.topN == 7 and G.settings.flagAt == 5, "one officer's ask changes nothing")
	_, why = E.AskResetSettings(G, ctx(BRAM, T0 + 11))
	check(why == "already-asked", "one ask at a time")
	assert(E.SignAsk(G, ctx(BRAM, T0 + 20), ask.id))
	check(G.settings.topN == 7, "two of three: nothing yet")
	-- the last sign-off waits for no Raid to be running
	local r = assert(E.StartRaid(G, ctx(BRAM, T0 + 30), sid))
	_, why = E.SignAsk(G, ctx(CORA, T0 + 31), ask.id)
	check(why == "locked", "the sign-off that would reset it waits until no Raid runs")
	assert(E.EndRaid(G, ctx(BRAM, T0 + 32), r.raid or r.rid or r.id, "end"))
	local done = assert(E.SignAsk(G, ctx(CORA, T0 + 40), ask.id))
	check(G.settings.topN == E.DEFAULTS.topN and G.settings.flagAt == E.DEFAULTS.flagAt, "three officers: back to the defaults")
	check(#G.settings.officerRanks == 3, "who counts as an officer stays")
	check(G.asks[ask.id].done == done.id, "the ask is done")
	check(C.SignOffLine(G, G.byId[ask.id]):find("asked to reset the guild's settings", 1, true), "the Log says what was asked")
	check(C.SignOffLine(G, done):find("the guild's settings are back to default", 1, true), "and what the third sign-off did")
	E.Rebuild(G, T0 + 50)
	check(G.settings.topN == E.DEFAULTS.topN and #G.settings.officerRanks == 3, "a rebuild gives the same")
	-- a setting changed while the ask was open is reset too: the defaults the ask named
	_, why = E.SignAsk(G, ctx(DREN, T0 + 60), ask.id)
	check(why == "no-ask", "a done ask takes no more sign-offs")
end

do -- the reset applies the ask's defaults on every copy, whatever order the entries arrive in
	local G = guild()
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 1), "guestWeeks", 8))
	local ask = assert(E.AskResetSettings(G, ctx(ADA, T0 + 2)))
	assert(E.ChangeSetting(G, ctx(BRAM, T0 + 3), "flagAt", 6))
	assert(E.SignAsk(G, ctx(BRAM, T0 + 4), ask.id))
	assert(E.SignAsk(G, ctx(CORA, T0 + 5), ask.id))
	check(G.settings.flagAt == E.DEFAULTS.flagAt and G.settings.guestWeeks == E.DEFAULTS.guestWeeks, "a change made while it was open is put back too")
	local H = guild()
	for i = #G.log, 1, -1 do E.Add(H, copyOf(G.log[i]), T0 + 10) end
	E.Rebuild(H, T0 + 10)
	check(H.settings.flagAt == G.settings.flagAt and H.settings.guestWeeks == G.settings.guestWeeks, "another copy, entries in any order, the same")
end

-- ---------------------------------------------------------------- taking a Player off a List Set
do
	local G = guild()
	local sid = newSet(G, "Deadmines")
	local pid = G.charIndex[E.Key("RaiderC")]
	local _, why = E.AskRemove(G, ctx(ADA, T0 + 1), sid, "nobody")
	check(why == "not-on", "only someone on the List Set")
	local ask = assert(E.AskRemove(G, ctx(ADA, T0 + 2), sid, pid, "left the guild"))
	check(ask.k == "ask" and ask.what == "remove-player", "asking is an ask")
	check(G.listSets[sid].members[pid] and onAnyList(G, sid, pid), "one officer's ask takes nobody off")
	_, why = E.AskRemove(G, ctx(BRAM, T0 + 3), sid, pid, "again")
	check(why == "already-asked", "one ask per Player per List Set")
	local other = G.charIndex[E.Key("RaiderD")]
	check(E.AskRemove(G, ctx(BRAM, T0 + 4), sid, other, "also left") ~= nil, "another Player can be asked about at the same time")
	assert(E.SignAsk(G, ctx(BRAM, T0 + 10), ask.id))
	check(G.listSets[sid].members[pid], "two of three: still on")
	-- the Lists move on while the ask is open
	local lid = G.listSets[sid].lists[1]
	assert(E.Move(G, ctx(ADA, T0 + 15), lid, pid, -1, "swap"))
	local done = assert(E.SignAsk(G, ctx(CORA, T0 + 20), ask.id))
	check(not G.listSets[sid].members[pid] and not onAnyList(G, sid, pid), "three officers: off every List of the set")
	check(G.players[pid] ~= nil, "the Player stays known")
	local line = C.SignOffLine(G, done)
	check(line:find("is removed from every List in Deadmines", 1, true) and line:find("They were", 1, true), "the Log says so, and where they stood")
	check(C.SignOffLine(G, G.byId[ask.id]):find("Reason: left the guild", 1, true), "the ask carries the reason")
	local before = orders(G, sid)
	E.Rebuild(G, T0 + 30)
	check(orders(G, sid) == before and not G.listSets[sid].members[pid], "a rebuild gives the same")
	_, why = E.SignAsk(G, ctx(DREN, T0 + 40), ask.id)
	check(why == "no-ask", "a done ask takes no more sign-offs")
end

do -- two officers each give what they think is the third sign-off, out of touch: the first counts, once
	local G = guild()
	local sid = newSet(G, "Stockade")
	local pid = G.charIndex[E.Key("RaiderB")]
	local ask = assert(E.AskRemove(G, ctx(ADA, T0 + 1), sid, pid, "left"))
	assert(E.SignAsk(G, ctx(BRAM, T0 + 2), ask.id))
	local H = guild()
	for _, e in ipairs(G.log) do E.Add(H, copyOf(e), T0 + 3) end
	local c = assert(E.SignAsk(G, ctx(CORA, T0 + 10), ask.id))
	local d = assert(E.SignAsk(H, ctx(DREN, T0 + 11), ask.id))
	E.Add(G, copyOf(d), T0 + 20)
	E.Add(H, copyOf(c), T0 + 20)
	check(not G.listSets[sid].members[pid] and not H.listSets[sid].members[pid], "both copies took them off")
	check(orders(G, sid) == orders(H, sid), "and agree on every List")
	check(G.asks[ask.id].done == c.id and H.asks[ask.id].done == c.id, "the earlier sign-off is the one that did it, on both")
	check(G.notApplied[d.id] and G.notApplied[d.id].why == "done", "the later one is set aside")
end

do -- once they're off by other means, the ask has nothing left to do: here an older copy's Take off alone, in a Log
	-- from before 0.1.0-beta8's mark, where it still counts (decision 120)
	local G = guild()
	local function old(c) c.v = 1; return c end
	local sid = assert(E.CreateSet(G, old(ctx(ADA, T0)), "Gnomeregan", { id = 36 }, nil, people(6), "paste")).set.id
	local pid = G.charIndex[E.Key("RaiderE")]
	local ask = assert(E.AskRemove(G, old(ctx(ADA, T0 + 1)), sid, pid, "left"))
	assert(core.oldRemove(ns, G, ctx(BRAM, T0 + 2), sid, pid, "left"))
	check(not G.listSets[sid].members[pid] and not G.v2, "before the mark, an older copy's Take off counts")
	local _, why = E.SignAsk(G, old(ctx(CORA, T0 + 3)), ask.id)
	check(why == "not-on", "a sign-off for someone already off isn't recorded")
	check(E.WithdrawAsk(G, ctx(BRAM, T0 + 4), ask.id) == nil, "only the asker withdraws")
	assert(E.WithdrawAsk(G, ctx(ADA, T0 + 5), ask.id))
	check(E.OpenAsk(G, "remove-player", sid .. "|" .. pid, T0 + 6) == nil, "withdrawn, it's closed")
end

do -- a sign-off counts only from its own officer's copy, as every sign-off does
	local G = guild()
	local sid = newSet(G, "Uldaman")
	local pid = G.charIndex[E.Key("RaiderA")]
	local ask = assert(E.AskRemove(G, ctx(ADA, T0 + 1), sid, pid, "left"))
	local H = guild()
	for _, e in ipairs(G.log) do if e.id ~= ask.id then E.Add(H, copyOf(e), T0 + 2) end end
	local officers = function(n) return n == ADA or n == BRAM or n == CORA end
	local v, why = E.Judge(H, copyOf(ask), BRAM, officers, T0 + 2)
	check(v == "apply", "another officer's copy passing it on is enough (decision 195)")
	v, why = E.Judge(H, copyOf(ask), "Mallory", officers, T0 + 2)
	check(v == "check" and why == "signoff-carried", "carried by a raider, it's checked, not taken")
	check(E.Judge(H, copyOf(ask), ADA, officers, T0 + 2) == "apply", "from the asker's own copy it's taken")
end
