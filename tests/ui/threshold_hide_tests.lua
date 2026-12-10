-- Decision 184 (Shweep, 9 Dec, with a screenshot of the loot threshold warning: "this should be able to be dismissed
-- until the raid ends - then it shows up next time"): its X hides it for this Raid, through a reload too, and it shows
-- again at the next Raid. Ada, the guild master, is the Loot Master. Mock results, not the game.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G, r = R.Start(10)
local Main = ns.Main
local win = CrownFallMain
local function warned() return (M.Texts(win) or ""):find("The group's loot threshold is", 1, true) ~= nil end
M.threshold = 4
M.Fire("PARTY_LOOT_METHOD_CHANGED")
Main.Open("lists")
M.Advance(0.2)
check(warned(), "the warning shows at Epic")
check((M.Texts(win) or ""):find("Loot threshold", 1, true) ~= nil, "under its own small title")
local x = M.Find(win, "^Hide for this Raid$", "Button")[1]
check(x ~= nil, "with an X to hide it")
check(x and x.tipText == "It shows again at your next Raid.", "whose tooltip says when it comes back")
if x then x:Click() end
M.Advance(0.2)
check(not warned(), "the X hides it")
check(ns.you.thrHidden == r.id, "for this Raid, remembered on the character")

-- a reload keeps it hidden: the Raid and the character's choices come back from the saved file
Main.Render()
M.Advance(0.2)
check(not warned(), "and it stays hidden while the Raid runs")

-- the next Raid shows it again
ns.Record("EndRaid", r.id, "end")
M.Advance(0.5)
local sid = r.set
Main.StartRaid(sid)
M.Advance(0.5)
local r2 = ns.Raid.Mine()
check(r2 and r2.id ~= r.id, "a new Raid started")
Main.Open("lists")
M.Advance(0.2)
check(warned(), "and the warning is back for it")
M.threshold = nil
