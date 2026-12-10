-- Decision 173 (Shweep, 9 Dec: "items don't show their affix when tooltipped here", on the Need or Pass window showing
-- a plain "Ivycloth Cloak"): the Loot Master's call carries the item string from the drop's link, so a raider's window,
-- tooltip, bid panel and mini panel show the item as it dropped, "of the Owl" and all. A call from an older copy goes by
-- the ID as before; an item string for another item, or a broken one, is left out. Two sides in one mock: Ada runs the
-- call (her copy's message is checked), Cora gets it. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "MAGE", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
-- decision 178: a raider's copy says its version to the group after the login, and only an officer's asks for theirs
local said = {}
for _, s in ipairs(M.sent) do if s.text:find("^V|") then said[#said + 1] = s.text end end
check(#said == 1 and said[1] == "V|" .. ns.VERSION, "a raider's copy says its version without asking the group's (" .. tostring(said[1]) .. ")")

-- Bram's copy: a List Set, a Raid, the party Present
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local names = {}
for _, n in ipairs({ { "Bram Oakhart", "WARRIOR" }, { "Ada Brightwater", "PALADIN" }, { "Cora Vell", "MAGE" }, { "Dain Holt", "ROGUE" }, { "Esme Quill", "PRIEST" } }) do
	names[#names + 1] = { name = n[1], class = n[2] }
end
local set = E.CreateSet(BG, bram(), "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local start = E.StartRaid(BG, bram(), set.set.id, { id = 36, name = "The Deadmines" })
local st = {}
for pid in pairs(BG.listSets[set.set.id].members) do st[pid] = "P" end
E.SetStatus(BG, bram(), start.raid, st)
M.Item(15210, "Ivycloth Cloak", 2, 4, 1, "INVTYPE_CLOAK")
local owlLink = M.SuffixLink(15210, -1083, "of the Owl")
local owl = owlLink:match("|H(item:[^|]+)|h")
M.sent = {}
ns.Sync:SendCommMessage("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD")
M.Advance(10)
local pieces = M.sent
M.sent = {}
for _, p in ipairs(pieces) do M.Fire("CHAT_MSG_ADDON", p.prefix, p.text, "GUILD", "Bram-Oakhart") end
M.Advance(1)
check(#G.log == #BG.log, "the Loot Master's entries arrived")
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local np
local function call(cid, istr)
	local msg = C.Call(cid, start.raid, 15210, "Cloth", 60, false, istr)
	ns.Sync:OnComm("CrownFall", msg, "PARTY", "Bram-Oakhart")
	M.Advance(0.3)
	np = CrownFallNeedOrPass
end
local function close() if np:IsShown() then np.close:Click() end end

-- the call with the drop's item string: the window and its tooltip show the Owl cloak
call("c1", owlLink)
check(np:IsShown(), "the call brings the Need or Pass window")
check(np.item:GetText() == "Ivycloth Cloak of the Owl", "the window names the item with its affix (" .. tostring(np.item:GetText()) .. ")")
check(np.icon.item and np.icon.item.link and np.icon.item.link:find("-1083", 1, true), "and its tooltip shows that same item")
-- the main window's bid panel and the mini panel too
close()
Main.Open("lists")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Ivycloth Cloak of the Owl", 1, true), "the main window's bid panel names it with its affix")
Main.Minimize()
M.Advance(0.2)
check(M.Texts(CrownFallMiniPanel):find("Ivycloth Cloak of the Owl", 1, true), "so does the mini panel")
Main.Open("lists")
M.Advance(0.2)

-- an older Loot Master's call, without the item string: the item by its ID, as before
ns.Sync:OnComm("CrownFall", C.Call("c2", start.raid, 15210, "Cloth", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(np:IsShown() and np.item:GetText() == "Ivycloth Cloak", "a call from an older copy shows the item by its ID")
close()
-- an item string for another item is left out
M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
local wrong = "C|c3|" .. start.raid .. "|15210|Cloth|60||item:5191::::::-1083:1:60"
ns.Sync:OnComm("CrownFall", wrong, "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(np:IsShown() and np.item:GetText() == "Ivycloth Cloak", "an item string for another item is left out")
close()
-- and a broken one
ns.Sync:OnComm("CrownFall", "C|c4|" .. start.raid .. "|15210|Cloth|60||item:15210:/Hx", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(np:IsShown() and np.item:GetText() == "Ivycloth Cloak", "so is a broken one, the call going on by the ID")
close()
-- Call again from a new copy still reads as Call again
call("c1", owlLink)
ns.Sync:OnComm("CrownFall", C.Call("c5", start.raid, 15210, "Cloth", 60, true, owl), "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(np:IsShown() and np.item:GetText() == "Ivycloth Cloak of the Owl", "Call again with the item string shows the affix too")
close()
