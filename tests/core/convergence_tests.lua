-- Two copies, two Loot Masters on one List Set, each recording on their own copy, the entries swapped in a random
-- order now and then (the self-audit's t10, 60 seeds). Both copies must end with the same Lists, each List holding
-- every member once, the same Undos applied and set aside, and the same as applying their whole Log at once.
local core = require("cf_core")
local ns = core.load()
local E = ns.Engine
local function names(G, lid) return core.names(G, E, lid) end
local function pid(G, n) return core.pid(G, E, n) end

local function keys(t)
	local r = {}
	for k in pairs(t or {}) do r[#r + 1] = tostring(k) end
	table.sort(r)
	return table.concat(r, ",")
end
local function raids(G)
	local r = {}
	for id, x in pairs(G.raids) do r[#r + 1] = id .. ":" .. tostring(x.ended) .. ":" .. tostring(x.how) .. ":" .. x.last end
	table.sort(r)
	return table.concat(r, ";")
end

local bad = 0
for seed = 1, 60 do
	math.randomseed(seed)
	local list = {}
	for i = 1, 16 do list[i] = "N" .. i end
	local A, actx, sid = core.guild(ns, list, "Thalos Brightward")
	local B = E.NewGuild(); B.anchor = 0
	for _, e in ipairs(A.log) do E.Add(B, E.Copy(e), actx.now) end
	local now = actx.now + 10
	local ca = { me = "Thalos Brightward", now = now }
	local cb = { me = "Brannoc Ironvale", now = now }
	local ra = E.StartRaid(A, ca, sid, { id = 1 }).raid
	local rb = E.StartRaid(B, cb, sid, { id = 1 }).raid
	local ma, mb = {}, {}
	for i = 1, 16 do if i % 2 == 1 then ma[pid(A, "N" .. i)] = "P" else mb[pid(B, "N" .. i)] = "P" end end
	E.SetStatus(A, ca, ra, ma); E.SetStatus(B, cb, rb, mb)
	local items = {}
	for i = 1, 30 do items[i] = { id = i } end
	E.AddLoot(A, ca, ra, { name = "X" }, items); E.AddLoot(B, cb, rb, { name = "Y" }, items)
	local function sync()
		-- each copy sends everything the other lacks, in a random order
		for _, pair in ipairs({ { A, B }, { B, A } }) do
			local from, to = pair[1], pair[2]
			local batch = {}
			for _, e in ipairs(from.log) do if not to.byId[e.id] then batch[#batch + 1] = E.Copy(e) end end
			for i = #batch, 2, -1 do local j = math.random(i); batch[i], batch[j] = batch[j], batch[i] end
			for _, e in ipairs(batch) do E.Add(to, e, math.max(ca.now, cb.now)) end
		end
	end
	local guestN = 0
	for _ = 1, 40 do
		local who = math.random(2)
		local G, c, r, mine = A, ca, ra, ma
		if who == 2 then G, c, r, mine = B, cb, rb, mb end
		c.now = c.now + math.random(1, 30)
		local op = math.random(10)
		local lids = G.listSets[sid].lists
		local lid = lids[math.random(#lids)]
		if op <= 5 then
			local up = E.UpNow(G, r)
			local present = {}
			for p, st in pairs(G.raids[r].status) do if st == "P" and E.IndexOf(G.lists[lid].order, p) then present[#present + 1] = p end end
			table.sort(present)
			if up and #present > 0 then E.Award(G, c, r, up.key, lid, present[math.random(#present)], {}, nil) end
		elseif op <= 7 then
			-- undo my last undoable entry
			for i = #G.log, 1, -1 do
				local e = G.log[i]
				if e.rec == c.me and E.UNDOABLE[e.k] and not G.undone[e.id] then E.Undo(G, c, e.id); break end
			end
		elseif op == 8 then
			guestN = guestN + 1
			E.RollIn(G, c, sid, { name = "Guest" .. who .. " X" .. guestN, guest = true }, "night", r, "P")
			local g = pid(G, "Guest" .. who .. " X" .. guestN)
			if g then mine[g] = "P" end
		elseif op == 9 then
			local order = G.lists[lid].order
			E.Move(G, c, lid, order[math.random(#order)], math.random(-3, 3), "fuzz")
		else
			sync()
		end
	end
	sync()
	local at = math.max(ca.now, cb.now)
	local R = E.NewGuild(); R.anchor = 0
	for _, e in ipairs(A.log) do R.log[#R.log + 1] = E.Copy(e) end
	E.Rebuild(R, at)
	local ok = #A.log == #B.log
	for _, lid in ipairs(A.listSets[sid].lists) do
		local seen, dup, missing = {}, false, 0
		for _, p in ipairs(A.lists[lid].order) do if seen[p] then dup = true end; seen[p] = true end
		for p in pairs(A.listSets[sid].members) do if not seen[p] then missing = missing + 1 end end
		if names(A, lid) ~= names(B, lid) or names(A, lid) ~= names(R, lid) or dup or missing > 0 then
			ok = false
			print("seed " .. seed .. ", " .. A.lists[lid].name .. ": same " .. tostring(names(A, lid) == names(B, lid)) .. ", dup " .. tostring(dup) .. ", missing " .. missing)
		end
	end
	if keys(A.undone) ~= keys(B.undone) or keys(A.undone) ~= keys(R.undone) then ok = false; print("seed " .. seed .. ": undone differ") end
	if keys(A.notApplied) ~= keys(B.notApplied) or keys(A.notApplied) ~= keys(R.notApplied) then ok = false; print("seed " .. seed .. ": set aside differ") end
	if #A.conflicts ~= #B.conflicts or #A.conflicts ~= #R.conflicts then ok = false; print("seed " .. seed .. ": conflicts differ") end
	if raids(A) ~= raids(B) or raids(A) ~= raids(R) then ok = false; print("seed " .. seed .. ": raids differ") end
	if not ok then bad = bad + 1 end
end
check(bad == 0, "convergence: two copies and a full rebuild agree on every seed (" .. bad .. " of 60 differ)")
