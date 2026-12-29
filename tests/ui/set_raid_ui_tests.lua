-- Decision 213 (a player on CurseForge: "not have to pick a raid for a List Set"; Shweep: "are we going to also allow
-- changing the assigned raid of a list, so anyone can move it to all raids"): All raids is first in New List Set's raid
-- menu, and Change raid on the List Sets page gives a List Set another raid, or all of them. Starting a Raid picks a
-- raid's own List Set first, then the one for all raids. Ada is the guild master. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = nil
local _, ns = client.Start()
local E, C, Main, Raid = ns.Engine, ns.Codec, ns.Main, ns.Raid
local G = ns.Guild()
local function has(f, s) return M.Texts(f):find(s, 1, true) ~= nil end
local function at(s) return M.Texts(CrownFallMenu):find(s, 1, true) end
local function click(p, root) M.Click(root or CrownFallMain, p); M.Advance(0.2) end
local function last() return C.Describe(G, G.log[#G.log]) end
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end

-- ---------------------------------------------------------------- New List Set
Main.Open("newset")
M.Advance(0.2)
click("^Pick a raid$")
check(at("Raid") and at("All raids") and at("Barrow Deeps") and at("All raids") < at("Barrow Deeps") and at("Test in a dungeon..."), "All raids is first in the menu")
click("^All raids$", CrownFallMenu)
check(#M.Find(CrownFallMain, "^All raids$", "Button") == 1, "picked, the button says so")
check(M.Find(CrownFallMain, "^All raids$", "Button")[1].tipText == "Starting a Raid in any raid picks this List Set, unless that raid has its own.", "and what it does")
check(Main.ns.name == "All raids", "its name fills in, to change as you like")
click("^All raids$")
check(M.Find(CrownFallMenu, "^All raids$", "CheckButton")[1]:GetChecked() and select(2, M.Texts(CrownFallMenu):gsub("All raids", "")) == 1, "the menu shows it once, picked")
CrownFallMenu:Hide()
Main.ns.how, Main.ns.text, Main.ns.name = "paste", "Ada Brightwater\nBram Oakhart\nCora Vell", "Every raid"
Main.Render()
click("^Create the List Set$")
local all = E.SetsInOrder(G, false)[1]
check(all and all.name == "Every raid" and E.IsAllRaids(all.inst), "made, for all raids")
local barrow = G.listSets[ns.Record("CreateSet", "Barrow Deeps", { id = 2950, name = "Barrow Deeps" }, nil, names, "paste").set.id]

-- ---------------------------------------------------------------- which one a Raid picks
local function inRaid(id, name, typ) M.instance = { name = name, type = typ or "raid", id = id }; Main.sid = nil; M.Advance(1) end
inRaid(2950, "Barrow Deeps")
check(Raid.SetForInstance() == barrow.id, "in Barrow Deeps, its own List Set")
inRaid(309, "Zul'Gurub")
check(Raid.SetForInstance() == all.id, "in any other raid, the one for all raids")
CrownFallDialog = CrownFallDialog or nil
Main.StartRaid(all.id)
M.Advance(0.3)
check(Raid.Mine() and Raid.Mine().set == all.id and not (CrownFallDialog and CrownFallDialog:IsShown()), "Start Raid there asks nothing")
check(Raid.Mine().inst and Raid.Mine().inst.id == 309, "and the Raid is Zul'Gurub's")
check(E.IsAllRaids(all.inst), "the List Set is still for all raids")
-- its links on the List Sets page
Main.Open("sets")
M.Advance(0.2)
check(has(CrownFallMain, "All raids. "), "the List Sets page says All raids")
local links = M.Find(CrownFallMain, "^Change raid$", "Button")
local greyed, open = 0, 0
for _, b in ipairs(links) do if b:IsEnabled() then open = open + 1 else greyed = greyed + 1 end end
check(#links == 2 and greyed == 1 and open == 1, "Change raid on each, greyed on the one in use tonight")
for _, b in ipairs(links) do if not b:IsEnabled() then check(b.tipText == "Every raid is in use tonight. You can change its raid once no Raid is using it.", "which says why: " .. tostring(b.tipText)) end end
assert(ns.Record("EndRaid", Raid.Mine().id, "end"))
M.Advance(0.3)
-- on it in a raid that has its own, Start Raid asks as before
inRaid(2950, "Barrow Deeps")
Main.StartRaid(all.id)
check(has(CrownFallDialog, "You're in Barrow Deeps, and Barrow Deeps is that raid's List Set. Start on Every raid anyway?"), "in Barrow, on the other: it asks")
CrownFallDialog:Hide()
-- and in a dungeon
inRaid(36, "The Deadmines", "party")
check(Raid.SetForInstance() == nil, "a dungeon isn't a raid")
Main.StartRaid(all.id)
check(has(CrownFallDialog, "You're in The Deadmines, and Every raid is for All raids. Start on Every raid anyway?"), "so there it asks too")
CrownFallDialog:Hide()
check(not Raid.Mine(), "nothing started")
-- started outside: the Raid takes the raid it goes to
M.instance = nil
assert(Raid.Start(all.id))
check(Raid.Mine().inst == nil, "started outside, the Raid has no raid yet")
M.instance = { name = "Zul'Gurub", type = "raid", id = 309 }
M.Fire("ZONE_CHANGED_NEW_AREA")
M.Advance(1)
check(Raid.Mine().inst and Raid.Mine().inst.id == 309 and E.IsAllRaids(all.inst), "entering one, it's that raid's, and the List Set stays for all: " .. last())
check(not last():find("From now on", 1, true), "with no word that it's only for this raid now")
assert(ns.Record("EndRaid", Raid.Mine().id, "end"))
M.instance = nil
M.Advance(1)

-- ---------------------------------------------------------------- Change raid
Main.Open("sets")
M.Advance(0.2)
local order = table.concat(G.lists[barrow.lists[1]].order, ",")
local function linkOf(name)
	-- the link in the row of that List Set: the first Change raid under its name
	local ys, best = nil, nil
	for _, b in ipairs(M.Find(CrownFallMain, "^" .. name .. "$", "Button")) do ys = ys or b end
	for i, b in ipairs(M.Find(CrownFallMain, "^Change raid$", "Button")) do if E.SetsInOrder(G, false)[i] and E.SetsInOrder(G, false)[i].name == name then best = b end end
	return best
end
linkOf("Barrow Deeps"):Click()
check(CrownFallMenu:IsShown() and at("All raids") and at("Hyjal Summit") and not at("Test in a dungeon"), "its menu: All raids and the raids, and no dungeons to test in")
check(M.Find(CrownFallMenu, "^Barrow Deeps$", "CheckButton")[1]:GetChecked(), "the one it's for is picked")
M.printed = {}
click("^All raids$", CrownFallMenu)
check(E.IsAllRaids(barrow.inst) and last() == "Barrow Deeps is for all raids now.", "All raids: " .. last())
check(table.concat(M.printed, "\n"):find("Barrow Deeps is for all raids now.", 1, true), "and chat says so")
check(table.concat(G.lists[barrow.lists[1]].order, ",") == order and #E.SetLists(G, barrow.id) == 3, "its Lists and Positions stay as they were")
linkOf("Barrow Deeps"):Click()
click("^Hyjal Summit$", CrownFallMenu)
check(barrow.inst.name == "Hyjal Summit" and last() == "Barrow Deeps is for Hyjal Summit now.", "and to another raid: " .. last())
-- not in combat
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
Main.Open("sets")
M.Advance(0.2)
local any = false
for _, b in ipairs(M.Find(CrownFallMain, "^Change raid$", "Button")) do any = any or b:IsEnabled() end
check(not any, "greyed in combat")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
-- the Log's Settings filter has it
Main.log.kind = "settings"
check(Main.LogMatch(G, G.log[#G.log], { me = nil, myRaids = {} }), "the Log's filter for settings and List Sets finds it")
Main.log.kind = "all"
