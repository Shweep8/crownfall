-- Decision 219 (0.6.1, a player on CurseForge: linking most of their alts said "linked to another Player"): an alt who's
-- on the Lists as their own Player can be linked to their main. One officer does it, once they've seen which spots go;
-- the main keeps theirs, or takes the alt's on a List Set they aren't on. The Log marks it, and an Undo gives it back.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec
local WEEK = 7 * 86400

local function pid(G, n) return core.pid(G, E, n) end
local function names(G, sid, list) return core.names(G, E, E.ListByName(G, sid, list or "Weapon")) end
local function tick(ctx, n) ctx.now = ctx.now + (n or 10) end
local FIVE = { "Ada", "Bram", "Alt", "Cora", "Dell" }
local function guild(list) local G, ctx, sid = core.guild(ns, list or FIVE); tick(ctx); return G, ctx, sid end
local function link(G, ctx, main, alt, spots) local e, why, x = E.Link(G, ctx, pid(G, main), alt, nil, spots); tick(ctx); return e, why, x end
local function undo(G, ctx, e) local u, why = E.Undo(G, ctx, e.id); tick(ctx); return u, why end
-- the same Log worked out from nothing says the same
local function redo(G, ctx)
	local R = E.NewGuild()
	R.anchor = G.anchor
	for i, e in ipairs(G.log) do R.log[i] = E.Copy(e) end
	E.Rebuild(R, ctx.now)
	return R
end

