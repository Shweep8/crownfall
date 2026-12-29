-- Two officers move the same Players at the same moment, neither having seen the other's change (decision 48): Officer
-- Tasks says so, and its line opens the page with the box about it, the Log (decision 208). Ada and Bram are officers.
-- Bram's change is made in another copy and handed to Ada's CrownFall as the game would. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE", 2 },
	{ "Dain", "Holt", "ROGUE", 2 } })
local _, ns = client.Start()
local E, C, Sync, Main = ns.Engine, ns.Codec, ns.Sync, ns.Main
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local BOX = "Two changes moved the same Players at once"
local function crossed()
	for _, t in ipairs(Main.Tasks()) do if t.text:find("Changes made at the same time", 1, true) then return t end end
end

local sid = assert(ns.Record("CreateSet", "Onyxia", nil, nil, { { name = "Bram Oakhart", class = "WARRIOR" },
	{ name = "Cora Vell", class = "MAGE" }, { name = "Dain Holt", class = "ROGUE" }, { name = "Ada Brightwater", class = "PALADIN" } }, "paste")).set.id
local weapon = E.ListByName(G, sid, "Weapon")
local cora, dain = E.PlayerOfChar(G, "Cora Vell"), E.PlayerOfChar(G, "Dain Holt")
-- Bram's copy, before either change
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
for _, e in ipairs(G.log) do E.Add(BG, E.Copy(e), M.now) end
check(crossed() == nil, "nothing crossed yet: no task")

M.Advance(60)
local mine = assert(ns.Record("Move", weapon, cora, -1, "a swap we agreed on"))
local his = assert(E.Move(BG, { me = "Bram Oakhart", now = M.now + 1, rank = 1, anchor = G.anchor }, weapon, dain, -1, "missed last week"))
Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries({ E.Copy(his) }), "GUILD", "Bram-Oakhart")
M.Advance(2)
check(G.byId[mine.id] ~= nil and G.byId[his.id] ~= nil, "Ada's copy has both changes")
E.Add(BG, E.Copy(mine), M.now)
check(table.concat(G.lists[weapon].order, " ") == table.concat(BG.lists[weapon].order, " "), "and both copies' Lists match")

local t = crossed()
check(t ~= nil and t.text == "Changes made at the same time (1)", "Officer Tasks says so: " .. tostring(t and t.text))
Main.Open("lists")
M.Advance(0.2)
check(not M.Texts(CrownFallMain):find(BOX, 1, true), "the box isn't on the Lists tab")
t.fn()
M.Advance(0.2)
check(Main.tab == "log", "its line opens the Log (" .. tostring(Main.tab) .. ")")
local text = M.Texts(CrownFallMain)
check(text:find(BOX, 1, true) ~= nil and text:find("(by Bram Oakhart)", 1, true) ~= nil and text:find("(by Ada Brightwater)", 1, true) ~= nil,
	"with the box about it, naming both officers")
if #M.Find(CrownFallMain, "^Got it$", "Button") > 0 then M.Click(CrownFallMain, "^Got it$") end
M.Advance(0.2)
check(crossed() == nil and not M.Texts(CrownFallMain):find(BOX, 1, true), "Got it clears the box and the task")
check(#M.errors == 0, "no errors caught at the end")
for _, e in ipairs(M.errors) do print("error: " .. tostring(e)) end
