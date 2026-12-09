-- Decision 129 (Shweep, 8 Dec, with a picture of the tasks menu: "font doesn't fit, is this issue elsewhere?"): every
-- button's words fit it, on every page, in every menu and in the dialogs. A menu widens to its longest choice, up to
-- 420 wide, and a longer choice wraps onto a second line; menu choices read from the left. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
local Fit = require("cf_fit")

local A = { { "Thalos", "Brightward", "PALADIN", 0 }, { "Mirelle", "Dawnmere", "PRIEST", 1 }, { "Kaelith", "Ashveil", "ROGUE" },
	{ "Varra", "Quillfeather", "MAGE" }, { "Fenwick", "Hale", "ROGUE" }, { "Corvin", "Ashveil", "WARRIOR", 1 },
	{ "Hargan", "Tidecaller", "SHAMAN" } }
M.guild = "Wanderers Rest"
M.me = { "Thalos", "Brightward" }
M.myClass = "PALADIN"
M.SetRoster(A)
M.SetGroup({ A[2], A[3], A[4], A[5] })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, Main, MM = ns.Engine, ns.Main, ns.Minimap
local G = ns.Guild()
local names = {}
for _, m in ipairs(A) do names[#names + 1] = { name = m[1] .. " " .. m[2], class = m[3] } end
-- a long List Set name, as a guild might type it, and an archived one with an ask to delete it for good
local long = ns.Record("CreateSet", "Vanilla Classic Test Group", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local old = ns.Record("CreateSet", "Old Molten Core Group", { id = 409, name = "Molten Core" }, nil, names, "paste")
ns.Record("DeleteSet", old.set.id)
ns.Record("AskDelete", old.set.id)
Main.sid = long.set.id
SlashCmdList.CROWNFALL("")
M.Advance(0.5)

local function page(name, sub)
	Main.Open(name, sub)
	M.Advance(0.2)
	Main.Render()
	Fit.Check(CrownFallMain, name .. (sub and (" " .. sub) or ""))
end
local function menu(where, open)
	UI.HideMenu()
	open()
	M.Advance(0.1)
	check(CrownFallMenu and CrownFallMenu:IsShown(), where .. " opens")
	Fit.Check(CrownFallMenu, where)
	UI.HideMenu()
end
UI = ns.UI

-- ---------------------------------------------------------------- pages
for _, p in ipairs({ { "lists" }, { "attendance" }, { "log" }, { "sets" }, { "newset" }, { "settings", "guild" },
	{ "settings", "lc" }, { "settings", "you" }, { "settings", "export" } }) do
	page(p[1], p[2])
end

-- ---------------------------------------------------------------- menus
Main.Open("lists")
M.Advance(0.2)
local anchor = CrownFallMain
menu("the tasks menu", function() Main.TasksMenu(anchor) end)
-- the words that didn't fit in Shweep's picture: the menu widens for them
UI.HideMenu()
Main.TasksMenu(anchor)
local wait = M.Find(CrownFallMenu, "^Deleting Old Molten Core Group for good")[1]
check(wait ~= nil, "the tasks menu lists the ask to delete for good")
check(CrownFallMenu:GetWidth() > 320, "the tasks menu widens for its longest choice (" .. CrownFallMenu:GetWidth() .. ")")
check(CrownFallMenu:GetWidth() <= 420, "and no wider than 420")
local fs = wait and wait:GetFontString()
local p = fs and fs.points[1]
check(p and p[1] == "LEFT", "a menu choice's words read from the left")
UI.HideMenu()
menu("the List Set menu", function() Main.SetMenu(anchor) end)
menu("the Filter menu", function() Main.FilterMenu(anchor) end)
Main.Open("log")
M.Advance(0.2)
menu("the Log's Filter menu", function() Main.LogMenu(anchor) end)
local lid = G.listSets[long.set.id].lists[1]
local pid = G.lists[lid].order[1]
Main.Open("lists")
M.Advance(0.2)
menu("a Player's menu", function() Main.PlayerMenu(anchor, G, long.set.id, lid, pid) end)
menu("the crown's menu", function() MM.CrownMenu(anchor) end)
menu("the bell's menu", function() MM.BellMenu(anchor) end)
Main.Open("newset")
M.Advance(0.2)
menu("the raid menu", function() Main.InstanceMenu(anchor, G, Main.ns) end)

-- a choice too long even for 420 wraps onto a second line, inside its button
UI.HideMenu()
ns.UI.Menu(anchor, { { text = string.rep("A long choice that keeps on going ", 4), fn = function() end } }, 200)
check(CrownFallMenu:GetWidth() == 420, "a menu stops widening at 420")
local b = M.Find(CrownFallMenu, "^A long choice")[1]
check(b and b:GetHeight() > 26, "a choice longer than that wraps, and its button grows for the second line")
Fit.Check(CrownFallMenu, "a menu with a very long choice")
UI.HideMenu()
-- a short menu keeps the width it asked for
ns.UI.Menu(anchor, { { text = "Yes", fn = function() end } }, 190)
check(CrownFallMenu:GetWidth() == 190, "a menu of short choices keeps the width it asked for")
UI.HideMenu()

-- ---------------------------------------------------------------- dialogs
Main.Open("sets")
M.Advance(0.2)
Main.Render()
Main.ConfirmDelete(G, G.listSets[long.set.id])
Fit.Check(CrownFallDialog, "the delete dialog")
CrownFallDialog:Hide()
Main.Open("settings", "guild")
M.Advance(0.2)
Main.FreshAsk()
Fit.Check(CrownFallDialog, "the Trim the Log dialog")
CrownFallDialog:Hide()
Main.StartOverAsk()
Fit.Check(CrownFallDialog, "the Erase all Lists and history dialog")
CrownFallDialog:Hide()
