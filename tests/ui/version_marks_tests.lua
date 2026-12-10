-- Decision 178 (Shweep, 9 Dec: "can attendance notify if someone does not have crownfall or does not have the latest
-- version of it?"): on an officer's Attendance, a Present Player in the group with no CrownFall heard says "No
-- CrownFall", and one on an older CrownFall than the newest heard says which, with a count at the top. An officer's
-- copy asks the group for versions after a login or on joining a group, and copies answer once for a burst of asks.
-- Someone who just came along gets a moment to answer first. Ada, the guild master, runs the Raid. Mock results, not
-- the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" }, { "Fynn", "Ashby", "HUNTER" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local E, C, Main, Sync = ns.Engine, ns.Codec, ns.Main, ns.Sync
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste")
SlashCmdList.CROWNFALL("")
Main.sid = set.set.id
Main.StartRaid(set.set.id)
M.Advance(0.5)
local r = ns.Raid.Mine()
local function pid(n) return E.PlayerOfChar(ns.Guild(), n) end
check(r and r.status[pid("Dain Holt")] == "P", "the group is Present")

local function versions(ask)
	local out = {}
	for _, s in ipairs(M.sent) do
		local kind, p = C.Unpack(s.text)
		if kind == "V" and (s.channel == "PARTY" or s.channel == "RAID") and ((p[3] == "?") == ask) then out[#out + 1] = p end
	end
	return out
end
-- after the login (client.Start runs 30 seconds past it), Ada's copy said its version and asked the group for theirs
local asks = versions(true)
check(#asks == 1 and asks[1][2] == ns.VERSION, "an officer's copy says its version and asks the group's after the login")
-- just after the ask, nobody not heard from yet reads as having none
Sync.versionAskAt = GetTime()
Main.Open("attendance")
M.Advance(0.3)
check(not M.Texts(CrownFallMain):find("No CrownFall", 1, true), "right after asking, nobody reads as No CrownFall yet")

-- the group answers: Bram on this version, Cora on an old one, Esme's copy only acked a call; Dain says nothing
local function say(who, v, ask) ns.Sync:OnComm("CrownFall", "V|" .. v .. (ask and "|?" or ""), "PARTY", who) end
say("Bram-Oakhart", ns.VERSION)
say("Cora-Vell", "0.1.0-beta2")
Sync.peers[E.Key("Esme Quill")] = "?"
M.Advance(25)
Main.Open("attendance")
M.Advance(0.3)
local function row(name)
	local found
	local function walk(f)
		if f.seg and f.sub and f.name and (f.name.text or ""):find(name, 1, true) then found = f end
		for _, c in ipairs(f.children or {}) do walk(c) end
	end
	walk(CrownFallMain)
	return found and (found.sub.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or nil
end
local function has(s, w) return (s or ""):find(w, 1, true) ~= nil end
check(has(row("Dain Holt"), "No CrownFall"), "Dain, heard from by no copy: No CrownFall")
check(has(row("Cora Vell"), "CrownFall 0.1.0-beta2, older than " .. ns.VERSION), "Cora: her older CrownFall, and the newest (" .. tostring(row("Cora Vell")) .. ")")
check(not has(row("Bram Oakhart"), "CrownFall"), "Bram, on the newest: nothing said")
check(not has(row("Esme Quill"), "CrownFall"), "Esme, whose copy answered a call: nothing said")
check(not has(row("Ada Brightwater"), "CrownFall"), "Ada herself: nothing said")
local all = M.Texts(CrownFallMain)
check(has(all, "1 Present Player has no CrownFall."), "the count of those with none, at the top")
check(has(all, "1 Present Player has an older CrownFall."), "and of those with an older one")

-- someone new joins: a moment to answer before No CrownFall
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" },
	{ "Fynn", "Ashby", "HUNTER" } })
M.Fire("GROUP_ROSTER_UPDATE")
M.Advance(1.5)
ns.Record("SetStatus", r.id, { [pid("Fynn Ashby")] = "P" })
Main.Render()
M.Advance(0.3)
check(row("Fynn Ashby") and not has(row("Fynn Ashby"), "CrownFall"), "Fynn just joined: nothing said yet")
M.Advance(22)
Main.Render()
check(has(row("Fynn Ashby"), "No CrownFall"), "and once their copy had time to answer and didn't: No CrownFall")
check(has(M.Texts(CrownFallMain), "2 Present Players have no CrownFall."), "the count says two")
say("Fynn-Ashby", ns.VERSION)
M.Advance(0.3)
Main.Render()
check(not has(row("Fynn Ashby"), "CrownFall"), "Fynn's copy speaks up: the line goes")

-- a newer CrownFall heard from Bram: everyone below it is older, Ada included
say("Bram-Oakhart", "9.0.0")
M.Advance(0.3)
Main.Render()
check(has(row("Ada Brightwater"), "older than 9.0.0") and has(row("Cora Vell"), "CrownFall 0.1.0-beta2, older than 9.0.0"), "the newest heard is what older means")
say("Bram-Oakhart", ns.VERSION)

-- asks from the group: one answer for a burst, and one ask from each person in a while
M.sent = {}
say("Bram-Oakhart", ns.VERSION, true)
say("Cora-Vell", "0.1.0-beta2", true)
M.Advance(5)
local answers = versions(false)
check(#answers == 1 and answers[1][2] == ns.VERSION, "two asks at once: one answer (" .. #answers .. ")")
M.sent = {}
say("Bram-Oakhart", ns.VERSION, true)
M.Advance(5)
check(#versions(false) == 0, "Bram asking again right away isn't answered again")
M.Advance(30)
say("Bram-Oakhart", ns.VERSION, true)
M.Advance(5)
check(#versions(false) == 1, "after a while, his ask is answered again")
