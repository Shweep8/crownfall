-- Decision 134: a change to the value a setting already has isn't a change. CrownFall refuses it with "no-change" and
-- nothing goes in the Log, from anywhere. The first pick of who counts as an officer is the one exception, because it
-- settles them even when it keeps the default (decision 79). Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E = ns.Engine

local T0 = 1000000
local GM, OFF = "Ada Brightwater", "Bram Oakhart"
local function ctx(me, t, rank) return { me = me, now = t or T0, rank = rank or 1 } end
local function guild()
	local G = E.NewGuild()
	E.Rebuild(G, T0)
	G.anchor = 0
	return G
end
local function logSize(G) return #G.log end

-- ---------------------------------------------------------------- the same value, every kind of setting
do
	local G = guild()
	local before = logSize(G)
	for i, key in ipairs({ "topN", "minQuality", "answerTime", "flagAt", "guestWeeks", "missedOn", "legendaryLC", "askArmor", "signoffs" }) do
		local e, why = E.ChangeSetting(G, ctx(GM, T0 + i, 0), key, E.DEFAULTS[key])
		check(e == nil and why == "no-change", key .. ": its own value again is refused")
	end
	check(logSize(G) == before, "and nothing went in the Log")
	check(E.SameValue ~= nil, "the check is shared, so the Settings page can use it")
end

-- ---------------------------------------------------------------- a real change still goes in, once
do
	local G = guild()
	assert(E.ChangeSetting(G, ctx(GM, T0 + 1, 0), "topN", 3))
	local n = logSize(G)
	local e, why = E.ChangeSetting(G, ctx(GM, T0 + 2, 0), "topN", 3)
	check(e == nil and why == "no-change", "the same change twice goes in once")
	check(logSize(G) == n, "the Log holds the first only")
	check(E.ChangeSetting(G, ctx(GM, T0 + 3, 0), "topN", 5), "changing it back is a change")
end

-- ---------------------------------------------------------------- lists compare by what's in them
do
	local G = guild()
	assert(E.ChangeSetting(G, ctx(OFF, T0 + 1, 1), "officerRanks", { 0, 1, 2 }))
	local e, why = E.ChangeSetting(G, ctx(GM, T0 + 2, 0), "officerRanks", { 0, 1, 2 })
	check(e == nil and why == "no-change", "the same ranks in a new list are the same value")
	check(E.ChangeSetting(G, ctx(GM, T0 + 3, 0), "officerRanks", { 0, 1 }), "fewer ranks is a change")
	check(E.SameValue({ 0, 1 }, { 0, 1 }) and not E.SameValue({ 0, 1 }, { 0, 1, 2 }) and not E.SameValue({ 0, 1, 2 }, { 0, 1 }),
		"a longer or shorter list isn't the same")
end

-- ---------------------------------------------------------------- the first pick of officer ranks may keep the default
do
	local G = guild()
	local e = E.ChangeSetting(G, ctx(OFF, T0 + 1, 1), "officerRanks", { 0, 1 })
	check(e ~= nil and G.settingBy.officerRanks ~= nil, "the first officer's pick goes in even when it keeps the default")
	local e2, why2 = E.ChangeSetting(G, ctx(GM, T0 + 2, 0), "officerRanks", { 0, 1 })
	check(e2 == nil and why2 == "no-change", "after that, the same ranks again are refused")
end
