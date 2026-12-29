-- Decision 119 on screen: Sign-offs needed in Settings, Guild, the guild master's alone. At 1, deleting for good,
-- taking a Player off, importing and Start over happen as soon as the officer confirms, and say so first.
-- Mock results: CrownFall against the mock client.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Finn", "Marsh", "HUNTER" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" } })
local _, ns = client.Start()
local E, C, Main, D = ns.Engine, ns.Codec, ns.Main, ns.Dialogs
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
local weapon = E.ListByName(G, sid, "Weapon")
M.Advance(1)
SlashCmdList.CROWNFALL("")
Main.sid = sid
M.Advance(0.2)

local function segButton(label)
	for _, b in ipairs(M.Find(CrownFallMain, "^" .. label .. "$", "Button")) do return b end
end

-- ---------------------------------------------------------------- the setting
Main.Open("settings", "guild")
M.Advance(0.2)
local words = M.Texts(CrownFallMain)
check(words:find("Sign-offs needed", 1, true) and words:find("once this is set, only the guild master can change it.", 1, true), "Settings, Guild has Sign-offs needed")
-- someone who isn't the guild master sees it, greyed
local rank = M.rank
M.rank = 1
Main.Render()
check(segButton("1") and not segButton("1"):IsEnabled(), "an officer can't press it")
M.rank = rank
Main.Render()
check(segButton("1") and segButton("1"):IsEnabled(), "the guild master can")
segButton("1"):Click()
M.Advance(0.2)
M.Click(CrownFallMain, "^Save changes$")
M.Advance(0.2)
check(E.Need(G) == 1, "the guild master set it to 1")
check(C.Describe(G, G.log[#G.log]):find("Sign-offs needed", 1, true), "the Log says so")

-- ---------------------------------------------------------------- at 1: Take off
local finn = E.PlayerOfChar(G, "Finn Marsh")
Main.Open("lists")
M.Advance(0.2)
Main.PlayerMenu(CrownFallMain, G, sid, weapon, finn)
M.Click(CrownFallMenu, "^Remove from this List Set%.%.%.$")
words = M.Texts(CrownFallDialog)
check(words:find("Remove Finn Marsh from every List in Deadmines?", 1, true) and words:find("Sign-offs needed is 1, so they're removed as soon as you confirm.", 1, true), "the box says what happens at once")
CrownFallDialog.fields[1]:Type("Left the guild")
M.Click(CrownFallDialog, "^Remove$")
M.Advance(0.2)
check(not G.listSets[sid].members[finn], "Finn is off at once")

-- ---------------------------------------------------------------- at 1: Delete for good
Main.Open("sets")
M.Advance(0.2)
M.Click(CrownFallMain, "^Archive$")
M.Click(CrownFallDialog, "^Archive$")
M.Advance(0.2)
M.Click(CrownFallMain, "^Delete for good%.%.%.$")
words = M.Texts(CrownFallDialog)
check(words:find("Delete Deadmines for good?", 1, true) and words:find("as soon as you confirm", 1, true), "Delete for good says it happens at once")
M.Click(CrownFallDialog, "^Delete for good$")
M.Advance(0.2)
check(G.listSets[sid].gone, "gone at once")

-- ---------------------------------------------------------------- at 1: Import
local SRC = E.NewGuild()
SRC.anchor = G.anchor
E.Rebuild(SRC, M.now)
E.CreateSet(SRC, { me = "Bram Oakhart", now = M.now + 10, rank = 1, anchor = G.anchor }, "Shadowfang", nil, nil, { { name = "Zed Quark", class = "MAGE" } }, "paste")
local str = C.Export(SRC, ns.GuildKey(), "Bram Oakhart", M.now + 10)
Main.Import()
check(M.Texts(CrownFallDialog):find("what it adds before anything changes", 1, true), "the paste box says what comes next")
CrownFallDialog.box.edit:Type(str)
M.Click(CrownFallDialog, "^Next$")
M.Advance(0.2)
check(M.Texts(CrownFallDialog):find("it's imported as soon as you confirm", 1, true), "the summary says it joins at once")
M.Click(CrownFallDialog, "^Import$")
M.Advance(0.5)
check(E.SetByName(G, "Shadowfang") ~= nil, "the string's entries joined")

-- ---------------------------------------------------------------- at 1: Erase all Lists and history
Main.Open("settings", "guild")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Sign-offs needed is 1, so each one happens as soon as it's confirmed.", 1, true), "Reset and clean up says one sign-off is enough")
M.Click(CrownFallMain, "^Erase%.%.%.$")
check(M.Texts(CrownFallDialog):find("Sign-offs needed is 1, so everything is erased once you type the guild's name and confirm.", 1, true), "and what it takes")
CrownFallDialog.fields[1]:Type("Barrow Deeps")
M.Click(CrownFallDialog, "^Erase$")
M.Advance(0.2)
check(G.era ~= nil and next(G.listSets) == nil, "erased at once")
check(E.Need(G) == 1, "Sign-offs needed is a setting, so it stays")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
