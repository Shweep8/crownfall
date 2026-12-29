-- Decision 162 (Shweep, 9 Dec: "approve batch 3"): plain words batch 3, raid night (docs/plain-words/batch-3.md in
-- the private repository, R1 to M1). Ada runs a Raid in the Deadmines and reads each changed line where it shows:
-- the empty loot queue, Attendance, the call box and its bidders, Award Without Suicide, the winner line, a raider's
-- panel and the mini panel. R2 is in ui/instance_pick_ui and L4 in ui/frames_audit_lm. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
-- Gale Wren is in the raid group but not on the Lists
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" },
	{ "Esme", "Quill", "PRIEST" }, { "Gale", "Wren", "HUNTER" } }, true)
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, Main, Sync = ns.Engine, ns.Main, ns.Sync
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
Main.sid = sid
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function texts() Main.Render(); return M.Texts(CrownFallMain) end
local function tips() Main.Render(); return M.Tips(CrownFallMain) end
local function says(words) return texts():find(words, 1, true) ~= nil end
local function tipSays(words) return tips():find(words, 1, true) ~= nil end
local function pid(name) return E.PlayerOfChar(G, name) end
local function last() return M.printed[#M.printed] or "" end

ns.Raid.Start(sid)
M.Advance(1)
local r = ns.Raid.Mine()
check(r ~= nil, "Ada's Raid is running")

-- ---------------------------------------------------------------- the empty loot queue
Main.Open("lists")
M.Advance(0.2)
check(says("and any item set to Always include. Open the corpse or the roll frame, or add an item by hand."), "L1: names Always include")

-- ---------------------------------------------------------------- Attendance
Main.Open("attendance")
M.Advance(0.2)
check(tipSays("When someone wins, Present and Waitlist Players below them move up. Absent Players stay where they are. Nobody's status changes automatically, so someone who leaves to repair stays Present."), "A2: Status's tooltip")
check(says("Missed weeks are counted at the weekly reset. Anyone who misses every Raid in a week, in either group, gets a missed week. Guests never do."), "A3: the missed weeks line under Attendance")
check(tipSays("Find or add someone who isn't in the raid group, like a Waitlist Player or someone on their way. Anyone in the raid group is already at the top."), "A4: Add someone...'s tooltip")
M.Click(CrownFallMain, "^Add someone")
M.Advance(0.2)
check(CrownFallDialog:IsShown() and M.Texts(CrownFallDialog):find("Someone new gets a random spot below the top of each List.", 1, true) ~= nil, "A1: Add someone")
CrownFallDialog:Hide()

-- ---------------------------------------------------------------- loot, and the call
local barb = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.Fire("ENCOUNTER_END", 1144, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639 } })
M.loot = { { link = barb, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-639-0001" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
ns.Record("SetStatus", r.id, { [pid("Ada Brightwater")] = "P", [pid("Dain Holt")] = "P" })
M.Advance(0.2)
Main.Open("lists")
M.Advance(0.2)
check(tipSays("LC means loot council: officers decide who gets it. It's added to LC items on the Loot tab, so it's LC next time too."), "L2: Make this item LC's tooltip")
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local call = Sync.call
check(call and call.open, "the call is open")
-- Ada closes her own Need or Pass window: the call box offers it back
CrownFallNeedOrPass:Hide()
check(tipSays("Opens your own Need or Pass window. You're asked too."), "L6: Show Need or Pass's tooltip")
Main.MarkLC({ id = 5191, link = barb, name = "Cruel Barb" }, true)
check(last():find("This item is up for bids, so you can't change it until it's awarded.", 1, true) ~= nil, "L3: why its LC mark can't change: " .. last())

-- every copy in the group says it has CrownFall; Bram never answers, so the call stays open
for _, who in ipairs({ "Bram-Oakhart", "Cora-Vell", "Dain-Holt", "Esme-Quill", "Gale-Wren" }) do Sync:OnComm("CrownFall", ns.Codec.Pack("K", call.id), "RAID", who) end
for _, who in ipairs({ "Dain-Holt", "Esme-Quill", "Gale-Wren" }) do
	Sync:OnComm("CrownFall", "A|" .. call.id .. "|N||", "RAID", who)
end
M.Advance(0.3)
check(call.open, "Bram and Cora haven't answered: the call is still open")
-- Dain is marked Absent after his Need
ns.Record("SetStatus", r.id, { [pid("Dain Holt")] = "A" })
M.Advance(0.2)
-- Esme leaves the raid group after her Need
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Gale", "Wren", "HUNTER" } }, true)
M.Fire("GROUP_ROSTER_UPDATE")
M.Advance(0.3)
check(says("Roll them in or link them as an alt in Attendance. Their Need counts once they're on the Lists."), "L5: Not on the Lists, in the call box")
check(says("Dain Holt is Absent, so they can't win"), "L7: an Absent bidder")
check(says("Esme Quill isn't in the raid group. They can still win, but need to rejoin to get the item."), "L8: a bidder who left the raid group")

M.Click(CrownFallMain, "^Close now$")
M.Advance(0.3)
M.Click(CrownFallMain, "^Award Without Suicide$")
M.Advance(0.2)
check(CrownFallDialog:IsShown() and M.Texts(CrownFallDialog):find("Pick a note below and say what happened. Raiders can see it.", 1, true) ~= nil, "L9: Award Without Suicide")
CrownFallDialog:Hide()

-- ---------------------------------------------------------------- the winner line, not posted
ns.you.post = false
M.Click(CrownFallMain, "^Award to Esme$")
M.Advance(0.5)
local award
for _, e in ipairs(G.log) do if e.k == "award" then award = e end end
check(award ~= nil, "Esme wins the Cruel Barb")
check(Main.winner and Main.winner.why == "Post the winner in raid chat for me is turned off in Settings. You can copy the line and post it yourself.", "L10: posting is off")
ns.you.post = true
local group = M.group
M.SetGroup({}, false)
Main.PostWinner(G, award)
check(Main.winner and Main.winner.why == "You're not in a group, so there's no chat to post in. You can still copy the line.", "L11: not in a group")
M.group = group

-- ---------------------------------------------------------------- Bram's Raid, as Ada sees it
local lm = r.lm
r.lm = "Bram Oakhart"
check(tipSays("Any officer in the raid group can take over a running Raid. Handy if the Loot Master disconnects."), "R1: Take over's tooltip")
check(tipSays("If they leave or can't continue, any officer in the raid group can take over. The Log shows who did."), "R3: the Loot Master's tooltip")
r.lm = lm
Main.Render()

-- ---------------------------------------------------------------- the mini panel
ns.Minimap.ShowPanel(true)
M.Advance(0.2)
check(CrownFallMiniPanel and M.Tips(CrownFallMiniPanel):find("Closes the mini panel. Click the crown to open it again.", 1, true) ~= nil, "M1: Close's tooltip")

