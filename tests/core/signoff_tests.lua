-- Sign-offs (decision 114): an archived List Set is deleted for good, the guild starts over, and a pasted string is
-- imported only once E.SIGNOFFS officers, each a different person, the asker included, have signed off within a week.
-- A sign-off counts only from its own officer's copy. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local DAY = 86400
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
local function officers(name)
	for _, n in ipairs({ ADA, BRAM, CORA, DREN }) do if E.Key(n) == E.Key(name) then return true end end
	return false
end

check(E.SIGNOFFS == 3, "three officers in all, the asker included")

-- ---------------------------------------------------------------- deleting an archived List Set for good
do
	local G = guild()
	local sid = newSet(G, "Deadmines")
	local _, why = E.AskDelete(G, ctx(ADA, T0 + 10), sid)
	check(why == "not-archived", "only an archived List Set can be asked about")
	assert(E.DeleteSet(G, ctx(ADA, T0 + 20), sid))
	check(G.listSets[sid].deleted and not G.listSets[sid].gone, "Archive keeps it, set aside")
	local ask = assert(E.AskDelete(G, ctx(ADA, T0 + 30), sid))
	local a = G.asks[ask.id]
	check(a and #a.signs == 1 and a.signs[1].rec == ADA, "asking is the first sign-off")
	_, why = E.AskDelete(G, ctx(BRAM, T0 + 40), sid)
	check(why == "already-asked", "one ask at a time")
	_, why = E.SignAsk(G, ctx(ADA, T0 + 50), ask.id)
	check(why == "signed", "the asker can't sign twice")
	-- an alt of the asker is the same person
	local pid = G.charIndex[E.Key("RaiderA")]
	assert(E.Link(G, ctx(ADA, T0 + 55), pid, "Raideralt", "MAGE"))
	local ask2 = assert(E.SignAsk(G, ctx(BRAM, T0 + 60), ask.id))
	check(#G.asks[ask.id].signs == 2 and not G.listSets[sid].gone, "two of three: still archived")
	-- RaiderA signed? not an officer here, but the engine counts people: RaiderA and their alt are one
	assert(E.SignAsk(G, ctx("RaiderA", T0 + 61), ask.id))
	check(G.listSets[sid].gone, "three different people: deleted for good")
	check(C.SignOffLine(G, G.byId[G.asks[ask.id].done]):find("deleted for good", 1, true), "the Log says so")
	local found = false
	for _, s in ipairs(E.SetsInOrder(G, true)) do if s.id == sid then found = true end end
	check(not found, "a List Set deleted for good isn't listed, archived or not")
	check(E.SetByName(G, "Deadmines") == nil, "its name is free again")
	_, why = E.RestoreSet(G, ctx(BRAM, T0 + 70), sid)
	check(why ~= nil, "and it can't be restored")
	-- the same, worked out again from the Log
	local before = G.listSets[sid].gone
	E.Rebuild(G, T0 + 80)
	check(G.listSets[sid].gone and G.listSets[sid].gone.id == before.id, "a rebuild gives the same")
	check(ask2 ~= nil, "Bram's sign-off was recorded")
end

do -- an alt of a signer doesn't make a third person
	local G = guild()
	local sid = newSet(G, "Stockade")
	assert(E.DeleteSet(G, ctx(ADA, T0 + 1), sid))
	local pid = G.charIndex[E.Key("RaiderB")]
	assert(E.Link(G, ctx(ADA, T0 + 2), pid, "Raiderbalt", "MAGE"))
	local ask = assert(E.AskDelete(G, ctx("RaiderB", T0 + 3), sid))
	local _, why = E.SignAsk(G, ctx("Raiderbalt", T0 + 4), ask.id)
	check(why == "signed", "an alt of the asker can't sign off for them")
end

do -- a week to sign; the asker can withdraw; Restore closes the ask
	local G = guild()
	local sid = newSet(G, "Gnomeregan")
	assert(E.DeleteSet(G, ctx(ADA, T0 + 1), sid))
	local ask = assert(E.AskDelete(G, ctx(ADA, T0 + 2), sid))
	local _, why = E.SignAsk(G, ctx(BRAM, T0 + 2 + 8 * DAY), ask.id)
	check(why == "no-ask", "after 7 days the ask is closed")
	check(E.OpenAsk(G, "delete-set", sid, T0 + 8 * DAY) == nil, "and isn't open")
	local ask2 = assert(E.AskDelete(G, ctx(BRAM, T0 + 9 * DAY), sid))
	_, why = E.WithdrawAsk(G, ctx(CORA, T0 + 9 * DAY + 1), ask2.id)
	check(why == "not-asker", "only the asker withdraws")
	assert(E.WithdrawAsk(G, ctx(BRAM, T0 + 9 * DAY + 2), ask2.id))
	check(G.asks[ask2.id].closed and G.asks[ask2.id].closed.how == "withdraw", "withdrawn")
	_, why = E.SignAsk(G, ctx(CORA, T0 + 9 * DAY + 3), ask2.id)
	check(why == "no-ask", "a withdrawn ask takes no sign-offs")
	local ask3 = assert(E.AskDelete(G, ctx(CORA, T0 + 10 * DAY), sid))
	assert(E.RestoreSet(G, ctx(ADA, T0 + 10 * DAY + 1), sid))
	check(not E.AskOpen(G.asks[ask3.id], T0 + 10 * DAY + 2), "restoring it closes the ask")
	_, why = E.SignAsk(G, ctx(BRAM, T0 + 10 * DAY + 3), ask3.id)
	check(why == "no-ask", "so it takes no more sign-offs")
	check(not G.listSets[sid].deleted and not G.listSets[sid].gone, "and the List Set is back")
end

do -- a sign-off that arrives too late, on another copy, is set aside with a reason
	local G = guild()
	local sid = newSet(G, "Uldaman")
	assert(E.DeleteSet(G, ctx(ADA, T0 + 1), sid))
	local ask = assert(E.AskDelete(G, ctx(ADA, T0 + 2), sid))
	local late = { k = "sign", t = T0 + 9 * DAY, rec = BRAM, s = 1, id = BRAM .. "@" .. (T0 + 9 * DAY) .. ".1", ask = ask.id, what = "delete-set", set = sid }
	late.h = C.Fingerprint(late)
	E.Add(G, late, T0 + 9 * DAY)
	check(G.notApplied[late.id] and G.notApplied[late.id].why == "expired", "a sign-off after 7 days doesn't count")
	check(#G.asks[ask.id].signs == 1, "the count stays")
end

-- ---------------------------------------------------------------- Start over
local function busyGuild()
	local G = guild()
	local sid = newSet(G, "Deadmines")
	assert(E.ChangeSetting(G, ctx(ADA, T0 + 5), "topN", 7))
	assert(E.MarkLC(G, ctx(ADA, T0 + 6), { id = 1234, name = "Shiny" }, true))
	assert(E.SetLootRule(G, ctx(ADA, T0 + 7), { id = 999, name = "Gem" }, "always"))
	return G, sid
end
do
	local G, sid = busyGuild()
	local _, why = E.AskStartOver(G, ctx(BRAM, T0 + 10, 1), "Ironforge Knights")
	check(why == "gm-only", "only the guild master asks to start over")
	local r = assert(E.StartRaid(G, ctx(BRAM, T0 + 11), sid))
	_, why = E.AskStartOver(G, ctx(ADA, T0 + 12, 0), "Ironforge Knights")
	check(why == "locked", "not while a Raid runs")
	assert(E.EndRaid(G, ctx(BRAM, T0 + 13), r.raid or r.rid or r.id, "end"))
	local ask = assert(E.AskStartOver(G, ctx(ADA, T0 + 20, 0), "Ironforge Knights"))
	assert(E.SignAsk(G, ctx(BRAM, T0 + 30), ask.id))
	check(G.listSets[sid] ~= nil, "two of three: nothing changes yet")
	local so = assert(E.SignAsk(G, ctx(CORA, T0 + 40), ask.id))
	check(so.k == "start-over", "the third sign-off is the Start over itself")
	check(G.era and G.era.id == so.id, "the guild is on the new start")
	check(next(G.listSets) == nil and next(G.players) == nil, "List Sets and Players are gone")
	check(G.settings.topN == 7, "the guild's settings stay")
	check(G.lcItems["1234"] ~= nil, "LC items stay")
	check(G.lootRules["999"] and G.lootRules["999"].mode == "always", "Loot exceptions stay")
	check(G.log[1].id == so.id and #G.log == 1, "the Log starts with the Start over")
	-- an old entry that turns up later is refused
	local old = { k = "setting", t = T0 + 8, rec = BRAM, s = 99, id = BRAM .. "@" .. (T0 + 8) .. ".99", key = "flagAt", val = 4 }
	old.h = C.Fingerprint(old)
	local verdict, why2 = E.Judge(G, copyOf(old), BRAM, officers, T0 + 50)
	check(verdict == "refuse" and why2 == "before-start", "an entry from before the start is refused")
	local added = E.Add(G, copyOf(old), T0 + 50)
	check(not added and G.settings.flagAt ~= 4, "and never applied")
	-- life goes on after it
	local sid2 = newSet(G, "Deadmines", T0 + 60)
	check(G.listSets[sid2] ~= nil, "a new List Set can take the old name")
	E.Rebuild(G, T0 + 70)
	check(G.listSets[sid2] ~= nil and G.settings.topN == 7 and G.era.id == so.id, "a rebuild gives the same")
end

do -- an officer who already signed can't be counted twice; a non-GM ask doesn't validate
	local G = busyGuild()
	local ask = assert(E.AskStartOver(G, ctx(ADA, T0 + 20, 0), "Ironforge Knights"))
	assert(E.SignAsk(G, ctx(BRAM, T0 + 30), ask.id))
	local _, why = E.SignAsk(G, ctx(BRAM, T0 + 31), ask.id)
	check(why == "signed", "Bram can't sign twice")
	local forged = { k = "start-over", t = T0 + 40, rec = BRAM, s = 9, id = BRAM .. "@" .. (T0 + 40) .. ".9", ask = ask.id,
		asks = { copyOf(G.byId[ask.id]) }, keep = {} }
	check(not E.ValidStartOver(forged), "a Start over with two people's sign-offs isn't valid")
	local bad = copyOf(G.byId[ask.id]); bad.rank = 1
	local forged2 = { k = "start-over", t = T0 + 40, rec = CORA, s = 9, id = CORA .. "@" .. (T0 + 40) .. ".9", ask = ask.id,
		asks = { bad, copyOf(G.byId[G.asks[ask.id].signs[2].id]) }, keep = {} }
	check(not E.ValidStartOver(forged2), "nor one whose ask isn't the guild master's")
end

-- ---------------------------------------------------------------- the judge: whose copy a sign-off comes from
do
	local G = guild()
	local sid = newSet(G, "Deadmines")
	assert(E.DeleteSet(G, ctx(ADA, T0 + 1), sid))
	local ask = assert(E.AskDelete(G, ctx(ADA, T0 + 2), sid))
	local H = guild()
	for _, e in ipairs(G.log) do if e.id ~= ask.id then E.Add(H, copyOf(e), T0 + 3) end end
	local v, why = E.Judge(H, copyOf(ask), BRAM, officers, T0 + 3)
	check(v == "apply", "an ask another officer's copy passes on is taken (decision 195)")
	v = E.Judge(H, copyOf(ask), ADA, officers, T0 + 3)
	check(v == "apply", "from the asker's own copy it's taken")
	v = E.Judge(H, copyOf(ask), "Mallory", function(n) return n == "Mallory" and false or officers(n) end, T0 + 3)
	check(v ~= "apply", "a non-officer's copy can't send someone else's ask")
	v, why = E.Judge(H, copyOf(ask), "Mallory", function(n) return n ~= "Mallory" and officers(n) end, T0 + 3)
	check(v == "check" and why == "signoff-carried", "it waits for an officer's word")
end

do -- a Start over reaching a copy that was offline
	local G = busyGuild()
	local ask = assert(E.AskStartOver(G, ctx(ADA, T0 + 20, 0), "Ironforge Knights"))
	local sign = assert(E.SignAsk(G, ctx(BRAM, T0 + 30), ask.id))
	local first = copyOf(G.log[1])
	local so = assert(E.SignAsk(G, ctx(CORA, T0 + 40), ask.id))
	-- Dren's copy was offline the whole time
	local H = guild()
	local rankOf = function(n) return n == ADA and 0 or 1 end
	local v, why = E.Judge(H, copyOf(so), CORA, officers, T0 + 50, nil, rankOf, DREN)
	check(v == "hold" and why == "sign-offs", "it waits until the signers' own copies vouch for it")
	-- their word is for this very one, by its fingerprint (decision 196)
	local f = so.h:sub(1, 12)
	H.eraVouch = { [so.id] = { [E.Key(ADA)] = false, [E.Key(BRAM)] = "0123456789ab" } }
	v = E.Judge(H, copyOf(so), CORA, officers, T0 + 50, nil, rankOf, DREN)
	check(v == "hold", "hellos that name its id alone, or another fingerprint, are no word for it")
	H.eraVouch = { [so.id] = { [E.Key(ADA)] = f, [E.Key(BRAM)] = f } }
	v = E.Judge(H, copyOf(so), CORA, officers, T0 + 50, nil, rankOf, DREN)
	check(v == "apply", "Ada's and Bram's hellos carry the start; Cora sent it herself")
	H.eraVouch = nil
	E.Add(H, copyOf(ask), T0 + 50)
	E.Add(H, copyOf(sign), T0 + 50)
	v = E.Judge(H, copyOf(so), "Mallory", function(n) return n ~= "Mallory" and officers(n) end, T0 + 50, nil, rankOf, DREN)
	check(v == "hold", "relayed by a raider, Cora's own part still needs an officer's word")
	v = E.Judge(H, copyOf(so), CORA, officers, T0 + 50, nil, rankOf, DREN)
	check(v == "apply", "with the ask and sign-off in the Log, from Cora's copy, it's taken")
	-- naming me when I never signed
	local I = guild()
	E.Add(I, first, T0)
	check(#I.log == 1, "Bram's copy has the guild's first entry, and never signed off")
	v, why = E.Judge(I, copyOf(so), CORA, officers, T0 + 50, nil, rankOf, BRAM)
	check(v == "refuse" and why == "not-signed", "a copy it says signed off, that never did, refuses it")
	local J = guild()
	J.eraVouch = { [so.id] = { [E.Key(ADA)] = f } }
	v = E.Judge(J, copyOf(so), CORA, officers, T0 + 50, nil, rankOf, BRAM)
	check(v == "apply", "a copy with an empty Log (a fresh install) can't know, and takes it")
end

-- ---------------------------------------------------------------- import
do
	local src = guild()
	newSet(src, "Zul'Farrak")
	newSet(src, "Maraudon", T0 + 100)
	local G = guild()
	local ask = assert(E.AskImport(G, ctx(ADA, T0 + 200), src.log, BRAM))
	local a = G.asks[ask.id]
	local _, hash = E.ImportPrint(src.log)
	check(a.hash == hash and a.n == #src.log, "the ask carries the string's fingerprint and what it adds")
	local other = { src.log[1] }
	local _, otherHash = E.ImportPrint(other)
	local _, why = E.SignAsk(G, ctx(BRAM, T0 + 210), ask.id, otherHash)
	check(why == "different", "a different string doesn't sign off")
	_, why = E.AskImport(G, ctx(CORA, T0 + 211), src.log, BRAM)
	check(why == "already-asked", "the same string asked again is the same ask")
	assert(E.SignAsk(G, ctx(BRAM, T0 + 220), ask.id, hash))
	assert(E.SignAsk(G, ctx(CORA, T0 + 230), ask.id, hash))
	check(G.asks[ask.id].done, "three officers who pasted the same string: done")
	check(next(G.listSets) == nil, "the engine itself adds nothing; each copy holding the string does")
	local sorted = E.ImportPrint({ src.log[2], src.log[1] })
	local fps1 = E.ImportPrint(src.log)
	check(table.concat(sorted, ",") == table.concat(fps1, ","), "the order entries come in doesn't change the fingerprint")
	local H = guild()
	for _, e in ipairs(src.log) do E.Add(H, copyOf(e), T0) end
	_, why = E.AskImport(H, ctx(ADA, T0 + 300), src.log, BRAM)
	check(why == "no-change", "a string with nothing new needs no ask")
	local text, new = C.ImportSummary(H, src.log)
	check(new == 0 and text:find("with 0 new to you", 1, true), "the summary says nothing's new")
	text, new = C.ImportSummary(guild(), src.log)
	check(new == #src.log and text:find("Zul'Farrak", 1, true) and text:find("Maraudon", 1, true), "the summary names the new List Sets")
end
