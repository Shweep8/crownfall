-- Kinds of items per List (decision 108): an item's kind, the List it goes to (its item ID's List, then its kind's,
-- then weapons Weapon, armor Armor, tokens Tier), the Log line that says where a kind went before, and how the setting
-- lives through Reset and a rebuild. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local RING = { id = 101, class = 4, sub = 0, loc = "INVTYPE_FINGER", name = "Band of Dusk" }
local TRINKET = { id = 102, class = 4, sub = 0, loc = "INVTYPE_TRINKET" }
local AXE = { id = 103, class = 2, sub = 1, loc = "INVTYPE_2HWEAPON" }
local SHIELD = { id = 104, class = 4, sub = 6, loc = "INVTYPE_SHIELD" }
local ROBE = { id = 105, class = 4, sub = 1, loc = "INVTYPE_ROBE" }
local TOKEN = { id = 106, class = 15, sub = 0, classes = { WARRIOR = true } }
local JUNK = { id = 107, class = 15, sub = 0 }

-- ---------------------------------------------------------------- an item's kind
check(E.ItemKind(RING) == "ring" and E.ItemKind(TRINKET) == "trinket", "rings and trinkets")
check(E.ItemKind(AXE) == "twohand" and E.ItemKind(SHIELD) == "offhand", "two-hand weapons, shields with off-hands")
check(E.ItemKind(ROBE) == "chest", "a robe is chest armor")
check(E.ItemKind(TOKEN) == "token", "a token for some classes is a Tier token")
check(E.ItemKind(JUNK) == nil and E.ItemKind(nil) == nil, "anything else has no kind")
for _, k in ipairs(E.ITEM_KINDS) do
	check(C.ItemKindName(k[1]) ~= k[1], "the kind " .. k[1] .. " has a name for officers")
end

-- ---------------------------------------------------------------- the List an item goes to
local G, ctx, sid = core.guild(ns, { "A", "B", "C" })
ctx.now = ctx.now + 5
local other = assert(E.CreateSet(G, ctx, "Stockade", { id = 34 }, nil, { { name = "A" } }, "paste")).set.id
local weapon, armor, tier = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Armor"), E.ListByName(G, sid, "Tier")
check(E.UsualList(G, sid, RING) == armor and E.UsualList(G, sid, AXE) == weapon and E.UsualList(G, sid, TOKEN) == tier,
	"before any change: armor Armor, weapons Weapon, tokens Tier")
ctx.now = ctx.now + 5
local made = assert(E.CreateList(G, ctx, sid, "Jewelry"))
local jewelry = made.list.id
ctx.now = ctx.now + 5
local e = assert(E.SetKinds(G, ctx, "Jewelry", { "ring", "trinket", "nonsense" }, { ring = "Armor", trinket = "Armor" }))
check(#e.val.kinds == 2, "a kind CrownFall doesn't know is left out")
check(E.UsualList(G, sid, RING) == jewelry and E.UsualList(G, sid, TRINKET) == jewelry, "rings and trinkets go to Jewelry")
check(E.UsualList(G, sid, ROBE) == armor, "other armor stays on Armor")
check(E.UsualList(G, other, RING) == E.ListByName(G, other, "Armor"), "a List Set with no Jewelry List: rings use Armor, not its first List")
check(G.settings.kinds.ring.rec == ctx.me, "who set it is kept")
check(C.Describe(G, e) == "Rings and Trinkets go to the Jewelry List now. Before, they went to Armor.", "the Log says where they went before: " .. C.Describe(G, e))
check(select(2, E.SetKinds(G, ctx, "Jewelry", { "ring" })) == "no-change", "sending a kind where it already goes changes nothing")

-- an item moved by hand stays where it was put; one remembered for a List this set lacks uses its kind's
ctx.now = ctx.now + 5
assert(E.ChangeSetting(G, ctx, "usual", { item = RING.id, list = "Armor" }))
check(E.UsualList(G, sid, RING) == armor, "a ring moved to Armor by hand stays there")
check(E.UsualList(G, sid, TRINKET) == jewelry, "other trinkets still go to Jewelry")
ctx.now = ctx.now + 5
assert(E.ChangeSetting(G, ctx, "usual", { item = TRINKET.id, list = "Offspec" }))
check(E.UsualList(G, sid, TRINKET) == jewelry, "remembered for a List this set doesn't have: its kind's List")

-- kinds from two Lists, then back to the usual List
ctx.now = ctx.now + 5
local mixed = assert(E.SetKinds(G, ctx, "Tier", { "ring", "neck" }, { ring = "Jewelry", neck = "Armor" }))
check(C.Describe(G, mixed) == "Rings and Necks go to the Tier List now. Before: Rings on Jewelry, Necks on Armor.", "two Lists before: " .. C.Describe(G, mixed))
ctx.now = ctx.now + 5
local back = assert(E.SetKinds(G, ctx, nil, { "ring" }, { ring = "Tier" }))
check(G.settings.kinds.ring == nil and E.UsualList(G, other, RING) == E.ListByName(G, other, "Armor"), "back to the usual List")
check(C.Describe(G, back) == "Rings go back to their usual List. Before, they went to Tier.", "the Log says so: " .. C.Describe(G, back))
for _, x in ipairs(G.log) do check(E.ValidEntry(x, ctx.now), "a well formed entry: " .. x.k) end

-- ---------------------------------------------------------------- it lives through Reset and a rebuild
ctx.now = ctx.now + 5
assert(E.ChangeSetting(G, ctx, "topN", 7))
ctx.now = ctx.now + 5
assert(core.reset(ns, G, ctx))
check(G.settings.kinds.trinket and G.settings.kinds.trinket.list == "Jewelry", "Reset the guild's settings keeps the kinds")
E.Rebuild(G, ctx.now)
check(G.settings.kinds.trinket and G.settings.kinds.neck.list == "Tier" and not G.settings.kinds.ring, "a rebuild gives the same kinds")
-- an entry from a later CrownFall with a kind this one doesn't know: kept, and nothing breaks
ctx.now = ctx.now + 5
local later = assert(E.Record(G, ctx, "setting", { key = "kind", val = { list = "Jewelry", kinds = { "tabard" }, from = {} } }))
check(G.settings.kinds.tabard and E.UsualList(G, sid, RING) == armor, "an unknown kind is kept for later, and changes nothing here")
check(C.Describe(G, later):find("tabard go to the Jewelry List now.", 1, true), "its Log line still reads")
