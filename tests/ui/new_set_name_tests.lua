-- Decision 155 (Shweep, 9 Dec: "one change I think we need to tweak is the list set name and picking a raid.. and the
-- description under that button that feel redundant. Should it be List Set name? should it maybe be after the button so
-- it can somewhat autofill listset name with the name of the raid and let you modify that if you wish?", then "and maybe
-- an hr above "start from""): New List Set asks for the Raid first, then the List Set name, which fills in with the
-- raid's name (a free one: 2, 3 and so on after it when a List Set has that name) and follows the raid until you type
-- your own. No line under the Raid button: what the pick does is its tooltip. A line above Start from.
-- Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.instance = nil
local _, ns = client.Start()
local E, Main = ns.Engine, ns.Main
local G = ns.Guild()
local T = ns.UI.T
SlashCmdList.CROWNFALL("")

local function texts() return M.Texts(CrownFallMain) end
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
local function lastY(r) local p = r.points[#r.points]; return p and p[5] end
-- the page's text with these words, and how far down it sits
local function textAt(str)
	local found
	walk(CrownFallMain, function(f)
		for _, r in ipairs(f.regions) do if r.shown and r.text == str then found = r end end
	end)
	return found and lastY(found)
end
local function nameBox()
	local box
	walk(CrownFallMain, function(f) if f.purpose == "set name" then box = f end end)
	return box
end
local function typeName(t)
	local box = nameBox()
	box:SetText(t)
	box:GetScript("OnTextChanged")(box, true)
	Main.Render()
end
local function pick(raid)
	local btn = M.Find(CrownFallMain, "^Pick a raid$", "Button")[1]
	if not btn then
		for _, b in ipairs(M.Find(CrownFallMain, ".", "Button")) do if b.tipText and b.tipText:find("picks this List Set", 1, true) then btn = b end end
	end
	btn:Click()
	M.Click(CrownFallMenu, "^" .. raid:gsub("%p", "%%%0") .. "$")
	if CrownFallMenu:IsShown() then CrownFallMenu:Hide() end
	Main.Render()
end
local function newSet()
	Main.ns = nil
	Main.Open("newset")
	Main.ns.how = "paste"
	Main.ns.text = "Ada Brightwater\nBram Oakhart\nCora Vell"
	Main.Render()
end

-- ---------------------------------------------------------------- the order: Raid, then List Set name, a line, Start from
newSet()
local raidY, nameY, startY = textAt("Raid"), textAt("List Set name"), textAt("Start from")
check(raidY and nameY and startY and raidY > nameY and nameY > startY, "Raid first, then List Set name, then Start from")
check(not textAt("Name"), "the label says List Set name, not Name")
local box = nameBox()
check(box and lastY(box) < nameY and lastY(box) > startY, "the name box sits under its label, above Start from")
local rule
walk(CrownFallMain, function(f)
	for _, r in ipairs(f.regions) do
		if r.shown and r.h == 1 and r.w and lastY(r) and lastY(r) < lastY(box) and lastY(r) > startY then rule = r end
	end
end)
check(rule ~= nil, "a line between the name box and Start from")
check(rule and rule.color and math.abs(rule.color[1] - T.sep[1]) < 0.001, "in the page's soft line colour")

-- ---------------------------------------------------------------- no line under the Raid button: its tooltip says it
check(not texts():find("Pick the raid it's for.", 1, true), "no Pick the raid it's for. under the button that says Pick a raid")
local btn = M.Find(CrownFallMain, "^Pick a raid$", "Button")[1]
check(btn and btn.tipText == "The raid it's for. Starting a Raid there picks this List Set.", "the button's tooltip says what the pick does")
check(box.hintText == "Fills in when you pick a raid" and box.hint:IsShown(), "the empty name box says it fills in when you pick a raid")

-- ---------------------------------------------------------------- the name fills in from the raid, and follows it
check(Main.ns.name == "" and nameBox():GetText() == "", "before a raid is picked, the name is empty")
pick("Hyjal Summit")
check(Main.ns.name == "Hyjal Summit" and nameBox():GetText() == "Hyjal Summit", "picking Hyjal Summit fills in its name")
btn = M.Find(CrownFallMain, "^Hyjal Summit$", "Button")[1]
check(btn and btn.tipText == "Starting a Raid in Hyjal Summit picks this List Set.", "the button's tooltip names the raid")
check(not texts():find("picks this List Set.", 1, true), "and no line under it says so")
pick("Onyxia's Lair")
check(nameBox():GetText() == "Onyxia's Lair", "picking another raid: the name follows it")

-- ---------------------------------------------------------------- your own name stays
typeName("Ony main group")
pick("Barrow Deeps")
check(Main.ns.name == "Ony main group" and nameBox():GetText() == "Ony main group", "a name you typed stays when the raid changes")
typeName("")
check(Main.ns.name == "Barrow Deeps" and nameBox():GetText() == "Barrow Deeps", "empty it, and it follows the raid again")

-- ---------------------------------------------------------------- Create with the filled-in name
M.Click(CrownFallMain, "^Create the List Set$")
local made = Main.made and G.listSets[Main.made.sid]
check(made and made.name == "Barrow Deeps" and made.inst and made.inst.name == "Barrow Deeps", "Create makes Barrow Deeps for Barrow Deeps")

-- ---------------------------------------------------------------- a name a List Set has: 2, 3 after it
newSet()
pick("Barrow Deeps")
check(nameBox():GetText() == "Barrow Deeps 2", "Barrow Deeps is taken, so the name is Barrow Deeps 2")
M.Click(CrownFallMain, "^Create the List Set$")
local two = Main.made and G.listSets[Main.made.sid]
check(two and two.name == "Barrow Deeps 2", "and Create makes it")
check(E.FreeSetName(G, "Barrow Deeps") == "Barrow Deeps 3", "the next one is Barrow Deeps 3")
check(E.FreeSetName(G, "  barrow deeps  ") == "barrow deeps 3", "spaces and letter case don't fool it")
check(E.FreeSetName(G, "Hyjal Summit") == "Hyjal Summit", "a free name is kept as it is")
check(E.FreeSetName(G, "") == nil and E.FreeSetName(G, nil) == nil, "no name, nothing")

-- ---------------------------------------------------------------- copying, and standing in a raid
newSet()
Main.ns.how = "copy"
Main.ns.from = made.id
Main.Render()
check(nameBox():GetText() == "Barrow Deeps 3", "a copy of Barrow Deeps is for Barrow Deeps, named Barrow Deeps 3")
M.instance = { name = "Hyjal Summit", type = "raid", id = 2955 }
newSet()
check(nameBox():GetText() == "Hyjal Summit", "standing in Hyjal Summit, the name is Hyjal Summit")
M.instance = nil
