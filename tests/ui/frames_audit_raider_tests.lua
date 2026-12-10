-- The Frames self-audit (SELF-AUDIT.md, C8, C14, C15, C16), a raider: the Loot Master's entries arrive over the guild
-- channel and his calls over the party. Each part fails on 0.1.0-beta3 and passes with its fix. Mock results:
-- CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "PALADIN", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main, D = ns.Engine, ns.Codec, ns.Main, ns.Dialogs
local G = ns.Guild()
check(not ns.AmOfficer(), "a raider isn't an officer")

-- Bram's copy: a List Set, a Raid with everyone Present, a leather chest up for bids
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
local rid = start.raid
local st = {}
for pid in pairs(BG.listSets[set.set.id].members) do st[pid] = "P" end
E.SetStatus(BG, bram(), rid, st)
M.Item(10399, "Blackened Defias Armor", 3, 4, 2, "INVTYPE_CHEST")
M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.Item(1156, "Lavishly Jeweled Ring", 3, 4, 0, "INVTYPE_FINGER")
local ARMOR = { id = 10399, name = "Blackened Defias Armor", q = 3, class = 4, sub = 2, loc = "INVTYPE_CHEST" }
local BARB = { id = 5191, name = "Cruel Barb", q = 3, class = 2, sub = 7, loc = "INVTYPE_WEAPON" }
local RING = { id = 1156, name = "Lavishly Jeweled Ring", q = 3, class = 4, sub = 0, loc = "INVTYPE_FINGER" }
E.AddLoot(BG, bram(), rid, { name = "Edwin VanCleef" }, { ARMOR })
local sentN = 0
local function deliver()
	local list = {}
	for i = sentN + 1, #BG.log do list[#list + 1] = BG.log[i] end
	sentN = #BG.log
	if #list > 0 then ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", "Bram-Oakhart") end
	M.Advance(0.5)
