-- A copy that missed the guild's erase (decision 193, a player's report on CurseForge: "He got a previous list we
-- deleted"). It said hello, no officer's copy answered since the two began with different Logs, and its footer said "Up
-- to date" over the old Lists for good. Now the officers' copies say hello back, it fetches the erase, one officer's word
-- is enough whether or not they signed off (Shweep, 25 Dec: "Any officer with a copy confirming what happened is
-- enough"), and once it's erased it asks for what came since. With no such officer on, five raiders' copies are enough
-- (Shweep, 25 Dec: "If multiple raiders have a newer copy than an officer tho?", "5 raiders may be safer than 3"). It goes for every copy, the guild
-- master's on a second computer included.
-- Ada is a raider first, then an officer; Bram is the guild master, Cora, Dain and Kael are officers, the rest raiders.
-- Kael signs nothing. Other copies' messages are handed to Ada's CrownFall as the game would. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 2 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Dain", "Holt", "ROGUE", 1 }, { "Kael", "Dusk", "PRIEST", 1 }, { "Eve", "Stone", "DRUID", 2 },
	{ "Finn", "Marlow", "MAGE", 2 }, { "Gwen", "Ashby", "HUNTER", 2 }, { "Hugh", "Penrose", "WARLOCK", 2 },
	{ "Iris", "Colby", "ROGUE", 2 }, { "Jory", "Fenn", "SHAMAN", 2 } })
M.rank = 2
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local win = CrownFallMain
local function foot() ns.Main.SyncFoot(); return win.syncText.text or "" end
local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function send(sender, list, rid) from(sender, C.Pack("E", rid or "-") .. "|" .. C.PackEntries(list)) end
local function newestT(X) local last = X.log[#X.log]; return last and last.t or 0 end
-- what X's copy says in its hello, from sender (heads are an officer's); what Ada's sent before is forgotten
-- sf: the fingerprint of the Start over it began with (0.5.0, decision 196); "" for a copy before that
local function hello(sender, X, era, sf)
	M.sent = {}
	local start = E.StartOf(X)
	from(sender, C.Pack("H", ns.VERSION, #X.log, newestT(X), ns.IsOfficer(sender) and table.concat(E.Heads(X, 8), ",") or "", "",
		era or X.era and X.era.id or "", X.mine and X.mine[sender] or "", sf or start and start.h:sub(1, 12) or ""))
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

-- an erase only one raider's copy speaks for changes nothing
send("Eve Stone", { copyOf(so) }, "madeup")
hello("Eve Stone", B)
check(G.held[so.id] ~= nil and sets(G) == "Onyxia5", "an erase from a raider's copy waits, whatever its hello says")
check(foot():find("^Up to date as of"), "and the footer says nothing of it (" .. foot() .. ")")
G.held[so.id], G.from[so.id] = nil, nil

-- Kael's copy answers Ada's hello; Kael signed nothing
hello("Kael Dusk", B)
check(foot() == "Behind the officers' copies", "Kael's copy started over, Ada's didn't: hers is behind (" .. foot() .. ")")
check(Sync.CopyState(Sync.copies[E.Key("Kael Dusk")]) == "ahead", "and Kael's has more than hers")
M.Advance(61)
hello("Kael Dusk", B)
check(within(2, "^R|[^|]*|" .. so.id:gsub("%p", "%%%0")) ~= nil, "it asks for the erase")
send("Eve Stone", { copyOf(so) }, "fetched")
check(G.era and G.era.id == so.id and sets(G) == "", "one officer's word is enough, though Kael didn't sign: the old Lists are gone (" .. sets(G) .. ")")
local q = within(3, "^Q|")
check(q ~= nil and tonumber(q:match("^Q|[^|]*|(%d+)|")) == so.t, "and it asks for everything since the erase (" .. tostring(q) .. ")")
send("Dain Holt", { copyOf(B.log[2]) }, q and q:match("^Q|([^|]*)|") or "x")
send("Bram Oakhart", { copyOf(B.log[2]) }, "y")
M.Advance(10)
check(sets(G) == "Onyxia2", "the new Onyxia is here, the old one isn't (" .. sets(G) .. ")")
check(foot():find("^Up to date as of"), "and it's up to date (" .. foot() .. ")")
send("Eve Stone", { copyOf(before[1]) }, "z")
check(sets(G) == "Onyxia2", "the old one is turned away after that")

-- as it asked a moment ago, it waits its turn, then asks
M.Advance(60)
local so2 = startOver(B, "AskStartOver")
assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Second", nil, nil, names("Ada Brightwater"), "paste"))
check(Sync.AskNow() == true, "Ada presses the round arrow")
M.Advance(1)
send("Eve Stone", { copyOf(so2) }, "again")
check(G.era.id == so.id, "a second erase waits while no officer's copy speaks for it")
hello("Dain Holt", B)
check(G.era.id == so2.id, "and counts once one does")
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

-- ---------------------------------------------------------------- Trim the Log, the same way
assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Third", nil, nil, names("Ada Brightwater", "Eve Stone"), "paste"))
send("Bram Oakhart", { copyOf(B.log[2]) })
M.Advance(60)
local trim = startOver(B, "AskFreshStart")
check(trim.mode == "keep", "the officers' copies trim their Log")
send("Eve Stone", { copyOf(trim) }, "trim")
hello("Kael Dusk", B)
M.Advance(3)
check(G.era.id == trim.id and sets(G) == "Third2" and foot():find("^Up to date as of"), "a missed trim is made on one officer's word, with its Lists (" .. sets(G) .. ", " .. foot() .. ")")

