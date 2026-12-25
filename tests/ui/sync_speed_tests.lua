-- Sync speed and the governor (decision 156, Shweep, 9 Dec): a fresh copy says hello once the roster is read and asks
-- for everything at once; an officer's copy answers a copy that's behind within two seconds and a raider's stays quiet
-- once an officer's has; a copy that's behind asks within two seconds; a copy asks the others at most once in 30 seconds
-- and each copy takes one ask from a person in 25; the Loot Master's copy leaves catch-ups to the others; what waited
-- goes out as soon as a fight ends; a refused message waits 5 seconds; and the footer says how this copy stands.
-- Ada is an officer (later a raider); Bram is an officer; Cora, Dain, Kael and Eve are raiders. Other copies' messages
-- are handed to Ada's CrownFall as the game would. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Kael", "Dusk", "PRIEST" }, { "Eve", "Stone", "DRUID" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }

-- ---------------------------------------------------------------- a fresh copy at login
-- Started with the clock stopped right after the login events, then run a tenth of a second at a time
local _, ns = client.Start({ settle = 0 })
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local t0 = M.clock
local firstH, firstQ, askedAll
for _ = 1, 40 do
	M.Advance(0.1)
	for _, m in ipairs(M.Messages("GUILD")) do
		if not firstH and m:sub(1, 2) == "H|" then firstH = M.clock - t0 end
		if not firstQ and m:sub(1, 2) == "Q|" then firstQ, askedAll = M.clock - t0, m:match("^Q|[^|]*|0|") ~= nil end
	end
