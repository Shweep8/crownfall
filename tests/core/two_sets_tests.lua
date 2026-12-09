-- Two List Sets running at once (Shweep, 8 Dec: "Can crownfall handle two list sets running at the same time, say
-- guild decides to run two different raids simultaneously w/ diff groups of people?"): two Loot Masters, each on their
-- own copy, each running a Raid on a different List Set. Each Award moves only its own List Set's Lists, the two
-- copies end the same whichever way the entries cross, the guild's settings stay locked until both Raids end, and a
-- Player on both List Sets is Present in one and untouched in the other. Plain Lua, no game.
local core = require("cf_core")
local ns = core.load()
local E = ns.Engine
local function names(G, lid) return core.names(G, E, lid) end
local function pid(G, n) return core.pid(G, E, n) end

-- copy A: Barrow Deeps (from core.guild) and Hyjal Summit, with Shared on both
local A, actx, bd = core.guild(ns, { "A1", "A2", "A3", "A4", "Shared" }, "Thalos Brightward")
-- a moment later, as in the game (ids come from who, when and a random salt the game adds)
local hy = assert(E.CreateSet(A, { me = actx.me, now = actx.now + 1, salt = 7 }, "Hyjal Summit", { id = 2, name = "Hyjal Summit" }, { "Weapon", "Armor", "Tier" },
	{ { name = "B1", class = "MAGE" }, { name = "B2", class = "MAGE" }, { name = "Shared", class = "WARRIOR" },
		{ name = "B3", class = "MAGE" }, { name = "B4", class = "MAGE" } }, "paste")).set.id
local function weapon(G, sid) return E.ListByName(G, sid, "Weapon") end
-- copy B starts with the same Log
local B = E.NewGuild(); B.anchor = 0
for _, e in ipairs(A.log) do E.Add(B, E.Copy(e), actx.now) end
check(names(A, weapon(A, hy)) == names(B, weapon(B, hy)), "both copies start the same")
check(pid(A, "Shared") ~= nil and E.ListByName(A, bd, "Weapon") and weapon(A, hy), "Shared is one Player, on both List Sets")

local now = actx.now + 10
check(names(A, weapon(A, hy)) == "B1 B2 Shared B3 B4" and names(A, weapon(A, bd)) == "A1 A2 A3 A4 Shared", "two List Sets, each with its own Players")
local ca = { me = "Thalos Brightward", now = now }
local cb = { me = "Brannoc Ironvale", now = now }
-- Thalos runs Barrow Deeps on copy A, Brannoc runs Hyjal Summit on copy B, at the same time
local ra = assert(E.StartRaid(A, ca, bd, { id = 1, name = "Barrow Deeps" })).raid
local rb = assert(E.StartRaid(B, cb, hy, { id = 2, name = "Hyjal Summit" })).raid
local ma, mb = {}, {}
for _, n in ipairs({ "A1", "A2", "A3", "A4" }) do ma[pid(A, n)] = "P" end
for _, n in ipairs({ "B1", "B2", "Shared", "B3", "B4" }) do mb[pid(B, n)] = "P" end
assert(E.SetStatus(A, ca, ra, ma))
assert(E.SetStatus(B, cb, rb, mb))
check(E.Running(A, now)[1] ~= nil and E.Running(B, now)[1] ~= nil, "each Raid starts, each on its own List Set")

local function lootAndAward(G, ctx, rid, sid, winner, itemId)
	ctx.now = ctx.now + 1
	assert(E.AddLoot(G, ctx, rid, { name = "A boss" }, { { id = itemId, name = "Item" .. itemId, class = 2, sub = 7 } }))
	ctx.now = ctx.now + 1
	local up = E.UpNow(G, rid)
	return assert(E.Award(G, ctx, rid, up.key, weapon(G, sid), pid(G, winner), { pid(G, winner) }, nil))
end
lootAndAward(A, ca, ra, bd, "A1", 101)
lootAndAward(B, cb, rb, hy, "B1", 201)
lootAndAward(A, ca, ra, bd, "A3", 102)
lootAndAward(B, cb, rb, hy, "Shared", 202)
check(names(A, weapon(A, bd)) == "A2 A4 A1 A3 Shared", "Barrow Deeps: Thalos's Awards; Shared, not in this Raid, keeps its slot")
check(names(B, weapon(B, hy)) == "B2 B3 B4 B1 Shared", "Hyjal Summit: Brannoc's Awards, Shared won here")

-- the entries cross, each copy taking the other's in its own order
local fromA, fromB = {}, {}
for _, e in ipairs(A.log) do if e.rec == "Thalos Brightward" and e.t >= now then fromA[#fromA + 1] = e end end
for _, e in ipairs(B.log) do if e.rec == "Brannoc Ironvale" and e.t >= now then fromB[#fromB + 1] = e end end
for i = #fromB, 1, -1 do E.Add(A, E.Copy(fromB[i]), now + 20) end
for _, e in ipairs(fromA) do E.Add(B, E.Copy(e), now + 20) end
for _, sid in ipairs({ bd, hy }) do
	for _, lname in ipairs({ "Weapon", "Armor", "Tier" }) do
		local la, lb = E.ListByName(A, sid, lname), E.ListByName(B, sid, lname)
		check(names(A, la) == names(B, lb), "both copies agree on " .. A.listSets[sid].name .. " " .. lname)
	end
end
check(#E.Running(A, now + 20) == 2 and #E.Running(B, now + 20) == 2, "each copy sees both Raids running")
check(E.RaidOfLM(A, "Thalos Brightward", now + 20).set == bd and E.RaidOfLM(A, "Brannoc Ironvale", now + 20).set == hy,
	"each Loot Master has their own Raid")
check(E.RaidOfPlayer(A, pid(A, "Shared"), now + 20) == A.raids[rb], "Shared is in Brannoc's Raid only")

-- the guild's settings stay put until both end
local c = { me = "Thalos Brightward", now = now + 30, rank = 0, anchor = 0 }
local _, why = E.ChangeSetting(A, c, "topN", 3)
check(why == "locked", "settings that lock are locked while either Raid runs")
assert(E.EndRaid(A, { me = "Thalos Brightward", now = now + 31 }, ra))
_, why = E.ChangeSetting(A, { me = "Thalos Brightward", now = now + 32, rank = 0, anchor = 0 }, "topN", 3)
check(why == "locked", "still locked with Hyjal Summit's Raid running")
assert(E.EndRaid(A, { me = "Brannoc Ironvale", now = now + 33 }, rb))
check(E.ChangeSetting(A, { me = "Thalos Brightward", now = now + 34, rank = 0, anchor = 0 }, "topN", 3) ~= nil,
	"and free once both have ended")
