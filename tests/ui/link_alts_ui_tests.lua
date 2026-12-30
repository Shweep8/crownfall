-- Decision 219 (a player on CurseForge couldn't link most of their alts; Shweep, 30 Dec: "one officer able to link them
-- and make it very obvious in the log"): linking an alt who's on the Lists as their own Player, from Characters and from
-- Attendance: it says which spots go first, the Log shows it in amber with Worth a look and an Undo, and what can't be
-- linked says why. Ada is the guild master. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dell", "Marrow", "HUNTER" }, { "Emmy", "Vell", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Dell", "Marrow", "HUNTER" } })
M.instance = nil
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
local function who(n) return { name = n, class = ns.roster[E.Key(n)].class } end
local sid = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil,
	{ who("Ada Brightwater"), who("Bram Oakhart"), who("Emmy Vell"), who("Cora Vell") }, "paste").set.id
local two = ns.Record("CreateSet", "Barrow Deeps", { id = 9010, name = "Barrow Deeps" }, nil, { who("Dell Marrow"), who("Ada Brightwater") }, "paste").set.id
Main.sid = sid
M.Advance(1)
local win
local function has(f, s) return M.Texts(f):find(s, 1, true) ~= nil end
local function plain(f, s) return M.Texts(f):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find(s, 1, true) ~= nil end
local function click(p, root) M.Click(root or win, p); M.Advance(0.2) end
local function pid(n) return E.PlayerOfChar(G, n) end
local function order(s, l) return C.ListText(G, E.ListByName(G, s, l or "Weapon")):gsub("^[^\n]*\n", ""):gsub("\n", ", ") end
local function printed() local s = table.concat(M.printed, "\n"); M.printed = {}; return s end
local function characters(n)
	Main.Open("lists"); M.Advance(0.2)
	win = CrownFallMain
	Main.PlayerMenu(win, G, sid, E.ListByName(G, sid, "Weapon"), pid(n)); M.Advance(0.2)
	click("^Characters%.%.%.$", CrownFallMenu)
end

