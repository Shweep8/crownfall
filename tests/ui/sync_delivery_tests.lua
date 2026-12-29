-- How changes travel between copies (decision 198, the audit of 25 Dec): long messages go one at a time with a change
-- made just now ahead of a catch-up, a part another copy already sent isn't sent again, what an officer left out stays
-- out, one lost change among older ones is found, an erase waits while this copy's own call for bids is open and says so
-- in chat, and another guild's copies are forgotten.
-- Ada is an officer; Bram is the guild master, Cora an officer, Eve and Finn raiders. Other copies' messages are handed
-- to Ada's CrownFall as the game would. Mock results, not the game.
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
local function copyOf(e) return C.UnpackEntries(C.PackEntries({ e }))[1] end
local function send(sender, rid, ...) from(sender, "E|" .. rid .. "|" .. C.PackEntries({ ... })) end
local function hello(sender, X)
	local last, start = X.log[#X.log], E.StartOf(X)
	from(sender, C.Pack("H", ns.VERSION, #X.log, last and last.t or 0, ns.IsOfficer(sender) and table.concat(E.Heads(X, 8), ",") or "", "",
		X.era and X.era.id or "", X.mine and X.mine[sender] or "", start and start.h and start.h:sub(1, 12) or ""))
end
local function ctx(who, rank) return { me = who, now = ns.Now(), rank = rank, anchor = G.anchor } end
local function names(...)
	local r = {}
	for _, n in ipairs({ ... }) do r[#r + 1] = { name = n, class = "MAGE" } end
	return r
end
local function guild(log)
	local X = E.NewGuild()
	X.anchor = G.anchor
	for i, e in ipairs(log or {}) do X.log[i] = copyOf(e) end
	E.Rebuild(X, M.now)
	return X
end
local function printed(pat)
	for _, t in ipairs(M.printed or {}) do if tostring(t):find(pat, 1, true) then return true end end
	return false
end

local B = guild() -- what the other copies hold
local cs = assert(E.CreateSet(B, ctx(GM, 0), "Onyxia", nil, nil, names(ADA, GM, CORA, DAIN, EVE), "paste"))
local lid = B.listSets[cs.set.id].lists[1]
send(GM, "-", cs)
local first
for i = 1, 45 do
	M.Advance(3)
	local e = assert(E.Move(B, ctx(GM, 0), lid, B.lists[lid].order[2], -1, "move " .. i))
	first = first or e
	send(GM, "-", e)
end
hello(GM, B)
M.Advance(60)
check(#G.log == 46 and Sync.Standing() == "inStep", "Ada's copy is up to date (" .. #G.log .. ")")

-- ---------------------------------------------------------------- one long message at a time
-- Finn's copy has nothing and asks; while the answer goes out, Ada records a change of her own
-- (a catch-up goes piece by piece since decision 199, so each piece is held here until the game says it's through)
local CTL = ChatThrottleLib
local realSend, held = CTL.SendAddonMessage, {}
local out = {} -- what went to the guild, in order: the kind and what follows it, for the first piece of each long message
CTL.SendAddonMessage = function(self, prio, prefix, text, channel, target, queue, done, arg)
	if channel ~= "GUILD" or not text:find("^[\1\2\3]") then return realSend(self, prio, prefix, text, channel, target, queue, done, arg) end
	if text:byte(1) == 1 then out[#out + 1] = text:match("^\1(%a|[^|]*)") end
	held[#held + 1] = { text = text, done = function() if done then done(arg, true, 0) end end }
end
local function through() while #held > 0 do table.remove(held, 1).done() end end
from("Finn Marlow", C.Pack("Q", "f1", 0, ""))
for _ = 1, 12 do M.Advance(1) end
check(#out == 1 and out[1] == "E|f1", "the first part of the answer is on its way (" .. table.concat(out, " ") .. ")")
check(#held == 1, "one piece of it at a time (" .. #held .. ")")
assert(ns.Record("CreateSet", "Molten Core", nil, nil, names(ADA, GM, CORA, DAIN, EVE, "Finn Marlow"), "paste"))
M.Advance(1)
check(#out == 1 and #held == 1, "Ada's own change waits for that piece, or the two would mix")
table.remove(held, 1).done()
M.Advance(0.5)
check(out[2] == "E|-", "and goes before the rest of the catch-up (" .. table.concat(out, " ") .. ")")
-- another copy sends the rest meanwhile
local rest = {}
for i = 1, #B.log do rest[i] = copyOf(B.log[i]) end
send(CORA, "f1", unpack(rest))
local again = 0
for _ = 1, 60 do through(); M.Advance(1) end
for i = 3, #out do if out[i] == "E|f1" then again = again + 1 end end
check(again == 1, "the part it cut short goes again, and what another copy has sent since doesn't (" .. table.concat(out, " ") .. ")")
CTL.SendAddonMessage = realSend
M.Advance(60)

-- ---------------------------------------------------------------- parts of ten
M.sent = {}
from("Finn Marlow", C.Pack("Q", "f2", 0, ""))
for _ = 1, 900 do M.Advance(0.1) end -- in the small steps the game takes
local parts, most = 0, 0
for _, m in ipairs(M.Messages("GUILD")) do
	local body = m:match("^E|f2|(.*)")
	if body then parts = parts + 1; most = math.max(most, #(C.UnpackEntries(body) or {})) end
end
check(parts == 5 and most == 10, "47 changes go in parts of at most ten (" .. parts .. ", " .. most .. ")")

-- ---------------------------------------------------------------- left out stays out
local t = M.now - 30
local note = { k = "note", pid = E.PlayerOfChar(G, EVE), note = "late often", rec = CORA, t = t, s = 5, id = CORA .. "@" .. t .. ".5" }
note.h = C.Fingerprint(note)
send(EVE, "-", note)
check(G.unverified[note.id] ~= nil, "an entry a raider's copy passes on waits for an officer")
Sync.Confirm(false)
send(EVE, "-", note)
check(not G.unverified[note.id] and not G.byId[note.id], "left out, it doesn't come back from the next raider's copy")
send(CORA, "-", note)
check(G.byId[note.id] ~= nil, "from an officer's copy it's taken after all")

-- ---------------------------------------------------------------- an older change is missing
M.Advance(60)
local X = guild(G.log)
local lost = X.log[20]
G.log = guild(G.log).log
table.remove(G.log, 20)
E.Rebuild(G, M.now)
local later = assert(E.SetNote(X, ctx(GM, 0), E.PlayerOfChar(X, EVE), "new"))
send(GM, "-", later)
hello(GM, X); hello(CORA, X)
M.sent = {}
check(Sync.Standing() ~= "inStep", "one older change missing: the footer doesn't say Up to date")
local all
for _ = 1, 200 do
	M.Advance(1)
	for _, m in ipairs(M.Messages("GUILD")) do
		local p = m:match("^Q|") and select(2, C.Unpack(m))
		if p and tonumber(p[3]) == 0 then all = true; send(CORA, p[2], lost) end
	end
	M.sent = {}
	if all then break end
end
check(all and G.byId[lost.id] ~= nil, "it asks for everything by itself within minutes, and has it")
hello(GM, X)
check(Sync.Standing() == "inStep", "then it's up to date")

-- ---------------------------------------------------------------- the guild list
M.rosterAsked = nil
M.Fire("GUILD_ROSTER_UPDATE", true)
M.Advance(61)
check(M.rosterAsked == true, "when the game says the guild list has news, Ada's copy asks for it within a minute")
local peers = 0
for _ in pairs(Sync.heard) do peers = peers + 1 end
M.Fire("PLAYER_GUILD_UPDATE", "nameplate3")
local after = 0
for _ in pairs(Sync.heard) do after = after + 1 end
check(peers > 0 and after == peers, "someone else in sight changing guild changes nothing here")

-- ---------------------------------------------------------------- an erase while a call for bids is open
M.Item(15210, "Raider Shortsword", 2, 2, 7, "INVTYPE_WEAPON")
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Eve", "Stone", "DRUID" } }, false)
M.Fire("GROUP_ROSTER_UPDATE")
local raid = assert(ns.Record("StartRaid", cs.set.id, nil)).raid
M.Advance(1)
assert(ns.Record("AddLoot", raid, { name = "Onyxia" }, { { id = 15210, n = 1, q = 2, name = "Raider Shortsword" } }))
local call = Sync.StartCall()
M.Advance(1)
check(call and Sync.call and Sync.call.open, "Ada has called for bids")
local Y = guild(G.log)
M.Advance(-200) -- the guild erased everything a while ago, and Ada's copy missed it
local ask = assert(E.AskStartOver(Y, ctx(GM, 0), ns.guildName))
assert(E.SignAsk(Y, ctx(CORA, 1), ask.id))
local so = assert(E.SignAsk(Y, ctx(DAIN, 1), ask.id))
M.Advance(200)
M.printed = {}
send(CORA, "-", so)
hello(CORA, Y)
check(G.held[so.id] ~= nil and not G.byId[so.id] and Sync.call and Sync.call.open, "the guild's erase waits: the call goes on")
Sync.Close("now")
M.Advance(Sync.AWARD_WAIT + 30)
hello(CORA, Y)
M.Advance(5)
check(G.byId[so.id] ~= nil, "a few minutes after the call, it's done")
check(printed("and you hadn't gotten the update") and printed("The Raid you were running used the old Lists"), "and Ada reads in chat what happened to the Lists and the Raid")

-- ---------------------------------------------------------------- another guild
hello(CORA, Y)
local n = 0
for _ in pairs(Sync.copies) do n = n + 1 end
M.guild = "Another Guild"
M.Fire("PLAYER_GUILD_UPDATE", "player")
local m = 0
for _ in pairs(Sync.copies) do m = m + 1 end
for _ in pairs(Sync.heard) do m = m + 1 end
check(n > 0 and m == 0 and next(ns.roster) == nil, "in another guild, nothing is left of the last one's copies and officers (" .. n .. ", " .. m .. ")")

check(#M.errors == 0, "no errors caught at the end")
for _, e in ipairs(M.errors) do print("error: " .. tostring(e)) end
