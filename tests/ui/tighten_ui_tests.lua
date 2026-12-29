-- Decision 139 (Shweep, 8 Dec: "anything else you think we can tighten and make look better?", then "yes mockups of
-- all" and "all 7, build"): help that's always the same sits in an (i); Attendance takes one line per player unless
-- there's something to say; the Log names who recorded an entry on its title line and lists attendance by status;
-- Guild settings say the lock once; Loot has one box for an item; a box's one-of-a-group choices are round with a dot;
-- the Log's Filter looks like the Lists'. A raider's "among Present" is in raider_tests. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" }, { "Finn", "Marsh", "HUNTER" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main, UI = ns.Engine, ns.Codec, ns.Main, ns.UI
local G = ns.Guild()

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function walk(root, fn)
	local seen = {}
	local function w(f)
		if not f.shown or seen[f] then return end
		seen[f] = true
		fn(f)
		for _, c in ipairs(f.children) do w(c) end
		if f.child then w(f.child) end
	end
	w(root)
end
local function shownTextures(root, path)
	local n = 0
	walk(root, function(f) for _, r in ipairs(f.regions) do if r.shown ~= false and r.texture == path then n = n + 1 end end end)
	return n
end
local function count(s, word) local _, n = s:gsub(word, ""); return n end
local function texts() return M.Texts(CrownFallMain) end
local function tips() return M.Tips(CrownFallMain) end

Main.Open("newset")
Main.ns.name = "Deadmines"
Main.ns.how = "paste"
Main.ns.text = "Ada Brightwater\nBram Oakhart\nCora Vell\nDain Holt\nEsme Quill\nFinn Marsh"
Main.Render()
M.Click(CrownFallMain, "^Create the List Set$")
M.Advance(0.2)
local sid = E.SetByName(G, "Deadmines")
check(sid ~= nil, "a List Set to work with")

-- ---------------------------------------------------------------- Guild settings before a Raid: no lock
Main.Open("settings", "guild")
M.Advance(0.2)
check(texts():find("Only officers can change these.", 1, true), "one short line at the top says who changes these")
check(not texts():find("Every change goes in the Log", 1, true), "the rest isn't a line on the page")
check(tips():find("Every change goes in the Log, and every officer gets it.", 1, true)
	and tips():find("lock while a Raid is running, so each Raid keeps the same rules start to finish.", 1, true),
	"it's in the (i) beside it, with when they lock")
check(shownTextures(CrownFallMain, UI.ICON.lock) == 0, "no Raid, no lock")

-- ---------------------------------------------------------------- Start Raid
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Start Raid on Deadmines$")
M.Advance(0.5)
local r = ns.Raid.Mine()
check(r ~= nil, "my Raid is running")
local function pid(name) return E.PlayerOfChar(G, name) end

-- ---------------------------------------------------------------- Guild settings during it: the lock, once
Main.Open("settings", "guild")
M.Advance(0.2)
check(count(texts(), "Locked while your Raid is running%. Change these after End Raid%.") == 1, "the lock is said once, at the top")
check(not texts():find("Only officers can change these.", 1, true), "in place of who changes these")
check(shownTextures(CrownFallMain, UI.ICON.lock) == 3, "a lock at the top and on Officers and Lists and Loot and bids ("
	.. shownTextures(CrownFallMain, UI.ICON.lock) .. ")")
check(texts():find("Change these any time.", 1, true), "Missed weeks and Guests still say they change any time")

-- ---------------------------------------------------------------- Attendance: one line per player
-- the group's copies have said their versions (decision 178), so no "No CrownFall" line comes into it
for key in pairs(ns.Raid.Group()) do ns.Sync.peers[key] = ns.VERSION end
Main.Open("attendance")
M.Advance(0.2)
local function rows()
	local out = {}
	walk(CrownFallMain, function(f)
		if f.seg and f.sub and f.name then out[plain(f.name.text):match("^(%S+ %S+)")] = f end
	end)
	return out
end
local rs = rows()
check(rs["Bram Oakhart"] and plain(rs["Bram Oakhart"].sub.text) == "" and rs["Bram Oakhart"].h == 36,
	"Present in the raid group goes without saying: one line")
check(rs["Finn Marsh"] and plain(rs["Finn Marsh"].sub.text) == "" and rs["Finn Marsh"].h == 36, "Absent outside it too")
check(not texts():find("In the raid group", 1, true) and not texts():find("Not in the raid group", 1, true), "no line repeats the status")
ns.Record("SetStatus", r.id, { [pid("Finn Marsh")] = "P", [pid("Bram Oakhart")] = "A" })
M.Advance(0.2)
Main.Render()
rs = rows()
check(plain(rs["Finn Marsh"].sub.text) == "Not in the raid group" and rs["Finn Marsh"].h == 46, "Present outside the group says so")
check(rs["Finn Marsh"].sub.text:find("|c", 1, true), "in amber")
check(plain(rs["Bram Oakhart"].sub.text) == "In the raid group", "and Absent in the group says so")
ns.Record("SetStatus", r.id, { [pid("Dain Holt")] = "W" })
M.Advance(0.2)
Main.Render()
check(plain(rows()["Dain Holt"].sub.text) == "In the raid group", "the Waitlist in the group says so too")

-- ---------------------------------------------------------------- the Log
Main.Open("log")
M.Advance(0.2)
check(not texts():find("recorded by", 1, true), "no recorded by line under each entry")
check(texts():find("\nby Ada Brightwater", 1, true), "who recorded it is on the title line")
check(not texts():find("Every change from both groups", 1, true) and tips():find("Every change from both groups, one night at a time.", 1, true)
	and tips():find("Times follow your game clock", 1, true), "what the Log is goes in the (i) beside Find")
local att = {}
for _, e in ipairs(G.log) do if e.k == "attendance" then att[#att + 1] = C.Describe(G, e) end end
check(att[1] == "Marked Present: Ada Brightwater, Cora Vell, Dain Holt, Esme Quill." or
	att[1] == "Marked Present: Ada Brightwater, Bram Oakhart, Cora Vell, Dain Holt, Esme Quill.", "Start Raid's line names each once: " .. tostring(att[1]))
check(att[#att - 1] == "Marked Present: Finn Marsh. Marked Absent: Bram Oakhart.", "one line per status, Present first: " .. tostring(att[#att - 1]))
check(att[#att] == "Marked Waitlist: Dain Holt.", "the Waitlist: " .. tostring(att[#att]))
check(texts():find("Marked Present: Finn Marsh. Marked Absent: Bram Oakhart.", 1, true), "as the Log shows it")
check(C.Describe(G, { k = "attendance", st = { [pid("Cora Vell")] = "Z" } }) == "Marked Z: Cora Vell.", "a status this copy doesn't know reads as it came")
local logFilter = M.Find(CrownFallMain, "^Filter", "Button")[1]
check(logFilter and logFilter.style == "ghost", "the Log's Filter looks like the Lists' (" .. tostring(logFilter and logFilter.style) .. ")")
ns.Record("SetStatus", r.id, { [pid("Finn Marsh")] = "A", [pid("Bram Oakhart")] = "P", [pid("Dain Holt")] = "P" })
M.Advance(0.2)

-- ---------------------------------------------------------------- Lists and Loot
Main.Open("lists")
M.Advance(0.2)
local listFilter = M.Find(CrownFallMain, "^Filter", "Button")[1]
check(listFilter and listFilter.style == "ghost", "the Lists' Filter")
check(tips():find("Bidders come from the call for bids. Change anyone's status in Attendance.", 1, true), "where bidders come from is in an (i)")
check(not texts():find("Bidders come from the call", 1, true), "not a line under the List names")
local link = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
ns.Raid.AddByHand(link)
M.Advance(0.5)
Main.Render()
check(tips():find("Items are awarded one at a time, in the order they dropped.", 1, true), "the loot order is in the Loot heading's (i)")
check(not texts():find("Items are awarded one at a time", 1, true), "not a line under it")
check(not texts():find("Award Without Suicide is for passed", 1, true), "the Award Without Suicide line is gone")
local aws = M.Find(CrownFallMain, "^Award Without Suicide$", "Button")[1]
check(aws and aws.tipText and aws.tipText:find("Award Without Suicide is for passed or sharded items.", 1, true), "its tooltip says it")
-- its box: three round choices side by side, none picked
aws:Click()
M.Advance(0.1)
local ch = {}
for _, c in ipairs(CrownFallDialog.choices) do if c:IsShown() then ch[#ch + 1] = c end end
check(#ch == 3, "Passed, Sharded and Other")
local round, empty, row = true, true, true
local _, _, y1 = ch[1]:GetPoint(1)
for _, c in ipairs(ch) do
	if c.tick.alpha ~= 0 then round = false end
	if c:GetChecked() or c.dot:IsShown() then empty = false end
	local _, _, y = c:GetPoint(1)
	if y ~= y1 then row = false end
end
check(round and empty and row, "round with no tick, none picked, on one line")
ch[2]:Click()
check(ch[2].dot:IsShown() and not ch[1].dot:IsShown() and CrownFallDialog.choice == "Sharded", "a click picks one, with its dot")
M.Click(CrownFallDialog, "^Cancel$")
-- with a call open, why Award waits stays on the page
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
check(texts():find("You can award once the call closes.", 1, true), "Award waits says why it's greyed")
M.Click(CrownFallMain, "^Close now$")
M.Advance(0.3)

-- ---------------------------------------------------------------- Settings > Loot: one box for an item
Main.Open("settings", "lc")
M.Advance(0.2)
check(texts():find("Add an item", 1, true), "Add an item at the top")
check(#M.Find(CrownFallMain, "^Make it LC$", "Button") == 1 and #M.Find(CrownFallMain, "^Always include$", "Button") == 1
	and #M.Find(CrownFallMain, "^Always skip$", "Button") == 1, "with Make it LC, Always include and Always skip, once each")
check(#M.Find(CrownFallMain, "^Mark LC$", "Button") == 0 and not texts():find("Mark an item LC", 1, true) and not texts():find("Add one:", 1, true),
	"the two boxes it replaces are gone")
check(tips():find("LC means loot council", 1, true) and tips():find("Legendary items are LC too", 1, true), "LC items' help is in its (i)")
check(tips():find("Loot at Rare or better joins the loot queue, as set on the Guild tab.", 1, true), "Loot exceptions' help in its (i)")
check(not texts():find("LC means loot council", 1, true) and not texts():find("as set on the Guild tab", 1, true), "neither is a paragraph on the page")
local box
walk(CrownFallMain, function(f) if f.purpose == "special item" then box = f end end)
check(box ~= nil, "the box")
-- (Cruel Barb's call opened, so it stays as it is until its Award; a cloak, then)
local cloak = M.Item(6202, "Silky Cloak", 2, 4, 1, "INVTYPE_CLOAK")
M.cursor = { id = 6202, link = cloak }
box:GetScript("OnReceiveDrag")(box)
M.Advance(0.1)
check(Main.itemText == cloak and M.cursor == nil, "a dragged item fills the box")
check(G.lcItems["6202"] == nil, "and waits for a button")
M.Click(CrownFallMain, "^Make it LC$")
M.Advance(0.2)
check(G.lcItems["6202"] ~= nil and Main.itemText == "", "Make it LC marks it, and the box empties")
M.Item(7080, "Essence of Water", 4, 7, 0, "")
Main.itemText = "7080"
M.Click(CrownFallMain, "^Always skip$")
M.Advance(0.2)
check(G.lootRules["7080"] and G.lootRules["7080"].mode == "never", "Always skip from the same box")
Main.itemText = "99999999"
M.Click(CrownFallMain, "^Always include$")
M.Advance(0.2)
check(G.lootRules["99999999"] == nil and M.printed[#M.printed]:find("There's no item with that ID or link", 1, true), "a mistyped ID is refused")

-- ---------------------------------------------------------------- Add someone: its choices are round too
Main.Open("attendance")
M.Advance(0.2)
M.Click(CrownFallMain, "^Add someone")
M.Advance(0.1)
local two = {}
for _, c in ipairs(CrownFallDialog.choices) do if c:IsShown() then two[#two + 1] = c end end
local _, xa, ya = two[1]:GetPoint(1)
local _, xb, yb = two[2]:GetPoint(1)
check(#two == 2 and two[1].tick.alpha == 0 and ya == yb and xb > xa, "Present and Waitlist, round, side by side")
M.Click(CrownFallDialog, "^Cancel$")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
