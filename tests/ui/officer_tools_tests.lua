-- The rest of an officer's tools, driven through the window in the mock client: guild settings and their locks,
-- LC items, Move with a reason, Add someone, Reset bids, Need pressed for someone without CrownFall, Take over, the
-- List Sets page (delete and restore), Import, the raid reminder, and the crown with its mini panel.
-- Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" }, { "Finn", "Marsh", "HUNTER" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main, D = ns.Engine, ns.Codec, ns.Main, ns.Dialogs
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local sid = set.set.id
local weapon = E.ListByName(G, sid, "Weapon")
SlashCmdList.CROWNFALL("")
Main.sid = sid

-- Settings: a number and a checkbox, each a Log entry with who changed it last
Main.Open("settings", "guild")
M.Advance(0.2)
CrownFallMain.left.pools.edit[1]:Type("3")
M.Advance(0.2)
check(G.settings.topN == 5 and Main.draft.topN == 3, "a typed number is a draft (decision 134)")
local save = M.Find(CrownFallMain, "^Save changes$", "Button")[1]
check(save and save:IsEnabled(), "a changed number can be saved")
save:Click()
M.Advance(0.2)
check(G.settings.topN == 3, "the top N is now 3")
check(M.Texts(CrownFallMain):find("Last changed by Ada Brightwater"), "the line says who changed it")
check(M.Texts(CrownFallMain):find("Every officer gets the change.", 1, true), "and that every officer gets it (decision 72)")
check(M.Tips(CrownFallMain):find("lock while a Raid is running, so each Raid keeps the same rules", 1, true), "the lock in plain words, in the (i) at the top (decisions 72 and 139)")
check(not M.Texts(CrownFallMain):find("can't change while a Raid is running", 1, true), "not a line under each group (decision 139)")
check(M.Texts(CrownFallMain):find("Only officers can change these.", 1, true), "the officers' intro (decision 72)")
M.Click(CrownFallMain, "^Make legendary items LC$")
M.Advance(0.2)
M.Click(CrownFallMain, "^Save changes$")
check(G.settings.legendaryLC == false, "the checkbox records the change")
check(C.Describe(G, G.log[#G.log]):find("Legendary items are no longer LC automatically.", 1, true), "the Log says it plainly (decision 72)")

-- Move with a reason (it's needed)
Main.Open("lists")
M.Advance(0.2)
local finn = E.PlayerOfChar(G, "Finn Marsh")
check(E.IndexOf(G.lists[weapon].order, finn) == 6, "Finn is 6th")
Main.PlayerMenu(CrownFallMain, G, sid, weapon, finn)
M.Click(CrownFallMenu, "^Move up%.%.%.$")
check(CrownFallDialog:IsShown(), "Move asks how far and why")
CrownFallDialog.fields[1]:Type("2")
M.Click(CrownFallDialog, "^Move up$")
check(CrownFallDialog:IsShown(), "no reason: it stays open")
CrownFallDialog.fields[2]:Type("Missed the call for a good reason")
M.Click(CrownFallDialog, "^Move up$")
M.Advance(0.2)
check(E.IndexOf(G.lists[weapon].order, finn) == 4, "Finn moved up two")

-- Start a Raid, then Add someone (a Guest by full name) on the Waitlist
Main.StartRaid(sid)
M.Advance(0.5)
local r = ns.Raid.Mine()
check(r ~= nil, "the Raid runs")
Main.AddSomeone(G, r)
CrownFallDialog.fields[1]:Type("Kell Thorn")
CrownFallDialog.choices[2]:Click()
M.Click(CrownFallDialog, "^Add$")
M.Advance(0.2)
local kell = E.PlayerOfChar(G, "Kell Thorn")
check(kell and r.status[kell] == "W", "Kell is rolled in on the Waitlist")
check(G.players[kell] and G.players[kell].guest, "as a Guest (not in the guild)")
check(E.IndexOf(G.lists[weapon].order, kell) > 3, "below the top 3 (the new top N)")
-- locked settings while a Raid runs (decision 57)
Main.Open("settings", "guild")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Locked while your Raid is running"), "the locked page says why")
local _, locks = M.Texts(CrownFallMain):gsub("Locked while your Raid is running", "")
check(locks == 1, "once, at the top, not under each group (decision 139): " .. locks)
local e, why = ns.Record("ChangeSetting", "topN", 5)
check(not e and why == "locked", "a locked setting is refused during a Raid")

-- LC items: mark one by item ID
local link = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
Main.Open("settings", "lc")
M.Advance(0.2)
Main.itemText = "5191"
M.Click(CrownFallMain, "^Make it LC$")
M.Advance(0.2)
check(G.lcItems["5191"] ~= nil, "the item is LC")
check(M.Texts(CrownFallMain):find("Cruel Barb"), "and listed")

-- Loot by hand, a call, Need pressed for someone without CrownFall, Reset bids
Main.Open("lists")
M.Advance(0.2)
ns.Raid.AddByHand(link)
M.Advance(0.5)
local up = E.UpNow(G, r.id)
check(up and up.item.id == 5191, "the item added by hand is up")
Main.Render()
check(M.Texts(CrownFallMain):find("LC: officers decide who gets it", 1, true), "the LC line starts LC: (decision 61)")
check(#M.Find(CrownFallMain, "^Remove LC$", "Button") == 1, "with Remove LC on the bid panel")
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local call = ns.Sync.call
ns.Sync:OnComm("CrownFall", "K|" .. call.id, "PARTY", "Bram-Oakhart")
ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|N||", "PARTY", "Bram-Oakhart")
-- the call waits a few seconds for raiders' copies before counting anyone as without CrownFall (decision 189)
M.Advance(ns.Sync.ACK_WAIT)
Main.Render()
check(M.Texts(CrownFallMain):find("No CrownFall"), "those without CrownFall are listed")
local press = M.Find(CrownFallMain, "^Need$", "Button")
check(#press >= 1, "with a Need button each")
press[1]:Click()
M.Advance(0.2)
check(#E.Bidders(G, call.e) == 2, "the pressed Need is a bidder")
M.Click(CrownFallMain, "^Reset bids$")
M.Advance(0.1)
check(CrownFallDialog:IsShown() and M.Texts(CrownFallDialog):find("Reset the bids on", 1, true), "Reset bids asks first")
check(ns.Sync.call ~= nil, "nothing is cleared before the confirm")
M.Click(CrownFallDialog, "^Reset bids$")
M.Advance(0.3)
check(ns.Sync.call == nil, "Reset bids clears the call")
check(M.Texts(CrownFallMain):find("Press Call for bids when the raid is ready.", 1, true), "the bid panel says the bids were reset")
local last = G.log[#G.log]
check(last.k == "bids-reset" and #last.cleared > 0, "the Log keeps what they said")
local resets = 0
for _, s in ipairs(M.sent) do if s.text:find("^Z|") then resets = resets + 1 end end
check(resets == 1, "the raiders are told")

-- When the game refuses addon messages, the call opens without the window: Couldn't reach, with Need (decision 73).
-- The bundled AceComm passes on only sent or not; the refusal is still noticed (the self-audit's B4).
M.refuse = 11
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
check(#M.refused > 0, "the game refused the call")
check(ns.Sync.call and ns.Sync.call.unreachable, "the call knows it couldn't reach anyone")
check(M.Texts(CrownFallMain):find("Couldn't reach", 1, true), "Couldn't reach is listed")
check(#M.Find(CrownFallMain, "^Need$", "Button") >= 2, "each with a Need button")
check(ns.Sync.Waiting() > 0, "the call waits to be sent again")
M.refuse = nil
ns.Sync.Close("now")
M.Advance(0.3)
check(M.Texts(CrownFallMain):find("Call for bids closed", 1, true), "Close now ends it")

-- The crown and the mini panel
check(CrownFallCrown and CrownFallCrown:IsShown(), "the crown shows while recording a Raid in a dungeon (decision 93)")
Main.Minimize()
check(not CrownFallMain:IsShown() and CrownFallMiniPanel:IsShown(), "minimize drops to the mini panel")
check(M.Texts(CrownFallMiniPanel):find("Cruel Barb"), "the mini panel names the item up now")
CrownFallMiniPanel.max:Click()
check(CrownFallMain:IsShown() and not CrownFallMiniPanel:IsShown(), "maximize opens the window")
CrownFallCrown:Click("LeftButton")
check(CrownFallMain:IsShown() and CrownFallMiniPanel:IsShown(), "a click on the crown opens the mini panel, and the window stays (decision 137)")
CrownFallCrown:Click("LeftButton")
check(CrownFallMain:IsShown() and not CrownFallMiniPanel:IsShown(), "and again closes the mini panel")
Main.Close()
CrownFallCrown:Click("LeftButton")
check(CrownFallMiniPanel:IsShown(), "and again opens the mini panel")
CrownFallMiniPanel.max:Click()
check(CrownFallMain:IsShown(), "its expand button opens the window")

-- The raid reminder when you leave the instance with your Raid running (decision 46)
ns.Raid.CheckLeftInstance()
M.instance = nil
ns.Raid.CheckLeftInstance()
check(CrownFallNotice and CrownFallNotice:IsShown(), "leaving the instance brings the reminder")
M.Click(CrownFallNotice, "^Still raiding$")
check(not CrownFallNotice:IsShown(), "Still raiding puts it away")
M.instance = { name = "The Deadmines", type = "party", id = 36 }

-- Take over another officer's Raid (decision 46), shown to an officer when that Raid is the current one
Main.Open("lists")
ns.Record("EndRaid", r.id, "end")
local BG = E.NewGuild()
BG.anchor = G.anchor
for _, x in ipairs(G.log) do BG.log[#BG.log + 1] = E.Copy(x) end
E.Rebuild(BG, M.now)
local bctx = { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor }
local bstart = E.StartRaid(BG, bctx, sid, { id = 36, name = "The Deadmines" })
local adaPid = E.PlayerOfChar(BG, "Ada Brightwater")
E.SetStatus(BG, bctx, bstart.raid, { [adaPid] = "P", [E.PlayerOfChar(BG, "Bram Oakhart")] = "P" })
E.AddLoot(BG, bctx, bstart.raid, { name = "Edwin VanCleef" }, { { id = 5191, name = "Cruel Barb", q = 3, class = 2, sub = 7, loc = "INVTYPE_WEAPON" } })
local fresh = {}
for _, x in ipairs(BG.log) do if not G.byId[x.id] then fresh[#fresh + 1] = x end end
ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(fresh), "GUILD", "Bram-Oakhart")
M.Advance(0.5)
check(G.raids[bstart.raid] ~= nil, "Bram's Raid arrived")
Main.Open("lists")
M.Advance(0.2)
local txt = M.Texts(CrownFallMain)
check(txt:find("Read-only while Bram Oakhart runs the Raid.", 1, true), "another officer's window is read-only (decision 70)")
check(txt:find("Loot Master: Bram Oakhart", 1, true), "the bid panel names the Loot Master")
check(#M.Find(CrownFallMain, "^Shuffle$", "Button") == 0, "no List changes while Bram runs the Raid")
-- Bram calls for bids; Ada says Need; then Ada takes over and the call carries on with its answers
ns.Sync:OnComm("CrownFall", C.Call("cT", bstart.raid, 5191, "Weapon", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
M.Click(CrownFallMain, "^Take over the Raid$")
check(CrownFallDialog:IsShown() and M.Texts(CrownFallDialog):find("You'll be its Loot Master from now on. Bram Oakhart can take it back.", 1, true), "Take over asks first, in decision 70's words")
M.Click(CrownFallDialog, "^Take over$")
M.Advance(0.3)
check(G.raids[bstart.raid].lm == "Ada Brightwater", "Ada took over Bram's Raid")
check(ns.Sync.call and ns.Sync.call.e and #E.Bidders(G, ns.Sync.call.e) == 1, "the open call carries on with its answers")
local said = false
for _, m in ipairs(M.printed) do if m:find("You're the Loot Master now.", 1, true) then said = true end end
check(said, "You're the Loot Master now.")
ns.Sync.Close("now")
ns.Sync.Done()
ns.Record("EndRaid", bstart.raid, "end")
M.Advance(0.2)

-- List Sets: archive and restore (decision 114)
Main.Open("sets")
M.Advance(0.2)
M.Click(CrownFallMain, "^Archive$")
M.Click(CrownFallDialog, "^Archive$")
M.Advance(0.2)
check(G.listSets[sid].deleted, "the List Set is archived")
check(M.Texts(CrownFallMain):find("Archived List Sets", 1, true), "under Archived List Sets")
check(#M.Find(CrownFallMain, "^Delete for good%.%.%.$", "Button") == 1, "which offers Delete for good")
M.Click(CrownFallMain, "^Restore$")
M.Advance(0.2)
check(not G.listSets[sid].deleted, "and restored")

-- Import: a CrownFall string from another copy adds what's missing, and skips what's there
local cf1 = C.Export(BG, ns.GuildKey(), "Bram Oakhart", M.now)
local before = #G.log
Main.Import()
CrownFallDialog.box.edit:Type(cf1)
M.Click(CrownFallDialog, "^Next$")
M.Advance(0.2)
check(#G.log == before, "nothing new to import: every entry was already here")
check(M.Texts(CrownFallDialog):find("nothing to import", 1, true), "it says so")
D.Hide()

-- Reset my settings puts the crown back
ns.you.crownPos = { x = 10, y = 10 }
Main.Open("settings", "you")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("These change CrownFall for you only.", 1, true), "For you says whose they are (decision 72)")
M.Click(CrownFallMain, "^Reset my settings$")
M.Click(CrownFallDialog, "^Reset$")
check(ns.you.crownPos == nil and ns.you.crown == "raids", "your settings are back to the start")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
