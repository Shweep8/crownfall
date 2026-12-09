-- Decisions 157 and 158, a raider's seat: Cora in Bram's party, as in call_alert_tests. Settings warns ahead that a fight
-- pauses a call; when Bram's copy gives everyone 10 seconds after a fight, Cora's Need or Pass window, Up for bids and
-- the mini panel say so. Time left without the mark (plenty was left, or an older CrownFall sent it) says nothing.
-- Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "PALADIN", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync, Main = ns.Engine, ns.Codec, ns.Sync, ns.Main
local G = ns.Guild()
check(not ns.AmOfficer(), "Cora is a raider")

-- Bram's copy makes a List Set, starts a Raid with the party Present and adds a boss's loot; Cora's copy hears it all
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local names = {}
for _, n in ipairs({ { "Bram Oakhart", "WARRIOR" }, { "Ada Brightwater", "PALADIN" }, { "Cora Vell", "PALADIN" }, { "Dain Holt", "ROGUE" }, { "Esme Quill", "PRIEST" } }) do
	names[#names + 1] = { name = n[1], class = n[2] }
end
local set = E.CreateSet(BG, bram(), "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local start = E.StartRaid(BG, bram(), set.set.id, { id = 36, name = "The Deadmines" })
local st = {}
for pid in pairs(BG.listSets[set.set.id].members) do st[pid] = "P" end
E.SetStatus(BG, bram(), start.raid, st)
M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
E.AddLoot(BG, bram(), start.raid, { name = "Edwin VanCleef" }, { { id = 5191, name = "Cruel Barb", q = 3, class = 2, sub = 7, loc = "INVTYPE_WEAPON" } })
Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD", "Bram-Oakhart")
M.Advance(1)
check(#G.log == #BG.log, "Bram's entries arrived")
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local function shows(root, text) Main.Render(); return M.Texts(root):find(text, 1, true) ~= nil end
local function fromBram(text) Sync:OnComm("CrownFall", text, "PARTY", "Bram-Oakhart"); M.Advance(0.3) end
local LINE = "A fight paused this call with little time left, so everyone gets 10 seconds to answer now."

-- the heads-up: raiders read Settings, Guild too
Main.Open("settings", "guild")
M.Advance(0.2)
check(shows(CrownFallMain, "A fight during a call?"), "Settings, Guild warns a raider ahead: \"A fight during a call?\"")
Main.Open("lists")
M.Advance(0.2)

-- a call, a fight, and Bram's copy's time left with the mark: 10 seconds after a fight
fromBram(C.Call("c1", start.raid, 5191, "Weapon", 60) .. "|")
check(CrownFallNeedOrPass:IsShown() and not CrownFallNeedOrPass.fight:IsShown(), "the call: Need or Pass, no callout")
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
M.Advance(1)
check(not CrownFallNeedOrPass:IsShown(), "a fight hides it")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
fromBram("U|c1|10|1")
check(math.abs(Sync.Left() - 10) < 0.5, "the time left is 10 seconds")
check(CrownFallNeedOrPass:IsShown() and CrownFallNeedOrPass.fight:IsShown(), "Need or Pass comes back with the callout")
check(CrownFallNeedOrPass.fight.text.text == LINE, "\"" .. LINE .. "\"")
check(shows(CrownFallMain, LINE), "Up for bids in the main window says it too")
Main.Minimize()
M.Advance(0.3)
check(CrownFallMiniPanel:IsShown() and shows(CrownFallMiniPanel, LINE), "and the mini panel")
Main.Open("lists")
M.Advance(0.2)

-- time left with no mark (plenty was left, or an older CrownFall sent it): no callout
fromBram("U|c1|30|")
check(math.abs(Sync.Left() - 30) < 0.5 and not CrownFallNeedOrPass.fight:IsShown() and not shows(CrownFallMain, LINE),
	"time left with no mark: no callout")
fromBram("U|c1|10|1")
check(CrownFallNeedOrPass.fight:IsShown(), "marked again: the callout")
fromBram("U|c1|25")
check(not CrownFallNeedOrPass.fight:IsShown(), "time left as an older CrownFall sends it: no callout")
fromBram("U|c1|10|1")
-- a new call starts clean
fromBram(C.Call("c2", start.raid, 5191, "Weapon", 60) .. "|")
check(Sync.call.id == "c2" and not Sync.AfterFightLine() and not CrownFallNeedOrPass.fight:IsShown(), "a new call: no callout")
fromBram("U|c2|10|1")
M.Advance(11)
check(not Sync.AfterFightLine() and not shows(CrownFallMain, LINE), "time up: the callout goes")

-- ---------------------------------------------------------------- decision 158: held for raiders still in a fight
local HOLD = "Waiting for Ada Brightwater and Dain Holt, still in a fight. The countdown goes on once they're out."
fromBram(C.Call("c3", start.raid, 5191, "Weapon", 60) .. "|")
M.Advance(10)
fromBram("W|c3|2|Ada Brightwater,Dain Holt")
local held = Sync.Left()
M.Advance(8)
check(Sync.Left() == held, "Bram's copy holds the call: Cora's countdown holds too (" .. held .. ")")
check(CrownFallNeedOrPass:IsShown() and CrownFallNeedOrPass.fight.text.text == HOLD, "Need or Pass says who it waits for")
check(shows(CrownFallMain, HOLD), "so does Up for bids")
Main.Minimize()
M.Advance(0.3)
check(shows(CrownFallMiniPanel, HOLD), "and the mini panel")
Main.Open("lists")
M.Advance(0.2)
M.Advance(20)
check(Sync.Left() == held and Sync.call.open and not Sync.call.timeUp, "it waits for Bram's copy past the 4 seconds it waits after a fight")
fromBram("U|c3|45|")
M.Advance(1)
check(Sync.Left() < 45 and Sync.Left() > 43 and not CrownFallNeedOrPass.fight:IsShown(), "the time left comes: the countdown goes on, no callout")
fromBram("X|c3|now")

-- more than five waiting: five names and how many more
fromBram(C.Call("c4", start.raid, 5191, "Weapon", 60) .. "|")
fromBram("W|c4|7|Ada Brightwater,Dain Holt,Esme Quill,Kael Dusk,Eve Stone")
check(CrownFallNeedOrPass.fight.text.text:find("Waiting for Ada Brightwater, Dain Holt, Esme Quill, Kael Dusk, Eve Stone and 2 more, still in a fight.", 1, true),
	"seven waiting: five names and 2 more")
-- only the Loot Master's copy holds a call
fromBram("U|c4|30|")
Sync:OnComm("CrownFall", "W|c4|1|Ada Brightwater", "PARTY", "Dain-Holt")
M.Advance(0.3)
check(not Sync.call.held and not Sync.HoldLine(), "a hold from someone else's copy is ignored")
fromBram("X|c4|now")

-- Cora's own countdown ran out before Bram's copy said it holds: the call comes back
fromBram(C.Call("c5", start.raid, 5191, "Weapon", 15) .. "|")
M.Advance(16)
check(Sync.call.timeUp and not CrownFallNeedOrPass:IsShown(), "Cora's copy thinks time's up")
fromBram("W|c5|1|Dain Holt")
check(not Sync.call.timeUp and CrownFallNeedOrPass:IsShown() and CrownFallNeedOrPass.fight:IsShown(), "the hold brings Need or Pass back, saying who it waits for")
fromBram("U|c5|10|1")
check(math.abs(Sync.Left() - 10) < 0.5 and CrownFallNeedOrPass.fight.text.text == LINE, "then 10 seconds, with the after-fight callout")
fromBram("X|c5|now")

-- Bram's time left never comes: the countdown goes on by itself once the hold can't still be on
fromBram(C.Call("c6", start.raid, 5191, "Weapon", 60) .. "|")
fromBram("W|c6|1|Dain Holt")
M.Advance(20)
check(Sync.call.paused, "held 20 seconds in")
M.Advance(16)
check(not Sync.call.paused and not Sync.call.held and Sync.Left() > 0, "past 35 seconds with no word: it goes on by itself")
fromBram("X|c6|now")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no Lua errors (" .. #M.errors .. ")")
