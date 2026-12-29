-- Decision 122 on screen: Settings, Guild has a Fresh start section with how many entries the Log holds; the guild
-- master asks (or, at one sign-off, makes it); once the Log is big the tasks list says so to the guild master, who can
-- say Keep it until it's as big again. Mock results: CrownFall against the mock client.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Finn", "Marsh", "HUNTER" } })
local _, ns = client.Start()
local E, C, Main, D = ns.Engine, ns.Codec, ns.Main, ns.Dialogs
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
for i = 1, 6 do M.now = M.now + 5; ns.Record("SetNote", E.PlayerOfChar(G, "Finn Marsh"), "note " .. i) end
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function taskTexts()
	Main.TasksMenu(CrownFallMain.tasks)
	local t = M.Texts(CrownFallMenu)
	CrownFallMenu:Hide()
	return t
end
local function orders()
	local r = {}
	for _, lid in ipairs(G.listSets[sid].lists) do r[#r + 1] = table.concat(G.lists[lid].order, ",") end
	return table.concat(r, "|")
end

-- ---------------------------------------------------------------- the section
Main.Open("settings", "guild")
M.Advance(0.2)
local words = M.Texts(CrownFallMain)
check(words:find("Trim the Log", 1, true) and words:find(("The Log has %d entries."):format(#G.log), 1, true), "Settings, Guild has Trim the Log, with the Log's size")
local trim = M.Find(CrownFallMain, "^Trim the Log%.%.%.$", "Button")[1]
check(trim and trim:IsEnabled(), "the guild master has the button")
check(#M.Find(CrownFallMain, "^Copy a backup$", "Button") == 1, "one Copy a backup on the page")
local rank = M.rank
M.rank = 1
Main.Render()
trim = M.Find(CrownFallMain, "^Trim the Log%.%.%.$", "Button")[1]
check(trim and not trim:IsEnabled() and trim.tipText == "Only the guild master can ask.", "an officer sees it greyed, and why")
M.rank = rank
Main.Render()

-- ---------------------------------------------------------------- the tasks list, once the Log is big
local big = E.BIG_LOG
E.BIG_LOG = 5
-- decision 165: "The Log has N entries" (it was "The Log is big (N entries)")
check(taskTexts():find(("The Log has %d entries. Trim it?"):format(#G.log), 1, true), "a big Log: the guild master is told")
M.rank = 1
check(not taskTexts():find("The Log has", 1, true), "an officer isn't")
M.rank = rank
Main.TasksMenu(CrownFallMain.tasks)
M.Click(CrownFallMenu, "^The Log has")
M.Advance(0.2)
words = M.Texts(CrownFallDialog)
check(words:find("The bigger it gets, the longer logging out and reloading take.", 1, true) and words:find("Every List Set, List, Position, Player and alt stays", 1, true), "it says why, and what trimming keeps")
M.Click(CrownFallDialog, "^Keep it$")
check(not taskTexts():find("The Log has", 1, true), "Keep it: not again until it's as big again")
E.BIG_LOG = big

-- ---------------------------------------------------------------- at three: the ask
Main.Open("settings", "guild")
M.Advance(0.2)
M.Click(CrownFallMain, "^Trim the Log%.%.%.$")
words = M.Texts(CrownFallDialog)
check(words:find("3 officers need to sign off within 7 days, including the guild master.", 1, true), "the box says what it takes")
check(words:find("Every officer needs CrownFall 0.1.0-beta8 or later.", 1, true), "and that every officer needs this version")
check(#M.Find(CrownFallDialog, "^Copy a backup first$", "Button") == 1, "with Copy a backup first")
M.Click(CrownFallDialog, "^Ask to trim$")
M.Advance(0.2)
local a = E.OpenAsk(G, "fresh-start", nil, M.now)
check(a and a.rec == "Ada Brightwater", "asked")
words = M.Texts(CrownFallMain)
check(words:find("1 of 3 sign-offs", 1, true) and words:find("Ada Brightwater asked to trim the Log.", 1, true), "the section shows the ask")
check(#M.Find(CrownFallMain, "^Cancel request$", "Button") == 1, "the guild master can withdraw it")
local so = M.Find(CrownFallMain, "^Erase%.%.%.$", "Button")[1]
check(so and not so:IsEnabled(), "Erase waits while it's asked")
M.Click(CrownFallMain, "^Cancel request$")
M.Advance(0.2)
check(not E.OpenAsk(G, "fresh-start", nil, M.now), "withdrawn")

-- ---------------------------------------------------------------- at one: done as the guild master confirms
M.now = M.now + 10
ns.Record("ChangeSetting", "signoffs", 1)
M.Advance(0.2)
local before = orders()
Main.Open("settings", "guild")
M.Advance(0.2)
M.Click(CrownFallMain, "^Trim the Log%.%.%.$")
check(M.Texts(CrownFallDialog):find("Sign-offs needed is 1, so the Log is trimmed as soon as you confirm.", 1, true), "at 1, the box says so")
M.Click(CrownFallDialog, "^Trim$")
M.Advance(0.2)
check(G.era and G.era.mode == "keep" and #G.log == 1, "made: the Log holds the fresh start alone")
check(orders() == before and G.players[E.PlayerOfChar(G, "Finn Marsh")].note == "note 6", "the Lists and Players are as they were")
check(M.Texts(CrownFallMain):find("The Log has 1 entry.", 1, true), "the section shows the new size, in words")
Main.Open("log")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("CrownFall trimmed the Log", 1, true), "the Log says so")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
