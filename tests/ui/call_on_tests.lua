-- Decision 215 (a player on CurseForge: "if nobody needs, be able to call the same item on another list, like Off-spec,
-- without it being remembered"): bidding ended and nobody said Need, so the Loot Master calls the item on another List.
-- Everyone Present is asked again, the Log keeps the first answers, and the item's next drop starts where it always
-- does. Ada, the guild master, runs the Raid. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "WARRIOR" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "WARRIOR" } })
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local E, C, Main, Sync, Raid = ns.Engine, ns.Codec, ns.Main, ns.Sync, ns.Raid
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste").set.id
Main.sid = sid
local off = ns.Record("CreateList", sid, "Off-spec").list.id
local weapon, armor = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Armor")
local r = assert(ns.Record("StartRaid", sid, { id = 249, name = "Onyxia's Lair" })).raid
M.Advance(1)
local st = {}
for pid in pairs(G.listSets[sid].members) do st[pid] = "P" end
ns.Record("SetStatus", r, st)
local blade = M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")
ns.Raid.AddByHand(blade)
ns.Raid.AddByHand(blade)
Main.Open("lists")
M.Advance(0.3)
local win = CrownFallMain
local function has(s) return M.Texts(win):find(s, 1, true) ~= nil end
local function last() return C.Describe(G, G.log[#G.log]) end
local function pill(name)
	for _, b in ipairs(M.Find(win, "^" .. name:gsub("%-", "%%-") .. "$", "Button")) do if b.tipText then return b end end
end
local function say(who, a)
	Sync:OnComm("CrownFall", "K|" .. Sync.call.id, "RAID", who)
	Sync:OnComm("CrownFall", "A|" .. Sync.call.id .. "|" .. a .. "||", "RAID", who)
	M.Advance(0.2)
end
local function calls()
	local n = {}
	for _, m in ipairs(M.Messages("PARTY")) do if m:sub(1, 2) == "C|" then n[#n + 1] = m end end
	return n
end

-- ---------------------------------------------------------------- the first call, on Weapon
local up = E.UpNow(G, r)
check(Main.ListFor(up) == weapon and pill("Off-spec"):IsEnabled(), "it starts on Weapon, and can be moved before it's called")
M.Click(win, "^Call for bids$")
M.Advance(0.3)
check(not pill("Off-spec"):IsEnabled() and not pill("Weapon"):IsEnabled(), "once called, its List buttons are greyed")
check(#M.Find(win, "^Call on another List$", "Button") == 0, "no Call on another List while the call is open")
local _, why = Sync.CallOn(off)
check(why == "call-open", "nor any way around it")
local first = Sync.call.id
say("Bram-Oakhart", "P"); say("Cora-Vell", "P")
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(6)
check(Sync.call and not Sync.call.open, "everyone passed, so bidding ended")
check(has("You can also call it on another List, or use Award Without Suicide."), "the amber line says so")
check(not pill("Off-spec"):IsEnabled() and pill("Off-spec").tipText:find("you can call it on another List", 1, true), "the List buttons stay greyed, and say how: " .. tostring(pill("Off-spec").tipText))
local again, on = M.Find(win, "^Call again$", "Button")[1], M.Find(win, "^Call on another List$", "Button")[1]
check(again and on and on:IsEnabled(), "Call again, and Call on another List beside it")

-- ---------------------------------------------------------------- the second, on Off-spec
on:Click()
local menu = M.Texts(CrownFallMenu)
check(menu:find("Call Vis'kag the Bloodletter on", 1, true) and menu:find("Off-spec", 1, true) and menu:find("Armor", 1, true) and menu:find("Tier", 1, true)
	and not menu:find("Weapon", 1, true), "its menu has every other List")
local n = #G.log
M.sent = {}
M.Click(CrownFallMenu, "^Off%-spec$")
M.Advance(1)
check(Sync.call and Sync.call.open and Sync.call.id ~= first and Sync.call.list == "Off-spec", "a new call, on Off-spec")
check(#calls() == 1 and calls()[1]:find("|Off-spec|", 1, true), "sent to the raid like any call: " .. tostring(calls()[1]))
check(#G.log == n + 1 and last() == "Nobody said Need for Vis'kag the Bloodletter on the Weapon List, so it was called on the Off-spec List.", "the Log says so: " .. last())
check(#G.log[#G.log].cleared == 3, "and keeps the first answers")
check(CrownFallNeedOrPass:IsShown() and next(Sync.call.raw) == nil, "everyone's asked again, the Loot Master too")
check(Main.lid == off, "the Lists show Off-spec")
say("Bram-Oakhart", "N"); say("Cora-Vell", "P")
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(6)
check(not Sync.call.open and #M.Find(win, "^Call on another List$", "Button") == 0, "someone said Need: it stays on this List")
check(select(2, Sync.CallOn(armor)) == "has-need", "and can't be moved")
M.Click(win, "^Award to Bram$")
M.Advance(0.3)
local e = G.log[#G.log]
check(e.k == "award" and e.list == off and E.PlayerName(G, e.to) == "Bram Oakhart", "Bram gets it, on Off-spec")
check(G.lists[off].order[3] == e.to and E.IndexOf(G.lists[weapon].order, e.to) ~= 3, "and drops there, not on Weapon")
check(M.chat[#M.chat].text:find("on the Off-spec List.", 1, true), "the winner line names it: " .. M.chat[#M.chat].text)

-- ---------------------------------------------------------------- nothing was remembered
check(G.settings.usual["17075"] == nil, "nothing's remembered for the item")
up = E.UpNow(G, r)
check(up and Main.ListFor(up) == weapon, "the next one starts on Weapon again")
-- even through Reset bids: a List picked after it is for this once
M.Click(win, "^Call for bids$")
M.Advance(0.3)
ns.Sync.Close("now")
M.Advance(0.2)
assert(Sync.ResetBids())
M.Advance(0.3)
check(pill("Armor"):IsEnabled() and pill("Armor").tipText == "Only for this item tonight. Next time, it starts on its usual List.", "after Reset bids a List can be picked, for this once: " .. tostring(pill("Armor").tipText))
pill("Armor"):Click()
M.Advance(0.3)
check(Main.ListFor(up) == armor and G.settings.usual["17075"] == nil, "it moves, and isn't remembered")
M.Click(win, "^Call for bids$")
M.Advance(0.3)
check(Sync.call.list == "Armor", "and the call goes out on it")
-- a Need pressed for someone without CrownFall counts as one
Sync.Close("now")
Main.Render()
check(#M.Find(win, "^Call on another List$", "Button") == 1, "nobody yet: it can move")
Sync.PressNeed(G.lists[armor].order[1])
Main.Render()
check(#M.Find(win, "^Call on another List$", "Button") == 0, "a Need pressed from raid chat: it can't")
-- a List picked before the first call is still remembered
Sync.PressNeed(G.lists[armor].order[1])
M.Advance(0.2)
assert(ns.Record("AwardNoSuicide", r, up.key, "Nobody wanted it tonight", nil))
Sync.Done()
ns.Raid.AddByHand(M.Item(18000, "Plain Dagger", 4, 2, 15, "INVTYPE_WEAPON"))
M.Advance(0.3)
Main.Render()
check(pill("Off-spec").tipText:find("remembers the List you pick", 1, true), "a new item's List buttons say it's remembered")
pill("Off-spec"):Click()
M.Advance(0.2)
check(G.settings.usual["18000"] == "Off-spec", "and it is")
