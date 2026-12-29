-- 0.5.1, from players on GitHub: who can use one-handed axes and polearms in Forever (decision 209), an item's own List
-- (210) and a Player's place among the classes a token is for (211). Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

-- ---------------------------------------------------------------- weapons
local function users(sub)
	local r = {}
	for _, class in ipairs(E.CLASSES) do if E.CanUse(class, { class = 2, sub = sub }) == "yes" then r[#r + 1] = class end end
	return table.concat(r, " ")
end
check(users(0) == "WARRIOR PALADIN HUNTER ROGUE SHAMAN", "one-handed axes: Rogues too (" .. users(0) .. ")")
check(users(1) == "WARRIOR PALADIN HUNTER SHAMAN", "two-handed axes: still no Rogues (" .. users(1) .. ")")
check(users(6) == "WARRIOR PALADIN HUNTER DRUID", "polearms: Druids too (" .. users(6) .. ")")
check(users(8) == "WARRIOR PALADIN HUNTER", "two-handed swords: still no Druids (" .. users(8) .. ")")

-- ---------------------------------------------------------------- an item's own List
local HEAD = { id = 18422, class = 12, sub = 0, loc = "", name = "Head of Onyxia" }
local SWORD = { id = 201, class = 2, sub = 7, loc = "INVTYPE_WEAPON", name = "Dusk Blade" }
local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
local function tick() ctx.now = ctx.now + 5 end
local weapon, armor = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Armor")
check(E.UsualList(G, sid, HEAD) == nil, "a quest item has no List of its kind")
tick()
local e = assert(E.SetItemList(G, ctx, HEAD, "Armor"))
check(E.UsualList(G, sid, HEAD) == armor and E.UsualList(G, sid, HEAD, true) == nil, "sent to Armor, it goes there")
check(C.Describe(G, e) == "Head of Onyxia goes to the Armor List from now on.", "the Log says so by name: " .. C.Describe(G, e))
check(select(2, E.SetItemList(G, ctx, HEAD, "Armor")) == "no-change", "again changes nothing")
check(select(2, E.SetItemList(G, ctx, {}, "Armor")) == "no-item", "nothing to send without an item")
tick(); assert(E.SetItemList(G, ctx, SWORD, "Armor"))
check(E.UsualList(G, sid, SWORD) == armor and E.UsualList(G, sid, SWORD, true) == weapon, "a weapon too, whatever its kind")
tick()
local off = assert(E.SetItemList(G, ctx, SWORD, nil))
check(E.UsualList(G, sid, SWORD) == weapon and G.settings.usual["201"] == nil, "taken away, it goes by its kind again")
check(C.Describe(G, off) == "Dusk Blade goes to its usual List again.", "and the Log says so: " .. C.Describe(G, off))
check(select(2, E.SetItemList(G, ctx, SWORD, nil)) == "no-change", "taking away what isn't there changes nothing")
-- an entry from before 0.5.1 has only the ID; one that says nonsense takes the List away and breaks nothing
tick(); local old = assert(E.ChangeSetting(G, ctx, "usual", { item = 201, list = "Armor" }))
check(E.UsualList(G, sid, SWORD) == armor and C.Describe(G, old) == "item 201 goes to the Armor List from now on.", "an older entry still counts: " .. C.Describe(G, old))
tick(); local odd = assert(E.ChangeSetting(G, ctx, "usual", { item = 201, list = { 1 } }))
check(E.UsualList(G, sid, SWORD) == weapon and C.Describe(G, odd):find("item 201", 1, true) ~= nil, "a List that isn't a name is none")
-- a copy before 0.5.1 kept "" as the item's List: it reads as none here too
G.settings.usual["201"] = ""
check(E.UsualList(G, sid, SWORD) == weapon and select(2, E.SetItemList(G, ctx, SWORD, nil)) == "no-change", "an empty name is none")
G.settings.usual["201"] = nil
-- undone, sent and rebuilt
local H = E.NewGuild()
H.anchor = G.anchor
E.Rebuild(H, ctx.now)
for _, x in ipairs(C.UnpackEntries(C.PackEntries(G.log))) do E.Add(H, x, ctx.now) end
check(H.settings.usual["18422"] == "Armor" and H.settings.usual["201"] == nil, "another copy that gets the Log agrees")
E.Rebuild(G, ctx.now)
check(G.settings.usual["18422"] == "Armor" and G.settings.usual["201"] == nil, "and so does this one, worked out again")

-- ---------------------------------------------------------------- the place among a token's classes
tick()
local made = assert(E.CreateSet(G, ctx, "Onyxia", nil, nil, { { name = "Hunt", class = "HUNTER" }, { name = "War", class = "WARRIOR" },
	{ name = "Pal", class = "PALADIN" }, { name = "Pala", class = "PALADIN" }, { name = "Who" } }, "paste"))
local tier = E.ListByName(G, made.set.id, "Tier")
local function pid(n) return E.PlayerOfChar(G, n) end
local TOKEN = { id = 301, class = 15, sub = 0, classes = { PALADIN = true, ROGUE = true, PRIEST = true } }
-- pasted names are shuffled; the issue's own order: Hunter, Warrior, Paladin, Paladin, and one whose class isn't known
G.lists[tier].order = { pid("Hunt"), pid("War"), pid("Pal"), pid("Pala"), pid("Who") }
local function among(n, item) if item == nil then item = TOKEN end return E.PlaceAmongClasses(G, tier, pid(n), item) end
check(E.IndexOf(G.lists[tier].order, pid("Pala")) == 4, "4th on the List")
check(among("Pala") == 2 and among("Pal") == 1, "2nd among the token's classes, as the issue asked")
check(among("Who") == 3, "someone behind counts those two ahead")
check(among("Hunt") == 1, "nobody ahead: 1st")
check(among("Pala", SWORD) == nil and among("Pala", { id = 1, classes = {} }) == nil and among("Pala", false) == nil, "only for an item with a Classes line")
check(E.PlaceAmongClasses(G, tier, "nobody", TOKEN) == nil and E.PlaceAmongClasses(G, "gone", pid("Pal"), TOKEN) == nil, "nobody and no List: none")
