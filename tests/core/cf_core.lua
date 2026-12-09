-- Loads CrownFall's real Locale, Engine and Codec in plain Lua (no mock client), with LibDeflate.
local M = {}
function M.load(opts)
	opts = opts or {}
	local ns = { noBitLib = opts.noBit }
	local f = loadfile("CrownFall/Locale/enUS.lua")
	if f then f("CrownFall", ns) end
	ns.LibDeflate = dofile("CrownFall/Libs/LibDeflate/LibDeflate.lua")
	assert(loadfile("CrownFall/Core/Engine.lua"))("CrownFall", ns)
	assert(loadfile("CrownFall/Core/Codec.lua"))("CrownFall", ns)
	return ns
end
-- A guild with one List Set of the given names (top first), Weapon in that order. v: the mark an older copy writes
-- (1 for 0.1.0-beta7 and older, decision 120), to stand in for one
function M.guild(ns, names, me, now, v)
	local E = ns.Engine
	local G = E.NewGuild()
	E.Rebuild(G, now)
	G.anchor = 0
	local ctx = { me = me or "Thalos Brightward", now = now or 1000000, v = v }
	local list = {}
	for i, n in ipairs(names) do list[i] = { name = n, class = "WARRIOR" } end
	local e = assert(E.CreateSet(G, ctx, "Barrow Deeps", { id = 1, name = "Barrow Deeps" }, { "Weapon", "Armor", "Tier" }, list, "paste"))
	return G, ctx, e.set.id
end
function M.names(G, E, lid)
	local r = {}
	for i, pid in ipairs(G.lists[lid].order) do r[i] = E.PlayerName(G, pid) end
	return table.concat(r, " ")
end
function M.pid(G, E, name) return E.PlayerOfChar(G, name) end

-- Officers who sign off after the one who asks, each a second later (decisions 114, 118)
M.SIGNERS = { "Mirelle Dawnmere", "Brannoc Ironvale", "Thalos Brightward" }
function M.signAll(ns, G, ask, now)
	local E = ns.Engine
	local a = G.asks[ask.id]
	local last
	for i, me in ipairs(M.SIGNERS) do
		if not a or a.done then break end
		if me ~= ask.rec then last = assert(E.SignAsk(G, { me = me, now = (now or ask.t) + i }, ask.id)) end
	end
	return a and a.done and (last or ask), a
end
-- Reset the guild's settings as 0.1.0-beta8 does: asked, then signed off. Returns the entry that did it.
function M.reset(ns, G, ctx)
	local ask, why = ns.Engine.AskResetSettings(G, ctx)
	if not ask then return nil, why end
	return M.signAll(ns, G, ask, ctx.now)
end
-- Take a Player off a List Set the same way
function M.takeOff(ns, G, ctx, sid, pid, reason)
	local ask, why = ns.Engine.AskRemove(G, ctx, sid, pid, reason)
	if not ask then return nil, why end
	return M.signAll(ns, G, ask, ctx.now)
end
-- A Take off recorded alone, as 0.1.0-beta6 and older did it (decision 120 sets it aside once the Log has the mark)
function M.oldRemove(ns, G, ctx, sid, pid, reason)
	local E = ns.Engine
	local set = G.listSets[sid]
	local c = { me = ctx.me, now = ctx.now, v = 1 }
	return E.Record(G, c, "remove", { set = sid, pid = pid, note = reason, name = E.PlayerName(G, pid), ch = E.TakeOffChange(G, set, pid) })
end
-- A Reset recorded alone, the same way
function M.oldReset(ns, G, ctx)
	local E = ns.Engine
	local vals, was = {}, {}
	for _, key in ipairs(E.SETTING_ORDER) do
		if not E.NOT_RESET[key] then
			vals[key] = E.DEFAULTS[key]
			if tostring(E.DEFAULTS[key]) ~= tostring(G.settings[key]) then was[key] = G.settings[key] end
		end
	end
	return E.Record(G, { me = ctx.me, now = ctx.now, v = 1 }, "setting", { reset = true, vals = vals, was = was })
end
return M
