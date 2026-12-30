-- Decision 219 under out-of-touch officers: two copies link alts who have their own spots, undo, unlink, swap mains, move
-- and roll in on their own, and swap entries in a random order now and then. Both must end the same, and the same as
-- working the whole Log out at once; every List holds each member once.
local core = require("cf_core")
local ns = core.load()
local E = ns.Engine

local function state(G)
	local t = {}
	for sid, s in pairs(G.listSets) do
		local m = {}
		for p in pairs(s.members) do m[#m + 1] = p end
		table.sort(m)
		t[#t + 1] = sid .. "=" .. table.concat(m, ",")
		for _, lid in ipairs(s.lists) do t[#t + 1] = lid .. "=" .. table.concat(G.lists[lid].order, ",") end
	end
	for k, p in pairs(G.charIndex) do t[#t + 1] = k .. ">" .. p end
	for id, p in pairs(G.players) do
		local c = {}
		for k in pairs(p.chars) do c[#c + 1] = k end
		table.sort(c)
		t[#t + 1] = id .. ":" .. tostring(p.main) .. ":" .. tostring(p.into) .. ":" .. table.concat(c, ",")
	end
	for id, by in pairs(G.undone) do t[#t + 1] = "u" .. id .. by end
	for id, n in pairs(G.notApplied) do t[#t + 1] = "n" .. id .. tostring(n.why) end
	table.sort(t)
	return table.concat(t, "\n")
end

local bad, links, undos, took = 0, 0, 0, 0
for seed = 1, 80 do
	math.randomseed(seed)
	local list = {}
	for i = 1, 12 do list[i] = "N" .. i end
	local A, actx, sid = core.guild(ns, list, "Thalos Brightward")
	E.CreateSet(A, { me = "Thalos Brightward", now = actx.now + 1 }, "Second", { id = 2, name = "Second" }, { "Weapon" },
		{ { name = "N2" }, { name = "N5" }, { name = "N9" }, { name = "N11" } }, "paste")
	local B = E.NewGuild(); B.anchor = 0
	for _, e in ipairs(A.log) do E.Add(B, E.Copy(e), actx.now + 1) end
	local ca, cb = { me = "Thalos Brightward", now = actx.now + 10 }, { me = "Brannoc Ironvale", now = actx.now + 10 }
	local function sync()
		for _, pair in ipairs({ { A, B }, { B, A } }) do
			local from, to = pair[1], pair[2]
			local batch = {}
			for _, e in ipairs(from.log) do if not to.byId[e.id] then batch[#batch + 1] = E.Copy(e) end end
			for i = #batch, 2, -1 do local j = math.random(i); batch[i], batch[j] = batch[j], batch[i] end
			for _, e in ipairs(batch) do E.Add(to, e, math.max(ca.now, cb.now)) end
		end
	end
	local new = 0
	for _ = 1, 40 do
		local who = math.random(2)
		local G, c = A, ca
		if who == 2 then G, c = B, cb end
		c.now = c.now + math.random(1, 30)
		local sets = {}
		for id in pairs(G.listSets) do sets[#sets + 1] = id end
		table.sort(sets)
		local s = G.listSets[sets[math.random(#sets)]]
		local lid = s.lists[math.random(#s.lists)]
		local order = G.lists[lid].order
		local someone = order[math.random(#order)]
		local op = math.random(12)
		if op <= 4 then
			local alt = order[math.random(#order)]
			if someone and alt and alt ~= someone then
				local e = E.Link(G, c, someone, E.PlayerName(G, alt), nil, true)
				if e then links = links + 1; if E.TookSpots(e) then took = took + 1 end end
			end
		elseif op <= 6 then
			for i = #G.log, 1, -1 do
				local e = G.log[i]
				if e.rec == c.me and E.CanBeUndone(e) and not G.undone[e.id] then if E.Undo(G, c, e.id) then undos = undos + 1 end; break end
			end
		elseif op == 7 then
			local alts = someone and E.Alts(G, someone) or {}
			if #alts > 0 then E.Unlink(G, c, someone, alts[math.random(#alts)].name) end
		elseif op == 8 then
			local alts = someone and E.Alts(G, someone) or {}
			if #alts > 0 then E.MakeMain(G, c, someone, alts[math.random(#alts)].name) end
		elseif op == 9 then
			new = new + 1
			E.RollIn(G, c, s.id, { name = "N" .. math.random(14) }, "night" .. new)
		elseif op == 10 and someone then
			E.Move(G, c, lid, someone, math.random(-3, 3), "fuzz")
		elseif op == 11 and someone then
			E.Link(G, c, someone, "M" .. math.random(4))
		else
			sync()
		end
	end
	sync()
	local R = E.NewGuild(); R.anchor = 0
	for _, e in ipairs(A.log) do R.log[#R.log + 1] = E.Copy(e) end
	E.Rebuild(R, math.max(ca.now, cb.now))
	local a, ok = state(A), true
	if a ~= state(B) then ok = false; print("seed " .. seed .. ": the two copies differ") end
	if a ~= state(R) then ok = false; print("seed " .. seed .. ": worked out from nothing differs") end
	if A.broken and next(A.broken) then ok = false; print("seed " .. seed .. ": " .. select(2, next(A.broken))) end
	for _, s in pairs(A.listSets) do
		for _, lid in ipairs(s.lists) do
			local seen, n = {}, 0
			for _, p in ipairs(A.lists[lid].order) do
				if seen[p] or not s.members[p] then ok = false; print("seed " .. seed .. ": twice, or not a member, on " .. A.lists[lid].name) end
				seen[p] = true; n = n + 1
			end
			for p in pairs(s.members) do
				if not seen[p] then ok = false; print("seed " .. seed .. ": a member missing on " .. A.lists[lid].name) end
				if A.players[p].into then ok = false; print("seed " .. seed .. ": someone who joined their main is still on a List Set") end
			end
		end
	end
	if not ok then bad = bad + 1 end
end
check(took > 300 and undos > 100, "enough of it happened: " .. links .. " links, " .. took .. " of them with spots, " .. undos .. " Undos")
check(bad == 0, "two copies and a full rebuild agree on every seed (" .. bad .. " of 80 differ)")
