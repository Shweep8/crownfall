-- The footer says it's in step and keeps the rest in the background (decision 169; Shweep, 9 Dec: "can't we just say
-- it's sync'd and keep what is happening in the background?"). "Up to date as of" keeps its time between sessions, with
-- the day once it isn't today, so "No officer's copy heard from yet" is only for a copy that never heard from one. A
-- raider's tooltip there says theirs catches up once an officer is online; an officer's says what it always did. Ada is
-- a raider here, Bram an officer. A new session is stood in for by a logout and the session's own state cleared.
-- Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 2 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.rank = 2
local _, ns = client.Start()
for _ = 1, 10 do M.Advance(1) end -- its question goes out as frames are drawn, and says Asking the other copies until then
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
check(not ns.AmOfficer(), "Ada is a raider")
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local win = CrownFallMain
local function foot() ns.Main.SyncFoot(); return win.syncText.text or "" end
local function tip() return win.syncHit.tipText or "" end
local RAIDER = "No officer's CrownFall has said hello since you logged in. Yours catches up once an officer with CrownFall is online."
local OFFICER = "No officer's CrownFall has said hello since you logged in. That's expected if you're the only officer online."
local INSTEP = "That's when an officer's copy last had nothing yours was missing. CrownFall keeps your copy in step by itself."

-- ---------------------------------------------------------------- a fresh copy
check(foot() == "No officer's copy heard from yet", "a fresh copy has heard from no officer's copy (" .. foot() .. ")")
check(tip() == RAIDER, "a raider's tooltip says theirs catches up once an officer is online (" .. tip() .. ")")

-- ---------------------------------------------------------------- Bram's copy says hello with what Ada's has
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
assert(E.CreateSet(BG, { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor }, "Molten Core", nil, nil, names, "paste"))
for _, e in ipairs(BG.log) do E.Add(G, E.Copy(e), M.now) end
check(#G.log == #BG.log and #G.log > 0, "Ada's copy holds what Bram's does")
local function newestT(X) local last = X.log[#X.log]; return last and last.t or 0 end
Sync:OnComm("CrownFall", C.Pack("H", ns.VERSION, #BG.log, newestT(BG), table.concat(E.Heads(BG, 8), ","), "", "", ""), "GUILD", "Bram-Oakhart")
M.Advance(0.5)
local at = G.syncedAt
check(type(at) == "number" and at == Sync.inStepAt, "the time it was in step is kept with the guild's saved data")
check(foot() == "Up to date as of " .. ns.Clock(at), "today it's the time alone (" .. foot() .. ")")
check(tip() == INSTEP, "with the tooltip as before")

-- ---------------------------------------------------------------- the next session, two days on
M.Fire("PLAYER_LOGOUT")
local saved = CrownFallDB.guilds[ns.GuildKey()]
check(saved and saved.syncedAt == at, "the time is in the saved file after logout")
local derived = false
for _, k in ipairs(E.DERIVED) do if k == "syncedAt" then derived = true end end
check(not derived, "and isn't trimmed with what loading works out again")
Sync.inStepAt = nil
for k in pairs(Sync.copies) do Sync.copies[k] = nil end
M.now = M.now + 2 * 86400
G = ns.Guild()
check(G.syncedAt == at, "loading keeps it")
check(foot() == "Up to date as of " .. ns.Day(at) .. " " .. ns.Clock(at), "two days on, no officer online: the day and time (" .. foot() .. ")")
check(foot():find("^Up to date as of %a+ %d+ %a+ %d+:%d%d") ~= nil, "a day, a date and a time")
check(tip() == INSTEP, "and the same tooltip")
-- an officer's copy with more says so, as before
Sync:OnComm("CrownFall", C.Pack("H", ns.VERSION, #G.log + 2, M.now, "abcdef12,12345678", "", "", ""), "GUILD", "Bram-Oakhart")
check(foot() == "Behind the officers' copies", "an officer's copy with more: Behind (" .. foot() .. ")")

-- ---------------------------------------------------------------- an officer who never heard from one
for k in pairs(Sync.copies) do Sync.copies[k] = nil end
Sync.inStepAt, G.syncedAt = nil, nil
M.roster[1].rank, M.rank = 0, 0
M.Fire("GUILD_ROSTER_UPDATE")
M.Advance(1)
check(ns.AmOfficer(), "Ada is the guild master now")
Sync.inStepAt, G.syncedAt = nil, nil
for k in pairs(Sync.copies) do Sync.copies[k] = nil end
Sync.catching = nil
check(foot() == "No officer's copy heard from yet", "never heard from one: No officer's copy heard from yet (" .. foot() .. ")")
check(tip() == OFFICER, "an officer's tooltip is as before (" .. tip() .. ")")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught at the end")
