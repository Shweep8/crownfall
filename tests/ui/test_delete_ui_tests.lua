-- Decision 127 (Shweep, 8 Dec: "if the list set was for testing, then allow it to be deleted by anyone", "i mean w/out
-- multiple officrs"): a List Set made for a test dungeon says so on the List Sets page and has Delete for good on its
-- row, which one officer confirms, archived or not. Decision 128 (Shweep: "do normal raiders ever see tasks, seems a
-- waste for them to see that icon", "disable it or hide it?"): the tasks icon is hidden for a raider unless a newer
-- CrownFall is out. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" } })
M.instance = nil
M.lfg[114] = { { "Barrow Deeps", 10, 2950 } }
local _, ns = client.Start()
local E, C, Main, Raid = ns.Engine, ns.Codec, ns.Main, ns.Raid
local G = ns.Guild()
SlashCmdList.CROWNFALL("")

local function shown(text) Main.Render(); return M.Texts(CrownFallMain):find(text, 1, true) ~= nil end
local function dialog() return CrownFallDialog and CrownFallDialog:IsShown() and M.Texts(CrownFallDialog) or "" end
local NAMES = "Ada Brightwater\nBram Oakhart\nCora Vell\nDain Holt"
local function newSet(name)
	Main.Open("newset")
	Main.ns.name, Main.ns.how, Main.ns.text = name, "paste", NAMES
	Main.Render()
end
local function create()
	M.Click(CrownFallMain, "^Create the List Set$")
	return Main.made and G.listSets[Main.made.sid]
end

-- ---------------------------------------------------------------- the mark
check(E.Need(G) == 3, "Sign-offs needed is 3")
newSet("Test group")
M.Click(CrownFallMain, "^Pick a raid$")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
M.Click(CrownFallMenu, "^Deadmines$")
Main.Render()
local test = create()
check(test and E.IsTestSet(test) and test.inst.id == 36, "a List Set made for a test dungeon carries the mark")
newSet("Barrow")
M.Click(CrownFallMain, "^Pick a raid$")
M.Click(CrownFallMenu, "^Barrow Deeps$")
Main.Render()
local barrow = create()
check(barrow and barrow.inst.id == 2950 and not E.IsTestSet(barrow), "one made for a raid doesn't")
M.instance = { name = "Stormwind Stockade", type = "party", id = 34 }
newSet("Stockade")
local stockade = create()
check(stockade and E.IsTestSet(stockade), "standing in a dungeon, a new List Set is a test one")
M.instance = nil

-- ---------------------------------------------------------------- the List Sets page
Main.Open("sets")
check(shown("Deadmines (test).") and shown("Barrow Deeps.") and not shown("Barrow Deeps (test)"), "the page says which are for testing")
check(#M.Find(CrownFallMain, "^Delete for good%.%.%.$", "Button") == 2 and #M.Find(CrownFallMain, "^Archive$", "Button") == 1,
	"the test List Sets have Delete for good on their rows; the raid's has Archive")
assert(Raid.Start(stockade.id))
Main.Render()
local inUse = 0
for _, b in ipairs(M.Find(CrownFallMain, "^Delete for good%.%.%.$", "Button")) do if not b:IsEnabled() then inUse = inUse + 1 end end
check(inUse == 1, "a test List Set with a Raid running on it can't be deleted until it ends")
Raid.End(Raid.Mine().id)
check(Raid.Mine() == nil, "the Raid ended")
Main.Render()
M.Find(CrownFallMain, "^Delete for good%.%.%.$", "Button")[1]:Click()
local words = dialog()
check(words:find("for good? It's a List Set for testing, so one officer is enough. It's deleted as soon as you confirm.", 1, true)
	and words:find("Its Log entries stay.", 1, true), "Delete for good says one officer is enough: " .. words)
M.Click(CrownFallDialog, "^Delete for good$")
local gone = test.gone and test or stockade.gone and stockade
check(gone and not (test.gone and stockade.gone), "confirmed: that List Set is gone, with Sign-offs needed at 3")
check(not shown(gone.name .. "\n") and #M.Find(CrownFallMain, "^Delete for good%.%.%.$", "Button") == 1, "and it leaves the page")
local line = C.Describe(G, G.log[#G.log])
check(line:find("deleted " .. gone.name .. " for good. It was a List Set for testing, so one officer is enough.", 1, true),
	"the Log says so: " .. line)

-- ---------------------------------------------------------------- the tasks icon
Main.Render()
check(CrownFallMain.tasks:IsShown(), "an officer has the tasks icon")
-- decision 145 (Shweep, 8 Dec: "also can we update tasks to be called Officer Tasks")
check(CrownFallMain.tasks.tipTitle == "Officer Tasks", "its tooltip is Officer Tasks")
Main.TasksMenu(CrownFallMain.tasks)
check(M.Texts(CrownFallMenu):find("^Officer Tasks"), "and so is its list's heading")
CrownFallMenu:Hide()
local myRank = M.rank
M.rank = 5
Main.Render()
check(not ns.AmOfficer() and not CrownFallMain.tasks:IsShown(), "a raider doesn't: there's nothing in it for them")
ns.Sync:OnComm("CrownFall", C.Pack("H", "9.9.9", 1, 0, "", ""), "GUILD", "Bram-Oakhart")
M.Advance(0.2)
Main.Render()
check(CrownFallMain.tasks:IsShown() and CrownFallMain.tasks.dot:IsShown() and CrownFallMain.tasks.tipText:find("^One thing"),
	"once a newer CrownFall is out, a raider sees the icon, with the update in it")
check(CrownFallMain.tasks.tipTitle == "Tasks", "for a raider, who only ever sees the update there, it stays Tasks")
M.rank = myRank
Main.Render()
check(ns.AmOfficer() and CrownFallMain.tasks:IsShown(), "an officer again: the icon is back")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
