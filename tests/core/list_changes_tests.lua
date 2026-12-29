-- 0.6.0, from players on CurseForge: one List Set for every raid, and another raid for a List Set (decision 213); a List
-- renamed, deleted and restored (217); an item called on another List when nobody said Need (215). Real files, no mock
-- client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec
local SWORD = { id = 201, class = 2, sub = 7, loc = "INVTYPE_WEAPON", name = "Dusk Blade" }
local HELM = { id = 301, class = 4, sub = 4, loc = "INVTYPE_HEAD", name = "Iron Helm" }
local RING = { id = 401, class = 4, sub = 0, loc = "INVTYPE_FINGER", name = "Plain Band" }
local G, ctx, sid = core.guild(ns, { "A", "B", "C", "D" })
local function tick(n) ctx.now = ctx.now + (n or 5) end
local function named(g, s) local r = {}; for _, l in ipairs(E.SetLists(g, s)) do r[#r + 1] = l.name end; return table.concat(r, " ") end
-- a second copy of the guild that gets the entries later, worked out from the Log alone
local function other()
	local O = E.NewGuild()
	O.anchor = G.anchor
	for i, e in ipairs(G.log) do O.log[i] = E.Copy(e) end
	E.Rebuild(O, ctx.now)
	return O
end
local function state(g)
	local r = {}
	for _, s in ipairs(E.SetsInOrder(g, true)) do
		r[#r + 1] = s.name .. "=" .. tostring(type(s.inst) == "table" and s.inst.name)
		for _, lid in ipairs(s.lists) do
			local l = g.lists[lid]
			r[#r + 1] = l.name .. (l.deleted and "(gone)" or "") .. ":" .. table.concat(l.order, ",")
		end
	end
	return table.concat(r, " | ")
end

-- ---------------------------------------------------------------- a List renamed
local weapon, armor = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Armor")
local order = core.names(G, E, weapon)
tick(); assert(E.SetItemList(G, ctx, RING, "Weapon"))
tick(); assert(E.SetKinds(G, ctx, "Weapon", { "neck" }, { neck = "Armor" }))
tick()
check(select(2, E.RenameList(G, ctx, weapon, "  ")) == "no-name", "a List needs a name")
check(select(2, E.RenameList(G, ctx, weapon, "armor")) == "name-taken", "and one no other List has")
check(select(2, E.RenameList(G, ctx, weapon, "Weapon")) == "no-change", "the same name changes nothing")
local e = assert(E.RenameList(G, ctx, weapon, "Main Hand"))
check(e.k == "rename" and e.list == weapon and e.set == nil, "the entry names the List and no List Set, which an older copy would rename")
check(G.lists[weapon].name == "Main Hand" and core.names(G, E, weapon) == order, "renamed, and everyone keeps their Position")
check(C.Describe(G, e) == "The Weapon List is called Main Hand now.", "the Log: " .. C.Describe(G, e))
check(E.UsualList(G, sid, SWORD) == weapon, "weapons still start on it, by its former name")
check(E.UsualList(G, sid, RING) == weapon and G.settings.usual["401"] == "Main Hand", "so does the item sent to it, which now says the new name")
check(E.KindList(G, sid, "neck") == weapon and G.settings.kinds.neck.list == "Main Hand", "and the kind moved to it")
check(E.ListForName(G, sid, "weapon") == weapon and E.ListByName(G, sid, "Weapon") == nil, "a call from an older copy that says Weapon finds it")
check(E.NameNow(G, "Weapon") == "Main Hand" and E.NameNow(G, "Armor") == "Armor" and E.NameNow(G, "Trinkets") == "Trinkets", "a name in the settings, as it is now")
tick(); local copy = assert(E.CopySet(G, ctx, sid, "Second group", { id = 2, name = "Hyjal Summit" })).set.id
check(named(G, copy) == "Main Hand Armor Tier" and E.UsualList(G, copy, SWORD) == E.ListByName(G, copy, "Main Hand"), "a copy of the List Set keeps the new name and its weapons")
tick(); assert(E.RenameList(G, ctx, E.ListByName(G, copy, "Main Hand"), "Weapon"))
check(E.UsualList(G, copy, SWORD) == E.ListByName(G, copy, "Weapon") and E.UsualList(G, sid, SWORD) == weapon, "back to its first name in the copy: weapons go right in both")
check(E.UsualList(G, sid, RING) == weapon and E.UsualList(G, copy, RING) == E.ListByName(G, copy, "Weapon"), "and so does the ring, under either name")
check(state(other()) == state(G), "another copy works out the same")

-- ---------------------------------------------------------------- a List deleted and restored
tick(); local off = assert(E.CreateList(G, ctx, sid, "Off-spec")).list.id
tick(); assert(E.SetKinds(G, ctx, "Off-spec", { "ring" }, { ring = "Armor" }))
tick(); assert(E.SetItemList(G, ctx, HELM, "Off-spec"))
check(E.UsualList(G, sid, HELM) == off and E.KindList(G, sid, "ring") == off, "a new List with an item and a kind")
local offOrder = core.names(G, E, off)
tick(); local d = assert(E.DeleteList(G, ctx, off))
check(d.k == "delete-list" and named(G, sid) == "Main Hand Armor Tier", "deleted: gone from the List Set's Lists (" .. named(G, sid) .. ")")
check(C.Describe(G, d) == "The Off-spec List deleted from Barrow Deeps. Officers can restore it.", "the Log: " .. C.Describe(G, d))
check(E.UsualList(G, sid, HELM) == armor and E.KindList(G, sid, "ring") == armor, "its item and its kind go to their usual List")
check(E.NameNow(G, "Off-spec") == nil, "and the settings don't show its name")
check(select(2, E.DeleteList(G, ctx, off)) == "no-list" and select(2, E.RenameList(G, ctx, off, "X")) == "no-list", "a deleted List can't be deleted or renamed")
check(select(2, E.Move(G, ctx, off, G.lists[off].order[2], -1, "x")) == "no-list", "or moved on")
check(#E.DeletedLists(G, sid) == 1 and E.DeletedLists(G, sid)[1].deleted.rec == ctx.me, "it's listed as deleted, with who did it")
-- someone who joins meanwhile has a spot on it, and it comes back whole
tick(); local eve = assert(E.RollIn(G, ctx, sid, { name = "Eve", class = "MAGE" }, "n1"))
check(#G.lists[off].order == 5, "a new Player gets a spot on it too")
check(not C.Describe(G, eve):find("Off%-spec"), "which the Log doesn't mention: " .. C.Describe(G, eve))
tick(); local back = assert(E.RestoreList(G, ctx, off))
check(named(G, sid) == "Main Hand Armor Tier Off-spec" and E.UsualList(G, sid, HELM) == off and E.KindList(G, sid, "ring") == off, "restored: back with its item and kind")
check(core.names(G, E, off):gsub(" ?Eve", "") == offOrder, "and everyone's Position as it was")
check(C.Describe(G, back) == "The Off-spec List restored in Barrow Deeps.", "the Log: " .. C.Describe(G, back))
check(select(2, E.RestoreList(G, ctx, off)) == "no-list", "once is enough")
-- its name taken meanwhile
tick(); assert(E.DeleteList(G, ctx, off))
tick(); assert(E.CreateList(G, ctx, sid, "Off-spec"))
tick(); back = assert(E.RestoreList(G, ctx, off))
check(G.lists[off].name == "Off-spec 2" and C.Describe(G, back) == "The Off-spec List restored in Barrow Deeps, as Off-spec 2.", "restored beside a new one of its name: " .. C.Describe(G, back))
check(state(other()) == state(G), "another copy works out the same")
-- the last List
local G2, ctx2, sid2 = core.guild(ns, { "A", "B" })
for _, n in ipairs({ "Weapon", "Armor" }) do ctx2.now = ctx2.now + 5; assert(E.DeleteList(G2, ctx2, E.ListByName(G2, sid2, n))) end
check(select(2, E.DeleteList(G2, ctx2, E.ListByName(G2, sid2, "Tier"))) == "last-list", "the last List can't be deleted")
check(E.UsualList(G2, sid2, SWORD) == nil and #E.SetLists(G2, sid2) == 1, "with its kind's List gone, a weapon has none of its own")

-- ---------------------------------------------------------------- not while a Raid runs on the List Set
tick(); local raid = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" }))
for _, f in ipairs({ function() return E.RenameList(G, ctx, off, "OS") end, function() return E.DeleteList(G, ctx, off) end,
	function() return E.RestoreList(G, ctx, off) end, function() return E.ChangeRaid(G, ctx, sid, E.AllRaids()) end }) do
	local _, why = f()
	check(why == "set-in-use" or why == "no-list", "not while a Raid runs on it (" .. tostring(why) .. ")")
end
check(E.RenameList(G, ctx, E.ListByName(G, copy, "Tier"), "Tokens"), "another List Set's List can be, meanwhile")
-- two officers at once: a delete made elsewhere before the Raid's start was known is set aside on every copy
local st = {}
for pid in pairs(G.listSets[sid].members) do st[pid] = "P" end
tick(); assert(E.SetStatus(G, ctx, raid.raid, st))
local late = { id = "late1", k = "delete-list", rec = "Bram Oakhart", t = ctx.now + 1, s = 900, list = armor, was = "Armor" }
assert(E.ValidEntry(late, ctx.now + 10))
E.Add(G, late, ctx.now + 10)
check(G.lists[armor].deleted == nil and G.notApplied.late1 and G.notApplied.late1.why == "set-in-use", "a delete that meets a running Raid is set aside")
check(C.Describe(G, G.byId.late1):find("Not applied: a Raid was running on this List Set.", 1, true), "and says why: " .. C.Describe(G, G.byId.late1))

-- ---------------------------------------------------------------- called on another List (decision 215)
tick(); assert(E.AddLoot(G, ctx, raid.raid, { name = "Barrow Warden" }, { SWORD }))
local up = E.UpNow(G, raid.raid)
check(not E.WasCalled(G, raid.raid, up.key), "a new item hasn't been called")
local answers = { { p = G.lists[weapon].order[1], a = "P" } }
tick(); local r = assert(E.ResetBids(G, ctx, raid.raid, up.key, answers, off, "Main Hand"))
check(C.Describe(G, r) == "Nobody said Need for Dusk Blade on the Main Hand List, so it was called on the Off-spec 2 List.", "the Log: " .. C.Describe(G, r))
check(E.WasCalled(G, raid.raid, up.key) and E.Marks(G, r.id) == nil, "it has been now, and that's nothing unusual")
check(#r.cleared == 1 and G.settings.usual["201"] == nil, "the first answers are kept, and nothing's remembered for the item")
local before = G.lastOn[off]
tick(); local plain = assert(E.ResetBids(G, ctx, raid.raid, up.key, answers))
check(C.Describe(G, plain) == "Bids on Dusk Blade reset before the Award, so everyone could answer again. Nobody moved." and G.lastOn[off] == before, "a plain reset reads as it did")
local top = G.lists[off].order[1]
tick(); local a = assert(E.Award(G, ctx, raid.raid, up.key, off, top, { top }, answers))
check(E.CanUndo(G, a.id, ctx) and G.lists[off].order[#G.lists[off].order] == top, "the Award on the other List drops them there, and can be undone")
tick(); assert(E.EndRaid(G, ctx, raid.raid, "end"))

-- ---------------------------------------------------------------- all raids, and another raid (decision 213)
local G3, c3, s3 = core.guild(ns, { "A", "B", "C" })
local function t3() c3.now = c3.now + 5 end
t3(); local all = assert(E.CreateSet(G3, c3, "Every raid", E.AllRaids(), nil, { { name = "A" }, { name = "B" } }, "paste")).set.id
check(E.IsAllRaids(G3.listSets[all].inst) and C.InstName(G3.listSets[all].inst) == "All raids", "a List Set for all raids")
check(E.SetByInstance(G3, 1, "Barrow Deeps", nil, true) == s3, "Barrow's own List Set is picked in Barrow")
check(E.SetByInstance(G3, 77, "Hyjal Summit", nil, true) == all, "and the one for all raids in any other raid")
check(E.SetByInstance(G3, 36, "The Deadmines", nil, false) == nil, "but not in a dungeon")
check(E.SetIsFor(G3.listSets[all].inst, { id = 77, name = "Hyjal Summit", type = "raid" }) and not E.SetIsFor(G3.listSets[all].inst, { id = 36, name = "The Deadmines", type = "party" }), "it's for a raid, not a dungeon")
t3(); local ch = assert(E.ChangeRaid(G3, c3, s3, { id = 5, name = "Hyjal Summit" }))
check(G3.listSets[s3].inst.id == 5 and E.SetByInstance(G3, 5, "Hyjal Summit", nil, true) == s3 and E.SetByInstance(G3, 1, "Barrow Deeps", nil, true) == all, "Barrow's List Set is Hyjal's now")
check(C.Describe(G3, ch) == "Barrow Deeps is for Hyjal Summit now.", "the Log: " .. C.Describe(G3, ch))
check(select(2, E.ChangeRaid(G3, c3, s3, { id = 5, name = "Hyjal Summit" })) == "no-change", "the same raid changes nothing")
check(select(2, E.ChangeRaid(G3, c3, s3, { id = 36, name = "The Deadmines", test = true })) == "no-instance", "never a dungeon to test in")
check(select(2, E.ChangeRaid(G3, c3, "nope", E.AllRaids())) == "no-set", "nor a List Set that isn't there")
t3(); ch = assert(E.ChangeRaid(G3, c3, s3, E.AllRaids()))
check(C.Describe(G3, ch) == "Barrow Deeps is for all raids now." and core.names(G3, E, E.ListByName(G3, s3, "Weapon")) == "A B C", "to all raids: " .. C.Describe(G3, ch) .. " Its Lists stay as they were.")
t3(); ch = assert(E.ChangeRaid(G3, c3, s3, { name = "Onyxia's Lair" }))
check(G3.listSets[s3].inst.id == nil and E.SetByInstance(G3, 249, "Onyxia's Lair", nil, true) == s3, "a raid known by name only works too")

-- ---------------------------------------------------------------- trimming the Log keeps all of it
tick(100)
local ask = assert(E.AskFreshStart(G, { me = "Thalos Brightward", now = ctx.now, rank = 0 }))
tick(10)
for i, me in ipairs({ "Mirelle Dawnmere", "Some Officer" }) do
	if not (G.asks[ask.id] and G.asks[ask.id].done) then E.SignAsk(G, { me = me, now = ctx.now + i, rank = 1 }, ask.id) end
end
check(#G.log < 10, "the Log is trimmed (" .. #G.log .. ")")
check(named(G, sid) == "Main Hand Armor Tier Off-spec 2 Off-spec" or named(G, sid):find("Main Hand", 1, true), "the Lists are there by their names (" .. named(G, sid) .. ")")
check(E.ListForName(G, sid, "Weapon") == weapon and E.UsualList(G, sid, SWORD) == weapon, "weapons still go to the renamed List after it")
