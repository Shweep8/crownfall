-- A newer CrownFall (decision 201, 25 Dec): an officer's copy says which there is, chat says so once a session, and the
-- window and Officer Tasks go on saying so, after a reload too, until this copy has been updated.
-- Ada is a raider, Bram the guild master, Cora an officer, Eve a raider. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 2 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Eve", "Stone", "DRUID", 2 } })
M.rank = 2
_G.CrownFallDB = { newer = "9.8.0" }
local function start(version)
	M.printed = {}
	local _, ns = client.Start()
	ns.VERSION = version
	return ns
end
local function said(ns, v)
	local n = 0
	for _, t in ipairs(M.printed) do if tostring(t):find("CrownFall " .. v .. " is out. You have " .. ns.VERSION .. ".", 1, true) then n = n + 1 end end
	return n
end
local ns = start("0.5.0")
local Main, Sync, C = ns.Main, ns.Sync, ns.Codec
local function hello(who, v, ch) Sync:OnComm("CrownFall", ch and C.Pack("V", v) or C.Pack("H", v, 0, 0, "", ""), ch or "GUILD", who) end
local function foot() Main.SyncFoot(); return CrownFallMain.version.text end
local function task()
	for _, t in ipairs(Main.Tasks()) do if t.text:find("Update to CrownFall", 1, true) then return t.text end end
end

-- kept from an earlier session: the window says so at once, chat doesn't
Main.Open("lists")
check(foot() == "0.5.0, 9.8.0 is out", "the window says what an officer's copy said last time (" .. tostring(foot()) .. ")")
check(task() == "Update to CrownFall 9.8.0", "and so does the task")
check(said(ns, "9.8.0") == 0, "chat leaves it at that")

-- as if none was kept
Sync.newer, ns.db.newer = nil, nil
check(foot() == "0.5.0" and not task(), "none known: just the version")
hello("Eve-Stone", "9.9.9")
hello("Eve-Stone", "9.9.9", "RAID")
hello("Zed-Nobody", "9.9.9")
check(said(ns, "9.9.9") == 0 and foot() == "0.5.0" and not task(), "a raider's copy, or a stranger's, can't say one is out")
hello("Cora-Vell", "9.9.9-beta1")
check(said(ns, "9.9.9-beta1") == 0 and foot() == "0.5.0", "a beta isn't for a copy on a release")
hello("Cora-Vell", "0.4.2")
check(foot() == "0.5.0", "nor is an older one")
hello("Cora-Vell", "0.5.1", "RAID")
check(said(ns, "0.5.1") == 1 and foot() == "0.5.0, 0.5.1 is out" and task(), "an officer's copy in the raid says so: chat, the window and the task")
hello("Bram-Oakhart", "0.5.2")
hello("Bram-Oakhart", "0.5.2")
check(said(ns, "0.5.2") == 0 and foot() == "0.5.0, 0.5.2 is out", "a newer one still: the window says it, chat has said it once")
check(ns.db.newer == "0.5.2", "kept for the next session")
local tip = CrownFallMain.versionHit
check(tip.tipTitle == "CrownFall 0.5.2 is out" and tip.tipText:find("You have 0.5.0.", 1, true) ~= nil, "pointing at it says what to do")

-- on a beta, a newer beta counts
Sync.newer, Sync.toldNewer, ns.VERSION = nil, nil, "0.6.0-beta1"
hello("Cora-Vell", "0.6.0-beta2")
check(said(ns, "0.6.0-beta2") == 1, "on a beta, a newer beta is news")

-- updated since: forgotten at login
ns.VERSION, ns.db.newer, Sync.newer = "0.5.2", "0.5.2", nil
ns.Signal("Login")
check(ns.db.newer == nil and foot() == "0.5.2", "updated since: nothing more to say")