end
local G = ns.Guild()
check(G and #G.log == 0, "Ada's copy starts with nothing in its Log")
check(firstH and firstH <= 2, "a fresh copy says hello within 2 seconds of reading the roster (" .. tostring(firstH) .. ")")
check(firstQ and firstQ <= 2, "and asks for what it's missing without waiting for a hello back (" .. tostring(firstQ) .. ")")
check(askedAll, "everything, from the start")
M.Advance(30)

local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function newestT(X) local last = X.log[#X.log]; return last and last.t or 0 end
-- a hello from someone: their count, newest time and newest entries (an officer's), and "?" to ask every officer's
local function hello(sender, n, t, heads, ask)
	from(sender, C.Pack("H", ns.VERSION, n, t, heads or "", ask and "?" or "", "", ""))
end
-- a hello from a copy with exactly what Ada's has
local function inStep(sender, ask)
	hello(sender, #G.log, newestT(G), ns.IsOfficer(sender) and table.concat(E.Heads(G, 8), ",") or "", ask)
end
-- run the clock a tenth of a second at a time for up to secs; seconds until a GUILD message matching pat went, or nil
local function within(secs, pat)
	local start = M.clock
	for _ = 1, math.floor(secs * 10 + 0.5) do
		M.Advance(0.1)
		for _, m in ipairs(M.Messages("GUILD")) do if m:find(pat) then return M.clock - start end end
	end
	return nil
end
local function sentAny(pat)
	for _, m in ipairs(M.Messages("GUILD")) do if m:find(pat) then return true end end
	return false
end

-- Ada's copy gets something to share: a List Set
local sid = assert(ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil,
	{ { name = "Bram Oakhart", class = "WARRIOR" }, { name = "Cora Vell", class = "MAGE" }, { name = "Ada Brightwater", class = "PALADIN" } },
	"paste")).set.id
M.Advance(31)
check(#G.log > 0, "Ada's copy has entries now")

-- ---------------------------------------------------------------- an officer's copy answers a copy that's behind
M.sent = {}
hello("Cora-Vell", 0, 0)
local took = within(3, "^H|")
check(took and took <= 2.1, "Cora's copy has nothing: Ada's, an officer's, says hello within 2 seconds so it asks (" .. tostring(took) .. ")")
M.Advance(15)

-- ---------------------------------------------------------------- one ask from each person in 25 seconds: Check again
M.sent = {}
local coraAt = M.clock
inStep("Cora-Vell", true)
took = within(3, "^H|")
check(took and took <= 2.6, "someone presses the round arrow: Ada's copy says hello within 2.5 seconds (" .. tostring(took) .. ")")
M.Advance(3)
M.sent = {}
inStep("Cora-Vell", true)
check(not within(4, "^H|"), "Cora asks again a few seconds later: passed over")
inStep("Dain-Holt", true)
check(within(3, "^H|"), "Dain asks: answered")
M.Advance(coraAt + 24 - M.clock)
M.sent = {}
inStep("Cora-Vell", true)
check(not within(3, "^H|"), "Cora asks again 24 seconds after her first: passed over")
M.Advance(coraAt + 25 - M.clock)
M.sent = {}
inStep("Cora-Vell", true)
check(within(3, "^H|"), "Cora asks again 25 seconds after her first: answered")
M.Advance(10)

-- ---------------------------------------------------------------- one ask from each person in 25 seconds: catch-ups
M.sent = {}
coraAt = M.clock
from("Cora-Vell", C.Pack("Q", "cora1", 0, ""))
check(within(3, "^S|cora1"), "Cora's copy asks for everything: Ada's claims it")
M.Advance(2)
check(sentAny("^E|cora1|"), "and sends it")
M.sent = {}
from("Cora-Vell", C.Pack("Q", "cora2", 0, ""))
M.Advance(5)
check(not sentAny("|cora2"), "Cora's copy asks again within 25 seconds: passed over")
from("Dain-Holt", C.Pack("Q", "dain1", 0, ""))
check(within(3, "^S|dain1"), "Dain's copy asks: answered")
M.Advance(coraAt + 25 - M.clock)
M.sent = {}
from("Cora-Vell", C.Pack("Q", "cora3", 0, ""))
check(within(3, "^S|cora3"), "Cora's copy asks 25 seconds after its first: answered")
M.Advance(10)

-- ---------------------------------------------------------------- this copy asks at most once in 30 seconds
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local win = CrownFallMain
check(win.syncText and win.syncText.shown and win.syncBtn.shown, "the footer shows how Ada's copy stands, with a round arrow")
check(win.syncBtn:IsEnabled(), "the round arrow can be pressed")
M.sent = {}
local ok = Sync.AskNow()
M.Advance(1)
check(ok and sentAny("^H|.*|%?|") and sentAny("^Q|"), "asking now: a hello that asks every officer's copy, and a catch-up ask")
local ok2, wait = Sync.AskNow()
check(not ok2 and type(wait) == "number" and wait >= 28 and wait <= 30, "asking again a second later waits (" .. tostring(wait) .. " seconds)")
ns.Main.SyncFoot()
check(not win.syncBtn:IsEnabled(), "the round arrow is greyed until then")
M.printed = {}
SlashCmdList.CROWNFALL("sync")
local said = false
for _, p in ipairs(M.printed) do if p:find("You can ask again in %d+ seconds") then said = true end end
check(said, "/cf sync says when it can ask again")
M.sent = {}
M.Advance(10)
SlashCmdList.CROWNFALL("sync")
M.Advance(1)
check(not sentAny("^Q|"), "/cf sync 10 seconds later asks nothing")
M.Advance(20)
ns.Main.SyncFoot()
check(win.syncBtn:IsEnabled(), "30 seconds on, the round arrow can be pressed again")
M.Click(win.foot, "Ask now")
M.Advance(1)
check(sentAny("^Q|"), "and pressing it asks")
M.Advance(31)

-- ---------------------------------------------------------------- the footer, and a copy that's behind asks within two seconds
-- Bram's copy: Ada's and three changes more
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
for _, e in ipairs(G.log) do E.Add(BG, E.Copy(e), M.now) end
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local more = {}
for i, v in ipairs({ 90, 75, 105 }) do
	M.Advance(2)
	more[i] = assert(E.ChangeSetting(BG, bram(), "answerTime", v))
end
local function bramHello() hello("Bram-Oakhart", #BG.log, newestT(BG), table.concat(E.Heads(BG, 8), ",")) end
M.sent = {}
inStep("Bram-Oakhart")
M.Advance(0.2)
local foot = function() return win.syncText.text or "" end
check(foot():find("^Up to date as of %d"), "Bram's copy has all Ada's has: \"Up to date as of\" a time (" .. foot() .. ")")
bramHello()
ns.Main.SyncFoot()
check(foot() == "Behind the officers' copies", "Bram's copy has more: \"Behind the officers' copies\" (" .. foot() .. ")")
took = within(1.9, "^Q|")
check(took and took <= 1.9, "and Ada's copy asks within two seconds (" .. tostring(took) .. ")")
ns.Main.SyncFoot()
check(foot() == "Asking the other copies", "then \"Asking the other copies\" (" .. foot() .. ")")
local rid = Sync.myRequest
from("Bram-Oakhart", "E|" .. rid .. "|" .. C.PackEntries({ E.Copy(more[1]) }))
M.Advance(0.5)
check(foot() == string.format("Catching up: %d of %d changes", #G.log, #BG.log), "one comes in: \"Catching up: " .. #G.log .. " of " .. #BG.log .. " changes\" (" .. foot() .. ")")
from("Bram-Oakhart", "E|" .. rid .. "|" .. C.PackEntries({ E.Copy(more[2]), E.Copy(more[3]) }))
M.Advance(1.5)
check(#G.log == #BG.log, "the rest come in")
check(foot():find("^Up to date as of %d"), "all in: \"Up to date as of\" again (" .. foot() .. ")")
M.Advance(31)

-- ---------------------------------------------------------------- what waited goes out as soon as a fight ends
M.combat = true
M.sent = {}
Sync.Send("R|x|y", "GUILD")
M.Advance(2)
check(not sentAny("^R|x"), "in a fight, a message waits")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check(within(0.3, "^R|x"), "the fight ends: it goes within a fraction of a second")
M.combat = true
M.sent = {}
Sync.Send("R|x|y", "GUILD")
M.Advance(2)
M.combat = false
check(within(1.2, "^R|x"), "the fight ends with no word from the game: the check every second sends it")
-- a hello says how things are when it goes out, once, a few seconds apart from the other copies' (decision 198)
M.combat = true
M.sent = {}
for _ = 1, 8 do Sync.Hello(); M.Advance(1) end
check(not sentAny("^H|"), "in a fight, a hello waits")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check(within(5.5, "^H|"), "it goes within a few seconds of the fight's end")
M.sent = {}
M.Advance(10)
check(not sentAny("^H|"), "and only one, however many were due")

-- ---------------------------------------------------------------- a refused message waits 5 seconds
M.sent = {}
M.refuse = 11
Sync.Hello()
M.Advance(0.1)
check(#M.refused > 0, "the game refuses the hello")
M.refuse = nil
took = within(7, "^H|")
check(took and took >= 4.8 and took <= 6.2, "it goes again 5 seconds later, at the check after that, not the next second's (" .. tostring(took) .. ")")
M.Advance(31)

-- ---------------------------------------------------------------- a raider's copy stays quiet once an officer's has answered
M.roster[1].rank, M.rank = 2, 2
M.Fire("GUILD_ROSTER_UPDATE")
M.Advance(1)
check(not ns.AmOfficer(), "Ada is a raider now")
for _, e in ipairs(G.log) do if not BG.byId[e.id] then E.Add(BG, E.Copy(e), M.now) end end
M.sent = {}
hello("Kael-Dusk", 0, 0)
M.Advance(0.5)
bramHello()
M.Advance(11)
check(not sentAny("^H|"), "Kael's copy is behind and Bram's, an officer's, has said hello: Ada's stays quiet")
M.Advance(20)
M.sent = {}
hello("Eve-Stone", 0, 0)
check(not within(4.9, "^H|"), "no officer's copy answers Eve's: Ada's waits at least 5 seconds")
check(within(5.2, "^H|"), "then says hello itself")
M.Advance(31)

-- ---------------------------------------------------------------- the Loot Master's copy leaves catch-ups to the others
M.roster[1].rank, M.rank = 0, 0
M.Fire("GUILD_ROSTER_UPDATE")
M.Advance(1)
check(ns.AmOfficer(), "Ada is an officer again")
ns.Raid.Start(sid)
M.Advance(1)
check(ns.Raid.Mine(), "Ada runs a Raid")
M.sent = {}
from("Kael-Dusk", C.Pack("Q", "kael1", 0, ""))
check(not within(4.9, "^S|kael1"), "a catch-up ask during her Raid: Ada's copy leaves it for 5 seconds")
from("Bram-Oakhart", C.Pack("S", "kael1"))
M.Advance(10)
check(not sentAny("|kael1"), "Bram's copy took it: Ada's sends nothing")
M.sent = {}
from("Eve-Stone", C.Pack("Q", "eve1", 0, ""))
took = within(8, "^S|eve1")
check(took and took >= 4.9 and took <= 7.1, "nobody else answers Eve's: Ada's does, 5 to 7 seconds on (" .. tostring(took) .. ")")
M.Advance(2)
check(sentAny("^E|eve1|"), "and sends it")

check(#M.errors == 0, "no Lua errors (" .. tostring(M.errors[1]) .. ")")
