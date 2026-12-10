-- The Frames self-audit (SELF-AUDIT.md, C12 and C13), laid out from the anchors as the game does (tools/preview.py's
-- layout): a long item name over the red armor line, and a long name with two tags in the smallest window. Each part
-- fails on 0.1.0-beta3 and passes with its fix. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
local P = require("cf_preview")
P.Live()
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Bartholomewyn", "Thistledownbrook", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" },
	{ "Bartholomewyn", "Thistledownbrook", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, Main = ns.Engine, ns.Main
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
Main.sid = set.set.id
ns.Raid.Start(set.set.id)
M.Advance(1)
local r = ns.Raid.Mine()
local robeName = "Robes of the Drowned King's Forgotten Archmage"
local robe = M.Item(7001, robeName, 4, 4, 1, "INVTYPE_CHEST")
local barb = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.Fire("ENCOUNTER_END", 1144, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639 } })
M.loot = { { link = robe, name = robeName, q = 4, guid = "Creature-0-1-36-1-639-0001" },
	{ link = barb, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-639-0001" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
Main.Open("lists")
M.Advance(0.2)

-- C12: the robe's long name wraps; the List line, the red armor line and the buttons each sit below the last
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local np = CrownFallNeedOrPass
check(np and np:IsShown(), "C12: a paladin is asked about the robe")
check(np.armor:IsShown(), "C12: with the red armor line")
local item, where, armor, need = P.Rect(np.item), P.Rect(np.where), P.Rect(np.armor), P.Rect(np.need)
local icon = P.Rect(np.icon)
check(item and where and armor and need and icon, "C12: every part has a place")
if item and where and armor and need and icon then
	check(item.t - item.b > 30, "C12: the name takes two lines (" .. (item.t - item.b) .. ")")
	check(where.b >= armor.t + 2, "C12: the List line ends above the armor line (" .. where.b .. ", " .. armor.t .. ")")
	check(icon.b >= armor.t + 2, "C12: so does the icon")
	check(armor.b >= need.t + 6, "C12: the armor line ends above Need (" .. armor.b .. ", " .. need.t .. ")")
	local frame = P.Rect(np)
	local answers = P.Rect(np.answers)
	check(frame and answers and answers.b >= frame.b, "C12: the answers fit in the window")
end
-- a short name keeps the first layout
CrownFallNeedOrPass.close:Click()
M.Click(CrownFallMain, "^Close now$")
M.Advance(0.3)
M.Click(CrownFallMain, "^Award Without Suicide$")
CrownFallDialog.choices[1]:Click()
CrownFallDialog.fields[1]:Type("Nobody needed it")
M.Click(CrownFallDialog, "^Award Without Suicide$")
M.Advance(0.3)
check(E.UpNow(G, r.id) and E.UpNow(G, r.id).item.id == 5191, "the Cruel Barb is up next")
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local frame, needR = P.Rect(np), P.Rect(np.need)
check(frame and needR and math.abs((frame.t - needR.t) - ns.Dialogs.NP_NEED_TOP) < 1, "C12: a short name keeps Need where it was (decision 179's place)")

-- C13: Bartholomewyn bids on a sword a priest can't use: two tags, a long name, the smallest window
local call = ns.Sync.call
ns.Sync:OnComm("CrownFall", "K|" .. call.id, "PARTY", "Bartholomewyn-Thistledownbrook")
ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|N||", "PARTY", "Bartholomewyn-Thistledownbrook")
M.Advance(0.2)
np:Hide()
Main.lid = E.ListByName(G, set.set.id, "Weapon")
CrownFallMain:SetSize(780, 480)
Main.Render()
local row
for _, x in ipairs(CrownFallMain.left.pools.prow or {}) do
	if x:IsShown() and tostring(x.name:GetText()):find("Bartholomewyn", 1, true) then row = x end
end
check(row, "C13: Bartholomewyn's row is on the List")
if row then
	local last, tags = P.Rect(row.name), 0
	for _, t in ipairs(row.tags) do if t:IsShown() then last = P.Rect(t); tags = tags + 1 end end
	local status = P.Rect(row.status)
	check(tags == 2, "C13: with both its tags (" .. tags .. ")")
	check(row.status:IsShown() and status, "C13: and its Status")
	if last and status then
		check(last.r <= status.l - 4, "C13: the name and tags end before the Status pill (" .. last.r .. ", " .. status.l .. ")")
	end
	check(row.name:GetWidth() < row.name:GetStringWidth(), "C13: the long name is the one cut short")
end
-- a roomy window shows it whole
CrownFallMain:SetSize(1200, 700)
Main.Render()
check(row and row.name:GetWidth() >= row.name:GetStringWidth(), "C13: with room, the whole name shows")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no Lua errors (" .. #M.errors .. ")")
