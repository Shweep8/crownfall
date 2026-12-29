-- The sync audit's fixes (decision 194, Shweep, 25 Dec: "please do a full audit of syncing"): a copy that's behind keeps
-- asking when an answer is lost; no copy says it will answer from inside a fight, so a raid doesn't send the same answer
-- many times after it; the ask for everything isn't used up by one that never went out, and goes out when two copies each
-- lack an old entry of the other's; a long chain settles in a few rounds; the bids worked out from the Log aren't saved.
-- Ada is a raider; Bram is the guild master, Cora an officer, Eve and Finn raiders. Other copies' messages are handed to
-- Ada's CrownFall as the game would. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 2 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Eve", "Stone", "DRUID", 2 }, { "Finn", "Marlow", "MAGE", 2 } })
M.rank = 2
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function send(sender, list, rid) from(sender, C.Pack("E", rid or "-") .. "|" .. C.PackEntries(list)) end
local function hello(sender, X, n)
	local last = X.log[#X.log]
	from(sender, C.Pack("H", ns.VERSION, n or #X.log, last and last.t or 0, ns.IsOfficer(sender) and table.concat(E.Heads(X, 8), ",") or "", "",
		X.era and X.era.id or "", ns.IsOfficer(sender) and X.mine and X.mine[sender] or ""))
end
-- the times, in seconds from now, of the messages matching pat that go to the guild within secs
local function times(secs, pat)
	local r = {}
	M.sent = {}
	for s = 1, secs do
		M.Advance(1)
		for _, m in ipairs(M.Messages("GUILD")) do if m:find(pat) then r[#r + 1] = s end end
		M.sent = {}
	end
	return r
end
local function ctx(who, rank) return { me = who, now = ns.Now(), rank = rank, anchor = G.anchor } end
local function names(...)
	local r = {}
	for _, n in ipairs({ ... }) do r[#r + 1] = { name = n, class = "MAGE" } end
	return r
end
local function copyOf(e) return C.UnpackEntries(C.PackEntries({ e }))[1] end
local function copiesOf(X, a, b) local r = {}; for i = a, b or #X.log do r[#r + 1] = copyOf(X.log[i]) end; return r end

local B = E.NewGuild() -- what the officers' copies hold
B.anchor = G.anchor
E.Rebuild(B, M.now)
local cs = assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Onyxia", nil, nil, names("Ada Brightwater", "Bram Oakhart", "Cora Vell", "Eve Stone"), "paste"))
local lid = B.listSets[cs.set.id].lists[1]
local function move(n) M.Advance(30); return assert(E.Move(B, ctx("Bram Oakhart", 0), lid, B.lists[lid].order[2], -1, "move " .. n)) end
send("Bram Oakhart", copiesOf(B, 1))
hello("Bram Oakhart", B)
M.Advance(40)
check(#G.log == 1 and Sync.Standing() == "inStep", "Ada's copy is up to date")

-- ---------------------------------------------------------------- behind, and the answer is lost
move(1); move(2)
hello("Bram Oakhart", B)
local q = times(1500, "^Q|")
check(#q >= 5 and #q <= 7, "no answer comes: it asks again by itself, a few times in 25 minutes (" .. table.concat(q, ", ") .. ")")
-- (a few seconds apart from the other copies that heard the same hello, decision 198)
check(q[1] and q[1] <= 7 and q[2] and q[2] <= 90, "within seven seconds, then within a minute and a half")
local longer = true
for i = 4, #q do if q[i] - q[i - 1] < q[i - 1] - q[i - 2] then longer = false end end
check(longer, "then less and less often")
M.combat = true
check(#times(700, "^Q|") == 0 and Sync.Waiting() == 0, "never in a fight, and nothing piles up for after it")
M.combat = false
send("Bram Oakhart", copiesOf(B, 2), "late")
M.Advance(1)
check(#G.log == 3, "the changes come in")
check(#times(900, "^Q|") == 0, "and it stops asking")

-- what waits here for an officer's word has come in, so it isn't asked for again
move(3)
M.Advance(60)
send("Eve Stone", copiesOf(B, 4), "carried")
check(#G.log == 3 and #Sync.Unverified() == 1, "a change a raider's copy passed on waits for an officer's word")
hello("Eve Stone", B)
times(40, "^Q|")
check(#times(900, "^Q|") == 0, "it isn't asked for over and over")
hello("Bram Oakhart", B)
M.Advance(2)
check(#G.log == 4, "Bram's hello is their word for it")

-- ---------------------------------------------------------------- an answer due in a fight
local function ask(rid, who) from(who or "Finn Marlow", C.Pack("Q", rid, 0, "")) end
M.Advance(60)
M.sent = {}
M.combat = true
ask("f1")
M.Advance(20)
check(Sync.Waiting() == 0 and #M.Messages("GUILD") == 0, "someone logs in during the fight: Ada's copy doesn't say it will answer, and queues nothing")
send("Cora Vell", copiesOf(B, 1), "f1")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check(#times(30, "^E|f1") == 0, "another copy answered meanwhile: Ada's sends nothing after the fight")
M.combat = true
ask("f2", "Eve Stone")
M.Advance(20)
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.sent = {}
local claimAt, sentAt
for s = 1, 20 do
	M.Advance(0.5)
	for _, m in ipairs(M.Messages("GUILD")) do
		if m:find("^S|f2") then claimAt = claimAt or s end
		if m:find("^E|f2") then sentAt = sentAt or s end
	end
	M.sent = {}
end
check(claimAt and sentAt and claimAt < sentAt, "nobody else did: it says so after the fight, then answers")
-- a fight begins between the two
M.Advance(30)
ask("f3")
local claimed
for _ = 1, 100 do
	M.Advance(0.1)
	if Sync.answering.f3 == "claimed" then claimed = true; break end
end
check(claimed, "it says it will answer")
M.combat = true
M.Advance(10)
check(Sync.Waiting() == 0 and Sync.answering.f3 == "waiting", "a fight begins first: it waits again rather than queue the answer")
send("Cora Vell", copiesOf(B, 1), "f3")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check(#times(30, "^E|f3") == 0, "and leaves it to the copy that answered")

-- ---------------------------------------------------------------- an old gap
-- three days on: one old entry never came, and newer ones did
M.Advance(60)
local old = assert(E.ChangeSetting(B, ctx("Cora Vell", 1), "answerTime", 90))
M.Advance(3 * 86400)
move(4)
send("Bram Oakhart", copiesOf(B, #B.log), "new")
Sync.floorT = G.log[#G.log].t
check(G.byId[old.id] == nil and G.byId[B.log[#B.log].id] ~= nil, "Ada's copy has the newest change, and lacks one from three days ago")
Sync.requested, Sync.checked, Sync.wideAt = nil, nil, nil
local function since(secs)
	local r = {}
	M.sent = {}
	for _ = 1, secs do
		M.Advance(1)
		for _, m in ipairs(M.Messages("GUILD")) do local s = m:match("^Q|[^|]*|(%d+)|"); if s then r[#r + 1] = tonumber(s) end end
		M.sent = {}
	end
	return r
end
hello("Bram Oakhart", B)
local a = since(7)
hello("Cora Vell", B)
local b = since(5)
check(a[1] and a[1] > 0 and #b == 0, "it asks from the last day first; a second hello right after asks for nothing")
b = since(35)
check(#b == 1 and b[1] == 0, "once it may ask again it asks for everything, with no other hello (" .. table.concat(b, ", ") .. ")")
send("Cora Vell", copiesOf(B, 1), "all")
check(G.byId[old.id] ~= nil, "and the old one comes in")

-- two copies each lack an old entry of the other's: the same count, the same newest entry
local mine = E.Copy(B.log)
local A2 = E.NewGuild()
A2.anchor, A2.log = B.anchor, mine
E.Rebuild(A2, M.now)
local theirs = assert(E.ChangeSetting(B, ctx("Cora Vell", 1), "answerTime", 45))
local ours = assert(E.ChangeSetting(A2, ctx("Bram Oakhart", 0), "answerTime", 30))
send("Bram Oakhart", { copyOf(ours) }, "ours")
M.Advance(3 * 86400)
move(5)
send("Bram Oakhart", copiesOf(B, #B.log), "new2")
Sync.floorT = G.log[#G.log].t
check(#G.log == #B.log and G.byId[theirs.id] == nil and B.byId[ours.id] == nil, "as many entries on both, and the same newest one, yet each lacks one")
Sync.requested, Sync.checked, Sync.wideAt = nil, nil, nil
hello("Cora Vell", B)
b = since(45)
check(#b == 2 and b[2] == 0, "Ada's copy notices, asks from the last day, then for everything (" .. table.concat(b, ", ") .. ")")

-- ---------------------------------------------------------------- a long chain
local from1 = #B.log + 1
for i = 1, 60 do move("chain " .. i) end
send("Eve Stone", copiesOf(B, from1), "chain")
check(#Sync.Unverified() == 60, "sixty changes wait for Bram's word")
local judge, n = E.Judge, 0
E.Judge = function(...) n = n + 1; return judge(...) end
hello("Bram Oakhart", B)
E.Judge = judge
check(#Sync.Unverified() == 0 and G.byId[B.log[#B.log].id] ~= nil, "Bram's hello settles them all")
check(n <= 240, "in a few rounds (" .. n .. " looks for 60)")
check(table.concat(G.lists[lid].order, ",") == table.concat(B.lists[lid].order, ","), "and the List is Bram's")

-- ---------------------------------------------------------------- the saved file
check(type(G.needs) == "table", "the bids worked out from the Log are there")
M.Fire("PLAYER_LOGOUT")
local saved = 0
for _, X in pairs(CrownFallDB.guilds) do if X.needs ~= nil then saved = saved + 1 end end
check(saved == 0, "and aren't saved: loading works them out again")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught at the end")
