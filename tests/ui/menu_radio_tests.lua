-- Decision 142 (Shweep, 8 Dec, on New List Set's Raid menu: "shouldn't these be radio buttons, you can only pick
-- one"): a menu where only one can be picked shows round choices with a dot on the picked one, as decision 131 has
-- for the Log's Kind of entry. Menus where several can be on keep square boxes. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" } })
M.instance = nil
local _, ns = client.Start()
local E, Main = ns.Engine, ns.Main
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(1)

local function choice(text) return M.Find(CrownFallMenu, "^" .. text .. "$", "CheckButton")[1] end
local function round(c) return c and c.shape.r == 8 and c.tick.alpha == 0 end
local function picked(c) return round(c) and c.dot:IsShown() end
local function empty(c) return round(c) and not c.dot:IsShown() end

-- New List Set, Raid: round, the picked raid with a dot
Main.Open("newset")
Main.ns.name = "Ony"
Main.ns.how = "paste"
Main.ns.text = "Ada Brightwater\nBram Oakhart\nCora Vell\nDain Holt"
Main.Render()
M.Click(CrownFallMain, "^Pick a raid$")
check(empty(choice("Barrow Deeps")) and empty(choice("Hyjal Summit")) and empty(choice("Onyxia's Lair")),
	"the Raid menu's raids are round, none picked yet")
choice("Onyxia's Lair"):Click()
M.Advance(0.1)
check(not CrownFallMenu:IsShown() and M.Find(CrownFallMain, "^Onyxia's Lair$", "Button")[1], "picking one closes the menu and shows it")
M.Click(CrownFallMain, "^Onyxia's Lair$")
check(picked(choice("Onyxia's Lair")) and empty(choice("Barrow Deeps")) and empty(choice("Hyjal Summit")),
	"opened again: a dot on Onyxia's Lair, the others empty circles")
-- the second step, a dungeon to test in: round too
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
local dungeons = M.Find(CrownFallMenu, ".", "CheckButton")
local allRound = #dungeons > 0
for _, c in ipairs(dungeons) do if not round(c) then allRound = false end end
check(allRound, "Test in a dungeon's choices are round")
dungeons[1]:Click()
M.Advance(0.1)
local cur = Main.SetInstance(G, Main.ns)
check(cur and cur.name, "a test dungeon picked")
M.Click(CrownFallMain, "^" .. cur.name:gsub("%p", "%%%0") .. " %(test%)$")
check(picked(choice(cur.name:gsub("%p", "%%%0") .. " %(test%)")), "the Raid menu shows the test dungeon round, with its dot")
CrownFallMenu:Hide()
M.Click(CrownFallMain, "^Create the List Set$")
M.Advance(0.2)
local sid = E.SetByName(G, "Ony")
check(sid ~= nil, "a List Set to look at")

-- the List Set menu: one at a time, so round
Main.SetMenu(CrownFallMain)
check(picked(choice("Ony")), "the List Set menu: the one you look at has the dot")

-- Export: a month, then a night, one of each
Main.Open("settings", "export")
M.Advance(0.2)
M.Click(CrownFallMain, "^Every month$")
check(picked(choice("Every month")), "Export's month menu is round, Every month picked")
local months = M.Find(CrownFallMenu, "%(%d+%)$", "CheckButton")
check(#months > 0 and empty(months[1]), "and each month is an empty circle")
months[1]:Click()
M.Advance(0.1)
M.Click(CrownFallMain, "^Every night that month$")
check(picked(choice("Every night that month")), "the night menu is round too")
CrownFallMenu:Hide()

-- several can be on at once: square boxes stay (the Log's Show is checked in filter_menu_tests)
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Filter$")
local can = choice("Only who can use it")
check(can and can.shape.r == 3 and can.tick.alpha == 1, "the Lists' Filter keeps square boxes: several can be on")
CrownFallMenu:Hide()

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
