-- Decision 125: the raids and dungeons a List Set can be for, from the Group Finder's list (merged by instance ID), and a
-- List Set with none taking its first Raid's, at Start Raid or when the Loot Master's game enters one. Real files, no
-- mock client. The Group Finder data is what Forever listed on 8 Dec.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

-- ---------------------------------------------------------------- the list
local D = function(name, size, id) return { name = name, size = size, id = id } end
local acts = {
	D("Krol'dok Stronghold", 5, 3039), D("Hall of Thanes", 5, 3065), D("Stratholme (Service Gate)", 5, 329),
	D("Upper Blackrock Spire", 10, 229), D("Scarlet Monastery - Library", 5, 189), D("Scarlet Monastery - Cathedral", 5, 189),
	D("Scarlet Monastery - Armory", 5, 189), D("Stratholme (Main Gate)", 5, 329), D("Dire Maul (North)", 5, 429),
	D("Dire Maul (West)", 5, 429), D("Wailing Caverns", 5, 43), D("Stormwind Stockades", 5, 34), D("Deadmines", 5, 36),
	D("Scarlet Monastery - Graveyard", 5, 189), D("Lower Blackrock Spire", 5, 229), D("Dire Maul (East)", 5, 429),
	D("Riverglades", 0, 0), D("Durotar", 0, 1), D("Excavation Site: Wetlands", 5, 2998),
	{ name = "Barrow Deeps", size = 10, id = 2950, raid = true }, { name = "Onyxia's Lair", size = 40, id = 249, raid = true },
}
local list = E.InstanceChoices(acts)
local byId, names = {}, {}
for i, c in ipairs(list) do byId[c.id] = c; names[i] = c.name end
check(#list == 12, "12 instances from 21 Group Finder lines (zones out, wings merged): " .. #list)
check(list[1].name == "Barrow Deeps" and list[2].name == "Onyxia's Lair" and list[1].raid and not list[3].raid,
	"raids first, by name, then dungeons: " .. table.concat(names, ", "))
check(byId[189].name == "Scarlet Monastery" and byId[429].name == "Dire Maul" and byId[329].name == "Stratholme",
	"wings and gates under the name they share")
check(byId[229].name == "Blackrock Spire" and byId[229].size == 10, "Lower and Upper: Blackrock Spire, the larger size kept")
check(byId[2998].name == "Excavation Site: Wetlands" and byId[34].name == "Stormwind Stockades", "a name listed once stays as it is")
check(not byId[0] and not byId[1], "zones and continents (0 and 1) aren't instances")
check(E.SharedName({ "Ruins A", "Other B" }) == "Other B", "names with nothing shared: the first by name")
check(#E.InstanceChoices(nil) == 0 and #E.InstanceChoices({ { id = "x", name = "y" }, { id = 5.5, name = "z" }, { id = 7 } }) == 0,
	"nothing usable: an empty list")

-- ---------------------------------------------------------------- learning
local G, ctx = core.guild(ns, { "Raider A", "Raider B" }, "Thalos Brightward", 1000000)
local t = 1000000
local function at(me, dt) t = t + (dt or 60); return { me = me or "Thalos Brightward", now = t, rank = 1, anchor = 0 } end
local open = assert(E.CreateSet(G, at(), "Not yet", nil, nil, { { name = "Raider A", class = "WARRIOR" } }, "paste")).set.id
check(G.listSets[open].inst == nil, "a List Set made Not listed has no instance")
local r1 = assert(E.StartRaid(G, at(), open, { id = 36, name = "Deadmines" }))
check(G.listSets[open].inst.id == 36 and G.listSets[open].learned == r1.id, "its first Raid's instance becomes its own")
check(C.Describe(G, r1):find("From now on, starting a Raid in Deadmines picks Not yet.", 1, true), "the Log says so")
assert(E.EndRaid(G, at(), r1.raid, "end"))
local r2 = assert(E.StartRaid(G, at(), open, { id = 34, name = "Stormwind Stockades" }))
check(G.listSets[open].inst.id == 36 and G.listSets[open].learned == r1.id, "a later Raid elsewhere doesn't change it")
check(not C.Describe(G, r2):find("From now on", 1, true), "nor says so")
assert(E.EndRaid(G, at(), r2.raid, "end"))

-- started outside, then in: the Raid and its List Set
local out = assert(E.CreateSet(G, at(), "Outside", nil, nil, { { name = "Raider B", class = "WARRIOR" } }, "paste")).set.id
local r3 = assert(E.StartRaid(G, at(), out, nil))
check(G.raids[r3.raid].inst == nil and C.Describe(G, r3):find("Raid started on Outside, outside any instance.", 1, true),
	"a Raid started outside, on a List Set with none, has none")
local _, why = E.RaidInstance(G, at("Mirelle Dawnmere"), r3.raid, { id = 229, name = "Blackrock Spire" })
check(why == "not-lm", "only its Loot Master's game says where it is")
_, why = E.RaidInstance(G, at(), r3.raid, { id = "229" })
check(why == "no-instance", "an ID that isn't a number is refused")
local ri = assert(E.RaidInstance(G, at(), r3.raid, { id = 229, name = "Blackrock Spire" }))
check(G.raids[r3.raid].inst.id == 229 and G.listSets[out].inst.id == 229 and G.listSets[out].learned == ri.id,
	"the Loot Master's game enters Blackrock Spire: the Raid and its List Set are in it")
_, why = E.RaidInstance(G, at(), r3.raid, { id = 3065, name = "Hall of Thanes" })
check(why == "has-instance", "a second one is refused")
-- an entry from a copy that raced it: the first in the Log stays
E.Add(G, { id = "Thalos Brightward@" .. (t + 1) .. ".9", k = "raid-inst", t = t + 1, rec = "Thalos Brightward", raid = r3.raid,
	inst = { id = 3065, name = "Hall of Thanes" } }, t + 2)
check(G.raids[r3.raid].inst.id == 229 and G.listSets[out].inst.id == 229, "a later one in the Log changes nothing")
assert(E.EndRaid(G, at(), r3.raid, "end"))
_, why = E.RaidInstance(G, at(), r3.raid, { id = 1, name = "x" })
check(why == "no-raid", "an ended Raid is refused")

-- a List Set with an instance keeps it, whatever its Raids
local tied = assert(E.CreateSet(G, at(), "Tied", { id = 36, name = "Deadmines" }, nil, { { name = "Raider A", class = "WARRIOR" } }, "paste")).set.id
local r4 = assert(E.StartRaid(G, at(), tied, { id = 3065, name = "Hall of Thanes" }))
check(G.listSets[tied].inst.id == 36 and G.listSets[tied].learned == nil, "a List Set made for the Deadmines stays the Deadmines'")
assert(E.EndRaid(G, at(), r4.raid, "end"))

-- ---------------------------------------------------------------- Copy
local c1 = assert(E.CopySet(G, at(), tied, "Copy kept", nil)).set.id
local c2 = assert(E.CopySet(G, at(), tied, "Copy none", false)).set.id
local c3 = assert(E.CopySet(G, at(), tied, "Copy picked", { id = 2950, name = "Barrow Deeps", raid = true })).set.id
check(G.listSets[c1].inst.id == 36, "a copy keeps the copied List Set's instance")
check(G.listSets[c2].inst == nil, "unless Not listed was picked")
check(G.listSets[c3].inst.id == 2950 and G.listSets[c3].inst.raid == nil, "or another, stored as its ID and name only")
check(E.SetByInstance(G, 229) == out and E.SetByInstance(G, 2950) == c3, "Start Raid inside picks them")

-- ---------------------------------------------------------------- the same on every copy
local before = {}
for sid, s in pairs(G.listSets) do before[sid] = s.inst and s.inst.id or "none" end
E.Rebuild(G, t + 10)
local same = true
for sid, s in pairs(G.listSets) do if (s.inst and s.inst.id or "none") ~= before[sid] then same = false end end
check(same, "replaying the Log gives every List Set the same instance")

-- ---------------------------------------------------------------- decision 136: raids CrownFall knows by name
-- (Shweep, 8 Dec: "why not allow to pre-add raids we know are coming and link to them once we can see them in game
-- after..", then "no need for Another Raid, i'll be updating this")
local K = E.KNOWN_RAIDS
local knownNames = {}
for i, k in ipairs(K) do knownNames[i] = k.name end
check(table.concat(knownNames, ", ") == "Barrow Deeps, Hyjal Summit, Onyxia's Lair", "Forever's three raids, by name")
check(E.SameRaid("Onyxia's Lair", "onyxias  lair") and E.SameRaid("Stormwind Stockade", "Stormwind Stockades")
	and E.SameRaid("The Barrow Deeps", "Barrow Deep") and not E.SameRaid("Hyjal Summit", "Barrow Deeps")
	and not E.SameRaid(nil, nil) and not E.SameRaid("", " "), "names compare without case, spaces, marks, a leading The or a closing s")
local none = E.InstanceChoices({ D("Deadmines", 5, 36) }, K)
local rn = {}
for _, c in ipairs(none) do if c.raid then rn[#rn + 1] = c.name .. "=" .. tostring(c.id) end end
check(table.concat(rn, ", ") == "Barrow Deeps=nil, Hyjal Summit=nil, Onyxia's Lair=nil" and not none[#none].raid,
	"with no raids in the Group Finder, the known ones are listed, with no number, before the dungeons: " .. table.concat(rn, ", "))
local some = E.InstanceChoices({ { name = "Onyxias Lair", size = 40, id = 249, raid = true }, D("Deadmines", 5, 36) }, K)
local ony, count = nil, 0
for _, c in ipairs(some) do if E.SameRaid(c.name, "Onyxia's Lair") then ony = c; count = count + 1 end end
check(count == 1 and ony.id == 249 and ony.name == "Onyxias Lair" and ony.known,
	"one the Group Finder lists shows once, with the game's name and number")

-- a List Set picked for one by name: no number yet
local hy = assert(E.CreateSet(G, at(), "Hyjal group", { name = "Hyjal Summit" }, nil, { { name = "Raider A", class = "WARRIOR" } }, "paste")).set.id
check(G.listSets[hy].inst.name == "Hyjal Summit" and G.listSets[hy].inst.id == nil, "made for Hyjal Summit by name, before the game has a number")
check(E.SetByInstance(G, 2955, "Hyjal Summit") == hy and E.SetByInstance(G, 2955, "Mount Hyjal", "Hyjal Summit") == hy,
	"inside, it's picked by the name the game gives, or the Group Finder's for that number")
check(E.SetByInstance(G, 2955, "Barrow Deeps") == nil, "not in another raid")
check(E.SetIsFor(G.listSets[hy].inst, { id = 2955, name = "hyjal summit" }) and not E.SetIsFor(G.listSets[hy].inst, { id = 249, name = "Onyxia's Lair" }),
	"it's for a raid of its name, and no other")
-- started outside: the Raid has no instance, and nothing is learned yet
local r5 = assert(E.StartRaid(G, at(), hy, { name = "Hyjal Summit" }))
check(G.raids[r5.raid].inst == nil and G.listSets[hy].inst.id == nil, "a Raid started outside on it has no instance yet")
-- the Loot Master walks into another raid first: not this one, so nothing is linked
local ri2 = assert(E.RaidInstance(G, at(), r5.raid, { id = 249, name = "Onyxia's Lair" }))
check(G.raids[r5.raid].inst.id == 249 and G.listSets[hy].inst.id == nil and G.listSets[hy].learned == nil,
	"in Onyxia's Lair, the Raid is there, but the List Set stays Hyjal Summit's: " .. tostring(ri2.id))
assert(E.EndRaid(G, at(), r5.raid, "end"))
-- the first Raid in Hyjal Summit gives it the number, keeping its name
local r6 = assert(E.StartRaid(G, at(), hy, { id = 2955, name = "Hyjal Summit" }))
check(G.listSets[hy].inst.id == 2955 and G.listSets[hy].inst.name == "Hyjal Summit" and G.listSets[hy].learned == r6.id,
	"its first Raid in Hyjal Summit gives it the game's number")
check(C.Describe(G, r6):find("From now on, starting a Raid in Hyjal Summit picks Hyjal group.", 1, true), "and the Log says so")
check(E.SetByInstance(G, 2955) == hy, "after that, by number")
assert(E.EndRaid(G, at(), r6.raid, "end"))
-- by the Group Finder's name when the name inside differs, through a Raid started outside
local bd = assert(E.CreateSet(G, at(), "Barrow group", { name = "Barrow Deeps" }, nil, { { name = "Raider B", class = "WARRIOR" } }, "paste")).set.id
local r7 = assert(E.StartRaid(G, at(), bd, nil))
assert(E.RaidInstance(G, at(), r7.raid, { id = 2950, name = "The Barrow Deeps Depths", gf = "Barrow Deeps" }))
check(G.listSets[bd].inst.id == 2950 and G.listSets[bd].inst.name == "Barrow Deeps", "the Group Finder's name for the number links it too")
assert(E.EndRaid(G, at(), r7.raid, "end"))
-- started in another raid on purpose, after Start Raid asked: it's that raid's from then on
local on = assert(E.CreateSet(G, at(), "Ony group", { name = "Onyxia's Lair" }, nil, { { name = "Raider A", class = "WARRIOR" } }, "paste")).set.id
local r8 = assert(E.StartRaid(G, at(), on, { id = 3001, name = "Dragon's Roost", gf = "Onyxia Roost", link = true }))
check(G.listSets[on].inst.id == 3001 and G.listSets[on].inst.name == "Onyxia Roost" and G.listSets[on].learned == r8.id,
	"said yes to starting it elsewhere: it takes that raid, by the Group Finder's name")
assert(E.EndRaid(G, at(), r8.raid, "end"))
-- a copy keeps a pick by name
local cn = assert(E.CopySet(G, at(), tied, "Copy by name", { name = "Hyjal Summit" })).set.id
check(G.listSets[cn].inst.name == "Hyjal Summit" and G.listSets[cn].inst.id == nil, "a copy picked for a raid by name keeps it by name")
local before2 = {}
for sid, s in pairs(G.listSets) do before2[sid] = s.inst and (tostring(s.inst.id) .. "|" .. tostring(s.inst.name)) or "none" end
E.Rebuild(G, t + 10)
local same2 = true
for sid, s in pairs(G.listSets) do if (s.inst and (tostring(s.inst.id) .. "|" .. tostring(s.inst.name)) or "none") ~= before2[sid] then same2 = false end end
check(same2, "replaying the Log links the same List Sets the same way")
