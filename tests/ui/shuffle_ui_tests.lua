-- Shuffle rules on screen (decision 107): the New List Set page says how the Lists start before Create, and the new
-- List Set says it again, with a chat line; Shuffle asks for a reason and names the pair; after the List Set's first Raid
-- the button is greyed with the reason. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" }, { "Finn", "Marsh", "HUNTER" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
SlashCmdList.CROWNFALL("")

local function shown(text) return M.Texts(CrownFallMain):find(text, 1, true) ~= nil end
local function rev(lid)
	local o, r = G.lists[lid].order, {}
	for j = #o, 1, -1 do r[#r + 1] = o[j] end
	return table.concat(r, ",")
end
local function ord(lid) return table.concat(G.lists[lid].order, ",") end

-- ---------------------------------------------------------------- New List Set: the rule before Create
Main.Open("newset")
Main.ns.name = "Deadmines"
Main.ns.how = "paste"
Main.ns.text = "Ada Brightwater\nBram Oakhart\nCora Vell\nDain Holt\nEsme Quill\nFinn Marsh"
Main.Render()
check(shown("How the Lists start"), "the page says how the Lists start")
check(shown("Weapon keeps the pasted order, Armor is Weapon reversed, and Tier is shuffled on its own."), "pasted: the order stays")
M.Click(CrownFallMain, "^Shuffle them$")
M.Advance(0.1)
check(shown("Weapon is shuffled, Armor is Weapon reversed, and Tier is shuffled on its own."), "Shuffle them: the rule changes at once")
Main.ns.how = "guild"
Main.Render()
check(shown("Weapon is shuffled, Armor is Weapon reversed, and Tier is shuffled on its own."), "the guild's ranks: the same rule")
Main.ns.how = "paste"
Main.Render()
local before = #M.printed
M.Click(CrownFallMain, "^Create the List Set$")
M.Advance(0.2)
local sid = E.SetByName(G, "Deadmines")
check(sid ~= nil, "the List Set was made")
local weapon, armor, tier = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Armor"), E.ListByName(G, sid, "Tier")
check(ord(armor) == rev(weapon), "Armor is Weapon reversed")
local said
for i = before + 1, #M.printed do
	if M.printed[i]:find("Deadmines is ready. Weapon is shuffled, Armor is Weapon reversed, and Tier is shuffled on its own.", 1, true) then said = true end
end
check(said, "a chat line says it's ready and how the Lists started")
check(Main.tab == "lists" and shown("Deadmines is ready. Weapon is shuffled"), "and the same words sit above the new Lists")
M.Click(CrownFallMain, "^Got it$")
M.Advance(0.1)
check(not shown("Deadmines is ready."), "Got it puts it away")

-- ---------------------------------------------------------------- Shuffle: a reason, and the pair
Main.sid, Main.lid = sid, weapon
Main.Render()
M.Click(CrownFallMain, "^Shuffle$")
check(CrownFallDialog:IsShown(), "Shuffle asks first")
local words = M.Texts(CrownFallDialog)
check(words:find("Armor becomes Weapon reversed", 1, true), "it says Armor becomes Weapon reversed")
check(words:find("Add a reason for the Log.", 1, true) and CrownFallDialog.fields[1]:IsShown(), "and asks why")
local w0 = ord(weapon)
M.Click(CrownFallDialog, "^Shuffle$")
check(CrownFallDialog:IsShown() and ord(weapon) == w0, "no reason: it stays open and nothing moves")
CrownFallDialog.fields[1]:Type("We pasted last season's order")
M.Click(CrownFallDialog, "^Shuffle$")
M.Advance(0.2)
check(not CrownFallDialog:IsShown(), "with a reason, it's done")
check(ord(weapon) ~= w0 and ord(armor) == rev(weapon), "Weapon shuffled and Armor is its reverse")
local last = G.log[#G.log]
check(last.k == "shuffle" and C.Describe(G, last):find("Reason: We pasted last season's order", 1, true), "the reason is in the Log")

Main.lid = tier
Main.Render()
M.Click(CrownFallMain, "^Shuffle$")
check(M.Texts(CrownFallDialog):find("Everyone on it gets a new random Position. The other Lists stay as they are.", 1, true), "Tier says it shuffles alone")
M.Click(CrownFallDialog, "^Keep it$")

-- ---------------------------------------------------------------- after the first Raid: greyed, with the reason
Main.StartRaid(sid)
M.Advance(0.5)
Main.Open("lists")
Main.lid = weapon
Main.Render()
local btn = M.Find(CrownFallMain, "^Shuffle$", "Button")[1]
check(btn and not btn:IsEnabled(), "once a Raid has started, Shuffle is greyed")
local w1 = ord(weapon)
if btn then btn:Click() end
check(not CrownFallDialog:IsShown() and ord(weapon) == w1, "and pressing it does nothing")
check(select(2, ns.Record("Shuffle", weapon, "Anyway")) == "after-raid", "the engine refuses it too")
check(Main.Why("after-raid"):find("You can only shuffle Lists before the List Set's first Raid", 1, true), "the reason in plain words")
