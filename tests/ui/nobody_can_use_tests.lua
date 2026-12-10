-- Decision 189 (Shweep, 9 Dec: "if no one can use an item - the bid panel ignored it completely - this needs to be
-- fixed", then "loot master looted and no bids panel popped up for them"). Two parts:
-- 1. A call closed the moment it opened when the Loot Master's own copy passed by itself and no other copy had been
--    heard from yet. Now a new call waits a few seconds for raiders' copies before counting them as without CrownFall.
-- 2. When nobody in the group can use the item, CrownFall asks everyone anyway: the call carries a flag, nobody passes
--    by themselves, and the windows say why. Ada Brightwater (a paladin) runs a Raid of 10. Mock results.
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

-- 2. Only shamans can use it, and there are none here: everyone's asked anyway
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
check(call.all, "nobody in the group can use it, so everyone's asked")
flagged = false
for _, s in ipairs(M.sent) do
	if s.text:sub(1, 2) == "C|" then
		local _, p = C.Unpack(s.text)
		if p[9] == "1" and tonumber(p[4]) == 99012 then flagged = true end
	end
end
check(flagged, "the call says so to every copy")
check(not call.raw[E.Key(ns.Me())], "Ada's copy didn't pass for her")
check(CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown(), "her Need or Pass window came up")
local np = M.Texts(CrownFallNeedOrPass)
check(np:find("You can't use this.", 1, true), "it says she can't use it")
check(np:find("Nobody here can use it, so everyone's asked.", 1, true), "and why she's asked anyway")
Main.Render()
M.Advance(0.1)
check(M.Texts(CrownFallMain):find("Nobody in the group can use this, so CrownFall asks everyone anyway.", 1, true),
	"the call box says so too")

-- raiders answer; one says Need, and Ada passes
local needer = R.raiders[4]
for _, name in ipairs(R.raiders) do R.Say(ns, name, name == needer and "N" or "P") end
M.Advance(0.2)
check(call.open, "open until Ada answers")
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.3)
check(not call.open and call.closedHow == "everyone", "everyone answered, so it closed")
check(E.TopBidder(G, call.e) == E.PlayerOfChar(G, needer), "the one who said Need is the top bidder")
Main.Render()
M.Advance(0.1)
check(M.Texts(CrownFallMain):find("Can't use it", 1, true), "their row says they can't use it")

-- the message itself: an older call has no flag; a copy reads it only when it's there
local _, old = C.Unpack(C.Call("c1", r.id, 99012, "Armor", 60, false, nil))
check(not C.ParseCall(old).all, "a call without the flag asks as before")
local _, new = C.Unpack(C.Call("c1", r.id, 99012, "Armor", 60, false, nil, true))
check(C.ParseCall(new).all and #new == 9, "the flag rides last")
