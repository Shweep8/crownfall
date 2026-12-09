-- The tasks icon (decision 117): in the title bar beside minimize and close, a list of what waits for you, with how
-- many on its corner: sign-offs to give or waiting on others, a backup string to save after a Raid ends, updates to
-- look at, a newer CrownFall. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE", 1 } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main, D = ns.Engine, ns.Codec, ns.Main, ns.Dialogs
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
M.Advance(1)
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function taskTexts()
	Main.TasksMenu(CrownFallMain.tasks)
	local t = M.Texts(CrownFallMenu)
	CrownFallMenu:Hide()
	return t
end
-- decision 130: an amber dot on the icon's corner, and how many in its tooltip
local function badge()
	Main.Render()
	local t = CrownFallMain.tasks
	if not t.dot:IsShown() then return nil end
	return (t.tipText or ""):find("^One thing") and "1" or (t.tipText or ""):match("^(%d+) things")
end

-- ---------------------------------------------------------------- where it sits
check(CrownFallMain.tasks and CrownFallMain.tasks:IsShown(), "the title bar has the tasks icon")
local _, mini = CrownFallMain.tasks:GetPoint(1)
check(mini == CrownFallMain.mini, "beside minimize, to its left")
check(badge() == nil, "nothing waiting: no count")
check(taskTexts():find("Nothing waiting for you.", 1, true), "and the list says so")

-- ---------------------------------------------------------------- a backup string after a Raid ends
ns.Raid.Start(sid)
M.Advance(1)
check(not taskTexts():find("Save a backup string", 1, true), "not while the Raid runs")
ns.Record("EndRaid", ns.Raid.Mine().id, "end")
M.Advance(1)
check(taskTexts():find("Save a backup string", 1, true), "once it ends, a backup to save")
check(badge() == "1", "the count shows 1")
-- decision 130 (Shweep, 8 Dec: "the count is slightly too big, why not a small orange dot instead, just needs to pull ur
-- attention to it, same w/ bell"): a small dot with no number on it, and the tooltip says how many
local tdot = CrownFallMain.tasks.dot
check(tdot:IsShown() and tdot:GetWidth() <= 10 and tdot:GetHeight() <= 10, "the tasks icon's mark is a small dot")
check(not M.Texts(CrownFallMain.tasks):find("%d"), "with no number on it")
-- decision 135 (Shweep, 8 Dec: "the dot is more of an oval and feel a tad flat"; then "B, and yes but keep colors the
-- same as they are now"): one round image, as wide as it's tall, on a dark ring, lit from above around the same amber
do
	local T, UI = ns.UI.T, ns.UI
	local function near(a, b) return math.abs(a - b) < 0.01 end
	check(tdot:GetWidth() == tdot:GetHeight(), "the dot is as wide as it's tall")
	check(tdot.ring and tdot.ring.texture == UI.ICON.disc and tdot.fill and tdot.fill.texture == UI.ICON.disc,
		"the ring and the fill are each one round image, not pieces")
	check(tdot.ring.snap == false and tdot.fill.snap == false, "neither is pulled to whole pixels, so neither goes oval")
	local rc = tdot.ring.color or {}
	check(near(rc[1] or -1, T.win[1]) and near(rc[2] or -1, T.win[2]) and near(rc[3] or -1, T.win[3]),
		"the ring is the window's dark")
	local gr = tdot.fill.gradient
	check(gr and gr.orient == "VERTICAL", "the fill is shaded top to bottom")
	local lighter, deeper = true, true
	for i = 1, 3 do
		lighter = lighter and gr.max[i] >= T.amber[i] - 0.001
		deeper = deeper and gr.min[i] <= T.amber[i] + 0.001
	end
	check(gr and lighter and deeper and gr.max[1] + gr.max[2] + gr.max[3] > gr.min[1] + gr.min[2] + gr.min[3],
		"lighter at the top, deeper at the bottom, the same amber between")
end
check(CrownFallMain.tasks.tipText == "One thing is waiting for you. Click to see it.", "the tooltip says how many")
Main.TasksMenu(CrownFallMain.tasks)
M.Click(CrownFallMenu, "^Save a backup string$")
local words = M.Texts(CrownFallDialog)
check(words:find("officers' Discord", 1, true), "it says where to keep it")
check(#M.Find(CrownFallDialog, "^Dismiss$", "Button") == 1 and #M.Find(CrownFallDialog, "^Copy a backup$", "Button") == 1, "Copy a backup or Dismiss")
M.Click(CrownFallDialog, "^Dismiss$")
check(not taskTexts():find("Save a backup string", 1, true) and badge() == nil, "dismissed, it's gone")
-- the next Raid brings it back; copying the string settles it
M.now = M.now + 3600
ns.Raid.Start(sid)
M.Advance(1)
ns.Record("EndRaid", ns.Raid.Mine().id, "end")
M.Advance(1)
check(taskTexts():find("Save a backup string", 1, true), "the next Raid's end asks again")
Main.TasksMenu(CrownFallMain.tasks)
M.Click(CrownFallMenu, "^Save a backup string$")
M.Click(CrownFallDialog, "^Copy a backup$")
M.Advance(0.2)
check(CrownFallDialog.box.edit.text:sub(1, 4) == "CF1:", "Copy a backup shows the string")
D.Hide()
check(not taskTexts():find("Save a backup string", 1, true), "and the task is done")

-- ---------------------------------------------------------------- sign-offs
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
for _, e in ipairs(G.log) do E.Add(BG, E.Copy(e), M.now) end
local bram = { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor }
assert(E.DeleteSet(BG, bram, sid))
local ask = assert(E.AskDelete(BG, bram, sid))
local list = {}
for _, e in ipairs(BG.log) do if not G.byId[e.id] then list[#list + 1] = E.Copy(e) end end
ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", "Bram-Oakhart")
M.Advance(0.5)
words = taskTexts()
check(words:find("Sign off on deleting Deadmines for good? (1 of 3)", 1, true), "Bram's ask waits for my sign-off")
Main.TasksMenu(CrownFallMain.tasks)
M.Click(CrownFallMenu, "^Sign off on deleting")
M.Advance(0.2)
check(Main.tab == "sets" and #M.Find(CrownFallMain, "^Sign off$", "Button") == 1, "it opens the List Sets page, at its Sign off")
M.Click(CrownFallMain, "^Sign off$")
M.Click(CrownFallDialog, "^Sign off$")
M.Advance(0.2)
words = taskTexts()
check(words:find("Deleting Deadmines for good: 2 of 3 sign-offs", 1, true), "signed: it waits on the others")


-- ---------------------------------------------------------------- a newer CrownFall
ns.Sync:OnComm("CrownFall", C.Pack("H", "9.9.9", 1, 0, "", ""), "GUILD", "Cora-Vell")
M.Advance(0.2)
-- decision 165 (K2)
check(taskTexts():find("Update to CrownFall 9.9.9", 1, true), "a newer CrownFall")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")

