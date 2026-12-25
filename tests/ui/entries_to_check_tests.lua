-- An officer's Log page when something waits for an officer's word (decision 197, the audit of 25 Dec): entries show with
-- their dates, eight at a time, and the buttons are for the ones on screen. An erase of all Lists and history, or a trim
-- of the Log, shows on its own with who signed it off, and asks once more before it's taken. An import that would erase
-- what's here says so first. The officers' copies say who missed an erase or trim.
-- Ada is an officer; Bram is the guild master, Cora and Dain officers, Eve and Finn raiders. Other copies' messages are
-- handed to Ada's CrownFall as the game would. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 1 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Dain", "Holt", "ROGUE", 1 }, { "Eve", "Stone", "DRUID", 2 }, { "Finn", "Marlow", "MAGE", 2 } })
M.rank = 1
local _, ns = client.Start()
local E, C, Sync, Main = ns.Engine, ns.Codec, ns.Sync, ns.Main
local GM, ADA, CORA, DAIN, EVE = "Bram Oakhart", "Ada Brightwater", "Cora Vell", "Dain Holt", "Eve Stone"
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local win = CrownFallMain
local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function copyOf(e) return C.UnpackEntries(C.PackEntries({ e }))[1] end
local function send(sender, ...) from(sender, "E|-|" .. C.PackEntries({ ... })) end
local function ctx(who, rank) return { me = who, now = ns.Now(), rank = rank, anchor = G.anchor } end
local function names(...)
	local r = {}
	for _, n in ipairs({ ... }) do r[#r + 1] = { name = n, class = "MAGE" } end
	return r
end
local function guild(log)
	local X = E.NewGuild()
	X.anchor = G.anchor
	for i, e in ipairs(log or {}) do X.log[i] = copyOf(e) end
	E.Rebuild(X, M.now)
	return X
end
local function page(tab) Main.Open(tab or "log"); M.Advance(0.2); return M.Texts(win) end
local function has(text, pat, msg) check(text:find(pat, 1, true) ~= nil, msg) end
local function signed(X, how)
	local ask = assert(E[how](X, ctx(GM, 0), ns.guildName))
	assert(E.SignAsk(X, ctx(CORA, 1), ask.id))
	return assert(E.SignAsk(X, ctx(DAIN, 1), ask.id))
end

local B = guild()
local cs = assert(E.CreateSet(B, ctx(GM, 0), "Onyxia", nil, nil, names(ADA, GM, CORA, DAIN, EVE), "paste"))
send(GM, cs)
local eve = E.PlayerOfChar(G, EVE)
check(#G.log == 1 and eve ~= nil, "Ada's copy has the List Set")
check(not page():find("for an officer to confirm", 1, true), "nothing waits: the Log page says nothing about it")

-- ---------------------------------------------------------------- entries, eight at a time
local list = {}
for i = 1, 10 do
	local t = M.now - 3000 + i * 60
	list[i] = { k = "note", pid = eve, note = "note " .. i, rec = CORA, t = t, s = i, id = CORA .. "@" .. t .. "." .. i }
	list[i].h = C.Fingerprint(list[i])
end
send(EVE, unpack(list))
local text = page()
has(text, "10 entries wait for an officer to confirm them", "ten wait")
has(text, "2 more show here once you've decided on these.", "eight show, and it says two more follow")
has(text, "recorded by Cora Vell", "each says who recorded it")
has(text, ns.Day(list[1].t) .. " " .. ns.Clock(list[1].t) .. ", recorded by", "and when")
M.Click(win, "^Take them$")
M.Advance(0.5)
local inLog = 0
for _, e in ipairs(list) do if G.byId[e.id] then inLog = inLog + 1 end end
check(inLog == 8 and #Sync.Unverified() == 2, "Take them takes the eight on screen, not the two it hasn't shown (" .. inLog .. ")")
text = page()
has(text, "2 entries wait for an officer to confirm them", "then the other two show")
M.Click(win, "^Leave them out$")
M.Advance(0.5)
check(#Sync.Unverified() == 0 and not page():find("for an officer to confirm", 1, true), "Leave them out: nothing waits any more")
inLog = 0
for _, e in ipairs(list) do if G.byId[e.id] then inLog = inLog + 1 end end
check(inLog == 8, "and the eight stay")

-- ---------------------------------------------------------------- an erase, on its own
M.Advance(10)
local so = signed(guild(G.log), "AskStartOver")
send(EVE, so)
M.Advance(1)
check(not page():find("An erase of all Lists and history", 1, true), "an erase from a raider's copy: for a minute the officers' copies may settle it")
M.Advance(Sync.START_SHOWN + 1)
text = page()
has(text, "An erase of all Lists and history waits for an officer to decide", "then Ada is asked")
has(text, "signed off by Bram Oakhart, Cora Vell and Dain Holt. Eve Stone's copy sent it.", "with who signed it off and whose copy sent it")
check(not text:find("has never known", 1, true), "she knows all three as officers, so there's no warning about them")
M.Click(win, "^Take the erase$")
M.Advance(0.3)
text = M.Texts(UIParent)
has(text, "Erase your copy?", "Take the erase asks once more")
has(text, "copy a backup first in Settings, under Export", "and names the backup")
check(E.SetsInOrder(G, true)[1] ~= nil, "nothing is erased yet")
M.Click(UIParent, "^Not now$")
M.Advance(0.3)
check(G.held[so.id] ~= nil and E.SetsInOrder(G, true)[1] ~= nil, "Not now: it still waits")
page()
M.Click(win, "^Leave it out$")
M.Advance(0.5)
check(not G.held[so.id] and not page():find("An erase of all Lists and history", 1, true), "Leave it out: gone")
send(EVE, so)
M.Advance(Sync.START_SHOWN + 5)
check(not page():find("An erase of all Lists and history", 1, true), "and a raider's copy doesn't bring it back")

-- ---------------------------------------------------------------- a trim, taken by hand
M.Advance(10)
local trim = signed(guild(G.log), "AskFreshStart")
send(EVE, trim)
M.Advance(Sync.START_SHOWN + 5)
has(page(), "A trim of the Log waits for an officer to decide", "a trim has its own words")
M.Click(win, "^Take the trim$")
M.Advance(0.3)
M.Click(UIParent, "^Trim my copy$")
M.Advance(0.5)
check(G.byId[trim.id] ~= nil and E.SetsInOrder(G, true)[1] and E.SetsInOrder(G, true)[1].name == "Onyxia", "taken: the Log starts from the trim, and the List Set is still here")

-- ---------------------------------------------------------------- an import that would erase
M.Advance(200)
local later = signed(guild(G.log), "AskStartOver")
local words, new, careful = C.ImportSummary(G, { later })
check(careful and new == 1 and words:find("^Careful: this string starts from an erase") ~= nil, "a string that starts from an erase says so before anything else")
words, new, careful = C.ImportSummary(G, { copyOf(assert(E.SetNote(guild(G.log), ctx(GM, 0), eve, "x"))) })
check(not careful and new == 1 and not words:find("Careful", 1, true), "an ordinary one doesn't")

-- ---------------------------------------------------------------- whose copy missed it
local old = guild({ cs })
from(CORA, C.Pack("H", "0.4.2", #old.log, cs.t, table.concat(E.Heads(old, 8), ","), "", "", ""))
M.Advance(1)
Main.Open("settings")
M.Advance(0.2)
text = M.Texts(win)
if not text:find("Officers' copies", 1, true) then M.Click(win, "^Guild$"); M.Advance(0.2); text = M.Texts(win) end
has(text, "Missed an erase or trim", "Settings, under Officers' copies, says Cora's copy missed it")

-- ---------------------------------------------------------------- a guild whose old officers are gone
-- Ada took over with a new install; the officers who trimmed the Log have left the guild, and only raiders are online
M.Advance(700)
ns.db.guilds[ns.GuildKey()] = nil
ns.ResetCache()
Sync.heard, Sync.copies = {}, {}
M.rank = 0
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Eve", "Stone", "DRUID", 2 }, { "Finn", "Marlow", "MAGE", 2 } })
M.Fire("GUILD_ROSTER_UPDATE", false)
G = ns.Guild()
local gone = guild()
local set = assert(E.CreateSet(gone, ctx("Otto Merrow", 0), "Molten Core", nil, nil, names(ADA, EVE), "paste"))
local tidy = assert(E.AskFreshStart(gone, ctx("Otto Merrow", 0)))
assert(E.SignAsk(gone, ctx("Pia Lund", 1), tidy.id))
tidy = assert(E.SignAsk(gone, ctx("Quin Ross", 1), tidy.id))
send(EVE, tidy)
M.Advance(Sync.START_SHOWN + 5)
text = page()
has(text, "Your copy has never known Otto Merrow, Pia Lund and Quin Ross as an officer.", "their trim shows, with the names this copy doesn't know")
M.Click(win, "^Take the trim$")
M.Advance(0.3)
M.Click(UIParent, "^Trim my copy$")
M.Advance(0.5)
check(G.byId[tidy.id] ~= nil and E.SetsInOrder(G, true)[1] and E.SetsInOrder(G, true)[1].name == "Molten Core", "the new guild master can take it, and has the guild's Lists")

check(#M.errors == 0, "no errors caught at the end")
for _, e in ipairs(M.errors) do print("error: " .. tostring(e)) end
