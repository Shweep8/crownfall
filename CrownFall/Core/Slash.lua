-- CrownFall Slash: /crownfall and /cf.
local ADDON, ns = ...
local L, E, C = ns.L, ns.Engine, ns.Codec
ns.loaded.Slash = true

local function printList(name)
	local G = ns.Guild()
	if not G then ns.Print(L["Join a guild to use CrownFall. Its Lists and Log are kept for each guild."]); return end
	local sid = ns.Raid.DefaultSet()
	if not sid then ns.Print(L["No List Sets yet. An officer makes one under List Sets."]); return end
	local lists = E.SetLists(G, sid)
	local pick = lists[1]
	for _, l in ipairs(lists) do if name and l.name:lower() == name:lower() then pick = l end end
	if not pick then return end
	-- with a raid team on it, only the team, as in the window (decision 220)
	local alts = ns.Raid.Alts(G, sid)
	local text = C.ListText(G, pick.id, E.TeamOf(G, sid) and ns.Main and ns.Main.LeftOut(G, sid) or nil, function(pid) return alts[pid] and alts[pid].name or E.PlayerName(G, pid) end)
	for line in (text .. "\n"):gmatch("(.-)\n") do ns.Print(line) end
end

local function printChecks()
	local any = false
	for name, c in pairs(ns.db and ns.db.checks or {}) do
		any = true
		ns.Print(string.format("%s: %d %s, %d %s%s", name, c.yes or 0, L["yes"], c.no or 0, L["no"], c.last and (" (" .. c.last .. ")") or ""))
	end
	if not any then ns.Print(L["No game checks recorded yet."]) end
end

local HELP = {
	"/cf: " .. L["open or close the window"],
	"/cf list [List]: " .. L["print a List in chat"],
	"/cf export: " .. L["open Settings' Export tab"],
	"/cf sync: " .. L["sync now"],
	"/cf checks: " .. L["show what the game has allowed or blocked"],
	"/cf messages: " .. L["turn the live sync log in chat on or off"],
	"/cf messages copy: " .. L["copy the sync log for a bug report"],
	"/cf version: " .. L["your CrownFall version"],
}

SLASH_CROWNFALL1, SLASH_CROWNFALL2 = "/crownfall", "/cf"
SlashCmdList.CROWNFALL = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "" then
		if ns.Main then ns.Main.Toggle() end
	elseif cmd == "help" then
		for _, line in ipairs(HELP) do ns.Print(line) end
	elseif cmd == "list" then
		printList(rest ~= "" and rest or nil)
	elseif cmd == "export" then
		if ns.Main then ns.Main.Open("settings", "export") end
	elseif cmd == "sync" then
		-- one ask in 30 seconds, the footer's refresh button and Check again included (decision 156)
		local ok, why = ns.Sync.AskNow()
		if ok then ns.Print(L["Checking with your guild for anything you're missing."])
		elseif why == "fight" then ns.Print(L["Not while in combat. Try again once combat ends."])
		elseif why == "guild" then ns.Print(L["You're not in a guild."])
		else ns.Print(ns.Sync.AgainIn(why)) end
	elseif cmd == "checks" then
		printChecks()
	elseif cmd == "messages" then
		-- each one in chat as it comes and goes, until asked again or a reload; or the list so far (decision 202)
		if rest:lower() == "copy" then
			if ns.InFight() then ns.Print(L["Not while in combat. Try again once combat ends."])
			elseif ns.Main then ns.Main.CopyMessages() end
		else
			ns.Sync.watching = not ns.Sync.watching
			ns.Print(ns.Sync.watching and L["The sync log now shows here as it happens. Type /cf messages again to turn it off."]
				or L["The live sync log is off."])
		end
	elseif cmd == "version" then
		ns.Print(ns.VERSION)
	else
		for _, line in ipairs(HELP) do ns.Print(line) end
	end
end
