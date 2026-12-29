-- Decision 121 on screen: the tasks list offers to archive a List Set the Log shows is finished, says why from the
-- facts, and takes Keep it for an answer. Once it's archived and you've copied a backup string since, it offers to
-- delete it for good, with the guild's sign-offs. Mock results: CrownFall against the mock client.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Finn", "Marsh", "HUNTER" } })
local _, ns = client.Start()
local E, Main, D = ns.Engine, ns.Main, ns.Dialogs
local G = ns.Guild()
local DM = { id = 36, name = "The Deadmines" }
local WEEK = 7 * 86400
local function set(name, who)
	return ns.Record("CreateSet", name, DM, nil, { { name = who, class = "PALADIN" } }, "paste").set.id
end
local function raidOn(sid)
	local r = assert(ns.Record("StartRaid", sid, DM)).raid
	M.now = M.now + 3600
	assert(ns.Record("EndRaid", r, "end"))
end
local old = set("Deadmines", "Ada Brightwater")
raidOn(old)
M.now = M.now + 60
local alts = set("Deadmines Alts", "Bram Oakhart")
M.now = M.now + WEEK
local new = set("Deadmines 2", "Finn Marsh")
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function taskTexts()
	Main.TasksMenu(CrownFallMain.tasks)
	local t = M.Texts(CrownFallMenu)
	CrownFallMenu:Hide()
	return t
end
local function task(pattern)
	Main.TasksMenu(CrownFallMain.tasks)
	M.Click(CrownFallMenu, pattern)
	M.Advance(0.2)
	return M.Texts(CrownFallDialog)
end

-- ---------------------------------------------------------------- finished, from the facts
for w = 1, 2 do raidOn(new); M.now = M.now + WEEK end
check(not taskTexts():find("looks finished", 1, true), "two raid weeks on Deadmines 2: nothing yet")
raidOn(new)
M.Advance(0.2)
local words = taskTexts()
check(words:find("Deadmines looks finished. Archive it?", 1, true) and words:find("Deadmines Alts looks finished. Archive it?", 1, true), "three: both older List Sets look finished")
check(not words:find("Deadmines 2 looks finished", 1, true), "not the one in use")
local rank = M.rank
M.rank = 5
check(not taskTexts():find("looks finished", 1, true), "only officers are asked")
M.rank = rank

words = task("^Deadmines Alts looks finished")
check(words:find("Deadmines 2 has had Raids in 3 raid weeks since Deadmines Alts was made, and Deadmines Alts has had none.", 1, true), "it says why, from the Log: " .. words)
check(#M.Find(CrownFallDialog, "^Archive$", "Button") == 1 and #M.Find(CrownFallDialog, "^Keep it$", "Button") == 1 and #M.Find(CrownFallDialog, "^Later$", "Button") == 1, "Archive, Keep it or Later")
M.Click(CrownFallDialog, "^Keep it$")
check(not taskTexts():find("Deadmines Alts looks finished", 1, true) and not G.listSets[alts].deleted, "Keep it: not asked again, and it stays")

words = task("^Deadmines looks finished")
check(words:find("Deadmines 2 has had Raids in 3 raid weeks since the last Raid on Deadmines.", 1, true), "for one that had Raids, since its last: " .. words)
check(words:find("an officer can restore it", 1, true) and words:find("saved a backup string since", 1, true), "it says what archiving does and what comes next")
M.Click(CrownFallDialog, "^Archive$")
M.Advance(0.2)
check(G.listSets[old].deleted and not taskTexts():find("Deadmines looks finished", 1, true), "Archive: archived, and the task is done")

-- ---------------------------------------------------------------- then, after a backup, delete for good
check(not taskTexts():find("Delete Deadmines for good?", 1, true), "no backup since it was archived: not offered yet")
Main.CopyBackup()
M.Advance(0.2)
D.Hide()
check(taskTexts():find("Delete Deadmines for good?", 1, true), "copied a backup since: offered")
words = task("^Delete Deadmines for good%?$")
check(words:find("Deadmines was archived", 1, true) and words:find("you've saved a backup string since", 1, true), "it says why")
check(words:find("3 officers need to sign off, including you, within 7 days", 1, true) and #M.Find(CrownFallDialog, "^Ask$", "Button") == 1, "and asks, at 3 sign-offs")
M.Click(CrownFallDialog, "^Ask$")
M.Advance(0.2)
check(E.OpenAsk(G, "delete-set", old, M.now), "the ask is open")
words = taskTexts()
check(not words:find("Delete Deadmines for good?", 1, true) and words:find("Deleting Deadmines for good: 1 of 3 sign-offs", 1, true), "the task becomes the ask's: " .. words)

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
