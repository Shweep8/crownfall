-- Decision 189 (Shweep, 9 Dec: "if no one can use an item - the bid panel ignored it completely - this needs to be
-- fixed", then "loot master looted and no bids panel popped up for them"; 10 Dec, on CrownFall asking everyone anyway:
-- "no just let loot master decide what to do about that"). Two parts:
-- 1. A call closed the moment it opened when the Loot Master's own copy passed by itself and no other copy had been
--    heard from yet. Now a new call waits a few seconds for raiders' copies before counting them as without CrownFall.
-- 2. When nobody in the group can use the item, everyone passes by themselves as before, the call goes out as before,
--    and the Loot Master decides what to do with it. Ada Brightwater (a paladin) runs a Raid of 10. Mock results.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G, r = R.Start(10)
local E, C, Main = ns.Engine, ns.Codec, ns.Main

-- 1. Only warriors can use it: Ada's copy passes by itself, and no raider's copy has answered yet
local axe = M.Item(99011, "Gutrender of the Iron Wall", 4, 4, 0, "INVTYPE_TRINKET", "Warrior")
ns.Raid.AddByHand(axe)
M.Advance(0.5)
Main.Open("lists")
M.Advance(0.2)
M.sent = {}
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local call = ns.Sync.call
check(call and call.open, "the call stays open when the Loot Master's copy passes by itself")
check(not call.all, "warriors are in the group, so it isn't asked of everyone")
local mine = call.raw[E.Key(ns.Me())]
check(mine and mine.a == "P" and mine.auto == "cant", "Ada's copy passed for her: she can't use it")
check(not (CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown()), "and her window didn't come up")
local flagged = false
for _, s in ipairs(M.sent) do
	if s.text:sub(1, 2) == "C|" then
		local _, p = C.Unpack(s.text)
		if p[9] == "1" then flagged = true end
	end
end
check(not flagged, "the call goes out as before")
M.Advance(ns.Sync.ACK_WAIT - 1)
check(call.open, "still open a little before the wait is over")
M.Advance(1.5)
check(not call.open and call.closedHow == "everyone", "with no copy heard from, it closes once the wait is over: "
	.. tostring(call.closedHow))
assert(ns.Record("AwardNoSuicide", r.id, call.key, "Passed. Nobody needed it", nil, {}))
M.Advance(0.3)

-- 2. Only shamans can use it, and there are none here: everyone passes by themselves, and the Loot Master decides
local charm = M.Item(99012, "Earthshaker Charm", 4, 4, 0, "INVTYPE_TRINKET", "Shaman")
ns.Raid.AddByHand(charm)
M.Advance(0.5)
Main.Open("lists")
M.Advance(0.2)
M.sent = {}
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
call = ns.Sync.call
check(call and call.open and call.item == 99012, "the call is open for the charm")
local fields
for _, s in ipairs(M.sent) do
	if s.text:sub(1, 2) == "C|" then
		local _, p = C.Unpack(s.text)
		if tonumber(p[4]) == 99012 then fields = #p end
	end
end
check(fields and fields <= 8, "the call goes out as before, with nothing asking everyone: " .. tostring(fields))
mine = call.raw[E.Key(ns.Me())]
check(mine and mine.a == "P" and mine.auto == "cant", "Ada's copy passed for her")
check(not (CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown()), "and her window didn't come up")
Main.Render()
M.Advance(0.1)
local text = M.Texts(CrownFallMain)
check(not text:find("asks everyone", 1, true), "the call box doesn't say everyone's asked")

-- every raider's copy passes by itself too
for _, name in ipairs(R.raiders) do
	local who = name:gsub(" ", "-")
	ns.Sync:OnComm("CrownFall", "K|" .. call.id, "RAID", who)
	ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|P||cant", "RAID", who)
end
M.Advance(0.3)
check(not call.open and call.closedHow == "everyone", "everyone passed by themselves, so it closed: " .. tostring(call.closedHow))
check(not E.TopBidder(G, call.e), "nobody said Need")
Main.Render()
M.Advance(0.1)
text = M.Texts(CrownFallMain)
check(text:find("Nobody said Need.", 1, true) and text:find("Award Without Suicide", 1, true),
	"the Loot Master sees nobody said Need, and Award Without Suicide is there for them")

-- the Loot Master decides: here, sharded
M.Click(CrownFallMain, "^Award Without Suicide$")
M.Advance(0.2)
local dlg = CrownFallDialog
check(dlg and dlg:IsShown(), "Award Without Suicide opens")
dlg.choices[2]:Click()
dlg.fields[1]:Type("Nobody here could use it")
M.Click(dlg, "^Award Without Suicide$")
M.Advance(0.3)
local last = Main.LastAward(G, r.id)
check(last and last.k == "award-no-suicide" and last.key == call.key and last.note == "Sharded. Nobody here could use it",
	"their pick goes in the Log: " .. tostring(last and last.note))

-- the message: no ninth field, even if one is passed
local _, p8 = C.Unpack(C.Call("c1", r.id, 99012, "Armor", 60, false, nil, true))
check(#p8 <= 8 and C.ParseCall(p8).all == nil, "a call carries nothing that asks everyone")