-- ---------------------------------------------------------------- asked first, then linked, then undone
do
	local G, ctx, sid = guild()
	local n, before, alt = #G.log, { names(G, sid), names(G, sid, "Armor"), names(G, sid, "Tier") }, pid(G, "Alt")
	local e, why, plan = link(G, ctx, "Ada", "Alt")
	check(not e and why == "own-spots" and #G.log == n, "without a yes nothing happens")
	check(plan.name == "Alt" and #plan.sets == 1 and plan.sets[1].name == "Barrow Deeps" and not plan.sets[1].takes, "it says which List Set")
	check(C.SpotWords(plan.sets[1].spots) == "Weapon 3rd, Armor 3rd, Tier " .. C.Ordinal(E.IndexOf(G.lists[E.ListByName(G, sid, "Tier")].order, alt)),
		"and which spots: " .. C.SpotWords(plan.sets[1].spots))
	e = assert(link(G, ctx, "Ada", "alt", true))
	check(names(G, sid) == "Ada Bram Cora Dell" and names(G, sid, "Armor") == "Dell Cora Bram Ada", "only the alt's spots went: " .. names(G, sid))
	check(not names(G, sid, "Tier"):find("Alt") and not G.listSets[sid].members[alt], "off every List of the set")
	check(pid(G, "Alt") == pid(G, "Ada") and E.Alts(G, pid(G, "Ada"))[1].name == "Alt" and E.Alts(G, pid(G, "Ada"))[1].class == "WARRIOR",
		"the alt counts as the main, with their class")
	check(E.TookSpots(e) and select(2, E.TookSpots(e)) == true and E.CanBeUndone(e), "a link that took spots can be undone")
	-- the Log
	check(C.KindOf(e) == "Alt linked, their own spots removed", "its heading: " .. C.KindOf(e))
	local tier = plan.sets[1].spots[3].at
	check(C.Describe(G, e) == "Alt linked as an alt of Ada. Alt's own spots on Barrow Deeps were removed: Weapon 3rd, Armor 3rd, Tier "
		.. C.Ordinal(tier) .. ".", "its words: " .. C.Describe(G, e))
	local marks = E.Marks(G, e.id)
	check(marks and marks[1].k == "spots" and C.MarkWords(G, marks)[1] == "Alt had their own spots on the Lists. One officer's link removed them.",
		"Worth a look: " .. table.concat(marks and C.MarkWords(G, marks) or {}, "|"))
	local R = redo(G, ctx)
	check(names(R, sid) == names(G, sid) and pid(R, "Alt") == pid(R, "Ada"), "worked out from nothing: the same")
	check(select(2, link(G, ctx, "Ada", "Alt", true)) == "already-linked", "linking again says so")
	check(select(2, link(G, ctx, "Bram", "Alt", true)) == "linked-elsewhere", "someone else's alt isn't taken, even with a yes")
	-- the Undo, after others moved meanwhile
	local r = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid; tick(ctx)
	E.SetStatus(G, ctx, r, { [pid(G, "Bram")] = "P", [pid(G, "Dell")] = "P" }); tick(ctx)
	E.AddLoot(G, ctx, r, { name = "Boss" }, { { id = 5, name = "Blade", class = 2, sub = 7 } }); tick(ctx)
	assert(E.Award(G, ctx, r, E.UpNow(G, r).key, E.ListByName(G, sid, "Weapon"), pid(G, "Bram"), { pid(G, "Bram") })); tick(ctx)
	check(names(G, sid) == "Ada Dell Cora Bram", "an Award after it: " .. names(G, sid))
	assert(undo(G, ctx, e))
	check(names(G, sid) == "Ada Dell Alt Cora Bram", "the Undo puts the alt back in their spot, the Award stands: " .. names(G, sid))
	check(names(G, sid, "Armor") == before[2] and names(G, sid, "Tier") == before[3], "and on the other Lists as before")
	check(pid(G, "Alt") == alt and #E.Alts(G, pid(G, "Ada")) == 0 and G.listSets[sid].members[alt], "their own Player again")
	check(select(2, undo(G, ctx, e)) == "undone", "once")
	assert(link(G, ctx, "Ada", "Alt") == nil and select(2, E.EndRaid(G, ctx, r, "end")) == nil); tick(ctx)
	check(link(G, ctx, "Ada", "Alt", true) and names(G, sid) == "Ada Dell Cora Bram", "and it can be linked again")
end

-- ---------------------------------------------------------------- a plain link is as it was
do
	local G, ctx, sid = guild()
	local e = assert(link(G, ctx, "Ada", "Newalt"))
	check(not E.TookSpots(e) and e.own == nil and e.ch == nil and C.KindOf(e) == "Alt linked" and E.Marks(G, e.id) == nil, "someone new to CrownFall: a plain link")
	check(select(2, undo(G, ctx, e)) == "kind", "which Unlink takes back")
	check(select(2, link(G, ctx, "Ada", "Ada", true)) == "already-linked", "a main isn't their own alt")
	check(select(2, E.Link(G, ctx, "nobody", "Alt", nil, true)) == "no-player" and select(2, E.Link(G, ctx, pid(G, "Ada"), "", nil, true)) == "no-name", "and the other refusals stay")
end

-- ---------------------------------------------------------------- taken off the List Set first: no spots, so no question
do
	local G, ctx, sid = guild()
	local alt = pid(G, "Alt")
	assert(core.takeOff(ns, G, ctx, sid, alt, "an alt")); tick(ctx, 60)
	local e = assert(link(G, ctx, "Ada", "Alt"))
	check(e.own and e.own.id == alt and not E.TookSpots(e) and pid(G, "Alt") == pid(G, "Ada"), "0.6.0 refused this one: linked, with nothing to ask")
	check(C.Describe(G, e) == "Alt linked as an alt of Ada." and E.Marks(G, e.id) == nil, "and nothing to mark")
end

-- ---------------------------------------------------------------- a List Set the main isn't on: they take the alt's spots
do
	local G, ctx, sid = guild()
	local two = assert(E.CreateSet(G, ctx, "Hyjal Summit", { id = 2, name = "Hyjal Summit" }, { "Weapon", "Armor" },
		{ { name = "Bram" }, { name = "Alt" }, { name = "Cora" } }, "paste")).set.id; tick(ctx)
	local _, _, plan = link(G, ctx, "Ada", "Alt")
	check(#plan.sets == 2 and plan.sets[1].id == sid and not plan.sets[1].takes and plan.sets[2].id == two and plan.sets[2].takes, "it tells the two apart")
	local e = assert(link(G, ctx, "Ada", "Alt", true))
	check(names(G, sid) == "Ada Bram Cora Dell" and names(G, two) == "Bram Ada Cora", "off one, taken over on the other: " .. names(G, two))
	check(G.listSets[two].members[pid(G, "Ada")] ~= nil, "and on that List Set from now on")
	check(C.Describe(G, e):find("Ada took Alt's spots on Hyjal Summit: Weapon 2nd, Armor 2nd.", 1, true) ~= nil, "in words: " .. C.Describe(G, e))
	assert(undo(G, ctx, e))
	check(names(G, two) == "Bram Alt Cora" and not G.listSets[two].members[pid(G, "Ada")], "undone: " .. names(G, two))
	-- only taken over, nothing removed
	assert(core.takeOff(ns, G, ctx, sid, pid(G, "Alt"), "an alt")); tick(ctx, 60)
	e = assert(link(G, ctx, "Ada", "Alt", true))
	check(select(2, E.TookSpots(e)) == false and C.KindOf(e) == "Alt linked, their spots moved to the main", "its heading: " .. C.KindOf(e))
	check(C.MarkWords(G, E.Marks(G, e.id))[1] == "Alt had their own spots on the Lists. One officer's link moved them to the main.", "marked too")
	-- the main moves there afterwards: that comes first
	assert(E.Move(G, ctx, E.ListByName(G, two, "Weapon"), pid(G, "Ada"), -1, "why")); tick(ctx)
	check(select(2, undo(G, ctx, e)) == "later", "an Undo that would undercut a later move is refused")
end

-- ---------------------------------------------------------------- not while a Raid runs there
do
	local G, ctx, sid = guild()
	local r = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid; tick(ctx)
	check(select(2, link(G, ctx, "Ada", "Alt", true)) == "spots-in-use" and select(2, link(G, ctx, "Ada", "Alt")) == "spots-in-use", "a Raid on that List Set: not now")
	check(link(G, ctx, "Ada", "Newalt"), "someone with no spots is linked as always")
	E.EndRaid(G, ctx, r, "end"); tick(ctx)
	check(link(G, ctx, "Ada", "Alt", true), "once it ended")
end

-- ---------------------------------------------------------------- Raids they came to count for the main
do
	local G, ctx, sid = guild()
	G.anchor = 0
	local base = E.Week(ctx.now, 0) + WEEK + 3600
	local function raid(week, st)
		ctx.now = base + week * WEEK
		local r = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid; tick(ctx)
		local m = {}
		for n, s in pairs(st) do m[pid(G, n)] = s end
		E.SetStatus(G, ctx, r, m); tick(ctx)
		E.EndRaid(G, ctx, r, "end"); tick(ctx)
		return r
	end
	local r1 = raid(0, { Ada = "P", Bram = "P" })
	local r2 = raid(1, { Alt = "P", Ada = "W" })
	local r3 = raid(2, { Alt = "W", Bram = "P" })
	ctx.now = base + 3 * WEEK
	local ada, alt = pid(G, "Ada"), pid(G, "Alt")
	check(E.Missed(G, sid, ada, E.Week(ctx.now, 0)) == 1, "the main missed the last week by themselves")
	local e = assert(link(G, ctx, "Ada", "Alt", true))
	check(E.Missed(G, sid, ada, E.Week(ctx.now, 0)) == 0, "but was there on the alt")
	check(G.raids[r1].ever[ada] == "P" and G.raids[r2].ever[ada] == "P" and G.raids[r3].ever[ada] == "W", "the better of the two on each night")
	for _, r in ipairs({ r1, r2, r3 }) do if G.raids[r].ever[alt] or (G.raids[r].status[alt] and true) then check(false, "the old Player is on no night") end end
	assert(undo(G, ctx, e))
	check(E.Missed(G, sid, ada, E.Week(ctx.now, 0)) == 1 and G.raids[r2].ever[ada] == "W" and G.raids[r2].ever[alt] == "P", "and back with the Undo")
end

-- ---------------------------------------------------------------- what the alt won before still names them
do
	local G, ctx, sid = guild()
	local r = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid; tick(ctx)
	E.SetStatus(G, ctx, r, { [pid(G, "Alt")] = "P" }); tick(ctx)
	E.AddLoot(G, ctx, r, { name = "Boss" }, { { id = 5, name = "Blade", class = 2, sub = 7 } }); tick(ctx)
	local a = assert(E.Award(G, ctx, r, E.UpNow(G, r).key, E.ListByName(G, sid, "Weapon"), pid(G, "Alt"), { pid(G, "Alt") })); tick(ctx)
	E.EndRaid(G, ctx, r, "end"); tick(ctx)
	assert(link(G, ctx, "Ada", "Alt", true))
	check(C.Describe(G, a) == "Alt won Blade from 3rd on the Weapon List.", "the Log still says who won it: " .. C.Describe(G, a))
end

-- ---------------------------------------------------------------- the alt has alts of their own, a note, an archived set
do
	local G, ctx, sid = guild()
	assert(link(G, ctx, "Alt", "Alttwo")); assert(link(G, ctx, "Alt", "Altthree"))
	local old = assert(E.CopySet and E.CreateSet(G, ctx, "Old", { id = 3, name = "Old" }, { "Weapon" }, { { name = "Alt" }, { name = "Ada" } }, "paste")).set.id; tick(ctx)
	assert(E.DeleteSet(G, ctx, old)); tick(ctx)
	local off = assert(E.CreateList(G, ctx, sid, "Off-spec")).list.id; tick(ctx)
	assert(E.DeleteList(G, ctx, off)); tick(ctx)
	local _, _, plan = link(G, ctx, "Ada", "Alt")
	check(C.AndList(plan.alts) == "Altthree and Alttwo", "their own alts are named: " .. C.AndList(plan.alts))
	check(#plan.sets == 2 and plan.sets[2].archived and #plan.sets[1].spots == 3, "the archived List Set too, but no deleted List")
	check(select(2, link(G, ctx, "Ada", "Alttwo", true)) == "linked-elsewhere", "one of those alone is still theirs")
	local e = assert(link(G, ctx, "Ada", "Alt", true))
	check(#E.Alts(G, pid(G, "Ada")) == 3 and pid(G, "Alttwo") == pid(G, "Ada"), "all of them come along")
	check(C.Describe(G, e):find("Alt's alts were linked too: Altthree and Alttwo.", 1, true) ~= nil, "in words")
	check(names(G, old) == "Ada" and #G.lists[off].order == 4, "off the archived List Set and the deleted List as well, so neither brings them back")
	assert(undo(G, ctx, e))
	check(#E.Alts(G, pid(G, "Alt")) == 2 and pid(G, "Alttwo") == pid(G, "Alt") and #G.lists[off].order == 5, "undone, all of it")
end

-- ---------------------------------------------------------------- Unlink, and what stops an Undo
do
	local G, ctx, sid = guild()
	local e = assert(link(G, ctx, "Ada", "Alt", true))
	assert(E.Unlink(G, ctx, pid(G, "Ada"), "Alt")); tick(ctx)
	check(pid(G, "Alt") == nil and not names(G, sid):find("Alt"), "Unlink leaves them off the Lists")
	check(E.CanUndo(G, e.id, ctx), "the link can still be undone")
	local x = assert(undo(G, ctx, e))
	check(names(G, sid) == "Ada Bram Alt Cora Dell" and pid(G, "Alt"), "which gives the spots back")
	-- rolled in again after an Unlink: an Undo would make two of them
	local e2 = assert(link(G, ctx, "Ada", "Alt", true))
	assert(E.Unlink(G, ctx, pid(G, "Ada"), "Alt")); tick(ctx)
	assert(E.RollIn(G, ctx, sid, { name = "Alt", class = "MAGE" }, "2026-12-30")); tick(ctx)
	check(select(2, undo(G, ctx, e2)) == "linked-later", "refused once they're on the Lists again")
	-- a link to someone else after it
	local H, c2, s2 = guild()
	local e3 = assert(link(H, c2, "Ada", "Alt", true))
	assert(E.Unlink(H, c2, pid(H, "Ada"), "Alt")); tick(c2)
	assert(link(H, c2, "Bram", "Alt"))
	check(select(2, undo(H, c2, e3)) == "linked-later", "or linked to someone else")
	-- the main is linked onward: their alts go too
	local I, c3 = guild()
	local e4 = assert(link(I, c3, "Ada", "Alt", true))
	local e5 = assert(link(I, c3, "Bram", "Ada", true))
	check(pid(I, "Alt") == pid(I, "Bram") and select(2, undo(I, c3, e4)) == "linked-later", "or their main joined another: that link goes first")
	assert(undo(I, c3, e5)); check(undo(I, c3, e4), "then this one")
	-- the roll-in that made them can't be undone from under the link
	local J, c4, s4 = guild()
	local roll = assert(E.RollIn(J, c4, s4, { name = "Late" }, "2026-12-30")); tick(c4)
	assert(link(J, c4, "Ada", "Late", true))
	check(select(2, undo(J, c4, roll)) == "later", "the roll-in before it waits for the link's Undo")
end

-- ---------------------------------------------------------------- two officers out of touch: every copy ends the same
local function copyOf(G, ctx) return redo(G, ctx) end
local function merged(ctx, ...)
	local out = {}
	local logs = { ... }
	for _, order in ipairs({ { 1, 2 }, { 2, 1 } }) do
		local M = E.NewGuild()
		M.anchor = 0
		E.Rebuild(M, ctx.now)
		for _, i in ipairs(order) do for _, e in ipairs(logs[i].log) do E.Add(M, E.Copy(e), ctx.now + 1000) end end
		out[#out + 1] = M
	end
	return out[1], out[2]
end
local function whole(G)
	local t = {}
	for _, sid in ipairs({ next(G.listSets) }) do if type(sid) == "string" then for _, lid in ipairs(G.listSets[sid].lists) do t[#t + 1] = core.names(G, E, lid) end end end
	local keys = {}
	for k, p in pairs(G.charIndex) do keys[#keys + 1] = k .. "=" .. E.PlayerName(G, p) end
	table.sort(keys); table.sort(t)
	return table.concat(t, "/") .. "|" .. table.concat(keys, ",")
end
local function apart(f1, f2, leftover)
	local G, ctx, sid = guild()
	local H = copyOf(G, ctx)
	local a, b = { me = "Bram", now = ctx.now + 5 }, { me = "Cora", now = ctx.now + 8 }
	f1(G, a, sid); f2(H, b, sid)
	local x, y = merged(ctx, G, H)
	check(whole(x) == whole(y), "both orders agree: " .. whole(x) .. " / " .. whole(y))
	-- nobody stands on a List as a character that belongs to someone else
	for _, set in pairs(x.listSets) do
		for p in pairs(set.members) do if not leftover and x.charIndex[x.players[p].main] ~= p then check(false, "a leftover on the Lists: " .. E.PlayerName(x, p)) end end
	end
	return x, sid
end
do
	local x = apart(function(G, c) assert(E.Link(G, c, pid(G, "Ada"), "Alt", nil, true)) end, function(G, c) assert(E.Link(G, c, pid(G, "Dell"), "Alt", nil, true)) end)
	check(pid(x, "Alt") == pid(x, "Dell") and #E.Alts(x, pid(x, "Ada")) == 0, "linked to two mains: the later one has them")
	x = apart(function(G, c) assert(E.Link(G, c, pid(G, "Ada"), "Alt", nil, true)) end, function(G, c) assert(E.Link(G, c, pid(G, "Alt"), "Ada", nil, true)) end)
	check(pid(x, "Alt") == pid(x, "Ada"), "each linked to the other: still one Player")
	local n = 0
	for _ in pairs(select(2, next(x.listSets)).members) do n = n + 1 end
	check(n == 4, "with one set of spots (" .. n .. ")")
	-- an officer who hadn't heard of it puts them on another List Set: their own Player again, and they can be linked again
	x = apart(function(G, c) assert(E.Link(G, c, pid(G, "Ada"), "Alt", nil, true)) end,
		function(G, c) assert(E.CreateSet(G, c, "Hyjal Summit", { id = 2, name = "Hyjal Summit" }, { "Weapon" }, { { name = "Alt" }, { name = "Bram" } }, "paste")) end)
	local hy = E.SetByName(x, "Hyjal Summit")
	check(pid(x, "Alt") ~= pid(x, "Ada") and names(x, hy) == "Alt Bram", "on the new List Set as themselves: " .. names(x, hy))
	local c = { me = "Bram", now = 2000000 }
	check(select(2, E.Link(x, c, pid(x, "Ada"), "Alt")) == "own-spots" and E.Link(x, c, pid(x, "Ada"), "Alt", nil, true) and names(x, hy) == "Ada Bram", "linked again: " .. names(x, hy))
	-- a plain link (0.6.0's, or from a copy that hadn't seen the roll-in) over someone who's on the Lists: it can be put right
	x = apart(function(G, c, sid) assert(E.RollIn(G, c, sid, { name = "Late" }, "2026-12-30")) end, function(G, c) assert(E.Link(G, c, pid(G, "Ada"), "Late")) end, true)
	local sid = next(x.listSets)
	check(names(x, sid):find("Late") and pid(x, "Late") == pid(x, "Ada"), "the alt counts as the main, with a row of their own left over")
	local _, why, plan = E.Link(x, c, pid(x, "Ada"), "Late")
	check(why == "own-spots" and plan.name == "Late", "linking again asks about it, where 0.6.0 said they're linked already")
	check(E.Link(x, c, pid(x, "Ada"), "Late", nil, true) and not names(x, sid):find("Late") and pid(x, "Late") == pid(x, "Ada"), "and takes it off")
end

-- ---------------------------------------------------------------- Trim the Log keeps the link's result, without the old Player
do
	local G, ctx, sid = guild({ "Ada", "Brannoc Ironvale", "Mirelle Dawnmere", "Alt", "Dell" })
	local alt = pid(G, "Alt")
	assert(link(G, ctx, "Ada", "Alt", true))
	local ask = assert(E.AskFreshStart(G, { me = "Ada", now = ctx.now, rank = 0 }))
	for i, me in ipairs({ "Mirelle Dawnmere", "Brannoc Ironvale" }) do assert(E.SignAsk(G, { me = me, now = ctx.now + i }, ask.id)) end
	tick(ctx, 60)
	check(G.era and G.era.mode == "keep" and #G.log == 1, "trimmed")
	check(pid(G, "Alt") == pid(G, "Ada") and G.players[alt] == nil and names(G, sid) == "Ada Brannoc Ironvale Mirelle Dawnmere Dell",
		"the alt is still the main's: " .. names(G, sid))
	local n = 0
	for _ in pairs(G.players) do n = n + 1 end
	check(n == 4, "and nobody extra came along (" .. n .. ")")
end

-- ---------------------------------------------------------------- sent, saved and pasted as it is; damaged ones do no harm
do
	local G, ctx, sid = guild()
	local e = assert(link(G, ctx, "Ada", "Alt", true))
	local back = C.UnpackEntries and C.UnpackEntries(C.PackEntries(G.log))
	check(back and #back == #G.log and C.Fingerprint(back[#back]) == e.h and back[#back].own.id == e.own.id, "a catch-up's message carries all of it")
	for i, bad in ipairs({ { own = "x" }, { own = {} }, { own = { id = 5 } }, { own = { id = "nobody" } }, { own = { id = pid(G, "Bram") } }, { own = { id = pid(G, "Ada") } }, { ch = {} } }) do
		local H, c = guild()
		local x = { pid = pid(H, "Ada"), char = { name = "Alt" }, main = "Ada", own = { id = pid(H, "Alt"), name = "Alt" },
			ch = { [E.ListByName(H, (next(H.listSets)), "Weapon")] = { b = { pid(H, "Alt") }, a = {} } } }
		for k, v in pairs(bad) do x[k] = v end
		if type(bad.own) == "table" and bad.own.id == pid(G, "Bram") then x.own.id = pid(H, "Bram") end
		local ok, err = pcall(E.Record, H, c, "link", x)
		local said, words = pcall(C.Describe, H, H.log[#H.log])
		pcall(C.KindOf, H.log[#H.log])
		check(ok and not (H.broken and next(H.broken)) and said, "damaged " .. i .. ": " .. tostring(ok and (H.broken and select(2, next(H.broken)) or words) or err))
		check(H.listSets[next(H.listSets)].members[pid(H, "Bram")] ~= nil and names(H, (next(H.listSets))):find("Bram") ~= nil, "damaged " .. i .. ": someone else's spots stay")
	end
end

print("done")
