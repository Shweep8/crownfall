-- Decision 119: how many sign-offs (1, 2 or 3, 3 to start) is the guild master's setting. An ask keeps the number in
-- force when it was asked; at 1 the ask is all it takes. A Start over takes its number from the guild master's own ask,
-- and the entries it carries must be exactly as their officers made them. Real files, no mock client.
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
	local e = assert(E.CreateSet(G, ctx(ADA, t or T0, 0), name, { id = 36 }, nil, people(6), "paste"))
	return e.set.id
end
local function copyOf(e)
	local c = {}
	for k, v in pairs(e) do c[k] = v end
	return c
end
local function officers(name) return name == ADA or name == BRAM or name == CORA or name == DREN end
local function rankOf(name) return name == ADA and 0 or 1 end

-- ---------------------------------------------------------------- the setting
do
	local G = guild()
	check(E.Need(G) == 3 and E.DEFAULTS.signoffs == 3, "three to start")
	local _, why = E.ChangeSetting(G, ctx(BRAM, T0 + 1, 1), "signoffs", 1)
	check(why == "gm-only", "an officer can't change it")
	_, why = E.ChangeSetting(G, ctx(ADA, T0 + 2, 0), "signoffs", 0)
	check(why == "range", "not below 1")
	_, why = E.ChangeSetting(G, ctx(ADA, T0 + 3, 0), "signoffs", 4)
	check(why == "range", "nor above 3")
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 4, 0), "signoffs", 2))
	check(E.Need(G) == 2, "the guild master sets it")
	-- an entry that says an officer set it is set aside on every copy
	local forged = { k = "setting", t = T0 + 5, rec = BRAM, s = 9, id = BRAM .. "@" .. (T0 + 5) .. ".9", key = "signoffs", val = 1, rank = 1 }
	forged.h = C.Fingerprint(forged)
	E.Add(G, copyOf(forged), T0 + 6)
	check(E.Need(G) == 2 and G.notApplied[forged.id] and G.notApplied[forged.id].why == "gm-signoffs", "an officer's change to it is set aside")
	local H = guild()
	E.Add(H, copyOf(forged), T0 + 6)
	check(E.Need(H) == 3, "on any copy")
	local v, w
	-- one that claims the guild master's rank, sent by an officer's own copy, waits
	local claim = { k = "setting", t = T0 + 7, rec = BRAM, s = 10, id = BRAM .. "@" .. (T0 + 7) .. ".10", key = "signoffs", val = 1, rank = 0 }
	claim.h = C.Fingerprint(claim)
	v, w = E.Judge(guild(), copyOf(claim), BRAM, officers, T0 + 8, nil, rankOf)
	check(v == "wait" and w == "gm", "a claim to be the guild master is checked against the roster")
	-- Reset leaves it
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 9, 0), "topN", 9))
	local ask = assert(E.AskResetSettings(G, ctx(ADA, T0 + 10, 0)))
	assert(E.SignAsk(G, ctx(BRAM, T0 + 11), ask.id))
	check(G.settings.topN == E.DEFAULTS.topN and E.Need(G) == 2, "two sign-offs reset the rest; Sign-offs needed stays 2")
	check(C.SettingLine(G, "signoffs", 1, 2):find("Sign-offs needed", 1, true), "the Log names it")
end

-- ---------------------------------------------------------------- at 1, the ask is all it takes
do
	local G = guild()
	local sid = newSet(G, "Deadmines")
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 1, 0), "signoffs", 1))
	assert(E.DeleteSet(G, ctx(BRAM, T0 + 2), sid))
	local ask = assert(E.AskDelete(G, ctx(BRAM, T0 + 3), sid))
	check(G.listSets[sid].gone and G.asks[ask.id].done == ask.id, "deleted for good on the ask alone")
	check(C.SignOffLine(G, ask):find("The guild needs one sign-off, so that's done.", 1, true), "the Log says why")
	local sid2 = newSet(G, "Stockade", T0 + 4)
	local pid = G.charIndex[E.Key("RaiderC")]
	local off = assert(E.AskRemove(G, ctx(BRAM, T0 + 5), sid2, pid, "left"))
	check(not G.listSets[sid2].members[pid], "taken off on the ask alone")
	check(C.SignOffLine(G, off):find("They were", 1, true), "the Log says where they stood")
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 6, 0), "flagAt", 7))
	assert(E.AskResetSettings(G, ctx(BRAM, T0 + 7)))
	check(G.settings.flagAt == E.DEFAULTS.flagAt and E.Need(G) == 1, "reset on the ask alone, and the number stays 1")
	E.Rebuild(G, T0 + 8)
	check(G.listSets[sid].gone and not G.listSets[sid2].members[pid] and G.settings.flagAt == E.DEFAULTS.flagAt, "a rebuild gives the same")
end

