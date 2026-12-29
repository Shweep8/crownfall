-- A raider in a party of five (decisions 80 to 86, 93): the Loot Master's entries arrive over the guild channel, a
-- call opens the Need or Pass window with the red armor line, the answer goes to the party, the window can be closed
-- and shown again, the time runs out, and a Waitlist Player isn't asked. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "PALADIN", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
check(not ns.AmOfficer(), "a raider isn't an officer")

-- The Loot Master's copy, in the same mock: Bram makes a List Set, starts a Raid, marks the party Present, adds loot
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local names = {}
for _, n in ipairs({ { "Bram Oakhart", "WARRIOR" }, { "Ada Brightwater", "PALADIN" }, { "Cora Vell", "PALADIN" }, { "Dain Holt", "ROGUE" }, { "Esme Quill", "PRIEST" } }) do
	names[#names + 1] = { name = n[1], class = n[2] }
end
local set = E.CreateSet(BG, bram(), "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local start = E.StartRaid(BG, bram(), set.set.id, { id = 36, name = "The Deadmines" })
local st = {}
for pid in pairs(BG.listSets[set.set.id].members) do st[pid] = "P" end
E.SetStatus(BG, bram(), start.raid, st)
M.Item(10399, "Blackened Defias Armor", 3, 4, 2, "INVTYPE_CHEST")
M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
E.AddLoot(BG, bram(), start.raid, { name = "Edwin VanCleef" }, { { id = 10399, name = "Blackened Defias Armor", q = 3, class = 4, sub = 2, loc = "INVTYPE_CHEST" } })
-- sent the way Bram's CrownFall sends: through AceComm, in pieces, arriving as CHAT_MSG_ADDON events
M.sent = {}
ns.Sync:SendCommMessage("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD")
M.Advance(10)
local pieces = M.sent
check(#pieces > 1, "the Log goes in several pieces (" .. #pieces .. ")")
M.sent = {}
for _, p in ipairs(pieces) do M.Fire("CHAT_MSG_ADDON", p.prefix, p.text, "GUILD", "Bram-Oakhart") end
M.Advance(1)
check(#G.log == #BG.log, "the Loot Master's entries arrived and applied (" .. #G.log .. "/" .. #BG.log .. ")")
local r = ns.Raid.Current()
check(r and r.lm == "Bram Oakhart", "Bram's Raid is the current one")
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Up for bids"), "a raider sees Up for bids")
check(#M.Find(CrownFallMain, "^Start Raid") == 0, "and no Start Raid")
-- Where you stand (decision 139): with everyone here, each List gives one Position; "among Present" only when it differs
check(M.Texts(CrownFallMain):find("3rd of 5", 1, true) and not M.Texts(CrownFallMain):find("among Present", 1, true),
	"everyone's Present, so it says 3rd of 5 and no more")
check(M.Texts(CrownFallMain):find("Read-only. Only officers can change these Lists.", 1, true), "a raider's Read-only line stays on the page")
local armorList = E.ListByName(G, set.set.id, "Armor")
local ahead = G.lists[armorList].order[1]
G.raids[start.raid].status[ahead] = "A"   -- as if the first on Armor were marked Absent: only the picture is checked here
ns.Main.Render()
check(M.Texts(CrownFallMain):find("3rd of 5, 2nd among Present", 1, true), "with someone ahead away, both numbers show")
G.raids[start.raid].status[ahead] = "P"
ns.Main.Render()

-- A call for leather armor: a paladin is asked (not their armor type), with the red line (decision 81)
M.sent = {}
ns.Sync:OnComm("CrownFall", C.Call("c1", start.raid, 10399, "Armor", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
local acks = 0
for _, s in ipairs(M.sent) do if s.text == "K|c1" and s.channel == "PARTY" then acks = acks + 1 end end
check(acks == 1, "CrownFall tells the Loot Master it's here")
check(CrownFallNeedOrPass:IsShown(), "the Need or Pass window comes up")
check(CrownFallNeedOrPass.armor.text and CrownFallNeedOrPass.armor.text:find("Not your armor type"), "with the red armor line")
check(CrownFallNeedOrPass.where.text:find("Armor List. You're 3rd"), "and your Position: " .. tostring(CrownFallNeedOrPass.where.text))
check(ns.Dialogs.MyTag() == "waiting", "Waiting for your answer")
-- close it, then show it again from the window (decision 85)
CrownFallNeedOrPass.close:Click()
check(not CrownFallNeedOrPass:IsShown(), "the close button puts it away")
ns.Main.Render()
M.Click(CrownFallMain, "^Show Need or Pass$")
check(CrownFallNeedOrPass:IsShown(), "Show Need or Pass brings it back")
M.sent = {}
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
local answered
for _, s in ipairs(M.sent) do if s.text:find("^A|c1|N") and s.channel == "PARTY" then answered = true end end
check(answered, "the Need went to the party")
check(ns.Dialogs.MyTag() == "need", "You said Need")
-- the time runs out
M.Advance(70)
check(not CrownFallNeedOrPass:IsShown(), "the window goes when the time is up")
ns.Main.Render()
check(M.Texts(CrownFallMain):find("The call is closed"), "the call is closed")
check(M.Texts(CrownFallMain):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find("Cora Vell, 3rd", 1, true), "each Need on its own line with its Position (decision 66)")
-- Bram awards it: the raider's call is done once the Award arrives (decision 80)
local upB = E.UpNow(BG, start.raid)
local armor = E.ListByName(BG, set.set.id, "Armor")
local cora = E.PlayerOfChar(BG, "Cora Vell")
local aw = E.Award(BG, bram(), start.raid, upB.key, armor, cora, { cora }, nil)
check(aw ~= nil, "Bram's copy records the Award")
ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries({ BG.log[#BG.log] }), "GUILD", "Bram-Oakhart")
M.Advance(0.5)
check(ns.Sync.call == nil, "the raider's call is done after the Award")

-- A call during a fight waits (decision 80)
ns.Sync:OnComm("CrownFall", "X|c1|time", "PARTY", "Bram-Oakhart")
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
ns.Sync:OnComm("CrownFall", C.Call("c2", start.raid, 5191, "Weapon", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.5)
check(not CrownFallNeedOrPass:IsShown(), "no window during a fight")
check(not CrownFallMain:IsShown(), "the window fades out in a fight")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
ns.Sync:OnComm("CrownFall", "U|c2|30", "PARTY", "Bram-Oakhart")
M.Advance(0.5)
check(CrownFallMain:IsShown(), "the window comes back after the fight")
check(CrownFallNeedOrPass:IsShown(), "and the call resumes with the time that was left")
check(math.abs(ns.Sync.Left() - 29.5) < 1.5, "about 30 seconds left: " .. ns.Sync.Left())
check(ns.Dialogs.MyTag() == "waiting", "a paladin can use a sword: waiting for the answer")

-- Bram resets the bids (decision 77)
ns.Sync:OnComm("CrownFall", "Z|c2", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(not CrownFallNeedOrPass:IsShown(), "a reset closes the window")
check(ns.Dialogs.MyTag() == "reset", "Bids reset")
check(M.Texts(CrownFallMain):find("Bram Oakhart reset the bids, so you'll answer again on the next call for bids.", 1, true), "with who reset them")

-- the Waitlist isn't asked (decision 83)
local me = E.PlayerOfChar(G, "Cora Vell")
E.SetStatus(BG, bram(), start.raid, { [me] = "W" })
ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries({ BG.log[#BG.log] }), "GUILD", "Bram-Oakhart")
M.Advance(0.5)
ns.Dialogs.NeedOrPass(false)
ns.Sync:OnComm("CrownFall", C.Call("c3", start.raid, 10399, "Armor", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(not CrownFallNeedOrPass:IsShown(), "a Waitlist Player gets no window")
check(ns.Dialogs.MyTag() == "waitlist", "On the Waitlist")
ns.Main.Render()
check(M.Texts(CrownFallMain):find("Waitlisted Players can't Need or Pass.", 1, true), "with why (decision 83)")

-- Just me on the Log: the night you raided, and where you stood before and after it (decisions 44 and 63)
ns.Main.Open("log")
ns.Main.log.just = true
ns.Main.Render()
local logText = M.Texts(CrownFallMain)
check(logText:find("You raided with Bram Oakhart's group.", 1, true), "Just me says who you raided with")
check(logText:find("before this night", 1, true), "and your Positions before and after the night")
local logTips = M.Tips(CrownFallMain)
check(logTips:find("Times follow your game clock, set to realm time", 1, true), "the Log says which clock it shows, in its (i) (decisions 43, 72 and 139)")
check(logTips:find("Everything both groups did, one night at a time. Read-only.", 1, true), "a raider reads the Log intro in the (i) (decisions 72 and 139)")
ns.Main.log.just = false

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
