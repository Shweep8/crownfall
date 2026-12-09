-- Shuffle rules (decision 107): a new List Set's Armor is its Weapon reversed and Tier is shuffled on its own, however
-- it starts; Shuffle needs a reason, takes Weapon and Armor along as a pair, and counts only until the List Set's first
-- Raid, on every copy. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local NAMES = { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L" }
local function list(G, sid, n) return E.ListByName(G, sid, n) end
local function order(G, lid) return core.names(G, E, lid) end
local function reversed(G, lid)
	local o, r = G.lists[lid].order, {}
	for j = #o, 1, -1 do r[#r + 1] = E.PlayerName(G, o[j]) end
	return table.concat(r, " ")
end
local function people(n)
	local t = {}
	for i = 1, n do t[i] = { name = NAMES[i], class = "WARRIOR" } end
	return t
end
local function newSet(how, name)
	local G = E.NewGuild()
	E.Rebuild(G, 1000000)
	G.anchor = 0
	local ctx = { me = "Thalos Brightward", now = 1000000 }
	local e = assert(E.CreateSet(G, ctx, name or "Deadmines", { id = 36 }, nil, people(12), how))
	return G, ctx, e.set.id, e
end
local PASTED = table.concat(NAMES, " ")

-- ---------------------------------------------------------------- how a new List Set's Lists start
for _, how in ipairs({ "shuffle", "guild" }) do
	local G, _, sid = newSet(how)
	local w, a, t = list(G, sid, "Weapon"), list(G, sid, "Armor"), list(G, sid, "Tier")
	check(order(G, w) ~= PASTED, how .. ": Weapon is shuffled")
	check(order(G, a) == reversed(G, w), how .. ": Armor is Weapon reversed")
	check(order(G, t) ~= order(G, w) and order(G, t) ~= order(G, a), how .. ": Tier is shuffled on its own")
	check(#G.lists[t].order == 12, how .. ": Tier holds every Player")
end
do
	local G, _, sid = newSet("paste")
	local w, a = list(G, sid, "Weapon"), list(G, sid, "Armor")
	check(order(G, w) == PASTED, "pasted: Weapon keeps the pasted order")
	check(order(G, a) == reversed(G, w), "pasted: Armor is Weapon reversed")
end

-- ---------------------------------------------------------------- Shuffle needs a reason
do
	local G, ctx, sid = newSet("paste")
	local w = list(G, sid, "Weapon")
	ctx.now = ctx.now + 10
	check(select(2, E.Shuffle(G, ctx, w)) == "no-reason", "no reason: refused")
	check(select(2, E.Shuffle(G, ctx, w, "   ")) == "no-reason", "only spaces: refused")
	check(order(G, w) == PASTED, "and nothing moved")
end

-- ---------------------------------------------------------------- Weapon and Armor go as a pair; Tier alone
do
	local G, ctx, sid = newSet("paste")
	local w, a, t = list(G, sid, "Weapon"), list(G, sid, "Armor"), list(G, sid, "Tier")
	local tier0 = order(G, t)
	ctx.now = ctx.now + 10
	local e = assert(E.Shuffle(G, ctx, w, "  We pasted last season's order  "))
	check(order(G, w) ~= PASTED, "Weapon is shuffled")
	check(order(G, a) == reversed(G, w), "Armor becomes Weapon reversed")
	check(order(G, t) == tier0, "Tier stays as it was")
	check(e.note == "We pasted last season's order" and e.pair == a, "one entry: the reason, trimmed, and the pair")
	local line = C.Describe(G, e)
	check(line:find("The Weapon List shuffled, and Armor is its reverse.", 1, true), "the Log names the pair: " .. line)
	check(line:find("Reason: We pasted last season's order", 1, true), "and the reason")

	ctx.now = ctx.now + 10
	local w1 = order(G, w)
	assert(E.Shuffle(G, ctx, a, "Again"))
	check(order(G, a) ~= reversed(G, w) or order(G, w) ~= w1, "Armor shuffled")
	check(order(G, w) == reversed(G, a), "and Weapon becomes Armor reversed")

	ctx.now = ctx.now + 10
	local w2, a2 = order(G, w), order(G, a)
	local te = assert(E.Shuffle(G, ctx, t, "Tier too"))
	check(order(G, t) ~= tier0, "Tier is shuffled")
	check(order(G, w) == w2 and order(G, a) == a2, "on its own: Weapon and Armor stay")
	check(te.pair == nil and C.Describe(G, te):find("^The Tier List shuffled%. Reason: Tier too"), "its Log line names no pair")
	check(E.ValidEntry(e, ctx.now) and E.ValidEntry(te, ctx.now), "the entries are well formed")
	local bad = E.Copy(e)
	bad.pair = 5
	check(select(2, E.ValidEntry(bad, ctx.now)) == "pair", "a number for the pair is refused")
end

-- ---------------------------------------------------------------- the pair's reverse holds only its own Players
do
	local G, ctx, sid = newSet("paste")
	local w, a = list(G, sid, "Weapon"), list(G, sid, "Armor")
	local gone = table.remove(G.lists[a].order, 1)   -- as if Armor didn't hold L
	ctx.now = ctx.now + 10
	local e = assert(E.Shuffle(G, ctx, w, "Fresh start"))
	local held = {}
	for _, pid in ipairs(e.ch[a].a) do held[pid] = true end
	check(not held[gone] and #e.ch[a].a == 11, "Armor's reverse leaves out the Player it doesn't hold")
end

-- ---------------------------------------------------------------- only until the List Set's first Raid
do
	local G, ctx, sid = newSet("paste")
	ctx.now = ctx.now + 5
	local other = assert(E.CreateSet(G, ctx, "Stockade", { id = 34 }, nil, people(4), "paste")).set.id
	local w = list(G, sid, "Weapon")
	check(E.CanShuffle(G, w), "before any Raid, it can shuffle")
	ctx.now = ctx.now + 10
	assert(E.StartRaid(G, ctx, other, { id = 34 }))
	check(E.CanShuffle(G, w), "another List Set's Raid doesn't count")
	ctx.now = ctx.now + 10
	assert(E.EndRaid(G, ctx, E.RaidOfLM(G, ctx.me, ctx.now).id))
	ctx.now = ctx.now + 10
	assert(E.StartRaid(G, ctx, sid, { id = 36 }))
	local ok, why = E.CanShuffle(G, w)
	check(not ok and why == "after-raid", "once its Raid starts, it can't")
	check(select(2, E.Shuffle(G, ctx, w, "Too late")) == "after-raid", "Shuffle is refused")
	ctx.now = ctx.now + 10
	assert(E.EndRaid(G, ctx, E.RaidOfLM(G, ctx.me, ctx.now).id))
	check(select(2, E.Shuffle(G, ctx, w, "After it ended")) == "after-raid", "and after the Raid ends, still can't")
	check(order(G, w) == PASTED, "the order is as the Raid left it")
end

-- ---------------------------------------------------------------- a Shuffle recorded after a Raid it hadn't heard of
do
	local G, ctx, sid = newSet("paste")
	local H = E.NewGuild()
	E.Rebuild(H, ctx.now)
	H.anchor = 0
	for _, e in ipairs(G.log) do E.Add(H, E.Copy(e), ctx.now) end
	local hctx = { me = "Bram Oakhart", now = ctx.now + 50 }
	local rs = assert(E.StartRaid(H, hctx, sid, { id = 36 }))   -- Bram starts a Raid at +50
	ctx.now = ctx.now + 100
	local sh = assert(E.Shuffle(G, ctx, list(G, sid, "Weapon"), "Didn't know"))   -- Thalos shuffles at +100, unaware
	E.Add(G, E.Copy(rs), ctx.now)
	E.Add(H, E.Copy(sh), ctx.now)
	local w, hw = list(G, sid, "Weapon"), list(H, sid, "Weapon")
	check(G.notApplied[sh.id] and G.notApplied[sh.id].why == "after-raid", "set aside once the Raid is heard of")
	check(order(G, w) == PASTED and order(G, list(G, sid, "Armor")) == reversed(G, w), "Weapon and Armor are back as they were")
	check(H.notApplied[sh.id] and order(H, hw) == PASTED, "the other copy sets it aside too")
	local line = C.Describe(G, sh)
	check(line:find("Not applied: a Raid on this List Set had already started", 1, true), "the Log says why: " .. line)

	-- a Shuffle from before decision 107 (no reason) stands as it did
	ctx.now = ctx.now + 10
	local l = G.lists[w]
	local old = E.Shuffled(l.order, "old")
	local oe = assert(E.Record(G, ctx, "shuffle", { list = w, ch = { [w] = { b = E.Copy(l.order), a = old } } }))
	check(not G.notApplied[oe.id] and order(G, w) ~= PASTED, "an older Shuffle with no reason still applies")
end
