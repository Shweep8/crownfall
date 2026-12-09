-- The crown and its mini panel stay until you close them, and can be put away (decision 96; Shweep, 8 Dec: "the game
-- does not remember you haveing the crown on your screen - but also no way to remove from your screen once you have
-- it"), and the crown stays when a click on it closes the panel (decision 141). And the shared dialog: a form after
-- a confirm isn't a confirm, and a fight closes it. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local Main, MM, D = ns.Main, ns.Minimap, ns.Dialogs
local E, C = ns.Engine, ns.Codec
local G = ns.Guild()
M.Advance(2)
check(ns.you.crown == "raids" and not (CrownFallCrown and CrownFallCrown:IsShown()), "outside a raid, Only in raids shows no crown")

-- Minimize: the crown and its mini panel come, and stay through a roster change and a new entry
Main.Open("lists")
M.Advance(0.2)
Main.Minimize()
check(CrownFallCrown:IsShown() and CrownFallMiniPanel:IsShown() and ns.you.mini, "Minimize brings the crown and the mini panel")
M.Fire("GROUP_ROSTER_UPDATE")
M.Advance(2)
ns.Record("ChangeSetting", "flagAt", 4)
M.Advance(1)
check(CrownFallCrown:IsShown() and CrownFallMiniPanel:IsShown(), "they stay after a roster change and a new entry")
-- after a reload (the panel and crown gone, then the login refresh): back where they were
CrownFallMiniPanel:Hide(); CrownFallCrown:Hide()
MM.Refresh()
check(CrownFallCrown:IsShown() and CrownFallMiniPanel:IsShown(), "a reload brings them back")

-- Close on the mini panel: the panel goes, and the crown too, since Only in raids doesn't want it here
CrownFallMiniPanel.close:Click()
check(not CrownFallMiniPanel:IsShown() and not CrownFallCrown:IsShown() and not ns.you.mini, "Close puts both away")

-- decision 141 (Shweep, 8 Dec: "clicking the crown hides it, it should stay on screen and then clicking it again shows
-- the mini panel again"): a click that closes the panel leaves the crown, and the next click opens the panel again
Main.Minimize()
CrownFallCrown:Click("LeftButton")
check(not CrownFallMiniPanel:IsShown() and CrownFallCrown:IsShown() and ns.you.keepCrown,
	"a click closes the mini panel and the crown stays, outside a raid with Only in raids")
M.Fire("GROUP_ROSTER_UPDATE")
M.Advance(2)
ns.Record("ChangeSetting", "flagAt", 3)
M.Advance(1)
check(CrownFallCrown:IsShown() and not CrownFallMiniPanel:IsShown(), "it stays through a roster change and a new entry")
CrownFallCrown:Hide()
MM.Refresh()
check(CrownFallCrown:IsShown() and not CrownFallMiniPanel:IsShown(), "and through a reload, the panel still closed")
CrownFallCrown:Click("LeftButton")
check(CrownFallMiniPanel:IsShown() and CrownFallCrown:IsShown(), "the next click opens the mini panel again")
CrownFallMiniPanel.close:Click()
check(not CrownFallMiniPanel:IsShown() and not CrownFallCrown:IsShown() and not ns.you.keepCrown, "Close on the panel still puts both away")
-- a pick under Show the crown button ends it too, so Never puts a kept crown away
Main.Minimize()
CrownFallCrown:Click("LeftButton")
Main.Open("settings", "you")
M.Advance(0.2)
check(CrownFallCrown:IsShown() and ns.you.keepCrown, "opening the window leaves a kept crown")
M.Click(CrownFallMain, "^Never$")
check(ns.you.crown == "never" and not CrownFallCrown:IsShown() and not ns.you.keepCrown, "picking Never puts away a crown a click kept")
M.Click(CrownFallMain, "^Only in raids$")
Main.Close()
check(ns.you.crown == "raids" and not CrownFallCrown:IsShown(), "back to Only in raids: no crown outside a raid")
-- the crown's frame is silver, not gold (Shweep, 8 Dec: "can the crown have a silver frame? not gold?")
local edge = CrownFallCrown.edge or {}
check((edge[1] or 0) > 0.7 and math.abs((edge[1] or 0) - (edge[3] or 1)) < 0.1, "the crown has a silver frame")
-- with Always, Close leaves the crown
ns.you.crown = "always"
MM.Refresh()
-- decision 111: a click on the crown opens the mini panel, not the window; again closes it
CrownFallCrown:Click("LeftButton")
check(CrownFallMiniPanel:IsShown() and not CrownFallMain:IsShown(), "a click on the crown opens the mini panel")
CrownFallCrown:Click("LeftButton")
check(not CrownFallMiniPanel:IsShown() and CrownFallCrown:IsShown(), "a second click closes it; with Always the crown stays")
check(not ns.you.keepCrown, "with Always, the crown is there anyway, so nothing is kept (decision 141)")
-- decision 137 (Shweep, 8 Dec: "The tooltip for crown is too much info, and left clicking it should just open and
-- close the mini panel"): Shift makes no difference, an open window stays as it is, and the tooltip is one line
check(CrownFallCrown.tipText == "Click for the mini panel. Right-click for more.", "the crown's tooltip is one short line")
M.shift = true
CrownFallCrown:Click("LeftButton")
M.shift = false
check(CrownFallMiniPanel:IsShown() and not CrownFallMain:IsShown(), "Shift-click is a plain click: the mini panel, not the window")
CrownFallCrown:Click("LeftButton")
Main.Open("lists")
M.Advance(0.2)
CrownFallCrown:Click("LeftButton")
check(CrownFallMain:IsShown() and CrownFallMiniPanel:IsShown(), "with the window open, a click opens the mini panel and leaves the window")
CrownFallCrown:Click("LeftButton")
check(CrownFallMain:IsShown() and not CrownFallMiniPanel:IsShown(), "and a second click closes the mini panel, the window still open")
Main.Close()
CrownFallCrown:Click("RightButton")
check(CrownFallMenu and CrownFallMenu:IsShown(), "right-click on the crown opens its menu")
M.Click(CrownFallMenu, "^Open the window$")
check(CrownFallMain:IsShown() and not CrownFallMiniPanel:IsShown(), "Open the window, from the menu")
ns.Main.Minimize()
CrownFallMiniPanel.close:Click()
check(not CrownFallMiniPanel:IsShown() and CrownFallCrown:IsShown(), "with Always, Close leaves the crown")

-- Hide the crown: Show the crown button becomes Never, and the chat line says how to bring it back
CrownFallCrown:Click("RightButton")
M.Click(CrownFallMenu, "^Hide the crown$")
check(ns.you.crown == "never" and not CrownFallCrown:IsShown(), "Hide the crown puts it away for good")
-- decision 165: says what to pick, and on which tab
check(M.printed[#M.printed]:find("To bring it back, pick Always or Only in raids under Show the crown button on Settings' Player tab.", 1, true), "and says how to bring it back")
MM.Refresh()
check(not CrownFallCrown:IsShown(), "it stays away")
Main.Open("settings", "you")
M.Advance(0.2)
local never = M.Find(CrownFallMain, "^Never$", "CheckButton")[1]
check(never and never:GetChecked(), "Settings shows Never")

-- Settings' sub tabs stay put above the page when it scrolls (Shweep, 8 Dec)
local function under(f, root) while f do if f == root then return true end f = f.parent end return false end
local forYou = M.Find(CrownFallMain, "^Player$", "Button")[1]
check(forYou and under(forYou, CrownFallMain.pin.content), "the sub tabs are in the strip that doesn't scroll")
check(not under(forYou, CrownFallMain.left.content), "not on the page that scrolls")
check(M.Texts(CrownFallMain):find("Never hides the crown, the same as Hide the crown on its right-click menu.", 1, true), "For you says Never hides the crown")
M.Click(CrownFallMain, "^Guild$")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Officers' copies", 1, true) and CrownFallMain.pin.scroll:IsShown(), "another sub tab, the strip still there")
Main.Open("lists")
M.Advance(0.2)
check(not CrownFallMain.pin.scroll:IsShown(), "other tabs have no strip")

-- The dialog: a form opened after a confirm stays when another officer's entry arrives
D.Confirm("Sure?", "Really?", "Yes", function() end)
M.Click(CrownFallDialog, "^Keep it$")
D.Ask("A note", "Why?", "", "Save", function() end)
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
for _, e in ipairs(G.log) do E.Add(BG, e, M.now) end
M.Advance(60)
local e = E.ChangeSetting(BG, { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor }, "flagAt", 5)
ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries({ e }), "GUILD", "Bram-Oakhart")
M.Advance(0.5)
check(G.settings.flagAt == 5 and CrownFallDialog:IsShown(), "the note box stays open when another officer's entry arrives")
-- a fight closes it, as Cancel
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
check(not CrownFallDialog:IsShown(), "a fight closes the box")
check(M.printed[#M.printed]:find("You entered combat, so CrownFall closed its box. Nothing was changed.", 1, true), "and says so")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")

-- decision 112: the player picks the way the mini panel opens from the crown
do
	ns.you.crown = "always"
	ns.Minimap.Refresh()
	ns.Main.Open("settings", "you")
	M.Advance(0.2)
	-- decision 149: named for the crown
	check(M.Texts(CrownFallMain):find("The Crown's mini panel opens", 1, true), "Player has The Crown's mini panel opens")
	check(not M.Texts(CrownFallMain):find("The mini panel opens", 1, true), "in place of The mini panel opens")
	M.Click(CrownFallMain, "^Up and to the left$")
	M.Advance(0.2)
	check(ns.you.corner == "upleft", "the choice is saved")
	ns.Main.Minimize()
	local p, rel, rp = CrownFallMiniPanel:GetPoint(1)
	check(p == "BOTTOMRIGHT" and rel == CrownFallCrown and rp == "TOPRIGHT", "the mini panel opens up and to the left of the crown")
	ns.Main.Open("settings", "you")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Down and to the right$")
	M.Advance(0.2)
	p, rel, rp = CrownFallMiniPanel:GetPoint(1)
	check(p == "TOPLEFT" and rp == "BOTTOMLEFT", "and back down and to the right, at once")
end

-- decision 152 (Shweep, 9 Dec: "we should allow them to lock the crown tho, can add lock/unlock to the right click for it -
-- if locked a semi-transparent lock icon shows only on mouseover in the bottom right corner of it as a reminder")
do
	ns.Main.Close()
	ns.you.crown, ns.you.crownLocked = "always", false
	ns.Minimap.Refresh()
	M.Advance(0.2)
	local crown = CrownFallCrown
	local moved = 0
	local startMoving = crown.StartMoving
	crown.StartMoving = function() moved = moved + 1 end
	check(crown.lock ~= nil and not crown.lock.shown, "the lock icon is hidden to start")
	crown.scripts.OnEnter(crown)
	check(not crown.lock.shown, "unlocked: no lock on mouseover")
	crown.scripts.OnLeave(crown)
	crown.scripts.OnDragStart(crown)
	check(moved == 1, "unlocked: the crown drags")
	crown.scripts.OnDragStop(crown)
	-- Lock the crown, from the right-click menu
	crown:Click("RightButton")
	check(#M.Find(CrownFallMenu, "^Lock the crown$") == 1, "the right-click menu has Lock the crown")
	M.Click(CrownFallMenu, "^Lock the crown$")
	check(ns.you.crownLocked == true, "it's saved as locked")
	crown.scripts.OnDragStart(crown)
	check(moved == 1, "locked: the crown doesn't drag")
	ns.Minimap.ShowPanel(true)
	M.Advance(0.2)
	CrownFallMiniPanel.bar.scripts.OnDragStart(CrownFallMiniPanel.bar)
	check(moved == 1, "locked: nor does the mini panel's top bar")
	check(CrownFallMiniPanel.bar.tipText == "The crown is locked. To move it, unlock it from its right-click menu.", "the bar's tooltip says how to unlock it")
	ns.Minimap.ShowPanel(false)
	-- the lock shows only on mouseover, see-through, in the bottom right corner
	check(not crown.lock.shown, "locked: no lock until the mouse is over it")
	crown.scripts.OnEnter(crown)
	check(crown.lock.shown, "locked: the lock shows on mouseover")
	local pt = crown.lock.points[1]
	check(pt and pt[1] == "BOTTOMRIGHT", "in the bottom right corner")
	check(crown.lock.color and crown.lock.color[4] and crown.lock.color[4] < 1 and crown.lock.color[4] > 0.3, "semi-transparent")
	check(crown.lock.w and crown.lock.w <= 14, "small, on a 36 crown")
	crown.scripts.OnLeave(crown)
	check(not crown.lock.shown, "and goes when the mouse leaves")
	-- Unlock the crown
	crown:Click("RightButton")
	check(#M.Find(CrownFallMenu, "^Unlock the crown$") == 1, "locked: the menu says Unlock the crown")
	M.Click(CrownFallMenu, "^Unlock the crown$")
	check(ns.you.crownLocked == false, "unlocked again")
	crown.scripts.OnDragStart(crown)
	check(moved == 2, "and it drags again")
	crown.scripts.OnDragStop(crown)
	crown.StartMoving = startMoving
	check(ns.YOU_DEFAULTS.crownLocked == false, "Reset my settings unlocks it")
	ns.Main.Open("settings", "you")
	M.Advance(0.2)
	check(M.Texts(CrownFallMain):find("Right-click it to open the window, lock it in place or hide it.", 1, true), "For you says its right-click locks it too")
	for _, x in ipairs(M.errors) do print("error: " .. x) end
	check(#M.errors == 0, "no errors caught")
end
