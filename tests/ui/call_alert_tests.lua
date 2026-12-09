-- Decision 150 (Shweep, 9 Dec, on "nothing makes a sound or flashes": "yes add the sound and flash"): when the Need or
-- Pass window comes up by itself for a call, the ready check sound plays and the game's taskbar icon flashes, once a
-- call and again for Call again. Show Need or Pass doesn't, and For you turns the sound off. A raider in a party of
-- five, as in raider_tests. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "PALADIN", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
check(not ns.AmOfficer(), "a raider isn't an officer")

-- The Loot Master's copy, in the same mock: Bram makes a List Set, starts a Raid, marks the party Present, adds loot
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
M.Item(10399, "Blackened Defias Armor", 3, 4, 2, "INVTYPE_CHEST")
M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
E.AddLoot(BG, bram(), start.raid, { name = "Edwin VanCleef" }, { { id = 10399, name = "Blackened Defias Armor", q = 3, class = 4, sub = 2, loc = "INVTYPE_CHEST" } })
-- sent the way Bram's CrownFall sends: through AceComm, in pieces, arriving as CHAT_MSG_ADDON events
M.sent = {}
ns.Sync:SendCommMessage("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD")
M.Advance(10)
local pieces = M.sent
check(#pieces > 1, "the Log goes in several pieces (" .. #pieces .. ")")
M.sent = {}
for _, p in ipairs(pieces) do M.Fire("CHAT_MSG_ADDON", p.prefix, p.text, "GUILD", "Bram-Oakhart") end
M.Advance(1)
check(#G.log == #BG.log, "the Loot Master's entries arrived and applied (" .. #G.log .. "/" .. #BG.log .. ")")

SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local function sounds() return #M.sounds end
local function call(cid, item, list, again)
	ns.Sync:OnComm("CrownFall", C.Call(cid, start.raid, item, list, 60) .. "|" .. (again and "1" or ""), "PARTY", "Bram-Oakhart")
	M.Advance(0.3)
end
check(sounds() == 0 and M.flashes == 0, "nothing played before a call")

-- a call: the window comes up, with the ready check sound on the Master channel and the taskbar flash
call("c1", 5191, "Weapon")
check(CrownFallNeedOrPass:IsShown(), "the Need or Pass window comes up")
check(sounds() == 1 and M.sounds[1].id == 8960 and M.sounds[1].channel == "Master", "the ready check sound plays once")
check(M.flashes == 1, "the taskbar icon flashes")
-- closed, then shown again by hand: no sound
CrownFallNeedOrPass.close:Click()
ns.Main.Render()
M.Click(CrownFallMain, "^Show Need or Pass$")
M.Advance(0.3)
check(CrownFallNeedOrPass:IsShown() and sounds() == 1 and M.flashes == 1, "Show Need or Pass brings it back without a sound")
-- the same call arriving again (a message sent twice) doesn't play it twice
CrownFallNeedOrPass.close:Click()
call("c1", 5191, "Weapon")
check(sounds() == 1, "the same call twice: still one sound")
-- Call again asks once more, with the sound
call("c1", 5191, "Weapon", true)
check(CrownFallNeedOrPass:IsShown() and sounds() == 2 and M.flashes == 2, "Call again: the window, the sound and the flash again")
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
call("c1", 5191, "Weapon", true)
check(sounds() == 2, "once you've answered, Call again doesn't ask or play")
ns.Sync:OnComm("CrownFall", "X|c1|time", "PARTY", "Bram-Oakhart")
M.Advance(0.3)

-- a call in a fight waits: no sound then, and the sound when the window comes up after it
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
call("c2", 5191, "Weapon")
check(not CrownFallNeedOrPass:IsShown() and sounds() == 2, "in a fight: no window and no sound")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
ns.Sync:OnComm("CrownFall", "U|c2|30", "PARTY", "Bram-Oakhart")
M.Advance(0.5)
check(CrownFallNeedOrPass:IsShown() and sounds() == 3 and M.flashes == 3, "after the fight the window comes up, with the sound")
ns.Sync:OnComm("CrownFall", "X|c2|time", "PARTY", "Bram-Oakhart")
M.Advance(0.3)

-- For you: Play a sound when Need or Pass comes up, on to start; off keeps the flash
ns.Main.Open("settings", "you")
M.Advance(0.2)
local box = M.Find(CrownFallMain, "^Play a sound when Need or Pass comes up$", "CheckButton")[1]
check(box ~= nil and box:GetChecked(), "For you has Play a sound when Need or Pass comes up, checked")
check(box and box.tipText and box.tipText:find("its taskbar icon flashes too", 1, true), "its tooltip says the taskbar flashes too")
box:Click()
M.Advance(0.2)
check(ns.you.callSound == false, "unchecking it turns the sound off")
call("c3", 5191, "Weapon")
check(CrownFallNeedOrPass:IsShown() and sounds() == 3 and M.flashes == 4, "with it off: the window and the flash, no sound")
check(ns.YOU_DEFAULTS.callSound == true, "Reset my settings turns it back on")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
