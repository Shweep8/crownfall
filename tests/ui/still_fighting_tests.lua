-- Decision 158 (Shweep, 9 Dec: "yes add the hold for raiders still fighting"), the Loot Master's seat: Ada runs a Raid
-- in a party of five. While anyone asked who has CrownFall and hasn't answered is in a fight, her copy holds the
-- countdown and tells the group who it waits for; when they're out the call goes on, with at least 10 seconds. It
-- holds 30 seconds a call at most, never for someone who answered or has no CrownFall, and Close now still works.
-- Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main, Sync = ns.Engine, ns.Codec, ns.Main, ns.Sync
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
Main.sid = sid
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local BRAM, CORA, DAIN, ESME = M.group.party1, M.group.party2, M.group.party3, M.group.party4

local function shows(text) Main.Render(); return M.Texts(CrownFallMain):find(text, 1, true) ~= nil end
local function party(prefix)
	local out = {}
	for _, m in ipairs(M.Messages("PARTY")) do if m:find(prefix, 1, true) == 1 then out[#out + 1] = m end end
	return out
end
local function last(prefix) local l = party(prefix); return l[#l] end

ns.Raid.Start(sid)
M.Advance(1)
local barb = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.Fire("ENCOUNTER_END", 1144, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639 } })
M.loot = { { link = barb, name = "Cruel Barb", q = 3, guid = "Creature-0-1-36-1-639-0001" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local call = Sync.call
check(call and call.open, "the call is open")
-- Bram, Cora and Dain have CrownFall; Esme doesn't
for _, who in ipairs({ "Bram-Oakhart", "Cora-Vell", "Dain-Holt" }) do Sync:OnComm("CrownFall", C.Pack("K", call.id), "PARTY", who) end
M.Advance(0.2)
local W = "W|" .. call.id .. "|"
local U = "U|" .. call.id .. "|"

-- ---------------------------------------------------------------- Cora is still fighting: the countdown holds
M.Advance(5)
M.sent = {}
CORA.combat = true
M.Advance(0.5)
check(last(W) == W .. "1|Cora Vell", "Cora is in a fight: Ada's copy tells the group it waits for her (" .. tostring(last(W)) .. ")")
local held = Sync.Left()
M.Advance(10)
check(call.open and Sync.Left() == held, "the countdown holds (" .. held .. " seconds left)")
check(shows("Holding the countdown for Cora Vell, still in a fight."), "the call box says who it holds for")
check(shows("It goes on once they're out, with at least 10 seconds, and holds 30 seconds at most. Close now still works."), "and for how long")
check(CrownFallNeedOrPass:IsShown() and CrownFallNeedOrPass.fight.text.text == "Waiting for Cora Vell, still in a fight. The countdown goes on once they're out.",
	"Ada's own Need or Pass window says it waits for Cora")
DAIN.combat = true
M.Advance(0.5)
check(last(W) == W .. "2|Cora Vell,Dain Holt", "Dain too: the group hears both (" .. tostring(last(W)) .. ")")
check(shows("Holding the countdown for Cora Vell and Dain Holt, still in a fight."), "the call box names both")
CORA.combat = false
M.Advance(0.5)
check(last(W) == W .. "1|Dain Holt", "Cora is out: just Dain (" .. tostring(last(W)) .. ")")
check(#party(U) == 0 and Sync.Left() == held, "still holding")
DAIN.combat = false
M.Advance(0.5)
local u = last(U)
local left = u and tonumber(u:match("^U|[^|]+|(%d+)|$"))
check(left and math.abs(left - held) <= 1, "both out: the time left goes out, the same as when it held, with no mark (" .. tostring(u) .. ")")
M.Advance(2)
check(Sync.Left() < held - 1, "and the countdown goes on")
check(not Sync.HoldLine() and not shows("Holding the countdown"), "the callout goes")

-- ---------------------------------------------------------------- no hold for an answer given, or without CrownFall
Sync:OnComm("CrownFall", C.Answer(call.id, "P"), "PARTY", "Bram-Oakhart")
M.Advance(0.2)
M.sent = {}
BRAM.combat, ESME.combat = true, true
M.Advance(2)
check(#party(W) == 0, "Bram answered and Esme has no CrownFall: their fights hold nothing")
BRAM.combat, ESME.combat = false, false

-- ---------------------------------------------------------------- Ada's fight ends first, Cora's later, near the end
M.Advance(Sync.Left() - 4)
check(Sync.Left() > 3 and Sync.Left() < 5, "about 4 seconds left")
M.sent = {}
M.combat, CORA.combat = true, true
M.Fire("PLAYER_REGEN_DISABLED")
M.Advance(5)
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(0.5)
check(#party(U) == 0 and last(W) == W .. "1|Cora Vell", "Ada's fight ends, Cora's goes on: it holds for her, no time left sent yet")
M.Advance(3)
CORA.combat = false
M.Advance(0.5)
check(last(U) == U .. "10|1", "Cora's out: everyone gets 10 seconds, marked (" .. tostring(last(U)) .. ")")
check(shows("Little time was left, so everyone got 10 seconds to answer after it."), "the call box says so")

-- ---------------------------------------------------------------- 30 seconds of holding a call at most
local used = call.holdUsed or 0
check(used > 0 and used < 20, "it has held " .. string.format("%.1f", used) .. " seconds so far")
M.sent = {}
DAIN.combat = true
M.Advance(0.5)
check(last(W) == W .. "1|Dain Holt", "Dain in a fight: it holds")
local start = M.clock
local resumed
for _ = 1, 400 do
	M.Advance(0.1)
	if #party(U) > 0 then resumed = M.clock - start; break end
end
check(resumed and resumed <= 30 - used + 0.6, "Dain stays in the fight: the countdown goes on once 30 seconds in all are used (" .. tostring(resumed) .. ")")
check(last(U) == U .. "10|1", "with at least 10 seconds")
M.sent = {}
M.Advance(3)
check(#party(W) == 0 and Sync.Left() < 8, "no more holding for this call, though Dain is still fighting")

-- ---------------------------------------------------------------- Close now during a hold
-- a new call (Call again) starts with 30 seconds of holding again
M.Click(CrownFallMain, "^Close now$")
M.Advance(0.3)
check(not call.open, "Close now closes it")
DAIN.combat = false
M.Advance(1)
M.Click(CrownFallMain, "^Call again$")
M.Advance(0.3)
call = Sync.call
check(call and call.open and not call.holdUsed, "Call again: a fresh call, nothing held yet")
M.sent = {}
CORA.combat = true
M.Advance(0.5)
check(#party("W|" .. call.id .. "|") == 1, "Cora in a fight: it holds again")
M.Click(CrownFallMain, "^Close now$")
M.Advance(1)
check(not call.open and #party("X|" .. call.id) >= 1, "Close now works while it holds")
check(#party("U|" .. call.id .. "|") == 0, "and no time left goes out after")
CORA.combat = false

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no Lua errors (" .. #M.errors .. ")")
