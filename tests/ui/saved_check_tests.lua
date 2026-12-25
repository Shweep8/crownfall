-- The saved file check (decision 170; Shweep, 9 Dec: "yes draft those three and 0.3.2", then "yes build 0.3.2"). Once
-- each session, in the background and newest first, each saved Log entry's fingerprint is worked out again. One
-- changed outside the game is set aside (kept), the Lists are worked out without it, and the other copies are asked
-- for the real one. Its saved fingerprint is the real one's, so the real one counts when it comes back and another
-- version doesn't. An entry with no fingerprint is skipped. It
-- waits out combat and an open call for bids. Too many that don't match (more than 20, or more than 1 in 20 of those
-- checked, one alone never) point to a CrownFall bug: nothing changes and chat says so. /cf checks has a line either
-- way. Ada is the guild master, Bram an officer. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Kael", "Dusk", "PRIEST" }, { "Eve", "Stone", "DRUID" } })
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()

-- ---------------------------------------------------------------- at login
local first = ns.SavedCheck()
check(first and first.over and first.checked == 0, "the check ran after login, on an empty Log")
check(ns.SavedCheck() == first, "once a session: asking again gives the same check")

local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = assert(ns.Record("CreateSet", "Molten Core", nil, nil, names, "paste"))
local lid = set.lists[1].id
local cora = E.PlayerOfChar(G, "Cora Vell")
local function moves(n)
	for i = 1, n do
		M.Advance(1)
		assert(ns.Record("Move", lid, cora, i % 2 == 0 and 1 or -1, "Swap " .. #G.log))
	end
	M.Advance(0.5)
end
moves(5)

local function order() local out = {}; for i, p in ipairs(G.lists[lid].order) do out[i] = p end; return table.concat(out, ",") end
local function lastPrinted(pat)
	for i = #M.printed, 1, -1 do if M.printed[i]:find(pat, 1, true) then return M.printed[i] end end
	return nil
end
-- run a new session's check to its end
local function runCheck()
	ns.SavedCheckForget()
	M.printed, M.sent = {}, {}
	local job = ns.SavedCheck()
	M.Advance(math.ceil(#G.log / 32) + 3)
	return job
end
-- the R message that asks for ids, and its request id
local function fetched(id)
	for _, m in ipairs(M.Messages("GUILD")) do
		local rid, ids = m:match("^R|([^|]+)|([^|]*)")
		if rid and ("," .. ids .. ","):find("," .. id .. ",", 1, true) then return rid end
	end
	return nil
end
-- Bram's copy answers with the real ones
local function answer(rid, list, who)
	Sync:OnComm("CrownFall", "E|" .. rid .. "|" .. C.PackEntries(list), "GUILD", who or "Bram-Oakhart")
	M.Advance(1)
end
local function tamper(e)
	local real = E.Copy(e)
	e.note = "Changed by hand"
	return real
end
local function restore(e, real)
	for k in pairs(e) do e[k] = nil end
	for k, v in pairs(real) do e[k] = v end
end

-- ---------------------------------------------------------------- one entry changed, in a small Log
local sure = order()
local n0 = #G.log
local target = G.log[#G.log]
local real = tamper(target)
local job = runCheck()
check(job.over and job.checked == n0, "every entry with a fingerprint is checked (" .. job.checked .. " of " .. n0 .. ")")
check(G.byId[target.id] == nil and #G.log == n0 - 1, "the changed entry is out of the Log")
local aside = G.setAside[#G.setAside]
check(aside and aside.why == "changed" and aside.e == target, "it's set aside, kept in the saved file")
check(order() ~= sure, "the Lists are worked out again without it")
local X = E.NewGuild()
X.anchor = G.anchor
for _, e in ipairs(G.log) do X.log[#X.log + 1] = E.Copy(e) end
E.Rebuild(X, ns.Now())
check(table.concat(X.lists[lid].order, ",") == order(), "as the Log without it gives")
check(lastPrinted("Your saved file was changed outside the game, so 1 entry was set aside. CrownFall is asking the other copies for the real one.") ~= nil,
	"chat says one entry was set aside, and that it's asking for the real one")
check(#G.log < 20, "one alone is set aside in a Log of fewer than 20, the 1 in 20 rule notwithstanding")
local rid = fetched(target.id)
check(rid ~= nil, "the other copies are asked for it by id")
local other = E.Copy(real)
other.note = "Another version"
other.h = C.Fingerprint(other)
answer(rid, { other }, "Cora-Vell")
check(G.byId[target.id] == nil, "another version of it from a raider's copy, with a fingerprint of its own, doesn't count")
answer(rid, { real })
check(G.byId[target.id] and G.byId[target.id].note == real.note and #G.log == n0, "an officer's copy sends the real one, and it's back")
check(order() == sure, "the Lists are as they were")
local c = ns.db.checks["saved file check"]
check(c and c.last and c.last:find("1 of " .. n0 .. " checked didn't match, set aside", 1, true), "/cf checks keeps a line (" .. tostring(c and c.last) .. ")")
M.printed = {}
SlashCmdList.CROWNFALL("checks")
check(lastPrinted("saved file check: ") ~= nil, "and /cf checks prints it")

-- ---------------------------------------------------------------- nothing changed
moves(55)
local n = #G.log
job = runCheck()
check(job.over and job.checked == n and #job.bad == 0 and #G.log == n, "nothing changed: all " .. n .. " checked, nothing set aside")
check(lastPrinted("saved file") == nil and lastPrinted("CrownFall couldn't check") == nil, "and nothing said in chat")
check(ns.db.checks["saved file check"].last == n .. " checked", "/cf checks says how many")

-- ---------------------------------------------------------------- two changed
local a, b = G.log[n - 3], G.log[n - 10]
local ra, rb = tamper(a), tamper(b)
job = runCheck()
check(G.byId[a.id] == nil and G.byId[b.id] == nil and #G.log == n - 2, "two changed: both set aside")
check(lastPrinted("Your saved file was changed outside the game, so 2 entries were set aside. CrownFall is asking the other copies for the real ones.") ~= nil,
	"chat says two, and the real ones")
rid = fetched(a.id)
check(rid and fetched(b.id) == rid, "both asked for in one message")
answer(rid, { ra, rb })
check(#G.log == n and G.byId[a.id].note == ra.note and G.byId[b.id].note == rb.note, "both come back")

-- ---------------------------------------------------------------- an entry with no fingerprint is skipped
local bare = G.log[n - 5]
local rbare = E.Copy(bare)
bare.h = nil
bare.note = "Changed by hand"
job = runCheck()
check(job.checked == n - 1 and #job.bad == 0 and G.byId[bare.id], "an entry with no fingerprint is skipped")
restore(bare, rbare)

-- ---------------------------------------------------------------- the safety stop
local many, reals = {}, {}
for i = 1, 21 do many[i] = G.log[n - i]; reals[i] = tamper(many[i]) end
job = runCheck()
check(#G.log == n and #job.bad == 21 and job.checked < n, "21 changed: the check stops there, and nothing is set aside")
check(lastPrinted("CrownFall couldn't check 21 of your saved entries. Nothing was changed. Please tell your officers, and include what /cf checks shows.") ~= nil,
	"chat asks to tell the officers")
check(fetched(many[1].id) == nil, "nothing is asked for")
check(ns.db.checks["saved file check"].last:find("stopped: 21 of", 1, true) == 1, "/cf checks says it stopped")
for i = 1, 21 do restore(many[i], reals[i]) end
-- more than 1 in 20 of those checked
local share = {}
for i = 1, 4 do share[i] = { e = G.log[n - i * 7] }; share[i].real = tamper(share[i].e) end
job = runCheck()
check(#G.log == n and #job.bad == 4 and job.checked == n, "4 of " .. n .. " changed, more than 1 in 20: nothing is set aside")
check(lastPrinted("CrownFall couldn't check 4 of your saved entries.") ~= nil, "chat says so")
for i = 1, 4 do restore(share[i].e, share[i].real) end

-- ---------------------------------------------------------------- it waits out combat and an open call
M.combat = true
ns.SavedCheckForget()
job = ns.SavedCheck()
M.Advance(5)
check(job.checked == 0 and not job.over, "in combat, it waits")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(math.ceil(n / 32) + 3)
check(job.over and job.checked == n, "and carries on once combat ends")
ns.SavedCheckForget()
Sync.call = { open = true, id = "test", asked = {}, answers = {} }
job = ns.SavedCheck()
M.Advance(5)
check(job.checked == 0 and not job.over, "while a call for bids is open, it waits")
Sync.call = nil
M.Advance(math.ceil(n / 32) + 3)
check(job.over and job.checked == n, "and carries on once it closes")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught at the end")
