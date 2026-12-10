-- Decision 173, the Loot Master's side: a drop with a random affix keeps it on the bid panel and the mini panel, and
-- the call sent to the raid carries its item string last, after Call again, which older copies leave alone. Ada, the
-- guild master, runs the call in Onyxia's Lair. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local C, Main = ns.Codec, ns.Main
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste")
SlashCmdList.CROWNFALL("")
Main.sid = set.set.id
Main.StartRaid(set.set.id)
M.Advance(0.5)
M.Item(15210, "Ivycloth Cloak", 2, 4, 1, "INVTYPE_CLOAK")
local owlLink = M.SuffixLink(15210, -1083, "of the Owl")
local owl = owlLink:match("|H(item:[^|]+)|h")
ns.Raid.AddByHand(owlLink)
M.Advance(0.5)
Main.Open("lists")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("Ivycloth Cloak of the Owl", 1, true), "the bid panel names the drop with its affix")

local function calls()
	local out = {}
	for _, s in ipairs(M.sent) do
		local kind, p = C.Unpack(s.text)
		if kind == "C" then out[#out + 1] = p end
	end
	return out
end
M.sent = {}
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local sent = calls()
check(#sent >= 1, "the call went out")
check(sent[1] and sent[1][4] == "15210" and sent[1][7] == "" and sent[1][8] == owl,
	"with the item's ID, Call again empty, then the drop's item string (" .. tostring(sent[1] and sent[1][8]) .. ")")
check(ns.Sync.call.itemRec and ns.Sync.call.itemRec.name == "Ivycloth Cloak of the Owl", "Ada's own call keeps the affix")
Main.Minimize()
M.Advance(0.2)
check(M.Texts(CrownFallMiniPanel):find("Ivycloth Cloak of the Owl", 1, true), "and so does her mini panel")
Main.Open("lists")
M.Advance(0.2)
M.sent = {}
ns.Sync.StartCall(true)
M.Advance(0.3)
sent = calls()
check(sent[1] and sent[1][7] == "1" and sent[1][8] == owl, "Call again keeps both")
