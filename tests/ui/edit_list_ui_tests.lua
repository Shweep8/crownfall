-- Decision 217 (a player on CurseForge: "Be able to rename and delete lists"): Edit List beside New List renames the
-- List on screen, deletes it, or brings back a deleted one. Greyed in combat and while a Raid runs on the List Set. Ada
-- is the guild master. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = nil
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste").set.id
Main.sid = sid
local off = ns.Record("CreateList", sid, "Off-spec").list.id
ns.Record("SetItemList", { id = 17075, name = "Vis'kag" }, "Off-spec")
ns.Record("SetKinds", "Off-spec", { "ring" }, { ring = "Armor" })
Main.lid = off
Main.Open("lists")
M.Advance(0.2)
local win = CrownFallMain
local function has(f, s) return M.Texts(f):find(s, 1, true) ~= nil end
local function click(p, root) M.Click(root or win, p); M.Advance(0.2) end
local function last() return C.Describe(G, G.log[#G.log]) end
local function edit() return M.Find(win, "^Edit List$", "Button")[1] end
check(edit() and edit():IsEnabled(), "Edit List is there")

-- ---------------------------------------------------------------- Rename
click("^Edit List$")
check(has(CrownFallMenu, "Off-spec List") and has(CrownFallMenu, "Rename...") and has(CrownFallMenu, "Delete...") and not has(CrownFallMenu, "Deleted Lists"), "its menu: Rename and Delete, for the List on screen")
click("^Rename%.%.%.$", CrownFallMenu)
check(has(CrownFallDialog, "A new name for the Off-spec List. Everyone keeps their Position, and items that start on it still will."), "Rename says what stays")
CrownFallDialog.edit:SetText("Armor")
M.printed = {}
click("^Rename$", CrownFallDialog)
check(CrownFallDialog:IsShown() and table.concat(M.printed, "\n"):find("That name is taken.", 1, true), "a name that's taken: it stays open and says so")
CrownFallDialog.edit:SetText("OS")
click("^Rename$", CrownFallDialog)
check(not CrownFallDialog:IsShown() and G.lists[off].name == "OS" and last() == "The Off-spec List is called OS now.", "renamed: " .. last())
check(#M.Find(win, "^OS$", "Button") == 1 and Main.lid == off, "the Lists tab shows it")
-- Settings' Loot tab follows
Main.Open("settings", "lc")
M.Advance(0.2)
check(#M.Find(win, "^OS$", "Button") >= 1, "the kinds of items say OS")
local function lootSays(s) for _, t in ipairs({ "guild", "lc", "you" }) do Main.Open("settings", t); M.Advance(0.1); if has(win, s) then return true end end return false end
check(lootSays("OS") and not lootSays("Off-spec"), "and nowhere is it still Off-spec")

-- ---------------------------------------------------------------- Delete and restore
Main.Open("lists")
M.Advance(0.2)
click("^Edit List$")
click("^Delete%.%.%.$", CrownFallMenu)
check(has(CrownFallDialog, "Delete the OS List? Items set to start on it go back to their usual List. Everyone's Positions on it are kept, and an officer can restore it from Edit List."), "Delete asks first")
click("^Keep it$", CrownFallDialog)
check(not G.lists[off].deleted, "Keep it: nothing happened")
click("^Edit List$")
click("^Delete%.%.%.$", CrownFallMenu)
click("^Delete$", CrownFallDialog)
check(G.lists[off].deleted and last() == "The OS List deleted from Onyxia's Lair. Officers can restore it.", "deleted: " .. last())
check(#M.Find(win, "^OS$", "Button") == 0 and Main.lid ~= off and G.lists[Main.lid], "it's gone from the Lists tab, which shows another")
check(not lootSays("OS"), "and from Settings")
Main.Open("lists")
M.Advance(0.2)
click("^Edit List$")
check(has(CrownFallMenu, "Deleted Lists") and has(CrownFallMenu, "Restore OS"), "Edit List offers it back")
check(M.Tips(CrownFallMenu):find("Deleted by Ada Brightwater", 1, true), "and says who deleted it: " .. M.Tips(CrownFallMenu))
click("^Restore OS$", CrownFallMenu)
check(not G.lists[off].deleted and Main.lid == off and #M.Find(win, "^OS$", "Button") == 1, "restored, and on screen")
check(E.UsualList(G, sid, { id = 17075 }) == off and E.KindList(G, sid, "ring") == off, "with its item and its rings")
-- the last one can't go
for _, l in ipairs(E.SetLists(G, sid)) do if l.id ~= off then assert(ns.Record("DeleteList", l.id)); M.Advance(0.1) end end
Main.Render()
click("^Edit List$")
local del = M.Find(CrownFallMenu, "^Delete%.%.%.$", "Button")[1]
check(del and not del:IsEnabled(), "a List Set's last List can't be deleted")
CrownFallMenu:Hide()
click("^Edit List$")
check(select(2, M.Texts(CrownFallMenu):gsub("Restore ", "")) >= 3, "all three others can come back")
CrownFallMenu:Hide()
for _, l in ipairs(E.DeletedLists(G, sid)) do assert(ns.Record("RestoreList", l.id)); M.Advance(0.1) end

-- ---------------------------------------------------------------- not in a Raid, nor in combat
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
assert(ns.Record("StartRaid", sid, { id = 249, name = "Onyxia's Lair" }))
M.Advance(0.3)
Main.Render()
check(edit() and not edit():IsEnabled() and edit().tipText == "Not while a Raid is running on this List Set.", "greyed while a Raid runs on it: " .. tostring(edit() and edit().tipText))
assert(ns.Record("EndRaid", ns.Raid.Mine().id, "end"))
M.Advance(0.3)
Main.Render()
check(edit():IsEnabled(), "and back after it")
-- the Log's List filter knows it by its name now
Main.log.list = "OS"
local n = 0
for _, e in ipairs(G.log) do if Main.LogMatch(G, e, { myRaids = {} }) then n = n + 1 end end
check(n >= 3, "the Log's filter by List finds its rename, its delete and its restore (" .. n .. ")")
Main.log.list = nil
