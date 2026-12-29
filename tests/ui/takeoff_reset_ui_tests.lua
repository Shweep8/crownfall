-- Decision 118 on screen: taking a Player off a List Set, and resetting the guild's settings, are asked by one officer
-- and done once three officers, the asker included, have signed off. Each sign-off counts only from its own officer's
-- copy. Mock results: CrownFall against the mock client.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Finn", "Marsh", "HUNTER" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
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

local function copyOf(e)
	local c = {}
	for k, v in pairs(e) do c[k] = v end
	return c
end
local function theirCopy()
	local X = E.NewGuild()
	X.anchor = G.anchor
	E.Rebuild(X, M.now)
	for _, e in ipairs(G.log) do E.Add(X, copyOf(e), M.now) end
	return X
end
local function send(from, list)
	ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", from)
	M.Advance(0.5)
end
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local function cora() return { me = "Cora Vell", now = M.now, rank = 1, anchor = G.anchor } end
local function tasks()
	local r = {}
	for _, t in ipairs(Main.Tasks()) do r[#r + 1] = t.text end
	return table.concat(r, "\n")
end

-- ---------------------------------------------------------------- Take off this List Set: an ask
local finn = E.PlayerOfChar(G, "Finn Marsh")
Main.Open("lists")
M.Advance(0.2)
Main.PlayerMenu(CrownFallMain, G, sid, weapon, finn)
M.Click(CrownFallMenu, "^Remove from this List Set%.%.%.$")
local words = M.Texts(CrownFallDialog)
check(words:find("Ask to remove Finn Marsh from every List in Deadmines?", 1, true), "the dialog asks, naming who and where")
check(words:find("3 officers need to sign off, including you, within 7 days. The Player then loses their Positions.", 1, true), "and says what it takes")
CrownFallDialog.fields[1]:Type("Left the guild")
M.Click(CrownFallDialog, "^Ask$")
M.Advance(0.2)
local a = E.OpenAsk(G, "remove-player", sid .. "|" .. finn, M.now)
check(a and #a.signs == 1 and a.note == "Left the guild", "asked, with the reason: one sign-off, Ada's")
check(G.listSets[sid].members[finn] and E.IndexOf(G.lists[weapon].order, finn) ~= nil, "Finn is still on")
Main.Render()
-- the row's tags (the mock lays a row out narrower than the game, so it's the tag given that's checked here)
local function finnTags()
	local found
	local function walk(f)
		if not f.shown then return end
		if f.tags and f.name and f.name.GetText and tostring(f.name:GetText()):find("Finn Marsh", 1, true) then found = f end
		for _, c in ipairs(f.children) do walk(c) end
	end
	walk(CrownFallMain)
	local r = {}
	for _, t in ipairs(found and found.tags or {}) do r[#r + 1] = tostring(t.text:GetText()) end
	return table.concat(r, ",")
end
check(finnTags():find("Removing?", 1, true), "Finn's row says an ask is open")
Main.PlayerMenu(CrownFallMain, G, sid, weapon, finn)
check(#M.Find(CrownFallMenu, "^Cancel the request to remove them$") == 1, "the asker can withdraw it")
check(#M.Find(CrownFallMenu, "^Remove from this List Set%.%.%.$") == 0, "no second ask")
CrownFallMenu:Hide()
check(tasks():find("Removing Finn Marsh from Deadmines: 1 of 3 sign-offs", 1, true), "the asker's tasks show it waiting")

-- Bram signs off on his own copy; Cora on hers
local BG, CG = theirCopy(), theirCopy()
local bs = assert(E.SignAsk(BG, bram(), a.id))
send("Cora-Vell", { copyOf(bs) })
check(#G.asks[a.id].signs == 2, "Bram's sign-off, sent by Cora's copy, counts as Bram's (decision 195)")
send("Bram-Oakhart", { copyOf(bs) })
check(#G.asks[a.id].signs == 2 and G.listSets[sid].members[finn], "and only once; Finn is still on")
E.Add(CG, copyOf(bs), M.now)
local cs = assert(E.SignAsk(CG, cora(), a.id))
send("Cora-Vell", { copyOf(cs) })
check(not G.listSets[sid].members[finn] and E.IndexOf(G.lists[weapon].order, finn) == nil, "the third sign-off takes Finn off")
Main.Dirty(); M.Advance(0.2)
check(not M.Texts(CrownFallMain):find("Finn Marsh", 1, true), "and off the List on screen")
check(C.Describe(G, G.byId[cs.id]):find("Finn Marsh is removed from every List in Deadmines", 1, true), "the Log says so")

-- ---------------------------------------------------------------- an ask from another officer: Ada signs off
local cora2 = E.PlayerOfChar(G, "Cora Vell")
local BG2 = theirCopy()
local ask2 = assert(E.AskRemove(BG2, bram(), sid, cora2, "Moved to the other team"))
send("Bram-Oakhart", { copyOf(ask2) })
check(tasks():find("Sign off on removing Cora Vell from Deadmines? (1 of 3)", 1, true), "Ada's tasks ask her to sign off")
Main.OpenAsk(G.asks[ask2.id])
M.Advance(0.2)
words = M.Texts(CrownFallDialog)
check(words:find("Bram Oakhart asked to remove Cora Vell from every List in Deadmines", 1, true) and words:find("Reason: Moved to the other team", 1, true),
	"the task opens the sign-off, with the reason")
M.Click(CrownFallDialog, "^Sign off$")
M.Advance(0.2)
check(#G.asks[ask2.id].signs == 2 and E.HasSigned(G, G.asks[ask2.id], "Ada Brightwater"), "Ada's sign-off counts: 2 of 3")
check(G.listSets[sid].members[cora2], "Cora is still on")

-- ---------------------------------------------------------------- Reset the guild's settings: an ask
assert(ns.Record("ChangeSetting", "topN", 3))
Main.Open("settings", "guild")
M.Advance(0.2)
M.Click(CrownFallMain, "^Reset%.%.%.$")
words = M.Texts(CrownFallDialog)
check(words:find("Ask to reset every guild setting to default?", 1, true) and words:find("3 officers need to sign off, including you", 1, true), "the confirm asks, and says what it takes")
M.Click(CrownFallDialog, "^Ask$")
M.Advance(0.2)
local ra = E.OpenAsk(G, "reset-settings", nil, M.now)
check(ra and ra.rec == "Ada Brightwater", "asked")
check(G.settings.topN == 3, "nothing reset yet")
words = M.Texts(CrownFallMain)
check(words:find("1 of 3 sign-offs", 1, true) and words:find("Ada Brightwater asked to reset the guild's settings", 1, true), "the section shows the ask")
check(#M.Find(CrownFallMain, "^Reset%.%.%.$", "Button") == 0, "no second ask")
check(#M.Find(CrownFallMain, "^Cancel request$", "Button") >= 1, "the asker can withdraw")
BG, CG = theirCopy(), theirCopy()
bs = assert(E.SignAsk(BG, bram(), ra.id))
send("Bram-Oakhart", { copyOf(bs) })
check(G.settings.topN == 3, "two of three: nothing yet")
E.Add(CG, copyOf(bs), M.now)
cs = assert(E.SignAsk(CG, cora(), ra.id))
send("Cora-Vell", { copyOf(cs) })
check(G.settings.topN == E.DEFAULTS.topN, "the third sign-off resets it")
Main.Dirty(); M.Advance(0.2)
check(#M.Find(CrownFallMain, "^Reset%.%.%.$", "Button") == 1, "the section is back to its button")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
