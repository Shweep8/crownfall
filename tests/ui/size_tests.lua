-- Decision 153 (Shweep, 9 Dec: "also can we add a scale setting ?", "not sure we should move the crown/mini-panel's
-- position tho, players will want to have it in a specific place", "did you note a new setting to scale the main
-- window? also scale the mini-panel/crown independently." and "don't let anyone scale anything too small or too big"):
-- Settings, For you, Size: the main window (with its pop-ups and Need or Pass) and the crown with its mini panel, each
-- apart, from 80% to 125%, each staying where it was put. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local UI, Main, MM = ns.UI, ns.Main, ns.Minimap
M.Advance(2)
local function near(a, b) return a and b and math.abs(a - b) < 0.01 end

check(ns.YOU_DEFAULTS.winScale == 1 and ns.YOU_DEFAULTS.crownScale == 1, "both start at 100%")
-- the steps, and nothing past them
check(table.concat(UI.SIZES, " ") == "0.8 0.9 1 1.1 1.25", "80% to 125%, in five steps")
ns.you.winScale = 3
check(UI.Size("winScale") == 1.25, "a saved size too big reads as 125%")
ns.you.winScale = 0.2
check(UI.Size("winScale") == 0.8, "and one too small as 80%")
ns.you.winScale = "x"
check(UI.Size("winScale") == 1, "and nonsense as 100%")
ns.you.winScale = 1

-- For you: the Size section, its two rows of steps
Main.Open("settings", "you")
M.Advance(0.2)
local t = M.Texts(CrownFallMain)
check(t:find("Main window", 1, true) and t:find("Crown and mini panel", 1, true), "For you has Size: Main window, Crown and mini panel")
check(t:find("The main window's size also sets its pop-ups and the Need or Pass window. Each window stays where you put it.", 1, true), "with what each covers")
local function steps(label) return #M.Find(CrownFallMain, "^" .. label .. "$", "Button") end
check(steps("80%%") == 2 and steps("90%%") == 2 and steps("100%%") == 2 and steps("110%%") == 2 and steps("125%%") == 2,
	"each row offers 80% 90% 100% 110% 125%")
check(#M.Find(CrownFallMain, "^150%%$") == 0 and #M.Find(CrownFallMain, "^70%%$") == 0, "and nothing past them")

-- the main window, moved by hand, then 125%: its top left corner stays on the screen where it was
CrownFallMain:ClearAllPoints()
CrownFallMain:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 700)
ns.you.win = ns.you.win or {}
ns.you.win.x, ns.you.win.y = 200, 700
M.Click(CrownFallMain, "^125%%$")
M.Advance(0.2)
check(ns.you.winScale == 1.25 and near(CrownFallMain:GetScale(), 1.25), "Main window 125%: the window is drawn at 125%")
local p = { CrownFallMain:GetPoint(1) }
check(p[1] == "TOPLEFT" and near(p[4] * 1.25, 200) and near(p[5] * 1.25, 700), "and its top left corner stays where it was on the screen")
check(near(ns.you.win.x, 200) and near(ns.you.win.y, 700), "its place is kept in the screen's units")
check(CrownFallCrown == nil or near(CrownFallCrown:GetScale(), 1), "the crown's size didn't change")
-- a reload puts it back at the same size and place
check(near(UI.Size("winScale"), 1.25), "saved for the next session")

-- its pop-ups follow it: a dialog and the Need or Pass window
ns.Dialogs.Confirm("A title", "Some words.", "Okay", function() end)
M.Advance(0.1)
check(CrownFallDialog:IsShown() and near(CrownFallDialog:GetScale(), 1.25), "a dialog is drawn at the window's size")
ns.Dialogs.Hide()
ns.Dialogs.NeedOrPass(false)
CrownFallNeedOrPass:Show()
check(near(CrownFallNeedOrPass:GetScale(), 1.25), "the Need or Pass window too")
CrownFallNeedOrPass:Hide()
-- a menu takes the size of what opened it
Main.Open("log")
M.Advance(0.2)
Main.LogMenu(CrownFallMain)
M.Advance(0.1)
check(near(CrownFallMenu:GetScale(), 1.25), "a menu from the window is drawn at its size")
UI.HideMenu()

-- the crown and mini panel: apart from the window, and the crown stays put
ns.you.crown = "always"
MM.Refresh()
M.Advance(0.2)
ns.you.crownPos = { x = 1000, y = 600 }
MM.SetSize(0.8)
local c = { CrownFallCrown:GetPoint(1) }
check(near(CrownFallCrown:GetScale(), 0.8), "Crown and mini panel 80%: the crown is drawn at 80%")
check(c[1] == "BOTTOMLEFT" and near(c[4] * 0.8, 1000) and near(c[5] * 0.8, 600), "its bottom left corner stays where it was on the screen")
check(near(CrownFallMain:GetScale(), 1.25), "the main window keeps its own size")
MM.ShowPanel(true)
M.Advance(0.2)
check(near(CrownFallMiniPanel:GetScale(), 0.8), "the mini panel goes with the crown")
-- dragging the crown keeps its new place in the screen's units
CrownFallCrown.scripts.OnDragStop(CrownFallCrown)
check(near(ns.you.crownPos.x, 1000) and near(ns.you.crownPos.y, 600), "a drag saves its place in the screen's units")
-- the right-click menu is drawn at the crown's size
CrownFallCrown:Click("RightButton")
check(near(CrownFallMenu:GetScale(), 0.8), "the crown's right-click menu is drawn at its size")
UI.HideMenu()
MM.ShowPanel(false)

-- the crown's first place, before it's ever dragged: its top middle stays put
ns.you.crownPos = nil
MM.SetSize(1.25)
c = { CrownFallCrown:GetPoint(1) }
check(c[1] == "TOP" and near(c[4] * 1.25, 260) and near(c[5] * 1.25, -90), "never dragged: its top middle stays in its first place")

-- Reset my settings: both back to 100%
Main.Open("settings", "you")
M.Advance(0.2)
M.Click(CrownFallMain, "^Reset my settings$")
M.Advance(0.1)
M.Click(CrownFallDialog, "^Reset$")
M.Advance(0.3)
check(ns.you.winScale == 1 and ns.you.crownScale == 1, "Reset my settings puts both back to 100%")
check(near(CrownFallMain:GetScale(), 1) and near(CrownFallCrown:GetScale(), 1), "and draws them at 100%")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
