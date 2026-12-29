-- The self-audit's sync, call and loot findings (A4, A6, B1 to B12, decision 98), each with what it does now. Ada is
-- an officer; Bram is another; Kael was one and is a Raider now; Cora and Dain are Raiders. Other copies are built
-- in the same mock and their messages handed to Ada's CrownFall as the game would. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Kael", "Dusk", "PRIEST" }, { "Eve", "Stone-Forever", "DRUID" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync, Raid = ns.Engine, ns.Codec, ns.Sync, ns.Raid
local G = ns.Guild()
check(ns.AmOfficer(), "Ada is an officer")
check(ns.IsOfficer("Bram Oakhart") == true and ns.IsOfficer("Kael Dusk") == false, "Bram is an officer, Kael isn't any more")

local function from(sender, text, channel)
	Sync:OnComm("CrownFall", text, channel or "GUILD", sender)
end
local function entries(sender, list, rid) from(sender, "E|" .. (rid or "-") .. "|" .. C.PackEntries(list)) end
local function sentNow(letter)
	local out = {}
	for _, m in ipairs(M.Messages()) do if m:sub(1, 2) == letter .. "|" then out[#out + 1] = m end end
	return out
end
local function ctxOf(name) return { me = name, now = M.now, anchor = G.anchor } end
-- another copy of the guild's data, with everything Ada's has
local function copyOf()
	local X = E.NewGuild()
	X.anchor = G.anchor
	E.Rebuild(X, M.now)
	for _, e in ipairs(G.log) do E.Add(X, E.Copy(e), M.now) end
	return X
end

-- ---------------------------------------------------------------- B12: names with the realm on the end
check(ns.roster[E.Key("Eve Stone")] ~= nil, "a roster name with the realm on the end is read without it")
check(ns.StripRealm("Bram-Oakhart-Forever") == "Bram-Oakhart" and ns.StripRealm("Bram-Oakhart-Elsewhere") == "Bram-Oakhart-Elsewhere",
	"this realm's name comes off; another realm's stays")
from("Bram-Oakhart-Forever", C.Pack("H", "0.1.0-beta4", 0, 0, "abcdefabcdef", ""))
check(Sync.copies[E.Key("Bram Oakhart")] ~= nil, "a hello from Bram-Oakhart-Forever counts as Bram's, an officer's")

-- ---------------------------------------------------------------- A6: a damaged entry in the saved data
do
	local key = ns.GuildKey()
	local saved = ns.db.guilds[key]
	local n = #saved.log
	saved.log[#saved.log + 1] = { id = "Ada Brightwater@1.1", k = "move", t = "yesterday", rec = "Ada Brightwater" }
	saved.held["bad"] = { id = "other", k = "move", t = 1, rec = "x" }
	ns.ResetCache()
	M.printed = {}
	local G2 = ns.Guild()
	check(G2 and #G2.log == n, "the rest of the guild's data loads")
	check(#G2.setAside == 1 and G2.setAside[1].why == "time", "the damaged entry is kept aside, with why")
	check(next(G2.held) == nil, "a damaged held entry is dropped")
	M.Advance(11)
	local said = false
	for _, p in ipairs(M.printed) do if p:find("CrownFall skipped a damaged entry in your save file", 1, true) then said = true end end
	check(said, "and CrownFall says so in chat")
	G = G2
end

-- ---------------------------------------------------------------- decision 98 (A4, B3), the officers' check, B1
-- Ada and Bram are the only officers, so Ada (the guild master) sets Sign-offs needed to 1: an entry Kael made counts
-- once that many officers' copies say so (decision 123)
assert(ns.Record("ChangeSetting", "signoffs", 1))
check(E.Need(G) == 1, "two officers: Sign-offs needed is 1")
-- Kael ran a night while still an officer. Cora's copy (a Raider's) passes on his old entry: it waits.
local sid = assert(ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil,
	{ { name = "Bram Oakhart", class = "WARRIOR" }, { name = "Cora Vell", class = "MAGE" }, { name = "Dain Holt", class = "ROGUE" },
	  { name = "Ada Brightwater", class = "PALADIN" } }, "paste")).set.id
local wlid = E.ListByName(G, sid, "Weapon") or G.listSets[sid].lists[1]
M.Advance(60)
local KG = copyOf()
local function pidIn(X, n) return E.PlayerOfChar(X, n) end
-- a change that always moves someone: the second on the Weapon List goes up one
local function nudge(X, who, note) return assert(E.Move(X, ctxOf(who), wlid, X.lists[wlid].order[2], -1, note)) end
local old = nudge(KG, "Kael Dusk", "his last change")
M.sent = {}
entries("Cora-Vell", { E.Copy(old) }, "r1")
check(G.waiting[old.id] ~= nil and not G.byId[old.id], "an old entry by someone who's no longer an officer waits")
M.Advance(6)
local asks = sentNow("Y")
check(#asks == 1 and asks[1]:find(old.h:sub(1, 12), 1, true), "and Ada's copy asks the officers' copies about it")
-- Bram's copy has it: his answer vouches, and it joins the Log
from("Bram-Oakhart", C.Pack("O", old.h:sub(1, 12)))
check(G.byId[old.id] ~= nil and not G.waiting[old.id], "an officer's copy says it has it: taken")

-- the same, vouched by a later officer entry instead, arriving newest first through a Raider's copy (B1)
M.Advance(60)
KG = copyOf()
local old2 = nudge(KG, "Kael Dusk", "another old change")
M.Advance(10)
local after1 = nudge(KG, "Bram Oakhart", "Bram's change after")
M.Advance(10)
local after2 = nudge(KG, "Bram Oakhart", "and another")
-- Bram's hello names his newest; Cora's copy then passes on all three, newest first
from("Bram-Oakhart", C.Pack("H", "0.1.0-beta4", #KG.log, after2.t, table.concat(E.Heads(KG, 8), ","), ""))
entries("Cora-Vell", { E.Copy(after2), E.Copy(after1), E.Copy(old2) }, "r2")
check(G.byId[after2.id] and G.byId[after1.id] and G.byId[old2.id], "all three settle, the old one too (vouched for by Bram's after it)")
local function order(X) local t = {} for i, p in ipairs(X.lists[wlid].order) do t[i] = E.PlayerName(X, p) end return table.concat(t, ", ") end
check(order(G) == order(KG), "and the Lists agree: " .. order(G))

-- one nothing vouches for (made up in Kael's name since he lost the rank) never joins
M.Advance(10)
local fake = nudge(KG, "Kael Dusk", "made up")
entries("Kael-Dusk", { E.Copy(fake) })
M.Advance(40)
check(not G.byId[fake.id] and G.waiting[fake.id], "an entry nothing vouches for waits, and isn't applied")
check(#Sync.Unverified() == 0, "nor offered to officers to take (decision 98: still refused)")

-- the roster can't say yet: checked later, not refused; when the roster arrives, it settles
ns.roster[E.Key("Bram Oakhart")] = nil
M.Advance(10)
KG = copyOf()
local b3 = nudge(KG, "Bram Oakhart", "while the roster's out")
entries("Bram-Oakhart", { E.Copy(b3) })
check(G.unverified[b3.id] ~= nil, "Bram's entry, with Bram missing from the roster: to check")
ns.ReadRoster()
check(G.byId[b3.id] ~= nil and not G.unverified[b3.id], "the roster arrives: it's taken")

-- an officer's copy answers another's ask, and stands down when another officer answers first
M.sent = {}
from("Cora-Vell", C.Pack("Y", b3.h:sub(1, 12) .. ",ffffffffffff"))
M.Advance(2.5)
local said = sentNow("O")
check(#said == 1 and said[1] == "O|" .. b3.h:sub(1, 12), "Ada's copy says it has the one it has: " .. tostring(said[1]))
M.sent = {}
from("Cora-Vell", C.Pack("Y", b3.h:sub(1, 12)))
from("Bram-Oakhart", C.Pack("O", b3.h:sub(1, 12)))
M.Advance(2.5)
check(#sentNow("O") == 0, "Bram answered first: Ada's copy stays quiet")
-- an answer from a Raider vouches for nothing
M.Advance(10)
KG = copyOf()
local b4 = nudge(KG, "Bram Oakhart", "carried")
entries("Cora-Vell", { E.Copy(b4) })
check(G.unverified[b4.id] ~= nil, "Bram's entry passed on by Cora, not vouched for: to check")
from("Cora-Vell", C.Pack("O", b4.h:sub(1, 12)))
check(not G.byId[b4.id], "Cora saying it's fine isn't a vouch")
Sync.Confirm(true)
check(G.byId[b4.id] ~= nil, "Ada takes it: in the Log")

-- ---------------------------------------------------------------- B2, B5: catch-up
-- a copy away a week: one new entry arrives first, and needs earlier ones. It fetches those by id and asks for
-- everything since it was last here, not a day before the new entry.
do
	local BG = copyOf()
	local here = G.log[#G.log].t
	Sync.floorT = here
	M.Advance(7 * 86400)
	local week = {}
	for i = 1, 3 do
		M.Advance(3600)
		week[i] = nudge(BG, "Bram Oakhart", "away " .. i)
	end
	M.Advance(60)
	Sync.requested = nil
	M.sent = {}
	entries("Bram-Oakhart", { E.Copy(week[3]) })
	check(G.held[week[3].id] ~= nil, "the new entry waits for the one before it")
	M.Advance(1)
	local fetch, q = sentNow("R"), sentNow("Q")
	check(#fetch == 1 and fetch[1]:find(week[2].id, 1, true), "its previous entry is fetched by id")
	local since = q[1] and tonumber(C.Unpack(q[1]) and select(2, C.Unpack(q[1]))[3])
	check(since and since <= here - 86400 + 1, "and the catch-up asks from a day before Ada's copy was last here: " .. tostring(since))
	check(q[1] and q[1]:find(week[3].h:sub(1, 8), 1, true), "naming the held entry as one it has (no copy sends it again)")
	-- Bram's copy answers with the week; it all settles
	local rid = select(2, C.Unpack(q[1]))[2]
	entries("Bram-Oakhart", { E.Copy(week[1]), E.Copy(week[2]) }, rid)
	check(G.byId[week[1].id] and G.byId[week[2].id] and G.byId[week[3].id] and next(G.held) == nil, "the week is in, and nothing waits")
	check(Sync.status == "idle", "catch-up is done")
end

-- answering: an officer's copy claims the answer first; a copy that hears a claim stands down. Each ask comes from
-- a different raider: a copy takes one ask from a person in 25 seconds (decision 156)
do
	M.sent = {}
	from("Cora-Vell", C.Pack("Q", "q1", G.log[#G.log].t - 10, ""))
	M.Advance(1.6)
	check(#sentNow("S") == 1 and sentNow("S")[1] == "S|q1", "Ada's copy claims the answer within a second and a half")
	M.Advance(1)
	check(#sentNow("E") >= 1, "then sends it")
	M.sent = {}
	from("Dain-Holt", C.Pack("Q", "q2", G.log[#G.log].t - 10, ""))
	from("Bram-Oakhart", C.Pack("S", "q2"))
	M.Advance(5)
	check(#sentNow("S") == 0 and #sentNow("E") == 0, "Bram claimed it first: Ada's copy stays quiet")
	-- both claim at once: the name first in order answers
	-- (step until Ada's claim goes out, then the other claim arrives inside her short wait)
	local function untilClaim() for _ = 1, 40 do if #sentNow("S") > 0 then return true end M.Advance(0.05) end end
	M.sent = {}
	from("Kael-Dusk", C.Pack("Q", "q3", G.log[#G.log].t - 10, ""))
	check(untilClaim(), "Ada claims q3")
	from("Bram-Oakhart", C.Pack("S", "q3"))
	M.Advance(1)
	check(#sentNow("E") >= 1, "Ada and Bram both claimed: Ada answers (first in order)")
	M.sent = {}
	from("Eve-Stone", C.Pack("Q", "q4", G.log[#G.log].t - 10, ""))
	check(untilClaim(), "Ada claims q4")
	from("Aaron-Pike", C.Pack("S", "q4"))
	M.Advance(1)
	check(#sentNow("E") >= 1, "Aaron isn't an officer: Ada, who is, answers all the same (decision 196)")
	M.Advance(26)
	M.sent = {}
	from("Eve-Stone", C.Pack("Q", "q5", G.log[#G.log].t - 10, ""))
	check(untilClaim(), "Ada claims q5")
	M.roster[#M.roster + 1] = { name = "Aaron Pike", class = "MAGE", rank = 1 }
	M.Fire("GUILD_ROSTER_UPDATE")
	from("Aaron-Pike", C.Pack("S", "q5"))
	M.Advance(1)
	check(#sentNow("E") == 0, "Aaron is an officer now, and before Ada in order: Ada stands down")
	-- a fetch by id is answered the same way
	M.sent = {}
	local want = G.log[#G.log - 1]
	from("Cora-Vell", C.Pack("R", "f1", want.id))
	M.Advance(3)
	local got = sentNow("E")
	check(#got == 1 and got[1]:find("^E|f1|"), "a fetch by id is answered")
	local list = got[1] and C.UnpackEntries(got[1]:match("^E|[^|]*|(.*)$"))
	check(list and #list == 1 and list[1].id == want.id, "with just that entry")
end

-- ---------------------------------------------------------------- B4: the game refuses a message
do
	M.sent, M.refused = {}, {}
	M.refuse = 11
	ns.Record("ChangeSetting", "flagAt", 5)
	check(#M.refused >= 1 and #sentNow("E") == 0, "the game refused the entry")
	check(Sync.Waiting() >= 1, "it waits to be sent again")
	M.refuse = nil
	M.Advance(6)
	check(#sentNow("E") == 1 and Sync.Waiting() == 0, "and goes out on the next try")
	M.refuse = 11
	M.sent = {}
	ns.Record("ChangeSetting", "flagAt", 6)
	M.Advance(20)
	check(#sentNow("E") == 0 and Sync.Waiting() == 0, "refused three times, it's given up (no endless retries)")
	M.refuse = nil
end

-- ---------------------------------------------------------------- calls: B7, B9, B10, B4
-- Bram runs the night. Dain is Present but outside the group: he's asked by whisper.
local link = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
local bc = ctxOf("Bram Oakhart")
local rid = assert(E.StartRaid(G, bc, sid, { id = 36, name = "The Deadmines" })).raid
local st = {}
for pid in pairs(G.listSets[sid].members) do st[pid] = "P" end
E.SetStatus(G, bc, rid, st)
E.AddLoot(G, bc, rid, { name = "Edwin VanCleef" }, { { id = 5191, name = "Cruel Barb", q = 3, class = 2, sub = 7, loc = "INVTYPE_WEAPON" } })
ns.Signal("Entry", nil, false)
local dain, cora = E.PlayerOfChar(G, "Dain Holt"), E.PlayerOfChar(G, "Cora Vell")
local listName = G.lists[wlid].name
from("Bram-Oakhart", C.Call("c1", rid, 5191, listName, 60) .. "|", "PARTY")
check(Sync.call and Sync.call.id == "c1" and CrownFallNeedOrPass:IsShown(), "Bram's call opens Ada's Need or Pass")
-- B7: Bram passes on Dain's whispered answer and the Need he pressed for Cora; only Bram's count
from("Bram-Oakhart", C.Pack("B", "c1", "Dain Holt", "N", "", ""), "PARTY")
from("Bram-Oakhart", C.Pack("P", "c1", cora, "1"), "PARTY")
from("Cora-Vell", C.Pack("B", "c1", "Dain Holt", "P", "", ""), "PARTY")
from("Cora-Vell", C.Pack("P", "c1", dain, "1"), "PARTY")
check(Sync.call.raw[E.Key("Dain Holt")] and Sync.call.raw[E.Key("Dain Holt")].a == "N", "Dain's whispered Need, passed on by Bram, is kept (Cora can't change it)")
check(Sync.call.pressed[cora] and not Sync.call.pressed[dain], "the Need Bram pressed for Cora is kept (Cora can't press one)")
-- Ada takes over: her copy carries the call on with both
M.Advance(1)
assert(ns.Record("TakeOver", rid))
M.Advance(0.5)
check(Sync.call.e ~= nil, "Ada's copy takes up the open call")
check(Sync.call.e.answers[dain] and Sync.call.e.answers[dain].a == "N", "with Dain's whispered Need")
check(Sync.call.e.pressed[cora], "and the Need Bram pressed for Cora")
check(#Sync.call.whispered == 1 and Sync.call.whispered[1] == "Dain-Holt", "Dain is the one asked by whisper")
-- as the Loot Master, a whispered answer is passed on to the group
M.sent = {}
M.group.party3 = { first = "Dain", last = "Holt", class = "ROGUE", guild = true }
from("Dain-Holt", C.Answer("c1", "P", nil, nil), "WHISPER")
M.group.party3 = nil
M.Advance(0.2)
local relayed = false
for _, m in ipairs(M.sent) do if m.channel == "PARTY" and m.text:find("^B|c1|Dain Holt|P") then relayed = true end end
check(relayed, "Dain's whispered change to Pass goes on to the group")
-- and a Need Ada presses goes to the group
M.sent = {}
Sync.PressNeed(cora)
check(not Sync.call.e.pressed[cora], "pressing again takes Cora's Need back")
local pressed = false
for _, m in ipairs(M.sent) do if m.text == "P|c1|" .. cora .. "|" then pressed = true end end
check(pressed, "and the group hears it")

-- B9: Ada answers; a fight pauses the call; afterwards her window doesn't come back
Sync.Answer("N")
M.Advance(0.3)
ns.Dialogs.NeedOrPass(false)
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
M.Advance(1)
check(Sync.call.paused, "a fight pauses the call")
M.sent = {}
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(2)
check(not Sync.call.paused, "the fight ends: the call goes on")
check(not CrownFallNeedOrPass:IsShown(), "Ada answered: her Need or Pass doesn't come back")
-- B10: the time left goes to the group and by whisper to Dain
local toDain, toGroup = false, false
for _, m in ipairs(M.sent) do
	if m.text:find("^U|c1|") then
		if m.channel == "WHISPER" and m.target == "Dain-Holt" then toDain = true end
		if m.channel == "PARTY" then toGroup = true end
	end
end
check(toGroup and toDain, "the time left goes to the group and to Dain")
M.sent = {}
Sync.Close("now")
local closed = false
for _, m in ipairs(M.sent) do if m.channel == "WHISPER" and m.target == "Dain-Holt" and m.text:find("^X|c1|") then closed = true end end
check(closed, "Dain hears the call close")

-- B4: the game refuses the next call: Couldn't reach, until it goes out, with the time left then
M.refuse, M.refused, M.sent = 11, {}, {}
local call = assert(Sync.StartCall())
M.Advance(0.3)
check(call.unreachable, "the call didn't go out: the people it asks show under Couldn't reach")
-- B9: Ada closes her own window; a fight comes and goes; it stays closed
CrownFallNeedOrPass.close:Click()
check(not CrownFallNeedOrPass:IsShown(), "Ada closes her Need or Pass")
M.refuse = nil
M.Advance(6)
local again
for _, m in ipairs(M.Messages("PARTY")) do if m:find("^C|" .. call.id) then again = m end end
check(again ~= nil and not call.unreachable, "the call goes out on the next try, and Couldn't reach clears")
local secs = again and tonumber(select(2, C.Unpack(again))[6])
check(secs and secs < 60 and secs > 40, "with the time left then: " .. tostring(secs))
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
M.Advance(1)
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(2)
check(not CrownFallNeedOrPass:IsShown(), "she closed it: it doesn't come back after the fight")
check(Sync.ShouldAsk(call) == false, "(she can still open it herself)")
ns.Dialogs.NeedOrPass(true)
check(CrownFallNeedOrPass:IsShown(), "Show Need or Pass opens it")
CrownFallNeedOrPass.close:Click()
Sync.StartCall(true)
M.Advance(0.3)
check(CrownFallNeedOrPass:IsShown(), "Call again asks once more, even after she closed it")
ns.Dialogs.NeedOrPass(false)
Sync.Close("now")
M.Advance(1)

-- ---------------------------------------------------------------- C8 (Sync side), C2 and C5 (fight gates in Core)
-- Ada resets the bids and then uses Award Without Suicide with no new call: the reset line goes
do
	local up = E.UpNow(G, rid)
	assert(Sync.StartCall())
	M.Advance(0.3)
	assert(Sync.ResetBids())
	check(Sync.lastReset and Sync.lastReset.key == up.key, "the reset is kept with its item's key")
	local z
	for _, m in ipairs(M.Messages("PARTY")) do if m:find("^Z|") then z = m end end
	check(z and z:find("|" .. up.key, 1, true), "and the raiders hear the key too")
	assert(ns.Record("AwardNoSuicide", rid, up.key, "Passed. Nobody needed it", nil, {}))
	M.Advance(0.3)
	check(Sync.lastReset == nil, "Award Without Suicide with no new call: the reset line goes")
	-- a raider's copy: Bram (now a raider here) reset, and his Award Without Suicide arrives later
	local key2 = assert(E.AddLoot(G, bc, rid, { name = "Edwin VanCleef" }, { { id = 5191, name = "Cruel Barb", q = 3, class = 2, sub = 7 } })).id .. "#1"
	Sync.call = { id = "z1", lm = "Bram Oakhart", raid = rid, item = 5191, raw = {}, acks = {} }
	from("Bram-Oakhart", C.Pack("Z", "z1", key2), "PARTY")
	check(Sync.call == nil and Sync.lastReset and Sync.lastReset.key == key2, "a raider's copy keeps the reset with its key")
	M.Advance(5)
	ns.Record("ChangeSetting", "flagAt", 4)
	check(Sync.lastReset ~= nil, "(an entry that isn't for it changes nothing)")
	E.AwardNoSuicide(G, bc, rid, key2, "Passed. Nobody needed it", nil, {})
	ns.Signal("Entry", nil, false)
	check(Sync.lastReset == nil, "its Award Without Suicide arrives: the reset line goes")
	-- in a fight, Core itself refuses to close a call or add imported entries
	M.loot = {}
	assert(E.AddLoot(G, ctxOf("Ada Brightwater"), rid, { name = "Edwin VanCleef" }, { { id = 5191, name = "Cruel Barb", q = 3, class = 2, sub = 7 } }))
	ns.Signal("Entry", nil, false)
	local c = assert(Sync.StartCall())
	M.Advance(0.3)
	M.combat = true
	M.Fire("PLAYER_REGEN_DISABLED")
	Sync.Close("now")
	check(c.open, "Close in a fight does nothing")
	check(ns.AddEntries({ E.Copy(G.log[#G.log]) }) == 0, "nor does adding imported entries")
	M.combat = false
	M.Fire("PLAYER_REGEN_ENABLED")
	M.Advance(2)
	Sync.Close("now")
	check(not c.open, "after the fight, Close works")
	ns.Dialogs.NeedOrPass(false)
	M.Advance(1)
end

-- ---------------------------------------------------------------- B6: loot (trash joins too: decision 104)
local function lootEntries() local n = 0 for _, e in ipairs(G.log) do if e.k == "loot" then n = n + 1 end end return n end
local function lastLoot(trash)
	for i = #G.log, 1, -1 do
		local e = G.log[i]
		if e.k == "loot" and (trash == nil or (type(e.boss) == "table" and e.boss.trash or false) == trash) then return e end
	end
end
local rollLink = {}
_G.GetLootRollItemLink = function(id) return rollLink[id] end
_G.GetLootRollItemInfo = function() return nil, "Cruel Barb", 1, 3 end
local boss = "Creature-0-1-36-1-639-0001"
local before = lootEntries()
M.Fire("ENCOUNTER_END", 1144, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639 } })
-- two Cruel Barbs on the boss, one on a trash mob looted with it; group loot gives each Barb a roll too
M.loot = { { link = link, name = "Cruel Barb", q = 3, guid = boss }, { link = link, name = "Cruel Barb", q = 3, guid = boss },
	{ link = link, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-100-0002" } }
M.Fire("LOOT_OPENED")
rollLink[1], rollLink[2], rollLink[3] = link, link, link
M.Fire("START_LOOT_ROLL", 1)
M.Fire("START_LOOT_ROLL", 2)
M.Fire("START_LOOT_ROLL", 3)
M.Fire("LOOT_OPENED")
M.Advance(3)
check(lootEntries() == before + 2, "one loot entry for the kill, one for the trash looted with it: " .. (lootEntries() - before))
check(lastLoot(false) and lastLoot(false).boss.name == "Edwin VanCleef" and #lastLoot(false).items == 2,
	"two Cruel Barbs on the boss: both kept, none counted twice")
check(lastLoot(true) and #lastLoot(true).items == 1, "the trash one joins as trash, its roll not counted again")
-- a kill that names no creatures: only its first corpse counts; a second corpse is trash
M.Advance(60)
M.Fire("ENCOUNTER_END", 1145, "Cookie", 1, 5, 1, nil)
-- (a Rare above the group's threshold gets a roll as its corpse is opened, as in the game)
M.loot = { { link = link, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-645-0003" } }
M.Fire("LOOT_OPENED")
rollLink[11], rollLink[12] = link, link
M.Fire("START_LOOT_ROLL", 11)
M.loot = { { link = link, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-101-0004" } }
M.Fire("LOOT_OPENED")
M.Fire("START_LOOT_ROLL", 12)
M.Advance(3)
check(lastLoot(false).boss.name == "Cookie" and #lastLoot(false).items == 1, "Cookie's own corpse: one item")
check(#lastLoot(true).items == 1 and lootEntries() == before + 4, "the second corpse isn't filed under Cookie: it's trash")
-- rolls count for the kill in the burst when its corpse is opened
M.Advance(60)
M.Fire("ENCOUNTER_END", 1146, "Mr. Smite", 1, 5, 1, nil)
rollLink[4], rollLink[5], rollLink[6] = link, link, link
M.Fire("START_LOOT_ROLL", 4)
M.Advance(1)
M.Fire("START_LOOT_ROLL", 5)
M.Advance(1.5)
check(lastLoot(false).boss.name == "Mr. Smite" and #lastLoot(false).items == 2, "two rolls when the corpse is opened: two items")
M.Advance(30)
M.Fire("START_LOOT_ROLL", 6)
M.Advance(3)
check(#lastLoot(false).items == 2 and lastLoot().boss.trash and lootEntries() == before + 6,
	"a roll half a minute later isn't Mr. Smite's: it joins as trash")
-- Mr. Smite's corpse opened after its rolls were recorded: what the rolls counted isn't added again
M.loot = { { link = link, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-646-0005" },
	{ link = link, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-646-0005" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
check(lootEntries() == before + 6, "the corpse its rolls came from adds nothing more")

-- ---------------------------------------------------------------- a held Reset names only what it changes (Settings)
do
	local was = G.pending
	G.pending = { { k = "setting", reset = true, vals = { topN = 3, answerTime = 60 }, was = { topN = 5 }, rec = "Bram Oakhart", t = M.now } }
	ns.Main.Open("settings", "guild")
	ns.Main.Render()
	local _, n = M.Texts(CrownFallMain):gsub("takes effect once no Raid is running", "")
	check(n == 1, "a held Reset shows one waiting line, for the one setting it changes: " .. n)
	G.pending = was
	ns.Main.Render()
end

-- ---------------------------------------------------------------- B8: the game won't say who's in the guild
local SECRET = {}
local was = _G.issecretvalue
_G.issecretvalue = function(v) return v == SECRET end
M.group.party1.guild = SECRET
M.group.party3 = { first = "Finn", last = "Rowe", class = "HUNTER", guild = SECRET }
local g = Raid.Group()
check(g[E.Key("Bram Oakhart")].guild == true, "on the guild roster: in the guild, whatever the game won't say")
check(g[E.Key("Finn Rowe")].guild == nil, "not on the roster and the game won't say: can't tell")
local n = #G.log
Raid.RollInGuests()
local rolled = false
for i = n + 1, #G.log do if G.log[i].k == "roll-in" then rolled = true end end
check(not rolled, "someone CrownFall can't place isn't rolled in as a Guest")
local listed = false
for _, m in ipairs(Raid.NotOnLists()) do if m.name == "Finn Rowe" then listed = true end end
check(listed, "they wait at the top of Attendance for an officer")
M.group.party3.guild = false
Raid.RollInGuests()
rolled = false
for i = n + 1, #G.log do if G.log[i].k == "roll-in" then rolled = true end end
check(rolled, "when the game says they're not in the guild, they're rolled in as a Guest")
_G.issecretvalue = was

return ns
