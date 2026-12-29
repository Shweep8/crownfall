-- Decision 127 (Shweep, 8 Dec: "if the list set was for testing, then allow it to be deleted by anyone", "i mean w/out
-- multiple officrs"): a List Set made for a dungeon picked to test in carries a test mark in the entry that made it,
-- and one officer deletes it for good, archived or not, whatever Sign-offs needed says. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local T0 = 1000000
local ADA, BRAM = "Ada Brightwater", "Bram Oakhart"
local function ctx(me, t, rank) return { me = me, now = t, rank = rank or 1 } end
local function people(n)
	local t = {}
	for i = 1, n do t[i] = { name = "Raider" .. string.char(64 + i), class = "WARRIOR" } end
	return t
end
local G = E.NewGuild()
E.Rebuild(G, T0)
G.anchor = 0
local t = T0
local function at(me, rank) t = t + 60; return ctx(me or BRAM, t, rank) end
local function make(name, inst) return assert(E.CreateSet(G, at(ADA, 0), name, inst, nil, people(4), "paste")).set.id end

check(E.Need(G) == 3, "Sign-offs needed is 3, as CrownFall starts")
local test = make("Deadmines test", { id = 36, name = "Deadmines", test = true })
local raid = make("Barrow", { id = 2950, name = "Barrow Deeps" })
local plain = make("Not listed yet", nil)
check(E.IsTestSet(G.listSets[test]) and not E.IsTestSet(G.listSets[raid]) and not E.IsTestSet(G.listSets[plain]),
	"the test mark comes from the entry that made the List Set")
check(E.DeleteNeed(G, test) == 1 and E.DeleteNeed(G, raid) == 3, "deleting a test List Set takes one officer; any other, Sign-offs needed")

-- learning a dungeon from a first Raid doesn't make a List Set a test one
local r = assert(E.StartRaid(G, at(), plain, { id = 34, name = "Stormwind Stockade" }))
check(G.listSets[plain].inst.id == 34 and not E.IsTestSet(G.listSets[plain]), "a List Set that learns a dungeon is no test")
assert(E.EndRaid(G, at(), r.raid))

-- copies: the copied one's mark unless another pick
local copy1 = assert(E.CopySet(G, at(), test, "Deadmines again", nil)).set.id
local copy2 = assert(E.CopySet(G, at(), test, "For Barrow", { id = 2950, name = "Barrow Deeps" })).set.id
local copy3 = assert(E.CopySet(G, at(), raid, "Stockade test", { id = 34, name = "Stormwind Stockades", test = true })).set.id
check(E.IsTestSet(G.listSets[copy1]) and not E.IsTestSet(G.listSets[copy2]) and E.IsTestSet(G.listSets[copy3]),
	"a copy keeps the copied List Set's test mark, unless another instance is picked; a test pick marks it")

-- one officer, not archived
local _, why = E.AskDelete(G, at(), raid)
check(why == "not-archived", "a raid's List Set must be archived first: " .. tostring(why))
local live = assert(E.StartRaid(G, at(), copy1, { id = 36, name = "Deadmines" }))
_, why = E.AskDelete(G, at(), copy1)
check(why == "set-in-use", "a test List Set with a Raid running on it can't be deleted: " .. tostring(why))
assert(E.EndRaid(G, at(), live.raid))
local ask = assert(E.AskDelete(G, at(), test))
local s = G.listSets[test]
check(s.gone and s.deleted and G.asks[ask.id].done == ask.id and E.AskNeed(G.asks[ask.id]) == 1,
	"one officer's ask deletes a test List Set for good at once, with Sign-offs needed at 3")
local listed = false
for _, x in ipairs(E.SetsInOrder(G, true)) do if x.id == test then listed = true end end
check(not listed and E.SetByInstance(G, 36) ~= test, "it leaves every list, and starting a Raid in the Deadmines no longer picks it")
local line = C.Describe(G, ask)
check(line:find("Bram Oakhart deleted Deadmines test for good. It was a List Set for testing, so one officer is enough.", 1, true),
	"the Log says so: " .. line)
check(not E.RestoreSet(G, at(), test), "it can't be restored")

-- archived test List Sets go the same way; a raid's still waits for the sign-offs
assert(E.DeleteSet(G, at(), copy3))
local ask3 = assert(E.AskDelete(G, at(), copy3))
check(G.listSets[copy3].gone and G.asks[ask3.id].done, "an archived test List Set goes on one officer's word too")
assert(E.DeleteSet(G, at(), raid))
local ask2 = assert(E.AskDelete(G, at(), raid))
check(not G.listSets[raid].gone and E.AskNeed(G.asks[ask2.id]) == 3 and not G.asks[ask2.id].done,
	"an archived raid's List Set still waits for three sign-offs")
check(C.Describe(G, ask2):find("asked to delete the archived List Set Barrow for good. 3 officers need to sign off, including the one who asked.", 1, true),
	"and its Log line is as before")

-- every copy agrees: the Log rebuilt gives the same
E.Rebuild(G, t)
check(G.listSets[test].gone and G.listSets[copy3].gone and not G.listSets[raid].gone and E.IsTestSet(G.listSets[copy1]),
	"rebuilt from the Log, the same List Sets are gone and the marks stay")
