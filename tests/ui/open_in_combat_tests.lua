-- Decision 212 (a player on CurseForge: "Allow opening the addon in combat, just to look at things"): /cf, the minimap
-- button and the crown open CrownFall at once in combat, boss fights included, whatever In combat says. Tabs, Filter,
-- Copy for Discord and Pop out bids work; what changes something is greyed, and the Raid bar says so. A window that was
-- open when combat started still fades or stays, as picked. Ada, the guild master, runs the Raid. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local Main, MM, Sync = ns.Main, ns.Minimap, ns.Sync
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste").set.id
Main.sid = sid
assert(ns.Record("StartRaid", sid, { id = 249, name = "Onyxia's Lair" }))
M.Advance(1)
ns.Raid.AddByHand(M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON"))
M.Advance(0.5)
local LINE = "In combat. You can look around, but changes wait until combat ends."
-- the game refuses to have keys steered in combat, and a frame that takes the keyboard keeps every key unless told
-- otherwise: both are held to here
local steered, told = 0, {}
M.FRAME.SetPropagateKeyboardInput = function(self, on)
	if M.combat then steered = steered + 1 else told[self] = on end
end
local function fight(boss)
	M.combat = true
	M.restricted.Encounter = boss or nil
	M.restricted.Chat = boss or nil
	M.Fire("PLAYER_REGEN_DISABLED")
	M.Advance(0.2)
end
local function over()
	M.combat = false
	M.restricted.Encounter, M.restricted.Chat = nil, nil
	M.Fire("PLAYER_REGEN_ENABLED")
	M.Advance(1.2)
end
local function cf() SlashCmdList.CROWNFALL(""); M.Advance(0.2) end
local function has(f, s) return M.Texts(f):find(s, 1, true) ~= nil end
local function button(f, p) return M.Find(f, p, "Button")[1] end
check(ns.you.combat == "fade", "In combat is Fade the window out, as it comes")

-- ---------------------------------------------------------------- opened in a boss fight
cf()
local win = CrownFallMain
check(win:IsShown() and not has(win, LINE), "open before combat, the Raid bar has its usual words")
check(has(win, "Raid running in Onyxia's Lair"), "the Raid bar says a Raid runs")
fight(true)
check(not win:IsShown(), "a window open when combat starts fades, as picked")
M.printed = {}
cf()
check(win:IsShown() and #M.printed == 0, "/cf in a boss fight shows it at once, with no line about waiting")
check(has(win, LINE), "the Raid bar says what works")
local end_ = button(win, "^End Raid$")
check(end_ and not end_:IsEnabled(), "End Raid is greyed")
local call = button(win, "^Call for bids$")
check(call and not call:IsEnabled(), "so is Call for bids")
for _, n in ipairs({ "Weapon", "Armor", "Tier" }) do
	local pill
	for _, b in ipairs(M.Find(win, "^" .. n .. "$", "Button")) do if b.tipText and not b:IsEnabled() then pill = b end end
	check(pill, "and the item's " .. n .. " button")
end
for _, p in ipairs({ "^New List$", "^Edit List$", "^Shuffle$", "^Post loot$", "^Add item$" }) do
	local b = button(win, p)
	check(b and not b:IsEnabled(), "and " .. p)
end
-- tabs
for _, t in ipairs({ { "attendance", "^Attendance" }, { "log", "^Log" }, { "settings", "^Settings$" }, { "lists", "^Lists$" } }) do
	M.Click(win, t[2])
	M.Advance(0.2)
	check(Main.tab == t[1] and win:IsShown() and has(win, LINE), "the " .. t[1] .. " tab opens")
end
-- the Filter
M.Click(win, "^Filter")
check(CrownFallMenu:IsShown() and has(CrownFallMenu, "Only our raid"), "the Filter opens")
check(CrownFallMenu.keyboard == false or told[CrownFallMenu] == true, "and doesn't keep the keys from the game")
M.Click(CrownFallMenu, "^Only our raid$")
M.Advance(0.2)
check(ns.you.ourRaid == true, "a tick in it works")
CrownFallMenu:Hide()
ns.you.ourRaid = false
-- copying
M.Click(win, "^Copy for Discord$")
check(CrownFallDialog:IsShown() and has(CrownFallDialog, "Copy for Discord"), "Copy for Discord opens its box")
check(CrownFallDialog.keyboard == false, "the box leaves the other keys to the game")
CrownFallDialog:Hide()
-- a box that changes something doesn't open
M.printed = {}
check(ns.Dialogs.Confirm("End Raid", "End it?", "End Raid", function() end) == nil and not CrownFallDialog:IsShown(), "a box that changes something doesn't open")
check(table.concat(M.printed, "\n"):find("Not while in combat. Try again once combat ends.", 1, true), "and chat says why")
check(ns.Dialogs.Paste("Paste", "Here", "OK", function() end) == nil, "nor one to paste into")
-- the bid panel's own window
M.Click(win, "^Pop out bids$")
M.Advance(0.2)
check(CrownFallBids and CrownFallBids:IsShown() and has(CrownFallBids, "Vis'kag"), "Pop out bids works")
check(not button(CrownFallBids, "^Call for bids$"):IsEnabled(), "greyed there too")
M.Click(win, "^Put bids back$")
M.Advance(0.2)
check(not CrownFallBids:IsShown(), "and Put bids back")
-- the boss fight's own notice comes after combat did: the window stays
M.Fire("ADDON_RESTRICTION_STATE_CHANGED")
M.Advance(0.2)
check(win:IsShown(), "a boss fight's start doesn't fade a window opened by hand")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(2)
check(win:IsShown() and has(win, LINE), "still there, still greyed, while the boss fight goes on")
over()
check(win:IsShown() and not has(win, LINE) and button(win, "^End Raid$"):IsEnabled(), "after it, everything works again")
check(steered == 0, "nothing the game refuses in combat was tried (" .. steered .. ")")

-- ---------------------------------------------------------------- closed by hand in combat, it stays closed
fight()
cf()
check(win:IsShown(), "in plain combat too")
cf()
check(not win:IsShown(), "/cf again closes it")
over()
check(not win:IsShown(), "and it doesn't come back after combat")
-- the next fight fades it again
cf()
fight()
check(not win:IsShown(), "the next combat fades an open window as before")
over()
check(win:IsShown(), "and brings it back")
-- Keep it on screen, locked: the line shows there too
ns.you.combat = "lock"
fight()
check(win:IsShown() and has(win, LINE), "kept on screen, it says the same")
over()
ns.you.combat = "fade"
Main.Close()

-- ---------------------------------------------------------------- the crown and its mini panel
MM.ShowPanel(false)
fight(true)
CrownFallCrown:GetScript("OnClick")(CrownFallCrown, "LeftButton")
M.Advance(0.2)
check(CrownFallMiniPanel:IsShown(), "a click on the crown opens the mini panel in combat")
M.Fire("ADDON_RESTRICTION_STATE_CHANGED")
M.Advance(0.2)
check(CrownFallMiniPanel:IsShown(), "and it stays")
CrownFallMiniPanel.max:Click()
M.Advance(0.2)
check(win:IsShown() and not CrownFallMiniPanel:IsShown(), "its plus opens the window")
CrownFallCrown:GetScript("OnClick")(CrownFallCrown, "RightButton")
check(CrownFallMenu:IsShown() and has(CrownFallMenu, "Open the window"), "the crown's right-click menu opens")
check(not button(CrownFallMenu, "^Hide the crown$"):IsEnabled() and not button(CrownFallMenu, "^Lock the crown$"):IsEnabled(), "with Lock and Hide greyed")
CrownFallMenu:Hide()
over()
check(win:IsShown() and not CrownFallMiniPanel:IsShown(), "after it the window's there, and not the mini panel")

-- a mini panel that faded, and the window opened meanwhile: only the window after it
Main.Minimize()
M.Advance(0.2)
fight()
check(not CrownFallMiniPanel:IsShown(), "the mini panel fades")
cf()
over()
check(win:IsShown() and not CrownFallMiniPanel:IsShown(), "the window opened by hand took its place")

-- ---------------------------------------------------------------- a menu made for the first time in combat
Main.Open("settings", "you")
M.Advance(0.2)
check(has(win, "This is for a window that's already open when combat starts. You can always open it in combat to look around."), "the Player tab says so under In combat")
check(steered == 0, "nothing the game refuses in combat was tried, all along")
