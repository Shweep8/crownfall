-- 0.5.1, from players on GitHub: a Rogue is asked about a one-handed axe, and a Druid about a polearm, as Forever lets
-- them use those (decision 209; issue 10), and for a tier token the Need or Pass window also says your place among the
-- classes that can use it (decision 211; issue 9). Dain Holt, a raider, in a party of five. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Dain", "Holt" }, "ROGUE", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Cora", "Vell", "PALADIN" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
M.Item(99201, "Hatchet of Dusk", 4, 2, 0, "INVTYPE_WEAPON")
M.Item(99202, "Greataxe of Dusk", 4, 2, 1, "INVTYPE_2HWEAPON")
M.Item(99203, "Spear of Dusk", 4, 2, 6, "INVTYPE_2HWEAPON")
M.Item(99204, "Sentinel Helm", 4, 15, 0, "", "Paladin, Rogue, Priest")
M.Item(99205, "Harbinger Helm", 4, 15, 0, "", "Warrior, Shaman, Warlock")

-- Bram's copy: the List Set, with Dain last on Tier, a Raid with everyone Present
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local t = M.now
local function bram() t = t + 1; return { me = "Bram Oakhart", now = t, rank = 1, anchor = G.anchor } end
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = E.CreateSet(BG, bram(), "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local tier, dain = E.ListByName(BG, set.set.id, "Tier"), E.PlayerOfChar(BG, "Dain Holt")
local at = E.IndexOf(BG.lists[tier].order, dain)
if at < 5 then assert(E.Move(BG, bram(), tier, dain, 5 - at, "last, for the test")) end
local start = E.StartRaid(BG, bram(), set.set.id, { id = 36, name = "The Deadmines" })
local st = {}
for pid in pairs(BG.listSets[set.set.id].members) do st[pid] = "P" end
E.SetStatus(BG, bram(), start.raid, st)
M.Advance(20)
Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD", "Bram-Oakhart")
M.Advance(1)
check(#G.log == #BG.log and E.IndexOf(G.lists[tier].order, dain) == 5, "Dain's copy has the Raid, and he's 5th on Tier")

local n = 0
local function call(id, list)
	n = n + 1
	M.sent = {}
	Sync:OnComm("CrownFall", C.Call("c" .. n, start.raid, id, list, 60) .. "|", "PARTY", "Bram-Oakhart")
	M.Advance(0.6)
	local passed = false
	for _, s in ipairs(M.sent) do if s.text:find("^A|c" .. n .. "|P||cant") then passed = true end end
	return CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown() or false, passed
end
local function over()
	Sync:OnComm("CrownFall", "X|c" .. n .. "|time", "PARTY", "Bram-Oakhart")
	M.Advance(1)
end

local asked, passed = call(99201, "Weapon")
check(asked and not passed, "a Rogue is asked about a one-handed axe")
check(not M.Texts(CrownFallNeedOrPass):find("among this item's classes", 1, true), "an axe has no Classes line, so no second place")
over()
asked, passed = call(99202, "Weapon")
check(not asked and passed, "and still passes on a two-handed one")
over()
asked, passed = call(99203, "Weapon")
check(not asked and passed, "and on a polearm")
over()

asked = call(99204, "Tier")
local text = M.Texts(CrownFallNeedOrPass)
check(asked and text:find("Tier List. You're 5th, 4th among this item's classes.", 1, true) ~= nil, "a token: 5th on the List, 4th among its classes, as the warrior can't use it")
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Tier List, 4th among this item's classes", 1, true) ~= nil, "the window says it too, under Up for bids")
over()
-- nobody ahead who can't use it: the Position alone says it all
local bramPid = E.PlayerOfChar(G, "Bram Oakhart")
local o = G.lists[tier].order
table.remove(o, E.IndexOf(o, bramPid)); o[#o + 1] = bramPid
asked = call(99204, "Tier")
text = M.Texts(CrownFallNeedOrPass)
check(asked and text:find("Tier List. You're 4th.", 1, true) ~= nil and not text:find("among this item's classes", 1, true), "when both are the same, it's said once")
over()
asked, passed = call(99205, "Tier")
check(not asked and passed and not M.Texts(CrownFallMain):find("among this item's classes", 1, true), "a token he can't use: he passes, and there's no place to show")
over()

M.myClass = "DRUID"
asked, passed = call(99203, "Weapon")
check(asked and not passed, "a Druid is asked about a polearm")
over()
asked, passed = call(99201, "Weapon")
check(not asked and passed, "and still passes on an axe")
over()
check(#M.errors == 0, "no errors caught at the end")
for _, e in ipairs(M.errors) do print("error: " .. tostring(e)) end
