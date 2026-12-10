-- Decision 131 (Shweep, 8 Dec: "filter dropdown could use a cleanup"). The Log's Filter menu: Show at the top with the
-- on-or-off choices, then Kind of entry and List as round choices of one, and Clear filters once anything is on. The
-- Lists' Filter menu: a choice that can't apply says why in a few words, and a count of none isn't shown. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
local _, ns = client.Start()
local Main = ns.Main
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
Main.sid = ns.Record("CreateSet", "Molten Core", nil, nil, names, "paste").set.id
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

-- a shown line of words in a frame (a heading is words on the page, not a frame of its own)
local function words(root, text)
	if not root.shown then return nil end
	for _, r in ipairs(root.regions) do if r.shown and r.text == text then return r end end
	for _, c in ipairs(root.children) do local hit = words(c, text); if hit then return hit end end
end

-- ---------------------------------------------------------------- the Log's menu
Main.Open("log")
M.Advance(0.2)
Main.LogMenu(CrownFallMain)
local show = words(CrownFallMenu, "Show")
check(show ~= nil, "a Show heading")
local just = M.Find(CrownFallMenu, "^Just me$", "CheckButton")[1]
local every = M.Find(CrownFallMenu, "^Every night$", "CheckButton")[1]
local hide = M.Find(CrownFallMenu, "^Hide undone entries$", "CheckButton")[1]
local kind = words(CrownFallMenu, "Kind of entry")
local function y(f) local p = f and f.points[1]; return p and p[#p] or 0 end
check(show and just and every and hide and kind, "Show, its choices and Kind of entry are there")
check(y(show) > y(just) and y(just) > y(every) and y(every) > y(hide) and y(hide) > y(kind),
	"Just me, Only my groups, Every night and Hide undone entries sit under Show, above Kind of entry")
check(words(CrownFallMenu, " ") == nil, "no blank heading")
local all = M.Find(CrownFallMenu, "^Everything$", "CheckButton")[1]
local awards = M.Find(CrownFallMenu, "^Awards$", "CheckButton")[1]
check(all and all.shape.r == 8 and all.dot:IsShown(), "Kind of entry's choices are round, with a dot on the one picked")
check(awards and not awards.dot:IsShown() and awards.tick.alpha == 0, "the others are empty circles, with no tick")
check(just and just.shape.r == 3 and not just.dot:IsShown(), "Show's choices stay square boxes")
-- decision 135: the dot inside a round choice is one round image too, in the same purple as before
do
	local T, UI = ns.UI.T, ns.UI
	local d = all.dot
	local c = d.tex and d.tex.color or {}
	check(d:GetWidth() == d:GetHeight() and d.tex and d.tex.texture == UI.ICON.disc and d.tex.snap == false,
		"the picked choice's dot is one round image, as wide as it's tall")
	check(math.abs((c[1] or -1) - T.gem2[1]) < 0.01 and math.abs((c[2] or -1) - T.gem2[2]) < 0.01
		and math.abs((c[3] or -1) - T.gem2[3]) < 0.01, "in the same purple as before")
end
local everyList = M.Find(CrownFallMenu, "^Every List$", "CheckButton")[1]
check(everyList and everyList.shape.r == 8, "List's choices are round too")
check(#M.Find(CrownFallMenu, "^Clear filters$", "Button") == 0, "nothing on: no Clear filters")
-- pick a kind: the dot moves, and Clear filters shows
awards:Click()
M.Advance(0.1)
awards = M.Find(CrownFallMenu, "^Awards$", "CheckButton")[1]
all = M.Find(CrownFallMenu, "^Everything$", "CheckButton")[1]
check(Main.log.kind == "awards" and awards.dot:IsShown() and not all.dot:IsShown(), "picking Awards moves the dot")
M.Find(CrownFallMenu, "^Just me$", "CheckButton")[1]:Click()
Main.log.find = "bram"
M.Advance(0.1)
check(#M.Find(CrownFallMenu, "^Clear filters$", "Button") == 1, "with something on, Clear filters")
M.Click(CrownFallMenu, "^Clear filters$")
local f = Main.log
check(not f.just and f.kind == "all" and f.list == nil and not f.every and not f.hideUndone and f.find == "", "Clear filters turns every filter off, and empties Find")
check(not CrownFallMenu:IsShown(), "and closes the menu")
-- the chips' link has the same name and does the same
f.just, f.kind = true, "loot"
Main.Render()
check(#M.Find(CrownFallMain, "^Clear filters$", "Button") == 1 and #M.Find(CrownFallMain, "^Clear all$", "Button") == 0, "the chips' link is Clear filters too")
M.Click(CrownFallMain, "^Clear filters$")
check(not f.just and f.kind == "all", "and clears them")

-- ---------------------------------------------------------------- the Lists' menu
Main.Open("lists")
M.Advance(0.2)
Main.FilterMenu(CrownFallMain)
local text = M.Texts(CrownFallMenu)
check(text:find("Only during a Raid", 1, true), "Only our raid, with no Raid running: Only during a Raid")
check(text:find("No item is up now", 1, true), "Only who can use it, with no item up: No item is up now (decision 163)")
check(text:find("No Guests are away", 1, true), "Show Guests who aren't here, with none away: No Guests are away")
check(not text:find("(0)", 1, true) and text:find("Show Guests who aren't here", 1, true), "and no count of none")
UI = ns.UI
UI.HideMenu()

-- ---------------------------------------------------------------- decision 148: the Log's Filter fits without scrolling
-- (Shweep, 9 Dec: "can filter drop down be just a tad taller so it doesn't need to scroll")
local function fits(label)
	local f = CrownFallMenu
	local need = f.body.content:GetHeight() + 10
	check(f:IsShown() and f:GetHeight() >= need - 0.5, label .. ": the whole menu shows (" .. math.floor(f:GetHeight()) .. " for " .. math.floor(need) .. ")")
	check(not (f.body.scroll.bar and f.body.scroll.bar:IsShown()), label .. ": no scroll bar")
end
Main.log.just = false
Main.Open("log")
M.Advance(0.2)
Main.LogMenu(CrownFallMain)
M.Advance(0.1)
fits("Weapon, Armor and Tier")
UI.HideMenu()
-- with something on, Clear filters joins the bottom; and a guild with a fourth List
Main.log.just = true
Main.LogMenu(CrownFallMain)
M.Advance(0.1)
check(M.Find(CrownFallMenu, "^Clear filters$")[1] ~= nil, "Clear filters is there")
fits("with Clear filters")
UI.HideMenu()
ns.Record("CreateList", Main.sid, "Trinkets")
M.Advance(0.5)
Main.LogMenu(CrownFallMain)
M.Advance(0.1)
fits("with Clear filters and a fourth List")
UI.HideMenu()
Main.log.just = false
-- 520 since Worth a look joined Show (decision 168)
check(CrownFallMenu:GetHeight() <= 520, "still a menu, not the whole screen")
for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught at the end")
