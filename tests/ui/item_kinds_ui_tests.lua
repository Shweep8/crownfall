-- Kinds of items per List on screen (decision 108): the New List box checks the kinds of items a List is for, in
-- three columns, with a line under them saying what moves from where (decision 139); a chat line says what changed;
-- Settings > Loot shows each kind's List and changes it. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
SlashCmdList.CROWNFALL("")
Main.sid = sid
Main.Open("lists")
M.Advance(0.2)

local RING = { id = 101, class = 4, sub = 0, loc = "INVTYPE_FINGER", name = "Band of Dusk" }
local function checkFor(label)
	for _, c in ipairs(CrownFallDialog.checks or {}) do
		if c:IsShown() and c.label.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find(label, 1, true) == 1 then return c end
	end
end
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- ---------------------------------------------------------------- New List: tick the kinds it's for
M.Click(CrownFallMain, "^New List$")
check(CrownFallDialog:IsShown(), "New List opens")
local words = M.Texts(CrownFallDialog)
check(words:find("Kinds of items that start on this List:", 1, true), "it asks which kinds of items the List is for")
local function note() return plain(CrownFallDialog.checksNote.text or "") end
check(CrownFallDialog.checksNote:IsShown() and note() == "Leave these unchecked for a List like Off-spec. You can still call any item on it.",
	"before any is checked, the line under them says how they work (decision 139): " .. note())
