-- Settings between officers (Shweep, 8 Dec): another officer's change shows (a badge on Settings and a New tag), two
-- officers changing one setting at once shows a notice beside it, a change made before its officer's copy heard of a
-- running Raid waits and the Log says so, and Officers' copies shows whether each officer's copy has the same Log.
-- Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync, Main = ns.Engine, ns.Codec, ns.Sync, ns.Main
local G = ns.Guild()
check(ns.AmOfficer(), "Ada is an officer")

-- Bram's copy, kept in step with Ada's by hand
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local function fromBram(list)
	ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", "Bram-Oakhart")
	M.Advance(0.5)
end
local function toBram()
	for _, e in ipairs(G.log) do if not BG.byId[e.id] then E.Add(BG, e, M.now) end end
end
local function hello(sender, BGx, ask)
	local last = BGx.log[#BGx.log]
	ns.Sync:OnComm("CrownFall", C.Pack("H", "0.1.0-beta3", #BGx.log, last and last.t or 0, table.concat(E.Heads(BGx, 8), ","), ask and "?" or ""), "GUILD", sender)
	M.Advance(0.2)
end
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

-- 3. Bram changes the time to answer: a badge on Settings, then a New tag on that line once Ada opens it
M.Advance(60)
local e1 = E.ChangeSetting(BG, bram(), "answerTime", 90)
check(e1 ~= nil, "Bram's copy records the change")
fromBram({ e1 })
check(G.settings.answerTime == 90, "Ada's copy has it")
check(Main.Counts().settings == 1, "Settings shows a badge for it")
Main.Open("settings", "guild")
M.Advance(0.2)
check(Main.Counts().settings == 0, "opening Settings clears the badge")
local _, nNew = ("\n" .. M.Texts(CrownFallMain) .. "\n"):gsub("\nNew\n", "")
check(nNew == 1, "and that one line has a New tag: " .. nNew)

-- 2. Ada and Bram change the top N within a minute of each other, out of touch: Bram's, the later, is in force
M.Advance(600)
toBram()
local a = ns.Record("ChangeSetting", "topN", 6)
check(a ~= nil, "Ada changes the top N")
M.Advance(30)
local b2 = E.ChangeSetting(BG, bram(), "topN", 4)
fromBram({ b2 })
check(G.settings.topN == 4, "the later change is in force: " .. tostring(G.settings.topN))
check(G.settingClash.topN and G.settingClash.topN.b == "Bram Oakhart", "the clash is recorded")
Main.Render()
check(M.Texts(CrownFallMain):find("Ada Brightwater and Bram Oakhart changed this at about the same time. Bram Oakhart's change came later, so that's the one in use.", 1, true), "and shown beside the setting")
-- Bram's copy, in any order, ends the same
E.Add(BG, a, M.now)
check(BG.settings.topN == 4 and BG.settingClash.topN ~= nil, "Bram's copy, getting Ada's change late, agrees")

-- 4. Officers' copies: Bram's hello says his copy has the same Log; after Ada records more, his is behind
toBram()
hello("Bram-Oakhart", BG)
check(Sync.copies[E.Key("Bram Oakhart")] ~= nil, "Bram's copy is heard")
check(Sync.CopyState(Sync.copies[E.Key("Bram Oakhart")]) == "same", "the same as Ada's")
Main.Render()
check(M.Texts(CrownFallMain):find("In sync", 1, true), "Settings says so")
M.Advance(60)
ns.Record("ChangeSetting", "flagAt", 4)
check(Sync.CopyState(Sync.copies[E.Key("Bram Oakhart")]) == "behind", "Ada records more: Bram's is behind")
toBram()
hello("Bram-Oakhart", BG)
local cb = Sync.copies[E.Key("Bram Oakhart")]
check(Sync.CopyState(cb) == "same", "until his next hello: " .. tostring(Sync.CopyState(cb)) .. " " .. cb.n .. "/" .. #G.log .. " " .. cb.lastT .. "/" .. G.log[#G.log].t .. " " .. tostring(cb.top) .. "/" .. tostring(E.Heads(G,1)[1]))
-- Check again asks every officer's copy to answer; a copy asked answers within a few seconds
M.sent = {}
M.Click(CrownFallMain, "^Check again$")
M.Advance(0.5)
local asked
for _, s in ipairs(M.sent) do if s.text:find("^H|") and (s.text:find("|%?$") or s.text:find("|%?|")) then asked = true end end
check(asked, "Check again sends a hello that asks for answers")
M.sent = {}
hello("Bram-Oakhart", BG, true)
M.Advance(6)
local answered
for _, s in ipairs(M.sent) do if s.text:find("^H|") then answered = true end end
check(answered, "an officer's copy asked answers with a hello")
-- an officer's copy that applies entries from someone else says hello, so they see it's in step
M.Advance(60)
local e3 = E.ChangeSetting(BG, bram(), "guestWeeks", 5)
M.sent = {}
fromBram({ e3 })
M.Advance(6)
answered = false
for _, s in ipairs(M.sent) do if s.text:find("^H|") then answered = true end end
check(answered, "applying Bram's entry, Ada's copy says hello")

-- Different newest change: the same count and time, different entries. Ada's copy asks for what it's missing
toBram()
M.Advance(60)
local mineX = ns.Record("ChangeSetting", "flagAt", 5)
local theirsX = E.ChangeSetting(BG, bram(), "guestWeeks", 6)
BG.log[#BG.log].t = mineX.t
check(#BG.log == #G.log and BG.log[#BG.log].t == G.log[#G.log].t, "the same count and newest time")
Sync.requested = nil
M.sent = {}
hello("Bram-Oakhart", BG)
check(Sync.CopyState(Sync.copies[E.Key("Bram Oakhart")]) == "differs", "Bram's copy has a different newest change")
M.Advance(5)
local asked2
for _, s in ipairs(M.sent) do if s.text:find("^Q|") then asked2 = true end end
check(asked2, "Ada's copy asks for it")
fromBram({ theirsX })
check(G.settings.guestWeeks == 6, "and takes it in")

-- 1. A Raid runs; Bram's copy hasn't heard of it and changes the time to answer: it waits, and the Log says so
toBram()
local names = {}
for _, n in ipairs({ { "Ada Brightwater", "PALADIN" }, { "Bram Oakhart", "WARRIOR" }, { "Cora Vell", "MAGE" }, { "Dain Holt", "ROGUE" } }) do
	names[#names + 1] = { name = n[1], class = n[2] }
end
M.Advance(60)
local set = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
check(set ~= nil, "a List Set")
M.Advance(60)
local start = ns.Record("StartRaid", set.set.id, { id = 36, name = "The Deadmines" })
check(start ~= nil, "Ada starts a Raid")
M.Advance(60)
local held = E.ChangeSetting(BG, bram(), "answerTime", 120)
check(held ~= nil, "Bram's copy, not knowing of the Raid, records the change")
fromBram({ held })
check(G.settings.answerTime == 90, "it waits: the Raid keeps 90 seconds")
Main.Open("settings", "guild")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Bram Oakhart changed this to 120. It takes effect once no Raid is running.", 1, true), "Settings says it's waiting")
Main.Open("log")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("It waits until no Raid is running.", 1, true), "the Log says it waits")
M.Advance(60)
ns.Record("EndRaid", start.raid, "end")
M.Advance(0.2)
check(G.settings.answerTime == 120, "once the Raid ends it takes effect")
Main.Render()
local texts = M.Texts(CrownFallMain)
check(texts:find("It waited for the Raid to end and took effect at", 1, true), "the change's Log line says when")
check(texts:find("Changes that waited for it took effect: Time to answer Need or Pass", 1, true), "and the Raid's end names it")
for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
