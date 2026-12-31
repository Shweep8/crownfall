-- Decision 220 (0.7.0, asked for on CurseForge by a guild with two raid teams): an officer makes, edits, picks and
-- deletes raid teams on the List Sets page, and a List Set with one shows only that team. Ada, an officer, uses the
-- pages; ten people are on one List Set. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.rank = 0
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE", 2 }, { "Dain", "Holt", "ROGUE", 2 },
	{ "Esme", "Tarrow", "PRIEST", 2 }, { "Finn", "Coldwell", "HUNTER", 2 }, { "Gale", "Marrow", "DRUID", 2 }, { "Hale", "Marrow", "MAGE", 2 },
	{ "Iris", "Fenn", "WARLOCK", 3 }, { "Jory", "Fenn", "SHAMAN", 3, "Alt of Iris Fenn" }, { "Kell", "Dunmar", "WARRIOR", 3 } })
M.SetGroup({})
local _, ns = client.Start()
local E, C, D, Main, UI = ns.Engine, ns.Codec, ns.Dialogs, ns.Main, ns.UI
local G = ns.Guild()
local function pid(n) return E.PlayerOfChar(G, n) end
local function has(s, word) return (s or ""):find(word, 1, true) ~= nil end
local function plain(f) return (M.Texts(f):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function page() Main.Render(); M.Advance(0.2); return plain(CrownFallMain) end
local function tick(name) local c = M.Find(CrownFallMain, name, "CheckButton")[1]; if not c then error("no check for " .. name, 2) end c:Click(); M.Advance(0.2) end
local function pick(pattern) M.Click(CrownFallMenu, pattern); M.Advance(0.2) end
local function last() return G.log[#G.log] end
local INST = { id = 9010, name = "Barrow Deeps" }
local names = {}
for i = 1, 8 do names[i] = { name = M.roster[i].name, class = M.roster[i].class } end
local sid = assert(ns.Record("CreateSet", "Barrow Deeps", INST, nil, names, "paste")).set.id
M.Advance(2)
local function rows()
	local r = {}
	for _, f in ipairs(M.frames) do if f.pos and f.name and f.Fill and f:IsVisible() then r[#r + 1] = (f.pos:GetText() or "") .. " " .. ((f.name:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end
	return r
end
-- { [name] = the tags on their row }, drawn as wide as the real window has it
local function tagsOf()
	for _, f in ipairs(M.frames) do if f.pos and f.name and f.Fill then f.GetWidth = function() return 600 end end end
	Main.Render()
	local r = {}
	for _, f in ipairs(M.frames) do
		if f.pos and f.name and f.Fill and f:IsVisible() then
			local t = {}
			for _, g in ipairs(f.tags) do if g:IsShown() then t[#t + 1] = g.text:GetText() end end
			r[((f.name:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))] = table.concat(t, ", ")
		end
	end
	return r
end
SlashCmdList.CROWNFALL("")
Main.sid = sid

-- ---------------------------------------------------------------- nothing about teams until there's one
Main.Open("lists"); M.Advance(0.2)
check(not has(page(), "team") and #M.Find(CrownFallMain, "^Filter$", "Button") == 1, "with no team, the Lists say nothing about teams and no filter is on")
M.Click(CrownFallMain, "^Filter$"); M.Advance(0.2)
check(not has(plain(CrownFallMenu), "team"), "nor does the Filter")
CrownFallMenu:Hide()
Main.PlayerMenu(CrownFallMain, G, sid, Main.lid, pid("Cora Vell")); M.Advance(0.2)
check(not has(plain(CrownFallMenu), "team"), "nor a Player's menu")
CrownFallMenu:Hide()
Main.Open("newset"); M.Advance(0.2)
check(not has(page(), "A raid team"), "nor New List Set")

-- ---------------------------------------------------------------- a team, made from a List Set's Raid team menu
Main.Open("sets"); M.Advance(0.2)
check(#M.Find(CrownFallMain, "^Raid teams$", "Button") == 1, "List Sets has Raid teams for an officer")
M.Click(CrownFallMain, "^Raid team$"); M.Advance(0.2)
check(has(plain(CrownFallMenu), "No team, show everyone") and has(plain(CrownFallMenu), "New team..."), "each List Set's Raid team opens a menu")
pick("^New team")
check(Main.tab == "team" and has(page(), "Nobody yet. Check a name below."), "New team opens its page, empty")
check(Main.tm.name == "Raid team 1", "with a name to start from")
local text = page()
check(has(text, "Cora Vell") and not has(text, "Iris Fenn"), "it lists who's on your Lists, not the whole guild")
for _, n in ipairs({ "Ada Brightwater", "Bram Oakhart", "Cora Vell", "Dain Holt" }) do tick(n) end
check(has(page(), "4 Players"), "checking names counts them")
tick("Dain Holt")
check(has(page(), "3 Players"), "and unchecking one takes them off")
local n0 = #G.log
check(n0 > 0 and next(G.teams) == nil, "nothing is saved while you pick")
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
local tid = next(G.teams)
check(tid and E.TeamSize(G, tid) == 3 and E.TeamOf(G, sid) == G.teams[tid], "Save team makes it, and the List Set it was made from has it")
check(#G.log == n0 + 2 and not (CrownFallDialog and CrownFallDialog:IsShown()), "one entry for the team and one for the List Set, with nothing to ask since everyone has a spot")
check(Main.tab == "sets" and has(page(), "Raid team 1"), "back on List Sets, its name is beside the List Set's")

-- ---------------------------------------------------------------- the Lists show only the team, with real Positions
Main.Open("lists"); M.Advance(0.2)
local order = E.ListOrder and E.ListOrder(G, Main.lid) or G.lists[Main.lid].order
local shown, want = rows(), {}
for i, p in ipairs(order) do if not E.OffTeam(G, sid, p) then want[#want + 1] = i .. " " .. E.PlayerName(G, p) end end
check(#shown == 3 and table.concat(shown, ", ") == table.concat(want, ", "), "the three on the team, each with their real Position: " .. table.concat(shown, ", "))
text = page()
check(has(text, "Filter (1)") and has(text, "Raid team 1") and has(text, "5 hidden"), "the filter shows as on, with a chip and how many are hidden")
local copy
local realShow = D.ShowText
D.ShowText = function(_, t) copy = t end
M.Click(CrownFallMain, "^Copy for Discord$")
check(select(2, copy:gsub("\n", "\n")) == 3 and has(copy, (want[1]:gsub("^(%d+) ", "%1. "))) and has(copy, (want[3]:gsub("^(%d+) ", "%1. "))), "Copy for Discord has the same three, with the same numbers")
M.Click(CrownFallMain, "^Raid team 1"); M.Advance(0.2)
check(#rows() == 8 and has(page(), "Everyone shown"), "the chip's x shows everyone, and says so")
local tagged = tagsOf()
check(tagged["Dain Holt"] == "Not on team" and tagged["Hale Marrow"] == "Not on team" and tagged["Bram Oakhart"] == "", "those not on it are tagged")
M.Click(CrownFallMain, "^Copy for Discord$")
check(select(2, copy:gsub("\n", "\n")) == 8, "and the copy has everyone too")
M.Click(CrownFallMain, "^Everyone shown"); M.Advance(0.2)
check(#rows() == 3, "its x goes back to the team")
M.Click(CrownFallMain, "^Filter"); M.Advance(0.2)
check(has(plain(CrownFallMenu), "Show Players not on Raid team 1 (5)"), "the Filter menu has it too")
M.Click(CrownFallMenu, "^Show Players not on"); M.Advance(0.2)
check(#rows() == 8, "checked, everyone shows")
M.Click(CrownFallMenu, "^Show Players not on"); M.Advance(0.2)
CrownFallMenu:Hide()
D.ShowText = realShow
local printed = {}
local realPrint = ns.Print
ns.Print = function(s) printed[#printed + 1] = s end
SlashCmdList.CROWNFALL("list")
check(#printed == 4, "/cf list prints only the team: " .. #printed)
printed = {}

-- Guests keep their own rule and tag, and one put on the team is one of the team
do
	M.Advance(2)
	assert(ns.Record("RollIn", sid, { name = "Orrin Mossbrook", class = "DRUID", guest = true }, "n1"))
	local o = pid("Orrin Mossbrook")
	check(o and G.players[o].guest and #rows() == 3, "a Guest who isn't here isn't on the Lists")
	Main.filter.everyone[sid] = nil
	local h, n = Main.Hidden(G, sid)
	check(h[o] and n == 6 and select(2, Main.NotOnTeam(G, sid, true)) == 5, "with a team on it they're hidden as a Guest, not counted as off the team")
	Main.filter.guests = true
	check(tagsOf()["Orrin Mossbrook"] == "Guest", "shown, they have their Guest tag and not a second one")
	Main.filter.guests = false
	assert(ns.Record("SaveTeam", tid, "Raid team 1", { { name = "Orrin Mossbrook", class = "DRUID" } }, {}))
	check(tagsOf()["Orrin Mossbrook"] == "Guest", "put on the team, they show with it")
	M.Advance(2)
	assert(ns.Record("SaveTeam", tid, "Raid team 1", {}, { E.Key("Orrin Mossbrook") }))
	assert(ns.Record("RemoveGuest", sid, o))
	M.Advance(2)
	Main.Render()
end

-- the words asked about on CurseForge: what New List and Remove are for
M.Click(CrownFallMain, "^New List$"); M.Advance(0.2)
check(has(plain(CrownFallDialog), "Every Player in Barrow Deeps goes on it. For a second raid team, make a new List Set instead."), "New List says who goes on it, and what to use for a second team")
CrownFallDialog:Hide()
Main.RemoveAsk(G, sid, pid("Dain Holt")); M.Advance(0.2)
check(has(plain(CrownFallDialog), "from every List in Barrow Deeps? That's Weapon, Armor and Tier."), "Remove names every List they'd be removed from")
CrownFallDialog:Hide()

-- ---------------------------------------------------------------- Move counts only who you see
do
	-- a List where the ones hidden sit between the ones shown: Ada 1, hidden 2 and 3, Bram 4, hidden 5, Cora 6
	local l = G.lists[Main.lid]
	local plan = { "Ada Brightwater", "Dain Holt", "Esme Tarrow", "Bram Oakhart", "Finn Coldwell", "Cora Vell", "Gale Marrow", "Hale Marrow" }
	for i, n in ipairs(plan) do
		local at = E.IndexOf(l.order, pid(n))
		if at ~= i then assert(ns.Record("Move", l.id, pid(n), i - at, "setting up")); M.Advance(2) end
	end
	local function move(who, dir, n)
		Main.Render()
		Main.PlayerMenu(CrownFallMain, G, sid, l.id, pid(who)); M.Advance(0.2)
		pick(dir)
		check(has(plain(CrownFallDialog), "Only the Players on screen count as places."), "Move says which places count while some are hidden")
		CrownFallDialog.fields[1]:Type(tostring(n)); CrownFallDialog.fields[2]:Type("swapped a night")
		M.Click(CrownFallDialog, dir); M.Advance(0.2)
	end
	move("Cora Vell", "^Move up", 1)
	check(E.IndexOf(l.order, pid("Cora Vell")) == 4 and E.IndexOf(l.order, pid("Bram Oakhart")) == 5, "up 1 passes the next one on screen, whoever's hidden between")
	check(last().k == "move" and #last().ch[l.id].b == 3, "the Log's entry holds the places it really moved")
	M.Advance(2)
	move("Ada Brightwater", "^Move down", 9)
	check(E.IndexOf(l.order, pid("Ada Brightwater")) == 5, "more places than there are goes as far as the last one on screen: " .. E.IndexOf(l.order, pid("Ada Brightwater")))
	M.Advance(2)
	Main.filter.everyone[sid] = true
	Main.PlayerMenu(CrownFallMain, G, sid, l.id, pid("Cora Vell")); M.Advance(0.2)
	pick("^Move up")
	check(not has(plain(CrownFallDialog), "Only the Players on screen"), "with everyone shown it's as before")
	CrownFallDialog.fields[2]:Type("back"); M.Click(CrownFallDialog, "^Move up"); M.Advance(0.2)
	check(E.IndexOf(l.order, pid("Cora Vell")) == 2, "one real place: " .. E.IndexOf(l.order, pid("Cora Vell")))
	Main.filter.everyone[sid] = nil
end

-- ---------------------------------------------------------------- on and off from a Player's own menu
Main.PlayerMenu(CrownFallMain, G, sid, Main.lid, pid("Dain Holt")); M.Advance(0.2)
pick("^Add to Raid team 1")
check(E.TeamPlayers(G, tid)[pid("Dain Holt")] and has(table.concat(printed, "\n"), "Added to Raid team 1: Dain Holt."), "Add to Raid team 1, and chat says so")
M.Advance(2)
Main.PlayerMenu(CrownFallMain, G, sid, Main.lid, pid("Dain Holt")); M.Advance(0.2)
pick("^Take off Raid team 1")
check(not E.TeamPlayers(G, tid)[pid("Dain Holt")] and pid("Dain Holt") and G.listSets[sid].members[pid("Dain Holt")], "and Take off, with their spot kept")

-- ---------------------------------------------------------------- the team's page: find, add by rank, someone new
Main.EditTeam(tid); M.Advance(0.2)
check(has(page(), "3 Players"), "its page opens with who's on it")
Main.tm.find = "iris"; text = page()
check(has(text, "Iris Fenn") and not has(text, "Cora Vell"), "Find has the rest of the guild, whatever the case")
check(not has(text, "Add iris"), "a first name alone isn't offered as someone new")
Main.tm.find = "Nell Ashby"; page()
check(#M.Find(CrownFallMain, "^Add Nell Ashby$", "Button") == 1, "a full name nobody has can be added")
M.Click(CrownFallMain, "^Add Nell Ashby$"); M.Advance(0.2)
check(has(page(), "Nell Ashby") and has(page(), "4 Players"), "and is on it")
tick("Nell Ashby")
M.Click(CrownFallMain, "^Add by rank$"); M.Advance(0.2)
local rankName = GuildControlGetRankName(4)
pick("^" .. rankName)
text = page()
check(has(text, "5 Players") and has(text, "Iris Fenn") and has(text, "Kell Dunmar"), "Add by rank adds everyone of a rank")
check(not Main.tm.on[E.Key("Jory Fenn")], "but not an alt whose main has that rank too, by their guild note")
check(not has(plain(CrownFallMain), "Brings"), "nobody picks a character without having alts")

-- saving gives those with no spot one, and says so first
n0 = #G.log
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
text = plain(CrownFallDialog)
check(CrownFallDialog:IsShown() and has(text, "Iris Fenn and Kell Dunmar have no spot on Barrow Deeps yet.") and has(text, "random spot below the team's top 5 on each List"), "saving asks first: who has no spot, where, and what they get")
check(#G.log == n0, "nothing's saved until it's answered")
M.Click(CrownFallDialog, "^Not now$"); M.Advance(0.2)
check(#G.log == n0 and Main.tab == "team" and has(page(), "5 Players"), "Not now goes back to the page as it was")
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
M.Click(CrownFallDialog, "^Save team$"); M.Advance(0.2)
check(E.TeamSize(G, tid) == 5 and pid("Iris Fenn") and pid("Kell Dunmar") and pid("Iris Fenn") ~= pid("Kell Dunmar"), "saved: they're Players now, one each")
local all = true
for _, l in ipairs(E.SetLists(G, sid)) do if not (E.IndexOf(l.order, pid("Iris Fenn")) and E.IndexOf(l.order, pid("Kell Dunmar"))) then all = false end end
check(all, "with a spot on every List")
check(Main.tab == "teams" and has(page(), "5 Players. Used by Barrow Deeps."), "and Raid teams says how many and where it's used")

-- two officers on the same page: only what each changed is saved
Main.EditTeam(tid); M.Advance(0.2)
tick("Bram Oakhart")
assert(ns.Record("SaveTeam", tid, "Raid team 1", { { name = "Gale Marrow", class = "DRUID" } }, {}))
M.Advance(2)
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
check(E.TeamPlayers(G, tid)[pid("Gale Marrow")] and not E.TeamPlayers(G, tid)[pid("Bram Oakhart")], "someone another officer added meanwhile stays on it")
Main.EditTeam(tid); M.Advance(0.2)
n0 = #G.log
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
check(#G.log == n0 and Main.tab == "teams", "saving with nothing changed records nothing")

-- ---------------------------------------------------------------- a List Set from a team
M.Advance(2)
Main.EditTeam(nil); M.Advance(0.2)
check(Main.tm.name == "Raid team 2", "the next one starts as Raid team 2")
Main.tm.name = "raid TEAM 1"; printed = {}
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
check(has(table.concat(printed), "That name is taken.") and E.TeamsInOrder(G)[2] == nil, "two teams can't share a name")
Main.tm.name = "Alts night"
page()
tick("Cora Vell"); tick("Hale Marrow")
check(has(page(), "Also on Raid team 1"), "it says who's on another team too")
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
local t2
for id, t in pairs(G.teams) do if t.name == "Alts night" then t2 = id end end
check(t2 and E.TeamSize(G, t2) == 2, "a second team, sharing someone with the first")
Main.ns = nil
Main.Open("newset"); M.Advance(0.2)
tick("A raid team")
text = page()
check(has(text, "Alts night (2)") and has(text, "Raid team 1 (5)"), "New List Set starts from a raid team, each with how many")
tick("Alts night")
check(has(page(), "Cora Vell, Hale Marrow"), "and shows who that is")
Main.ns.inst, Main.ns.name = { id = 249, name = "Onyxia's Lair" }, "Onyxia, alts"
page()
M.Click(CrownFallMain, "^Create the List Set$"); M.Advance(0.5)
if CrownFallDialog and CrownFallDialog:IsShown() then CrownFallDialog:Hide() end
local s2
for id, s in pairs(G.listSets) do if s.name == "Onyxia, alts" then s2 = id end end
local cnt = 0
for _ in pairs(s2 and G.listSets[s2].members or {}) do cnt = cnt + 1 end
check(s2 and cnt == 2 and E.TeamOf(G, s2) == G.teams[t2], "the List Set has the two of them, and shows that team")
-- a copy keeps the team
M.Advance(2)
Main.ns = nil
Main.Open("newset"); M.Advance(0.2)
local st = Main.ns
st.how, st.from, st.name, st.inst = "copy", s2, "Onyxia copy", { id = 249, name = "Onyxia's Lair" }
page()
M.Click(CrownFallMain, "^Create the List Set$"); M.Advance(0.5)
if CrownFallDialog and CrownFallDialog:IsShown() then CrownFallDialog:Hide() end
local s3
for id, s in pairs(G.listSets) do if s.name == "Onyxia copy" then s3 = id end end
check(s3 and E.TeamOf(G, s3) == G.teams[t2], "a copy of a List Set shows the same team")

-- ---------------------------------------------------------------- another team for a List Set, and none
M.Advance(2)
Main.AssignTeam(s2, tid); M.Advance(0.2)
text = plain(CrownFallDialog)
check(CrownFallDialog:IsShown() and has(text, "Onyxia, alts will only show Raid team 1. Everyone else keeps their spot.") and has(text, "have no spot on Onyxia, alts yet."), "picking a team with people who have no spot asks first")
M.Click(CrownFallDialog, "^Not now$"); M.Advance(0.2)
check(E.TeamOf(G, s2) == G.teams[t2], "Not now leaves it")
printed = {}
Main.AssignTeam(s2, nil); M.Advance(0.2)
check(not E.TeamOf(G, s2) and has(table.concat(printed), "Onyxia, alts shows everyone again."), "no team: it shows everyone again")

-- ---------------------------------------------------------------- someone on the team with no spot: the Lists say so
M.Advance(2)
assert(ns.Record("SaveTeam", tid, "Raid team 1", { { name = "Nell Ashby", class = "MAGE" } }, {}))
Main.sid = sid; Main.lid = nil
Main.Open("lists"); M.Advance(0.2)
check(has(page(), "Nell Ashby has no spot on Barrow Deeps yet. They're on Raid team 1."), "a note on the Lists names them")
M.Click(CrownFallMain, "^Give them a spot$"); M.Advance(0.2)
M.Click(CrownFallDialog, "^Give spots$"); M.Advance(0.2)
check(pid("Nell Ashby") and G.listSets[sid].members[pid("Nell Ashby")] and not has(page(), "has no spot"), "its button gives them one, and the note goes")

-- ---------------------------------------------------------------- the Log, and deleting one
Main.Open("log"); M.Advance(0.2)
text = page()
check(has(text, "New raid team: Alts night, with Cora Vell and Hale Marrow.") and has(text, "Barrow Deeps shows only Raid team 1 now."), "the Log has it in words")
Main.log.find = "Hale"; text = page()
check(has(text, "New raid team: Alts night"), "finding a Player finds the team they were put on")
Main.log.find = ""
Main.Open("teams"); M.Advance(0.2)
local del
for _, b in ipairs(M.Find(CrownFallMain, "^Delete$", "Button")) do del = b end
del:Click(); M.Advance(0.2)
check(has(plain(CrownFallDialog), "Delete Raid team 1? Nobody loses a spot. Barrow Deeps then shows everyone again."), "Delete says what happens and asks")
M.Click(CrownFallDialog, "^Delete$"); M.Advance(0.2)
check(not G.teams[tid] and not E.TeamOf(G, sid), "deleted")
Main.Open("lists"); M.Advance(0.2)
check(not has(page(), "hidden") and #rows() >= 8, "and the List Set shows everyone")
-- a page open on a team someone else deleted
Main.EditTeam(t2); M.Advance(0.2)
assert(ns.Record("DeleteTeam", t2))
page(); printed = {}
M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
check(has(table.concat(printed), "That raid team was deleted."), "saving one that's gone says so")
M.Click(CrownFallMain, "^Cancel$"); M.Advance(0.2)
check(Main.tab == "teams" and has(page(), "No raid teams yet."), "Cancel goes back")
ns.Print = realPrint
check(#M.errors == 0, "no errors: " .. tostring(M.errors[1]))
local _ = C, UI
