-- Two groups of five on one List Set at the same time (decisions 42 and 93), from Ada's side: Ada runs group A, Bram
-- runs group B. Bram's entries arrive over the guild channel; Ada's go out on it. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
local A = { { "Ada", "Brightwater", "PALADIN", 0 }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" }, { "Finn", "Marsh", "HUNTER" } }
local B = { { "Bram", "Oakhart", "WARRIOR", 1 }, { "Gwen", "Ash", "DRUID" }, { "Hale", "Stone", "SHAMAN" }, { "Ivy", "Reed", "WARLOCK" }, { "Jory", "Crane", "WARRIOR" } }
local roster = {}
for _, m in ipairs(A) do roster[#roster + 1] = m end
for _, m in ipairs(B) do roster[#roster + 1] = m end
M.SetRoster(roster)
M.SetGroup({ A[2], A[3], A[4], A[5] })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()

-- Ada makes the List Set (all ten) and starts her Raid
local names = {}
for _, m in ipairs(roster) do names[#names + 1] = { name = m[1] .. " " .. m[2], class = m[3] } end
M.sent = {}
local set = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local sid = set.set.id
Main.sid = sid
check(ns.Raid.Start(sid), "Ada's Raid starts")
local ra = ns.Raid.Mine()
M.Advance(6)
local out = 0
for _, text in ipairs(M.Messages("GUILD")) do
	if text:sub(1, 2) == "E|" then
		local list = C.UnpackEntries(text:match("^E|[^|]*|(.*)$"))
		out = out + (list and #list or 0)
	end
end
check(out >= 3, "Ada's entries go out on the guild channel (" .. out .. ")")

-- Bram's group: his copy holds Ada's entries too, then starts his own Raid on the same set
local BG = E.NewGuild()
BG.anchor = G.anchor
for _, e in ipairs(G.log) do BG.log[#BG.log + 1] = E.Copy(e) end
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local start = E.StartRaid(BG, bram(), sid, { id = 36, name = "The Deadmines" })
local st = {}
for _, m in ipairs(B) do st[E.PlayerOfChar(BG, m[1] .. " " .. m[2])] = "P" end
E.SetStatus(BG, bram(), start.raid, st)
M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
local loot = E.AddLoot(BG, bram(), start.raid, { name = "Edwin VanCleef" }, { { id = 5191, name = "Cruel Barb", q = 3, class = 2, sub = 7, loc = "INVTYPE_WEAPON" } })
local weapon = E.ListByName(BG, sid, "Weapon")
local gwen = E.PlayerOfChar(BG, "Gwen Ash")
local award = E.Award(BG, bram(), start.raid, loot.id .. "#1", weapon, E.PlayerOfChar(BG, "Jory Crane"), {}, {})
check(award ~= nil, "Bram's group awards on the same List Set")
local fresh = {}
for _, e in ipairs(BG.log) do if not G.byId[e.id] then fresh[#fresh + 1] = e end end
ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(fresh), "GUILD", "Bram-Oakhart")
M.Advance(1)
check(G.byId[award.id] ~= nil, "Bram's Award arrived in Ada's copy")
check(#E.Running(G, ns.Now()) == 2, "two Raids run at once")
check(#G.conflicts == 0, "two groups combine without a conflict")
-- Ada's own group stays put: only Bram's Present Players moved
local order = G.lists[weapon].order
check(E.IndexOf(order, E.PlayerOfChar(G, "Ada Brightwater")) == 1, "Ada didn't move")
local _ = gwen

-- Attendance: Bram's group shows as the other group, and can be hidden
SlashCmdList.CROWNFALL("")
Main.Open("attendance")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("In Bram Oakhart's group"), "the other group's Players say so")
ns.you.hideOther = true
Main.Render()
check(not M.Texts(CrownFallMain):find("Jory Crane"), "Hide the other group hides them")
ns.you.hideOther = false
-- the bell counts the other group's Award until the Log is opened (decision 55)
Main.Close()
M.Advance(0.2)
Main.logSeen = #G.log - 1
ns.Signal("Entry", nil, false)
check(Main.Counts().log == 1, "the bell counts Bram's Award")
-- decision 130: the mini panel's bell has a small dot, and the tooltip says what's new where
if not CrownFallMiniPanel then ns.Minimap.ShowPanel(true) end
ns.Minimap.Bell()
local bell = CrownFallMiniPanel and CrownFallMiniPanel.bell
check(bell ~= nil, "the mini panel has its bell")
if bell then
	check(bell.dot:IsShown() and not M.Texts(bell):find("%d"), "the bell has a dot, with no number on it")
	check(bell.tipText == "1 new in the Log. Click to look.", "its tooltip says what's new where (" .. tostring(bell.tipText) .. ")")
end
Main.Open("log")
check(Main.Counts().log == 0, "opening the Log clears it")
-- Only my groups keeps Ada's group's entries and the guild's
Main.log.mine = true
Main.Render()
local text = M.Texts(CrownFallMain)
check(not text:find("Cruel Barb"), "Only my groups hides Bram's Award")
check(text:find("hidden"), "and says how many are hidden")
Main.log.mine = false
Main.log.find = "bram"
Main.Render()
check(M.Texts(CrownFallMain):find("Cruel Barb"), "typing his name in Find shows his group's entries")
Main.log.find = ""
-- Undo of the other group's Award isn't offered to Ada while his Raid runs
local ok, why = E.CanUndo(G, award.id, ns.Ctx())
check(not ok and why == "other-group", "the other group's Award is theirs to undo")

-- Decision 48: an entry of Bram's passed on by a raider, with no officer's fingerprint heard, waits for Ada to confirm
local bpid = E.PlayerOfChar(BG, "Gwen Ash")
local note = E.SetNote(BG, bram(), bpid, "carried by a raider")
check(note ~= nil, "Bram's copy records a note")
ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries({ BG.log[#BG.log] }), "GUILD", "Cora-Vell")
M.Advance(0.3)
check(G.unverified[BG.log[#BG.log].id] ~= nil, "it waits, unverified")
Main.Open("log")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("1 entry waits for an officer to confirm it", 1, true), "Ada is shown who recorded what")
check(M.Texts(CrownFallMain):find("recorded by Bram Oakhart", 1, true), "with the recorder's name")
M.Click(CrownFallMain, "^Take them$")
M.Advance(0.2)
check(G.byId[BG.log[#BG.log].id] ~= nil, "Take them applies it")
check(not M.Texts(CrownFallMain):find("waits for an officer", 1, true), "and the notice goes")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
