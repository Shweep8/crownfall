-- A copy that missed the guild's erase (decision 193, a player's report on CurseForge: "He got a previous list we
-- deleted"). It said hello, no officer's copy answered since the two began with different Logs, and its footer said "Up
-- to date" over the old Lists for good. Now the officers' copies (and whoever signed off) say hello back, it fetches the
-- erase, the footer names the officers it still waits to hear from, and once it's erased it asks for what came since.
-- Ada is a raider first, then an officer; Bram is the guild master, Cora and Dain are officers, Eve a raider. Other
-- copies' messages are handed to Ada's CrownFall as the game would. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 2 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Dain", "Holt", "ROGUE", 1 }, { "Eve", "Stone", "DRUID", 2 } })
M.rank = 2
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local win = CrownFallMain
local function foot() ns.Main.SyncFoot(); return win.syncText.text or "" end
local function tip() foot(); return win.syncHit.tipText or "" end
local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function send(sender, list, rid) from(sender, C.Pack("E", rid or "-") .. "|" .. C.PackEntries(list)) end
local function newestT(X) local last = X.log[#X.log]; return last and last.t or 0 end
-- what X's copy says in its hello, from sender (heads are an officer's); what Ada's sent before is forgotten
local function hello(sender, X, era)
	M.sent = {}
	from(sender, C.Pack("H", ns.VERSION, #X.log, newestT(X), ns.IsOfficer(sender) and table.concat(E.Heads(X, 8), ",") or "", "",
		era or X.era and X.era.id or "", X.mine and X.mine[sender] or ""))
end
-- the first message matching pat that has gone to the guild, or goes within secs, or nil; then all are forgotten
local function within(secs, pat)
	for _ = 0, math.floor(secs * 10 + 0.5) do
		for _, m in ipairs(M.Messages("GUILD")) do if m:find(pat) then M.sent = {}; return m end end
		M.Advance(0.1)
	end
	M.sent = {}
	return nil
