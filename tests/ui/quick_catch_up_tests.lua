-- Quicker catch-ups (decisions 203 and 204, 26 Dec). A catch-up's entries go packed tight to a copy that reads them that
-- way, and come out exactly as they went in; a copy that doesn't gets them as before. Several officers' copies share a
-- long one: each sends from its own end and leaves out what the others have sent.
-- Ada is an officer, Bram the guild master, Cora and Dain officers, Eve and Finn raiders. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 1 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Dain", "Holt", "ROGUE", 1 }, { "Eve", "Stone", "DRUID", 2 }, { "Finn", "Marlow", "MAGE", 2 } })
M.rank = 1
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local GM, ADA, CORA, DAIN, EVE = "Bram Oakhart", "Ada Brightwater", "Cora Vell", "Dain Holt", "Eve Stone"
local G = ns.Guild()
local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function run(secs) for _ = 1, math.floor(secs * 10 + 0.5) do M.Advance(0.1) end end

-- Bram's copy: a List of 30, and 60 Awards with every kind of answer
local B = E.NewGuild()
B.anchor = G.anchor
E.Rebuild(B, M.now)
local n0 = 0
local function ctx() n0 = n0 + 1; return { me = GM, now = ns.Now(), rank = 0, anchor = G.anchor, salt = n0 } end
local people = { { name = ADA, class = "PALADIN" }, { name = GM, class = "WARRIOR" }, { name = CORA, class = "MAGE" } }
for i = 4, 30 do people[i] = { name = "Rai" .. string.char(97 + i % 26, 97 + math.floor(i / 26)) .. " Thorne", class = "MAGE" } end
local log = { assert(E.CreateSet(B, ctx(), "Onyxia", nil, nil, people, "paste")) }
local sid = log[1].set.id
local lid = B.listSets[sid].lists[1]
local raid = assert(E.StartRaid(B, ctx(), sid, { id = 249, name = "Onyxias Lair" }))
log[#log + 1] = raid
local st = {}
for i, pid in ipairs(B.lists[lid].order) do st[pid] = i % 9 == 0 and "W" or "P" end
log[#log + 1] = assert(E.SetStatus(B, ctx(), raid.raid, st))
local KINDS = { { a = "P" }, { a = "N", r = { 17001, 17002 }, rname = "Old \"Helm\", the \\ one" }, { a = "auto", why = "armor" }, { a = "none" },
	{ a = "nocf" }, { a = "N", chat = true }, { a = "N", r = { 17003 }, changed = true } }
local function answers(k)
	local r = {}
	for i = 1, 14 do
		local a = E.Copy(KINDS[(i * k) % #KINDS + 1])
		a.p = B.lists[lid].order[(i + k) % 30 + 1]
		r[i] = a
	end
	r[15] = { p = "Somebody Else", a = "N", unknown = true }
	return r
end
for i = 1, 60 do
	M.Advance(20)
	if not E.UpNow(B, raid.raid) then
		log[#log + 1] = assert(E.AddLoot(B, ctx(), raid.raid, { name = "Onyxia" }, { { id = 16000 + i, name = "Helm ~ of Tests", q = 4 }, { id = 16500 + i, name = "Épée", q = 4 } }))
	end
	local up = E.UpNow(B, raid.raid)
	if i % 12 == 0 then log[#log + 1] = assert(E.ResetBids(B, ctx(), raid.raid, up.key, answers(i))) end
	local win = B.lists[lid].order[i % 7 + 1]
	log[#log + 1] = assert(E.Award(B, ctx(), raid.raid, up.key, lid, win, { win, B.lists[lid].order[20] }, answers(i), i % 10 == 0 and "~ a \"why\"\nof two lines" or nil))
end
log[#log + 1] = assert(E.Move(B, ctx(), lid, B.lists[lid].order[9], -4, "moved"))

-- ---------------------------------------------------------------- packed tight: the same out as in, in less room
-- (one with more people than there are characters to stand for them, too)
local crowd = { id = GM .. "@" .. ns.Now() .. ".999", k = "attendance", rec = GM, t = ns.Now(), s = 999, raid = raid.raid, st = {} }
for i = 1, 400 do crowd.st[string.format("p%08x", i * 7919)] = i % 3 == 0 and "W" or "P" end
crowd.h = C.Fingerprint(crowd)
local same, tightSize, plainSize, fell = true, 0, 0, 0
for at = 1, #log + 1, 20 do
	local part = { unpack(log, at, math.min(#log, at + 19)) }
	if at + 19 > #log then part[#part + 1] = crowd end
	local text = C.PackTight(part)
	if not text then fell = fell + 1
	else
		local back = C.UnpackEntries(text)
		for i, e in ipairs(part) do
			local b = back and back[i] or {}
			local h = b.h
			b.h = e.h
			if C.ToJSON(b) ~= C.ToJSON(e) or C.Fingerprint(b) ~= e.h or h ~= e.h:sub(1, 12) then same = false end
		end
		tightSize, plainSize = tightSize + #text, plainSize + #C.PackEntries(part)
	end
end
check(same and fell == 0, "every entry comes out as it went in, with its own fingerprint (" .. #log .. " entries)")
check(tightSize < plainSize * 0.65, string.format("in less room: %d bytes, %d the way before", tightSize, plainSize))

local award
for _, e in ipairs(log) do if e.k == "award" then award = e end end
local function took(e, sender)
	from(sender or GM, "E|x" .. n0 .. "|" .. C.PackTight({ e }))
	return G.byId[e.id] or G.held[e.id] or G.unverified[e.id] or G.waiting[e.id]
end
local bad = E.Copy(award)
bad.from = (bad.from or 1) + 1 -- something in it changed after its fingerprint was made
check(took(bad) == nil, "one that changed since its fingerprint was made is refused")
local good = took(award)
check(good and good.h == award.h, "the copy that gets it works the whole fingerprint out")
check(C.PackTight({ { id = "x", k = "note", rec = GM, t = 1 } }) == nil, "one without a fingerprint isn't packed that way")

local lib = LibStub("LibDeflate")
local function tight(t) return "T" .. lib:EncodeForWoWAddonChannel(lib:CompressDeflate(C.ToJSON(t))) end
local big = {}
for i = 1, 400 do big[i] = i end
check(C.UnpackEntries(tight({ n = { "p1" }, r = { { a = "P", x = big } }, e = { { id = "a@1.1", k = "award", rec = GM, answers = { ("#"):rep(20000), ("#"):rep(20000) } } } })) == nil,
	"a small message that would unfold into millions of values isn't read")
check(C.UnpackEntries(tight({ n = { "p1" }, r = {}, e = { { id = "a@1.1", bidders = "#$" } } })) == nil, "one that names somebody it doesn't list isn't read")
check(C.UnpackEntries(tight({ n = { { 1 } }, r = {}, e = {} })) == nil, "nor one whose names aren't names")
check(C.UnpackEntries("Tnonsense") == nil and C.UnpackEntries(tight({ 1 })) == nil, "nor nonsense")

-- ---------------------------------------------------------------- who gets it that way
for i = 1, #log, 10 do from(GM, "E|-|" .. C.PackEntries({ unpack(log, i, math.min(#log, i + 9)) })) end
run(60)
check(#G.log == #log, "Ada's copy has the whole Log (" .. #G.log .. " of " .. #log .. ")")
check(E.Hex8(table.concat(G.lists[lid].order, ",")) == E.Hex8(table.concat(B.lists[lid].order, ",")), "with the same Lists as Bram's")

-- what went out for an ask: the parts in order, each { how, first and last place in the Log }
local place = {}
for i, e in ipairs(G.log) do place[e.id] = i end
local function parts(rid)
	local r, ids, n = {}, {}, 0
	for _, m in ipairs(M.Messages("GUILD")) do
		local body = m:match("^E|" .. rid .. "|(.*)")
		local list = body and C.UnpackEntries(body)
		if list then
			local p = { how = body:sub(1, 1), n = #list, from = place[list[1].id], to = place[list[#list].id] }
			for _, e in ipairs(list) do if not ids[e.id] then ids[e.id] = true; n = n + 1 end end
			r[#r + 1] = p
		end
	end
	return r, n
end
local function said(what)
	for _, m in ipairs(M.Messages("GUILD")) do if m:find(what) then return true end end
	return false
end
M.sent = {}
local refill = Sync.REFILL
Sync.REFILL = 20 -- (the pace is for other checks)
from("Finn Marlow", C.Pack("Q", "f1", 0, "", "T"))
run(26)
local p, n = parts("f1")
check(n == #log and p[1].how == "T" and p[1].n == 20, "a copy that says it reads it gets it packed tight, 20 entries a part")
M.sent = {}
local late, some = G.log[#G.log - 24].t, 0 -- (the last 25, which is quicker to send)
for _, e in ipairs(G.log) do if e.t >= late then some = some + 1 end end
from("Eve Stone", C.Pack("Q", "e1", late, ""))
run(26)
p, n = parts("e1")
check(n == some and p[1].how == "D" and p[1].n == 10, "one that doesn't say so gets it the way before")
M.sent = {}
from("Finn Marlow", C.Pack("Q", "f2", late, "", "T"))
from("Eve Stone", C.Pack("Q", "e2", late, ""))
run(30)
local _, a = parts("f2")
local q, b = parts("e2")
check(b == some and q[1] and q[1].how == "D", "both at once: the one that can't read the tight way still gets everything (" .. a .. " tight, " .. b .. " the way before)")

M.sent = {}
Sync.requested, Sync.comingAt, Sync.askOut, Sync.checked = nil, nil, nil, nil
Sync.Request(0)
run(5)
check(said("^Q|%x+|0|.*|T$"), "Ada's own copy says it reads it")

-- ---------------------------------------------------------------- several copies share a long one
Sync.REFILL = refill
local function cora(rid, i, j) from(CORA, "E|" .. rid .. "|" .. C.PackTight({ unpack(G.log, i, j) })) end
run(30)
M.sent = {}
from("Finn Marlow", C.Pack("Q", "g1", 0, "", "T"))
from(CORA, "S|g1")
run(4)
check(said("^J|g1") and not said("^S|g1"), "Cora's copy said it would answer: Ada's says it helps")
cora("g1", 1, 20)
run(12)
p = parts("g1")
check(p[1] and p[1].to == #log and (not p[2] or p[2].to == #log - 20), "and sends from the newest back")
cora("g1", 21, 40)
run(50)
p = parts("g1")
local again = 0
for _, x in ipairs(p) do if x.to <= 40 then again = again + 1 end end
check(#p >= 3 and again == 0, "leaving out what Cora's has sent (" .. #p .. " parts, " .. again .. " of them hers)")
check(next(Sync.sending) == nil, "and it's done once all of it has gone")

M.sent = {}
from("Finn Marlow", C.Pack("Q", "g2", 0, "", "T"))
from(CORA, "S|g2")
run(4)
cora("g2", 1, 20)
run(70)
_, n = parts("g2")
check(n >= #log - 20, "Cora's stops after one part: Ada's sends the rest as well (" .. n .. ")")

M.sent = {}
from("Finn Marlow", C.Pack("Q", "g3", 0, "", "T"))
from(CORA, "S|g3"); from(DAIN, "J|g3"); from(GM, "J|g3")
run(12)
check(not said("|g3"), "three copies are at it: Ada's leaves it to them")
Sync.REFILL = 20
run(25)

M.sent = {}
from("Finn Marlow", C.Pack("Q", "g4", G.log[#G.log - 25].t, "", "T"))
from(CORA, "S|g4")
run(20)
check(not said("|g4"), "a short one needs no help")

M.sent = {}
from("Finn Marlow", C.Pack("Q", "g5", 0, ""))
from(CORA, "S|g5")
run(20)
check(not said("|g5"), "nor does a copy that can't read the tight way")

M.sent = {}
from("Finn Marlow", C.Pack("Q", "g6", 0, "", "T"))
from(EVE, "S|g6")
run(5)
check(said("^S|g6") and not said("^J|g6"), "a raider's copy said it would answer: Ada's, an officer's, answers itself")
run(25)
check(next(Sync.sending) == nil and next(Sync.answering) == nil, "and nothing is left over")

-- a raider's copy that sends it doesn't count as having delivered it for an officer's
M.sent = {}
from("Finn Marlow", C.Pack("Q", "g7", 0, "", "T"))
for i = 1, #log, 20 do from(EVE, "E|g7|" .. C.PackTight({ unpack(G.log, i, math.min(#log, i + 19)) })) end
run(25)
_, n = parts("g7")
check(n == #log, "Eve's copy, a raider's, sent it all: Ada's still sends it, as only that needs nobody's word (" .. n .. ")")

-- a copy before 0.5.0 takes a sign-off from its own officer's copy alone: asked by name, Ada's answers though Cora's has
-- just sent the same entry
M.sent = {}
from("Eve Stone", C.Pack("R", "r1", G.log[5].id, "ada brightwater"))
from("Finn Marlow", C.Pack("R", "r2", G.log[6].id))
from(CORA, "E|r0|" .. C.PackEntries({ G.log[5], G.log[6] }))
run(15)
_, n = parts("r1")
local _, other = parts("r2")
check(n == 1, "asked for its own entry by name, Ada's copy sends it even when Cora's just has")
check(other == 0, "asked of anybody, it leaves out what Cora's has sent")

-- ---------------------------------------------------------------- what's earlier may still be on its way
-- (from another copy's message still coming in, a piece of it heard)
local more = {}
for i = 1, 12 do M.Advance(2); more[i] = assert(E.Move(B, ctx(), lid, B.lists[lid].order[3], -1, "later " .. i)) end
M.sent = {}
M.Fire("CHAT_MSG_ADDON", "CrownFall", "\001E|zz|T", "GUILD", "Dain-Holt")
from(CORA, "E|zz|" .. C.PackTight({ unpack(more, 7, 12) }))
local function keepComing(secs) for _ = 1, secs do M.Fire("CHAT_MSG_ADDON", "CrownFall", "\002more", "GUILD", "Dain-Holt"); run(1) end end
keepComing(10)
check(next(G.held) ~= nil and not said("^R|"), "changes whose earlier ones aren't here wait, and nothing is asked for while Dain's copy is sending")
run(20)
check(said("^R|"), "once nothing more comes it asks for them")

check(#M.errors == 0, "no errors caught at the end" .. (M.errors[1] and ": " .. tostring(M.errors[1]) or ""))
