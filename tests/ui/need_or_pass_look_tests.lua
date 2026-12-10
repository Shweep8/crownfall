-- Decision 179 (Shweep, 9 Dec: "do you think we can make the popup look a littel nicer?"): the Need or Pass window
-- gets a title bar like the mini panel's, the item with its kind under it, Need and Pass the same size across the
-- window, and the time as a bar with the seconds written under it, gold, then red for the last ten. A raider in a
-- party of five, as in need_or_pass_closes_tests. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "PALADIN", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()

-- the Loot Master's copy, in the same mock: Bram makes a List Set, starts a Raid, marks the party Present, adds loot
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local names = {}
for _, n in ipairs({ { "Bram Oakhart", "WARRIOR" }, { "Ada Brightwater", "PALADIN" }, { "Cora Vell", "PALADIN" }, { "Dain Holt", "ROGUE" }, { "Esme Quill", "PRIEST" } }) do
	names[#names + 1] = { name = n[1], class = n[2] }
end
local set = E.CreateSet(BG, bram(), "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local start = E.StartRaid(BG, bram(), set.set.id, { id = 36, name = "The Deadmines" })
local st = {}
for pid in pairs(BG.listSets[set.set.id].members) do st[pid] = "P" end
E.SetStatus(BG, bram(), start.raid, st)
M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.sent = {}
ns.Sync:SendCommMessage("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD")
M.Advance(10)
local pieces = M.sent
M.sent = {}
for _, p in ipairs(pieces) do M.Fire("CHAT_MSG_ADDON", p.prefix, p.text, "GUILD", "Bram-Oakhart") end
M.Advance(1)
check(#G.log == #BG.log, "the Loot Master's entries arrived (" .. #G.log .. "/" .. #BG.log .. ")")

SlashCmdList.CROWNFALL("")
M.Advance(0.2)
ns.Sync:OnComm("CrownFall", C.Call("c1", start.raid, 5191, "Weapon", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
local np = CrownFallNeedOrPass
check(np:IsShown(), "a call brings the Need or Pass window")
local T = ns.UI.T

-- the title bar
check(np.title ~= nil and np.title:GetText() == "Call for bids" and M.Texts(np):find("Call for bids", 1, true) ~= nil,
	"the window has a title bar that says Call for bids")
check(np.top ~= nil and np.top:IsShown(), "the title bar is drawn")

-- the item, with its kind under it
check((np.item:GetText() or ""):find("Cruel Barb") ~= nil, "the item's name is the heading")
local kind = np.kind and np.kind:GetText() or ""
check(kind ~= "" and kind == ns.Raid.ItemKind(ns.Raid.Item(5191)), "its kind is written under it (" .. kind .. ")")

-- Need and Pass: the same size, across the window
check(np.need:GetWidth() == np.pass:GetWidth(), "Need and Pass are the same width")
check(np.need:GetWidth() >= 150 and np.need:GetHeight() >= 40, "and wide and tall enough to hit easily")
check(np.need:GetWidth() + np.pass:GetWidth() >= np:GetWidth() - 40, "together they fill the window's width")
check(np.secsBox == nil, "no separate seconds box beside Pass")

-- the time: a bar, with the seconds written under it
local function same(a, b) return a and b and math.abs(a[1] - b[1]) < 0.01 and math.abs(a[2] - b[2]) < 0.01 and math.abs(a[3] - b[3]) < 0.01 end
local function secsColor() return np.secs.color or np.secs.textColor end
check((np.secs:GetText() or ""):match("^%d+ seconds left$") ~= nil, "the seconds are written out (" .. tostring(np.secs:GetText()) .. ")")
check(same(secsColor(), T.gold), "in gold while there is time")
check(np.track ~= nil and np.bar ~= nil and np.bar:GetWidth() > 0, "the time is also a bar")
local full = np.bar:GetWidth()
M.Advance(50.5)
ns.Dialogs.NeedOrPass(true)
M.Advance(0.1)
local n = tonumber((np.secs:GetText() or ""):match("^(%d+) seconds? left$") or "")
check(n ~= nil and n <= 10, "near the end it still counts (" .. tostring(np.secs:GetText()) .. ")")
check(same(secsColor(), T.red), "and turns red for the last ten")
check(np.bar:GetWidth() < full / 3, "and the bar has run down")