local ring = checkFor("Rings")
check(ring and plain(ring.label.text) == "Rings", "each kind is its name alone, no (now Armor) (decision 139)")
check(#CrownFallDialog.checks >= #E.ITEM_KINDS, "every kind is there")
-- three columns, down each column first (decision 139)
local function at(label) local c = checkFor(label); local _, x, y = c:GetPoint(1); return x, y end
local x1, y1 = at("One-hand weapons")
local x2, y2 = at("Two-hand weapons")
local x3 = at("Shoulders")
local x4 = at("Feet")
check(x2 == x1 and y2 < y1, "Two-hand weapons under One-hand weapons, down the first column")
check(x3 > x1 and x4 > x3, "in three columns: Shoulders in the second, Feet in the third")
ring:Click()
check(note() == "Rings moves here from Armor.", "checked, the line says what moves from where: " .. note())
checkFor("Trinkets"):Click()
check(note() == "Rings and Trinkets move here from Armor.", "two from one List read as one line: " .. note())
-- How it starts: one of a group, round with a dot, Shuffled to begin with (decision 139)
local starts = {}
for _, c in ipairs(CrownFallDialog.choices) do if c:IsShown() then starts[plain(c.label.text)] = c end end
check(starts["Shuffled"] and starts["Shuffled"]:GetChecked() and starts["Shuffled"].dot:IsShown(), "Shuffled is picked at the start, with its dot")
check(starts["Weapon reversed"] and not starts["Weapon reversed"].dot:IsShown() and starts["Weapon reversed"].tick.alpha == 0,
	"the others are round and empty, no tick")
local _, sx, sy = starts["Shuffled"]:GetPoint(1)
local _, wx, wy = starts["Weapon reversed"]:GetPoint(1)
check(wy == sy and wx > sx, "side by side")
starts["Weapon reversed"]:Click()
check(starts["Weapon reversed"].dot:IsShown() and not starts["Shuffled"].dot:IsShown() and CrownFallDialog.choice == G.lists[E.ListByName(G, sid, "Weapon")].id,
	"a click moves the dot and the pick")
starts["Shuffled"]:Click()
CrownFallDialog.fields[1]:Type("Jewelry")
local before = #M.printed
M.Click(CrownFallDialog, "^Make the List$")
M.Advance(0.2)
local jewelry = E.ListByName(G, sid, "Jewelry")
check(jewelry ~= nil, "the List is made")
check(G.settings.kinds.ring and G.settings.kinds.ring.list == "Jewelry" and G.settings.kinds.trinket.list == "Jewelry", "rings and trinkets go to it")
check(not G.settings.kinds.neck, "unticked kinds stay where they were")
local said
for i = before + 1, #M.printed do if M.printed[i]:find("Rings and Trinkets go to the Jewelry List now. Before, they went to Armor.", 1, true) then said = true end end
check(said, "a chat line says what changed and where they went before")
check(Main.ListFor({ key = "k1", item = RING }) == jewelry, "a ring up for bids goes to Jewelry")

-- a second New List shows where rings go now
M.Click(CrownFallMain, "^New List$")
checkFor("Rings"):Click()
check(note() == "Rings moves here from Jewelry.", "the next New List says Rings are on Jewelry now: " .. note())
M.Click(CrownFallDialog, "^Cancel$")

-- ---------------------------------------------------------------- Settings > Items: each kind's List
-- the mock lays nothing out, so give the page the room the game's window has at its usual size
CrownFallMain.left.scroll:SetWidth(900)
Main.Open("settings", "lc")
M.Advance(0.2)
local page = M.Texts(CrownFallMain)
-- decision 138 (Shweep, 8 Dec: "I feel like Kinds of Items can be made to look much better and easier to understand,
-- and it uses up a ton of space how it's shown", then "B is so much better"): three columns, a dropdown each
check(page:find("Kinds of items", 1, true) and page:find("Which List each kind of item goes to.", 1, true),
	"Settings > Loot has Kinds of items, with one short line")
check(not page:find("(usual)", 1, true) and not page:find("set by", 1, true) and #M.Find(CrownFallMain, "^Change%.%.%.$", "Button") == 0,
	"no (usual), set by or Change... on every row")
local UIk = ns.UI
local dds, ys = {}, {}
for _, btn in ipairs(M.Find(CrownFallMain, "^%a+$", "Button")) do
	if btn.icon and btn.icon:IsShown() and btn.icon.texture == UIk.ICON.down and btn:GetWidth() == 96 then
		dds[#dds + 1] = btn
		ys[btn.points[1][5]] = true
	end
end
local nrows = 0
for _ in pairs(ys) do nrows = nrows + 1 end
check(#dds == #E.ITEM_KINDS, "a dropdown for each kind: " .. #dds)
check(nrows == 6, "in three columns, six rows: " .. nrows)
-- decision 144 (Shweep, 8 Dec: "can we add some vertical break between columns, lighter color than the horizontal
-- lines?"): a thin line down the middle of each gap between columns, from the first row to the last, in a softer grey
do
	local lines, seen = {}, {}
	local function walk(f)
		if not f.shown or seen[f] then return end
		seen[f] = true
		for _, r in ipairs(f.regions) do
			if r.shown ~= false and r.w == 1 and (r.h or 0) > 100 and r.texture == "Interface\\Buttons\\WHITE8X8" then lines[#lines + 1] = r end
		end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(CrownFallMain)
	check(#lines == 2, "two upright lines, one between each pair of columns: " .. #lines)
	local cols = {}
	for _, d in ipairs(dds) do cols[d.points[1][4]] = true end
	local xs = {}
	for x in pairs(cols) do xs[#xs + 1] = x end
	table.sort(xs)
	local top, bottom = math.huge, -math.huge
	for _, d in ipairs(dds) do top = math.min(top, -d.points[1][5]); bottom = math.max(bottom, -d.points[1][5]) end
	table.sort(lines, function(a, b) return a.points[1][4] < b.points[1][4] end)
	for k, l in ipairs(lines) do
		local lx, ly = l.points[1][4], l.points[1][5]
		check(xs[k] and xs[k + 1] and lx > xs[k] + 96 and lx < xs[k + 1] - 100,
			"line " .. k .. " sits in the gap after column " .. k .. "'s dropdowns, before column " .. (k + 1) .. "'s names")
		check(-ly <= top and -ly + l.h >= bottom + 20, "line " .. k .. " runs from the first row to the last")
		local c, sep, fill = l.color or {}, UIk.T.sep, UIk.T.row
		check(c[1] and c[1] < sep[1] and c[1] > fill[1], "line " .. k .. " is fainter than the lines between rows")
	end
end
local ringDD = M.Find(CrownFallMain, "^Jewelry$", "Button")[1]
check(ringDD and ringDD.colors and ringDD.colors.text == UIk.T.gold, "a kind moved off its usual List shows its List in gold")
check(ringDD and ringDD.tipText and ringDD.tipText:find("Its usual List is Armor. Ada Brightwater moved it here,", 1, true),
	"and its tooltip says who moved it: " .. tostring(ringDD and ringDD.tipText))
local armorDD = M.Find(CrownFallMain, "^Armor$", "Button")[1]
check(armorDD and armorDD.colors == nil and armorDD.tipText == nil, "one on its usual List is plain, with no tooltip")
ringDD:Click()
local ringMenu = M.Texts(CrownFallMenu)
check(ringMenu:find("Rings", 1, true) and ringMenu:find("Armor (usual)", 1, true), "its menu names the kind and marks the usual List")
local jw = M.Find(CrownFallMenu, "^Jewelry$", "CheckButton")[1]
check(jw and jw:GetChecked(), "with the List it's on now picked")
M.Click(CrownFallMenu, "^Armor %(usual%)$")
M.Advance(0.2)
check(not G.settings.kinds.ring, "rings go back to Armor")
check(C.Describe(G, G.log[#G.log]) == "Rings go back to their usual List. Before, they went to Jewelry.", "and the Log says so")
check(Main.ListFor({ key = "k2", item = RING }) == E.ListByName(G, sid, "Armor"), "a ring goes to Armor again")
