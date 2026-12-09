-- Which entries a copy takes (the self-audit's A4, A6, B1, B3, B11 and decision 98): every entry is checked for
-- damage before it joins the Log; an old entry by someone who's no longer an officer waits for a vouch and is taken
-- once a later officer entry, an officer's copy or an officer's fingerprint vouches for it; a chain that arrives newest
-- first settles. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local function pid(G, n) return core.pid(G, E, n) end
local function weapon(G, sid) return E.ListByName(G, sid, "Weapon") end
local function names(G, lid) return core.names(G, E, lid) end

-- ---------------------------------------------------------------- E.ValidEntry (A6, B11)
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	ctx.now = ctx.now + 10
	local mv = assert(E.Move(G, ctx, weapon(G, sid), pid(G, "B"), -1, "test"))
	check(E.ValidEntry(mv, ctx.now), "a real entry is well formed")
	for _, e in ipairs(G.log) do check(E.ValidEntry(e, ctx.now), "every recorded entry passes: " .. e.k) end
	local function bad(change, what)
		local e = E.Copy(mv)
		change(e)
		local ok, why = E.ValidEntry(e, ctx.now)
		check(not ok, what .. " is refused (" .. tostring(why) .. ")")
	end
	bad(function(e) e.id = nil end, "no id")
	bad(function(e) e.id = 12 end, "a number for an id")
	bad(function(e) e.k = {} end, "a table for a kind")
	bad(function(e) e.rec = nil end, "no recorder")
	bad(function(e) e.t = "soon" end, "a word for a time")
	bad(function(e) e.t = 0 / 0 end, "a time that isn't a number (NaN)")
	bad(function(e) e.t = math.huge end, "an endless time")
	bad(function(e) e.t = -5 end, "a time before 1970")
	bad(function(e) e.t = ctx.now + 3 * 86400 end, "a time three days ahead")
	bad(function(e) e.s = "x" end, "a word for a counter")
	bad(function(e) e.h = 5 end, "a number for a fingerprint")
	bad(function(e) e.ch = "x" end, "a word for the changes")
	bad(function(e) for lid in pairs(e.ch) do e.ch[lid] = "x" end end, "a word for one List's change")
	bad(function(e) for _, c in pairs(e.ch) do c.a = { 1, 2 } end end, "numbers for Players")
	bad(function(e) for _, c in pairs(e.ch) do c.b = "x" end end, "a word for the Players before")
	bad(function(e) for _, c in pairs(e.ch) do c.at = { x = "top" } end end, "a word for a spot")
	bad(function(e) for _, c in pairs(e.ch) do c.at = { x = 0 / 0 } end end, "NaN for a spot")
	bad(function(e) for _, c in pairs(e.ch) do c.after = { x = 3 } end end, "a number for the Player above")
	bad(function(e) e.prev = "x" end, "a word for the previous entries")
	bad(function(e) for lid in pairs(e.prev) do e.prev[lid] = 7 end end, "a number for a previous entry")
	bad(function(e) e.pf = { x = {} } end, "a table for a previous fingerprint")
	bad(function(e) e.ch = nil end, "previous entries with no changes")
	bad(function(e) e.raid = {} end, "a table for a Raid")
	bad(function(e) e.note = 5 end, "a number for a note")
	bad(function(e) e.week = 0 / 0 end, "NaN for a week")
	bad(function(e) e.st = { x = 5 } end, "a number for a status")
	local newer = E.Copy(mv); newer.shiny = { anything = true }
	check(E.ValidEntry(newer, ctx.now), "a field a newer CrownFall adds is let through")
	check(E.ValidEntry(E.Copy(mv)), "with no clock, a time ahead isn't checked")
	-- E.Add and E.Judge use it: a damaged entry never joins the Log, and the guild's data still works out
	local broken = E.Copy(mv); broken.id = "x@1"; broken.ch = { [weapon(G, sid)] = { a = "oops" } }; broken.h = nil
	local n = #G.log
	local ok, why = E.Add(G, broken, ctx.now)
	check(not ok and why == "bad" and #G.log == n, "E.Add refuses it")
	check(E.Judge(G, broken, "Thalos Brightward", function() return true end, ctx.now) == "refuse", "E.Judge refuses it")
	check(E.Rebuild(G, ctx.now) and names(G, weapon(G, sid)) == "B A C", "the Lists are as they were")
end

-- ---------------------------------------------------------------- decision 98 (A4, B3)
do
	-- Kaelith was an officer and ran the night; since then she left the guild. Thalos still is. The guild master set
	-- Sign-offs needed to 1, so one officer's word is enough (decision 123 has more at 2 or 3)
	local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
	assert(E.ChangeSetting(G, { me = "Thalos Brightward", now = ctx.now, rank = 0 }, "signoffs", 1))
	local officers = { ["Thalos Brightward"] = true }
	local function isOfficer(n)
		if officers[n] then return true end
		if n == "Unknown Person" then return nil end
		return false
	end
	local other = E.NewGuild(); other.anchor = 0
	for _, e in ipairs(G.log) do E.Add(other, E.Copy(e), ctx.now) end
	local kc = { me = "Kaelith Ashveil", now = ctx.now + 10 }
	local old = assert(E.Move(other, kc, weapon(other, sid), pid(other, "C"), -2, "her last change"))
	local tc = { me = "Thalos Brightward", now = ctx.now + 20 }
	local later = assert(E.Move(other, tc, weapon(other, sid), pid(other, "B"), -1, "his change after"))
	check(later.pf and later.pf[weapon(other, sid)] == old.h:sub(1, 12), "the later entry carries the old one's fingerprint")

	-- the old entry alone, from a raider's copy or her own: it waits, and is never applied on its own
	check(E.Judge(G, E.Copy(old), "Pell Harrow", isOfficer) == "wait", "her old entry, passed on by a raider, waits")
	check(E.Judge(G, E.Copy(old), "Kaelith Ashveil", isOfficer) == "wait", "and from her own copy, it waits too")
	-- the later entry by a current officer arrives: held (its previous entry hasn't joined), and it vouches (B1)
	local l = E.Copy(later)
	check(E.Judge(G, l, "Thalos Brightward", isOfficer) == "hold", "his later entry waits for hers")
	check(E.Vouch(G, l) == true, "and vouches for the entries before it")
	check(E.Vouch(G, l) == false, "(vouching twice adds nothing)")
	local o = E.Copy(old)
	check(E.Judge(G, o, "Pell Harrow", isOfficer) == "apply", "now her old entry is taken")
	E.Add(G, o, ctx.now + 30)
	check(E.Judge(G, l, "Thalos Brightward", isOfficer) == "apply", "and then his")
	E.Add(G, l, ctx.now + 30)
	check(names(G, weapon(G, sid)) == names(other, weapon(other, sid)), "the copies agree: " .. names(G, weapon(G, sid)))

	-- an officer's copy passing it on vouches for it too
	local G2 = E.NewGuild(); G2.anchor = 0
	for _, e in ipairs(G.log) do if e.id ~= old.id and e.id ~= later.id then E.Add(G2, E.Copy(e), ctx.now) end end
	check(E.Judge(G2, E.Copy(old), "Thalos Brightward", isOfficer) == "apply", "an officer's copy sends it: taken")
	-- and an officer's fingerprint (heard in a hello, or an officer's answer to an ask)
	local G3 = E.NewGuild(); G3.anchor = 0
	for _, e in ipairs(G2.log) do E.Add(G3, E.Copy(e), ctx.now) end
	G3.heard = { [old.h:sub(1, 12)] = true }
	check(E.Judge(G3, E.Copy(old), "Pell Harrow", isOfficer) == "apply", "an officer's fingerprint: taken")

	-- made up in her name since she left: nothing vouches for it, so it waits and is never taken
	local fake = assert(E.Move(other, { me = "Kaelith Ashveil", now = ctx.now + 40 }, weapon(other, sid), pid(other, "A"), -1, "made up"))
	check(E.Judge(G, E.Copy(fake), "Kaelith Ashveil", isOfficer) == "wait", "an entry nothing vouches for waits")
	check(not G.byId[fake.id], "and isn't in the Log")
	-- someone the roster can't place yet: to check, not refused
	local u = E.Copy(fake); u.rec = "Unknown Person"; u.id = "Unknown Person@1.1"; u.h = nil
	check(E.Judge(G, u, "Unknown Person", isOfficer) == "check", "a recorder the roster can't place yet is checked later, not refused")
	-- a changed entry is refused whoever sends it
	local t = E.Copy(old); t.note = "changed"
	check(E.Judge(G3, t, "Thalos Brightward", isOfficer) == "refuse", "a changed entry is refused even from an officer's copy")
end

-- ---------------------------------------------------------------- B1: a chain that arrives newest first settles
do
	local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D" })
	local officers = { ["Thalos Brightward"] = true }
	local function isOfficer(n) return officers[n] or false end
	local other = E.NewGuild(); other.anchor = 0
	for _, e in ipairs(G.log) do E.Add(other, E.Copy(e), ctx.now) end
	local chain = {}
	for i = 1, 5 do
		local c = { me = "Thalos Brightward", now = ctx.now + 10 * i }
		chain[i] = assert(E.Move(other, c, weapon(other, sid), pid(other, ({ "B", "C", "D", "A", "C" })[i]), -1, "step " .. i))
	end
	-- a raider's copy passes them on, newest first; only the newest is vouched for (an officer's hello)
	G.heard = { [chain[5].h:sub(1, 12)] = true }
	local waiting = {}
	for i = 5, 1, -1 do waiting[i] = E.Copy(chain[i]) end
	local applied, rounds = 0, 0
	repeat
		local moved = false
		rounds = rounds + 1
		for i = 1, 5 do
			local e = waiting[i]
			if e then
				local v = E.Judge(G, e, "Pell Harrow", isOfficer)
				if v == "hold" then if E.Vouch(G, e) then moved = true end
				elseif v == "apply" then E.Vouch(G, e); E.Add(G, e, ctx.now + 100); waiting[i] = nil; applied = applied + 1; moved = true end
			end
		end
	until not moved or rounds > 20
	check(applied == 5, "all five settle: " .. applied)
	check(names(G, weapon(G, sid)) == names(other, weapon(other, sid)), "and the Lists agree")
end

-- ---------------------------------------------------------------- decision 79 at every copy: the guild master's pick
do
	local G, ctx, sid = core.guild(ns, { "A", "B" })
	local ranks = { ["Thalos Brightward"] = 0, ["Brannoc Ironvale"] = 1 }
	local function isOfficer(n) return ranks[n] ~= nil end
	local function rankOf(n) return ranks[n] end
	assert(E.ChangeSetting(G, { me = "Thalos Brightward", rank = 0, now = ctx.now + 5 }, "officerRanks", { 0, 1 }))
	local other = E.NewGuild(); other.anchor = 0
	for _, e in ipairs(G.log) do E.Add(other, E.Copy(e), ctx.now) end
	-- Brannoc's copy says he's the guild master (it isn't so): his own copy sending it is no vouch
	local forged = assert(E.ChangeSetting(other, { me = "Brannoc Ironvale", rank = 0, now = ctx.now + 10 }, "officerRanks", { 0, 1, 2 }))
	check(E.Judge(G, E.Copy(forged), "Brannoc Ironvale", isOfficer, nil, nil, rankOf) == "wait", "an officer's change to the ranks that claims the guild master's rank waits")
	check(E.Judge(G, E.Copy(forged), "Pell Harrow", isOfficer, nil, nil, rankOf) == "check", "passed on by a raider: to check")
	-- the real guild master's change is taken, and so is one another officer's copy vouches for (an old guild master's)
	local real = assert(E.ChangeSetting(other, { me = "Thalos Brightward", rank = 0, now = ctx.now + 20 }, "officerRanks", { 0, 1, 3 }))
	check(E.Judge(G, E.Copy(real), "Thalos Brightward", isOfficer, nil, nil, rankOf) ~= "wait", "the guild master's own change is taken")
	ranks["Thalos Brightward"] = 1
	ranks["Kaelith Ashveil"] = 0
	check(E.Judge(G, E.Copy(real), "Thalos Brightward", isOfficer, nil, nil, rankOf) == "wait", "Thalos isn't the guild master any more: his own copy sending it waits")
	check(E.Judge(G, E.Copy(real), "Brannoc Ironvale", isOfficer, nil, nil, rankOf) ~= "wait", "another officer's copy vouches for it: taken")
	check(E.Judge(G, E.Copy(real), "Thalos Brightward", isOfficer, nil, nil, function() return nil end) == "check", "a rank that can't be read: to check")
	-- other settings aren't touched by it
	local other2 = assert(E.ChangeSetting(other, { me = "Brannoc Ironvale", rank = 1, now = ctx.now + 30 }, "topN", 4))
	check(E.Judge(G, E.Copy(other2), "Brannoc Ironvale", isOfficer, nil, nil, rankOf) ~= "wait", "an officer's other setting is taken as usual")
end
