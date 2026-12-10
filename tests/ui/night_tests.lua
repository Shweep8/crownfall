-- A raid night in a five-player dungeon, as the Loot Master (decision 93): a List Set from pasted names, Start Raid,
-- a boss kill and its loot, Call for bids, answers from the party, Award, the winner line in party chat, Undo, the Log,
-- Export and the readable copy at logout. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_mock") and require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" }, { "Finn", "Marsh", "HUNTER" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
check(G ~= nil, "a guild copy")

-- New List Set from pasted names
Main.Open("newset")
Main.ns.name = "Deadmines"
Main.ns.how = "paste"
Main.ns.text = "1. Ada Brightwater\n2. Bram Oakhart\n3. Cora Vell\n4. Dain Holt\n5. Esme Quill\n6. Finn Marsh"
Main.Render()
check(M.Texts(CrownFallMain):find("6 Players"), "the preview counts six Players")
M.Click(CrownFallMain, "^Create the List Set$")
M.Advance(0.2)
local sid = E.SetByName(G, "Deadmines")
check(sid ~= nil, "the List Set was made")
check(G.listSets[sid].inst and G.listSets[sid].inst.id == 36, "it's for the dungeon you're in")
local weapon = E.ListByName(G, sid, "Weapon")
check(#G.lists[weapon].order == 6, "six on the Weapon List")
check(E.PlayerName(G, G.lists[weapon].order[1]) == "Ada Brightwater", "Weapon keeps the pasted order")

-- Start Raid: the party is marked Present
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Start Raid on Deadmines$")
M.Advance(0.5)
local r = ns.Raid.Mine()
check(r ~= nil, "my Raid is running")
local present = 0
for _, st in pairs(r.status) do if st == "P" then present = present + 1 end end
check(present == 5, "the five in the party are Present (" .. present .. ")")
check(Main.tab == "attendance", "Start Raid opens Attendance")
check(M.Texts(CrownFallMain):find("5 Present"), "Attendance counts five Present")

-- A boss dies and its loot is read from the corpse
local link = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.Fire("ENCOUNTER_END", 1144, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639 } })
M.loot = { { link = link, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-639-0001" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
local up = E.UpNow(G, r.id)
check(up and up.item.id == 5191, "the boss's item is up now")
check(up and up.boss and up.boss.name == "Edwin VanCleef", "with its boss")
Main.Open("lists")
M.Advance(0.2)
check(Main.ListFor(up) == weapon, "a weapon goes to the Weapon List")
check(M.Texts(CrownFallMain):find("Cruel Barb"), "the bid panel names the item")
-- decision 139: the same help every night sits in an (i), not on the page
check(M.Tips(CrownFallMain):find("Items are awarded one at a time, in the order they dropped.", 1, true), "the Loot line in plain words, in the Loot (i) (decisions 68 and 139)")
check(M.Tips(CrownFallMain):find("Bidders come from the call for bids.", 1, true), "the Lists say where bidders come from, in an (i) (decisions 73 and 139)")
check(not M.Texts(CrownFallMain):find("Items are awarded one at a time", 1, true) and not M.Texts(CrownFallMain):find("Bidders come from the call", 1, true),
	"neither takes a line on the page (decision 139)")
check(not M.Texts(CrownFallMain):find("Other covers anything else.", 1, true), "the Award Without Suicide line goes: it's the button's tooltip (decision 139)")
local aws = M.Find(CrownFallMain, "^Award Without Suicide$", "Button")[1]
check(aws and aws.tipText and aws.tipText:find("passed or sharded", 1, true), "and its tooltip still says what it's for")

-- Call for bids: the party is asked over the party addon channel
M.sent = {}
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local call = ns.Sync.call
check(call and call.open, "the call is open")
local calls = 0
for _, s in ipairs(M.sent) do if s.text:sub(1, 2) == "C|" and s.channel == "PARTY" then calls = calls + 1 end end
check(calls == 1, "the call went to the party")
check(CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown(), "the Loot Master is asked too")
-- answers from the party (Cora is a mage: she can't use a sword... she can: mages use daggers, swords no)
M.Item(2169, "Buzzer Blade", 2, 2, 7, "INVTYPE_WEAPON")
ns.Sync:OnComm("CrownFall", "K|" .. call.id, "PARTY", "Bram-Oakhart")
ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|N|2169|", "PARTY", "Bram-Oakhart")
M.Advance(0.2)
Main.Render()
local awardBtn = M.Find(CrownFallMain, "^Award to Bram$", "Button")[1]
check(awardBtn and not awardBtn:IsEnabled(), "Award waits while the call is open (decision 52)")
check(#M.Find(CrownFallMain, "^Close now$", "Button") == 1, "with Close now: " .. #M.Find(CrownFallMain, "^Close now$", "Button"))
check(M.Texts(CrownFallMain):find("Would replace Buzzer Blade", 1, true), "a Need shows what it would replace (decision 66)")
ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|N||", "PARTY", "Dain-Holt")
ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|P||", "PARTY", "Esme-Quill")
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.3)
-- Cora's copy hasn't been heard from yet: the call waits a few seconds before counting her as without CrownFall (189)
check(call.open, "the call waits a few seconds for copies not heard from yet")
M.Advance(ns.Sync.ACK_WAIT)
local bidders = E.Bidders(G, call.e)
check(#bidders == 2, "two bidders from the call")
local top = E.TopBidder(G, call.e)
check(E.PlayerName(G, top) == "Bram Oakhart", "Bram is higher on the List, so he wins")
Main.Render()
check(M.Texts(CrownFallMain):find("Award to Bram"), "Award names the winner")
check(M.Texts(CrownFallMain):find("Everyone answered.", 1, true), "the call box says how it ended")
check(M.Find(CrownFallMain, "^Award to Bram$", "Button")[1]:IsEnabled(), "Award is ready once the call closes")
local before = E.Copy(G.lists[weapon].order)
M.Click(CrownFallMain, "^Award to Bram$")
M.Advance(0.3)
local award = Main.LastAward(G, r.id)
check(award and award.k == "award" and award.to == top, "the Award is in the Log")
check(ns.Codec.AnswersLine(G, award.answers):find("would replace Buzzer Blade", 1, true), "the Log names the replaced item: " .. tostring(ns.Codec.AnswersLine(G, award.answers)))
check(G.lists[weapon].order[#G.lists[weapon].order] ~= top, "Finn (absent) stays at the bottom")
local order = G.lists[weapon].order
check(E.IndexOf(order, top) == 5, "Bram drops below the other Present Players (" .. tostring(E.IndexOf(order, top)) .. ")")
check(#M.chat == 1 and M.chat[1].channel == "PARTY", "the winner line went to party chat")
check(M.chat[1] and M.chat[1].text:find("Bram Oakhart wins") and M.chat[1].text:find("Next up: Ada Brightwater"), "it names who's next: " .. tostring(M.chat[1] and M.chat[1].text))
check(ns.Sync.call == nil, "the call is done")
check(not CrownFallNeedOrPass:IsShown(), "the Need or Pass window is put away")
-- decision 185: the Last 3 Suicides box in place of the Winner line; a posted line needs no word, and who stayed put is
-- in the title's (i)
check(M.Texts(CrownFallMain):find("Last 3 Suicides", 1, true), "the Last 3 Suicides box shows the Award")
check(not M.Texts(CrownFallMain):find("Not posted", 1, true), "the winner line was posted, so it doesn't say otherwise")
check(M.Tips(CrownFallMain):find("Absent Players and hidden Guests stayed put.", 1, true), "it says who stayed put (decision 72)")

-- Undo asks first, then puts everyone back
M.Click(CrownFallMain, "^Undo$")
check(CrownFallDialog:IsShown(), "Undo asks first")
check(CrownFallDialog.text.text:find("from 5th back to 2nd on the Weapon List"), "it says who moves where: " .. tostring(CrownFallDialog.text.text))
M.Click(CrownFallDialog, "^Undo$")
M.Advance(0.3)
check(G.undone[award.id], "the Award is undone")
local same = true
for i, pid in ipairs(before) do if G.lists[weapon].order[i] ~= pid then same = false end end
check(same, "everyone is back where they were")
check(E.UpNow(G, r.id) and E.UpNow(G, r.id).item.id == 5191, "the item is up again")

-- Award Without Suicide
M.Click(CrownFallMain, "^Award Without Suicide$")
check(CrownFallDialog:IsShown(), "Award Without Suicide asks what happened")
CrownFallDialog.choices[2]:Click()
-- decision 186: a pick and what happened, every time
local nosBtn = M.Find(CrownFallDialog, "^Award Without Suicide$", "Button")[1]
check(nosBtn.enabled == false and nosBtn.tipText == "Say what happened first, so everyone knows.", "Sharded alone isn't enough: it asks what happened")
CrownFallDialog.fields[1]:Type("nobody here could use it.")
check(nosBtn.enabled ~= false, "with the words, it can go")
M.Click(CrownFallDialog, "^Award Without Suicide$")
M.Advance(0.3)
local nos = Main.LastAward(G, r.id)
check(nos and nos.k == "award-no-suicide" and nos.note == "Sharded. Nobody here could use it", "Sharded and the words are kept as its note (" .. tostring(nos and nos.note) .. ")")
check(E.UpNow(G, r.id) == nil, "nothing left to bid on")

-- The Log shows the night, Find and Filter work
Main.Open("log")
M.Advance(0.2)
local logText = M.Texts(CrownFallMain)
check(logText:find("Raid started") or logText:find("started"), "the Log shows the Raid's start")
Main.log.find = "bram"
Main.Render()
check(M.Texts(CrownFallMain):find("Every night"), "Find looks through every night")
Main.log.find = ""
Main.log.kind = "awards"
Main.Render()
check(M.Texts(CrownFallMain):find("hidden"), "the Filter says how many are hidden")
Main.log.kind = "all"

-- Export: rows for a spreadsheet, the CrownFall string, and the readable copy at logout
Main.Open("settings", "export")
M.Advance(0.2)
M.Click(CrownFallMain, "^Make the export$")
local rows = CrownFallDialog.box.edit.text
check(rows and rows:find("^Date\tRealm time\tNight"), "the export starts with its header row")
check(select(2, rows:gsub("\n", "")) >= 5, "one row per entry")
check(CrownFallDialog.box.edit.highlighted, "the rows are selected, ready for Ctrl+C")
CrownFallDialog:Hide()
M.Click(CrownFallMain, "^Make the CrownFall string$")
local cf1 = CrownFallDialog.box.edit.text
check(cf1:sub(1, 4) == "CF1:", "the CrownFall string")
local data = C.Import(cf1)
check(data and #data.log == #G.log, "it holds the whole Log")
CrownFallDialog:Hide()
M.Fire("PLAYER_LOGOUT")
local rd = CrownFallDB.readable
check(rd and rd.log and rd.log[1]:find("^Date"), "the readable copy is written at logout")
check(rd and #rd.positions > 1 and #rd.attendance > 1, "with Positions and Attendance")
local saved = CrownFallDB.guilds[ns.GuildKey()]
check(saved and #saved.log > 0 and saved.players == nil and saved.raids == nil and saved.lists == nil and saved.byId == nil,
	"the saved file keeps the Log, not what loading works out again (the scale profiling)")
check(ns.Guild() == saved and next(saved.raids) ~= nil and next(saved.players) ~= nil, "loading works it out again")

-- End Raid asks first
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^End Raid$")
M.Click(CrownFallDialog, "^End Raid$")
M.Advance(0.2)
check(ns.Raid.Mine() == nil, "the Raid ended")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
