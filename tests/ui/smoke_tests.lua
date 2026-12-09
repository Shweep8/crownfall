-- Smoke: every file in the TOC loads in the mock client, each marks itself loaded, and every tab draws.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
local _, ns = client.Start()
for _, f in ipairs(ns.FILES) do check(ns.loaded[f], f .. " marked itself loaded") end
check(#M.printed == 0 or not M.printed[1]:find("didn't load"), "no load warning")
check(ns.Me() == "Ada Brightwater", "full name from UnitName")
check(ns.AmOfficer(), "rank 0 is an officer")
SlashCmdList.CROWNFALL("")
check(CrownFallMain and CrownFallMain:IsShown(), "/cf opens the window")
for _, tab in ipairs({ "lists", "attendance", "log", "settings", "sets", "newset" }) do
	ns.Main.Open(tab)
	M.Advance(0.2)
	check(CrownFallMain:IsShown(), "tab " .. tab .. " draws")
end
for _, sub in ipairs({ "guild", "lc", "you", "export" }) do
	ns.Main.Open("settings", sub)
	M.Advance(0.2)
end
-- No stray globals: only the slash command, the compartment function, the saved table, named frames and libraries
local allowed = { SLASH_CROWNFALL1 = true, SLASH_CROWNFALL2 = true, CrownFall_OnAddonCompartmentClick = true,
	CrownFallDB = true, LibStub = true, ChatThrottleLib = true, AceComm30Frame = true }
local stray = {}
for _, k in ipairs(client.NewGlobals()) do
	if not (allowed[k] or k:find("^CrownFall%u") or k:find("^LibDBIcon")) then stray[#stray + 1] = k end
end
check(#stray == 0, "no stray globals: " .. table.concat(stray, ", "))
for _, msg in ipairs(M.printed) do print("printed: " .. msg) end
for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught while drawing")
