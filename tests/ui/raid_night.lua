-- A raid night of 10, 20 or 40 in the mock client (Shweep, 9 Dec: "raids are 10, 20 and 40 - we need to handle each of
-- those + any waitlists"). Ada Brightwater, the guild master, runs it. The raid group is Ada and n - 1 raiders, a raid
-- as the game counts one, Ada among its units. Two more in the guild aren't in the group and are on the Waitlist, as an
-- officer marks them on Attendance; three more are Absent. Not a test set: the raid size sets and decision 167's use it.
-- Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
local R = {}

R.RAIDS = { [10] = { "Barrow Deeps", 9010 }, [20] = { "Hyjal Summit", 9020 }, [40] = { "Onyxia's Lair", 249 } }
local CLASSES = { "WARRIOR", "MAGE", "ROGUE", "PRIEST", "HUNTER", "DRUID", "WARLOCK", "PALADIN" }

-- the raiders' names: Raaa Moss, Raab Moss and on
local function raider(i)
	local k = i - 2
	return "Ra" .. string.char(97 + math.floor(k / 26)) .. string.char(97 + k % 26), "Moss", CLASSES[(i - 1) % #CLASSES + 1]
end

function R.Start(n)
	local raid = R.RAIDS[n]
	local roster, group = { { "Ada", "Brightwater", "PALADIN", 0 } }, { { "Ada", "Brightwater", "PALADIN" } }
	R.raiders = {}
	for i = 2, n do
		local first, last, class = raider(i)
		roster[#roster + 1] = { first, last, class }
		group[#group + 1] = { first, last, class }
		R.raiders[#R.raiders + 1] = first .. " " .. last
	end
	R.waitlist = { "Wela Moss", "Welb Moss" }
	R.absent = { "Abby Moss", "Abel Moss", "Abra Moss" }
	for _, name in ipairs(R.waitlist) do roster[#roster + 1] = { name:match("^(%S+) (%S+)$") } end
	for _, name in ipairs(R.absent) do roster[#roster + 1] = { name:match("^(%S+) (%S+)$") } end
	M.SetRoster(roster)
	M.SetGroup(group, true)
	M.instance = { name = raid[1], type = "raid", id = raid[2] }
	local _, ns = client.Start()
	local E = ns.Engine
	local G = ns.Guild()
	local names = {}
	for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
	local set = ns.Record("CreateSet", raid[1], { id = raid[2], name = raid[1] }, nil, names, "paste")
	SlashCmdList.CROWNFALL("")
	ns.Main.sid = set.set.id
	ns.Main.StartRaid(set.set.id)
	M.Advance(0.5)
	local r = ns.Raid.Mine()
	local wait = {}
	for _, name in ipairs(R.waitlist) do wait[E.PlayerOfChar(G, name)] = "W" end
	ns.Record("SetStatus", r.id, wait)
	M.Advance(0.5)
	R.ns, R.G, R.r = ns, G, r
	return ns, G, r
end

-- the item up, and a call for bids from the Lists tab
function R.Call(ns)
	local link = M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")
	ns.Raid.AddByHand(link)
	M.Advance(0.5)
	ns.Main.Open("lists")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Call for bids$")
	M.Advance(0.3)
	return ns.Sync.call
end

-- a raider's copy says it heard the call, and (answer: "N" or "P") answers
function R.Say(ns, name, answer)
	local who = name:gsub(" ", "-")
	local call = ns.Sync.call
	ns.Sync:OnComm("CrownFall", "K|" .. call.id, "RAID", who)
	if answer then ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|" .. answer .. "||", "RAID", who) end
end

-- A whole night at size n, checked: who is Present, on the Waitlist and Absent; the call asks the raid group and not the
-- Waitlist; everyone answers; the higher of two Needs wins; and the Suicide moves Present and Waitlist Players up while
-- Absent Players stay put
function R.Night(n)
	local ns, G, r = R.Start(n)
	local E = ns.Engine
	local function has(word) return M.Texts(CrownFallMain):find(word, 1, true) ~= nil end
	local count = { P = 0, W = 0 }
	for _, st in pairs(r.status) do count[st] = (count[st] or 0) + 1 end
	check(count.P == n, n .. ": the raid group is Present, " .. n .. " of them (" .. count.P .. ")")
	check(count.W == 2, n .. ": two on the Waitlist")
	for _, name in ipairs(R.absent) do check(r.status[E.PlayerOfChar(G, name)] == nil, n .. ": " .. name .. " isn't marked") end
	ns.Main.Render()
	check(has(string.format("%d Present, 2 on the Waitlist, 3 Absent", n)), n .. ": the Raid bar counts them")

	local call = R.Call(ns)
	check(call and call.open, n .. ": the call is open")
	check(#call.asked == n, n .. ": the call asks the raid group, " .. n .. " (" .. #(call.asked or {}) .. ")")
	local waitAsked = false
	for _, pid in ipairs(call.asked) do
		for _, name in ipairs(R.waitlist) do if pid == E.PlayerOfChar(G, name) then waitAsked = true end end
	end
	check(not waitAsked, n .. ": the Waitlist isn't asked")
	check(has("The Waitlist isn't asked."), n .. ": the call box says so")

	-- the List before: two Needs, one above the other
	local l = G.lists[call.lid]
	local before = {}
	for i, pid in ipairs(l.order) do before[i] = pid end
	local posOf = {}
	for i, pid in ipairs(before) do posOf[pid] = i end
	local needers = {}
	for _, name in ipairs(R.raiders) do needers[#needers + 1] = { name = name, pos = posOf[E.PlayerOfChar(G, name)] } end
	table.sort(needers, function(a, b) return a.pos < b.pos end)
	local high, low = needers[2], needers[#needers]
	for _, name in ipairs(R.raiders) do
		R.Say(ns, name, (name == high.name or name == low.name) and "N" or "P")
	end
	M.Advance(0.2)
	check(call.open, n .. ": the call waits for Ada, who's asked too")
	M.Click(CrownFallNeedOrPass, "^Pass$")
	M.Advance(0.5)
	check(not call.open and call.closedHow == "everyone", n .. ": everyone answered, so it closed")
	local bidders = E.Bidders(G, call.e)
	check(#bidders == 2, n .. ": two bidders")
	local top = E.TopBidder(G, call.e)
	check(top == E.PlayerOfChar(G, high.name), n .. ": the one higher on the List wins")
	ns.Main.Render()
	M.Advance(0.1)
	M.Click(CrownFallMain, "^Award to ")
	M.Advance(0.5)

	-- Suicide Kings: from the winner's place down, Present and Waitlist Players move up a place and the winner goes to
	-- the last of those places; Absent Players keep theirs
	local expect, moving, slots = {}, {}, {}
	local winAt = posOf[top]
	for i, pid in ipairs(before) do
		expect[i] = pid
		local st = r.status[pid]
		if i >= winAt and (st == "P" or st == "W") then moving[#moving + 1] = pid; slots[#slots + 1] = i end
	end
	for k = 1, #slots - 1 do expect[slots[k]] = moving[k + 1] end
	expect[slots[#slots]] = moving[1]
	local same = #l.order == #expect
	for i, pid in ipairs(expect) do if l.order[i] ~= pid then same = false end end
	check(same, n .. ": the List after the Award is Suicide Kings' order")
	local absentStay = true
	for _, name in ipairs(R.absent) do
		local pid = E.PlayerOfChar(G, name)
		if E.IndexOf(l.order, pid) ~= posOf[pid] then absentStay = false end
	end
	check(absentStay, n .. ": Absent Players stay where they are")
	local waitUp = true
	for _, name in ipairs(R.waitlist) do
		local pid = E.PlayerOfChar(G, name)
		if posOf[pid] > winAt and E.IndexOf(l.order, pid) >= posOf[pid] then waitUp = false end
	end
	check(waitUp, n .. ": Waitlist Players below the winner move up")
	local said = false
	for _, c in ipairs(M.chat) do if c.text:find(high.name, 1, true) then said = true end end
	check(said, n .. ": the winner line names " .. high.name)
	-- decision 168: a usual night leaves nothing Worth a look
	check(next(G.marks) == nil, n .. ": nothing in the night's Log is marked Worth a look")
	ns.Main.Open("log")
	M.Advance(0.2)
	check(not has("Worth a look"), n .. ": the Log page shows no mark")
end

return R
