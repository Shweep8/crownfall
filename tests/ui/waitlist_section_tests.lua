-- Decision 191 (Shweep, 9 Dec, with a screenshot of the Lists during a Raid: "also we are thinking Waitlist needs to be
-- swimlaned or something so that they are kept outside of the present list but still visible - also would be under
-- the present list"). Ada Brightwater, the guild master, runs a Raid of 10 with two on the Waitlist. Mock results.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G, r = R.Start(10)
local E, Main = ns.Engine, ns.Main

-- one of the Waitlist goes to the top of the List, so the Position order alone would put them first
local sid = r.set
local lid = Main.lid
local l = G.lists[lid]
local wela = E.PlayerOfChar(G, R.waitlist[1])
local at = E.IndexOf(l.order, wela)
if at > 1 then assert(ns.Record("Move", lid, wela, -(at - 1), "To the top for the test")) end
M.Advance(0.2)
check(G.lists[lid].order[1] == wela, R.waitlist[1] .. " is first on the List")

ns.you.ourRaid = true
Main.Open("lists")
M.Advance(0.2)

-- the List's rows and the Waitlist heading, top to bottom
local function shown()
	local out = {}
	local function walk(f)
		if not f.shown then return end
		if f.pos and f.name and type(f.name.text) == "string" then out[#out + 1] = { f = f, name = f.name.text, pos = f.pos.text } end
		if f.text and type(f.text) == "table" and type(f.text.text) == "string" and f.text.text:find("Waitlist", 1, true) and f.bg then
			out[#out + 1] = { f = f, head = f.text.text }
		end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(CrownFallMain)
	table.sort(out, function(a, b) return select(5, a.f:GetPoint(1)) > select(5, b.f:GetPoint(1)) end)
	return out
end
local function isWait(name)
	for _, n in ipairs(R.waitlist) do if name:find(n, 1, true) then return true end end
	return false
end

local rows = shown()
local headAt, lastMain, firstWait
for i, x in ipairs(rows) do
	if x.head then headAt = i
	elseif isWait(x.name) then firstWait = firstWait or i
	else lastMain = i end
end
check(headAt ~= nil, "a Waitlist heading")
check(headAt and rows[headAt].head:find("2 Players", 1, true), "it counts them: " .. tostring(headAt and rows[headAt].head))
check(lastMain and firstWait and lastMain < headAt and headAt < firstWait, "everyone else first, then the heading, then the Waitlist")
local real = true
for _, x in ipairs(rows) do
	if x.name and isWait(x.name) then
		local pid = E.PlayerOfChar(G, x.name:match("Wel%a Moss"))
		if tonumber(x.pos) ~= E.IndexOf(G.lists[lid].order, pid) then real = false end
	end
end
check(real, "the Waitlist rows keep their real Positions")
check(rows[firstWait] and tonumber(rows[firstWait].pos) == 1, R.waitlist[1] .. " still shows 1st")

-- one comes off the Waitlist: they join everyone else, and the heading counts one
assert(ns.Record("SetStatus", r.id, { [wela] = "P" }))
M.Advance(0.2)
Main.Render()
M.Advance(0.1)
rows = shown()
check(rows[1] and rows[1].name and rows[1].name:find(R.waitlist[1], 1, true), "Present now, they're back at the top")
local head
for _, x in ipairs(rows) do if x.head then head = x.head end end
check(head and head:find("1 Player", 1, true), "the heading counts one: " .. tostring(head))

-- with nobody on the Waitlist, no heading
local welb = E.PlayerOfChar(G, R.waitlist[2])
assert(ns.Record("SetStatus", r.id, { [welb] = "P" }))
M.Advance(0.2)
Main.Render()
M.Advance(0.1)
head = nil
for _, x in ipairs(shown()) do if x.head then head = x.head end end
check(head == nil, "no heading when nobody's on the Waitlist")