-- ---------------------------------------------------------------- whose word a copy takes
-- a copy with the old List Set, judging the first erase as `me`, with the ranks today and whose hello named it
local function judge(me, ranks, vouch, log, alt)
	local X = E.NewGuild()
	X.log = E.Copy(log or before)
	E.Rebuild(X, M.now)
	if alt then X.charIndex[E.Key(alt[1])] = assert(X.charIndex[E.Key(alt[2])]) end
	X.eraVouch = { [so.id] = {} }
	for _, w in ipairs(vouch) do X.eraVouch[so.id][E.Key(w)] = so.h:sub(1, 12) end
	local function rankOf(n) return ranks[(E.Display(n) or ""):match("^%S+"):lower()] end
	local function isOfficer(n) local r = rankOf(n); return r ~= nil and r <= 1 end
	return (E.Judge(X, copyOf(so), "Eve Stone", isOfficer, M.now, isOfficer, rankOf, me))
end
local R = { ada = 2, bram = 0, cora = 1, dain = 1, kael = 1, eve = 2, finn = 2, gwen = 2, hugh = 2, iris = 2 }
check(judge("Ada Brightwater", R, {}) == "hold", "nobody's word: it waits")
check(judge("Ada Brightwater", R, { "Eve Stone" }) == "hold", "a raider's word: it waits")
check(judge("Ada Brightwater", R, { "Kael Dusk" }) == "apply", "any officer's: a raider's copy takes it")
check(judge("Kael Dusk", R, { "Cora Vell" }) == "apply", "and so does an officer's that missed it")
check(judge("Dain Holt", R, { "Kael Dusk" }) == "apply", "and that of an officer who signed off on another computer")
-- decision 197: who signed has left since. This copy knew Bram (he recorded in its Log), never Cora or Dain: one officer's
-- copy isn't enough, so it takes two, or five Players' with an officer's among them, or the guild master's
local left = { ada = 2, bram = nil, kael = 1, lena = 1, eve = 2, finn = 2, gwen = 2, hugh = 2, iris = 2 }
check(judge("Ada Brightwater", left, { "Kael Dusk" }) ~= "apply", "people this copy never knew as officers signed it: one officer's word waits")
check(judge("Ada Brightwater", left, { "Kael Dusk", "Lena Frost" }) == "apply", "two officers' is enough")
check(judge("Ada Brightwater", left, { "Kael Dusk", "Eve Stone", "Finn Marlow", "Gwen Ashby" }) ~= "apply", "an officer's and three raiders': it waits")
check(judge("Ada Brightwater", left, { "Kael Dusk", "Eve Stone", "Finn Marlow", "Gwen Ashby", "Hugh Penrose" }) == "apply", "an officer's and four raiders' is enough")
check(judge("Ada Brightwater", left, { "Eve Stone", "Finn Marlow", "Gwen Ashby", "Hugh Penrose", "Iris Colby" }) ~= "apply", "five raiders' with no officer: it waits")
check(judge("Ada Brightwater", { ada = 2, kael = 0, eve = 2 }, { "Kael Dusk" }) == "apply", "the guild master's own is enough")
-- they recorded something here once: known, though they've left the guild
local known = E.NewGuild()
known.anchor = G.anchor
known.log = E.Copy(before)
E.Rebuild(known, M.now)
for _, who in ipairs({ "Cora Vell", "Dain Holt" }) do assert(E.ChangeSetting(known, { me = who, now = before[#before].t + (who == "Cora Vell" and 5 or 9), rank = 1, anchor = G.anchor }, "answerTime", who == "Cora Vell" and 45 or 30)) end
check(judge("Ada Brightwater", left, { "Kael Dusk" }, known.log) == "apply", "everyone who signed recorded something here once: one officer is enough, though they've all left")
check(judge("Bram Oakhart", R, { "Kael Dusk" }) == "apply", "the guild master's on a second computer takes it too")
local four = { "Eve Stone", "Finn Marlow", "Gwen Ashby", "Hugh Penrose" }
local function and1(n) local r = E.Copy(four); r[5] = n; return r end
check(judge("Kael Dusk", R, four) == "hold", "four raiders' word: an officer's copy waits")
check(judge("Kael Dusk", R, and1("Iris Colby")) == "apply", "five raiders' word is enough when no officer has it")
check(judge("Kael Dusk", R, and1("Nora Quill")) == "hold", "someone who isn't in the guild doesn't count")
check(judge("Kael Dusk", R, and1("Iris Colby"), nil, { "Iris Colby", "Eve Stone" }) == "hold", "a raider's alt doesn't count again")

-- ---------------------------------------------------------------- Ada's copy answers one that missed it
local OLD = E.NewGuild()
OLD.log = E.Copy(before)
E.Rebuild(OLD, M.now)
M.Advance(60)
local HELLO = "^H|[^|]*|[^|]*|[^|]*|[^|]*||" .. trim.id:gsub("%p", "%%%0") .. "|"
hello("Eve Stone", OLD)
check(within(4.8, "^H|") == nil, "a raider's copy gives the officers' copies 5 seconds to answer")
check(within(6, HELLO) ~= nil, "then answers itself, as nobody has")
M.Advance(30)
hello("Eve Stone", OLD)
M.Advance(1)
hello("Kael Dusk", B)
check(within(12, "^H|") == nil, "it stays quiet once an officer's copy has answered")
M.Advance(30)
hello("Eve Stone", OLD)
M.Advance(1)
for _, who in ipairs({ "Finn Marlow", "Gwen Ashby", "Hugh Penrose", "Iris Colby", "Jory Fenn" }) do hello(who, B) end
check(within(12, "^H|") == nil, "or five raiders' copies have, so a full raid doesn't all talk at once")
M.Advance(30)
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

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught at the end")
