-- Decision 220 (0.7.0): raid teams for a raider. Cora, on the first team, gets the Log from Ada, the guild master:
-- CrownFall opens on Cora's own team's Lists, and Raid teams is there to read. Mock results: CrownFall against the mock
-- client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "MAGE", 3
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE", 3 }, { "Dain", "Holt", "ROGUE", 3 }, { "Esme", "Tarrow", "PRIEST", 3 } })
M.SetGroup({})
local _, ns = client.Start()
local E, C, D, Main, Raid, Sync = ns.Engine, ns.Codec, ns.Dialogs, ns.Main, ns.Raid, ns.Sync
local G = ns.Guild()
local function has(s, word) return (s or ""):find(word, 1, true) ~= nil end
local function plain(f) return (M.Texts(f):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function page() Main.Render(); M.Advance(0.2); return plain(CrownFallMain) end
-- Ada's copy, sent over the guild channel
local A = E.NewGuild(); A.anchor = G.anchor; E.Rebuild(A, M.now)
local function ada() M.now = M.now + 5; return { me = "Ada Brightwater", now = M.now, rank = 0, anchor = G.anchor, salt = M.now } end
local INST = { id = 9010, name = "Barrow Deeps" }
local function N(...) local r = {}; for i, n in ipairs({ ... }) do r[i] = { name = n } end; return r end
local all = N("Ada Brightwater", "Bram Oakhart", "Cora Vell", "Dain Holt", "Esme Tarrow")
local s1 = assert(E.CreateSet(A, ada(), "Barrow Deeps, team 1", INST, nil, all, "paste")).set.id
local s2 = assert(E.CreateSet(A, ada(), "Barrow Deeps, team 2", INST, nil, all, "paste")).set.id
local sent = 0
local function share()
	local list = {}
	for i = sent + 1, #A.log do list[#list + 1] = A.log[i] end
	sent = #A.log
	Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", "Ada-Brightwater"); M.Advance(3)
end
share()
check(G.listSets[s1] and G.listSets[s2], "Cora has both List Sets")

-- with no teams: whichever Raid's List Set comes first, as before
local function raid(sid)
	local r = assert(E.StartRaid(A, ada(), sid, INST)).raid
	M.now = M.now + 3600
	assert(E.EndRaid(A, ada(), r))
end
raid(s2); share()
M.instance = { name = "Barrow Deeps", type = "raid", id = 9010 }
local before = Raid.DefaultSet()
SlashCmdList.CROWNFALL("")
Main.Open("sets"); M.Advance(0.2)
check(#M.Find(CrownFallMain, "^Raid teams$", "Button") == 0, "with no teams, a raider sees no Raid teams button")

local t1 = assert(E.SaveTeam(A, ada(), nil, "Raid team 1", N("Ada Brightwater", "Cora Vell", "Dain Holt"), {})).team
local t2 = assert(E.SaveTeam(A, ada(), nil, "Raid team 2", N("Ada Brightwater", "Bram Oakhart", "Esme Tarrow"), {})).team
assert(E.AssignTeam(A, ada(), s1, t1)); assert(E.AssignTeam(A, ada(), s2, t2)); share()
check(G.teams[t1] and E.TeamOf(G, s2) == G.teams[t2], "the teams arrive like any change")
check(before == s2 and Raid.DefaultSet() == s1, "the second team raided last, and Cora still opens on their own team's Lists")
Main.sid = nil; Main.Open("lists"); M.Advance(0.2)
local text = page()
check(Main.sid == s1 and has(text, "Raid team 1") and not has(text, "Bram Oakhart"), "with only their team on them")
-- while a Raid runs, everyone's looking at that one
local run = assert(E.StartRaid(A, ada(), s2, INST)).raid
assert(E.SetStatus(A, ada(), run, { [A.charIndex[E.Key("Cora Vell")]] = "P", [A.charIndex[E.Key("Ada Brightwater")]] = "P" })); share()
M.SetGroup({ { "Cora", "Vell", "MAGE" }, { "Ada", "Brightwater", "PALADIN" } }, true)
M.Fire("GROUP_ROSTER_UPDATE"); M.Advance(1)
check(Raid.DefaultSet() == s2, "helping the other team out tonight, it's that Raid's Lists")
Main.sid = s2; Main.Open("lists"); M.Advance(0.2)
text = page()
check(has(text, "Cora Vell") and not has(text, "Dain Holt"), "Cora is on them for the night, Dain isn't")
check(has(text, "Where you stand") and not has(text, "Missed weeks in a row"), "with where they stand, and no missed weeks, since it isn't their team")
assert(E.EndRaid(A, ada(), run)); share()
M.SetGroup({}); M.Fire("GROUP_ROSTER_UPDATE"); M.Advance(1)

-- the pages, to read
Main.Open("sets"); M.Advance(0.2)
check(#M.Find(CrownFallMain, "^Raid team$", "Button") == 0 and #M.Find(CrownFallMain, "^Raid teams$", "Button") == 1, "a raider can't pick a team for a List Set, but can open Raid teams")
M.Click(CrownFallMain, "^Raid teams$"); M.Advance(0.2)
text = page()
check(has(text, "Ada Brightwater, Cora Vell, Dain Holt") and has(text, "3 Players. Used by Barrow Deeps, team 1."), "who's on each and where it's used")
check(#M.Find(CrownFallMain, "^Edit$", "Button") + #M.Find(CrownFallMain, "^Delete$", "Button") + #M.Find(CrownFallMain, "^New team$", "Button") == 0, "nothing to change")
Main.EditTeam(t1); M.Advance(0.2)
check(Main.tab == "teams" and #M.Find(CrownFallMain, "^Save team$", "Button") == 0, "the edit page isn't for raiders")
-- a List Set of their team in another raid, when there's none for this one
assert(E.AssignTeam(A, ada(), s1, nil)); assert(E.AssignTeam(A, ada(), s1, t2))
local s3 = assert(E.CreateSet(A, ada(), "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, all, "paste")).set.id
assert(E.AssignTeam(A, ada(), s3, t1)); share()
check(Raid.DefaultSet() == s3, "no List Set of theirs for this raid: their team's other one")

-- ---------------------------------------------------------------- they say Need in raid chat after the call closed
local run2 = assert(E.StartRaid(A, ada(), s3, { id = 249, name = "Onyxia's Lair" })).raid
assert(E.SetStatus(A, ada(), run2, { [A.charIndex[E.Key("Cora Vell")]] = "P", [A.charIndex[E.Key("Ada Brightwater")]] = "P" })); share()
M.SetGroup({ { "Cora", "Vell", "MAGE" }, { "Ada", "Brightwater", "PALADIN" } }, true)
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
M.Fire("GROUP_ROSTER_UPDATE"); M.Advance(1)
M.Item(5191, "Slender Wand", 4, 2, 19, "INVTYPE_RANGEDRIGHT")
local function from(t) Sync:OnComm("CrownFall", t, "RAID", "Ada-Brightwater"); M.Advance(1) end
from(C.Call("c1", run2, 5191, "Weapon", 30) .. "|")
check(CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown() and D.MyTag() == "waiting", "Ada calls an item and Cora is asked")
from("X|c1|time")
check(D.MyTag() == "late", "no answer in time")
local me = E.PlayerOfChar(G, "Cora Vell")
from("P|c1|" .. me .. "|1")
check(D.MyTag() == "counted", "Ada presses Need for them")
Main.sid = s3; Main.Open("lists"); M.Advance(0.2)
check(has(page(), "Counted as Need") and not has(page(), "You didn't answer in time"), "Cora's own window says it counted")
from("P|c1|" .. me .. "|")
check(D.MyTag() == "late", "taken back, it says so again")
-- pressed for them, then called again, and this time they Pass: their own answer is the one that counts
from("P|c1|" .. me .. "|1")
from(C.Call("c1", run2, 5191, "Weapon", 30) .. "|")
check(Sync.call.open and Sync.call.pressed[me], "called again, the Need pressed for them still stands")
from("A|c1|P||")
check(Sync.call.pressed[me], "someone else's answer doesn't touch it")
Sync.Answer("P"); M.Advance(0.5)
check(not Sync.call.pressed[me] and D.MyTag() == "pass", "Cora passes, and that's what counts on this copy too")
check(#M.errors == 0, "no errors: " .. tostring(M.errors[1]))