-- ---------------------------------------------------------------- an open ask keeps its number
do
	local G = guild()
	local sid = newSet(G, "Gnomeregan")
	assert(E.DeleteSet(G, ctx(BRAM, T0 + 1), sid))
	local ask = assert(E.AskDelete(G, ctx(BRAM, T0 + 2), sid))
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 3, 0), "signoffs", 1))
	check(not G.listSets[sid].gone and E.AskNeed(G.asks[ask.id]) == 3, "lowering it later doesn't finish an ask made at 3")
	assert(E.SignAsk(G, ctx(CORA, T0 + 4), ask.id))
	check(not G.listSets[sid].gone, "two of three")
	assert(E.SignAsk(G, ctx(DREN, T0 + 5), ask.id))
	check(G.listSets[sid].gone, "three: done")
	-- one made at 2 finishes at 2, though it's 3 now
	local G2 = guild()
	local sid2 = newSet(G2, "Uldaman")
	assert(E.ChangeSetting(G2, ctx(ADA, T0 + 1, 0), "signoffs", 2))
	assert(E.DeleteSet(G2, ctx(BRAM, T0 + 2), sid2))
	local ask2 = assert(E.AskDelete(G2, ctx(BRAM, T0 + 3), sid2))
	assert(E.ChangeSetting(G2, ctx(ADA, T0 + 4, 0), "signoffs", 3))
	assert(E.SignAsk(G2, ctx(CORA, T0 + 5), ask2.id))
	check(G2.listSets[sid2].gone, "an ask made at 2 is done at 2")
	check(C.SignOffLine(G2, G2.byId[G2.asks[ask2.id].done]):find("(2 of 2)", 1, true), "and the Log counts to 2")
end

-- ---------------------------------------------------------------- Start over
do
	local G = guild()
	newSet(G, "Deadmines")
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 1, 0), "signoffs", 1))
	local so = assert(E.AskStartOver(G, ctx(ADA, T0 + 2, 0), "Ironforge Knights"))
	check(so.k == "start-over" and G.era and G.era.id == so.id, "at 1, the guild master's ask is followed by the Start over at once")
	check(E.ValidStartOver(so), "and it's valid with their name alone")
	check(E.Need(G) == 1, "Sign-offs needed stays as the guild master set it")
end

do -- a Start over can't claim a smaller number than the guild master's ask
	local G = guild()
	newSet(G, "Deadmines")
	local ask = assert(E.AskStartOver(G, ctx(ADA, T0 + 2, 0), "Ironforge Knights"))
	check(E.AskNeed(G.asks[ask.id]) == 3, "asked at 3")
	local sign = assert(E.SignAsk(G, ctx(BRAM, T0 + 3), ask.id))
	-- Bram's copy writes a Start over that carries the guild master's ask changed to need one sign-off
	local changed = copyOf(G.byId[ask.id]); changed.need = 1
	local forged = { k = "start-over", t = T0 + 4, rec = BRAM, s = 50, id = BRAM .. "@" .. (T0 + 4) .. ".50", ask = ask.id,
		asks = { changed, copyOf(G.byId[sign.id]) }, keep = {} }
	forged.h = C.Fingerprint(forged)
	check(E.ValidStartOver(forged), "on its face it adds up")
	local v, why = E.Judge(G, copyOf(forged), BRAM, officers, T0 + 5, nil, rankOf, CORA)
	check(v == "refuse" and why == "fingerprint", "but the ask it carries isn't the one the guild master made")
	-- a whole new ask in the guild master's name, made by Bram's copy, waits for proof it never gets
	local fake = { k = "ask", what = "start-over", t = T0 + 4, rec = ADA, s = 70, id = ADA .. "@" .. (T0 + 4) .. ".70", rank = 0, need = 1, name = "x" }
	fake.h = C.Fingerprint(fake)
	local forged2 = { k = "start-over", t = T0 + 5, rec = BRAM, s = 51, id = BRAM .. "@" .. (T0 + 5) .. ".51", ask = fake.id, asks = { fake }, keep = {} }
	forged2.h = C.Fingerprint(forged2)
	v = E.Judge(G, copyOf(forged2), BRAM, officers, T0 + 6, nil, rankOf, CORA)
	check(v ~= "apply", "a made-up ask in the guild master's name isn't taken")
	v, why = E.Judge(G, copyOf(forged2), BRAM, officers, T0 + 6, nil, rankOf, ADA)
	check(v == "refuse" and why == "not-signed", "and the guild master's own copy refuses it")
	-- nor one in Bram's own name that says he's the guild master
	local mine = { k = "ask", what = "start-over", t = T0 + 4, rec = BRAM, s = 71, id = BRAM .. "@" .. (T0 + 4) .. ".71", rank = 0, need = 1, name = "x" }
	mine.h = C.Fingerprint(mine)
	local forged3 = { k = "start-over", t = T0 + 5, rec = BRAM, s = 52, id = BRAM .. "@" .. (T0 + 5) .. ".52", ask = mine.id, asks = { mine }, keep = {} }
	forged3.h = C.Fingerprint(forged3)
	G.eraVouch = { [forged3.id] = { [E.Key(BRAM)] = true } }
	v, why = E.Judge(G, copyOf(forged3), BRAM, officers, T0 + 6, nil, rankOf, CORA)
	check(v == "wait" and why == "gm", "an ask by someone who isn't the guild master today waits")
end