end
local function party(msg) ns.Sync:OnComm("CrownFall", msg, "PARTY", "Bram-Oakhart"); M.Advance(0.3) end
deliver()
check(#G.log == #BG.log, "Bram's entries arrived")
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local esme = E.PlayerOfChar(BG, "Esme Quill")
local cora = E.PlayerOfChar(BG, "Cora Vell")

-- C16: a raider reads For the guild; its number boxes can't be typed in
Main.Open("settings", "guild")
M.Advance(0.2)
local nums = {}
for _, e in ipairs(CrownFallMain.left.pools.edit or {}) do if e:IsShown() then nums[#nums + 1] = e end end
check(#nums == 4, "C16: four number boxes (" .. #nums .. ")")
local open = 0
for _, e in ipairs(nums) do if e:IsEnabled() then open = open + 1 end end
check(open == 0, "C16: none can be typed in by a raider (" .. open .. " open)")
for _, e in ipairs(nums) do e:Type("7") end
M.Advance(0.2)
check(next(Main.draft) == nil, "C16: typing there changes nothing")
check(#M.Find(CrownFallMain, "^Save changes$", "Button") == 0, "C16: and offers no Save changes")
Main.Open("lists")
M.Advance(0.2)

-- C15: the mini panel while a call is open: the time left and Show Need or Pass, before and after answering
party(C.Call("c1", rid, 10399, "Armor", 60) .. "|")
check(CrownFallNeedOrPass:IsShown(), "the Need or Pass window comes up")
Main.Minimize()
M.Advance(0.3)
check(CrownFallMiniPanel:IsShown(), "the mini panel is up")
check(M.Texts(CrownFallMiniPanel):find("seconds left", 1, true), "C15: it shows the time left")
CrownFallNeedOrPass.close:Click()
M.Advance(0.3)
check(#M.Find(CrownFallMiniPanel, "^Show Need or Pass$", "Button") == 1, "C15: and Show Need or Pass while waiting")
M.Click(CrownFallMiniPanel, "^Show Need or Pass$")
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
check(D.MyTag() == "need", "the Need is in")
CrownFallNeedOrPass.close:Click()
M.Advance(0.3)
check(#M.Find(CrownFallMiniPanel, "^Show Need or Pass$", "Button") == 1, "C15: after answering, Show Need or Pass is still there, to change it")
M.Advance(70)
local text = M.Texts(CrownFallMiniPanel)
check(text:find("The call is closed.", 1, true), "C15: when the time's up it says the call is closed")
check(not text:find("seconds left", 1, true), "C15: with no time left shown")
check(#M.Find(CrownFallMiniPanel, "^Show Need or Pass$", "Button") == 0, "C15: and no Show Need or Pass")

-- C8 and C15: Bram resets the bids, then uses Award Without Suicide with no new call
party("Z|c1")
check(D.MyTag() == "reset", "Bids reset")
check(M.Texts(CrownFallMiniPanel):find("Bram Oakhart reset the bids", 1, true), "C15: the mini panel says who reset them")
E.SetStatus(BG, bram(), rid, { [esme] = "A" })
deliver()
check(D.MyTag() == "reset", "C8: another entry doesn't end the reset")
E.AwardNoSuicide(BG, bram(), rid, E.UpNow(BG, rid).key, "Sharded. Nobody here could use it", nil, nil)
deliver()
check(D.MyTag() ~= "reset", "C8: the reset tag goes once the item is settled")
M.Advance(0.3)
text = M.Texts(CrownFallMiniPanel)
check(not text:find("Bids reset", 1, true) and not text:find("reset the bids", 1, true), "C8: the mini panel drops it")
Main.Open("lists")
M.Advance(0.2)
check(not M.Texts(CrownFallMain):find("reset the bids", 1, true), "C8: so does Up for bids")
check(not M.Texts(CrownFallMain):find("Bids reset", 1, true), "C8: tag and all")

-- C14: a 12-hour clock: Latest winners' times fit their column
C_CVar.GetCVarBool = function() return false end
E.AddLoot(BG, bram(), rid, { name = "Edwin VanCleef" }, { BARB, BARB })
deliver()
party(C.Call("c2", rid, 5191, "Weapon", 60) .. "|")
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
local up = E.UpNow(BG, rid)
local weapon = E.ListByName(BG, set.set.id, "Weapon")
E.Award(BG, bram(), rid, up.key, weapon, cora, { cora }, nil)
deliver()
check(ns.Sync.call == nil, "the first Cruel Barb is awarded")
Main.Render()
local times = 0
for _, fs in ipairs(CrownFallMain.right.pools.text or {}) do
	local t = fs:IsShown() and fs:GetText()
	if type(t) == "string" and t:find("^%d+:%d%d [ap]m$") then
		times = times + 1
		check(fs:GetStringWidth() <= fs:GetWidth(), "C14: " .. t .. " fits its column (" .. fs:GetStringWidth() .. " in " .. fs:GetWidth() .. ")")
	end
end
check(times == 1, "C14: Latest winners shows the Award's time (" .. times .. ")")
C_CVar.GetCVarBool = function(n) return n == "timeMgrUseMilitaryTime" end

-- C8: the second Cruel Barb is reset: the first one's Award doesn't end that reset; a new call and its Award do
party(C.Call("c3", rid, 5191, "Weapon", 60) .. "|")
party("Z|c3")
check(D.MyTag() == "reset", "C8: the second Cruel Barb's bids are reset")
E.SetStatus(BG, bram(), rid, { [esme] = "P" })
deliver()
check(D.MyTag() == "reset", "C8: the earlier Award of the same item doesn't end it")
party(C.Call("c4", rid, 5191, "Weapon", 60) .. "|")
check(D.MyTag() == "waiting", "C8: a new call asks again")
up = E.UpNow(BG, rid)
E.Award(BG, bram(), rid, up.key, weapon, cora, { cora }, nil)
deliver()
check(D.MyTag() == nil, "C8: its Award ends the call")

-- C8: a reset on an item this copy hasn't heard of yet: its Award Without Suicide still ends the reset
E.AddLoot(BG, bram(), rid, { name = "Edwin VanCleef" }, { RING })
sentN = #BG.log   -- the loot entry is late
party(C.Call("c5", rid, 1156, "Weapon", 60) .. "|")
party("Z|c5")
check(D.MyTag() == "reset", "C8: the Ring's bids are reset")
M.Advance(10)
E.AwardNoSuicide(BG, bram(), rid, E.UpNow(BG, rid).key, "Passed. Nobody needed it", nil, nil)
sentN = sentN - 1
deliver()
check(D.MyTag() ~= "reset", "C8: its Award Without Suicide ends it, though the loot came late")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no Lua errors (" .. #M.errors .. ")")