-- ---------------------------------------------------------------- from Characters: asked first
characters("Cora Vell")
CrownFallDialog.fields[1]:Type("Emmy Vell")
local n = #G.log
click("^Link$", CrownFallDialog)
local d = CrownFallDialog
check(d:IsShown() and #G.log == n, "Link asks before anything happens")
check(has(d, "Emmy Vell is on your Lists as their own Player. Link them to Cora Vell?"), "it says who")
local tier = E.IndexOf(G.lists[E.ListByName(G, sid, "Tier")].order, pid("Emmy Vell"))
check(has(d, "This removes Emmy Vell's own spots:") and has(d, "Onyxia's Lair") and has(d, "Weapon 3rd, Armor 2nd, Tier " .. C.Ordinal(tier)), "which spots go")
check(has(d, "Cora Vell keeps their own spots.") and not has(d, "Barrow Deeps"), "that the main keeps theirs, and nothing about other List Sets")
check(has(d, "Everyone can see this in the Log, and an officer can undo it there."), "and where to take it back")
click("^Cancel$", d)
check(#G.log == n and pid("Emmy Vell") ~= pid("Cora Vell"), "Cancel: nothing happened")
characters("Cora Vell")
CrownFallDialog.fields[1]:Type("emmy vell")
click("^Link$", CrownFallDialog)
click("^Link and remove spots$", CrownFallDialog)
local e = G.log[#G.log]
check(e.k == "link" and #G.log == n + 1 and pid("Emmy Vell") == pid("Cora Vell"), "one press, one officer: linked")
check(order(sid) == "1. Ada Brightwater, 2. Bram Oakhart, 3. Cora Vell", "Cora keeps their spots: " .. order(sid))
check(not CrownFallDialog:IsShown() and printed() == "", "and nothing to complain about")

-- ---------------------------------------------------------------- the Log
Main.Open("log"); M.Advance(0.2)
win = CrownFallMain
check(has(win, "Alt linked, their own spots removed") and has(win, "Emmy Vell linked as an alt of Cora Vell."), "the Log has its own heading for it")
local amber = ns.UI.Color("x", ns.UI.T.amber):match("^|c%x+")
check(has(win, amber .. "Emmy Vell's own spots on Onyxia's Lair were removed: Weapon 3rd, Armor 2nd, Tier " .. C.Ordinal(tier) .. ".|r"), "with what was removed in amber, on its own line")
local function tags(s) return select(2, M.Texts(win):gsub(s, "")) end
check(tags("Worth a look") == 1, "marked Worth a look")
Main.log.marked = true; Main.Dirty(); M.Advance(0.2)
check(has(win, "Alt linked, their own spots removed") and not has(win, "New List Set Barrow Deeps"), "and found by that filter")
Main.log.marked = false; Main.log.list = "Armor"; Main.Dirty(); M.Advance(0.2)
check(has(win, "Alt linked, their own spots removed"), "under each List it changed")
Main.ClearLogFilters(); Main.log.find = "emmy"; Main.Dirty(); M.Advance(0.2)
check(has(win, "Alt linked, their own spots removed"), "and by the alt's name")
Main.ClearLogFilters(); M.Advance(0.2)

-- ---------------------------------------------------------------- Unlink says it doesn't bring the spots back; Undo does
characters("Cora Vell")
for _, c in ipairs(CrownFallDialog.choices) do if c.label:GetText() == "Emmy Vell" then c:Click() end end
click("^Unlink$", CrownFallDialog)
check(has(CrownFallDialog, "This doesn't bring back Emmy Vell's own spots. To do that, undo the link in the Log instead."), "Unlink points at the Undo")
click("^Keep it$", CrownFallDialog)
Main.Open("log"); M.Advance(0.2)
click("^Undo$")
check(has(CrownFallDialog, "Please confirm you want to undo this link. This will unlink Emmy Vell from Cora Vell and give Emmy Vell their own spots on the Lists back."), "Undo says what it does")
click("^Undo$", CrownFallDialog)
check(order(sid) == "1. Ada Brightwater, 2. Bram Oakhart, 3. Emmy Vell, 4. Cora Vell" and pid("Emmy Vell") ~= pid("Cora Vell"), "back as they were: " .. order(sid))
M.Advance(0.2)
check(has(win, "(undone)") and #M.Find(win, "^Undo$", "Button") == 0, "the entry says undone, with nothing left to undo")

-- ---------------------------------------------------------------- what can't be linked says why, and the form stays
ns.Record("Link", pid("Bram Oakhart"), "Bramble Oakhart", "WARRIOR"); M.Advance(0.2)
printed()
characters("Cora Vell")
CrownFallDialog.fields[1]:Type("Bramble Oakhart")
click("^Link$", CrownFallDialog)
local said = printed()
check(said:find("Bramble Oakhart is linked to Bram Oakhart. Unlink them there first.", 1, true) and CrownFallDialog:IsShown(), "someone else's alt: " .. said)
CrownFallDialog:Hide()

-- ---------------------------------------------------------------- Attendance: someone here who isn't on tonight's Lists, with spots elsewhere
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
ns.Raid.Start(sid); M.Advance(1)
characters("Bram Oakhart")
CrownFallDialog.fields[1]:Type("Emmy Vell")
click("^Link$", CrownFallDialog)
said = printed()
check(said:find("They have their own spots on a List Set with a Raid running. Link them once the Raid ends.", 1, true) and CrownFallDialog:IsShown(), "tonight's Lists don't change under a Raid: " .. said)
CrownFallDialog:Hide()
Main.Open("attendance"); M.Advance(0.2)
check(plain(win, "Dell Marrow is in the raid group and isn't on your Lists."), "Dell is here, on Barrow Deeps only")
click("^Link as an alt%.%.%.$")
CrownFallDialog.fields[1]:Type("Cora Vell")
click("^Link$", CrownFallDialog)
check(has(CrownFallDialog, "Dell Marrow is on your Lists as their own Player. Link them to Cora Vell?")
	and has(CrownFallDialog, "Cora Vell isn't on these Lists, so they take Dell Marrow's spots:") and has(CrownFallDialog, "Barrow Deeps")
	and not has(CrownFallDialog, "This removes"), "it asks here too, and Cora takes the spots")
check(#M.Find(CrownFallDialog, "^Link and remove spots$", "Button") == 0, "with nothing removed, the button is just Link")
click("^Link$", CrownFallDialog)
check(pid("Dell Marrow") == pid("Cora Vell") and order(two) == "1. Cora Vell, 2. Ada Brightwater", "linked: " .. order(two))
check(plain(win, "Cora Vell joined the raid group at") and plain(win, "on their alt Dell Marrow."), "and Cora, Absent until now, gets the Mark Present prompt")
click("^Mark Present$")
check(ns.Raid.Mine().status[pid("Cora Vell")] == "P", "which marks them Present")

-- ---------------------------------------------------------------- a raider sees it in the Log, without an Undo
ns.Raid.End(ns.Raid.Mine().id, "end"); M.Advance(1)
Main.Open("log"); M.Advance(0.2)
check(has(win, "Alt linked, their spots moved to the main") and #M.Find(win, "^Undo$", "Button") >= 1, "an officer can undo it")
ns.AmOfficer = function() return false end
Main.Render(); M.Advance(0.2)
check(has(win, "Alt linked, their spots moved to the main") and tags("Worth a look") >= 1 and #M.Find(win, "^Undo$", "Button") == 0, "a raider sees all of it, but no Undo")
for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
