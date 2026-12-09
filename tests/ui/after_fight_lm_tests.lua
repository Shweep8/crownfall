-- Decision 157 (Shweep, 9 Dec: "yes add the 10 second minimum and make sure it is shown as a callout in the add-on
-- somewhere as a heads up this may happen some day and then clearly when it does for a player and loot master"), the
-- Loot Master's seat: Ada runs a Raid with 24 others in the raid group. A fight during a call pauses it; when the fight
-- ends with plenty left, everyone gets that; with less than 10 seconds left, everyone gets 10, and the call box and
-- Ada's own Need or Pass window say so. Settings warns ahead. The call still closes as soon as everyone has answered,
-- and 24 answers arriving at once all count with the window drawn once or twice. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
local CLASSES = { "WARRIOR", "MAGE", "ROGUE", "PRIEST", "HUNTER", "DRUID", "WARLOCK", "SHAMAN" }
local roster = { { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } }
local group = { { "Bram", "Oakhart", "WARRIOR" } }
for i = 1, 23 do
	local first = "Ra" .. string.char(96 + i)
	roster[#roster + 1] = { first, "Moss", CLASSES[(i - 1) % #CLASSES + 1] }
	group[#group + 1] = { first, "Moss", CLASSES[(i - 1) % #CLASSES + 1] }
end
M.SetRoster(roster)
M.SetGroup(group, true)
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main, Sync = ns.Engine, ns.Codec, ns.Main, ns.Sync
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
Main.sid = sid
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function fightOn() M.combat = true; M.Fire("PLAYER_REGEN_DISABLED"); M.Advance(0.3) end
local function fightOff() M.combat = false; M.Fire("PLAYER_REGEN_ENABLED"); M.Advance(0.3) end
local function shows(text) Main.Render(); return M.Texts(CrownFallMain):find(text, 1, true) ~= nil end
local function sentU()
	local out
	for _, m in ipairs(M.Messages("RAID")) do if m:find("^U|") then out = m end end
	return out
end

-- ---------------------------------------------------------------- the heads-up, before it ever happens
Main.Open("settings", "guild")
M.Advance(0.2)
check(shows("A fight during a call?"), "Settings, Guild, under Loot and bids: \"A fight during a call?\"")
check(shows("with at least 10 seconds to answer. It still closes as soon as everyone has answered."), "it says what happens after one")
check(shows("also holds it, 30 seconds at most, for anyone asked who's still fighting."), "and that it holds for raiders still fighting")

-- ---------------------------------------------------------------- a Raid and a call
ns.Raid.Start(sid)
M.Advance(1)
local r = ns.Raid.Mine()
check(r, "a Raid is running")
local barb = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.Fire("ENCOUNTER_END", 1144, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639 } })
M.loot = { { link = barb, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-639-0001" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local call = Sync.call
check(call and call.open and math.abs(Sync.Left() - 60) < 1, "the call is open, 60 seconds to answer")
-- every other copy says it has CrownFall, as each does when the call reaches it
for _, m in ipairs(group) do Sync:OnComm("CrownFall", C.Pack("K", call.id), "RAID", m[1] .. "-" .. m[2]) end
M.Advance(0.2)

-- ---------------------------------------------------------------- a fight with plenty of time left: that time, as before
M.Advance(20)
fightOn()
M.Advance(15)
check(call.paused and call.paused > 39 and call.paused < 40, "a fight 20 seconds in pauses the call with about 40 left")
M.sent = {}
fightOff()
local u = sentU()
local left = u and tonumber(u:match("^U|" .. call.id .. "|(%d+)|$"))
check(left and left >= 39 and left <= 40, "the fight ends: everyone gets the 40 or so seconds that were left (" .. tostring(u) .. ")")
check(not Sync.AfterFightLine() and not shows("A fight paused the call."), "nothing to say about it")
check(CrownFallNeedOrPass:IsShown() and not CrownFallNeedOrPass.fight:IsShown(), "Ada's own window comes back with no callout")

-- ---------------------------------------------------------------- a fight with 4 seconds left: 10 seconds after it
M.Advance(36)
check(Sync.Left() > 3 and Sync.Left() < 5, "about 4 seconds left")
fightOn()
M.Advance(25)
check(call.open, "the call waits through the fight")
M.sent = {}
fightOff()
u = sentU()
check(u and u:find("^U|" .. call.id .. "|10|1$"), "the fight ends: everyone gets 10 seconds, marked as the least after a fight (" .. tostring(u) .. ")")
check(Sync.Left() > 9.4 and Sync.Left() <= 10, "the countdown says 10 (" .. Sync.Left() .. ")")
check(shows("A fight paused the call.") and shows("Little time was left, so everyone got 10 seconds to answer after it."),
	"the call box says a fight paused it and everyone got 10 seconds")
check(shows("It still closes as soon as everyone has answered, or press Close now."), "and that it needn't wait them out")
check(CrownFallNeedOrPass:IsShown() and CrownFallNeedOrPass.fight:IsShown(), "Ada's own Need or Pass window shows the callout")
check(CrownFallNeedOrPass.fight.text.text:find("so everyone gets 10 seconds to answer now", 1, true), "\"everyone gets 10 seconds to answer now\"")
local fy = select(5, CrownFallNeedOrPass.fight:GetPoint(1))
local ny = select(5, CrownFallNeedOrPass.need:GetPoint(1))
check(fy and ny and ny <= fy - CrownFallNeedOrPass.fight:GetHeight(), "the callout sits above Need and Pass, not over them")

-- ---------------------------------------------------------------- everyone answers at once: all count, the call closes
local renders, render = 0, Main.Render
Main.Render = function(...) renders = renders + 1; return render(...) end
local t0 = M.clock
Sync.Answer("P")
for i, m in ipairs(group) do
	Sync:OnComm("CrownFall", C.Answer(call.id, i % 3 == 0 and "N" or "P"), "RAID", m[1] .. "-" .. m[2])
end
M.Advance(0.2)
Main.Render = render
local n = 0
for _ in pairs(call.raw) do n = n + 1 end
check(n == 25, "25 answers arriving in the same moment all count (" .. n .. ")")
check(not call.open and call.closedHow == "everyone", "everyone answered: the call closes at once, without waiting out the 10 seconds")
check(M.clock - t0 < 1, "within a fraction of a second")
check(renders <= 2, "the window is drawn once or twice for all of them, not 25 times (" .. renders .. ")")
check(#E.Bidders(G, call.e) == 8, "the 8 Needs are the bidders (" .. #E.Bidders(G, call.e) .. ")")
check(not Sync.AfterFightLine() and not shows("A fight paused the call."), "closed: the callout goes")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no Lua errors (" .. #M.errors .. ")")