end
local function ctx(who, rank) return { me = who, now = ns.Now(), rank = rank, anchor = G.anchor } end
local function names(...)
	local r = {}
	for _, n in ipairs({ ... }) do r[#r + 1] = { name = n, class = "MAGE" } end
	return r
end
local function sets(X)
	local r = {}
	for _, s in ipairs(E.SetsInOrder(X, true)) do local n = 0; for _ in pairs(s.members) do n = n + 1 end; r[#r + 1] = s.name .. n end
	return table.concat(r, " ")
end
-- the guild master asks, and two officers sign off, in the officers' copy
local function startOver(X, how)
	local ask = assert(E[how](X, ctx("Bram Oakhart", 0), ns.guildName))
	M.Advance(5)
	assert(E.SignAsk(X, ctx("Cora Vell", 1), ask.id))
	M.Advance(5)
	local so = assert(E.SignAsk(X, ctx("Dain Holt", 1), ask.id))
	M.Advance(5)
	return so
end
local function copyOf(e) return C.UnpackEntries(C.PackEntries({ e }))[1] end

-- ---------------------------------------------------------------- the old List Set, on every copy
local B = E.NewGuild() -- what the officers' copies hold
B.anchor = G.anchor
E.Rebuild(B, M.now)
assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Onyxia", nil, nil, names("Ada Brightwater", "Bram Oakhart", "Cora Vell", "Dain Holt", "Eve Stone"), "paste"))
send("Bram Oakhart", B.log)
hello("Bram Oakhart", B)
M.Advance(2)
check(sets(G) == "Onyxia5" and foot():find("^Up to date as of"), "Ada's copy has the first Onyxia, and is up to date (" .. sets(G) .. ", " .. foot() .. ")")

-- ---------------------------------------------------------------- erased while Ada was away, and made again
local before = E.Copy(B.log)
M.Advance(60)
local so = startOver(B, "AskStartOver")
check(so.k == "start-over" and #B.log == 1, "the officers' copies are erased")
assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Onyxia", nil, nil, names("Ada Brightwater", "Bram Oakhart"), "paste"))
M.Advance(60)

-- a made-up erase shows nothing: no officer's copy says it started over with it
send("Eve Stone", { copyOf(so) }, "madeup")
check(G.held[so.id] ~= nil, "an erase from a raider's copy waits")
check(foot():find("^Up to date as of"), "and the footer says nothing of it while no officer's copy does (" .. foot() .. ")")
G.held[so.id], G.from[so.id] = nil, nil

-- Bram's copy answers Ada's hello
hello("Bram Oakhart", B)
check(foot() == "Behind the officers' copies", "Bram's copy started over, Ada's didn't: hers is behind (" .. foot() .. ")")
check(Sync.CopyState(Sync.copies[E.Key("Bram Oakhart")]) == "ahead", "and Bram's has more than hers")
check(within(2, "^R|[^|]*|" .. so.id:gsub("%p", "%%%0")) ~= nil, "it asks for the erase")
send("Eve Stone", { copyOf(so) }, "fetched")
check(foot() == "Waiting for officers", "the erase is here and waits: the footer says so (" .. foot() .. ")")
check(tip() == "Your guild erased its Lists and history. Your copy may show the old ones until it hears from Cora Vell, Dain Holt. They don't all need to be online at once.",
	"and who it waits to hear from, not Bram, whose copy it heard (" .. tip() .. ")")
check(sets(G) == "Onyxia5", "nothing is erased on one officer's word")

-- Cora's copy next, then a new session
hello("Cora Vell", B)
check(tip() == "Your guild erased its Lists and history. Your copy may show the old ones until it hears from Dain Holt.", "Cora's heard: only Dain is left (" .. tip() .. ")")
for k in pairs(Sync.copies) do Sync.copies[k] = nil end
Sync.inStepAt, Sync.catching = nil, nil
check(foot() == "Waiting for officers" and tip():find("hears from Dain Holt%.$"), "the next session it still says so, before any officer is on (" .. foot() .. ")")
M.Advance(40)

-- Dain's: erased, and it asks for what the officers recorded since
hello("Dain Holt", B)
check(G.era and G.era.id == so.id and sets(G) == "", "all three heard: Ada's copy is erased (" .. sets(G) .. ")")
local q = within(3, "^Q|")
check(q ~= nil and tonumber(q:match("^Q|[^|]*|(%d+)|")) == so.t, "and asks for everything since the erase (" .. tostring(q) .. ")")
send("Dain Holt", { copyOf(B.log[2]) }, q and q:match("^Q|([^|]*)|") or "x")
send("Bram Oakhart", { copyOf(B.log[2]) }, "y")
M.Advance(10)
check(sets(G) == "Onyxia2", "the new Onyxia is here, the old one isn't (" .. sets(G) .. ")")
check(foot():find("^Up to date as of"), "and it's up to date (" .. foot() .. ")")
send("Eve Stone", { copyOf(before[1]) }, "z")
check(sets(G) == "Onyxia2", "the old one is turned away after that")

-- as it asked a moment ago, it waits its turn, then asks
local C2 = E.Copy(B)
E.Rebuild(C2, M.now)
M.Advance(60)
local so2 = startOver(B, "AskStartOver")
assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Second", nil, nil, names("Ada Brightwater"), "paste"))
check(Sync.AskNow() == true, "Ada presses the round arrow")
M.Advance(1)
send("Eve Stone", { copyOf(so2) }, "again")
for _, who in ipairs({ "Bram Oakhart", "Cora Vell", "Dain Holt" }) do hello(who, B) end
check(G.era.id == so2.id, "a second erase, missed as well")
q = within(35, "^Q|")
check(q ~= nil and tonumber(q:match("^Q|[^|]*|(%d+)|")) == so2.t, "it asks once it may ask again (" .. tostring(q) .. ")")
send("Bram Oakhart", { copyOf(B.log[2]) }, "w")
M.Advance(35)
check(sets(G) == "Second1" and foot():find("^Up to date as of"), "and has what came since (" .. sets(G) .. ", " .. foot() .. ")")

-- live, as the guild starts over: nobody has more, so no copy asks
M.Advance(60)
hello("Bram Oakhart", B)
M.Advance(5)
local ask = assert(E.AskStartOver(B, ctx("Bram Oakhart", 0), ns.guildName))
send("Bram Oakhart", { copyOf(ask) })
M.Advance(5)
send("Cora Vell", { copyOf(assert(E.SignAsk(B, ctx("Cora Vell", 1), ask.id))) })
M.Advance(5)
local live = assert(E.SignAsk(B, ctx("Dain Holt", 1), ask.id))
M.sent = {}
send("Dain Holt", { copyOf(live) })
check(G.era.id == live.id, "an erase that comes as it happens counts at once")
check(within(5, "^Q|") == nil, "and nobody has more yet, so Ada's copy asks for nothing")

-- ---------------------------------------------------------------- Trim the Log says it in its own words
assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Third", nil, nil, names("Ada Brightwater", "Eve Stone"), "paste"))
send("Bram Oakhart", { copyOf(B.log[2]) })
M.Advance(60)
local trim = startOver(B, "AskFreshStart")
check(trim.mode == "keep", "the officers' copies trim their Log")
hello("Bram Oakhart", B)
send("Eve Stone", { copyOf(trim) }, "trim")
check(foot() == "Waiting for officers" and tip() == "Your guild trimmed its Log. Your copy does the same once it hears from Cora Vell, Dain Holt. They don't all need to be online at once.",
	"a missed trim waits the same way (" .. tip() .. ")")
hello("Cora Vell", B)
hello("Dain Holt", B)
M.Advance(3)
check(G.era.id == trim.id and sets(G) == "Third2" and foot():find("^Up to date as of"), "then it's trimmed, with its Lists (" .. sets(G) .. ", " .. foot() .. ")")

-- ---------------------------------------------------------------- Ada's copy answers one that missed it
local OLD = E.NewGuild()
OLD.log = E.Copy(before)
E.Rebuild(OLD, M.now)
M.Advance(60)
local HELLO = "^H|[^|]*|[^|]*|[^|]*|[^|]*||" .. trim.id:gsub("%p", "%%%0") .. "|"
hello("Eve Stone", OLD)
check(within(5, "^H|") == nil, "a raider who signed nothing stays quiet, the officers' copies answer")
M.roster[1].rank, M.rank = 1, 1
M.Fire("GUILD_ROSTER_UPDATE")
M.Advance(40)
check(ns.AmOfficer(), "Ada is an officer now")
hello("Eve Stone", OLD)
check(within(3, HELLO) ~= nil, "Eve's copy is from before the trim: Ada's says hello within 3 seconds, naming it")
hello("Eve Stone", OLD)
check(within(5, "^H|") == nil, "once in 25 seconds for each person")
M.Advance(30)
hello("Eve Stone", OLD)
hello("Finn Marlow", OLD)
check(within(5, "^H|") ~= nil and within(5, "^H|") == nil, "two at once get one hello")
M.Advance(30)
hello("Eve Stone", E.NewGuild(), "")
check(within(3, HELLO) ~= nil, "a fresh copy, with nothing yet, is told too")
M.Advance(30)
hello("Cora Vell", OLD)
check(Sync.CopyState(Sync.copies[E.Key("Cora Vell")]) == "behind", "an officer's copy that missed it is behind Ada's, whatever its counts")
M.Advance(30)
hello("Eve Stone", OLD, "Bram Oakhart@" .. (trim.t + 500) .. ".90")
check(within(5, "^H|") == nil, "a copy that began later than Ada's isn't answered, so two copies never keep each other talking")
M.Advance(30)
hello("Eve Stone", B)
check(within(5, "^H|") == nil, "nor one that's in step")

-- someone who signed off and isn't an officer any more still answers: their word is one of those it waits for
M.roster[1].rank, M.rank = 2, 2
M.Fire("GUILD_ROSTER_UPDATE")
M.Advance(40)
local start = E.StartOf(G)
local real = start.rec
start.rec = "Ada Brightwater"
hello("Eve Stone", OLD)
check(not ns.AmOfficer() and within(3, HELLO) ~= nil, "a raider who signed off as an officer answers")
start.rec = real

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught at the end")
