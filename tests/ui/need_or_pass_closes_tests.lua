-- Decision 171 (Shweep, 9 Dec: "when you pass or need the pop up should go away", then "close at once"): pressing
-- Need or Pass puts the Need or Pass window away at once. Show Need or Pass, in the main window and the mini panel,
-- brings it back with the answer pressed, so a raider can switch while the call is open. A raider in a party of five,
-- as in call_alert_tests. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "PALADIN", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()

-- the Loot Master's copy, in the same mock: Bram makes a List Set, starts a Raid, marks the party Present, adds loot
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
M.sent = {}
ns.Sync:SendCommMessage("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD")
M.Advance(10)
local pieces = M.sent
M.sent = {}
for _, p in ipairs(pieces) do M.Fire("CHAT_MSG_ADDON", p.prefix, p.text, "GUILD", "Bram-Oakhart") end
M.Advance(1)
check(#G.log == #BG.log, "the Loot Master's entries arrived (" .. #G.log .. "/" .. #BG.log .. ")")

SlashCmdList.CROWNFALL("")
M.Advance(0.2)
ns.Sync:OnComm("CrownFall", C.Call("c1", start.raid, 5191, "Weapon", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
local np = CrownFallNeedOrPass
check(np:IsShown(), "a call brings the Need or Pass window")

local function sentAnswer(a)
	for _, s in ipairs(M.sent) do if s.text:find("^A|c1|" .. a) and s.channel == "PARTY" then return true end end
	return false
end
local function on(b, colors) return b.colors ~= nil and b.colors == colors end

-- Need: the answer goes, and the window goes with it
M.sent = {}
M.Click(np, "^Need$")
M.Advance(0.3)
check(sentAnswer("N"), "the Need went to the party")
check(ns.Dialogs.MyTag() == "need", "You said Need")
check(not np:IsShown(), "pressing Need puts the window away at once")
check(ns.Sync.call and ns.Sync.call.open, "the call itself is still open")

-- the main window and the mini panel offer it back
Main.Render()
M.Advance(0.1)
check(#M.Find(CrownFallMain, "^Show Need or Pass$", "Button") == 1, "the main window offers Show Need or Pass")
Main.Minimize()
M.Advance(0.2)
check(CrownFallMiniPanel:IsShown() and #M.Find(CrownFallMiniPanel, "^Show Need or Pass$", "Button") == 1, "and so does the mini panel")

-- shown again from the mini panel: Need is the pressed one, and Pass switches
M.Click(CrownFallMiniPanel, "^Show Need or Pass$")
M.Advance(0.2)
check(np:IsShown(), "Show Need or Pass brings the window back")
check(np.need.colors ~= nil and np.pass.colors == nil, "with Need pressed and Pass not")
M.sent = {}
M.Click(np, "^Pass$")
M.Advance(0.3)
check(sentAnswer("P"), "the switch to Pass went to the party")
check(ns.Dialogs.MyTag() == "pass", "You passed")
check(not np:IsShown(), "pressing Pass puts the window away at once too")

-- a new call asks again, and no answer leaves the window up
ns.Sync:OnComm("CrownFall", C.Call("c2", start.raid, 5191, "Weapon", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(np:IsShown(), "the next call brings the window again")
M.Advance(5)
check(np:IsShown(), "and it waits while there's no answer")
