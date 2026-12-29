-- Decision 214 (a player on CurseForge: "Option to always show the bid window when a call is open, even if you can't use
-- the item"): Show who's bidding during every call, off unless picked. The Need or Pass window comes up for an item the
-- raider can't use, without the buttons or a sound, stays after an answer, and goes 5 seconds after bidding ends. Cora,
-- a mage, in Bram's Raid. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "MAGE", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local names = { { name = "Bram Oakhart", class = "WARRIOR" }, { name = "Ada Brightwater", class = "PALADIN" }, { name = "Cora Vell", class = "MAGE" } }
local sid = E.CreateSet(BG, bram(), "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
local raid = E.StartRaid(BG, bram(), sid, { id = 36, name = "The Deadmines" }).raid
local cora
local st = {}
for pid in pairs(BG.listSets[sid].members) do st[pid] = "P"; if E.PlayerName(BG, pid) == "Cora Vell" then cora = pid end end
E.SetStatus(BG, bram(), raid, st)
local function send()
	Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD", "Bram-Oakhart")
	M.Advance(1)
end
send()
check(#G.log == #BG.log, "Bram's entries are here")
M.Item(10399, "Heavy Mail", 3, 4, 3, "INVTYPE_CHEST")
M.Item(5191, "Slender Wand", 3, 2, 19, "INVTYPE_RANGEDRIGHT")
local function call(cid, item, again)
	Sync:OnComm("CrownFall", C.Call(cid, raid, item, "Weapon", 60) .. "|" .. (again and "1" or ""), "PARTY", "Bram-Oakhart")
	M.Advance(0.4)
end
local function close(cid) Sync:OnComm("CrownFall", "X|" .. cid .. "|time", "PARTY", "Bram-Oakhart"); M.Advance(0.3) end
local function answer(cid, who, a) Sync:OnComm("CrownFall", "A|" .. cid .. "|" .. a .. "||", "PARTY", who); M.Advance(0.3) end
local function np() return CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown() end
local function has(s) return M.Texts(CrownFallNeedOrPass):find(s, 1, true) ~= nil end
local CANT = "You can't use this item, so CrownFall passed for you."

-- ---------------------------------------------------------------- off, as it comes
check(ns.you.watch == false, "it's off unless picked")
call("c1", 10399)
check(not np() and Sync.call.raw[E.Key("Cora Vell")].auto == "cant", "an item Cora can't use: passed, and no window")
close("c1")
call("c2", 5191)
check(np() and #M.sounds == 1, "one she can use: the window, with its sound")
M.Click(CrownFallNeedOrPass, "^Need$")
check(not np(), "and it goes away on an answer")
close("c2")

-- ---------------------------------------------------------------- picked, on the Player tab
ns.Main.Open("settings", "you")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("The bid window opens even for items you can't use, and stays open after you answer. It closes shortly after bidding ends.", 1, true), "the Player tab says what it does")
M.Click(CrownFallMain, "^Show who's bidding during every call$")
check(ns.you.watch == true, "ticked")
ns.Main.Close()

-- an item she can't use
call("c3", 10399)
check(np() and #M.sounds == 1, "the window comes up for an item she can't use, without a sound")
check(has(CANT) and has("Heavy Mail"), "and says CrownFall passed for her")
check(#M.Find(CrownFallNeedOrPass, "^Need$", "Button") == 0 and #M.Find(CrownFallNeedOrPass, "^Pass$", "Button") == 0, "with no Need or Pass")
check(has("60 seconds left") or has("59 seconds left"), "the time left shows")
M.Advance(10)
check(has("50 seconds left") or has("49 seconds left"), "and counts down, though she isn't asked")
answer("c3", "Bram-Oakhart", "N")
check(has("Bram Oakhart"), "and who said Need")
check(Sync.call.raw[E.Key("Cora Vell")].auto == "cant", "she still passed by herself, so the Loot Master doesn't wait for her")
close("c3")
check(np() and has("Bidding ended") and has("Bram Oakhart"), "bidding ended: it stays a moment, with the answers")
M.Advance(5)
check(not np(), "then goes")

-- the Loot Master's word that it ended never comes: it still goes once the time is up
call("c3b", 10399)
M.Advance(61)
check(np() and has("Bidding ended"), "the time runs out without a word from the Loot Master: bidding ended")
M.Advance(5)
check(not np(), "and it goes")

-- one she can use
call("c4", 5191)
check(np() and #M.sounds == 2 and not has(CANT), "an item she can use asks as always, with its sound")
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
check(np() and Sync.call.raw[E.Key("Cora Vell")].a == "N", "it stays open after she answers")
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.3)
check(np() and Sync.call.raw[E.Key("Cora Vell")].a == "P", "and she can still change her mind")
close("c4")
check(np() and not M.Find(CrownFallNeedOrPass, "^Need$", "Button")[1]:IsEnabled(), "ended: Need and Pass are greyed")
-- a new call inside those 5 seconds takes the window over
call("c5", 10399)
M.Advance(5)
check(np() and has(CANT), "the next call's window isn't closed by the last one's")
-- closed by hand, it stays closed for that call
CrownFallNeedOrPass.close:Click()
answer("c5", "Bram-Oakhart", "P")
check(not np(), "closed by hand, an answer doesn't bring it back")
call("c5", 10399, true)
check(not np(), "nor does Call again, which isn't asking her")
close("c5")

-- combat: it hides, and comes back after
call("c6", 10399)
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
M.Advance(0.5)
check(not np(), "combat hides it")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
Sync:OnComm("CrownFall", "U|c6|30", "PARTY", "Bram-Oakhart")
M.Advance(0.5)
check(np() and #M.sounds == 2, "and it's back after, without a sound")
-- the time runs out here before the Loot Master's word comes
M.Advance(31)
check(np() and has("Bidding ended"), "time's up: bidding ended")
close("c6")
M.Advance(5)
check(not np(), "and it goes once, 5 seconds later")

-- on the Waitlist: nobody asks her, and she can watch
M.now = M.now + 5
E.SetStatus(BG, bram(), raid, { [cora] = "W" })
send()
call("c7", 5191)
check(np() and has("The Waitlist isn't asked.") and #M.Find(CrownFallNeedOrPass, "^Need$", "Button") == 0, "on the Waitlist she sees who's bidding, without the buttons")
check(next(Sync.call.raw) == nil and #M.sounds == 2, "with no answer sent and no sound")
Sync:OnComm("CrownFall", "Z|c7|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(not np(), "a reset closes it at once")
-- unticked again
ns.you.watch = false
call("c8", 5191)
check(not np(), "off again: nothing for the Waitlist")
