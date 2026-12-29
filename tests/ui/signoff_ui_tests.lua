-- Sign-offs on screen (decision 114): List Sets archive, and an archived one is deleted for good once three officers
-- sign off; Import shows what a string would add before asking, and its entries join only once three officers who
-- each pasted it have signed off; the guild master's Start over takes typing the guild's name and three sign-offs.
-- A sign-off counts only when it comes from its own officer's copy. Mock results: CrownFall against the mock client.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE", 1 } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
local _, ns = client.Start()
local E, C, Main, D = ns.Engine, ns.Codec, ns.Main, ns.Dialogs
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
M.Advance(1)
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

-- Bram's and Cora's copies: everything Ada's has, then what they record themselves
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

-- ---------------------------------------------------------------- List Sets: Archive, then delete for good
Main.Open("sets")
M.Advance(0.2)
check(#M.Find(CrownFallMain, "^Delete$", "Button") == 0, "List Sets say Archive, not Delete")
M.Click(CrownFallMain, "^Archive$")
check(M.Texts(CrownFallDialog):find("an officer can restore it", 1, true), "Archive says it can be restored")
M.Click(CrownFallDialog, "^Archive$")
M.Advance(0.2)
check(G.listSets[sid].deleted, "archived")
local words = M.Texts(CrownFallMain)
check(words:find("Archived List Sets", 1, true) and words:find("Archived by Ada Brightwater", 1, true), "under Archived List Sets, saying who")
M.Click(CrownFallMain, "^Delete for good%.%.%.$")
check(M.Texts(CrownFallDialog):find("3 officers need to sign off, including you, within 7 days", 1, true), "the ask says what it takes")
M.Click(CrownFallDialog, "^Ask$")
M.Advance(0.2)
local a = E.OpenAsk(G, "delete-set", sid, M.now)
check(a and #a.signs == 1, "asked: one sign-off, Ada's")
words = M.Texts(CrownFallMain)
check(words:find("1 of 3 sign-offs", 1, true) and words:find("Signed by Ada Brightwater", 1, true), "the row shows the count and who")
check(#M.Find(CrownFallMain, "^Cancel request$", "Button") == 1 and #M.Find(CrownFallMain, "^Sign off$", "Button") == 0, "the asker can withdraw, not sign again")
check(#M.Find(CrownFallMain, "^Delete for good%.%.%.$", "Button") == 0, "no second ask while one is open")

local BG, CG = theirCopy(), theirCopy()
local bs = assert(E.SignAsk(BG, bram(), a.id))
-- passed on by Cora's copy, Bram's sign-off counts once, as Bram's (decision 195)
send("Cora-Vell", { copyOf(bs) })
check(#G.asks[a.id].signs == 2, "Bram's sign-off, sent by Cora's copy, counts as Bram's")
send("Bram-Oakhart", { copyOf(bs) })
check(#G.asks[a.id].signs == 2 and not G.listSets[sid].gone, "and only once: from Bram's own copy it adds nothing")
Main.Dirty(); M.Advance(0.2)
check(M.Texts(CrownFallMain):find("2 of 3 sign-offs", 1, true), "2 of 3")
E.Add(CG, copyOf(bs), M.now)
local cs = assert(E.SignAsk(CG, cora(), a.id))
send("Cora-Vell", { copyOf(cs) })
check(G.listSets[sid].gone, "Cora's sign-off makes three: deleted for good")
Main.Dirty(); M.Advance(0.2)
check(not M.Texts(CrownFallMain):find("Deadmines", 1, true), "and it's off the page")

-- ---------------------------------------------------------------- Import: paste, read, ask; it joins after three sign-offs
local SRC = E.NewGuild()
SRC.anchor = G.anchor
E.Rebuild(SRC, M.now)
E.CreateSet(SRC, { me = "Bram Oakhart", now = M.now + 10, rank = 1, anchor = G.anchor }, "Shadowfang", nil, nil, { { name = "Zed Quark", class = "MAGE" } }, "paste")
local str = C.Export(SRC, ns.GuildKey(), "Bram Oakhart", M.now + 10)
local _, hash = E.ImportPrint(SRC.log)
local n0 = #G.log
Main.Import()
check(M.Texts(CrownFallDialog):find("Nothing changes until 3 officers, including you,", 1, true), "the paste box says how importing works")
CrownFallDialog.box.edit:Type(str)
M.Click(CrownFallDialog, "^Next$")
M.Advance(0.2)
words = M.Texts(CrownFallDialog)
check(words:find("new to you.", 1, true) and words:find("New List Sets: Shadowfang", 1, true), "the summary says what it would add")
check(words:find("Recorded by: Bram Oakhart", 1, true), "and who recorded it")
M.Click(CrownFallDialog, "^Ask to import$")
M.Advance(0.2)
check(#G.log == n0 + 1 and G.log[#G.log].what == "import", "asking adds only the ask")
check(E.SetByName(G, "Shadowfang") == nil, "nothing from the string yet")
check(G.imports and G.imports[hash], "the string waits on this copy")
local ia = E.OpenAsk(G, "import", hash, M.now)
-- Ada pastes it again: she's signed already
Main.Import()
CrownFallDialog.box.edit:Type(str)
M.Click(CrownFallDialog, "^Next$")
M.Advance(0.2)
check(M.Texts(CrownFallDialog):find("signed off on this string already (1 of 3)", 1, true), "pasting again says she's signed")
D.Hide()
BG, CG = theirCopy(), theirCopy()
local _, why = E.SignAsk(BG, bram(), ia.id, "not the same")
check(why == "different", "a different string can't sign off")
bs = assert(E.SignAsk(BG, bram(), ia.id, hash))
send("Bram-Oakhart", { copyOf(bs) })
E.Add(CG, copyOf(bs), M.now)
cs = assert(E.SignAsk(CG, cora(), ia.id, hash))
M.printed = {}
send("Cora-Vell", { copyOf(cs) })
M.Advance(0.5)
check(G.asks[ia.id].done, "three sign-offs: done")
check(E.SetByName(G, "Shadowfang") ~= nil, "the string's entries joined this copy's Log")
check(not G.imports[hash], "and the string is let go")
local said = false
for _, m in ipairs(M.printed) do if m:find("string was imported", 1, true) then said = true end end
check(said, "a chat line says so")

-- ---------------------------------------------------------------- Erase all Lists and history: the guild master, typing the guild's name
local keepTop = G.settings.topN
Main.Open("settings", "guild")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Erase all Lists and history", 1, true), "Settings, Guild has Erase all Lists and history")
check(#M.Find(CrownFallMain, "^Copy a backup$", "Button") == 1, "with Copy a backup beside it")
M.Click(CrownFallMain, "^Erase%.%.%.$")
words = M.Texts(CrownFallDialog)
check(words:find("Loot items and Loot exceptions stay", 1, true), "it says what stays")
check(words:find("Everyone online is erased once the last officer signs off.", 1, true) and words:find("Anyone offline is erased the next time they sync with an officer.", 1, true), "and how it reaches everyone")
CrownFallDialog.fields[1]:Type("Barrow Deep")
M.Click(CrownFallDialog, "^Ask to erase$")
M.Advance(0.2)
check(CrownFallDialog:IsShown() and not E.OpenAsk(G, "start-over", nil, M.now), "the wrong name asks nothing")
CrownFallDialog.fields[1]:SetText("")
CrownFallDialog.fields[1]:Type("barrow deeps")
M.Click(CrownFallDialog, "^Ask to erase$")
M.Advance(0.2)
local sa = E.OpenAsk(G, "start-over", nil, M.now)
check(sa and sa.rec == "Ada Brightwater", "the guild's name, in any case, asks")
check(M.Texts(CrownFallMain):find("1 of 3 sign-offs", 1, true), "the section shows the count")
BG, CG = theirCopy(), theirCopy()
bs = assert(E.SignAsk(BG, bram(), sa.id))
send("Bram-Oakhart", { copyOf(bs) })
E.Add(CG, copyOf(bs), M.now)
local so = assert(E.SignAsk(CG, cora(), sa.id))
check(so.k == "start-over", "Cora's sign-off is the erase itself")
send("Cora-Vell", { copyOf(so) })
check(G.era and G.era.id == so.id, "Ada's copy is erased")
check(next(G.listSets) == nil and G.settings.topN == keepTop, "List Sets gone, settings kept")
M.sent = {}
ns.Sync.Hello()
local era
for _, s in ipairs(M.sent) do if s.text:find("^H|") then era = s.text:find(so.id, 1, true) end end
check(era, "its hello carries the start, so copies that missed it catch up")

-- a sign-off asked of one copy is answered only by that copy
M.sent = {}
ns.Sync:OnComm("CrownFall", C.Pack("R", "abcd1234", so.id, E.Key("Bram Oakhart")), "GUILD", "Cora-Vell")
M.Advance(3)
M.Advance(1)
local answered = false
for _, t in ipairs(M.Messages("GUILD")) do if t:find("^E|") then answered = true end end
check(not answered, "a fetch meant for Bram's copy isn't answered by Ada's")
ns.Sync:OnComm("CrownFall", C.Pack("R", "abcd1235", so.id, E.Key("Ada Brightwater")), "GUILD", "Cora-Vell")
for _ = 1, 10 do M.Advance(1) end -- it waits until live messages would still have room (decision 199)
for _, t in ipairs(M.Messages("GUILD")) do if t:find("^E|") then answered = true end end
check(answered, "one meant for Ada's is")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
