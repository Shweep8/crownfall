-- Decisions 220 and 222 (0.7.0): a raid night with a raid team, as its Loot Master. Ada runs the second team's Raid;
-- Cora is there on an alt, Bram from the first team helps out, and Finn on the team is at home. The first team raids at
-- the same time. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.rank = 0
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE", 2 }, { "Corin", "Vell", "ROGUE", 2 },
	{ "Dain", "Holt", "ROGUE", 2 }, { "Esme", "Tarrow", "PRIEST", 2 }, { "Finn", "Coldwell", "HUNTER", 2 }, { "Gale", "Marrow", "DRUID", 2 }, { "Hale", "Marrow", "MAGE", 1 } })
M.SetGroup({ { "Ada", "Brightwater", "PALADIN" }, { "Bram", "Oakhart", "WARRIOR" }, { "Corin", "Vell", "ROGUE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Tarrow", "PRIEST" } }, true)
M.instance = { name = "Barrow Deeps", type = "raid", id = 9010 }
local _, ns = client.Start()
local E, C, D, Main, Raid, Sync = ns.Engine, ns.Codec, ns.Dialogs, ns.Main, ns.Raid, ns.Sync
local G = ns.Guild()
local function pid(n) return E.PlayerOfChar(G, n) end
local function has(s, word) return (s or ""):find(word, 1, true) ~= nil end
local function plain(f) return (M.Texts(f):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function page() Main.Render(); M.Advance(0.2); return plain(CrownFallMain) end
local INST = { id = 9010, name = "Barrow Deeps" }
local names = {}
for _, m in ipairs(M.roster) do if m.name ~= "Corin Vell" then names[#names + 1] = { name = m.name, class = m.class } end end
local sid = assert(ns.Record("CreateSet", "Barrow Deeps, team 2", INST, nil, names, "paste")).set.id
assert(ns.Record("Link", pid("Cora Vell"), "Corin Vell", "ROGUE", true))
M.Advance(2)
local tid = assert(ns.Record("SaveTeam", nil, "Raid team 2", { { name = "Ada Brightwater" }, { name = "Corin Vell", class = "ROGUE" }, { name = "Dain Holt" }, { name = "Esme Tarrow" }, { name = "Finn Coldwell" } }, {})).team
assert(ns.Record("AssignTeam", sid, tid))
M.Advance(2)
local function tagsOf()
	for _, f in ipairs(M.frames) do if f.pos and f.name and f.Fill then f.GetWidth = function() return 600 end end end
	Main.Render()
	local r, n = {}, 0
	for _, f in ipairs(M.frames) do
		if f.pos and f.name and f.Fill and f:IsVisible() then
			local t = {}
			for _, g in ipairs(f.tags) do if g:IsShown() then t[#t + 1] = g.text:GetText() end end
			r[((f.name:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))] = table.concat(t, ", ")
			n = n + 1
		end
	end
	return r, n
end
SlashCmdList.CROWNFALL("")
Main.sid = sid

-- before the Raid: the character they're on the team with
local rows, n = tagsOf()
check(n == 5 and rows["Corin Vell"] == "Cora's alt" and not rows["Cora Vell"], "before the Raid, Cora shows as the alt they bring to this team")
Main.StartRaid(sid)
M.Advance(0.5)
local r = Raid.Mine()
check(r ~= nil, "the Raid runs")

-- the first team is out at the same time, with Hale as their Loot Master
do
	local now = ns.Now()
	local ctx = { me = "Hale Marrow", now = now, rank = 1, anchor = G.anchor }
	local other = assert(E.StartRaid(G, ctx, sid, INST))
	assert(E.SetStatus(G, ctx, other.raid, { [pid("Gale Marrow")] = "P", [pid("Hale Marrow")] = "P" }))
	check(other and #E.Running(G, now) == 2, "two Raids run at once")
	ns.Signal("Entry", other, false)
	M.Advance(0.5)
end

-- ---------------------------------------------------------------- the Lists
Main.filter.everyone = {}
Main.Open("lists"); M.Advance(0.2)
rows, n = tagsOf()
check(rows["Bram Oakhart"] and has(rows["Bram Oakhart"], "Not on team"), "Bram, helping out tonight, is on the Lists with a tag")
check(rows["Corin Vell"] and has(rows["Corin Vell"], "Cora's alt"), "Cora shows by the character that's here")
check(rows["Finn Coldwell"] ~= nil, "Finn's on the team and at home, so they show too, as Absent")
local counts = Main.StatusCounts(G, r)
check(counts.P == 5 and counts.A == 1, "the bar counts five Present and only Finn Absent: " .. counts.P .. ", " .. counts.A)
check(has(page(), "5 Present, 0 on the Waitlist, 1 Absent"), "and says so")

-- ---------------------------------------------------------------- Attendance
Main.Open("attendance"); M.Advance(0.2)
local text = page()
check(has(text, "Bram Oakhart") and has(text, "Not on Raid team 2") and has(text, "Finn Coldwell"), "Attendance has the team, and Bram with a line saying they aren't on it")
local function onPage(name) return ("\n" .. text .. "\n"):find("\n" .. name .. "%s*\n") ~= nil end
check(onPage("Finn Coldwell") and not onPage("Gale Marrow") and not onPage("Hale Marrow"), "the first team, out in their own Raid, isn't in the way")
check(has(text, "Show Players not on Raid team 2 (2)"), "one check shows the two of them")
M.Find(CrownFallMain, "^Show Players not on Raid team 2", "CheckButton")[1]:Click(); M.Advance(0.2)
text = page()
check(onPage("Gale Marrow") and onPage("Hale Marrow"), "checked, they're there")
Main.Open("lists"); M.Advance(0.2)
check(has(page(), "Everyone shown"), "and on the Lists too: it's one choice")
Main.filter.everyone[sid] = nil

-- ---------------------------------------------------------------- a call, by the characters who are here
local link = M.Item(12940, "Dal'Rend's Sacred Charge", 4, 2, 7, "INVTYPE_WEAPONMAINHAND")
Raid.AddByHand(link)
M.Advance(0.5)
page()
M.Click(CrownFallMain, "^Call for bids$"); M.Advance(0.3)
local call = Sync.call
local function say(who, what) Sync:OnComm("CrownFall", what, "RAID", (who:gsub(" ", "-"))) end
for _, who in ipairs({ "Corin Vell", "Bram Oakhart", "Dain Holt" }) do say(who, "K|" .. call.id) end
M.Advance(Sync.ACK_WAIT)
text = page()
check(has(text, "Corin Vell") and not has(text, "Cora Vell"), "Waiting on names the character in the raid")
say("Corin Vell", "A|" .. call.id .. "|N||")
M.Advance(0.3)
Sync.Close("now")
M.Advance(0.3)
text = page()
check(has(text, "Award to Corin"), "the Award button names them")
check(not has(text, "Can't use it") and not has(text, "Not their armor type"), "a Rogue's sword is fine: it's the alt's class that counts, not the main's")
check(#M.Find(CrownFallMain, "^Need$", "Button") >= 2, "Bram and Dain didn't answer, and each has + Need")
local top = E.TopBidder(G, call.e)
check(top == pid("Cora Vell"), "the bid is still Cora's, with Cora's spot")
local up = E.UpNow(G, r.id)
Main.DoAward(G, r, up, call, top); M.Advance(0.5)
local award
for _, e in ipairs(G.log) do if e.k == "award" then award = e end end
check(award and award.to == pid("Cora Vell"), "the Award is recorded for the Player")
check(has(Main.WinnerLine(G, award), "Corin Vell wins "), "the winner line in raid chat has the name people see: " .. Main.WinnerLine(G, award))
check(has(C.Describe(G, award), "Cora Vell"), "the Log keeps the main's name")

-- the main comes instead: back to the main's name
M.SetGroup({ { "Ada", "Brightwater", "PALADIN" }, { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Tarrow", "PRIEST" } }, true)
M.Fire("GROUP_ROSTER_UPDATE"); M.Advance(1)
rows = tagsOf()
check(rows["Cora Vell"] and not rows["Corin Vell"], "when the main is the one here, the Lists show the main")
check(#M.errors == 0, "no errors: " .. tostring(M.errors[1]))
local _ = D
