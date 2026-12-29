-- The messages between copies (decision 202, 25 Dec): /cf messages shows each in chat as it comes and goes, /cf messages
-- copy and Settings' Export tab give the last of them to copy: what kind, who, how many entries, how long, never what
-- they say.
-- Ada is an officer, Bram the guild master, Eve a raider. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 1 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 }, { "Eve", "Stone", "DRUID", 2 } })
M.rank = 1
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local slash = SlashCmdList.CROWNFALL
local function said(pat)
	local n = 0
	for _, t in ipairs(M.printed) do if tostring(t):find(pat) then n = n + 1 end end
	return n
end
local function names(...)
	local r = {}
	for _, n in ipairs({ ... }) do r[#r + 1] = { name = n, class = "MAGE" } end
	return r
end

check(select(2, Sync.MessagesText()) > 0 and Sync.MessagesText():find("to the guild: hello", 1, true) ~= nil, "the list begins at login")
M.printed = {}
Sync:OnComm("CrownFall", C.Pack("H", "0.5.0", 0, 0, "", ""), "GUILD", "Bram-Oakhart")
check(said("hello") == 0, "chat stays quiet until asked")
slash("messages")
check(said("now shows here as it happens") == 1, "/cf messages: it says what happens")
M.printed = {}
Sync:OnComm("CrownFall", C.Pack("H", "0.5.0", 0, 0, "", ""), "GUILD", "Bram-Oakhart")
check(said("%d%d:%d%d:%d%d from Bram Oakhart: hello$") == 1, "one that came in: the time, who and what")
local e = assert(ns.Record("CreateSet", "Molten Core", nil, nil, names("Ada Brightwater", "Bram Oakhart", "Cora Vell", "Eve Stone"), "paste"))
for _ = 1, 20 do M.Advance(0.1) end
check(said("to the guild: new change, 1 entry") == 1, "one of Ada's own")
Sync:OnComm("CrownFall", "E|r1|" .. C.PackEntries({ e }), "GUILD", "Eve-Stone")
check(said("from Eve Stone: missing changes, 1 entry") == 1, "a catch-up says how many entries")
Sync:OnComm("CrownFall", "E|r1|nonsense", "GUILD", "Eve-Stone")
check(said("from Eve Stone: missing changes, couldn't be read") == 1, "one that can't be read says so")
local shown = false
for _, t in ipairs(M.printed) do if tostring(t):find("Molten", 1, true) then shown = true end end
check(not shown and not Sync.MessagesText():find("Molten", 1, true), "never what a message says")

-- a refusal, with the game's code, and what waited for the end of a fight
M.refuse = 8
Sync.Send(C.Pack("O", "abc"), "GUILD", nil, "BULK")
M.refuse = nil
check(said("to the guild: confirmation, refused by the game$") == 1, "a refused one says so")
M.Advance(10)
M.refuse = 8
Sync.Send(("x"):rep(600), "GUILD", nil, "BULK")
M.Advance(6)
M.refuse = nil
check(said("to the guild: x, 3 messages.-, refused by the game, code 8") >= 1, "a long one with the game's code")
M.Advance(20)
M.printed = {}
M.combat = true
Sync.Send(C.Pack("O", "abd"), "GUILD", nil, "BULK")
M.Advance(12)
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(2)
check(said("confirmation, took 1%d s") == 1, "one that waited for a fight says how long it took")

slash("messages")
check(said("The live sync log is off") == 1, "typed again: it stops")
M.printed = {}
Sync:OnComm("CrownFall", C.Pack("H", "0.5.0", 0, 0, "", ""), "GUILD", "Bram-Oakhart")
check(#M.printed == 0, "and chat is quiet")

-- a long message counts its pieces and the time from its first
local text = "E|zz|" .. C.PackEntries({ e }) .. ("x"):rep(600)
for i = 1, math.ceil(#text / 254) do
	M.Fire("CHAT_MSG_ADDON", "CrownFall", (i == 1 and "\1" or i * 254 >= #text and "\3" or "\2") .. text:sub((i - 1) * 254 + 1, i * 254), "GUILD", "Cora-Vell")
	M.Advance(3)
end
local want = "from Cora Vell: missing changes.-, " .. math.ceil(#text / 254) .. " messages, took %d+ s"
check(Sync.MessagesText():find(want) ~= nil, "a long one: its pieces, and how long they took")

-- only the last few hundred are kept
for i = 1, 500 do Sync:OnComm("CrownFall", C.Pack("V", "0.5.0"), "RAID", "Bram-Oakhart") end
check(select(2, Sync.MessagesText()) == Sync.MESSAGES, "the last " .. Sync.MESSAGES .. " are kept")

-- to copy
local title, body
local show = ns.Dialogs.ShowText
ns.Dialogs.ShowText = function(t, b) title, body = t, b end
slash("messages copy")
check(title == "Sync log" and body:find("^CrownFall ") and body:find("from Bram Oakhart: CrownFall version", 1, true) ~= nil, "/cf messages copy: the list, to copy")
title = nil
M.combat = true
slash("messages copy")
check(title == nil, "not in combat")
M.combat = false
ns.Dialogs.ShowText = show
M.printed = {}
slash("help")
check(said("/cf messages:") == 1 and said("/cf messages copy:") == 1, "/cf help names both")
