-- Room for live messages (decisions 199 and 200, 26 Dec): the game takes about ten messages at once from an addon and
-- then one a second. A catch-up goes a piece at a time and leaves room, so a Need, a call or an Award goes at once; a
-- change recorded just now goes ahead of the rest of it; a fight stops it where it is; a refused piece loses nothing.
-- And whoever logs in half way through a long message gets what was in it from the next copy that answers.
-- Ada is an officer, Bram the guild master, Cora an officer, Eve and Finn raiders. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 1 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Dain", "Holt", "ROGUE", 1 }, { "Eve", "Stone", "DRUID", 2 }, { "Finn", "Marlow", "MAGE", 2 } })
M.rank = 1
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local GM, ADA, CORA, DAIN, EVE = "Bram Oakhart", "Ada Brightwater", "Cora Vell", "Dain Holt", "Eve Stone"
local G = ns.Guild()
local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function names(...)
	local r = {}
	for _, n in ipairs({ ... }) do r[#r + 1] = { name = n, class = "MAGE" } end
	return r
end
local function run(secs) for _ = 1, math.floor(secs * 10 + 0.5) do M.Advance(0.1) end end -- in the small steps the game takes

local B = E.NewGuild()
B.anchor = G.anchor
E.Rebuild(B, M.now)
local function ctx() return { me = GM, now = ns.Now(), rank = 0, anchor = G.anchor } end
local cs = assert(E.CreateSet(B, ctx(), "Onyxia", nil, nil, names(ADA, GM, CORA, DAIN, EVE), "paste"))
local lid = B.listSets[cs.set.id].lists[1]
from(GM, "E|-|" .. C.PackEntries({ cs }))
for i = 1, 45 do
	M.Advance(3)
	from(GM, "E|-|" .. C.PackEntries({ assert(E.Move(B, ctx(), lid, B.lists[lid].order[2], -1, "move " .. i)) }))
end
run(60)
check(#G.log == 46, "Ada's copy has the whole Log (" .. #G.log .. ")")

-- what went out for an ask, put back together: how many entries, and how many parts couldn't be read
local function answered(rid)
	local n, bad, ids = 0, 0, {}
	for _, m in ipairs(M.Messages("GUILD")) do
		local body = m:match("^E|" .. rid .. "|(.*)")
		if body then
			local list = C.UnpackEntries(body)
			if type(list) ~= "table" then bad = bad + 1 end
			for _, e in ipairs(type(list) == "table" and list or {}) do if not ids[e.id] then ids[e.id] = true; n = n + 1 end end
		end
	end
	return n, bad
end
local function pieces(mark)
	local n = 0
	for _, s in ipairs(M.sent) do if s.channel == "GUILD" and s.text:find("^[" .. mark .. "]") then n = n + 1 end end
	return n
end
-- until n more pieces of a long guild message have gone (at most secs)
local function untilPieces(n, secs)
	local had = pieces("\1\2\3")
	for _ = 1, secs * 10 do
		M.Advance(0.1)
		if pieces("\1\2\3") - had >= n then return true end
	end
	return false
end
-- how long until a message with this in it has gone, at most 40 seconds
local function gone(text)
	local t0 = M.clock
	while M.clock - t0 < 40 do
		for _, s in ipairs(M.sent) do if s.text:find(text, 1, true) then return M.clock - t0 end end
		M.Advance(0.1)
	end
	return 99
end

-- ---------------------------------------------------------------- a Need while a catch-up goes out
M.limit, M.sent = {}, {}
from("Finn Marlow", C.Pack("Q", "f1", 0, ""))
check(untilPieces(8, 40), "a catch-up for Finn's copy is on its way")
Sync.Send(C.Pack("A", "call1", "N"), "RAID", nil, "ALERT")
local took = gone("A|call1")
check(took < 0.5, string.format("Ada's own Need goes at once (%.1f s)", took))
run(4)
for i = 1, 4 do Sync.Send(C.Pack("A", "four" .. i, "N"), "RAID", nil, "ALERT") end
took = gone("A|four4")
check(took < 0.5, string.format("and so do four live messages in a row (%.1f s)", took))
run(90)
local n, bad = answered("f1")
check(n == 46 and bad == 0, "the catch-up is whole (" .. n .. " of 46, " .. bad .. " unreadable)")
check((M.limit.over or 0) == 0, "and the game never had to hold anything back (" .. (M.limit.over or 0) .. ")")

-- ---------------------------------------------------------------- a change recorded meanwhile
run(30)
M.sent = {}
from("Finn Marlow", C.Pack("Q", "f2", 0, ""))
check(untilPieces(3, 40), "another catch-up is on its way")
assert(ns.Record("CreateSet", "Molten Core", nil, nil, names(ADA, GM, CORA, DAIN, EVE, "Finn Marlow"), "paste"))
local t0, whole = M.clock, false
while M.clock - t0 < 40 and not whole do
	M.Advance(0.1)
	for _, m in ipairs(M.Messages("GUILD")) do if m:find("^E|%-|") then whole = true end end
end
check(M.clock - t0 < 3, string.format("Ada's own change is out before the rest of it (%.1f s)", M.clock - t0))
run(110)
n, bad = answered("f2")
check(n >= 46 and bad == 0, "and the catch-up is still whole (" .. n .. ", " .. bad .. " unreadable)")

-- ---------------------------------------------------------------- a fight in the middle
run(30)
M.sent = {}
from("Finn Marlow", C.Pack("Q", "f3", 0, ""))
check(untilPieces(3, 40), "and another")
M.combat = true
run(1)
local before = #M.sent
run(20)
check(#M.sent == before, "in a fight nothing goes out (" .. #M.sent - before .. ")")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
run(5)
local begun, twice = {}, 0
for _, s in ipairs(M.sent) do
	if s.text:byte(1) == 1 then twice = twice + (begun[s.text] and 1 or 0); begun[s.text] = true end
end
check(twice == 0 and #M.sent > before, "after it that part goes on where it stopped")
run(110)
n, bad = answered("f3")
check(n >= 46 and bad == 0, "and nothing is missing (" .. n .. ", " .. bad .. " unreadable)")

-- ---------------------------------------------------------------- the game refuses a piece
run(30)
M.sent = {}
from("Finn Marlow", C.Pack("Q", "f4", 0, ""))
check(untilPieces(3, 40), "one more")
M.refuse = 8
run(3)
M.refuse = nil
run(130)
n, bad = answered("f4")
check(n >= 46 and bad == 0, "a refused piece: that part goes again from its beginning (" .. n .. ", " .. bad .. " unreadable)")
M.limit = nil

-- ---------------------------------------------------------------- asking once is enough
run(60)
M.sent = {}
M.combat = true
Sync.requested, Sync.comingAt = nil, nil
Sync.Request(0)
run(35)
Sync.Request(0)
run(35)
Sync.Request(0)
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
run(20)
n = 0
for _, m in ipairs(M.Messages("GUILD")) do if m:find("^Q|") then n = n + 1 end end
check(n == 1, "an ask that waited for a fight goes out once (" .. n .. ")")

-- ---------------------------------------------------------------- who logs in half way through one (decision 200)
run(700) -- long enough to forget what went over the guild channel
local text = "E|zz|" .. C.PackEntries({ unpack(G.log, 1, 10) })
local function piece(i)
	local last = i * 254 >= #text
	M.Fire("CHAT_MSG_ADDON", "CrownFall", (i == 1 and "\1" or last and "\3" or "\2") .. text:sub((i - 1) * 254 + 1, i * 254), "GUILD", "Cora-Vell")
	return last
end
M.sent = {}
piece(1)
M.Advance(2)
from("Finn Marlow", C.Pack("Q", "f5", 0, "")) -- just logged in: the first piece is gone
local i = 2
while not piece(i) do i = i + 1 end
run(80)
n = answered("f5")
check(n == #G.log, "Finn's copy gets what it heard only half of (" .. n .. " of " .. #G.log .. ")")
run(700)
M.sent = {}
from("Finn Marlow", C.Pack("Q", "f6", 0, ""))
i = 1
while not piece(i) do i = i + 1 end
run(80)
n = answered("f6")
check(n == #G.log - 10, "what it heard from its beginning isn't sent again (" .. n .. " of " .. #G.log .. ")")
